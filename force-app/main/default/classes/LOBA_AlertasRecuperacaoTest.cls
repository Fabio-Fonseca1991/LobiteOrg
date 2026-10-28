/** Acceptance, partial outcomes, state persistence and authorized recovery; all workflow sends use a fake. */
@IsTest
private class LOBA_AlertasRecuperacaoTest {
  @TestSetup
  static void setup() {
    LOBA_TestDataFactory.createShowcases();
  }

  @IsTest
  static void shouldNotRecoverAnOldFailureAfterANormalAttemptSucceeded() {
    User admin = operator();
    LOBA_Alerta__c alert = openAlert(null);
    LOBA_AlertaTestTransport fake = transport();
    fake.falharEmails = true;
    Assert.areEqual(LOBA_AvancarAlerta.RESULT_FAILED, step(alert.Id, 'Email'));
    Id failureId = failures()[0].Id;
    fake.falharEmails = false;
    Assert.areEqual(LOBA_AvancarAlerta.RESULT_SENT, step(alert.Id, 'Email'));
    System.runAs(admin) {
      Assert.isTrue(
        LOBA_RecuperarAlertas.recuperar(new List<Id>{ failureId })[0].resolvida
      );
    }
    Assert.areEqual(
      2,
      fake.emailCalls,
      'Initial failure and later normal success; recovery does not send a third email'
    );
  }

  @IsTest
  static void shouldCompleteForOneGroupMemberAndRetainOtherFailures() {
    User admin = operator();
    User first = LOBA_TestDataFactory.createUser('Standard User', null);
    User second = LOBA_TestDataFactory.createUser('Standard User', null);
    Group managers = [
      SELECT Id
      FROM Group
      WHERE DeveloperName = :LOBA_AvancarAlerta.MANAGERS_GROUP
      WITH SYSTEM_MODE
    ];
    System.runAs(new User(Id = UserInfo.getUserId())) {
      insert new List<GroupMember>{
        new GroupMember(GroupId = managers.Id, UserOrGroupId = first.Id),
        new GroupMember(GroupId = managers.Id, UserOrGroupId = second.Id)
      };
    }
    LOBA_Alerta__c alert = openAlert(null);
    LOBA_AlertaTestTransport fake = transport();
    fake.falharDestinatarios.add(second.Id);
    fake.falharNotificacoes = true;
    Assert.areEqual(
      LOBA_AvancarAlerta.RESULT_SENT,
      step(alert.Id, 'Escalar'),
      'One group member accepting one channel is sufficient'
    );
    Assert.isNotNull(reload(alert.Id).LOBA_Escalado_Em__c);
    LOBA_Falha_Tecnica__c failedEmail;
    for (LOBA_Falha_Tecnica__c failure : failures()) {
      if (
        failure.LOBA_Canal__c == 'Email' &&
        failure.LOBA_Destinatario_Id__c == String.valueOf(second.Id)
      )
        failedEmail = failure;
    }
    Assert.isNotNull(
      failedEmail,
      'The other member remains recoverable separately'
    );
    Integer originalTargets = fake.emailTargets.size();
    fake.falharDestinatarios.clear();
    System.runAs(admin) {
      Assert.isTrue(
        LOBA_RecuperarAlertas.recuperar(new List<Id>{ failedEmail.Id })[0]
          .resolvida
      );
    }
    Assert.areEqual(
      originalTargets + 1,
      fake.emailTargets.size(),
      'Only the failed recipient gets another email'
    );
    Assert.areEqual(second.Id, fake.emailTargets[fake.emailTargets.size() - 1]);
    Assert.areEqual(
      1,
      fake.notificationCalls,
      'The recovery request selected email only'
    );
  }

  @IsTest
  static void shouldKeepStampEmptyWhenEveryChannelFails() {
    LOBA_Alerta__c alert = openAlert(UserInfo.getUserId());
    LOBA_AlertaTestTransport fake = transport();
    fake.falharEmails = true;
    fake.falharNotificacoes = true;
    Assert.areEqual(
      LOBA_AvancarAlerta.RESULT_FAILED,
      step(alert.Id, 'Escalar')
    );
    Assert.isNull(reload(alert.Id).LOBA_Escalado_Em__c, 'No success timestamp');
    List<LOBA_Falha_Tecnica__c> failures = failures();
    Assert.areEqual(
      2,
      failures.size(),
      'Email and bell failures are separately recoverable'
    );
    for (LOBA_Falha_Tecnica__c failure : failures) {
      Assert.areEqual(
        String.valueOf(UserInfo.getUserId()),
        failure.LOBA_Destinatario_Id__c
      );
      Assert.areEqual('Escalar', failure.LOBA_Passo__c);
      Assert.areEqual(String.valueOf(alert.Id), failure.LOBA_Registo_Id__c);
    }
    Assert.areEqual(
      0,
      Limits.getEmailInvocations(),
      'Fake performed no platform sends'
    );
  }

  @IsTest
  static void shouldCompleteWithTheBellAndRecoverOnlyTheFailedEmail() {
    User admin = operator();
    LOBA_Alerta__c alert = openAlert(UserInfo.getUserId());
    LOBA_AlertaTestTransport fake = transport();
    fake.falharEmails = true;
    Assert.areEqual(LOBA_AvancarAlerta.RESULT_SENT, step(alert.Id, 'Escalar'));
    Datetime stamp = reload(alert.Id).LOBA_Escalado_Em__c;
    Assert.isNotNull(stamp, 'One accepted notice is sufficient');
    List<LOBA_Falha_Tecnica__c> failures = failures();
    Assert.areEqual(1, failures.size());
    Assert.areEqual('Email', failures[0].LOBA_Canal__c);
    fake.falharEmails = false;
    System.runAs(admin) {
      Assert.isTrue(
        LOBA_RecuperarAlertas.recuperar(new List<Id>{ failures[0].Id })[0]
          .resolvida
      );
      Assert.isTrue(
        LOBA_RecuperarAlertas.recuperar(new List<Id>{ failures[0].Id })[0]
          .resolvida
      );
    }
    Assert.areEqual(
      2,
      fake.emailCalls,
      'Only the failed email was retried once'
    );
    Assert.areEqual(1, fake.notificationCalls, 'Accepted bell is never resent');
    Assert.areEqual(
      stamp,
      reload(alert.Id).LOBA_Escalado_Em__c,
      'Original completion time remains'
    );
    Assert.areEqual(
      LOBA_AvancarAlerta.RESULT_ALREADY_SENT,
      step(alert.Id, 'Escalar')
    );
  }

  @IsTest
  static void shouldCompleteWithEmailAndRecoverOnlyTheFailedBell() {
    User admin = operator();
    LOBA_Alerta__c alert = openAlert(UserInfo.getUserId());
    LOBA_AlertaTestTransport fake = transport();
    fake.falharNotificacoes = true;
    Assert.areEqual(LOBA_AvancarAlerta.RESULT_SENT, step(alert.Id, 'Escalar'));
    LOBA_Falha_Tecnica__c failure = failures()[0];
    Assert.areEqual('Notificacao', failure.LOBA_Canal__c);
    fake.falharNotificacoes = false;
    System.runAs(admin) {
      Assert.isTrue(
        LOBA_RecuperarAlertas.recuperar(new List<Id>{ failure.Id })[0].resolvida
      );
    }
    Assert.areEqual(1, fake.emailCalls);
    Assert.areEqual(2, fake.notificationCalls);
  }

  @IsTest
  static void shouldLogExceptionsAndLeaveEmailUnstamped() {
    LOBA_Alerta__c alert = openAlert(null);
    LOBA_AlertaTestTransport fake = transport();
    fake.lancarEmails = true;
    Assert.areEqual(LOBA_AvancarAlerta.RESULT_FAILED, step(alert.Id, 'Email'));
    Assert.isNull(reload(alert.Id).LOBA_Email_Enviado_Em__c);
    Assert.areEqual('UNKNOWN_EXCEPTION', failures()[0].LOBA_Codigo__c);
    fake.lancarEmails = false;
    fake.lancarNotificacoes = true;
    update as system new LOBA_Alerta__c(
      Id = alert.Id,
      LOBA_Gestor__c = UserInfo.getUserId()
    );
    Assert.areEqual(
      LOBA_AvancarAlerta.RESULT_SENT,
      step(alert.Id, 'Escalar'),
      'Email acceptance suffices despite notification exception'
    );
    Assert.areEqual(2, failures().size());
  }

  @IsTest
  static void shouldDeduplicateInputsAndRejectUnknownSteps() {
    LOBA_Alerta__c alert = openAlert(null);
    LOBA_AlertaTestTransport fake = transport();
    LOBA_AvancarAlerta.Request request = request(alert.Id, 'Email');
    List<LOBA_AvancarAlerta.Response> responses = LOBA_AvancarAlerta.avancar(
      new List<LOBA_AvancarAlerta.Request>{ request, request }
    );
    Assert.areEqual(2, responses.size());
    Assert.areEqual(responses[0].resultado, responses[1].resultado);
    Assert.areEqual(
      1,
      fake.emailTargets.size(),
      'Duplicate input does not duplicate delivery'
    );
    Assert.areEqual(
      LOBA_AvancarAlerta.RESULT_FAILED,
      step(alert.Id, 'Surprise')
    );
    Assert.areEqual(
      1,
      fake.emailCalls,
      'Unknown steps do not default to Email'
    );
    Assert.areEqual(0, LOBA_AvancarAlerta.avancar(null).size());
    Assert.areEqual(
      LOBA_AvancarAlerta.RESULT_FAILED,
      LOBA_AvancarAlerta.avancar(
          new List<LOBA_AvancarAlerta.Request>{ null }
        )[0]
        .resultado
    );
  }

  @IsTest
  static void shouldFailWithoutAnActiveDestination() {
    LOBA_Alerta__c alert = openAlert(null);
    update as system new LOBA_Alerta__c(
      Id = alert.Id,
      LOBA_Comercial__c = null
    );
    LOBA_AlertaTestTransport fake = transport();
    Assert.areEqual(LOBA_AvancarAlerta.RESULT_FAILED, step(alert.Id, 'Email'));
    Assert.isNull(reload(alert.Id).LOBA_Email_Enviado_Em__c);
    Assert.areEqual(0, fake.emailCalls);
    Assert.isNull(failures()[0].LOBA_Destinatario_Id__c);
  }

  @IsTest
  static void shouldPersistStateFailureAndNeverResendToRepairAStamp() {
    User admin = operator();
    LOBA_Alerta__c alert = openAlert(null);
    LOBA_AlertaTestTransport fake = transport();
    Datetime acceptedAt = Datetime.now().addMinutes(-5);
    LOBA_FalhasTecnicas.Falha failure = LOBA_AlertaEnvios.falha(
      new LOBA_AlertaEnvios.Entrega(alert.Id, 'Email', null, 'Estado'),
      StatusCode.FIELD_CUSTOM_VALIDATION_EXCEPTION
    );
    failure.aceiteEm = acceptedAt;
    LOBA_FalhasTecnicas.registar(
      new List<LOBA_FalhasTecnicas.Falha>{ failure }
    );
    Id failureId = failures()[0].Id;
    Assert.areEqual(
      LOBA_AvancarAlerta.RESULT_STATE_PENDING,
      step(alert.Id, 'Email')
    );
    System.runAs(admin) {
      Assert.isTrue(
        LOBA_RecuperarAlertas.recuperar(new List<Id>{ failureId })[0].resolvida
      );
    }
    Assert.areEqual(
      0,
      fake.emailCalls,
      'A known acceptance repairs only the timestamp'
    );
    Assert.areEqual(acceptedAt, reload(alert.Id).LOBA_Email_Enviado_Em__c);
  }

  @IsTest
  static void shouldObserveFailureToSaveTheCompletionStamp() {
    LOBA_Alerta__c alert = openAlert(null);
    LOBA_AlertaTestTransport fake = transport();
    fake.apagarAlerta = alert.Id;
    Assert.areEqual(
      LOBA_AvancarAlerta.RESULT_STATE_PENDING,
      step(alert.Id, 'Email')
    );
    LOBA_Falha_Tecnica__c failure = failures()[0];
    Assert.areEqual(
      LOBA_FalhasTecnicas.ALERTA_ESTADO,
      failure.LOBA_Operacao__c
    );
    Assert.isNotNull(
      failure.LOBA_Aceite_Em__c,
      'Known acceptance survives a partial stamp failure'
    );
  }

  @IsTest
  static void shouldRefuseSalesRecoveryAndNotSendAfterTreatment() {
    User rep = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    User admin = operator();
    LOBA_Alerta__c alert = openAlert(null);
    LOBA_AlertaTestTransport fake = transport();
    fake.falharEmails = true;
    step(alert.Id, 'Email');
    Id failureId = failures()[0].Id;
    Boolean denied = false;
    System.runAs(rep) {
      try {
        LOBA_RecuperarAlertas.recuperar(new List<Id>{ failureId });
      } catch (LOBA_RecuperarAlertas.RecoveryException expected) {
        denied = true;
      }
    }
    Assert.isTrue(denied);
    update as system new LOBA_Alerta__c(
      Id = alert.Id,
      LOBA_Estado__c = 'Tratado'
    );
    fake.falharEmails = false;
    System.runAs(admin) {
      Assert.isFalse(
        LOBA_RecuperarAlertas.recuperar(new List<Id>{ failureId })[0].resolvida
      );
    }
    Assert.areEqual(1, fake.emailCalls, 'Treatment suppresses stale recovery');
  }

  @IsTest
  static void shouldRefuseAChangedOriginalDestination() {
    User admin = operator();
    User oldManager = LOBA_TestDataFactory.createUser('Standard User', null);
    LOBA_Alerta__c alert = openAlert(oldManager.Id);
    LOBA_AlertaTestTransport fake = transport();
    fake.falharEmails = true;
    step(alert.Id, 'Escalar');
    Id failureId = failures()[0].Id;
    update as system new LOBA_Alerta__c(
      Id = alert.Id,
      LOBA_Gestor__c = UserInfo.getUserId()
    );
    fake.falharEmails = false;
    System.runAs(admin) {
      Assert.isFalse(
        LOBA_RecuperarAlertas.recuperar(new List<Id>{ failureId })[0].resolvida
      );
    }
    Assert.areEqual(
      1,
      fake.emailCalls,
      'Recovery cannot silently substitute a new manager'
    );
  }

  @IsTest
  static void shouldResolveOtherOpenCopiesOfAnAcceptedChannel() {
    User admin = operator();
    LOBA_Alerta__c alert = openAlert(null);
    LOBA_AlertaTestTransport fake = transport();
    fake.falharEmails = true;
    step(alert.Id, 'Email');
    step(alert.Id, 'Email');
    List<LOBA_Falha_Tecnica__c> copies = failures();
    Assert.areEqual(2, copies.size());
    fake.falharEmails = false;
    System.runAs(admin) {
      Assert.isTrue(
        LOBA_RecuperarAlertas.recuperar(new List<Id>{ copies[0].Id })[0]
          .resolvida
      );
      Assert.isTrue(
        LOBA_RecuperarAlertas.recuperar(new List<Id>{ copies[1].Id })[0]
          .resolvida
      );
    }
    Assert.areEqual(
      3,
      fake.emailCalls,
      'Two failures, one recovery; the second diagnosis is not a second resend'
    );
    Assert.isNotNull(reload(alert.Id).LOBA_Email_Enviado_Em__c);
  }

  @IsTest
  static void shouldHandleBothStepsInOneBatchWithOneAlertWrite() {
    LOBA_Alerta__c alert = openAlert(UserInfo.getUserId());
    LOBA_AlertaTestTransport fake = transport();
    List<LOBA_AvancarAlerta.Response> results = LOBA_AvancarAlerta.avancar(
      new List<LOBA_AvancarAlerta.Request>{
        request(alert.Id, 'Email'),
        request(alert.Id, 'Escalar')
      }
    );
    for (LOBA_AvancarAlerta.Response result : results)
      Assert.areEqual(LOBA_AvancarAlerta.RESULT_SENT, result.resultado);
    Assert.isNotNull(reload(alert.Id).LOBA_Email_Enviado_Em__c);
    Assert.isNotNull(reload(alert.Id).LOBA_Escalado_Em__c);
    Assert.areEqual(1, fake.emailCalls, 'Emails are dispatched together');
    Assert.areEqual(2, fake.emailTargets.size());
  }

  private static LOBA_AlertaTestTransport transport() {
    LOBA_AlertaTestTransport fake = new LOBA_AlertaTestTransport();
    LOBA_AlertaEnvios.transport = fake;
    return fake;
  }
  private static User operator() {
    return LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Administrar_Falhas'
    );
  }
  private static LOBA_Alerta__c openAlert(Id managerId) {
    Opportunity deal = [
      SELECT Id, StageName, CloseDate
      FROM Opportunity
      WHERE Name = :LOBA_TestDataFactory.OPP_COMERCIAL
      WITH SYSTEM_MODE
    ];
    LOBA_Alerta__c alert = new LOBA_Alerta__c(
      LOBA_Oportunidade__c = deal.Id,
      LOBA_Estado__c = 'Por tratar',
      LOBA_Comercial__c = UserInfo.getUserId(),
      LOBA_Gestor__c = managerId,
      LOBA_Motivos__c = 'Sem atividade',
      LOBA_Texto__c = 'Alerta de teste',
      LOBA_Fase_No_Alerta__c = deal.StageName,
      LOBA_Fecho_No_Alerta__c = deal.CloseDate
    );
    insert as system alert;
    return alert;
  }
  private static LOBA_AvancarAlerta.Request request(Id id, String step) {
    LOBA_AvancarAlerta.Request request = new LOBA_AvancarAlerta.Request();
    request.alertaId = id;
    request.passo = step;
    return request;
  }
  private static String step(Id id, String step) {
    return LOBA_AvancarAlerta.avancar(
        new List<LOBA_AvancarAlerta.Request>{ request(id, step) }
      )[0]
      .resultado;
  }
  private static LOBA_Alerta__c reload(Id id) {
    return [
      SELECT LOBA_Email_Enviado_Em__c, LOBA_Escalado_Em__c
      FROM LOBA_Alerta__c
      WHERE Id = :id
      WITH SYSTEM_MODE
    ];
  }
  private static List<LOBA_Falha_Tecnica__c> failures() {
    return [
      SELECT
        Id,
        LOBA_Canal__c,
        LOBA_Destinatario_Id__c,
        LOBA_Passo__c,
        LOBA_Registo_Id__c,
        LOBA_Codigo__c,
        LOBA_Operacao__c,
        LOBA_Aceite_Em__c
      FROM LOBA_Falha_Tecnica__c
      WITH SYSTEM_MODE
      ORDER BY CreatedDate, Id
    ];
  }
}
