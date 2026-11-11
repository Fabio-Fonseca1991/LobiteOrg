/**
 * Tests for "Marcar como tratado" (LOBA_MarcarAlertaTratado).
 */
@IsTest
private class LOBA_MarcarAlertaTratadoTest {
  private static final String OPP_NAME = 'Teste Marcar';
  private static final String NOTE = 'Cliente de férias até dia 20, volto a ligar dia 21.';

  @TestSetup
  static void setup() {
    Account cafe = LOBA_TestDataFactory.newEstablishment(
      'Café Marcar',
      'Restauracao e bebidas',
      'Cafe'
    );
    insert cafe;
    Opportunity record = LOBA_TestDataFactory.newOpportunity(
      OPP_NAME,
      cafe.Id,
      LOBA_TestDataFactory.RT_REPLACEMENT,
      'Qualificação',
      Date.today().addDays(30)
    );
    insert record;
    insert new LOBA_Alerta__c(
      LOBA_Oportunidade__c = record.Id,
      LOBA_Estado__c = LOBA_RiskAlertCheck.STATE_OPEN
    );
  }

  @IsTest
  static void shouldMarkOpenAlert_WhenNoteGiven() {
    Test.startTest();
    String message = mark(NOTE);
    Test.stopTest();

    LOBA_Alerta__c alert = alert();
    Assert.areEqual(LOBA_MarcarAlertaTratado.MESSAGE_DONE, message, 'Message');
    Assert.areEqual(
      LOBA_RiskAlertCheck.STATE_TREATED,
      alert.LOBA_Estado__c,
      'Tratado'
    );
    Assert.areEqual(
      LOBA_RiskAlertCheck.HOW_MARKED,
      alert.LOBA_Como_Tratado__c,
      'How'
    );
    Assert.areEqual(NOTE, alert.LOBA_Nota__c, 'Note kept');
    Assert.isNotNull(alert.LOBA_Tratado_Em__c, 'When');
  }

  @IsTest
  static void shouldSayNoAlert_WhenNoneOpen() {
    mark(NOTE);

    String second = mark('Outra nota.');

    Assert.areEqual(
      LOBA_MarcarAlertaTratado.MESSAGE_NONE,
      second,
      'Nothing left to treat'
    );
  }

  @IsTest
  static void shouldAskForNote_WhenBlank() {
    String message = mark('  ');

    Assert.areEqual(
      LOBA_MarcarAlertaTratado.MESSAGE_NO_NOTE,
      message,
      'Note required'
    );
    Assert.areEqual(
      LOBA_RiskAlertCheck.STATE_OPEN,
      alert().LOBA_Estado__c,
      'Unchanged'
    );
  }

  @IsTest
  static void shouldLetRepMark_WhenHeCanSeeTheDeal() {
    User rep = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    Id opportunityId = opportunityId();
    String message;

    System.runAs(rep) {
      message = mark(opportunityId, NOTE);
    }

    Assert.areEqual(
      LOBA_MarcarAlertaTratado.MESSAGE_DONE,
      message,
      'A rep with LOBA_Agentes_Vendas can mark it'
    );
    Assert.areEqual(
      LOBA_RiskAlertCheck.STATE_TREATED,
      alert().LOBA_Estado__c,
      'Tratado'
    );
  }

  @IsTest
  static void shouldRefuse_WhenUserCannotReadOpportunities() {
    User outsider = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      null
    );
    Id opportunityId = opportunityId();
    String message;

    System.runAs(outsider) {
      message = mark(opportunityId, NOTE);
    }

    Assert.areEqual(
      LOBA_MarcarAlertaTratado.MESSAGE_NO_ACCESS,
      message,
      'No access'
    );
    Assert.areEqual(
      LOBA_RiskAlertCheck.STATE_OPEN,
      alert().LOBA_Estado__c,
      'Unchanged'
    );
  }

  private static String mark(String note) {
    return mark(opportunityId(), note);
  }

  private static String mark(Id opportunityId, String note) {
    LOBA_MarcarAlertaTratado.Request request = new LOBA_MarcarAlertaTratado.Request();
    request.opportunityId = opportunityId;
    request.nota = note;
    return LOBA_MarcarAlertaTratado.marcar(
        new List<LOBA_MarcarAlertaTratado.Request>{ request }
      )[0]
      .mensagem;
  }

  private static Id opportunityId() {
    return [SELECT Id FROM Opportunity WHERE Name = :OPP_NAME LIMIT 1].Id;
  }

  private static LOBA_Alerta__c alert() {
    return [
      SELECT
        LOBA_Estado__c,
        LOBA_Como_Tratado__c,
        LOBA_Nota__c,
        LOBA_Tratado_Em__c
      FROM LOBA_Alerta__c
      LIMIT 1
    ];
  }
}
