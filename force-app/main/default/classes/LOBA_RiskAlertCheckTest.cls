/**
 * Tests for LOBA_RiskAlertCheck: which action after an alert counts as treating it. Each test opens an alert
 * one hour ago on a quiet opportunity, then does one thing on it.
 */
@IsTest
private class LOBA_RiskAlertCheckTest {
  private static final String OPP_NAME = 'Teste Alerta';

  @TestSetup
  static void setup() {
    Account cafe = LOBA_TestDataFactory.newEstablishment(
      'Café Alerta',
      'Restauracao e bebidas',
      'Cafe'
    );
    insert cafe;
    insert LOBA_TestDataFactory.newOpportunity(
      OPP_NAME,
      cafe.Id,
      LOBA_TestDataFactory.RT_REPLACEMENT,
      'Qualificação',
      Date.today().addDays(30)
    );
  }

  @IsTest
  static void shouldFindActivity_WhenCallLoggedAfterAlert() {
    LOBA_Alerta__c alert = openAlert(null);
    insert LOBA_TestDataFactory.newTask(
      opportunity().Id,
      null,
      'Call',
      0,
      false
    );

    assertTreated(alert, LOBA_RiskAlertCheck.HOW_ACTIVITY);
  }

  @IsTest
  static void shouldIgnoreClientEmail_WhenReadAfterAlert() {
    LOBA_Alerta__c alert = openAlert(null);
    EmailMessage received = LOBA_TestDataFactory.newReceivedEmail(
      opportunity().Id,
      'Pedido',
      'Podem ligar-me?',
      0
    );
    received.Status = '1';
    insert received;

    assertNotTreated(alert);
  }

  @IsTest
  static void shouldFindNextStep_WhenTaskDueWithinSevenDays() {
    LOBA_Alerta__c alert = openAlert(null);
    insert openTask(3);

    assertTreated(alert, LOBA_RiskAlertCheck.HOW_NEXT_STEP);
  }

  @IsTest
  static void shouldIgnoreTask_WhenDueAfterSevenDays() {
    LOBA_Alerta__c alert = openAlert(null);
    insert openTask(10);

    assertNotTreated(alert);
  }

  @IsTest
  static void shouldFindActivity_WhenMeetingHeld() {
    LOBA_Alerta__c alert = openAlert(null);
    insert LOBA_TestDataFactory.newMeeting(opportunity().Id, null, 1);

    assertTreated(alert, LOBA_RiskAlertCheck.HOW_ACTIVITY);
  }

  @IsTest
  static void shouldFindStageChange_WhenStageMoves() {
    LOBA_Alerta__c alert = openAlert(null);
    Opportunity record = opportunity();
    record.StageName = 'Proposta';
    record.LOBA_Orcamento_Indicado__c = 10000;
    update record;

    assertTreated(alert, LOBA_RiskAlertCheck.HOW_STAGE);
  }

  @IsTest
  static void shouldFindClosed_WhenWon() {
    LOBA_Alerta__c alert = openAlert(null);
    Opportunity record = opportunity();
    record.StageName = 'Ganha';
    record.LOBA_Orcamento_Indicado__c = 10000;
    update record;

    assertTreated(alert, LOBA_RiskAlertCheck.HOW_CLOSED);
  }

  @IsTest
  static void shouldFindCloseDateFix_WhenItHadPassed() {
    LOBA_Alerta__c alert = openAlert(Date.today().addDays(-5));
    Opportunity record = opportunity();
    record.CloseDate = Date.today().addDays(20);
    update record;

    assertTreated(alert, LOBA_RiskAlertCheck.HOW_CLOSE_DATE);
  }

  @IsTest
  static void shouldIgnoreCloseDateChange_WhenItHadNotPassed() {
    LOBA_Alerta__c alert = openAlert(Date.today().addDays(30));
    Opportunity record = opportunity();
    record.CloseDate = Date.today().addDays(40);
    update record;

    assertNotTreated(alert);
  }

  @IsTest
  static void shouldFindDecisionMaker_WhenDecisorAdded() {
    LOBA_Alerta__c alert = openAlert(null);
    insert decisionMakerRole();

    assertTreated(alert, LOBA_RiskAlertCheck.HOW_DECISION_MAKER);
  }

  @IsTest
  static void shouldIgnoreAction_WhenDoneBeforeAlert() {
    LOBA_Alerta__c alert = openAlert(null);
    Task call = LOBA_TestDataFactory.newTask(
      opportunity().Id,
      null,
      'Call',
      0,
      false
    );
    insert call;
    Test.setCreatedDate(call.Id, Datetime.now().addHours(-2));

    assertNotTreated(alert);
  }

  @IsTest
  static void shouldPickEarliestAction_WhenSeveral() {
    LOBA_Alerta__c alert = openAlert(null);
    Task call = LOBA_TestDataFactory.newTask(
      opportunity().Id,
      null,
      'Call',
      0,
      false
    );
    insert call;
    Datetime callTime = Datetime.now().addMinutes(-30);
    Test.setCreatedDate(call.Id, callTime);
    insert decisionMakerRole();

    LOBA_RiskAlertCheck.Treatment treatment = LOBA_RiskAlertCheck.findTreatments(
        new List<LOBA_Alerta__c>{ reload(alert) }
      )
      .get(alert.Id);

    Assert.areEqual(
      LOBA_RiskAlertCheck.HOW_ACTIVITY,
      treatment.how,
      'The call came first'
    );
    Assert.areEqual(callTime, treatment.treatedAt, 'Time of the call');
  }

  @IsTest
  static void shouldMarkAlertTreated_WhenActionFound() {
    LOBA_Alerta__c alert = openAlert(null);
    insert LOBA_TestDataFactory.newTask(
      opportunity().Id,
      null,
      'Call',
      0,
      false
    );

    Test.startTest();
    Integer marked = LOBA_RiskAlertCheck.markTreated(
      new List<LOBA_Alerta__c>{ reload(alert) }
    );
    Test.stopTest();

    LOBA_Alerta__c saved = reload(alert);
    Assert.areEqual(1, marked, 'One alert treated');
    Assert.areEqual(
      LOBA_RiskAlertCheck.STATE_TREATED,
      saved.LOBA_Estado__c,
      'State'
    );
    Assert.areEqual(
      LOBA_RiskAlertCheck.HOW_ACTIVITY,
      saved.LOBA_Como_Tratado__c,
      'How'
    );
    Assert.isNotNull(saved.LOBA_Tratado_Em__c, 'When');
  }

  @IsTest
  static void shouldLeaveClosedAlert_WhenActionFound() {
    LOBA_Alerta__c alert = openAlert(null);
    update new LOBA_Alerta__c(
      Id = alert.Id,
      LOBA_Estado__c = LOBA_RiskAlertCheck.STATE_CLOSED
    );
    insert LOBA_TestDataFactory.newTask(
      opportunity().Id,
      null,
      'Call',
      0,
      false
    );

    Integer marked = LOBA_RiskAlertCheck.markTreated(
      new List<LOBA_Alerta__c>{ reload(alert) }
    );

    Assert.areEqual(0, marked, 'Only alerts Por tratar are marked');
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  /** Alert Por tratar created an hour ago, with the opportunity's stage and a close date snapshot. */
  private static LOBA_Alerta__c openAlert(Date closeDateAtAlert) {
    Opportunity record = opportunity();
    LOBA_Alerta__c alert = new LOBA_Alerta__c(
      LOBA_Oportunidade__c = record.Id,
      LOBA_Estado__c = LOBA_RiskAlertCheck.STATE_OPEN,
      LOBA_Fase_No_Alerta__c = record.StageName,
      LOBA_Fecho_No_Alerta__c = closeDateAtAlert ?? record.CloseDate
    );
    insert alert;
    Test.setCreatedDate(alert.Id, Datetime.now().addHours(-1));
    return reload(alert);
  }

  private static void assertTreated(LOBA_Alerta__c alert, String how) {
    LOBA_RiskAlertCheck.Treatment treatment = LOBA_RiskAlertCheck.findTreatments(
        new List<LOBA_Alerta__c>{ reload(alert) }
      )
      .get(alert.Id);
    Assert.isNotNull(treatment, 'Treated');
    Assert.areEqual(how, treatment.how, 'How it was treated');
  }

  private static void assertNotTreated(LOBA_Alerta__c alert) {
    Assert.isTrue(
      LOBA_RiskAlertCheck.findTreatments(
          new List<LOBA_Alerta__c>{ reload(alert) }
        )
        .isEmpty(),
      'Not treated'
    );
  }

  private static Task openTask(Integer dueInDays) {
    return new Task(
      WhatId = opportunity().Id,
      Subject = 'Ligar ao cliente',
      Status = 'Not Started',
      ActivityDate = Date.today().addDays(dueInDays)
    );
  }

  private static OpportunityContactRole decisionMakerRole() {
    Opportunity record = opportunity();
    Contact owner = LOBA_TestDataFactory.newContact(
      record.AccountId,
      'Dono Teste',
      'Telefone'
    );
    insert owner;
    return LOBA_TestDataFactory.newRole(record.Id, owner.Id, 'Decisor', true);
  }

  private static Opportunity opportunity() {
    return [
      SELECT Id, AccountId, StageName, CloseDate
      FROM Opportunity
      WHERE Name = :OPP_NAME
      LIMIT 1
    ];
  }

  private static LOBA_Alerta__c reload(LOBA_Alerta__c alert) {
    return [
      SELECT
        Id,
        CreatedDate,
        LOBA_Oportunidade__c,
        LOBA_Estado__c,
        LOBA_Fase_No_Alerta__c,
        LOBA_Fecho_No_Alerta__c,
        LOBA_Tratado_Em__c,
        LOBA_Como_Tratado__c
      FROM LOBA_Alerta__c
      WHERE Id = :alert.Id
    ];
  }
}
