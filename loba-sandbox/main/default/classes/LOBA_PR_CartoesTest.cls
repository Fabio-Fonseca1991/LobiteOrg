/**
 * Tests for LOBA_PR_Cartoes: the records the agent returns for the panel's record cards. Built in memory, no data.
 * Clone of LOBA_CartoesTest (Quotation Manager v28), 2026-11-18.
 */
@IsTest
private class LOBA_PR_CartoesTest {
  private static final Id DEAL_ONE = '006000000000001AAA';
  private static final Id DEAL_TWO = '006000000000002AAA';

  @IsTest
  static void shouldBuildCard_FromContext() {
    LOBA_PR_OpportunityContext context = new LOBA_PR_OpportunityContext();
    context.opportunityId = DEAL_ONE;
    context.name = 'Cervejaria Teste · Projeto de cozinha';
    context.stage = 'Negociação';
    context.amount = 63250;
    context.closeDate = Date.newInstance(2026, 11, 30);

    Opportunity card = LOBA_PR_Cartoes.opportunity(context);

    Assert.areEqual(DEAL_ONE, card.Id, 'Id opens the record');
    Assert.areEqual(context.name, card.Name, 'Name');
    Assert.areEqual('Negociação', card.StageName, 'Stage');
    Assert.areEqual(63250, card.Amount, 'Amount');
    Assert.areEqual(context.closeDate, card.CloseDate, 'Close date');
  }

  @IsTest
  static void shouldReturnNull_WhenContextIsMissing() {
    Assert.isNull(LOBA_PR_Cartoes.opportunity(null), 'No context, no card');
    Assert.isNull(
      LOBA_PR_Cartoes.opportunity(new LOBA_PR_OpportunityContext()),
      'No Id, no card'
    );
  }

  @IsTest
  static void shouldKeepOrderAndSkipRepeatsAndBlanks_WhenBuildingFromRecords() {
    List<Opportunity> cards = LOBA_PR_Cartoes.fromRecords(
      new List<Opportunity>{
        new Opportunity(Id = DEAL_TWO, Name = 'Dois'),
        null,
        new Opportunity(Name = 'Sem Id'),
        new Opportunity(Id = DEAL_ONE, Name = 'Um'),
        new Opportunity(Id = DEAL_TWO, Name = 'Dois outra vez')
      }
    );

    Assert.areEqual(2, cards.size(), 'Two deals: ' + cards);
    Assert.areEqual(DEAL_TWO, cards[0].Id, 'In the answer order');
    Assert.areEqual(DEAL_ONE, cards[1].Id, 'Second');
  }

  @IsTest
  static void shouldStopAtFiveCards() {
    List<LOBA_PR_OpportunityContext> contexts = new List<LOBA_PR_OpportunityContext>();
    for (Integer i = 1; i <= 7; i++) {
      LOBA_PR_OpportunityContext context = new LOBA_PR_OpportunityContext();
      context.opportunityId = '00600000000000' + i + 'AAA';
      context.name = 'Negócio ' + i;
      contexts.add(context);
    }

    List<Opportunity> cards = LOBA_PR_Cartoes.fromContexts(contexts);

    Assert.areEqual(LOBA_PR_Cartoes.MAX_CARDS, cards.size(), 'At most five');
    Assert.areEqual('Negócio 1', cards[0].Name, 'The first ones');
  }

  @IsTest
  static void shouldReturnEmpty_WhenNothingIsGiven() {
    Assert.isTrue(LOBA_PR_Cartoes.fromRecords(null).isEmpty(), 'Null records');
    Assert.isTrue(
      LOBA_PR_Cartoes.fromContexts(null).isEmpty(),
      'Null contexts'
    );
  }
}
