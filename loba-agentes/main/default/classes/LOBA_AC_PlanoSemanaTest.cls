/**
 * Tests for the week plan object (LOBA_AC_PlanoSemana: JSON, numbering, ISO week, items).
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
    Assert.isTrue(parsed.itens[1].fixo, 'Fixed flag');
    Assert.areEqual(1, parsed.lembretes.size(), 'Reminders');
    Assert.isTrue(parsed.lembretes[0].isReminder(), 'A reminder');
    Assert.isNull(parsed.lembretes[0].numero, 'Never numbered');
  }

  @IsTest
  static void shouldCopyAnItemWithoutSharingIt() {
    LOBA_AC_PlanoSemana.Item original = samplePlan().itens[0];
    original.lat = 41.15;
    original.lon = -8.61;

    LOBA_AC_PlanoSemana.Item copy = original.copy();
    copy.assunto = 'Outro';

    Assert.areEqual('Visita · Cliente A', original.assunto, 'Original kept');
    Assert.areEqual(original.dia, copy.dia, 'Day copied');
    Assert.areEqual(41.15, copy.lat, 'Latitude copied');
    Assert.isTrue(copy.isVisit(), 'Same type');
  }

  @IsTest
  static void shouldCountVisitsByTypeAndTasksAsTheRest() {
    LOBA_AC_PlanoSemana plan = samplePlan();
    plan.itens.add(
      item(LOBA_AC_PlanoSemana.TYPE_MESSAGE, MONDAY, null, 'M', null)
    );
    plan.itens.add(
      item(LOBA_AC_PlanoSemana.TYPE_TASK, MONDAY, null, 'T', null)
    );
    plan.renumber();

    Assert.areEqual(2, plan.visits(), 'Visits');
    Assert.areEqual(3, plan.tasks(), 'A call, a message and a task');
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
    Assert.areEqual('Visita · Cliente A', plan.itens[0].assunto, 'First kept');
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

  /** Monday: two visits; Tuesday: a call; Wednesday: a reminder. */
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
        'Visita · Cliente A',
        'Alto 60, alerta escalado'
      )
    );
    LOBA_AC_PlanoSemana.Item prospect = item(
      LOBA_AC_PlanoSemana.TYPE_VISIT,
      MONDAY,
      '11:30',
      'Visita · Cliente B',
      'Hotel 4 estrelas, Potencial A'
    );
    prospect.fixo = true;
    plan.itens.add(prospect);
    plan.lembretes.add(
      item(
        LOBA_AC_PlanoSemana.TYPE_REMINDER,
        MONDAY.addDays(2),
        '15:00',
        'Evento · Cliente C',
        null
      )
    );
    plan.itens.add(
      item(
        LOBA_AC_PlanoSemana.TYPE_CALL,
        MONDAY.addDays(1),
        null,
        'Ligar a Maria · Cliente A',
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
    item.acao = type == LOBA_AC_PlanoSemana.TYPE_CALL ? 'Chamada' : type;
    item.fixo = false;
    return item;
  }
}
