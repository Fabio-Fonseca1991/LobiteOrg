/**
 * The quote lifecycle around the rules and the approval process (Passo 7):
 * - Accepted or Denied: the answer date is today; Presented: valid for LOBA_Regra_Proposta__mdt's days from today.
 * - A change to a quote's discount fields, or to any of its lines, on a quote in Draft or Approved clears the rep's
 *   validation and the manager's approval and sends an Approved quote back to Draft: what was checked changed. An
 *   Approved quote set back to Draft by hand loses them too.
 *   Presented quotes remain editable. Accepted/Denied commercial content is protected by LOBA_QuoteGuard.
 * - Validating stamps who and when (the rep may tick Validada, never these two); clearing it clears them. A Draft
 *   that needs no approval is Approved when validated (without Aprovada: no manager approved it).
 * - Every change that touches the denied history refreshes the deal's and the establishment's summaries.
 * Field changes on the saved quote are made in before update; the line case updates its quotes as system, since the
 * rep may not edit the validation and approval fields.
 */
public with sharing class LOBA_QuoteHandler {
  private static final String DRAFT = 'Draft';
  private static final String APPROVED = 'Approved';
  private static final String PRESENTED = 'Presented';
  private static final Set<String> ANSWERED = new Set<String>{
    'Accepted',
    'Denied'
  };
  private static final Set<String> CHECKED = new Set<String>{ DRAFT, APPROVED };
  private static final List<Schema.SObjectField> DISCOUNT_FIELDS = new List<Schema.SObjectField>{
    Quote.LOBA_Desconto_Regra__c,
    Quote.LOBA_Desconto_Pct__c,
    Quote.LOBA_Desconto_Comercial__c
  };
  private static final List<Schema.SObjectField> HISTORY_FIELDS = new List<Schema.SObjectField>{
    Quote.Status,
    Quote.TotalPrice,
    Quote.LOBA_Motivo_Recusa__c,
    Quote.LOBA_Palavras_Cliente__c,
    Quote.LOBA_Substituida__c,
    Quote.LOBA_Data_Resposta__c
  };

  /**
   * Runs the quote's part of the lifecycle.
   * @param news Trigger.new (null on delete)
   * @param olds Trigger.oldMap (null on insert)
   * @param operation Trigger.operationType
   */
  public static void onQuotes(
    List<Quote> news,
    Map<Id, Quote> olds,
    System.TriggerOperation operation
  ) {
    switch on operation {
      when BEFORE_INSERT {
        for (Quote q : news) {
          // The history loader brings who validated; anything else is stamped now.
          if (q.LOBA_Validada__c == true && q.LOBA_Validada_Por__c == null) {
            stamp(q);
          }
        }
      }
      when BEFORE_UPDATE {
        LOBA_QuoteGuard.beforeQuotes(news, olds);
        beforeUpdate(news, olds);
      }
      when AFTER_INSERT {
        LOBA_QuoteGuard.registerImports(news);
        LOBA_ResumoPropostas.refresh(opportunitiesOf(news));
      }
      when AFTER_UPDATE {
        LOBA_OfertaValidator.afterQuotes(news, olds);
        List<Quote> changed = new List<Quote>();
        for (Quote q : news) {
          if (anyChanged(q, olds.get(q.Id), HISTORY_FIELDS)) {
            changed.add(q);
          }
        }
        LOBA_ResumoPropostas.refresh(opportunitiesOf(changed));
      }
      when AFTER_DELETE {
        LOBA_ResumoPropostas.refresh(opportunitiesOf(olds.values()));
      }
    }
  }

  /**
   * A changed line clears its quote's validation and approval (Draft or Approved quotes only).
   * @param lines The lines inserted, updated or deleted
   */
  public static void onLines(List<QuoteLineItem> lines) {
    Set<Id> quoteIds = new Set<Id>();
    for (QuoteLineItem line : lines) {
      quoteIds.add(line.QuoteId);
    }
    List<Quote> reset = new List<Quote>();
    for (Quote q : [
      SELECT Id, Status, LOBA_Validada__c, LOBA_Aprovada__c
      FROM Quote
      WHERE Id IN :quoteIds AND Status IN :CHECKED
      WITH SYSTEM_MODE
    ]) {
      if (q.LOBA_Validada__c || q.LOBA_Aprovada__c || q.Status == APPROVED) {
        reset.add(clear(new Quote(Id = q.Id), q.Status));
      }
    }
    Database.update(reset, AccessLevel.SYSTEM_MODE);
  }

  private static void beforeUpdate(List<Quote> news, Map<Id, Quote> olds) {
    Date today = Date.today();
    for (Quote q : news) {
      Quote old = olds.get(q.Id);
      if (q.LOBA_Validada__c == true && old.LOBA_Validada__c != true) {
        stamp(q);
      } else if (q.LOBA_Validada__c != true && old.LOBA_Validada__c == true) {
        q.LOBA_Validada_Por__c = null;
        q.LOBA_Validada_Em__c = null;
      }
      if (q.Status != old.Status && ANSWERED.contains(q.Status)) {
        q.LOBA_Data_Resposta__c = today;
      }
      if (q.Status != old.Status && q.Status == PRESENTED) {
        q.ExpirationDate = today.addDays(
          LOBA_RegrasProposta.get().validadeDias
        );
      }
      if (
        q.Status == old.Status &&
        CHECKED.contains(q.Status) &&
        anyChanged(q, old, DISCOUNT_FIELDS)
      ) {
        clear(q, q.Status);
      }
      // Set back to Draft by hand: what was checked is open again.
      if (old.Status == APPROVED && q.Status == DRAFT) {
        clear(q, q.Status);
      }
      // Under the limits the rep's validation is the whole check: the quote is ready, as the path shows.
      if (
        q.LOBA_Validada__c == true &&
        old.LOBA_Validada__c != true &&
        q.Status == DRAFT &&
        old.Status == DRAFT &&
        q.LOBA_Precisa_Aprovacao__c != true
      ) {
        q.Status = APPROVED;
      }
    }
  }

  private static void stamp(Quote q) {
    q.LOBA_Validada_Por__c = UserInfo.getUserId();
    q.LOBA_Validada_Em__c = Datetime.now();
  }

  private static Quote clear(Quote q, String status) {
    q.LOBA_Validada__c = false;
    q.LOBA_Validada_Por__c = null;
    q.LOBA_Validada_Em__c = null;
    q.LOBA_Aprovada__c = false;
    q.LOBA_Aprovada_Em__c = null;
    if (status == APPROVED) {
      q.Status = DRAFT;
    }
    return q;
  }

  private static Boolean anyChanged(
    Quote q,
    Quote old,
    List<Schema.SObjectField> fields
  ) {
    for (Schema.SObjectField field : fields) {
      if (q.get(field) != old.get(field)) {
        return true;
      }
    }
    return false;
  }

  private static Set<Id> opportunitiesOf(List<Quote> quotes) {
    Set<Id> ids = new Set<Id>();
    for (Quote q : quotes) {
      ids.add(q.OpportunityId);
    }
    return ids;
  }
}
