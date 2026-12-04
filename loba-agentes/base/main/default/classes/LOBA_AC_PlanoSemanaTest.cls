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

  @IsTest
  static void shouldKeepEveryFieldOfTheItem_AndOfThePlan_WhenSerialisedAndParsed() {
    LOBA_AC_PlanoSemana plan = new LOBA_AC_PlanoSemana();
    plan.semana = '2026-W50';
    plan.inicio = Date.newInstance(2026, 12, 7);
    plan.fim = Date.newInstance(2026, 12, 11);
    plan.geradoEm = Date.newInstance(2026, 12, 4);
    LOBA_AC_PlanoSemana.Feriado holiday = new LOBA_AC_PlanoSemana.Feriado();
    holiday.dia = Date.newInstance(2026, 12, 8);
    holiday.nome = 'Feriado';
    plan.feriados.add(holiday);
    plan.jaMarcadas.add('Cliente D');
    plan.naoCabem.add('Cliente E');
    LOBA_AC_PlanoSemana.Item full = new LOBA_AC_PlanoSemana.Item();
    full.tipo = LOBA_AC_PlanoSemana.TYPE_CALL;
    full.acao = 'Visita';
    full.fonte = 'Fonte_Um';
    full.ordem = 21;
    full.diaAlvo = 2;
    full.dia = plan.inicio;
    full.hora = '10:00';
    full.fixo = true;
    full.whatId = Id.valueOf('006000000000001');
    full.whoId = Id.valueOf('003000000000001');
    full.contaId = Id.valueOf('001000000000001');
    full.conta = 'Cliente A';
    full.cliente = 'Negócio A';
    full.contacto = 'Maria';
    full.local = 'Porto';
    full.lat = 41.15;
    full.lon = -8.61;
    full.assunto = 'Marcar visita · Cliente A';
    full.motivo = 'Fecha a 10/12';
    full.alta = true;
    plan.itens.add(full);
    plan.renumber();

    LOBA_AC_PlanoSemana parsed = LOBA_AC_PlanoSemana.fromJson(plan.toJson());

    LOBA_AC_PlanoSemana.Item back = parsed.itens[0];
    Assert.areEqual(1, back.numero, 'Number');
    Assert.areEqual(full.tipo, back.tipo, 'Type');
    Assert.areEqual(full.acao, back.acao, 'Action');
    Assert.areEqual(full.fonte, back.fonte, 'Source');
    Assert.areEqual(full.ordem, back.ordem, 'Order');
    Assert.areEqual(full.diaAlvo, back.diaAlvo, 'Target day');
    Assert.areEqual(full.dia, back.dia, 'Day');
    Assert.areEqual(full.hora, back.hora, 'Hour');
    Assert.areEqual(full.fixo, back.fixo, 'Fixed');
    Assert.areEqual(full.whatId, back.whatId, 'What');
    Assert.areEqual(full.whoId, back.whoId, 'Who');
    Assert.areEqual(full.contaId, back.contaId, 'Account Id');
    Assert.areEqual(full.conta, back.conta, 'Account');
    Assert.areEqual(full.cliente, back.cliente, 'Client');
    Assert.areEqual(full.contacto, back.contacto, 'Person');
    Assert.areEqual(full.local, back.local, 'Place');
    Assert.areEqual(41.15, back.lat, 'Latitude');
    Assert.areEqual(-8.61, back.lon, 'Longitude');
    Assert.areEqual(full.assunto, back.assunto, 'Subject');
    Assert.areEqual(full.motivo, back.motivo, 'Reason');
    Assert.isTrue(back.alta, 'High priority');
    Assert.areEqual(plan.geradoEm, parsed.geradoEm, 'Made on');
    Assert.areEqual(plan.fim, parsed.fim, 'Last day');
    Assert.areEqual('Feriado', parsed.feriados[0].nome, 'Holiday');
    Assert.areEqual(holiday.dia, parsed.feriados[0].dia, 'Holiday day');
    Assert.areEqual(plan.jaMarcadas, parsed.jaMarcadas, 'Already planned');
    Assert.areEqual(plan.naoCabem, parsed.naoCabem, 'Did not fit');
  }

  @IsTest
  static void shouldLeaveNullsOutOfTheJson_AndUseTheContractsNames() {
    LOBA_AC_PlanoSemana plan = samplePlan();

    Map<String, Object> raw = (Map<String, Object>) JSON.deserializeUntyped(
      plan.toJson()
    );

    Assert.isTrue(raw.containsKey('itens'), 'Items');
    Assert.isTrue(raw.containsKey('lembretes'), 'Reminders');
    Map<String, Object> reminder = (Map<String, Object>) ((List<Object>) raw.get(
      'lembretes'
    ))[0];
    Assert.isFalse(reminder.containsKey('numero'), 'A reminder has no number');
    Assert.isFalse(reminder.containsKey('whatId'), 'Nulls are left out');
    Assert.areEqual('Lembrete', reminder.get('tipo'), 'Type');
  }

  @IsTest
  static void shouldTakeSeveralItemsOut_AndIgnoreNumbersThatAreNotThere() {
    LOBA_AC_PlanoSemana plan = samplePlan();

    plan.remove(new Set<Integer>{ 1, 3, 9 });

    Assert.areEqual(1, plan.itens.size(), 'One left');
    Assert.areEqual('Visita · Cliente B', plan.itens[0].assunto, 'The second');
    Assert.areEqual(1, plan.itens[0].numero, 'Numbered from 1 again');
    plan.remove(new Set<Integer>());
    Assert.areEqual(1, plan.itens.size(), 'Nothing to remove');
    Assert.isTrue(
      plan.unknownNumbers(new Set<Integer>{ 1 }).isEmpty(),
      'Number 1 exists'
    );
  }

  @IsTest
  static void shouldFindTheIsoWeeksAroundAYearEnd_BothWays() {
    Assert.areEqual(
      '2025-W01',
      LOBA_AC_PlanoSemana.isoWeek(Date.newInstance(2024, 12, 30)),
      'Monday 30/12/2024 is week 1 of 2025'
    );
    Assert.areEqual(
      '2020-W53',
      LOBA_AC_PlanoSemana.isoWeek(Date.newInstance(2021, 1, 3)),
      'Sunday 3/1/2021 is week 53 of 2020'
    );
    Assert.areEqual(
      Date.newInstance(2024, 12, 30),
      LOBA_AC_PlanoSemana.mondayOfIsoWeek('2025-W01'),
      'Week 1 of 2025 starts in 2024'
    );
    Assert.areEqual(
      Date.newInstance(2026, 12, 28),
      LOBA_AC_PlanoSemana.mondayOfIsoWeek(
        LOBA_AC_PlanoSemana.isoWeek(Date.newInstance(2027, 1, 1))
      ),
      'The week of 1 January 2027 round-trips'
    );
    Assert.isNull(LOBA_AC_PlanoSemana.mondayOfIsoWeek(null), 'Null');
    Assert.isNull(LOBA_AC_PlanoSemana.mondayOfIsoWeek('2026-43'), 'No W');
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
