/**
 * Tests for LOBA_AC_Cartoes: the records the agent returns for the panel's record cards. Built in memory, no data.
 */
@IsTest
private class LOBA_AC_CartoesTest {
  private static final Id DEAL_ONE = '006000000000001AAA';
  private static final Id DEAL_TWO = '006000000000002AAA';

  @IsTest
  static void shouldBuildCard_FromContext() {
    LOBA_AC_OpportunityContext context = new LOBA_AC_OpportunityContext();
    context.opportunityId = DEAL_ONE;
    context.name = 'Cliente Teste · Implementação Sales Cloud';
    context.stage = LOBA_AC_Config.get(LOBA_AC_Config.STAGE_NEGOTIATE);
    context.amount = 63250;
    context.closeDate = Date.newInstance(2026, 11, 30);

    Opportunity card = LOBA_AC_Cartoes.opportunity(context);

    Assert.areEqual(DEAL_ONE, card.Id, 'Id opens the record');
    Assert.areEqual(context.name, card.Name, 'Name');
    Assert.areEqual(context.stage, card.StageName, 'Stage');
    Assert.areEqual(63250, card.Amount, 'Amount');
    Assert.areEqual(context.closeDate, card.CloseDate, 'Close date');
  }

  @IsTest
  static void shouldReturnNull_WhenContextIsMissing() {
    Assert.isNull(LOBA_AC_Cartoes.opportunity(null), 'No context, no card');
    Assert.isNull(
      LOBA_AC_Cartoes.opportunity(new LOBA_AC_OpportunityContext()),
      'No Id, no card'
    );
  }

  @IsTest
  static void shouldKeepOrderAndSkipRepeatsAndBlanks_WhenBuildingFromRecords() {
    List<Opportunity> cards = LOBA_AC_Cartoes.fromRecords(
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
  static void shouldCarryTheDealsFacts_WhenBuildingFromRecords() {
    LOBA_AC_TestData.useAmount();
    String stage = LOBA_AC_Config.get(LOBA_AC_Config.STAGE_PROPOSAL);
    Date closes = Date.newInstance(2026, 11, 30);

    List<Opportunity> cards = LOBA_AC_Cartoes.fromRecords(
      new List<Opportunity>{
        new Opportunity(
          Id = DEAL_ONE,
          Name = 'Um',
          StageName = stage,
          Amount = 18400,
          CloseDate = closes
        )
      }
    );

    Assert.areEqual(1, cards.size(), 'One card: ' + cards);
    Assert.areEqual(DEAL_ONE, cards[0].Id, 'Id opens the record');
    Assert.areEqual('Um', cards[0].Name, 'Name');
    Assert.areEqual(stage, cards[0].StageName, 'Stage');
    Assert.areEqual(18400, cards[0].Amount, 'The value as the org counts it');
    Assert.areEqual(closes, cards[0].CloseDate, 'Close date');
  }

  @IsTest
  static void shouldStopAtFiveCards() {
    List<Opportunity> records = new List<Opportunity>();
    for (Integer i = 1; i <= 7; i++) {
      records.add(
        new Opportunity(
          Id = '00600000000000' + i + 'AAA',
          Name = 'Negócio ' + i
        )
      );
    }

    List<Opportunity> cards = LOBA_AC_Cartoes.fromRecords(records);

    Assert.areEqual(LOBA_AC_Cartoes.MAX_CARDS, cards.size(), 'At most five');
    Assert.areEqual('Negócio 1', cards[0].Name, 'The first ones');
    Assert.areEqual('Negócio 5', cards[4].Name, 'In the answer order');
  }

  @IsTest
  static void shouldReturnEmpty_WhenNothingIsGiven() {
    Assert.isTrue(LOBA_AC_Cartoes.fromRecords(null).isEmpty(), 'Null records');
    Assert.isTrue(
      LOBA_AC_Cartoes.fromRecords(new List<Opportunity>()).isEmpty(),
      'No records'
    );
  }
}
