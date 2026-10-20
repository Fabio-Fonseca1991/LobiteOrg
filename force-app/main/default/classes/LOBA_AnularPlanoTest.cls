/**
 * Tests for "LOBA Anular plano": what a week plan put in the calendar, against what must stay (done tasks, past
 * visits, other weeks, what the rep created by hand).
 */
@IsTest
private class LOBA_AnularPlanoTest {
  private static final Date NEXT_MONDAY = LOBA_PlanoSemana.mondayOf(
    Date.today().addDays(7)
  );
  private static final String WEEK = LOBA_PlanoSemana.isoWeek(NEXT_MONDAY);
  private static final String OTHER_WEEK = LOBA_PlanoSemana.isoWeek(
    NEXT_MONDAY.addDays(14)
  );

  @TestSetup
  static void setup() {
    insert new List<Event>{
      event('Visita futura 1', NEXT_MONDAY, WEEK),
      event('Visita futura 2', NEXT_MONDAY.addDays(1), WEEK),
      event('Visita passada', Date.today().addDays(-3), WEEK),
      event('Visita de outra semana', NEXT_MONDAY.addDays(14), OTHER_WEEK),
      event('Visita criada à mão', NEXT_MONDAY, null)
    };
    insert new List<Task>{
      task('Ligar por fazer', NEXT_MONDAY, WEEK, false),
      task('Ligar feita', NEXT_MONDAY, WEEK, true),
      task('Tarefa criada à mão', NEXT_MONDAY, null, false)
    };
  }

  @IsTest
  static void shouldSayWhatWouldGo_WithoutDeletingAnything() {
    LOBA_AnularPlano.Response response = run(WEEK, false);

    Assert.isTrue(response.sucesso, 'Preview: ' + response.erro);
    Assert.areEqual(2, response.visitas, 'Future visits of the week');
    Assert.areEqual(1, response.tarefas, 'Open tasks of the week');
    Assert.areEqual(WEEK, response.semanaPlano, 'Week to confirm');
    Assert.isTrue(
      response.resumo.startsWith('Vou apagar do plano da semana '),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains('2 visitas futuras e 1 tarefa por fazer'),
      response.resumo
    );
    Assert.isTrue(response.resumo.endsWith('Confirmas?'), response.resumo);
    Assert.areEqual(5, [SELECT COUNT() FROM Event], 'Nothing deleted yet');
  }

  @IsTest
  static void shouldDeleteOnlyWhatIsStillAheadInThatPlan_WhenConfirmed() {
    Test.startTest();
    LOBA_AnularPlano.Response response = run(WEEK, true);
    Test.stopTest();

    Assert.isTrue(response.sucesso, 'Deleted: ' + response.erro);
    Assert.areEqual(2, response.visitas, 'Visits deleted');
    Assert.areEqual(1, response.tarefas, 'Tasks deleted');
    Assert.areEqual('', response.semanaPlano, 'Nothing left to confirm');
    Set<String> eventsLeft = new Set<String>();
    for (Event left : [SELECT Subject FROM Event]) {
      eventsLeft.add(left.Subject);
    }
    Assert.areEqual(
      new Set<String>{
        'Visita passada',
        'Visita de outra semana',
        'Visita criada à mão'
      },
      eventsLeft,
      'Past, other week and hand-made visits stay'
    );
    Set<String> tasksLeft = new Set<String>();
    for (Task left : [SELECT Subject FROM Task]) {
      tasksLeft.add(left.Subject);
    }
    Assert.areEqual(
      new Set<String>{ 'Ligar feita', 'Tarefa criada à mão' },
      tasksLeft,
      'Done and hand-made tasks stay'
    );
  }

  @IsTest
  static void shouldKeepWhatTheRepChanged_WhenUndoingAPlan() {
    // Created two hours ago and saved again since: the rep moved this visit.
    markChangedByRep(new List<String>{ 'Visita futura 2' });

    LOBA_AnularPlano.Response preview = run(WEEK, false);

    Assert.areEqual(1, preview.visitas, 'Only the untouched future visit');
    Assert.areEqual(1, preview.tarefas, 'Open tasks of the week');
    Assert.isTrue(
      preview.resumo.contains(
        'Fica também 1 visita que alteraste depois de agendar.'
      ),
      preview.resumo
    );
    Assert.isTrue(preview.resumo.endsWith('Confirmas?'), preview.resumo);

    Test.startTest();
    LOBA_AnularPlano.Response deleted = run(WEEK, true);
    Test.stopTest();

    Assert.isTrue(deleted.sucesso, 'Deleted: ' + deleted.erro);
    Assert.areEqual(1, deleted.visitas, 'Visits deleted');
    Assert.areEqual(
      1,
      [SELECT COUNT() FROM Event WHERE Subject = 'Visita futura 2'],
      'The visit the rep changed stays'
    );
    Assert.isTrue(
      deleted.resumo.contains('que alteraste depois de agendar.'),
      deleted.resumo
    );
  }

  @IsTest
  static void shouldSayNothingIsLeftToUndo_WhenTheRepChangedEverything() {
    markChangedByRep(
      new List<String>{
        'Visita futura 1',
        'Visita futura 2',
        'Ligar por fazer'
      }
    );

    LOBA_AnularPlano.Response response = run(WEEK, false);

    Assert.isTrue(response.sucesso, 'Not an error');
    Assert.areEqual('', response.semanaPlano, 'Nothing to confirm');
    Assert.isTrue(
      response.resumo.contains(
        'só tem 2 visitas e 1 tarefa que alteraste depois de agendar: ficam'
      ),
      response.resumo
    );
    Assert.isTrue(response.resumo.endsWith('nada a anular.'), response.resumo);
  }

  @IsTest
  static void shouldCountOnlyALaterSave_AsTheRepsChange() {
    Datetime created = Datetime.newInstance(2026, 10, 19, 9, 0, 0);

    Assert.isFalse(
      LOBA_AnularPlano.changedByRep(created, created),
      'Never saved again'
    );
    Assert.isFalse(
      LOBA_AnularPlano.changedByRep(created, created.addSeconds(30)),
      'Saved again in the same moment: still the agent'
    );
    Assert.isTrue(
      LOBA_AnularPlano.changedByRep(created, created.addMinutes(5)),
      'Saved again later: the rep'
    );
    Assert.isFalse(
      LOBA_AnularPlano.changedByRep(null, created),
      'Without dates, the agent'
    );
  }

  @IsTest
  static void shouldTakeTheLatestPlanWithSomethingLeft_ForThisWeek() {
    LOBA_AnularPlano.Response response = run('esta semana', false);

    Assert.areEqual(
      OTHER_WEEK,
      response.semanaPlano,
      'The latest plan with a future visit: ' +
        response.resumo +
        ' / ' +
        response.erro
    );
  }

  @IsTest
  static void shouldReadNextWeekAndADay_AsTheirWeek() {
    Assert.areEqual(
      LOBA_PlanoSemana.isoWeek(Date.today().addDays(7)),
      LOBA_AnularPlano.weekOf('a próxima semana', Date.today()),
      'Next week'
    );
    Assert.areEqual(
      '2026-W49',
      LOBA_AnularPlano.weekOf('2026-12-02', Date.newInstance(2026, 10, 16)),
      'The week of a day'
    );
    Assert.areEqual(
      WEEK,
      LOBA_AnularPlano.weekOf(WEEK, Date.today()),
      'A week as it is'
    );
  }

  @IsTest
  static void shouldSayThereIsNothingToUndo_WhenAPlanHasNothingLeft() {
    LOBA_AnularPlano.Response response = run(
      LOBA_PlanoSemana.isoWeek(NEXT_MONDAY.addDays(35)),
      false
    );

    Assert.isTrue(response.sucesso, 'Not an error');
    Assert.isTrue(response.resumo.endsWith('nada a anular.'), response.resumo);
    Assert.areEqual('', response.semanaPlano, 'Nothing to confirm');
  }

  @IsTest
  static void shouldNeverDelete_WithoutTheExactWeekShown() {
    LOBA_AnularPlano.Response response = run('', true);

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.isTrue(
      response.erro.startsWith('Para anular, diz primeiro que plano'),
      response.erro
    );
    Assert.areEqual(5, [SELECT COUNT() FROM Event], 'Nothing deleted');
  }

  @IsTest
  static void shouldAskAgain_WhenTheWeekIsNotUnderstood() {
    LOBA_AnularPlano.Response response = run('qualquer coisa', false);

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.isTrue(
      response.erro.startsWith('Não percebi a semana'),
      response.erro
    );
  }

  private static LOBA_AnularPlano.Response run(String week, Boolean confirm) {
    LOBA_AnularPlano.Request request = new LOBA_AnularPlano.Request();
    request.semana = week;
    request.confirmar = confirm;
    return LOBA_AnularPlano.anular(
      new List<LOBA_AnularPlano.Request>{ request }
    )[0];
  }

  /** Moves the creation of these records two hours back, so their last save (the insert) reads as a later change. */
  private static void markChangedByRep(List<String> subjects) {
    Datetime twoHoursAgo = Datetime.now().addHours(-2);
    for (Event planned : [SELECT Id FROM Event WHERE Subject IN :subjects]) {
      Test.setCreatedDate(planned.Id, twoHoursAgo);
    }
    for (Task planned : [SELECT Id FROM Task WHERE Subject IN :subjects]) {
      Test.setCreatedDate(planned.Id, twoHoursAgo);
    }
  }

  private static Event event(String subject, Date day, String week) {
    return new Event(
      Subject = subject,
      ActivityDateTime = LOBA_DataHora.lisbon(
        day,
        Time.newInstance(10, 0, 0, 0)
      ),
      DurationInMinutes = 60,
      LOBA_Plano_Semana__c = week
    );
  }

  private static Task task(
    String subject,
    Date day,
    String week,
    Boolean done
  ) {
    return new Task(
      Subject = subject,
      ActivityDate = day,
      Status = done ? 'Completed' : 'Not Started',
      LOBA_Plano_Semana__c = week
    );
  }
}
