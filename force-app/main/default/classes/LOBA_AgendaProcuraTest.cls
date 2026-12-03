/**
 * Tests for the search of the rep's agenda (LOBA_AgendaProcura), its wider second search, and for a task's hour, its
 * reminder. Live, 2026-11-29 (Fábio, the published agent): after «marca-me uma tarefa para amanhã às 9h00», «apaga a
 * tarefa de amanhã» reached the action with the hour 9h00 of the earlier request and found nothing, because a task
 * never matched an hour; the words «task» and «tarefa de amanhã» found nothing either. Through the action as the rep
 * (LOBA_ApagarDados: two tasks due in two days, one with no date, two meetings tomorrow at 10:00 and 15:00), then the
 * rules on criteria built in memory.
 */
@IsTest
private class LOBA_AgendaProcuraTest {
  @TestSetup
  static void setup() {
    LOBA_ApagarDados.setup();
  }

  private static Date inTwoDays() {
    return LOBA_ApagarDados.today().addDays(2);
  }

  // ─── Through the action, as the rep ──────────────────────────────────

  @IsTest
  static void shouldFindATaskByTheHourOfItsReminder() {
    LOBA_ApagarAtividade.Response response;
    System.runAs(LOBA_ApagarDados.rep()) {
      Task call = [
        SELECT Id
        FROM Task
        WHERE Subject = :LOBA_ApagarDados.CALL_SEA
      ];
      call.IsReminderSet = true;
      call.ReminderDateTime = LOBA_DataHora.lisbon(
        inTwoDays(),
        Time.newInstance(9, 0, 0, 0)
      );
      update call;
      response = LOBA_ApagarDados.ask(
        'tarefa',
        LOBA_ApagarRegras.dayMonth(inTwoDays()),
        '9h00',
        null
      );
    }

    Assert.isTrue(response.sucesso, response.erro);
    Assert.isTrue(
      response.resumo.startsWith(
        'Vou apagar a tarefa «' + LOBA_ApagarDados.CALL_SEA + '»'
      ),
      'The task with the 09:00 reminder, not the other one of that day: ' +
      response.resumo
    );
  }

  @IsTest
  static void shouldIgnoreAnHourTheTaskHasNot_WhenTheDayAndTheWordsStillSayWhichOne() {
    LOBA_ApagarAtividade.Response response;
    System.runAs(LOBA_ApagarDados.rep()) {
      response = LOBA_ApagarDados.ask(
        'tarefa',
        LOBA_ApagarRegras.dayMonth(inTwoDays()),
        '9h00',
        'mar'
      );
    }

    Assert.isTrue(response.sucesso, response.erro);
    Assert.isTrue(
      response.resumo.startsWith(
        'Vou apagar a tarefa «' + LOBA_ApagarDados.CALL_SEA + '»'
      ),
      response.resumo
    );
    Assert.areNotEqual('', response.pedido, 'Ready for his «sim»');
  }

  @IsTest
  static void shouldReadTheWordsThatOnlyNameTheKind_AsTheKind() {
    LOBA_ApagarAtividade.Response response;
    System.runAs(LOBA_ApagarDados.rep()) {
      response = LOBA_ApagarDados.ask('task', null, null, 'task catalogo');
    }

    Assert.isTrue(response.sucesso, response.erro);
    Assert.isTrue(
      response.resumo.startsWith(
        'Vou apagar a tarefa «' + LOBA_ApagarDados.CATALOGUE + '»'
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldReadTheWordsThatOnlyNameTheDay_AsTheDay() {
    LOBA_ApagarAtividade.Response response;
    System.runAs(LOBA_ApagarDados.rep()) {
      response = LOBA_ApagarDados.ask(
        null,
        null,
        null,
        'tarefa marcada de ' + LOBA_DataHora.weekdayName(inTwoDays())
      );
    }

    Assert.isTrue(response.sucesso, response.erro);
    Assert.isTrue(
      response.resumo.contains(LOBA_ApagarDados.CALL_SUN) &&
      response.resumo.contains(LOBA_ApagarDados.CALL_SEA),
      'Both tasks of that day, to pick one: ' + response.resumo
    );
    Assert.isFalse(
      response.resumo.contains(LOBA_ApagarDados.CATALOGUE),
      'Not the task with no date'
    );
    Assert.areEqual('', response.pedido, 'Nothing to confirm yet');
  }

  @IsTest
  static void shouldOfferTheTaskOfThatDay_ButNoMeetingAtAnotherHour() {
    LOBA_ApagarAtividade.Response anyKind;
    LOBA_ApagarAtividade.Response meeting;
    System.runAs(LOBA_ApagarDados.rep()) {
      insert LOBA_ApagarDados.task(
        'Ligar ao Hotel Lua',
        LOBA_ApagarDados.today().addDays(1),
        null,
        null
      );
      anyKind = LOBA_ApagarDados.ask(null, 'amanhã', '11h', null);
      meeting = LOBA_ApagarDados.ask('reunião', 'amanhã', '11h', null);
    }

    Assert.isTrue(anyKind.sucesso, anyKind.erro);
    Assert.isTrue(
      anyKind.resumo.startsWith('Vou apagar a tarefa «Ligar ao Hotel Lua»'),
      'The task of that day has no hour, the meetings are at 10:00 and 15:00: ' +
      anyKind.resumo
    );
    Assert.isFalse(meeting.sucesso);
    Assert.areEqual(LOBA_ApagarTextos.NOTHING_FOUND, meeting.erro);
  }

  @IsTest
  static void shouldShowTheReminderHour_WhenTheWiderSearchOffersATaskAtAnotherHour() {
    LOBA_ApagarAtividade.Response response;
    System.runAs(LOBA_ApagarDados.rep()) {
      Task call = [
        SELECT Id
        FROM Task
        WHERE Subject = :LOBA_ApagarDados.CALL_SEA
      ];
      call.IsReminderSet = true;
      call.ReminderDateTime = LOBA_DataHora.lisbon(
        inTwoDays(),
        Time.newInstance(10, 0, 0, 0)
      );
      update call;
      response = LOBA_ApagarDados.ask(
        'tarefa',
        LOBA_ApagarRegras.dayMonth(inTwoDays()),
        '9h00',
        'mar'
      );
    }

    Assert.isTrue(response.sucesso, response.erro);
    Assert.isTrue(
      response.resumo.contains('«' + LOBA_ApagarDados.CALL_SEA + '»') &&
      response.resumo.contains(' às 10:00'),
      'Offered with the hour of its reminder, so the rep sees it is not 9:00: ' +
      response.resumo
    );
  }

  @IsTest
  static void shouldNotWidenAnHourSaidAlone() {
    LOBA_ApagarAtividade.Response response;
    System.runAs(LOBA_ApagarDados.rep()) {
      response = LOBA_ApagarDados.ask(null, null, '9h', null);
    }

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_ApagarTextos.NOTHING_FOUND, response.erro);
  }

  // ─── The rules ───────────────────────────────────────────────────────

  @IsTest
  static void shouldGiveNoWiderSearch_WhenThereIsNothingToWiden() {
    Date today = Date.newInstance(2026, 12, 1);

    Assert.isNull(
      LOBA_AgendaProcura.relaxed(
        LOBA_ApagarRegras.criteria('tarefa', null, null, 'ligar sol', today),
        today
      ),
      'Only words of the subject'
    );
    Assert.isNull(
      LOBA_AgendaProcura.relaxed(
        LOBA_ApagarRegras.criteria('reunião', 'quinta', '10h', null, today),
        today
      ),
      'A meeting keeps its hour'
    );
    Assert.isNull(
      LOBA_AgendaProcura.relaxed(
        LOBA_ApagarRegras.criteria(null, null, null, 'de que para', today),
        today
      ),
      'Nothing left to look for'
    );
    Assert.isNull(
      LOBA_AgendaProcura.relaxed(
        LOBA_ApagarRegras.criteria(
          'reunião',
          null,
          null,
          'feira passada',
          today
        ),
        today
      ),
      'Words of time that name no day: never every meeting'
    );
  }

  @IsTest
  static void shouldReadEnglishDayWords() {
    Date today = Date.newInstance(2026, 12, 1);

    LOBA_ApagarRegras.Criteria loose = relaxed('task tomorrow', today);

    Assert.areEqual(LOBA_ApagarRegras.KIND_TASK, loose.kind);
    Assert.areEqual(new Set<Date>{ Date.newInstance(2026, 12, 2) }, loose.days);
  }

  @IsTest
  static void shouldTurnKindAndDayWordsIntoTheKindAndTheDay() {
    Date today = Date.newInstance(2026, 12, 1); // Tuesday

    LOBA_ApagarRegras.Criteria loose = LOBA_AgendaProcura.relaxed(
      LOBA_ApagarRegras.criteria(
        null,
        null,
        null,
        'Tenho uma task marcada amanhã',
        today
      ),
      today
    );

    Assert.areEqual(LOBA_ApagarRegras.KIND_TASK, loose.kind);
    Assert.areEqual(new Set<Date>{ Date.newInstance(2026, 12, 2) }, loose.days);
    Assert.isTrue(loose.words.isEmpty(), String.valueOf(loose.words));
  }

  @IsTest
  static void shouldKeepTheDayHeSaid_OverADayWordInTheWords() {
    Date today = Date.newInstance(2026, 12, 1);

    LOBA_ApagarRegras.Criteria loose = LOBA_AgendaProcura.relaxed(
      LOBA_ApagarRegras.criteria(
        'tarefa',
        '04/12',
        null,
        'ligar amanhã',
        today
      ),
      today
    );

    Assert.areEqual(new Set<Date>{ Date.newInstance(2026, 12, 4) }, loose.days);
    Assert.areEqual(new List<String>{ 'ligar' }, loose.words);
  }

  @IsTest
  static void shouldReadAWeekAmongTheWords() {
    Date wednesday = Date.newInstance(2026, 12, 2);
    Date monday = Date.newInstance(2026, 11, 30);

    LOBA_ApagarRegras.Criteria next = relaxed(
      'tarefas da próxima semana',
      wednesday
    );
    LOBA_ApagarRegras.Criteria thursday = relaxed(
      'quinta da próxima semana',
      monday
    );
    LOBA_ApagarRegras.Criteria bare = relaxed('reuniões da semana', wednesday);
    LOBA_ApagarRegras.Criteria last = relaxed(
      'tarefas da semana passada',
      wednesday
    );

    Assert.areEqual(LOBA_ApagarRegras.KIND_TASK, next.kind);
    Assert.areEqual(week(Date.newInstance(2026, 12, 7)), next.days);
    Assert.isTrue(next.words.isEmpty(), String.valueOf(next.words));
    Assert.areEqual(
      new Set<Date>{ Date.newInstance(2026, 12, 10) },
      thursday.days,
      'The Thursday of next week, not this one'
    );
    Assert.areEqual(LOBA_ApagarRegras.KIND_MEETING, bare.kind);
    Assert.areEqual(week(monday), bare.days, '«semana» alone is this week');
    Assert.areEqual(week(Date.newInstance(2026, 11, 23)), last.days);
  }

  private static LOBA_ApagarRegras.Criteria relaxed(String words, Date today) {
    return LOBA_AgendaProcura.relaxed(
      LOBA_ApagarRegras.criteria(null, null, null, words, today),
      today
    );
  }

  private static Set<Date> week(Date monday) {
    Set<Date> days = new Set<Date>();
    for (Integer i = 0; i < 7; i++) {
      days.add(monday.addDays(i));
    }
    return days;
  }
}
