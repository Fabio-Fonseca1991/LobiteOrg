/**
 * Records the Agente Comercial returns for their cards (Passo 6): an action output of the standard record type
 * (lightning__recordInfoType), shown in the conversation, makes the Agentforce panel draw Salesforce's record card,
 * which opens the record. Built in memory from facts already read, so a card costs no query.
 * Clone of LOBA_Cartoes (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_Cartoes {
  /** Cards in one answer at most (lists show their first deals). */
  public static final Integer MAX_CARDS = 5;

  /**
   * The deal of a context as a record for its card.
   * @param context The deal's context
   * @return The opportunity with Id, name, stage, amount and close date; null without a context
   */
  public static Opportunity opportunity(LOBA_PR_OpportunityContext context) {
    if (context?.opportunityId == null) {
      return null;
    }
    return new Opportunity(
      Id = context.opportunityId,
      Name = context.name,
      StageName = context.stage,
      Amount = context.amount,
      CloseDate = context.closeDate
    );
  }

  /**
   * The first deals of an answer, in its order, as records for their cards.
   * @param contexts The deals' contexts in the order the answer shows them
   * @return At most MAX_CARDS opportunities, without repeats
   */
  public static List<Opportunity> fromContexts(
    List<LOBA_PR_OpportunityContext> contexts
  ) {
    List<Opportunity> records = new List<Opportunity>();
    for (
      LOBA_PR_OpportunityContext context : contexts ??
        new List<LOBA_PR_OpportunityContext>()
    ) {
      records.add(opportunity(context));
    }
    return fromRecords(records);
  }

  /**
   * The first deals of an answer, in its order, as records for their cards.
   * @param records Deals with Id, Name, StageName, Amount and CloseDate, in the order the answer shows them
   * @return At most MAX_CARDS opportunities, without repeats or blanks
   */
  public static List<Opportunity> fromRecords(List<Opportunity> records) {
    List<Opportunity> cards = new List<Opportunity>();
    Set<Id> seen = new Set<Id>();
    for (Opportunity source : records ?? new List<Opportunity>()) {
      if (cards.size() == MAX_CARDS) {
        break;
      }
      if (source?.Id == null || seen.contains(source.Id)) {
        continue;
      }
      seen.add(source.Id);
      cards.add(
        new Opportunity(
          Id = source.Id,
          Name = source.Name,
          StageName = source.StageName,
          Amount = source.Amount,
          CloseDate = source.CloseDate
        )
      );
    }
    return cards;
  }
}
