/**
 * Tests for LOBA_AC_PlanoSemanaTexto: the plan as the rep reads it. Plans are built by hand (no records). December
 * 2026: Monday 7, Tuesday 8, Wednesday 9, Friday 11.
 */
@IsTest
private class LOBA_AC_PlanoSemanaTextoTest {
  private static final Date MONDAY = Date.newInstance(2026, 12, 7);

  // ─── weekLabel and period ────────────────────────────────────────────

  @IsTest
  static void shouldLabelAWeekInsideAMonth() {
    Assert.areEqual(
      'semana 50 · 07 a 11/12/2026',
      LOBA_AC_PlanoSemanaTexto.weekLabel(plan(MONDAY, MONDAY.addDays(4))),
      'Day to full date'
    );
  }

  @IsTest
  static void shouldLabelAWeekAcrossAMonthEnd() {
    LOBA_AC_PlanoSemana plan = new LOBA_AC_PlanoSemana();
    plan.semana = LOBA_AC_PlanoSemana.isoWeek(Date.newInstance(2026, 9, 28));
    plan.inicio = Date.newInstance(2026, 9, 28);
    plan.fim = Date.newInstance(2026, 10, 2);

    Assert.areEqual(
      'semana 40 · 28/09 a 02/10/2026',
      LOBA_AC_PlanoSemanaTexto.weekLabel(plan),
      'Both months written'
    );
  }

  @IsTest
  static void shouldLabelAWeekAcrossAYearEnd() {
    LOBA_AC_PlanoSemana plan = new LOBA_AC_PlanoSemana();
    plan.semana = LOBA_AC_PlanoSemana.isoWeek(Date.newInstance(2026, 12, 28));
    plan.inicio = Date.newInstance(2026, 12, 28);
    plan.fim = Date.newInstance(2027, 1, 1);

    Assert.areEqual(
      'semana 53 · 28/12/2026 a 01/01/2027',
      LOBA_AC_PlanoSemanaTexto.weekLabel(plan),
      'Both years written'
    );
  }

  @IsTest
  static void shouldWritePeriodsAsTheRepReadsThem() {
    Assert.areEqual(
      '07 a 11/12/2026',
      LOBA_AC_PlanoSemanaTexto.period(
        Date.newInstance(2026, 12, 7),
        Date.newInstance(2026, 12, 11)
      ),
      'Same month'
    );
    Assert.areEqual(
      '28/09 a 02/10/2026',
      LOBA_AC_PlanoSemanaTexto.period(
        Date.newInstance(2026, 9, 28),
        Date.newInstance(2026, 10, 2)
      ),
      'Month end'
    );
    Assert.areEqual(
      '28/12/2026 a 01/01/2027',
      LOBA_AC_PlanoSemanaTexto.period(
        Date.newInstance(2026, 12, 28),
        Date.newInstance(2027, 1, 1)
      ),
      'Year end'
    );
    Assert.areEqual(
      '04/12/2026',
      LOBA_AC_PlanoSemanaTexto.period(
        Date.newInstance(2026, 12, 4),
        Date.newInstance(2026, 12, 4)
      ),
      'One day: not repeated'
    );
  }

  @IsTest
  static void shouldReadTheWeekNumber_AndLeaveOtherTextAsItIs() {
    Assert.areEqual(
      '7',
      LOBA_AC_PlanoSemanaTexto.weekNumber('2026-W07'),
      'No leading zero'
    );
    Assert.areEqual(
      '50',
      LOBA_AC_PlanoSemanaTexto.weekNumber('2026-W50'),
      'Two digits'
    );
    Assert.areEqual(
      'x',
      LOBA_AC_PlanoSemanaTexto.weekNumber('x'),
      'Not an ISO week'
    );
    Assert.isNull(LOBA_AC_PlanoSemanaTexto.weekNumber(null), 'Null stays null');
  }

  // ─── The text ────────────────────────────────────────────────────────

  @IsTest
  static void shouldWriteTheDaysInOrder_WithNumberedItemsAndTheirReasons() {
    LOBA_AC_PlanoSemana plan = plan(MONDAY, MONDAY.addDays(4));
    plan.itens.add(
      visit('Visita · Cliente A', MONDAY, '10:00', 'Fecha a 10/12')
    );
    plan.itens.add(visit('Visita · Cliente B', MONDAY, '14:30', null));
    plan.itens.add(task('Ligar · Cliente C', MONDAY, 'Sem contacto'));
    plan.itens.add(task('Mensagem · Cliente D', MONDAY.addDays(2), null));
    plan.renumber();

    List<String> lines = LOBA_AC_PlanoSemanaTexto.summary(plan).split('\n');

    Assert.areEqual(
      'Plano da semana 50 · 07 a 11/12/2026: 2 visitas e 2 tarefas.',
      lines[0],
      'Header with the counts'
    );
    Assert.areEqual('', lines[1], 'A blank line before the first day');
    Assert.areEqual('Segunda 07/12', lines[2], 'The day in words');
    Assert.areEqual(
      '- (1) 10:00 Visita · Cliente A — Fecha a 10/12',
      lines[3],
      'Visit with hour and reason'
    );
    Assert.areEqual(
      '- (2) 14:30 Visita · Cliente B',
      lines[4],
      'Visit without a reason'
    );
    Assert.areEqual(
      '- (3) Ligar · Cliente C — Sem contacto',
      lines[5],
      'A task has no hour'
    );
    Assert.areEqual('', lines[6], 'A blank line between days');
    Assert.areEqual('Quarta 09/12', lines[7], 'The next day with items');
    Assert.areEqual(
      '- (4) Mensagem · Cliente D',
      lines[8],
      'Numbered over the whole plan'
    );
    Assert.areEqual(9, lines.size(), 'Nothing else');
  }

  @IsTest
  static void shouldUseTheSingularForOneVisitAndOneTask() {
    LOBA_AC_PlanoSemana plan = plan(MONDAY, MONDAY.addDays(4));
    plan.itens.add(visit('Visita · Cliente A', MONDAY, '10:00', null));
    plan.itens.add(task('Ligar · Cliente C', MONDAY, null));
    plan.renumber();

    Assert.isTrue(
      LOBA_AC_PlanoSemanaTexto.summary(plan)
        .startsWith(
          'Plano da semana 50 · 07 a 11/12/2026: 1 visita e 1 tarefa.'
        ),
      'Singular counts'
    );
  }

  @IsTest
  static void shouldListTheHolidays_AndWhatWasLeftOut() {
    LOBA_AC_PlanoSemana plan = plan(MONDAY, MONDAY.addDays(4));
    plan.itens.add(task('Ligar · Cliente C', MONDAY, null));
    plan.renumber();
    LOBA_AC_PlanoSemana.Feriado holiday = new LOBA_AC_PlanoSemana.Feriado();
    holiday.dia = MONDAY.addDays(1);
    holiday.nome = 'Imaculada Conceição';
    plan.feriados.add(holiday);
    plan.jaMarcadas.addAll(new List<String>{ 'Cliente D', 'Cliente E' });
    plan.naoCabem.add('Cliente F');

    String text = LOBA_AC_PlanoSemanaTexto.summary(plan);

    Assert.isTrue(
      text.contains(
        'Feriados, sem nada marcado: terça 08/12 (Imaculada Conceição).'
      ),
      'Holidays: ' + text
    );
    Assert.isTrue(
      text.contains(
        'Já têm algo marcado nessa semana (fora do plano): Cliente D; Cliente E.'
      ),
      'Already planned: ' + text
    );
    Assert.isTrue(
      text.contains(
        'Não couberam (máximo ' +
          LOBA_AC_PlanoConfig.tasksPerDay() +
          ' tarefas por dia): Cliente F.'
      ),
      'Did not fit, with the configured maximum: ' + text
    );
  }

  @IsTest
  static void shouldShortenALongListOfNames() {
    LOBA_AC_PlanoSemana plan = plan(MONDAY, MONDAY.addDays(4));
    for (Integer i = 1; i <= 9; i++) {
      plan.jaMarcadas.add('Cliente ' + i);
    }

    String text = LOBA_AC_PlanoSemanaTexto.summary(plan);

    Assert.isTrue(
      text.contains(
        'Cliente 1; Cliente 2; Cliente 3; Cliente 4; Cliente 5; Cliente 6 e mais 3.'
      ),
      'Six names and the rest counted: ' + text
    );
    Assert.isFalse(text.contains('Cliente 7'), 'The seventh is not shown');
  }

  @IsTest
  static void shouldListTheRemindersUnderAlreadyPlanned_NeverNumbered() {
    LOBA_AC_PlanoSemana plan = plan(MONDAY, MONDAY.addDays(4));
    plan.itens.add(task('Ligar · Cliente C', MONDAY, null));
    plan.renumber();
    plan.lembretes.add(
      reminder('Reunião · Cliente Z', MONDAY.addDays(2), '15:00')
    );
    plan.lembretes.add(
      reminder('Evento · Cliente Y', MONDAY.addDays(2), '09:30')
    );
    plan.lembretes.add(reminder('Dia livre', MONDAY.addDays(1), null));

    List<String> lines = LOBA_AC_PlanoSemanaTexto.summary(plan).split('\n');

    Integer heading = lines.indexOf('Já marcado:');
    Assert.isTrue(heading > 0, 'The heading is there: ' + lines);
    Assert.areEqual('', lines[heading - 1], 'Set apart by a blank line');
    Assert.areEqual(
      '- terça 08/12 · Dia livre',
      lines[heading + 1],
      'Day order first'
    );
    Assert.areEqual(
      '- quarta 09/12 09:30 · Evento · Cliente Y',
      lines[heading + 2],
      'Then hour order'
    );
    Assert.areEqual(
      '- quarta 09/12 15:00 · Reunião · Cliente Z',
      lines[heading + 3],
      'Hour order'
    );
    Assert.areEqual(
      heading + 4,
      lines.size(),
      'Reminders are the end of the text'
    );
    for (String line : lines) {
      Assert.isFalse(
        line.startsWith('- (') && line.contains('Cliente Z'),
        'A reminder has no number'
      );
    }
  }

  @IsTest
  static void shouldCutALongListOfReminders() {
    LOBA_AC_PlanoSemana plan = plan(MONDAY, MONDAY.addDays(4));
    for (Integer i = 0; i < 12; i++) {
      plan.lembretes.add(
        reminder(
          'Evento ' + i,
          MONDAY.addDays(1),
          '1' + Math.mod(i, 10) + ':00'
        )
      );
    }

    List<String> lines = LOBA_AC_PlanoSemanaTexto.summary(plan).split('\n');

    Assert.areEqual(
      '- e mais 2',
      lines[lines.size() - 1],
      'The rest is counted'
    );
    Assert.areEqual(
      10,
      lines.size() - 1 - lines.indexOf('Já marcado:') - 1,
      'Ten shown'
    );
  }

  // ─── An empty plan ───────────────────────────────────────────────────

  @IsTest
  static void shouldSayPlainlyThatThereIsNothingToPlan() {
    LOBA_AC_PlanoSemana plan = plan(MONDAY, MONDAY.addDays(4));

    Assert.areEqual(
      'Plano da semana 50 · 07 a 11/12/2026: nada a planear com as fontes configuradas.',
      LOBA_AC_PlanoSemanaTexto.summary(plan),
      'Nothing but the statement'
    );
  }

  @IsTest
  static void shouldSayThatEverythingIsAlreadyPlanned_WhenOnlyNamesWereLeftOut() {
    LOBA_AC_PlanoSemana plan = plan(MONDAY, MONDAY.addDays(4));
    plan.jaMarcadas.add('Cliente D');

    List<String> lines = LOBA_AC_PlanoSemanaTexto.summary(plan).split('\n');

    Assert.areEqual(
      'Plano da semana 50 · 07 a 11/12/2026: nada novo a planear, o que havia já tem algo marcado nessa semana.',
      lines[0],
      'The reason is said'
    );
    Assert.isTrue(lines[2].contains('Cliente D'), 'And the names follow');
  }

  // ─── A week far ahead ────────────────────────────────────────────────

  @IsTest
  static void shouldNoteThatTheFactsAreOlder_ForAWeekMoreThanSevenDaysAhead() {
    LOBA_AC_PlanoSemana plan = plan(MONDAY, MONDAY.addDays(4));
    plan.itens.add(task('Ligar · Cliente C', MONDAY, null));
    plan.renumber();
    plan.geradoEm = MONDAY.addDays(-8);

    String header = LOBA_AC_PlanoSemanaTexto.summary(plan).split('\n')[0];

    Assert.isTrue(
      header.endsWith(
        'Feito com os dados de 29/11: até lá, as datas podem mudar.'
      ),
      'The note names the day the facts are from: ' + header
    );
  }

  @IsTest
  static void shouldNotNoteAnything_ForAWeekWithinSevenDays() {
    LOBA_AC_PlanoSemana plan = plan(MONDAY, MONDAY.addDays(4));
    plan.itens.add(task('Ligar · Cliente C', MONDAY, null));
    plan.renumber();
    plan.geradoEm = MONDAY.addDays(-7);

    Assert.isFalse(
      LOBA_AC_PlanoSemanaTexto.summary(plan).contains('Feito com os dados'),
      'Seven days is still fresh'
    );
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static LOBA_AC_PlanoSemana plan(Date first, Date last) {
    LOBA_AC_PlanoSemana plan = new LOBA_AC_PlanoSemana();
    plan.semana = LOBA_AC_PlanoSemana.isoWeek(first);
    plan.inicio = first;
    plan.fim = last;
    plan.geradoEm = first;
    return plan;
  }

  private static LOBA_AC_PlanoSemana.Item visit(
    String subject,
    Date day,
    String hour,
    String reason
  ) {
    LOBA_AC_PlanoSemana.Item item = task(subject, day, reason);
    item.tipo = LOBA_AC_PlanoSemana.TYPE_VISIT;
    item.acao = LOBA_AC_FontePlano.VISITA;
    item.hora = hour;
    return item;
  }

  private static LOBA_AC_PlanoSemana.Item task(
    String subject,
    Date day,
    String reason
  ) {
    LOBA_AC_PlanoSemana.Item item = new LOBA_AC_PlanoSemana.Item();
    item.tipo = LOBA_AC_PlanoSemana.TYPE_CALL;
    item.acao = LOBA_AC_FontePlano.CHAMADA;
    item.assunto = subject;
    item.motivo = reason;
    item.dia = day;
    return item;
  }

  private static LOBA_AC_PlanoSemana.Item reminder(
    String subject,
    Date day,
    String hour
  ) {
    LOBA_AC_PlanoSemana.Item item = task(subject, day, null);
    item.tipo = LOBA_AC_PlanoSemana.TYPE_REMINDER;
    item.acao = LOBA_AC_FontePlano.LEMBRETE;
    item.hora = hour;
    return item;
  }
}
