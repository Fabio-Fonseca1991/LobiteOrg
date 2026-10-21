/**
 * Tests for the agent action "LOBA Registar resultado": the rep's answer about a meeting of the week status is saved
 * in its Resultado, without overwriting what he already set.
 */
@IsTest
private class LOBA_RegistarResultadoTest {
  private static final String MEETING = 'Visita de teste';

  @TestSetup
  static void setup() {
    Account client = LOBA_TestDataFactory.newEstablishment(
      'Hotel Resultado',
      'Empreendimento turistico',
      'Hotel'
    );
    insert client;
    Datetime yesterday = Datetime.now().addDays(-1);
    insert new Event(
      Subject = MEETING,
      StartDateTime = yesterday,
      EndDateTime = yesterday.addHours(1),
      WhatId = client.Id
    );
  }

  @IsTest
  static void shouldSaveRealizada() {
    LOBA_RegistarResultado.Response response = answer(1, 'sim, estive lá');

    Assert.isTrue(response.sucesso, 'Saved: ' + response.erro);
    Assert.areEqual('Realizada', meeting().LOBA_Resultado__c, 'Held');
    Assert.isTrue(
      response.resumo.startsWith('Marquei a reunião'),
      response.resumo
    );
    Assert.isFalse(response.reagendar, 'Nothing to reschedule');
  }

  @IsTest
  static void shouldOfferToReschedule_WhenItDidNotHappen() {
    LOBA_RegistarResultado.Response response = answer(1, 'não fui');

    Assert.isTrue(response.sucesso, 'Saved: ' + response.erro);
    Assert.areEqual('Nao realizada', meeting().LOBA_Resultado__c, 'Not held');
    Assert.isTrue(response.reagendar, 'The agent offers to reschedule');
  }

  @IsTest
  static void shouldNotOverwrite_WhenTheRepAlreadySetIt() {
    Event record = meeting();
    record.LOBA_Resultado__c = 'Realizada';
    update record;

    LOBA_RegistarResultado.Response response = answer(1, 'não fui');

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.isTrue(response.erro.contains('já está marcada'), response.erro);
    Assert.areEqual('Realizada', meeting().LOBA_Resultado__c, 'Unchanged');
  }

  @IsTest
  static void shouldRefuseAnUnknownNumber() {
    LOBA_RegistarResultado.Response response = answer(9, 'sim');

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.isTrue(response.erro.contains('item 9'), response.erro);
  }

  @IsTest
  static void shouldAskAgain_WhenTheAnswerIsUnclear() {
    LOBA_RegistarResultado.Response response = answer(1, 'talvez');

    Assert.isFalse(response.sucesso, 'Not saved');
    Assert.isNull(meeting().LOBA_Resultado__c, 'Still to confirm');
  }

  private static Event meeting() {
    return [
      SELECT Id, LOBA_Resultado__c
      FROM Event
      WHERE Subject = :MEETING
      LIMIT 1
    ];
  }

  /** The rep's answer about item n of a status where item 1 is the meeting. */
  private static LOBA_RegistarResultado.Response answer(
    Integer numero,
    String words
  ) {
    LOBA_EstadoSemanaRegras.Item item = new LOBA_EstadoSemanaRegras.Item();
    item.numero = 1;
    item.tipo = LOBA_EstadoSemanaRegras.TIPO_REUNIAO;
    item.estado = LOBA_EstadoSemanaRegras.POR_CONFIRMAR;
    item.recordId = meeting().Id;
    item.assunto = MEETING;
    LOBA_RegistarResultado.Request request = new LOBA_RegistarResultado.Request();
    request.estado = JSON.serialize(
      new List<LOBA_EstadoSemanaRegras.Item>{ item }
    );
    request.numero = numero;
    request.resultado = words;
    return LOBA_RegistarResultado.registar(
      new List<LOBA_RegistarResultado.Request>{ request }
    )[0];
  }
}
