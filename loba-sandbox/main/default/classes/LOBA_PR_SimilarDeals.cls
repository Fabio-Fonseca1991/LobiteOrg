/**
 * How similar opportunities closed in the last 12 months (roadmap 1.5), for the context service. "Similar"
 * means the same record type and establishment type (tipo); with fewer than MIN_CLOSED closed it widens to the
 * same categoria, and to the whole record type when the account has neither. Built once per call from the
 * closed deals the selector loaded, with a summary cached per scope; it runs no query.
 *
 * @example
 * LOBA_PR_SimilarDeals similar = new LOBA_PR_SimilarDeals(closedDeals);
 * LOBA_PR_OpportunityContext.SimilarDeals summary = similar.forOpportunity(record);
 * Clone of LOBA_SimilarDeals (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_SimilarDeals {
  /** Closed deals needed before the type scope is trusted. */
  public static final Integer MIN_CLOSED = 5;

  private static final Integer MAX_LOSS_REASONS = 3;
  private static final String KEY_TYPE = 'T';
  private static final String KEY_CATEGORY = 'C';
  private static final String KEY_ALL = '*';
  private static final String SCOPE_IN = ' em ';
  private static final String SCOPE_ALL_TYPES = ' (todos os tipos)';
  private static final String DEFAULT_RECORD_TYPE_LABEL = 'Oportunidade';

  private final Map<String, List<Opportunity>> closedByScopeKey = new Map<String, List<Opportunity>>();
  private final Map<String, LOBA_PR_OpportunityContext.SimilarDeals> summaryByScopeKey = new Map<String, LOBA_PR_OpportunityContext.SimilarDeals>();

  /**
   * Groups the closed deals by record type, and by record type with each establishment type and categoria.
   * @param closedDeals Closed opportunities with RecordTypeId, IsWon, CreatedDate, CloseDate,
   *        LOBA_Motivo_Perda__c and the account's LOBA_Tipo_Estabelecimento__c and LOBA_Categoria__c
   */
  public LOBA_PR_SimilarDeals(List<Opportunity> closedDeals) {
    for (Opportunity closed : closedDeals ?? new List<Opportunity>()) {
      add(scopeKey(closed.RecordTypeId, KEY_ALL, ''), closed);
      String establishmentType = closed.Account?.LOBA_Tipo_Estabelecimento__c;
      String category = closed.Account?.LOBA_Categoria__c;
      if (establishmentType != null) {
        add(scopeKey(closed.RecordTypeId, KEY_TYPE, establishmentType), closed);
      }
      if (category != null) {
        add(scopeKey(closed.RecordTypeId, KEY_CATEGORY, category), closed);
      }
    }
  }

  /**
   * How the deals similar to one opportunity closed.
   * @param record Opportunity with RecordTypeId, RecordType.Name and the account's type and categoria
   * @return Scope, closed and won counts, win rate, average cycle and top loss reasons
   */
  public LOBA_PR_OpportunityContext.SimilarDeals forOpportunity(
    Opportunity record
  ) {
    String establishmentType = record.Account?.LOBA_Tipo_Estabelecimento__c;
    String category = record.Account?.LOBA_Categoria__c;
    String recordTypeLabel = record.RecordType?.Name ??
      DEFAULT_RECORD_TYPE_LABEL;
    String key;
    String scope;
    if (establishmentType != null) {
      key = scopeKey(record.RecordTypeId, KEY_TYPE, establishmentType);
      scope =
        recordTypeLabel +
        SCOPE_IN +
        LOBA_PR_PicklistLabels.labelOf(
          Account.LOBA_Tipo_Estabelecimento__c,
          establishmentType
        );
    }
    if (category != null && (key == null || countClosed(key) < MIN_CLOSED)) {
      key = scopeKey(record.RecordTypeId, KEY_CATEGORY, category);
      scope =
        recordTypeLabel +
        SCOPE_IN +
        LOBA_PR_PicklistLabels.labelOf(Account.LOBA_Categoria__c, category);
    }
    if (key == null) {
      key = scopeKey(record.RecordTypeId, KEY_ALL, '');
      scope = recordTypeLabel + SCOPE_ALL_TYPES;
    }
    LOBA_PR_OpportunityContext.SimilarDeals summary = summaryByScopeKey.get(
      key
    );
    if (summary == null) {
      summary = summarize(
        scope,
        closedByScopeKey.get(key) ?? new List<Opportunity>()
      );
      summaryByScopeKey.put(key, summary);
    }
    return summary;
  }

  private void add(String key, Opportunity closed) {
    if (!closedByScopeKey.containsKey(key)) {
      closedByScopeKey.put(key, new List<Opportunity>());
    }
    closedByScopeKey.get(key).add(closed);
  }

  private Integer countClosed(String key) {
    return closedByScopeKey.get(key)?.size() ?? 0;
  }

  private static LOBA_PR_OpportunityContext.SimilarDeals summarize(
    String scope,
    List<Opportunity> deals
  ) {
    LOBA_PR_OpportunityContext.SimilarDeals summary = new LOBA_PR_OpportunityContext.SimilarDeals();
    summary.scope = scope;
    summary.closedCount = deals.size();
    Integer cycleDays = 0;
    Map<String, Integer> lossesByReason = new Map<String, Integer>();
    for (Opportunity deal : deals) {
      if (deal.IsWon) {
        summary.wonCount++;
        cycleDays += Math.max(
          0,
          deal.CreatedDate.date().daysBetween(deal.CloseDate)
        );
      } else if (deal.LOBA_Motivo_Perda__c != null) {
        lossesByReason.put(
          deal.LOBA_Motivo_Perda__c,
          (lossesByReason.get(deal.LOBA_Motivo_Perda__c) ?? 0) + 1
        );
      }
    }
    if (summary.closedCount > 0) {
      summary.winRatePercent = Math.round(
        summary.wonCount * 100.0 / summary.closedCount
      );
    }
    if (summary.wonCount > 0) {
      summary.averageCycleDays = Math.round(cycleDays * 1.0 / summary.wonCount);
    }
    summary.lossReasons = topLossReasons(lossesByReason);
    return summary;
  }

  private static List<String> topLossReasons(
    Map<String, Integer> lossesByReason
  ) {
    List<LossReason> reasons = new List<LossReason>();
    for (String value : lossesByReason.keySet()) {
      reasons.add(
        new LossReason(
          LOBA_PR_PicklistLabels.labelOf(
            Opportunity.LOBA_Motivo_Perda__c,
            value
          ),
          lossesByReason.get(value)
        )
      );
    }
    reasons.sort();
    List<String> top = new List<String>();
    for (LossReason reason : reasons) {
      if (top.size() == MAX_LOSS_REASONS) {
        break;
      }
      top.add(reason.label + ' ' + reason.count);
    }
    return top;
  }

  private static String scopeKey(Id recordTypeId, String kind, String value) {
    return String.valueOf(recordTypeId) + '|' + kind + '|' + value;
  }

  /**
   * A loss reason and how often it happened, sorted most frequent first, then by label.
   */
  private class LossReason implements Comparable {
    String label;
    Integer count;

    LossReason(String label, Integer count) {
      this.label = label;
      this.count = count;
    }

    /**
     * Orders by count (highest first), then by label.
     * @param other Another LossReason
     * @return Negative when this one comes first, positive when the other does, 0 when equal
     */
    public Integer compareTo(Object other) {
      LossReason that = (LossReason) other;
      if (this.count != that.count) {
        return that.count - this.count;
      }
      return this.label.compareTo(that.label);
    }
  }
}
