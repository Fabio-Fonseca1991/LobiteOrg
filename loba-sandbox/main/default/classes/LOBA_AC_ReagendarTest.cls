/**
 * Tests for the agent action "LOBA Reagendar": a missed meeting gets a new event on the day the rep says (the old one
 * marked Reagendada), a missed task gets a new due date; the summary comes first, with its warnings.
 */
@IsTest
private class LOBA_AC_ReagendarTest {
  private static final String MEETING = 'Visita falhada';
  private static final String TASK = 'Ligar falhado';

  @TestSetup
  static void setup() {
    Account client = LOBA_AC_TestData.newEstablishment(
      'Hotel Reagendar',
      'Empreendimento turistico',
      'Hotel'
    );
    insert client;
    Datetime yesterday = Datetime.now().addDays(-1);
    insert (Event) LOBA_AC_TestData.fillRequired(
      new Event(
        Subject = MEETING,
        StartDateTime = yesterday,
        EndDateTime = yesterday.addMinutes(90),
        WhatId = client.Id,
        Location = 'Na receção',
        LOBA_Resultado__c = 'Nao realizada'
      )
    );
    insert (Task) LOBA_AC_TestData.fillRequired(
      new Task(
        Subject = TASK,
        ActivityDate = Date.today().addDays(-1),
        WhatId = client.Id
      )
    );
  }

  @IsTest
  static void shouldPrepareWithoutSaving() {
    LOBA_AC_Reagendar.Response response = prepare(1, 'quinta', '10h');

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
    LOBA_AC_Reagendar.Response response = confirm(pedido);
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
    Datetime expected = LOBA_AC_DataHora.lisbon(
      LOBA_AC_DataHora.parseDay(
        'quinta',
        Date.today(),
        LOBA_AC_DataHora.Direction.FUTURE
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

    LOBA_AC_Reagendar.Response response = confirm(pedido);

    Assert.isTrue(response.sucesso, 'Moved: ' + response.erro);
    Assert.areEqual(
      Date.today().addDays(1),
      [SELECT ActivityDate FROM Task WHERE Subject = :TASK].ActivityDate,
      'Due tomorrow'
    );
  }

  @IsTest
  static void shouldRefuseThePast() {
    LOBA_AC_Reagendar.Response response = prepare(2, 'ontem', null);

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
    pedido.put('hora', LOBA_AC_DataHora.lisbonTime(fiveMinutesAgo));

    LOBA_AC_Reagendar.Response response = confirm(JSON.serialize(pedido));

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
    // Wednesday 1 December 2027 as a holiday. The test says so: the org's Business Hours may have no holidays and a
    // test can't create them.
    LOBA_AC_Feriados.fixedHolidays = new Map<Date, String>{
      Date.newInstance(2027, 12, 1) => 'Restauração da Independência'
    };
    Datetime slot = LOBA_AC_DataHora.lisbon(
      Date.newInstance(2027, 12, 1),
      Time.newInstance(10, 30, 0, 0)
    );
    insert (Event) LOBA_AC_TestData.fillRequired(
      new Event(
        Subject = 'Outra reunião',
        StartDateTime = slot,
        EndDateTime = slot.addHours(1)
      )
    );

    LOBA_AC_Reagendar.Response response = prepare(
      1,
      '1 de dezembro de 2027',
      '10h'
    );

    Assert.isTrue(response.sucesso, 'Prepared: ' + response.erro);
    Assert.isTrue(
      response.resumo.contains(
        '01/12 é feriado (Restauração da Independência)'
      ),
      response.resumo
    );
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

    LOBA_AC_Reagendar.Response response = confirm(pedido);

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.isTrue(response.erro.contains('já está feita'), response.erro);
  }

  @IsTest
  static void shouldRefuse_WhenTheNumberIsNotInTheStatus() {
    LOBA_AC_Reagendar.Response response = prepare(9, 'quinta', '10h');

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.isTrue(response.erro.startsWith('Não há o item 9'), response.erro);
  }

  @IsTest
  static void shouldRefuse_WhenTheItemIsAlreadyRescheduledOrDone() {
    List<LOBA_AC_EstadoSemanaRegras.Item> items = (List<LOBA_AC_EstadoSemanaRegras.Item>) JSON.deserialize(
      estado(),
      List<LOBA_AC_EstadoSemanaRegras.Item>.class
    );
    items[0].estado = LOBA_AC_EstadoSemanaRegras.REAGENDADA;
    items[1].estado = LOBA_AC_EstadoSemanaRegras.FEITA;
    String status = JSON.serialize(items);

    Assert.areEqual(
      '«' + MEETING + '» já está reagendada.',
      prepareFrom(status, 1, 'quinta', '10h').erro
    );
    Assert.areEqual(
      '«' + TASK + '» já está feita.',
      prepareFrom(status, 2, 'amanhã', null).erro
    );
  }

  @IsTest
  static void shouldAsk_WhenTheDayOrTheMeetingsHourIsMissingOrUnclear() {
    LOBA_AC_Reagendar.Response noDay = prepare(2, null, null);
    LOBA_AC_Reagendar.Response noHour = prepare(1, 'quinta', null);
    LOBA_AC_Reagendar.Response unclear = prepare(1, 'quinta', 'cedo');

    Assert.isTrue(noDay.erro.startsWith('Para quando?'), noDay.erro);
    Assert.isTrue(noHour.erro.startsWith('A que horas?'), noHour.erro);
    Assert.isTrue(unclear.erro.startsWith('Não percebi'), unclear.erro);
    Assert.isFalse(
      noDay.sucesso || noHour.sucesso || unclear.sucesso,
      'Nothing prepared'
    );
  }

  @IsTest
  static void shouldRefuseABrokenRequest_WhenConfirming() {
    Id meetingId = [SELECT Id FROM Event WHERE Subject = :MEETING].Id;
    String tomorrow = String.valueOf(Date.today().addDays(1));
    List<String> broken = new List<String>{
      'não é um pedido',
      '{}',
      // A meeting without its hour, or with one that isn't an hour.
      JSON.serialize(
        new Map<String, Object>{
          'recordId' => meetingId,
          'tipo' => LOBA_AC_EstadoSemanaRegras.TIPO_REUNIAO,
          'dia' => tomorrow
        }
      ),
      JSON.serialize(
        new Map<String, Object>{
          'recordId' => meetingId,
          'tipo' => LOBA_AC_EstadoSemanaRegras.TIPO_REUNIAO,
          'dia' => tomorrow,
          'hora' => 'cedo'
        }
      )
    };

    for (String pedido : broken) {
      LOBA_AC_Reagendar.Response response = confirm(pedido);
      Assert.isFalse(response.sucesso, pedido);
      Assert.isTrue(
        response.erro.startsWith('O pedido não é válido'),
        pedido + ': ' + response.erro
      );
    }
    Assert.areEqual(
      1,
      [SELECT COUNT() FROM Event WHERE Subject = :MEETING],
      'No new meeting'
    );
  }

  @IsTest
  static void shouldNotMoveTheMeeting_WhenTheRepMarkedItHeldMeanwhile() {
    String pedido = prepare(1, 'quinta', '10h').pedido;
    update new Event(
      Id = [SELECT Id FROM Event WHERE Subject = :MEETING]
      .Id,
      LOBA_Resultado__c = 'Realizada'
    );

    LOBA_AC_Reagendar.Response response = confirm(pedido);

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.isTrue(
      response.erro.contains('já está marcada como realizada'),
      response.erro
    );
    Assert.areEqual(
      1,
      [SELECT COUNT() FROM Event WHERE Subject = :MEETING],
      'No new meeting'
    );
  }

  @IsTest
  static void shouldSaySo_WhenTheRecordIsGoneBeforeTheConfirmation() {
    String meetingRequest = prepare(1, 'quinta', '10h').pedido;
    String taskRequest = prepare(2, 'amanhã', null).pedido;
    delete [SELECT Id FROM Event WHERE Subject = :MEETING];
    delete [SELECT Id FROM Task WHERE Subject = :TASK];

    // Not «meeting» and «task»: Apex names ignore case, and those are the subjects MEETING and TASK.
    LOBA_AC_Reagendar.Response meetingAnswer = confirm(meetingRequest);
    LOBA_AC_Reagendar.Response taskAnswer = confirm(taskRequest);

    Assert.isTrue(
      meetingAnswer.erro.startsWith('Já não encontro a reunião'),
      meetingAnswer.erro
    );
    Assert.isTrue(
      taskAnswer.erro.startsWith('Já não encontro a tarefa'),
      taskAnswer.erro
    );
    Assert.areEqual(
      0,
      [SELECT COUNT() FROM Event WHERE Subject = :MEETING],
      'Nothing recreated'
    );
  }

  @IsTest
  static void shouldMoveTheReminderToo_WhenTheTaskHasOne() {
    Task missed = [SELECT Id FROM Task WHERE Subject = :TASK];
    missed.IsReminderSet = true;
    missed.ReminderDateTime = Datetime.now().addHours(1);
    update missed;
    String pedido = prepare(2, 'amanhã', null).pedido;

    LOBA_AC_Reagendar.Response response = confirm(pedido);

    Assert.isTrue(response.sucesso, 'Moved: ' + response.erro);
    Task moved = [
      SELECT ActivityDate, ReminderDateTime
      FROM Task
      WHERE Id = :missed.Id
    ];
    Date tomorrow = Date.today().addDays(1);
    Assert.areEqual(tomorrow, moved.ActivityDate, 'Due tomorrow');
    Assert.areEqual(
      LOBA_AC_DataHora.lisbon(tomorrow, Time.newInstance(9, 0, 0, 0)),
      moved.ReminderDateTime,
      'Reminder at 09:00 on the new day'
    );
  }

  @IsTest
  static void shouldKeepTheNotesAndTagTheNewWeek_WhenThePlannedMeetingMoves() {
    Event missed = [SELECT Id FROM Event WHERE Subject = :MEETING];
    missed.Description = 'Levar o catálogo.';
    missed.LOBA_Plano_Semana__c = LOBA_AC_PlanoSemana.isoWeek(
      Date.today().addDays(-1)
    );
    update missed;
    String pedido = prepare(1, 'quinta', '10h').pedido;

    LOBA_AC_Reagendar.Response response = confirm(pedido);

    Assert.isTrue(response.sucesso, 'Rescheduled: ' + response.erro);
    Event fresh = [
      SELECT Description, LOBA_Plano_Semana__c
      FROM Event
      WHERE Subject = :MEETING AND Id != :missed.Id
    ];
    Assert.isTrue(
      fresh.Description.startsWith('Levar o catálogo.\n\nReagendada de '),
      fresh.Description
    );
    Assert.areEqual(
      LOBA_AC_PlanoSemana.isoWeek(
        LOBA_AC_DataHora.parseDay(
          'quinta',
          Date.today(),
          LOBA_AC_DataHora.Direction.FUTURE
        )
      ),
      fresh.LOBA_Plano_Semana__c,
      'Tagged with the new week'
    );
  }

  @IsTest
  static void shouldWarnAboutAWeekendAndAtMostTwoClashes() {
    // Thursday 2 December 2027, 10:00 in Lisbon: three meetings overlap it.
    Datetime slot = LOBA_AC_DataHora.lisbon(
      Date.newInstance(2027, 12, 2),
      Time.newInstance(10, 0, 0, 0)
    );
    insert new List<Event>{
      (Event) LOBA_AC_TestData.fillRequired(
        new Event(
          Subject = 'Primeira',
          StartDateTime = slot.addMinutes(-30),
          EndDateTime = slot.addMinutes(30)
        )
      ),
      (Event) LOBA_AC_TestData.fillRequired(
        new Event(
          Subject = 'Segunda',
          StartDateTime = slot,
          EndDateTime = slot.addHours(1)
        )
      ),
      (Event) LOBA_AC_TestData.fillRequired(
        new Event(
          Subject = 'Terceira',
          StartDateTime = slot.addMinutes(15),
          EndDateTime = slot.addMinutes(45)
        )
      )
    };

    LOBA_AC_Reagendar.Response clashes = prepare(1, '2/12/2027', '10h');
    LOBA_AC_Reagendar.Response saturday = prepare(2, '4/12/2027', null);

    Assert.isTrue(clashes.sucesso, 'Prepared: ' + clashes.erro);
    Assert.areEqual(
      2,
      clashes.resumo.countMatches('nessa hora já tens'),
      clashes.resumo
    );
    Assert.isTrue(saturday.sucesso, 'Prepared: ' + saturday.erro);
    Assert.isTrue(saturday.resumo.contains('04/12 é sábado'), saturday.resumo);
  }

  /** A status where item 1 is the missed meeting and item 2 the missed task. */
  private static String estado() {
    LOBA_AC_EstadoSemanaRegras.Item meetingItem = new LOBA_AC_EstadoSemanaRegras.Item();
    meetingItem.numero = 1;
    meetingItem.tipo = LOBA_AC_EstadoSemanaRegras.TIPO_REUNIAO;
    meetingItem.estado = LOBA_AC_EstadoSemanaRegras.NAO_REALIZADA;
    meetingItem.recordId = [SELECT Id FROM Event WHERE Subject = :MEETING].Id;
    meetingItem.assunto = MEETING;
    LOBA_AC_EstadoSemanaRegras.Item taskItem = new LOBA_AC_EstadoSemanaRegras.Item();
    taskItem.numero = 2;
    taskItem.tipo = LOBA_AC_EstadoSemanaRegras.TIPO_TAREFA;
    taskItem.estado = LOBA_AC_EstadoSemanaRegras.FALHADA;
    taskItem.recordId = [SELECT Id FROM Task WHERE Subject = :TASK].Id;
    taskItem.assunto = TASK;
    return JSON.serialize(
      new List<LOBA_AC_EstadoSemanaRegras.Item>{ meetingItem, taskItem }
    );
  }

  private static LOBA_AC_Reagendar.Response prepare(
    Integer numero,
    String day,
    String hour
  ) {
    return prepareFrom(estado(), numero, day, hour);
  }

  private static LOBA_AC_Reagendar.Response prepareFrom(
    String status,
    Integer numero,
    String day,
    String hour
  ) {
    LOBA_AC_Reagendar.Request request = new LOBA_AC_Reagendar.Request();
    request.estado = status;
    request.numero = numero;
    request.dia = day;
    request.hora = hour;
    request.confirmar = false;
    return LOBA_AC_Reagendar.reagendar(
      new List<LOBA_AC_Reagendar.Request>{ request }
    )[0];
  }

  private static LOBA_AC_Reagendar.Response confirm(String pedido) {
    LOBA_AC_Reagendar.Request request = new LOBA_AC_Reagendar.Request();
    request.confirmar = true;
    request.pedido = pedido;
    return LOBA_AC_Reagendar.reagendar(
      new List<LOBA_AC_Reagendar.Request>{ request }
    )[0];
  }
}
