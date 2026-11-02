/**
 * Tests for the agent action "LOBA Reagendar": a missed meeting gets a new event on the day the rep says (the old one
 * marked Reagendada), a missed task gets a new due date; the summary comes first, with its warnings.
 */
@IsTest
private class LOBA_ReagendarTest {
  private static final String MEETING = 'Visita falhada';
  private static final String TASK = 'Ligar falhado';

  @TestSetup
  static void setup() {
    Account client = LOBA_TestDataFactory.newEstablishment(
      'Hotel Reagendar',
      'Empreendimento turistico',
      'Hotel'
    );
    insert client;
    Datetime yesterday = Datetime.now().addDays(-1);
    insert new Event(
      Subject = MEETING,
      StartDateTime = yesterday,
      EndDateTime = yesterday.addMinutes(90),
      WhatId = client.Id,
      Location = 'Na receção',
      LOBA_Resultado__c = 'Nao realizada'
    );
    insert new Task(
      Subject = TASK,
      ActivityDate = Date.today().addDays(-1),
      WhatId = client.Id
    );
  }

  @IsTest
  static void shouldPrepareWithoutSaving() {
    LOBA_Reagendar.Response response = prepare(1, 'quinta', '10h');

    Assert.isTrue(response.sucesso, 'Prepared: ' + response.erro);
    Assert.isTrue(response.resumo.endsWith('Confirmas?'), response.resumo);
    Assert.areEqual(
      1,
      [SELECT COUNT() FROM Event WHERE Subject = :MEETING],
      'Nothing created yet'
    );
  }

  @IsTest
  static void shouldCopyTheMeetingAndMarkTheOld() {
    String pedido = prepare(1, 'quinta', '10h').pedido;

    Test.startTest();
    LOBA_Reagendar.Response response = confirm(pedido);
    Test.stopTest();

    Assert.isTrue(response.sucesso, 'Rescheduled: ' + response.erro);
    Event old = [
      SELECT LOBA_Resultado__c, WhatId
      FROM Event
      WHERE Subject = :MEETING AND LOBA_Resultado__c = 'Reagendada'
    ];
    Event fresh = [
      SELECT StartDateTime, EndDateTime, WhatId, Location, LOBA_Resultado__c
      FROM Event
      WHERE Subject = :MEETING AND Id != :old.Id
    ];
    Datetime expected = LOBA_DataHora.lisbon(
      LOBA_DataHora.parseDay(
        'quinta',
        Date.today(),
        LOBA_DataHora.Direction.FUTURE
      ),
      Time.newInstance(10, 0, 0, 0)
    );
    Assert.areEqual(expected, fresh.StartDateTime, 'Thursday 10:00 Lisbon');
    Assert.areEqual(
      expected.addMinutes(90),
      fresh.EndDateTime,
      'Same duration'
    );
    Assert.areEqual(old.WhatId, fresh.WhatId, 'Same client');
    Assert.areEqual('Na receção', fresh.Location, 'Same place');
    Assert.isNull(fresh.LOBA_Resultado__c, 'The new one is to come');
  }

  @IsTest
  static void shouldMoveTheTaskDate() {
    String pedido = prepare(2, 'amanhã', null).pedido;

    LOBA_Reagendar.Response response = confirm(pedido);

    Assert.isTrue(response.sucesso, 'Moved: ' + response.erro);
    Assert.areEqual(
      Date.today().addDays(1),
      [SELECT ActivityDate FROM Task WHERE Subject = :TASK].ActivityDate,
      'Due tomorrow'
    );
  }

  @IsTest
  static void shouldRefuseThePast() {
    LOBA_Reagendar.Response response = prepare(2, 'ontem', null);

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.isTrue(response.erro.contains('já passou'), response.erro);
  }

  @IsTest
  static void shouldNotMoveTheMeeting_WhenItsTimePassedBeforeTheConfirmation() {
    Map<String, Object> pedido = (Map<String, Object>) JSON.deserializeUntyped(
      prepare(1, 'quinta', '10h').pedido
    );
    // Prepared for a time that was ahead, confirmed when it is already behind.
    Datetime fiveMinutesAgo = Datetime.now().addMinutes(-5);
    pedido.put('dia', fiveMinutesAgo.format('yyyy-MM-dd', 'Europe/Lisbon'));
    pedido.put('hora', LOBA_DataHora.lisbonTime(fiveMinutesAgo));

    LOBA_Reagendar.Response response = confirm(JSON.serialize(pedido));

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.isTrue(response.erro.contains('já passou'), response.erro);
    Assert.areEqual(
      1,
      [SELECT COUNT() FROM Event WHERE Subject = :MEETING],
      'No new meeting'
    );
    Assert.areEqual(
      0,
      [
        SELECT COUNT()
        FROM Event
        WHERE Subject = :MEETING AND LOBA_Resultado__c = 'Reagendada'
      ],
      'The missed one keeps its result'
    );
  }

  @IsTest
  static void shouldWarnAboutAHolidayAndAClash() {
    Datetime slot = LOBA_DataHora.lisbon(
      Date.newInstance(2027, 12, 1),
      Time.newInstance(10, 30, 0, 0)
    );
    insert new Event(
      Subject = 'Outra reunião',
      StartDateTime = slot,
      EndDateTime = slot.addHours(1)
    );

    LOBA_Reagendar.Response response = prepare(
      1,
      '1 de dezembro de 2027',
      '10h'
    );

    Assert.isTrue(response.sucesso, 'Prepared: ' + response.erro);
    Assert.isTrue(response.resumo.contains('é feriado'), response.resumo);
    Assert.isTrue(
      response.resumo.contains('já tens «Outra reunião»'),
      response.resumo
    );
  }

  @IsTest
  static void shouldNotMoveAnItemAlreadyChanged() {
    String pedido = prepare(2, 'amanhã', null).pedido;
    Task done = [SELECT Id FROM Task WHERE Subject = :TASK];
    done.Status = 'Completed';
    update done;

    LOBA_Reagendar.Response response = confirm(pedido);

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.isTrue(response.erro.contains('já está feita'), response.erro);
  }

  /** A status where item 1 is the missed meeting and item 2 the missed task. */
  private static String estado() {
    LOBA_EstadoSemanaRegras.Item meetingItem = new LOBA_EstadoSemanaRegras.Item();
    meetingItem.numero = 1;
    meetingItem.tipo = LOBA_EstadoSemanaRegras.TIPO_REUNIAO;
    meetingItem.estado = LOBA_EstadoSemanaRegras.NAO_REALIZADA;
    meetingItem.recordId = [SELECT Id FROM Event WHERE Subject = :MEETING].Id;
    meetingItem.assunto = MEETING;
    LOBA_EstadoSemanaRegras.Item taskItem = new LOBA_EstadoSemanaRegras.Item();
    taskItem.numero = 2;
    taskItem.tipo = LOBA_EstadoSemanaRegras.TIPO_TAREFA;
    taskItem.estado = LOBA_EstadoSemanaRegras.FALHADA;
    taskItem.recordId = [SELECT Id FROM Task WHERE Subject = :TASK].Id;
    taskItem.assunto = TASK;
    return JSON.serialize(
      new List<LOBA_EstadoSemanaRegras.Item>{ meetingItem, taskItem }
    );
  }

  private static LOBA_Reagendar.Response prepare(
    Integer numero,
    String day,
    String hour
  ) {
    LOBA_Reagendar.Request request = new LOBA_Reagendar.Request();
    request.estado = estado();
    request.numero = numero;
    request.dia = day;
    request.hora = hour;
    request.confirmar = false;
    return LOBA_Reagendar.reagendar(
      new List<LOBA_Reagendar.Request>{ request }
    )[0];
  }

  private static LOBA_Reagendar.Response confirm(String pedido) {
    LOBA_Reagendar.Request request = new LOBA_Reagendar.Request();
    request.confirmar = true;
    request.pedido = pedido;
    return LOBA_Reagendar.reagendar(
      new List<LOBA_Reagendar.Request>{ request }
    )[0];
  }
}
