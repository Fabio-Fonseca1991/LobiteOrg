/**
 * Enforces the gift rule for every quote-line channel, including manual editing.
 * Reads the saved state after each line statement: eligible equipment and gifts
 * inserted together are assessed together. No actor or history bypass is used.
 * System reads are confined to validating business invariants; this class never
 * writes records or exposes the queried catalogue/customer history to callers.
 */
public without sharing class LOBA_OfertaValidator {
  private static String REPLACEMENT {
    get {
      return LOBA_Config.replacementRecordType();
    }
  }
  private static final List<Schema.SObjectField> FIELDS = new List<Schema.SObjectField>{
    QuoteLineItem.QuoteId,
    QuoteLineItem.PricebookEntryId,
    QuoteLineItem.Product2Id,
    QuoteLineItem.Quantity,
    QuoteLineItem.Discount,
    QuoteLineItem.LOBA_Oferta__c
  };

  /** Validates the resulting state, including reductions/removal of support. */
  public static void afterLines(
    List<QuoteLineItem> rows,
    Map<Id, QuoteLineItem> olds,
    System.TriggerOperation operation
  ) {
    // Adding only non-gift, non-negative lines cannot introduce a gift or reduce any chemical's support.
    // Do not apply this shortcut to updates, deletions, or a batch containing even one gift: the resulting
    // state still has to be checked in full, under the quote lock, for every potentially invalidating change.
    if (
      operation == System.TriggerOperation.AFTER_INSERT &&
      onlyAddsPaidRows(rows)
    ) {
      return;
    }
    List<QuoteLineItem> changed = new List<QuoteLineItem>();
    Set<Id> quoteIds = new Set<Id>();
    for (QuoteLineItem row : rows) {
      QuoteLineItem old = olds?.get(row.Id);
      if (
        operation == System.TriggerOperation.AFTER_UPDATE &&
        !isRelevantChange(row, old)
      ) {
        continue;
      }
      changed.add(row);
      quoteIds.add(row.QuoteId);
      if (old != null) {
        quoteIds.add(old.QuoteId);
      }
    }
    Map<Id, String> errors = errorsFor(quoteIds);
    for (QuoteLineItem row : changed) {
      Id oldQuoteId = olds?.get(row.Id)?.QuoteId;
      String message = errors.get(row.QuoteId) ?? errors.get(oldQuoteId);
      if (message != null) {
        row.addError(message);
      }
    }
  }

  private static Boolean onlyAddsPaidRows(List<QuoteLineItem> rows) {
    for (QuoteLineItem row : rows) {
      if (
        row.LOBA_Oferta__c == true ||
        row.Quantity == null ||
        row.Quantity < 0
      ) {
        return false;
      }
    }
    return true;
  }

  /** A quote cannot move its gifts to an ineligible opportunity. */
  public static void afterQuotes(List<Quote> rows, Map<Id, Quote> olds) {
    Set<Id> quoteIds = new Set<Id>();
    for (Quote row : rows) {
      if (row.OpportunityId != olds.get(row.Id).OpportunityId) {
        quoteIds.add(row.Id);
      }
    }
    Map<Id, String> errors = errorsFor(quoteIds);
    for (Quote row : rows) {
      if (errors.containsKey(row.Id)) {
        row.addError(errors.get(row.Id));
      }
    }
  }

  /** Rechecks gifts if their establishment or opportunity type is changed. */
  public static void afterOpportunities(
    List<Opportunity> rows,
    Map<Id, Opportunity> olds
  ) {
    Set<Id> dealIds = new Set<Id>();
    for (Opportunity row : rows) {
      Opportunity old = olds.get(row.Id);
      if (
        row.AccountId != old.AccountId ||
        row.RecordTypeId != old.RecordTypeId
      ) {
        dealIds.add(row.Id);
      }
    }
    if (dealIds.isEmpty()) {
      return;
    }
    Map<Id, Id> opportunityByQuote = new Map<Id, Id>();
    for (Quote quote : [
      SELECT Id, OpportunityId
      FROM Quote
      WHERE
        OpportunityId IN :dealIds
        AND Id IN (
          SELECT QuoteId
          FROM QuoteLineItem
          WHERE LOBA_Oferta__c = TRUE
        )
      WITH SYSTEM_MODE
    ]) {
      opportunityByQuote.put(quote.Id, quote.OpportunityId);
    }
    Map<Id, String> errors = errorsFor(opportunityByQuote.keySet());
    Map<Id, String> errorsByDeal = new Map<Id, String>();
    for (Id quoteId : errors.keySet()) {
      errorsByDeal.put(opportunityByQuote.get(quoteId), errors.get(quoteId));
    }
    for (Opportunity row : rows) {
      if (errorsByDeal.containsKey(row.Id)) {
        row.addError(errorsByDeal.get(row.Id));
      }
    }
  }

  private static Boolean isRelevantChange(
    QuoteLineItem row,
    QuoteLineItem old
  ) {
    for (Schema.SObjectField field : FIELDS) {
      if (row.get(field) != old.get(field)) {
        return true;
      }
    }
    return false;
  }

  private static Map<Id, String> errorsFor(Set<Id> quoteIds) {
    Map<Id, String> errors = new Map<Id, String>();
    quoteIds.remove(null);
    if (quoteIds.isEmpty()) {
      return errors;
    }
    // Serialize concurrent edits to a quote before reading its quantities.
    // A deleted parent is absent: cascading deletion of the quote stays legal.
    Map<Id, Quote> quotes = new Map<Id, Quote>(
      [
        SELECT
          Id,
          OpportunityId,
          Opportunity.AccountId,
          Opportunity.RecordType.DeveloperName
        FROM Quote
        WHERE Id IN :quoteIds
        WITH SYSTEM_MODE
        FOR UPDATE
      ]
    );
    List<QuoteLineItem> gifts = [
      SELECT
        Id,
        QuoteId,
        Product2Id,
        Quantity,
        Discount,
        Product2.LOBA_Classe_Linha__c
      FROM QuoteLineItem
      WHERE QuoteId IN :quotes.keySet() AND LOBA_Oferta__c = TRUE
      WITH SYSTEM_MODE
    ];
    if (gifts.isEmpty()) {
      return errors;
    }
    Set<Id> accounts = new Set<Id>();
    Set<Id> withGifts = new Set<Id>();
    for (QuoteLineItem gift : gifts) {
      withGifts.add(gift.QuoteId);
      accounts.add(quotes.get(gift.QuoteId).Opportunity?.AccountId);
    }
    Set<Id> clients = new Set<Id>();
    // Same establishment and no date window, matching LOBA_Comprador.
    for (AggregateResult won : [
      SELECT AccountId
      FROM Opportunity
      WHERE AccountId IN :accounts AND IsWon = TRUE
      WITH SYSTEM_MODE
      GROUP BY AccountId
    ]) {
      clients.add((Id) won.get('AccountId'));
    }
    Map<String, Decimal> capacity = new Map<String, Decimal>();
    for (AggregateResult equipment : [
      SELECT QuoteId, Product2.LOBA_Quimico_Oferta__c, SUM(Quantity) units
      FROM QuoteLineItem
      WHERE
        QuoteId IN :withGifts
        AND LOBA_Oferta__c = FALSE
        AND Product2.LOBA_Classe_Linha__c = 'Equipamento'
        AND Product2.LOBA_Gama__c = 'Premium'
        AND Product2.LOBA_Quimico_Oferta__c != NULL
      WITH SYSTEM_MODE
      GROUP BY QuoteId, Product2.LOBA_Quimico_Oferta__c
    ]) {
      capacity.put(
        key(
          (Id) equipment.get('QuoteId'),
          (Id) equipment.get('LOBA_Quimico_Oferta__c')
        ),
        (Decimal) equipment.get('units')
      );
    }
    Map<String, Decimal> offered = new Map<String, Decimal>();
    for (QuoteLineItem gift : gifts) {
      Quote quote = quotes.get(gift.QuoteId);
      String message;
      if (
        quote.Opportunity?.RecordType?.DeveloperName != REPLACEMENT ||
        !clients.contains(quote.Opportunity?.AccountId)
      ) {
        message = 'A oferta exige uma substituição de equipamento e uma compra ganha neste estabelecimento.';
      } else if (
        gift.Product2.LOBA_Classe_Linha__c != 'Consumivel' ||
        gift.Discount != 100 ||
        gift.Quantity == null ||
        gift.Quantity <= 0
      ) {
        message = 'A oferta exige um consumível a 100% de desconto e uma quantidade positiva.';
      } else {
        String pair = key(gift.QuoteId, gift.Product2Id);
        Decimal total = (offered.get(pair) ?? 0) + gift.Quantity;
        offered.put(pair, total);
        if (total > (capacity.get(pair) ?? 0)) {
          message = 'A quantidade oferecida excede o equipamento Premium associado nesta proposta. Reduza ou retire primeiro a oferta correspondente.';
        }
      }
      if (message != null && !errors.containsKey(gift.QuoteId)) {
        errors.put(gift.QuoteId, message);
      }
    }
    return errors;
  }

  private static String key(Id quoteId, Id chemicalId) {
    return String.valueOf(quoteId) + ':' + String.valueOf(chemicalId);
  }
}
