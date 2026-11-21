/**
 * Commercial content of answered quotes is frozen. Presented quotes stay editable, as requested by Fábio, but a line
 * or discount change sends them back to Draft to be validated and approved again (LOBA_QuoteHandler, 2026-11-02).
 * A new Draft is a new version; reopening an answered quote is not a version.
 * This class never grants access or writes records: trigger addError applies to every normal write channel.
 */
public with sharing class LOBA_QuoteGuard {
  public static String ERROR_ANSWERED {
    get {
      return 'Uma proposta ' +
        LOBA_QuoteStatus.rotulo(LOBA_QuoteStatus.ACCEPTED) +
        ' ou ' +
        LOBA_QuoteStatus.rotulo(LOBA_QuoteStatus.DENIED) +
        ' não pode ser alterada comercialmente. Cria uma nova versão em ' +
        LOBA_QuoteStatus.rotulo(LOBA_QuoteStatus.DRAFT) +
        '.';
    }
  }
  private static final String PRESENTED = LOBA_QuoteStatus.PRESENTED;
  private static final Set<String> ANSWERED = LOBA_QuoteStatus.answered();
  private static final Set<Id> IMPORTED_NOW = new Set<Id>();
  private static Map<String, Schema.SObjectField> lineFields;

  /**
   * Only an authorized historical insert may add its initial lines in this transaction: an answered quote's get past
   * the freeze, and a Presented quote's leave its validation alone (LOBA_QuoteHandler).
   */
  public static void registerImports(List<Quote> rows) {
    if (!FeatureManagement.checkPermission('LOBA_Importar_Historico'))
      return;
    for (Quote row : rows) {
      if (ANSWERED.contains(row.Status) || row.Status == PRESENTED)
        IMPORTED_NOW.add(row.Id);
    }
  }

  /** A quote the history loader inserted in this transaction, while it still holds the permission. */
  public static Boolean importedNow(Id quoteId) {
    return IMPORTED_NOW.contains(quoteId) &&
      FeatureManagement.checkPermission('LOBA_Importar_Historico');
  }

  /** Whether a saved line's commercial content changed: what an answered quote protects and an approval checked. */
  public static Boolean contentChanged(QuoteLineItem row, QuoteLineItem old) {
    if (lineFields == null) {
      lineFields = Schema.SObjectType.QuoteLineItem.fields.getMap();
    }
    return changed(row, old, LINE_CONTENT_FIELDS, lineFields);
  }

  private static final Set<String> COMMERCIAL_FIELDS = new Set<String>{
    'Name',
    'OpportunityId',
    'Pricebook2Id',
    'Status',
    'ContactId',
    'ContractId',
    'Email',
    'Phone',
    'Fax',
    'ExpirationDate',
    'Description',
    'CurrencyIsoCode',
    'BillingName',
    'BillingStreet',
    'BillingCity',
    'BillingState',
    'BillingPostalCode',
    'BillingCountry',
    'BillingStateCode',
    'BillingCountryCode',
    'ShippingName',
    'ShippingStreet',
    'ShippingCity',
    'ShippingState',
    'ShippingPostalCode',
    'ShippingCountry',
    'ShippingStateCode',
    'ShippingCountryCode',
    'QuoteToName',
    'QuoteToStreet',
    'QuoteToCity',
    'QuoteToState',
    'QuoteToPostalCode',
    'QuoteToCountry',
    'QuoteToStateCode',
    'QuoteToCountryCode',
    'AdditionalName',
    'AdditionalStreet',
    'AdditionalCity',
    'AdditionalState',
    'AdditionalPostalCode',
    'AdditionalCountry',
    'AdditionalStateCode',
    'AdditionalCountryCode',
    'Tax',
    'ShippingHandling',
    'LOBA_Desconto_Regra__c',
    'LOBA_Desconto_Pct__c',
    'LOBA_Desconto_Comercial__c',
    'LOBA_Riscos__c',
    'LOBA_Duvidas__c',
    'LOBA_Motivo_Recusa__c',
    'LOBA_Palavras_Cliente__c',
    'LOBA_Validada__c',
    'LOBA_Aprovada__c',
    'LOBA_Condicao_Pagamento__c',
    'LOBA_Condicao_Aplicada__c',
    'LOBA_Prazo_Pagamento_Dias__c',
    'LOBA_Plano_Pagamento__c',
    'LOBA_Pagamento_Exige_Aprovacao__c'
  };
  private static final Set<String> LINE_CONTENT_FIELDS = new Set<String>{
    'QuoteId',
    'PricebookEntryId',
    'Product2Id',
    'Quantity',
    'UnitPrice',
    'TotalPrice',
    'Discount',
    'Description',
    'ServiceDate',
    'SortOrder',
    'LOBA_Oferta__c'
  };

  /** Blocks material header changes, while allowing derived/technical refreshes of the saved version. */
  public static void beforeQuotes(List<Quote> rows, Map<Id, Quote> olds) {
    Map<String, Schema.SObjectField> fields = Schema.SObjectType.Quote.fields.getMap();
    for (Quote row : rows) {
      Quote old = olds.get(row.Id);
      if (
        old != null &&
        ANSWERED.contains(old.Status) &&
        changed(row, old, COMMERCIAL_FIELDS, fields)
      ) {
        row.addError(ERROR_ANSWERED);
      }
    }
  }

  /** Checks both parents on a line move; an answered parent cannot lose or acquire commercial content. */
  public static void beforeLines(
    List<QuoteLineItem> rows,
    Map<Id, QuoteLineItem> olds,
    System.TriggerOperation operation
  ) {
    Set<Id> quoteIds = new Set<Id>();
    List<QuoteLineItem> touched = new List<QuoteLineItem>();
    Map<String, Schema.SObjectField> fields = Schema.SObjectType.QuoteLineItem.fields.getMap();
    for (QuoteLineItem row : rows) {
      QuoteLineItem old = olds == null ? null : olds.get(row.Id);
      if (
        operation == System.TriggerOperation.BEFORE_INSERT &&
        IMPORTED_NOW.contains(row.QuoteId) &&
        FeatureManagement.checkPermission('LOBA_Importar_Historico')
      ) {
        continue;
      }
      if (
        operation == System.TriggerOperation.BEFORE_UPDATE &&
        old != null &&
        !changed(row, old, LINE_CONTENT_FIELDS, fields)
      ) {
        continue;
      }
      touched.add(row);
      quoteIds.add(row.QuoteId);
      if (old != null)
        quoteIds.add(old.QuoteId);
    }
    quoteIds.remove(null);
    if (quoteIds.isEmpty())
      return;
    // Lock every parent before reading its state: a concurrent answer must not pass between this check
    // and the child write. Inspect Status after acquiring the lock, rather than filtering it in SOQL.
    Set<Id> blocked = new Set<Id>();
    for (Quote parent : [
      SELECT Id, Status
      FROM Quote
      WHERE Id IN :quoteIds
      WITH SYSTEM_MODE
      FOR UPDATE
    ]) {
      if (ANSWERED.contains(parent.Status)) {
        blocked.add(parent.Id);
      }
    }
    for (QuoteLineItem row : touched) {
      QuoteLineItem old = olds == null ? null : olds.get(row.Id);
      if (
        blocked.contains(row.QuoteId) ||
        (old != null && blocked.contains(old.QuoteId))
      ) {
        row.addError(ERROR_ANSWERED);
      }
    }
  }

  private static Boolean changed(
    SObject row,
    SObject old,
    Set<String> names,
    Map<String, Schema.SObjectField> availableFields
  ) {
    for (String name : names) {
      if (availableFields.containsKey(name) && row.get(name) != old.get(name))
        return true;
    }
    return false;
  }
}
