/**
 * Database-side tests of the risk engine on the showcase records: the daily batch, its schedule, the
 * "LOBA Calcular risco" action and the deployed LOBA_Regra_Risco__mdt records.
 */
@IsTest
private class LOBA_RiskScoringBatchTest {
  private static final Integer COMERCIAL_SCORE = 60;

  @TestSetup
  static void setup() {
    LOBA_TestDataFactory.createShowcases();
  }

  @IsTest
  static void shouldSaveAlto60OnComercial_WhenBatchRuns() {
    LOBA_RiskRules.recordsOverride = LOBA_RiskTestData.riskRules();

    Test.startTest();
    Database.executeBatch(
      new LOBA_RiskScoringBatch(),
      LOBA_RiskScoringBatch.BATCH_SIZE
    );
    Test.stopTest();

    Opportunity comercial = risk(LOBA_TestDataFactory.OPP_COMERCIAL);
    Assert.areEqual(
      COMERCIAL_SCORE,
      comercial.LOBA_Risco_Score__c,
      'No activity for 23 days (35) + 2 emails unopened (25)'
    );
    Assert.areEqual(
      LOBA_RiskScoringService.LEVEL_HIGH,
      comercial.LOBA_Risco_Nivel__c,
      'Alto'
    );
    Assert.areEqual(
      'Sem atividade há ' +
        LOBA_TestDataFactory.COMERCIAL_LAST_ACTIVITY_DAYS_AGO +
        ' dias (limite 14)\n' +
        'Os 2 últimos emails ao decisor não foram abertos (prefere Telefone)',
      comercial.LOBA_Risco_Motivos__c,
      'One reason per line, heaviest first'
    );
  }

  @IsTest
  static void shouldSaveBaixo0OnControlo_WhenBatchRuns() {
    LOBA_RiskRules.recordsOverride = LOBA_RiskTestData.riskRules();

    Test.startTest();
    Database.executeBatch(
      new LOBA_RiskScoringBatch(),
      LOBA_RiskScoringBatch.BATCH_SIZE
    );
    Test.stopTest();

    Opportunity controlo = risk(LOBA_TestDataFactory.OPP_CONTROLO);
    Assert.areEqual(0, controlo.LOBA_Risco_Score__c, 'Healthy deal');
    Assert.areEqual(
      LOBA_RiskScoringService.LEVEL_LOW,
      controlo.LOBA_Risco_Nivel__c,
      'Baixo'
    );
    Assert.isNull(controlo.LOBA_Risco_Motivos__c, 'No reasons');
  }

  @IsTest
  static void shouldClearRisk_WhenOpportunityIsClosed() {
    LOBA_RiskRules.recordsOverride = LOBA_RiskTestData.riskRules();
    Opportunity won = [
      SELECT Id
      FROM Opportunity
      WHERE IsWon = TRUE
      LIMIT 1
    ];
    won.LOBA_Risco_Score__c = 50;
    won.LOBA_Risco_Nivel__c = LOBA_RiskScoringService.LEVEL_MEDIUM;
    won.LOBA_Risco_Motivos__c = 'Motivo antigo';
    update won;

    Test.startTest();
    Database.executeBatch(
      new LOBA_RiskScoringBatch(),
      LOBA_RiskScoringBatch.BATCH_SIZE
    );
    Test.stopTest();

    Opportunity cleared = [
      SELECT LOBA_Risco_Score__c, LOBA_Risco_Nivel__c, LOBA_Risco_Motivos__c
      FROM Opportunity
      WHERE Id = :won.Id
    ];
    Assert.isNull(cleared.LOBA_Risco_Score__c, 'Score cleared');
    Assert.isNull(cleared.LOBA_Risco_Nivel__c, 'Level cleared');
    Assert.isNull(cleared.LOBA_Risco_Motivos__c, 'Reasons cleared');
  }

  @IsTest
  static void shouldScoreWithoutSaving_WhenActionIsCalled() {
    LOBA_RiskRules.recordsOverride = LOBA_RiskTestData.riskRules();
    LOBA_CalcularRisco.Request request = new LOBA_CalcularRisco.Request();
    request.opportunityId = opportunityId(LOBA_TestDataFactory.OPP_COMERCIAL);

    Test.startTest();
    List<LOBA_CalcularRisco.Response> responses = LOBA_CalcularRisco.calcular(
      new List<LOBA_CalcularRisco.Request>{ request }
    );
    Test.stopTest();

    Assert.areEqual(COMERCIAL_SCORE, responses[0].score, 'Score');
    Assert.areEqual(
      LOBA_RiskScoringService.LEVEL_HIGH,
      responses[0].nivel,
      'Level'
    );
    Assert.areEqual('A', responses[0].segmento, '150-room hotel');
    Assert.areEqual(
      10000,
      responses[0].valorMinimoAlerta.intValue(),
      'Alert minimum for A'
    );
    Assert.isNull(
      risk(LOBA_TestDataFactory.OPP_COMERCIAL).LOBA_Risco_Score__c,
      'Nothing saved'
    );
  }

  @IsTest
  static void shouldReturnEmptyResponse_WhenOpportunityIsGone() {
    Opportunity vazia = [
      SELECT Id
      FROM Opportunity
      WHERE Name = :LOBA_TestDataFactory.OPP_VAZIA
    ];
    delete vazia;
    LOBA_CalcularRisco.Request request = new LOBA_CalcularRisco.Request();
    request.opportunityId = vazia.Id;

    Test.startTest();
    List<LOBA_CalcularRisco.Response> responses = LOBA_CalcularRisco.calcular(
      new List<LOBA_CalcularRisco.Request>{ request }
    );
    Test.stopTest();

    Assert.areEqual(1, responses.size(), 'One response per request');
    Assert.isNull(responses[0].score, 'No score');
  }

  @IsTest
  static void shouldGiveSlideResult_WithDeployedRules() {
    LOBA_CalcularRisco.Request request = new LOBA_CalcularRisco.Request();
    request.opportunityId = opportunityId(LOBA_TestDataFactory.OPP_COMERCIAL);

    Test.startTest();
    List<LOBA_CalcularRisco.Response> responses = LOBA_CalcularRisco.calcular(
      new List<LOBA_CalcularRisco.Request>{ request }
    );
    Test.stopTest();

    // Guards the LOBA_Regra_Risco__mdt records: retune this test if the rules change on purpose.
    Assert.areEqual(
      COMERCIAL_SCORE,
      responses[0].score,
      'The slide example must stay Alto 60 with the deployed rules'
    );
  }

  @IsTest
  static void shouldScheduleDailyRun_WhenScheduled() {
    // The org's own "LOBA Risco diário" job may exist: schedule under a test name.
    String testJobName = LOBA_RiskScoringBatch.JOB_NAME + ' (teste)';

    Test.startTest();
    String jobId = LOBA_RiskScoringBatch.schedule(testJobName);
    Test.stopTest();

    CronTrigger job = [
      SELECT CronExpression, CronJobDetail.Name
      FROM CronTrigger
      WHERE Id = :jobId
    ];
    Assert.areEqual(
      LOBA_RiskScoringBatch.CRON_DAILY,
      job.CronExpression,
      'Every day at 06:30'
    );
    Assert.areEqual(testJobName, job.CronJobDetail.Name, 'Job name');
  }

  private static Id opportunityId(String name) {
    return [SELECT Id FROM Opportunity WHERE Name = :name LIMIT 1].Id;
  }

  @IsTest
  static void shouldLogTheDeal_WhenItsRiskCannotBeSaved() {
    LOBA_RiskRules.recordsOverride = LOBA_RiskTestData.riskRules();
    Opportunity comercial = [
      SELECT Id, AccountId
      FROM Opportunity
      WHERE Name = :LOBA_TestDataFactory.OPP_COMERCIAL
      LIMIT 1
    ];
    // LOBA_Conta_Com_Tipologia runs on every save: once the hotel loses its tipologia, no save of the deal passes.
    update new Account(
      Id = comercial.AccountId,
      LOBA_Tipo_Estabelecimento__c = null
    );

    Test.startTest();
    Integer saved = LOBA_RiskScoringService.scoreAndSave(
      new Set<Id>{ comercial.Id }
    );
    Test.stopTest();

    Assert.areEqual(0, saved, 'Blocked by the rule');
    // Only LOBA_Administrar_Falhas grants the log's fields, and no one holds it: read as system, as the other tests do.
    List<LOBA_Falha_Tecnica__c> failures = [
      SELECT LOBA_Operacao__c, LOBA_Registo_Id__c, LOBA_Codigo__c
      FROM LOBA_Falha_Tecnica__c
      WITH SYSTEM_MODE
    ];
    Assert.isFalse(failures.isEmpty(), 'The failure leaves a trace');
    for (LOBA_Falha_Tecnica__c failure : failures) {
      Assert.areEqual(LOBA_FalhasTecnicas.RISCO, failure.LOBA_Operacao__c);
      Assert.areEqual(
        String.valueOf(comercial.Id),
        failure.LOBA_Registo_Id__c,
        'The deal, not a null Id'
      );
      Assert.areEqual(
        'FIELD_CUSTOM_VALIDATION_EXCEPTION',
        failure.LOBA_Codigo__c
      );
    }
  }

  private static Opportunity risk(String name) {
    return [
      SELECT LOBA_Risco_Score__c, LOBA_Risco_Nivel__c, LOBA_Risco_Motivos__c
      FROM Opportunity
      WHERE Name = :name
      LIMIT 1
    ];
  }
}
