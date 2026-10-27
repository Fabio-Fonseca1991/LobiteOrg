/**
 * Tests for the daily refresh of the deals' meeting numbers (LOBA_ReunioesBatch, «LOBA Reuniões diária»).
 */
@IsTest
private class LOBA_ReunioesBatchTest {
  @TestSetup
  static void setup() {
    LOBA_TestDataPropostas.createRuralProject(
      LOBA_TestDataPropostas.createCatalogue()
    );
  }

  @IsTest
  static void shouldRecount_WhenTheNextMeetingHasPassed() {
    Opportunity deal = rural();
    // As the numbers stand when a booked meeting's day goes by and no activity changes afterwards.
    update new Opportunity(
      Id = deal.Id,
      LOBA_Proxima_Reuniao__c = Date.today().addDays(-2),
      LOBA_Reunioes_Realizadas__c = 0
    );

    Test.startTest();
    Database.executeBatch(new LOBA_ReunioesBatch(), 200);
    Test.stopTest();

    Opportunity after = rural();
    Assert.isNull(after.LOBA_Proxima_Reuniao__c, 'No meeting ahead');
    Assert.areEqual(2, after.LOBA_Reunioes_Realizadas__c, 'Held, counted');
  }

  @IsTest
  static void shouldScheduleTheDailyRun() {
    Test.startTest();
    String jobId = LOBA_ReunioesBatch.schedule('LOBA Reuniões diária (teste)');
    Test.stopTest();

    CronTrigger job = [
      SELECT CronExpression
      FROM CronTrigger
      WHERE Id = :jobId
    ];
    Assert.areEqual(LOBA_ReunioesBatch.CRON_DAILY, job.CronExpression, '06:15');
  }

  private static Opportunity rural() {
    return [
      SELECT Id, LOBA_Proxima_Reuniao__c, LOBA_Reunioes_Realizadas__c
      FROM Opportunity
      WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
    ];
  }
}
