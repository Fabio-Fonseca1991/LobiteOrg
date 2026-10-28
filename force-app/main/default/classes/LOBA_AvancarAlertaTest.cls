/**
 * Tests for the alert ladder steps (LOBA_AvancarAlerta) on an alert opened on the Comercial showcase.
 */
@IsTest
private class LOBA_AvancarAlertaTest {
  @TestSetup
  static void setup() {
    LOBA_TestDataFactory.createShowcases();
  }

  @IsTest
  static void shouldEmailRep_WhenStillOpen() {
    LOBA_Alerta__c alert = openAlert(null);

    Test.startTest();
    String result = step(alert, LOBA_AvancarAlerta.STEP_EMAIL);
    Test.stopTest();

    Assert.areEqual(LOBA_AvancarAlerta.RESULT_SENT, result, 'Sent');
    Assert.areEqual(1, LOBA_AlertaEnvios.sentEmails.size(), 'One email');
    Messaging.SingleEmailMessage email = LOBA_AlertaEnvios.sentEmails[0];
    Assert.areEqual(
      UserInfo.getUserId(),
      email.getTargetObjectId(),
      'To the rep'
    );
    Assert.isTrue(
      email.getSubject().startsWith('ALERTA: oportunidade em risco · '),
      email.getSubject()
    );
    Assert.isNotNull(
      reload(alert).LOBA_Email_Enviado_Em__c,
      'Email time stamped'
    );
  }

  @IsTest
  static void shouldNotEmail_WhenTreatedMeanwhile() {
    LOBA_Alerta__c alert = openAlert(null);
    Test.setCreatedDate(alert.Id, Datetime.now().addHours(-1));
    insert LOBA_TestDataFactory.newTask(
      alert.LOBA_Oportunidade__c,
      null,
      'Call',
      0,
      false
    );

    String result = step(alert, LOBA_AvancarAlerta.STEP_EMAIL);

    Assert.areEqual(
      LOBA_AvancarAlerta.RESULT_TREATED,
      result,
      'The call treated it'
    );
    Assert.isTrue(LOBA_AlertaEnvios.sentEmails.isEmpty(), 'No email');
    Assert.areEqual(
      LOBA_RiskAlertCheck.STATE_TREATED,
      reload(alert).LOBA_Estado__c,
      'Marked Tratado'
    );
  }

  @IsTest
  static void shouldNotEmailTwice_WhenStepRepeats() {
    LOBA_Alerta__c alert = openAlert(null);
    step(alert, LOBA_AvancarAlerta.STEP_EMAIL);

    String second = step(alert, LOBA_AvancarAlerta.STEP_EMAIL);

    Assert.areEqual(
      LOBA_AvancarAlerta.RESULT_ALREADY_SENT,
      second,
      'Already sent'
    );
    Assert.areEqual(1, LOBA_AlertaEnvios.sentEmails.size(), 'Still one email');
  }

  @IsTest
  static void shouldEscalateToManager_WhenRepHasOne() {
    User manager = LOBA_TestDataFactory.createUser('Standard User', null);
    LOBA_Alerta__c alert = openAlert(manager.Id);

    String result = step(alert, LOBA_AvancarAlerta.STEP_ESCALATE);

    Assert.areEqual(LOBA_AvancarAlerta.RESULT_SENT, result, 'Escalated');
    Assert.areEqual(1, LOBA_AlertaEnvios.sentEmails.size(), 'One email');
    Assert.areEqual(
      manager.Id,
      LOBA_AlertaEnvios.sentEmails[0].getTargetObjectId(),
      'To the manager'
    );
    Assert.isTrue(
      LOBA_AlertaEnvios.sentEmails[0]
        .getSubject()
        .startsWith('ALERTA escalado: '),
      LOBA_AlertaEnvios.sentEmails[0].getSubject()
    );
    Assert.isNotNull(
      reload(alert).LOBA_Escalado_Em__c,
      'Escalation time stamped'
    );
  }

  @IsTest
  static void shouldEscalateToGroup_WhenRepHasNoManager() {
    User first = LOBA_TestDataFactory.createUser('Standard User', null);
    User second = LOBA_TestDataFactory.createUser('Standard User', null);
    addToManagersGroup(new List<User>{ first, second });
    LOBA_Alerta__c alert = openAlert(null);

    step(alert, LOBA_AvancarAlerta.STEP_ESCALATE);

    Set<Id> targets = new Set<Id>();
    for (Messaging.SingleEmailMessage email : LOBA_AlertaEnvios.sentEmails) {
      targets.add(email.getTargetObjectId());
    }
    Set<Id> members = new Set<Id>();
    for (GroupMember member : [
      SELECT UserOrGroupId
      FROM GroupMember
      WHERE Group.DeveloperName = :LOBA_AvancarAlerta.MANAGERS_GROUP
    ]) {
      members.add(member.UserOrGroupId);
    }
    Assert.isTrue(
      targets.containsAll(new Set<Id>{ first.Id, second.Id }),
      'The new members'
    );
    Assert.areEqual(members, targets, 'Every member of LOBA Gestores, once');
  }

  @IsTest
  static void shouldEmailOnce_WhenRepIsOwnManager() {
    LOBA_Alerta__c alert = openAlert(UserInfo.getUserId());

    step(alert, LOBA_AvancarAlerta.STEP_ESCALATE);

    Assert.areEqual(
      1,
      LOBA_AlertaEnvios.sentEmails.size(),
      'One email per person'
    );
  }

  @IsTest
  static void shouldDoNothing_WhenAlertIsClosed() {
    LOBA_Alerta__c alert = openAlert(null);
    update new LOBA_Alerta__c(
      Id = alert.Id,
      LOBA_Estado__c = LOBA_RiskAlertCheck.STATE_CLOSED
    );

    String result = step(alert, LOBA_AvancarAlerta.STEP_ESCALATE);

    Assert.areEqual(LOBA_AvancarAlerta.RESULT_CLOSED, result, 'Closed');
    Assert.isTrue(LOBA_AlertaEnvios.sentEmails.isEmpty(), 'No email');
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static LOBA_Alerta__c openAlert(Id managerId) {
    LOBA_AlertaEnvios.transport = new LOBA_AlertaTestTransport();
    Opportunity comercial = [
      SELECT Id, StageName, CloseDate
      FROM Opportunity
      WHERE Name = :LOBA_TestDataFactory.OPP_COMERCIAL
      LIMIT 1
    ];
    LOBA_Alerta__c alert = new LOBA_Alerta__c(
      LOBA_Oportunidade__c = comercial.Id,
      LOBA_Estado__c = LOBA_RiskAlertCheck.STATE_OPEN,
      LOBA_Comercial__c = UserInfo.getUserId(),
      LOBA_Gestor__c = managerId,
      LOBA_Motivos__c = 'Sem atividade há 23 dias (limite 14)',
      LOBA_Texto__c = 'Oportunidade em risco (Alto, 60)\nTeste',
      LOBA_Fase_No_Alerta__c = comercial.StageName,
      LOBA_Fecho_No_Alerta__c = comercial.CloseDate
    );
    insert alert;
    return alert;
  }

  private static String step(LOBA_Alerta__c alert, String passo) {
    LOBA_AvancarAlerta.Request request = new LOBA_AvancarAlerta.Request();
    request.alertaId = alert.Id;
    request.passo = passo;
    return LOBA_AvancarAlerta.avancar(
        new List<LOBA_AvancarAlerta.Request>{ request }
      )[0]
      .resultado;
  }

  private static void addToManagersGroup(List<User> users) {
    Group managers = [
      SELECT Id
      FROM Group
      WHERE DeveloperName = :LOBA_AvancarAlerta.MANAGERS_GROUP
    ];
    List<GroupMember> members = new List<GroupMember>();
    for (User member : users) {
      members.add(
        new GroupMember(GroupId = managers.Id, UserOrGroupId = member.Id)
      );
    }
    System.runAs(new User(Id = UserInfo.getUserId())) {
      insert members;
    }
  }

  private static LOBA_Alerta__c reload(LOBA_Alerta__c alert) {
    return [
      SELECT LOBA_Estado__c, LOBA_Email_Enviado_Em__c, LOBA_Escalado_Em__c
      FROM LOBA_Alerta__c
      WHERE Id = :alert.Id
    ];
  }
}
