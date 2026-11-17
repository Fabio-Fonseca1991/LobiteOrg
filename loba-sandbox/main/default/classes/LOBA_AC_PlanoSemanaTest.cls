/**
 * Tests for the week plan object (LOBA_AC_PlanoSemana: JSON, numbering, ISO week) and its text (LOBA_PlanoSemanaTexto).
 * No records: a small plan for Monday 19 to Friday 23 October 2026 built by hand.
 */
@IsTest
private class LOBA_AC_PlanoSemanaTest {
  private static final Date MONDAY = Date.newInstance(2026, 10, 19);

  @IsTest
  static void shouldKeepEveryField_WhenSerialisedAndParsed() {
    LOBA_AC_PlanoSemana plan = samplePlan();

    LOBA_AC_PlanoSemana parsed = LOBA_AC_PlanoSemana.fromJson(plan.toJson());

    Assert.areEqual(
      plan.toJson(),
      parsed.toJson(),
      'Same plan after the round trip'
    );
    Assert.areEqual('2026-W43', parsed.semana, 'Week');
    Assert.areEqual(3, parsed.itens.size(), 'Items');
    Assert.areEqual('11:30', parsed.itens[1].hora, 'Visit time');
    Assert.isTrue(parsed.itens[1].prospecao, 'Prospect flag');
  }

  @IsTest
  static void shouldFillEmptyLists_WhenParsingAPlanWithoutThem() {
    LOBA_AC_PlanoSemana parsed = LOBA_AC_PlanoSemana.fromJson(
      '{"semana":"2026-W43"}'
    );

    Assert.areEqual(0, parsed.itens.size(), 'Items');
    Assert.areEqual(0, parsed.feriados.size(), 'Holidays');
    Assert.areEqual(0, parsed.jaMarcadas.size(), 'Already planned');
    Assert.areEqual(0, parsed.naoCabem.size(), 'Did not fit');
  }

  @IsTest
  static void shouldRenumberTheRest_WhenItemsAreRemoved() {
    LOBA_AC_PlanoSemana plan = samplePlan();

    plan.remove(new Set<Integer>{ 2 });

    Assert.areEqual(2, plan.itens.size(), 'One removed');
    Assert.areEqual(
      'Visita · Grande Real',
      plan.itens[0].assunto,
      'First kept'
    );
    Assert.areEqual(2, plan.itens[1].numero, 'The task is now number 2');
    Assert.areEqual(1, plan.visits(), 'Visits');
    Assert.areEqual(1, plan.tasks(), 'Tasks');
  }

  @IsTest
  static void shouldListNumbersThePlanDoesNotHave() {
    LOBA_AC_PlanoSemana plan = samplePlan();

    List<Integer> unknown = plan.unknownNumbers(new Set<Integer>{ 9, 2, 4 });

    Assert.areEqual(new List<Integer>{ 4, 9 }, unknown, 'Unknown, ascending');
  }

  @IsTest
  static void shouldGiveTheIsoWeek_AcrossTheYearEnd() {
    Assert.areEqual(
      '2026-W43',
      LOBA_AC_PlanoSemana.isoWeek(MONDAY.addDays(4)),
      'A Friday'
    );
    Assert.areEqual(
      '2026-W53',
      LOBA_AC_PlanoSemana.isoWeek(Date.newInstance(2027, 1, 1)),
      '1 January 2027 is in 2026-W53'
    );
    Assert.areEqual(
      '2026-W01',
      LOBA_AC_PlanoSemana.isoWeek(Date.newInstance(2026, 1, 1)),
      'A Thursday starts week 1'
    );
  }

  @IsTest
  static void shouldFindTheMondayOfAnyDay() {
    Assert.areEqual(
      MONDAY,
      LOBA_AC_PlanoSemana.mondayOf(MONDAY.addDays(6)),
      'From Sunday'
    );
    Assert.areEqual(
      MONDAY,
      LOBA_AC_PlanoSemana.mondayOf(MONDAY),
      'From Monday'
    );
    Assert.areEqual(
      4,
      LOBA_AC_PlanoSemana.weekdayIndex(MONDAY.addDays(4)),
      'Friday is 4'
    );
  }

  @IsTest
  static void shouldWriteThePlanByDay_WithNumbersHoursAndReasons() {
    String text = LOBA_PlanoSemanaTexto.summary(samplePlan());

    List<String> lines = text.split('\n');
    Assert.areEqual(
      'Plano da semana 43 · 19 a 23/10/2026: 2 visitas e 1 tarefa.',
      lines[0],
      'Header'
    );
    Assert.areEqual('Segunda 19/10 · Algarve', lines[2], 'Day with its region');
    Assert.areEqual(
      '- (1) 10:00 Visita · Grande Real — Alto 60, alerta escalado',
      lines[3],
      'Deal visit'
    );
    Assert.areEqual(
      '- (2) 11:30 Prospeção · Holiday Inn — Hotel 4 estrelas, Potencial A',
      lines[4],
      'Prospect visit'
    );
    Assert.areEqual('Terça 20/10', lines[6], 'Day of tasks only');
    Assert.areEqual(
      '- (3) Ligar a Rui Matos · Grande Real',
      lines[7],
      'Task without reason'
    );
  }

  @IsTest
  static void shouldMentionHolidaysAndWhatWasLeftOut() {
    LOBA_AC_PlanoSemana plan = samplePlan();
    LOBA_AC_PlanoSemana.Feriado holiday = new LOBA_AC_PlanoSemana.Feriado();
    holiday.dia = MONDAY.addDays(2);
    holiday.nome = 'Feriado de teste';
    plan.feriados.add(holiday);
    plan.jaMarcadas.add('Pousada de Viseu');
    plan.naoCabem.add('Café Arcada');

    String text = LOBA_PlanoSemanaTexto.summary(plan);

    Assert.isTrue(
      text.contains(
        'Feriados, sem nada marcado: quarta 21/10 (Feriado de teste).'
      ),
      text
    );
    Assert.isTrue(
      text.contains(
        'Já têm algo marcado esta semana (fora do plano): Pousada de Viseu.'
      ),
      text
    );
    Assert.isTrue(
      text.contains('Não couberam (máximo 6 tarefas por dia): Café Arcada.'),
      text
    );
  }

  @IsTest
  static void shouldSayTheFactsAreFromToday_WhenTheWeekIsFarAhead() {
    LOBA_AC_PlanoSemana plan = samplePlan();
    plan.geradoEm = MONDAY.addDays(-14);

    String header = LOBA_PlanoSemanaTexto.summary(plan).split('\n')[0];

    Assert.areEqual(
      'Plano da semana 43 · 19 a 23/10/2026: 2 visitas e 1 tarefa. Feito com os dados de 05/10: até lá, o risco e as datas podem mudar.',
      header,
      'Two weeks ahead'
    );
  }

  @IsTest
  static void shouldNotAddTheNote_WhenTheWeekIsNextWeek() {
    LOBA_AC_PlanoSemana plan = samplePlan();
    plan.geradoEm = MONDAY.addDays(-3);

    String header = LOBA_PlanoSemanaTexto.summary(plan).split('\n')[0];

    Assert.isTrue(header.endsWith('2 visitas e 1 tarefa.'), header);
  }

  @IsTest
  static void shouldSayThereIsNothingToPlan_WhenThePlanIsEmpty() {
    LOBA_AC_PlanoSemana plan = samplePlan();
    plan.itens.clear();

    String text = LOBA_PlanoSemanaTexto.summary(plan);

    Assert.isTrue(
      text.startsWith(
        'Plano da semana 43 · 19 a 23/10/2026: nada novo a planear. Não tens'
      ),
      text
    );
  }

  @IsTest
  static void shouldListAtMostSixNames_ThenSayHowManyMore() {
    LOBA_AC_PlanoSemana plan = samplePlan();
    for (Integer i = 1; i <= 8; i++) {
      plan.jaMarcadas.add('Hotel ' + i);
    }

    String text = LOBA_PlanoSemanaTexto.summary(plan);

    Assert.isTrue(
      text.contains(
        '(fora do plano): Hotel 1; Hotel 2; Hotel 3; Hotel 4; Hotel 5; Hotel 6 e mais 2.'
      ),
      text
    );
  }

  @IsTest
  static void shouldWriteAPeriodAsTheRepReadsIt() {
    Assert.areEqual(
      '19 a 23/10/2026',
      LOBA_PlanoSemanaTexto.period(MONDAY, MONDAY.addDays(4)),
      'Same month'
    );
    Assert.areEqual(
      '28/09 a 02/10/2026',
      LOBA_PlanoSemanaTexto.period(
        Date.newInstance(2026, 9, 28),
        Date.newInstance(2026, 10, 2)
      ),
      'Two months'
    );
    Assert.areEqual(
      '28/12/2026 a 01/01/2027',
      LOBA_PlanoSemanaTexto.period(
        Date.newInstance(2026, 12, 28),
        Date.newInstance(2027, 1, 1)
      ),
      'Two years'
    );
    Assert.areEqual(
      'semana 43 · 19 a 23/10/2026',
      LOBA_PlanoSemanaTexto.weekLabel(samplePlan()),
      'Week label'
    );
  }

  @IsTest
  static void shouldFindTheMondayOfAnIsoWeek() {
    Assert.areEqual(
      MONDAY,
      LOBA_AC_PlanoSemana.mondayOfIsoWeek('2026-W43'),
      'Week 43 of 2026'
    );
    Assert.areEqual(
      Date.newInstance(2026, 12, 28),
      LOBA_AC_PlanoSemana.mondayOfIsoWeek('2026-W53'),
      'The last week of 2026'
    );
    Assert.isNull(LOBA_AC_PlanoSemana.mondayOfIsoWeek('43'), 'Not a week');
  }

  /** Monday: a deal visit and a prospect visit in the Algarve; Tuesday: a call. */
  private static LOBA_AC_PlanoSemana samplePlan() {
    LOBA_AC_PlanoSemana plan = new LOBA_AC_PlanoSemana();
    plan.semana = LOBA_AC_PlanoSemana.isoWeek(MONDAY);
    plan.inicio = MONDAY;
    plan.fim = MONDAY.addDays(4);
    plan.itens.add(
      item(
        LOBA_AC_PlanoSemana.TYPE_VISIT,
        MONDAY,
        '10:00',
        'Visita · Grande Real',
        'Alto 60, alerta escalado'
      )
    );
    LOBA_AC_PlanoSemana.Item prospect = item(
      LOBA_AC_PlanoSemana.TYPE_VISIT,
      MONDAY,
      '11:30',
      'Prospeção · Holiday Inn',
      'Hotel 4 estrelas, Potencial A'
    );
    prospect.prospecao = true;
    plan.itens.add(prospect);
    plan.itens.add(
      item(
        LOBA_AC_PlanoSemana.TYPE_CALL,
        MONDAY.addDays(1),
        null,
        'Ligar a Rui Matos · Grande Real',
        null
      )
    );
    plan.renumber();
    return plan;
  }

  private static LOBA_AC_PlanoSemana.Item item(
    String type,
    Date day,
    String hour,
    String subject,
    String reason
  ) {
    LOBA_AC_PlanoSemana.Item item = new LOBA_AC_PlanoSemana.Item();
    item.tipo = type;
    item.dia = day;
    item.hora = hour;
    item.assunto = subject;
    item.motivo = reason;
    item.regiao = 'Algarve';
    item.prospecao = false;
    return item;
  }
}
