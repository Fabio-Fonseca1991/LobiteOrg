/**
 * Tests for the daily risk alerts (LOBA_RiskAlertService, LOBA_RiskAlertJob) on the showcase records. The
 * Comercial showcase scores Alto 60 (segment A, 45 000 €); the tests set its saved level as the batch would.
 */
@IsTest
private class LOBA_RiskAlertServiceTest {
  private static final Integer EMAIL_MINUTES = 360;
  private static final Integer ESCALATE_MINUTES = 1440;

  @TestSetup
  static void setup() {
    LOBA_TestDataFactory.createShowcases();
  }

  @IsTest
  static void shouldOpenAlert_WhenOpportunityIsAlto() {
    Opportunity comercial = markAlto(LOBA_TestDataFactory.OPP_COMERCIAL);

    Test.startTest();
    LOBA_RiskAlertService.Summary summary = LOBA_RiskAlertService.run();
    Test.stopTest();

    LOBA_Alerta__c alert = onlyAlert(comercial.Id);
    Assert.areEqual(1, summary.created, 'One alert');
    Assert.areEqual(
      LOBA_RiskAlertCheck.STATE_OPEN,
      alert.LOBA_Estado__c,
      'Por tratar'
    );
    Assert.areEqual(UserInfo.getUserId(), alert.LOBA_Comercial__c, 'Owner');
    Assert.areEqual(60, alert.LOBA_Score__c, 'Score');
    Assert.isTrue(
      alert.LOBA_Texto__c.startsWith('Oportunidade em risco (Alto, 60)\n'),
      alert.LOBA_Texto__c
    );
    Assert.areEqual(
      ESCALATE_MINUTES - EMAIL_MINUTES,
      ((alert.LOBA_Escalar_Em__c.getTime() - alert.LOBA_Email_Em__c.getTime()) /
        60000)
        .intValue(),
      'Escalation 24 h after the alert, email after 6 h'
    );
    Assert.areEqual(
      EMAIL_MINUTES,
      Math.round(
        (alert.LOBA_Email_Em__c.getTime() - alert.CreatedDate.getTime()) /
        60000.0
      ),
      'Email due 6 h after the alert (to the minute: CreatedDate has no milliseconds)'
    );
    Assert.areEqual('Proposta', alert.LOBA_Fase_No_Alerta__c, 'Stage snapshot');
    Assert.isNotNull(
      [SELECT LOBA_Ultimo_Alerta__c FROM Opportunity WHERE Id = :comercial.Id]
      .LOBA_Ultimo_Alerta__c,
      'Last alert stamped on the opportunity'
    );
  }

  @IsTest
  static void shouldNotDuplicate_WhenRunTwice() {
    Opportunity comercial = markAlto(LOBA_TestDataFactory.OPP_COMERCIAL);

    Test.startTest();
    LOBA_RiskAlertService.run();
    LOBA_RiskAlertService.Summary second = LOBA_RiskAlertService.run();
    Test.stopTest();

    Assert.areEqual(0, second.created, 'Already has an alert Por tratar');
    Assert.areEqual(1, alerts(comercial.Id).size(), 'Still one alert');
  }

  @IsTest
  static void shouldSkip_WhenAmountIsBlank() {
    Opportunity comercial = markAlto(LOBA_TestDataFactory.OPP_COMERCIAL);
    update new Opportunity(Id = comercial.Id, Amount = null);

    LOBA_RiskAlertService.Summary summary = LOBA_RiskAlertService.run();

    Assert.areEqual(0, summary.created, 'No amount, no alert');
  }

  @IsTest
  static void shouldSkip_WhenBelowSegmentMinimum() {
    Opportunity comercial = markAlto(LOBA_TestDataFactory.OPP_COMERCIAL);
    update new Opportunity(Id = comercial.Id, Amount = 9000);

    LOBA_RiskAlertService.Summary summary = LOBA_RiskAlertService.run();

    Assert.areEqual(0, summary.created, 'A alerts from 10 000 €');
  }

  @IsTest
  static void shouldWait_WhenTreatedThreeDaysAgo() {
    Opportunity comercial = markAlto(LOBA_TestDataFactory.OPP_COMERCIAL);
    insertTreatedAlert(comercial.Id, 3);

    LOBA_RiskAlertService.Summary summary = LOBA_RiskAlertService.run();

    Assert.areEqual(0, summary.created, 'Treated less than 7 days ago');
  }

  @IsTest
  static void shouldAlertAgain_WhenTreatedEightDaysAgo() {
    Opportunity comercial = markAlto(LOBA_TestDataFactory.OPP_COMERCIAL);
    insertTreatedAlert(comercial.Id, 8);

    LOBA_RiskAlertService.Summary summary = LOBA_RiskAlertService.run();

    Assert.areEqual(
      1,
      summary.created,
      'Still Alto a week after it was treated'
    );
  }

  @IsTest
  static void shouldCloseAlert_WhenNoLongerAlto() {
    Opportunity controlo = opportunity(LOBA_TestDataFactory.OPP_CONTROLO);
    insert openAlert(controlo);

    LOBA_RiskAlertService.Summary summary = LOBA_RiskAlertService.run();

    Assert.areEqual(1, summary.closed, 'Closed');
    Assert.areEqual(
      LOBA_RiskAlertCheck.STATE_CLOSED,
      alerts(controlo.Id)[0].LOBA_Estado__c,
      'Encerrado'
    );
  }

  @IsTest
  static void shouldMarkTreated_WhenRepCalledAfterAlert() {
    Opportunity comercial = markAlto(LOBA_TestDataFactory.OPP_COMERCIAL);
    LOBA_Alerta__c alert = openAlert(comercial);
    insert alert;
    Test.setCreatedDate(alert.Id, Datetime.now().addHours(-1));
    insert LOBA_TestDataFactory.newTask(comercial.Id, null, 'Call', 0, false);

    LOBA_RiskAlertService.Summary summary = LOBA_RiskAlertService.run();

    Assert.areEqual(1, summary.treated, 'The call treats it');
    Assert.areEqual(
      0,
      summary.created,
      'No new alert right after it was treated'
    );
  }

  @IsTest
  static void shouldQueueAlerts_WhenBatchFinishes() {
    LOBA_RiskRules.recordsOverride = LOBA_RiskTestData.riskRules();

    Test.startTest();
    Database.executeBatch(
      new LOBA_RiskScoringBatch(),
      LOBA_RiskScoringBatch.BATCH_SIZE
    );
    Test.stopTest();

    Assert.areEqual(
      1,
      [
        SELECT COUNT()
        FROM AsyncApexJob
        WHERE ApexClass.Name = 'LOBA_RiskAlertJob'
      ],
      'Alert job queued'
    );
  }

  @IsTest
  static void shouldOpenAlert_WhenJobRuns() {
    Opportunity comercial = markAlto(LOBA_TestDataFactory.OPP_COMERCIAL);

    Test.startTest();
    System.enqueueJob(new LOBA_RiskAlertJob());
    Test.stopTest();

    Assert.areEqual(1, alerts(comercial.Id).size(), 'Alert from the job');
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static Opportunity markAlto(String name) {
    LOBA_RiskRules.recordsOverride = LOBA_RiskTestData.riskRules();
    Opportunity record = opportunity(name);
    update new Opportunity(
      Id = record.Id,
      LOBA_Risco_Score__c = 60,
      LOBA_Risco_Nivel__c = LOBA_RiskScoringService.LEVEL_HIGH
    );
    return record;
  }

  private static LOBA_Alerta__c openAlert(Opportunity record) {
    return new LOBA_Alerta__c(
      LOBA_Oportunidade__c = record.Id,
      LOBA_Estado__c = LOBA_RiskAlertCheck.STATE_OPEN,
      LOBA_Fase_No_Alerta__c = record.StageName,
      LOBA_Fecho_No_Alerta__c = record.CloseDate
    );
  }

  private static void insertTreatedAlert(Id opportunityId, Integer daysAgo) {
    insert new LOBA_Alerta__c(
      LOBA_Oportunidade__c = opportunityId,
      LOBA_Estado__c = LOBA_RiskAlertCheck.STATE_TREATED,
      LOBA_Tratado_Em__c = Datetime.now().addDays(-daysAgo),
      LOBA_Como_Tratado__c = LOBA_RiskAlertCheck.HOW_ACTIVITY
    );
  }

  private static Opportunity opportunity(String name) {
    return [
      SELECT Id, StageName, CloseDate
      FROM Opportunity
      WHERE Name = :name
      LIMIT 1
    ];
  }

  private static List<LOBA_Alerta__c> alerts(Id opportunityId) {
    return [
      SELECT
        Id,
        CreatedDate,
        LOBA_Estado__c,
        LOBA_Comercial__c,
        LOBA_Score__c,
        LOBA_Texto__c,
        LOBA_Email_Em__c,
        LOBA_Escalar_Em__c,
        LOBA_Fase_No_Alerta__c
      FROM LOBA_Alerta__c
      WHERE LOBA_Oportunidade__c = :opportunityId
    ];
  }

  private static LOBA_Alerta__c onlyAlert(Id opportunityId) {
    List<LOBA_Alerta__c> found = alerts(opportunityId);
    Assert.areEqual(1, found.size(), 'One alert on the opportunity');
    return found[0];
  }
}
