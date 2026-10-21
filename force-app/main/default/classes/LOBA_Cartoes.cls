/**
 * Records the Agente Comercial returns for their cards (Passo 6): an action output of the standard record type
 * (lightning__recordInfoType), shown in the conversation, makes the Agentforce panel draw Salesforce's record card,
 * which opens the record. Built in memory from facts already read, so a card costs no query.
 */
public with sharing class LOBA_Cartoes {
  /** Cards in one answer at most (lists show their first deals). */
  public static final Integer MAX_CARDS = 5;
  /** Cards in a list of opportunities: one per line it shows by default (LOBA_ListarOportunidades), so the cards are the answer. */
  public static final Integer MAX_LIST_CARDS = 10;

  /**
   * The deal of a context as a record for its card.
   * @param context The deal's context
   * @return The opportunity with Id, name, stage, amount and close date; null without a context
   */
  public static Opportunity opportunity(LOBA_OpportunityContext context) {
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
    List<LOBA_OpportunityContext> contexts
  ) {
    return fromContexts(contexts, MAX_CARDS);
  }

  /**
   * The first deals of an answer, in its order, as records for their cards, up to a given number.
   * @param contexts The deals' contexts in the order the answer shows them
   * @param maxCards Cards at most (MAX_CARDS, or MAX_LIST_CARDS for a list)
   * @return At most maxCards opportunities, without repeats
   */
  public static List<Opportunity> fromContexts(
    List<LOBA_OpportunityContext> contexts,
    Integer maxCards
  ) {
    List<Opportunity> records = new List<Opportunity>();
    for (
      LOBA_OpportunityContext context : contexts ??
        new List<LOBA_OpportunityContext>()
    ) {
      records.add(opportunity(context));
    }
    return fromRecords(records, maxCards);
  }

  /**
   * The first deals of an answer, in its order, as records for their cards.
   * @param records Deals with Id, Name, StageName, Amount and CloseDate, in the order the answer shows them
   * @return At most MAX_CARDS opportunities, without repeats or blanks
   */
  public static List<Opportunity> fromRecords(List<Opportunity> records) {
    return fromRecords(records, MAX_CARDS);
  }

  /**
   * The first deals of an answer, in its order, as records for their cards, up to a given number.
   * @param records Deals with Id, Name, StageName, Amount and CloseDate, in the order the answer shows them
   * @param maxCards Cards at most
   * @return At most maxCards opportunities, without repeats or blanks
   */
  public static List<Opportunity> fromRecords(
    List<Opportunity> records,
    Integer maxCards
  ) {
    List<Opportunity> cards = new List<Opportunity>();
    Set<Id> seen = new Set<Id>();
    for (Opportunity source : records ?? new List<Opportunity>()) {
      if (cards.size() == maxCards) {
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
