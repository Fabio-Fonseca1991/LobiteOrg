/**
 * Tests for the search of the rep's agenda (LOBA_AC_AgendaProcura), its wider second search, and for a task's hour,
 * its reminder. A live agent, 2026-11-29: after «marca-me uma tarefa para amanhã às 9h00», «apaga a tarefa de amanhã»
 * reached the delete with the hour 9h00 of the earlier request and found nothing, because a task never matched an
 * hour; the words «task» and «tarefa de amanhã» found nothing either. Through the delete as the rep
 * (LOBA_AC_ApagarDados: two tasks due in two days, one with no date, two meetings tomorrow at 10:00 and 15:00), then
 * the rules on criteria built in memory.
 */
@IsTest
private class LOBA_AC_AgendaProcuraTest {
  @TestSetup
  static void setup() {
    LOBA_AC_ApagarDados.setup();
  }

  private static Date inTwoDays() {
    return LOBA_AC_ApagarDados.today().addDays(2);
  }

  /** A summary to confirm (one record, with a token) of the task or meeting with that subject. */
  private static void assertSummaryOf(
    LOBA_AC_ApagarAtividade.Response response,
    String subject
  ) {
    Assert.isTrue(response.sucesso, response.erro);
    Assert.areNotEqual('', response.pedido, 'One record, ready for «sim»');
    Assert.isTrue(
      response.resumo.contains('«' + subject + '»'),
      response.resumo
    );
  }

  // ─── Through the delete, as the rep ──────────────────────────────────

  @IsTest
  static void shouldFindATaskByTheHourOfItsReminder() {
    LOBA_AC_ApagarAtividade.Response response;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      Task call = [
        SELECT Id
        FROM Task
        WHERE Subject = :LOBA_AC_ApagarDados.CALL_SEA
      ];
      call.IsReminderSet = true;
      call.ReminderDateTime = LOBA_AC_DataHora.inZone(
        inTwoDays(),
        Time.newInstance(9, 0, 0, 0)
      );
      update call;
      response = LOBA_AC_ApagarDados.ask(
        'tarefa',
        LOBA_AC_ApagarRegras.dayMonth(inTwoDays()),
        '9h00',
        null
      );
    }

    // The other task of that day has no reminder, so only this one is at 09:00.
    assertSummaryOf(response, LOBA_AC_ApagarDados.CALL_SEA);
  }

  @IsTest
  static void shouldIgnoreAnHourTheTaskHasNot_WhenTheDayAndTheWordsStillSayWhichOne() {
    LOBA_AC_ApagarAtividade.Response response;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      response = LOBA_AC_ApagarDados.ask(
        'tarefa',
        LOBA_AC_ApagarRegras.dayMonth(inTwoDays()),
        '9h00',
        'mar'
      );
    }

    assertSummaryOf(response, LOBA_AC_ApagarDados.CALL_SEA);
  }

  @IsTest
  static void shouldReadTheWordsThatOnlyNameTheKind_AsTheKind() {
    LOBA_AC_ApagarAtividade.Response response;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      response = LOBA_AC_ApagarDados.ask('task', null, null, 'task catalogo');
    }

    assertSummaryOf(response, LOBA_AC_ApagarDados.CATALOGUE);
  }

  @IsTest
  static void shouldReadTheWordsThatOnlyNameTheDay_AsTheDay() {
    LOBA_AC_ApagarAtividade.Response response;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      response = LOBA_AC_ApagarDados.ask(
        null,
        null,
        null,
        'tarefa marcada de ' + LOBA_AC_DataHora.weekdayName(inTwoDays())
      );
    }

    Assert.isTrue(response.sucesso, response.erro);
    Assert.isTrue(
      response.resumo.contains(LOBA_AC_ApagarDados.CALL_SUN) &&
      response.resumo.contains(LOBA_AC_ApagarDados.CALL_SEA),
      'Both tasks of that day, to pick one: ' + response.resumo
    );
    Assert.isFalse(
      response.resumo.contains(LOBA_AC_ApagarDados.CATALOGUE),
      'Not the task with no date'
    );
    Assert.areEqual('', response.pedido, 'Nothing to confirm yet');
  }

  @IsTest
  static void shouldOfferTheTaskOfThatDay_ButNoMeetingAtAnotherHour() {
    LOBA_AC_ApagarAtividade.Response anyKind;
    LOBA_AC_ApagarAtividade.Response meeting;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      insert LOBA_AC_ApagarDados.task(
        'Ligar ao Hotel Lua',
        LOBA_AC_ApagarDados.today().addDays(1),
        null,
        null
      );
      anyKind = LOBA_AC_ApagarDados.ask(null, 'amanhã', '11h', null);
      meeting = LOBA_AC_ApagarDados.ask('reunião', 'amanhã', '11h', null);
    }

    // The task of that day has no hour; the meetings are at 10:00 and 15:00.
    assertSummaryOf(anyKind, 'Ligar ao Hotel Lua');
    Assert.isFalse(meeting.sucesso);
    Assert.areEqual(System.Label.LOBA_AC_Apagar_NadaEncontrado, meeting.erro);
  }

  @IsTest
  static void shouldShowTheReminderHour_WhenTheWiderSearchOffersATaskAtAnotherHour() {
    LOBA_AC_ApagarAtividade.Response response;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      Task call = [
        SELECT Id
        FROM Task
        WHERE Subject = :LOBA_AC_ApagarDados.CALL_SEA
      ];
      call.IsReminderSet = true;
      call.ReminderDateTime = LOBA_AC_DataHora.inZone(
        inTwoDays(),
        Time.newInstance(10, 0, 0, 0)
      );
      update call;
      response = LOBA_AC_ApagarDados.ask(
        'tarefa',
        LOBA_AC_ApagarRegras.dayMonth(inTwoDays()),
        '9h00',
        'mar'
      );
    }

    assertSummaryOf(response, LOBA_AC_ApagarDados.CALL_SEA);
    Assert.isTrue(
      response.resumo.contains(' às 10:00'),
      'Offered with the hour of its reminder, so the rep sees it is not 9:00: ' +
      response.resumo
    );
  }

  @IsTest
  static void shouldNotWidenAnHourSaidAlone() {
    LOBA_AC_ApagarAtividade.Response response;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      response = LOBA_AC_ApagarDados.ask(null, null, '9h', null);
    }

    Assert.isFalse(response.sucesso);
    Assert.areEqual(System.Label.LOBA_AC_Apagar_NadaEncontrado, response.erro);
  }

  // ─── The rules ───────────────────────────────────────────────────────

  @IsTest
  static void shouldGiveNoWiderSearch_WhenThereIsNothingToWiden() {
    Date today = Date.newInstance(2026, 12, 1);

    Assert.isNull(
      LOBA_AC_AgendaProcura.relaxed(
        LOBA_AC_ApagarRegras.criteria('tarefa', null, null, 'ligar sol', today),
        today
      ),
      'Only words of the subject'
    );
    Assert.isNull(
      LOBA_AC_AgendaProcura.relaxed(
        LOBA_AC_ApagarRegras.criteria('reunião', 'quinta', '10h', null, today),
        today
      ),
      'A meeting keeps its hour'
    );
    Assert.isNull(
      LOBA_AC_AgendaProcura.relaxed(
        LOBA_AC_ApagarRegras.criteria(null, null, null, 'de que para', today),
        today
      ),
      'Nothing left to look for'
    );
    Assert.isNull(
      LOBA_AC_AgendaProcura.relaxed(
        LOBA_AC_ApagarRegras.criteria(
          'reunião',
          null,
          null,
          'feira passada',
          today
        ),
        today
      ),
      'Words of a time that is not a day leave nothing to anchor: no wider search'
    );
  }

  @IsTest
  static void shouldReadEnglishDayWords() {
    Date today = Date.newInstance(2026, 12, 1);

    LOBA_AC_ApagarRegras.Criteria loose = relaxed('task tomorrow', today);

    Assert.areEqual(LOBA_AC_ApagarRegras.KIND_TASK, loose.kind);
    Assert.areEqual(new Set<Date>{ Date.newInstance(2026, 12, 2) }, loose.days);
  }

  @IsTest
  static void shouldTurnKindAndDayWordsIntoTheKindAndTheDay() {
    Date today = Date.newInstance(2026, 12, 1); // Tuesday

    LOBA_AC_ApagarRegras.Criteria loose = LOBA_AC_AgendaProcura.relaxed(
      LOBA_AC_ApagarRegras.criteria(
        null,
        null,
        null,
        'Tenho uma task marcada amanhã',
        today
      ),
      today
    );

    Assert.areEqual(LOBA_AC_ApagarRegras.KIND_TASK, loose.kind);
    Assert.areEqual(new Set<Date>{ Date.newInstance(2026, 12, 2) }, loose.days);
    Assert.isTrue(loose.words.isEmpty(), String.valueOf(loose.words));
  }

  @IsTest
  static void shouldKeepTheDayHeSaid_OverADayWordInTheWords() {
    Date today = Date.newInstance(2026, 12, 1);

    LOBA_AC_ApagarRegras.Criteria loose = LOBA_AC_AgendaProcura.relaxed(
      LOBA_AC_ApagarRegras.criteria(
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
  static void shouldLetAnyHourPassForATask_OnlyWhenADayOrAWordIsLeft() {
    Date today = Date.newInstance(2026, 12, 1);

    LOBA_AC_ApagarRegras.Criteria withDay = LOBA_AC_AgendaProcura.relaxed(
      LOBA_AC_ApagarRegras.criteria('tarefa', '03/12', '9h', null, today),
      today
    );

    Assert.isTrue(withDay.anyTaskTime);
    Assert.isNull(
      LOBA_AC_AgendaProcura.relaxed(
        LOBA_AC_ApagarRegras.criteria('tarefa', null, '9h', null, today),
        today
      ),
      'A kind and an hour alone stay as they are'
    );
  }

  @IsTest
  static void shouldReadAWeekAmongTheWords() {
    Date wednesday = Date.newInstance(2026, 12, 2);
    Date monday = Date.newInstance(2026, 11, 30);

    LOBA_AC_ApagarRegras.Criteria next = relaxed(
      'tarefas da próxima semana',
      wednesday
    );
    LOBA_AC_ApagarRegras.Criteria thursday = relaxed(
      'quinta da próxima semana',
      monday
    );
    LOBA_AC_ApagarRegras.Criteria bare = relaxed(
      'reuniões da semana',
      wednesday
    );
    LOBA_AC_ApagarRegras.Criteria last = relaxed(
      'tarefas da semana passada',
      wednesday
    );
    LOBA_AC_ApagarRegras.Criteria coming = relaxed(
      'o que tenho na semana que vem',
      wednesday
    );

    Assert.areEqual(LOBA_AC_ApagarRegras.KIND_TASK, next.kind);
    Assert.areEqual(week(Date.newInstance(2026, 12, 7)), next.days);
    Assert.isTrue(next.words.isEmpty(), String.valueOf(next.words));
    Assert.areEqual(
      new Set<Date>{ Date.newInstance(2026, 12, 10) },
      thursday.days,
      'The Thursday of next week, not this one'
    );
    Assert.areEqual(LOBA_AC_ApagarRegras.KIND_MEETING, bare.kind);
    Assert.areEqual(week(monday), bare.days, '«semana» alone is this week');
    Assert.areEqual(week(Date.newInstance(2026, 11, 23)), last.days);
    Assert.areEqual(week(Date.newInstance(2026, 12, 7)), coming.days);
  }

  private static LOBA_AC_ApagarRegras.Criteria relaxed(
    String words,
    Date today
  ) {
    return LOBA_AC_AgendaProcura.relaxed(
      LOBA_AC_ApagarRegras.criteria(null, null, null, words, today),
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
