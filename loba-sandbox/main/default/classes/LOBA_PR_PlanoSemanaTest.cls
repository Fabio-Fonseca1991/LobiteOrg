/**
 * Tests for the week plan object (LOBA_PR_PlanoSemana: JSON, numbering, ISO week).
 * No records: a small plan for Monday 19 to Friday 23 October 2026 built by hand.
 * Clone of LOBA_PlanoSemanaTest (Quotation Manager v28), 2026-11-18.
 * Not cloned: the original's seven tests of the plan's text (shouldWriteThePlanByDay_WithNumbersHoursAndReasons to
 * shouldWriteAPeriodAsTheRepReadsIt), which check the non-cloned class LOBA_PlanoSemanaTexto.
 */
@IsTest
private class LOBA_PR_PlanoSemanaTest {
  private static final Date MONDAY = Date.newInstance(2026, 10, 19);

  @IsTest
  static void shouldKeepEveryField_WhenSerialisedAndParsed() {
    LOBA_PR_PlanoSemana plan = samplePlan();

    LOBA_PR_PlanoSemana parsed = LOBA_PR_PlanoSemana.fromJson(plan.toJson());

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
    LOBA_PR_PlanoSemana parsed = LOBA_PR_PlanoSemana.fromJson(
      '{"semana":"2026-W43"}'
    );

    Assert.areEqual(0, parsed.itens.size(), 'Items');
    Assert.areEqual(0, parsed.feriados.size(), 'Holidays');
    Assert.areEqual(0, parsed.jaMarcadas.size(), 'Already planned');
    Assert.areEqual(0, parsed.naoCabem.size(), 'Did not fit');
  }

  @IsTest
  static void shouldRenumberTheRest_WhenItemsAreRemoved() {
    LOBA_PR_PlanoSemana plan = samplePlan();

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
    LOBA_PR_PlanoSemana plan = samplePlan();

    List<Integer> unknown = plan.unknownNumbers(new Set<Integer>{ 9, 2, 4 });

    Assert.areEqual(new List<Integer>{ 4, 9 }, unknown, 'Unknown, ascending');
  }

  @IsTest
  static void shouldGiveTheIsoWeek_AcrossTheYearEnd() {
    Assert.areEqual(
      '2026-W43',
      LOBA_PR_PlanoSemana.isoWeek(MONDAY.addDays(4)),
      'A Friday'
    );
    Assert.areEqual(
      '2026-W53',
      LOBA_PR_PlanoSemana.isoWeek(Date.newInstance(2027, 1, 1)),
      '1 January 2027 is in 2026-W53'
    );
    Assert.areEqual(
      '2026-W01',
      LOBA_PR_PlanoSemana.isoWeek(Date.newInstance(2026, 1, 1)),
      'A Thursday starts week 1'
    );
  }

  @IsTest
  static void shouldFindTheMondayOfAnyDay() {
    Assert.areEqual(
      MONDAY,
      LOBA_PR_PlanoSemana.mondayOf(MONDAY.addDays(6)),
      'From Sunday'
    );
    Assert.areEqual(
      MONDAY,
      LOBA_PR_PlanoSemana.mondayOf(MONDAY),
      'From Monday'
    );
    Assert.areEqual(
      4,
      LOBA_PR_PlanoSemana.weekdayIndex(MONDAY.addDays(4)),
      'Friday is 4'
    );
  }

  @IsTest
  static void shouldFindTheMondayOfAnIsoWeek() {
    Assert.areEqual(
      MONDAY,
      LOBA_PR_PlanoSemana.mondayOfIsoWeek('2026-W43'),
      'Week 43 of 2026'
    );
    Assert.areEqual(
      Date.newInstance(2026, 12, 28),
      LOBA_PR_PlanoSemana.mondayOfIsoWeek('2026-W53'),
      'The last week of 2026'
    );
    Assert.isNull(LOBA_PR_PlanoSemana.mondayOfIsoWeek('43'), 'Not a week');
  }

  /** Monday: a deal visit and a prospect visit in the Algarve; Tuesday: a call. */
  private static LOBA_PR_PlanoSemana samplePlan() {
    LOBA_PR_PlanoSemana plan = new LOBA_PR_PlanoSemana();
    plan.semana = LOBA_PR_PlanoSemana.isoWeek(MONDAY);
    plan.inicio = MONDAY;
    plan.fim = MONDAY.addDays(4);
    plan.itens.add(
      item(
        LOBA_PR_PlanoSemana.TYPE_VISIT,
        MONDAY,
        '10:00',
        'Visita · Grande Real',
        'Alto 60, alerta escalado'
      )
    );
    LOBA_PR_PlanoSemana.Item prospect = item(
      LOBA_PR_PlanoSemana.TYPE_VISIT,
      MONDAY,
      '11:30',
      'Prospeção · Holiday Inn',
      'Hotel 4 estrelas, Potencial A'
    );
    prospect.prospecao = true;
    plan.itens.add(prospect);
    plan.itens.add(
      item(
        LOBA_PR_PlanoSemana.TYPE_CALL,
        MONDAY.addDays(1),
        null,
        'Ligar a Rui Matos · Grande Real',
        null
      )
    );
    plan.renumber();
    return plan;
  }

  private static LOBA_PR_PlanoSemana.Item item(
    String type,
    Date day,
    String hour,
    String subject,
    String reason
  ) {
    LOBA_PR_PlanoSemana.Item item = new LOBA_PR_PlanoSemana.Item();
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
