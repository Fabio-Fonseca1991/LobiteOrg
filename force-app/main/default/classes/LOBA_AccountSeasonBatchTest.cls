/**
 * Tests for the daily season fields of the establishments (LOBA_AccountSeasonBatch).
 */
@IsTest
private class LOBA_AccountSeasonBatchTest {
  @TestSetup
  static void setup() {
    Date today = Date.today();
    String thisMonth = monthName(today.month());
    String inThreeMonths = monthName(today.addMonths(3).month());
    insert new List<Account>{
      establishment(
        'Hotel Fechado Agora',
        monthName(today.addMonths(6).month()),
        thisMonth
      ),
      establishment('Hotel Em Epoca', thisMonth, null),
      establishment('Hotel Epoca Proxima', inThreeMonths, null),
      establishment('Cafe Todo o Ano', null, null)
    };
  }

  @IsTest
  static void shouldFillSeasonFields_WhenBatchRuns() {
    Test.startTest();
    Database.executeBatch(
      new LOBA_AccountSeasonBatch(),
      LOBA_AccountSeasonBatch.BATCH_SIZE
    );
    Test.stopTest();

    Date today = Date.today();
    Map<String, Account> byName = new Map<String, Account>();
    for (Account record : [
      SELECT Name, LOBA_Dias_Ate_Epoca__c, LOBA_Em_Janela_Obras__c
      FROM Account
    ]) {
      byName.put(record.Name, record);
    }
    Assert.isTrue(
      byName.get('Hotel Fechado Agora').LOBA_Em_Janela_Obras__c,
      'Closed this month'
    );
    Assert.areEqual(
      0,
      byName.get('Hotel Em Epoca').LOBA_Dias_Ate_Epoca__c,
      'In high season'
    );
    Assert.isFalse(
      byName.get('Hotel Em Epoca').LOBA_Em_Janela_Obras__c,
      'Open'
    );
    Assert.areEqual(
      today.daysBetween(today.addMonths(3).toStartOfMonth()),
      byName.get('Hotel Epoca Proxima').LOBA_Dias_Ate_Epoca__c,
      'Days to the first day of the season'
    );
    Assert.isNull(
      byName.get('Cafe Todo o Ano').LOBA_Dias_Ate_Epoca__c,
      'No high season'
    );
  }

  @IsTest
  static void shouldScheduleDailyRun_WhenScheduled() {
    String testJobName = LOBA_AccountSeasonBatch.JOB_NAME + ' (teste)';

    Test.startTest();
    String jobId = LOBA_AccountSeasonBatch.schedule(testJobName);
    Test.stopTest();

    CronTrigger job = [
      SELECT CronExpression, CronJobDetail.Name
      FROM CronTrigger
      WHERE Id = :jobId
    ];
    Assert.areEqual(
      LOBA_AccountSeasonBatch.CRON_DAILY,
      job.CronExpression,
      'Every day at 06:00'
    );
    Assert.areEqual(testJobName, job.CronJobDetail.Name, 'Job name');
  }

  @IsTest
  static void shouldGiveZero_WhenInSeasonAndDaysToNextSeasonOtherwise() {
    Date day = Date.newInstance(2026, 7, 10);

    Assert.areEqual(
      0,
      LOBA_HighSeason.daysToSeasonField('Julho;Agosto', day),
      'In season'
    );
    Assert.areEqual(
      day.daysBetween(Date.newInstance(2026, 12, 1)),
      LOBA_HighSeason.daysToSeasonField('Dezembro', day),
      'Next season'
    );
    Assert.isNull(LOBA_HighSeason.daysToSeasonField(null, day), 'No season');
  }

  private static Account establishment(
    String name,
    String highSeason,
    String closed
  ) {
    Account record = LOBA_TestDataFactory.newEstablishment(
      name,
      'Empreendimento turistico',
      'Hotel'
    );
    record.LOBA_Sazonalidade__c = closed != null
      ? 'Fecha parte do ano'
      : (highSeason != null ? 'Epoca alta marcada' : 'Todo o ano');
    record.LOBA_Meses_Epoca_Alta__c = highSeason;
    record.LOBA_Meses_Fechado__c = closed;
    return record;
  }

  /** LOBA_Meses API value of a month (1-12). */
  private static String monthName(Integer month) {
    return new List<String>{
      'Janeiro',
      'Fevereiro',
      'Marco',
      'Abril',
      'Maio',
      'Junho',
      'Julho',
      'Agosto',
      'Setembro',
      'Outubro',
      'Novembro',
      'Dezembro'
    }[month - 1];
  }
}
