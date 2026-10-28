/** Tests the platform adapter only inside the isolated Apex test transaction; no real outbound delivery occurs. */
@IsTest
private class LOBA_AlertaTransportTest {
  @TestSetup
  static void setup() {
    LOBA_TestDataFactory.createShowcases();
  }

  @IsTest
  static void shouldAcceptAValidNotificationOnlyInsideTheIsolatedTest() {
    User recipient = LOBA_TestDataFactory.createUser('Standard User', null);
    Opportunity deal = [
      SELECT Id
      FROM Opportunity
      WHERE Name = :LOBA_TestDataFactory.OPP_COMERCIAL
      WITH SYSTEM_MODE
    ];
    LOBA_Alerta__c saved = new LOBA_Alerta__c(
      LOBA_Oportunidade__c = deal.Id,
      LOBA_Estado__c = 'Por tratar',
      LOBA_Comercial__c = UserInfo.getUserId(),
      LOBA_Motivos__c = 'Aviso de teste'
    );
    insert as system saved;
    LOBA_Alerta__c alert = LOBA_AlertaEnvios.carregar(new Set<Id>{ saved.Id })
      .get(saved.Id);
    Test.startTest();
    LOBA_AlertaTransport.Resultado result = new LOBA_AlertaTransport()
      .notificar(alert, new Set<Id>{ recipient.Id });
    Test.stopTest();
    Assert.isTrue(
      result.aceite,
      'The valid platform call is accepted in the test transaction'
    );
    Assert.isNull(
      result.codigo,
      'Acceptance has no failure code and does not assert delivery'
    );
  }

  @IsTest
  static void shouldTranslateEmailAndNotificationResultsWithoutClaimingDelivery() {
    LOBA_AlertaTransport sender = new LOBA_AlertaTransport();
    Messaging.SingleEmailMessage message = new Messaging.SingleEmailMessage();
    message.setTargetObjectId(UserInfo.getUserId());
    message.setSubject('Teste isolado');
    message.setPlainTextBody('Teste');
    message.setSaveAsActivity(false);
    List<LOBA_AlertaTransport.Resultado> results = sender.emails(
      new List<Messaging.SingleEmailMessage>{ message }
    );
    Assert.areEqual(1, results.size());
    Assert.isNotNull(results[0].aceite, 'The API outcome is returned');
    LOBA_AlertaTransport.Resultado malformed = sender.notificar(
      null,
      new Set<Id>{ UserInfo.getUserId() }
    );
    Assert.isFalse(malformed.aceite, 'An exception is failure, never success');
    Assert.areEqual(StatusCode.UNKNOWN_EXCEPTION, malformed.codigo);
    List<LOBA_AlertaTransport.Resultado> invalid = sender.emails(
      new List<Messaging.SingleEmailMessage>{ null }
    );
    Assert.areEqual(1, invalid.size());
    Assert.isFalse(invalid[0].aceite, 'A rejected call maps to failure');
  }
}
