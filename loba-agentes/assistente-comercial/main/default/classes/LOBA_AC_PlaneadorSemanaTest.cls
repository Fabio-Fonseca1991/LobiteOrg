/**
 * Tests for the week planner's placement rules (LOBA_AC_PlaneadorSemana, LOBA_AC_PlaneadorDia; docs/produto/planeador.md
 * rules R5 and R11 to R22). Pure logic: the input is built by hand, no records. A fixed week (Monday 4 March 2030, made
 * on the Friday before); places and coordinates are made up. Hours are the configured slots, so the tests do not
 * depend on the user's time zone.
 */
@IsTest
private class LOBA_AC_PlaneadorSemanaTest {
  private static final Date MONDAY = Date.newInstance(2030, 3, 4);
  private static final Date TODAY = MONDAY.addDays(-3);
  private static final Datetime NOW = LOBA_AC_PlaneadorSemana.slotStart(
    TODAY,
    '09:00'
  );
  private static final List<Decimal> CITY_A = new List<Decimal>{
    38.7223,
    -9.1393
  };
  private static final List<Decimal> CITY_B = new List<Decimal>{
    37.0891,
    -8.2479
  };
  private static final List<Decimal> CITY_C = new List<Decimal>{
    41.1579,
    -8.6291
  };
  private static final List<Decimal> FAR = new List<Decimal>{
    41.8061,
    -6.7567
  };
  private static Integer idCounter = 0;

  // ─── Visit, call, message or task ────────────────────────────────────

  @IsTest
  static void shouldPutAVisitOnTheFirstFreeSlot() {
    LOBA_AC_PlanoSemana plan = plan(
      entrada(
        new List<LOBA_AC_PlanoSemana.Item>{ visit('Cliente A', 'Lisboa', 7) }
      )
    );

    LOBA_AC_PlanoSemana.Item item = plan.itens[0];
    Assert.areEqual(LOBA_AC_PlanoSemana.TYPE_VISIT, item.tipo, 'An event');
    Assert.areEqual(LOBA_AC_FontePlano.VISITA, item.acao, 'Action kept');
    Assert.areEqual(MONDAY, item.dia, 'First working day');
    Assert.areEqual('10:00', item.hora, 'First slot');
    Assert.areEqual(1, item.numero, 'Numbered from 1');
    Assert.areEqual(7, item.ordem, 'Row order kept');
    Assert.areEqual('Visita · Cliente A', item.assunto, 'Subject kept');
    Assert.areEqual('Motivo Cliente A', item.motivo, 'Reason kept');
    Assert.isFalse(item.fixo, 'Undated');
  }

  @IsTest
  static void shouldMapEachActionToItsItemType() {
    List<LOBA_AC_PlanoSemana.Item> items = new List<LOBA_AC_PlanoSemana.Item>{
      task('Chama', LOBA_AC_FontePlano.CHAMADA, 1, null),
      task('Manda', LOBA_AC_FontePlano.MENSAGEM, 2, null),
      task('Faz', LOBA_AC_FontePlano.TAREFA, 3, null)
    };

    LOBA_AC_PlanoSemana plan = plan(entrada(items));

    Assert.areEqual(
      LOBA_AC_PlanoSemana.TYPE_CALL,
      itemOf(plan, 'Chama').tipo,
      'A call'
    );
    Assert.areEqual(
      LOBA_AC_PlanoSemana.TYPE_MESSAGE,
      itemOf(plan, 'Manda').tipo,
      'A message'
    );
    Assert.areEqual(
      LOBA_AC_PlanoSemana.TYPE_TASK,
      itemOf(plan, 'Faz').tipo,
      'A task'
    );
    Assert.areEqual(
      LOBA_AC_FontePlano.MENSAGEM,
      itemOf(plan, 'Manda').acao,
      'Action kept'
    );
    Assert.isNull(itemOf(plan, 'Faz').hora, 'Tasks have no hour');
  }

  @IsTest
  static void shouldTurnTheVisitsOfAListedPlaceIntoCalls() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.PLAN_NO_VISIT_PLACES,
      'Ilhas Azuis; Madeira'
    );
    List<LOBA_AC_PlanoSemana.Item> items = new List<LOBA_AC_PlanoSemana.Item>{
      visit('Cliente Ilha', 'ILHAS azuis', 1),
      visit('Cliente Norte', 'Porto', 2)
    };

    LOBA_AC_PlanoSemana plan = plan(entrada(items));

    LOBA_AC_PlanoSemana.Item island = itemOf(plan, 'Cliente Ilha');
    Assert.areEqual(LOBA_AC_PlanoSemana.TYPE_CALL, island.tipo, 'A call');
    Assert.areEqual(
      LOBA_AC_FontePlano.CHAMADA,
      island.acao,
      'The action is a call'
    );
    Assert.areEqual(
      'Visita · Cliente Ilha',
      island.assunto,
      'No «Marcar visita» prefix: it was never a visit'
    );
    Assert.areEqual(
      LOBA_AC_PlanoSemana.TYPE_VISIT,
      itemOf(plan, 'Cliente Norte').tipo,
      'Other places are visited'
    );
  }

  // ─── Visit days ──────────────────────────────────────────────────────

  @IsTest
  static void shouldGiveEachPlaceItsOwnDay_InRowOrder() {
    List<LOBA_AC_PlanoSemana.Item> items = new List<LOBA_AC_PlanoSemana.Item>{
      visit('Cliente C', 'Cidade C', 3),
      visit('Cliente A', 'Cidade A', 2),
      visit('Cliente B', 'Cidade B', 1)
    };

    LOBA_AC_PlanoSemana plan = plan(entrada(items));

    Assert.areEqual(MONDAY, itemOf(plan, 'Cliente B').dia, 'Row 1 first');
    Assert.areEqual(
      MONDAY.addDays(1),
      itemOf(plan, 'Cliente A').dia,
      'Row 2 next'
    );
    Assert.areEqual(
      MONDAY.addDays(2),
      itemOf(plan, 'Cliente C').dia,
      'Row 3 last'
    );
    Assert.areEqual(
      '10:00',
      itemOf(plan, 'Cliente A').hora,
      'First slot of its day'
    );
  }

  @IsTest
  static void shouldPlanThreeVisitsADay_WhenThePlaceHasThree() {
    LOBA_AC_PlanoSemana plan = plan(entrada(visits(3, 'Lisboa')));

    Assert.areEqual(
      new List<String>{ '10:00', '11:30', '14:30' },
      hoursOn(plan, MONDAY),
      'Three visits on Monday'
    );
  }

  @IsTest
  static void shouldAddAFourthVisit_WhenThePlaceHasMoreMustVisits() {
    LOBA_AC_PlanoSemana plan = plan(entrada(visits(5, 'Lisboa')));

    Assert.areEqual(
      new List<String>{ '10:00', '11:30', '14:30', '16:30' },
      hoursOn(plan, MONDAY),
      'Four on Monday'
    );
    Assert.areEqual(
      new List<String>{ '10:00' },
      hoursOn(plan, MONDAY.addDays(1)),
      'The fifth on Tuesday'
    );
  }

  @IsTest
  static void shouldKeepADaysVisitsNear_AndMoveFarOnesToAnotherDay() {
    List<LOBA_AC_PlanoSemana.Item> items = visits(3, 'Norte');
    at(items[0], CITY_C);
    at(items[1], FAR); // about 170 km from the first
    at(items[2], new List<Decimal>{ CITY_C[0] + 0.1, CITY_C[1] }); // about 11 km

    LOBA_AC_PlanoSemana plan = plan(entrada(items));

    Assert.areEqual(MONDAY, itemOf(plan, 'Cliente 1').dia, 'First');
    Assert.areEqual(
      MONDAY,
      itemOf(plan, 'Cliente 3').dia,
      'Near: the same day'
    );
    Assert.areEqual(
      MONDAY.addDays(1),
      itemOf(plan, 'Cliente 2').dia,
      'Far: a day of its own'
    );
  }

  @IsTest
  static void shouldHonourTheConfiguredDistance() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_MAX_KM, '5');
    List<LOBA_AC_PlanoSemana.Item> items = visits(2, 'Norte');
    at(items[0], CITY_C);
    at(items[1], new List<Decimal>{ CITY_C[0] + 0.1, CITY_C[1] }); // about 11 km

    LOBA_AC_PlanoSemana plan = plan(entrada(items));

    Assert.areEqual(
      MONDAY.addDays(1),
      itemOf(plan, 'Cliente 2').dia,
      'Over 5 km'
    );
  }

  @IsTest
  static void shouldTreatAMissingPlaceOnTheMapAsNear() {
    List<LOBA_AC_PlanoSemana.Item> items = visits(3, 'Norte');
    at(items[0], CITY_C);
    at(items[1], FAR);
    // items[2] has no coordinates; items[1] has coordinates far from the first.
    items[1].lat = null;

    LOBA_AC_PlanoSemana plan = plan(entrada(items));

    Assert.areEqual(
      3,
      itemsOn(plan, MONDAY).size(),
      'Without coordinates the distance is not checked'
    );
  }

  @IsTest
  static void shouldOrderADaysVisits_FirstByRowThenNearest() {
    List<LOBA_AC_PlanoSemana.Item> items = visits(3, 'Algarve');
    at(items[0], CITY_B);
    at(items[1], new List<Decimal>{ CITY_B[0] + 0.3, CITY_B[1] }); // about 33 km
    at(items[2], new List<Decimal>{ CITY_B[0] + 0.05, CITY_B[1] }); // about 6 km

    LOBA_AC_PlanoSemana plan = plan(entrada(items));

    Assert.areEqual('10:00', itemOf(plan, 'Cliente 1').hora, 'Row order first');
    Assert.areEqual(
      '11:30',
      itemOf(plan, 'Cliente 3').hora,
      'Then the nearest'
    );
    Assert.areEqual(
      '14:30',
      itemOf(plan, 'Cliente 2').hora,
      'The farthest last'
    );
  }

  @IsTest
  static void shouldSkipSlotsTakenByAnEvent() {
    LOBA_AC_PlanoFactos.Entrada input = entrada(visits(1, 'Lisboa'));
    Datetime ten = LOBA_AC_PlaneadorSemana.slotStart(MONDAY, '10:00');
    input.ocupados.add(busy(ten.addMinutes(-30), ten.addMinutes(30)));

    LOBA_AC_PlanoSemana plan = plan(input);

    Assert.areEqual(
      new List<String>{ '11:30' },
      hoursOn(plan, MONDAY),
      'Busy 09:30 to 10:30'
    );
  }

  @IsTest
  static void shouldReadTheSlotsInTheConfiguredZone_NotInGmtNorTheUsers() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.TIME_ZONE, 'Pacific/Auckland');
    LOBA_AC_PlanoFactos.Entrada input = entrada(visits(1, 'Lisboa'));
    // Summer time in Auckland (+13) on 4 March 2030: 10:00 local is 21:00 GMT of the 3rd.
    input.ocupados.add(
      busy(
        Datetime.newInstanceGmt(2030, 3, 3, 21, 0, 0),
        Datetime.newInstanceGmt(2030, 3, 3, 21, 30, 0)
      )
    );

    LOBA_AC_PlanoSemana plan = plan(input);

    Assert.areEqual(
      new List<String>{ '11:30' },
      hoursOn(plan, MONDAY),
      'The 10:00 of that zone is taken; the hour shown is still local'
    );
  }

  @IsTest
  static void shouldSkipSlotsAlreadyPast() {
    LOBA_AC_PlanoFactos.Entrada input = entrada(visits(1, 'Lisboa'));
    input.janela = LOBA_AC_PlanoJanela.de(
      MONDAY,
      false,
      MONDAY,
      LOBA_AC_PlaneadorSemana.slotStart(MONDAY, '11:00')
    );

    LOBA_AC_PlanoSemana plan = plan(input);

    Assert.areEqual(
      new List<String>{ '11:30' },
      hoursOn(plan, MONDAY),
      'It is 11:00 on Monday'
    );
    Assert.areEqual(MONDAY, plan.inicio, 'Starts today');
  }

  @IsTest
  static void shouldListFreeSlots_ForTheConfiguredDuration() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_VISIT_MINUTES, '120');
    List<LOBA_AC_PlanoFactos.Ocupado> busy = new List<LOBA_AC_PlanoFactos.Ocupado>{
      busy(
        LOBA_AC_PlaneadorSemana.slotStart(MONDAY, '11:00'),
        LOBA_AC_PlaneadorSemana.slotStart(MONDAY, '11:30')
      )
    };

    List<String> free = LOBA_AC_PlaneadorSemana.freeSlots(MONDAY, NOW, busy);

    Assert.areEqual(
      new List<String>{ '11:30', '14:30', '16:30' },
      free,
      '10:00 lasts two hours and covers 11:00 to 11:30'
    );
  }

  @IsTest
  static void shouldUseTheConfiguredSlots() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_VISIT_SLOTS, '9:00;13:00');

    LOBA_AC_PlanoSemana plan = plan(entrada(visits(2, 'Lisboa')));

    Assert.areEqual(
      new List<String>{ '09:00', '13:00' },
      hoursOn(plan, MONDAY),
      'Two slots'
    );
  }

  @IsTest
  static void shouldPlanNothingOnAHoliday() {
    LOBA_AC_PlanoFactos.Entrada input = entrada(
      new List<LOBA_AC_PlanoSemana.Item>{
        visit('Cliente A', 'Lisboa', 1),
        task('Chama', LOBA_AC_FontePlano.CHAMADA, 2, 1)
      }
    );
    input.feriados.put(MONDAY, 'Feriado de teste');

    LOBA_AC_PlanoSemana plan = plan(input);

    Assert.areEqual(0, itemsOn(plan, MONDAY).size(), 'Nothing on the holiday');
    Assert.areEqual(1, plan.feriados.size(), 'Holiday listed');
    Assert.areEqual('Feriado de teste', plan.feriados[0].nome, 'Holiday name');
    Assert.areEqual(
      MONDAY.addDays(1),
      itemOf(plan, 'Cliente A').dia,
      'Visit on Tuesday'
    );
    Assert.areEqual(
      MONDAY.addDays(1),
      itemOf(plan, 'Chama').dia,
      'Aimed at the first working day'
    );
  }

  @IsTest
  static void shouldTurnAVisitThatDoesNotFitIntoACallToBookIt() {
    List<LOBA_AC_PlanoSemana.Item> items = new List<LOBA_AC_PlanoSemana.Item>();
    for (Integer i = 1; i <= 6; i++) {
      items.add(visit('Cliente ' + i, 'Cidade ' + i, i));
    }

    LOBA_AC_PlanoSemana plan = plan(entrada(items));

    LOBA_AC_PlanoSemana.Item booking = itemOf(plan, 'Cliente 6');
    Assert.areEqual(
      LOBA_AC_PlanoSemana.TYPE_CALL,
      booking.tipo,
      'Five days, five places'
    );
    Assert.areEqual(
      LOBA_AC_FontePlano.VISITA,
      booking.acao,
      'It stays a visit that did not fit'
    );
    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Plano_MarcarVisita,
        new List<String>{ 'Visita · Cliente 6' }
      ),
      booking.assunto,
      'Subject'
    );
    Assert.isNotNull(booking.dia, 'Placed as a task');
    Assert.isNull(booking.hora, 'No hour');
    Assert.areEqual(5, plan.visits(), 'Five visits');
    Assert.areEqual(1, plan.tasks(), 'One call');
  }

  // ─── Dated items (R5, R16) ───────────────────────────────────────────

  @IsTest
  static void shouldPutADatedItemOnItsDay() {
    LOBA_AC_PlanoSemana.Item dated = task(
      'Fecha quarta',
      LOBA_AC_FontePlano.CHAMADA,
      1,
      null
    );
    dated.dia = MONDAY.addDays(2);

    LOBA_AC_PlanoSemana.Item item = itemOf(
      plan(entrada(new List<LOBA_AC_PlanoSemana.Item>{ dated })),
      'Fecha quarta'
    );

    Assert.areEqual(MONDAY.addDays(2), item.dia, 'On its day');
    Assert.isTrue(item.fixo, 'Dated by its source');
  }

  @IsTest
  static void shouldMoveADatedItemToAWorkingDay() {
    LOBA_AC_PlanoFactos.Entrada input = entrada(
      new List<LOBA_AC_PlanoSemana.Item>{
        datedTask('Sabado', MONDAY.addDays(5)),
        datedTask('Domingo', MONDAY.addDays(6)),
        datedTask('Antes', MONDAY.addDays(-1)),
        datedTask('Feriado', MONDAY.addDays(1))
      }
    );
    input.feriados.put(MONDAY.addDays(1), 'Feriado');

    LOBA_AC_PlanoSemana plan = plan(input);

    Assert.areEqual(
      MONDAY.addDays(4),
      itemOf(plan, 'Sabado').dia,
      'Saturday: the last working day'
    );
    Assert.areEqual(
      MONDAY.addDays(4),
      itemOf(plan, 'Domingo').dia,
      'Sunday: the last working day'
    );
    Assert.areEqual(
      MONDAY,
      itemOf(plan, 'Antes').dia,
      'Before the week: the first working day'
    );
    Assert.areEqual(
      MONDAY,
      itemOf(plan, 'Feriado').dia,
      'A holiday: the previous working day'
    );
  }

  @IsTest
  static void shouldDropDatedItemsThatAreNotInTheWeek() {
    LOBA_AC_PlanoSemana plan = plan(
      entrada(
        new List<LOBA_AC_PlanoSemana.Item>{
          datedTask('Passado', TODAY.addDays(-1)),
          datedTask('Depois', MONDAY.addDays(7)),
          datedTask('Dentro', MONDAY.addDays(3))
        }
      )
    );

    Assert.areEqual(1, plan.itens.size(), 'Only the one inside the week');
    Assert.areEqual('Dentro', plan.itens[0].cliente, 'Kept');
  }

  @IsTest
  static void shouldGiveADatedVisitTheFirstFreeSlotOfItsDay_WhateverThePlaceAndTheNumber() {
    List<LOBA_AC_PlanoSemana.Item> items = new List<LOBA_AC_PlanoSemana.Item>();
    for (Integer i = 1; i <= 5; i++) {
      LOBA_AC_PlanoSemana.Item dated = visit('Cliente ' + i, 'Cidade ' + i, i);
      dated.dia = MONDAY.addDays(2);
      items.add(dated);
    }

    LOBA_AC_PlanoSemana plan = plan(entrada(items));

    Assert.areEqual(
      new List<String>{ '10:00', '11:30', '14:30', '16:30' },
      hoursOn(plan, MONDAY.addDays(2)),
      'Four slots, four places, no daily limit'
    );
    LOBA_AC_PlanoSemana.Item fifth = itemOf(plan, 'Cliente 5');
    Assert.areEqual(
      LOBA_AC_PlanoSemana.TYPE_CALL,
      fifth.tipo,
      'No slot left: a call'
    );
    Assert.areEqual(MONDAY.addDays(2), fifth.dia, 'On that same day');
  }

  @IsTest
  static void shouldPlaceDatedVisitsBeforeTheOthers() {
    LOBA_AC_PlanoSemana.Item dated = visit('Cliente Fixo', 'Cidade B', 9);
    dated.dia = MONDAY;
    List<LOBA_AC_PlanoSemana.Item> items = new List<LOBA_AC_PlanoSemana.Item>{
      visit('Cliente Livre', 'Cidade B', 1),
      dated
    };

    LOBA_AC_PlanoSemana plan = plan(entrada(items));

    Assert.areEqual(
      '10:00',
      itemOf(plan, 'Cliente Fixo').hora,
      'The dated one takes the first slot'
    );
    Assert.areEqual(
      '11:30',
      itemOf(plan, 'Cliente Livre').hora,
      'The other takes the next'
    );
    Assert.areEqual(MONDAY, itemOf(plan, 'Cliente Livre').dia, 'Same day');
  }

  @IsTest
  static void shouldNotShareADayWithADatedVisitOfAnotherPlace_AndJoinOneOfTheSamePlace() {
    LOBA_AC_PlanoSemana.Item dated = visit('Cliente Fixo', 'Cidade C', 9);
    dated.dia = MONDAY;
    at(dated, CITY_C);
    LOBA_AC_PlanoSemana.Item far = visit('Cliente Longe', 'Cidade B', 1);
    at(far, CITY_B);
    LOBA_AC_PlanoSemana.Item same = visit('Cliente Perto', 'Cidade C', 2);
    at(same, new List<Decimal>{ CITY_C[0] + 0.05, CITY_C[1] });

    LOBA_AC_PlanoSemana plan = plan(
      entrada(new List<LOBA_AC_PlanoSemana.Item>{ far, same, dated })
    );

    Assert.areEqual(MONDAY, itemOf(plan, 'Cliente Fixo').dia, 'The dated one');
    Assert.areEqual(
      MONDAY,
      itemOf(plan, 'Cliente Perto').dia,
      'The same place joins the dated visit'
    );
    Assert.areEqual(
      '11:30',
      itemOf(plan, 'Cliente Perto').hora,
      'On the next slot'
    );
    Assert.areNotEqual(
      MONDAY,
      itemOf(plan, 'Cliente Longe').dia,
      'Another place, 200 km away, is not on the dated visit day'
    );
  }

  @IsTest
  static void shouldKeepAVisitAwayFromADatedVisitFarAway_EvenWithSeveralPlacesADay() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_ONE_PLACE_PER_DAY, 'não');
    LOBA_AC_PlanoSemana.Item dated = visit('Cliente Fixo', 'Cidade C', 9);
    dated.dia = MONDAY;
    at(dated, CITY_C);
    LOBA_AC_PlanoSemana.Item far = visit('Cliente Longe', 'Cidade B', 1);
    at(far, CITY_B);

    LOBA_AC_PlanoSemana plan = plan(
      entrada(new List<LOBA_AC_PlanoSemana.Item>{ far, dated })
    );

    Assert.areNotEqual(
      MONDAY,
      itemOf(plan, 'Cliente Longe').dia,
      'Farther than the limit from the dated visit'
    );
  }

  @IsTest
  static void shouldClearTheTargetDay_OfAPlacedVisit() {
    LOBA_AC_PlanoSemana.Item item = visit('Cliente A', 'Cidade A', 1);
    item.diaAlvo = 2;

    LOBA_AC_PlanoSemana plan = plan(
      entrada(new List<LOBA_AC_PlanoSemana.Item>{ item })
    );

    Assert.isNotNull(itemOf(plan, 'Cliente A').dia, 'Placed');
    Assert.isNull(itemOf(plan, 'Cliente A').diaAlvo, 'The target is cleared');
  }

  // ─── One place a day or several (R17, R18) ───────────────────────────

  @IsTest
  static void shouldTakeSeveralPlacesADay_WhenOnePlacePerDayIsOff() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_ONE_PLACE_PER_DAY, 'não');
    List<LOBA_AC_PlanoSemana.Item> items = new List<LOBA_AC_PlanoSemana.Item>{
      visit('Cliente A', 'Cidade A', 1),
      visit('Cliente B', 'Cidade B', 2),
      visit('Cliente C', 'Cidade C', 3),
      visit('Cliente D', 'Cidade D', 4)
    };

    LOBA_AC_PlanoSemana plan = plan(entrada(items));

    Assert.areEqual(3, itemsOn(plan, MONDAY).size(), 'Three places on Monday');
    Assert.areEqual(
      MONDAY.addDays(1),
      itemOf(plan, 'Cliente D').dia,
      'The fourth on Tuesday'
    );
  }

  @IsTest
  static void shouldStopAtTheDailyNumber_WhenSeveralPlacesAreAllowed() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_ONE_PLACE_PER_DAY, 'não');
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_VISITS_PER_DAY, '2');
    List<LOBA_AC_PlanoSemana.Item> items = new List<LOBA_AC_PlanoSemana.Item>{
      visit('Cliente A1', 'Cidade A', 1),
      visit('Cliente B1', 'Cidade B', 2),
      visit('Cliente A2', 'Cidade A', 3)
    };

    LOBA_AC_PlanoSemana plan = plan(entrada(items));

    Assert.areEqual(
      MONDAY,
      itemOf(plan, 'Cliente B1').dia,
      'Room on Monday for a second place'
    );
    Assert.areEqual(
      MONDAY.addDays(1),
      itemOf(plan, 'Cliente A2').dia,
      'Monday is full, even for its own place'
    );
  }

  @IsTest
  static void shouldNotJoinVisitsWithoutAPlace() {
    List<LOBA_AC_PlanoSemana.Item> items = new List<LOBA_AC_PlanoSemana.Item>{
      visit('Cliente A', null, 1),
      visit('Cliente B', '', 2)
    };

    LOBA_AC_PlanoSemana plan = plan(entrada(items));

    Assert.areEqual(MONDAY, itemOf(plan, 'Cliente A').dia, 'First day');
    Assert.areEqual(
      MONDAY.addDays(1),
      itemOf(plan, 'Cliente B').dia,
      'A blank place groups with nothing'
    );
  }

  // ─── Tasks (R20) ─────────────────────────────────────────────────────

  @IsTest
  static void shouldAimTasksAtTheirTargetDay() {
    List<LOBA_AC_PlanoSemana.Item> items = new List<LOBA_AC_PlanoSemana.Item>{
      task('Primeiro', LOBA_AC_FontePlano.CHAMADA, 1, 1),
      task('Segundo', LOBA_AC_FontePlano.CHAMADA, 2, 2),
      task('Ultimo', LOBA_AC_FontePlano.CHAMADA, 3, 9)
    };

    LOBA_AC_PlanoSemana plan = plan(entrada(items));

    Assert.areEqual(MONDAY, itemOf(plan, 'Primeiro').dia, 'Day 1');
    Assert.areEqual(MONDAY.addDays(1), itemOf(plan, 'Segundo').dia, 'Day 2');
    Assert.areEqual(
      MONDAY.addDays(4),
      itemOf(plan, 'Ultimo').dia,
      'The last day when there are fewer'
    );
    Assert.isNull(itemOf(plan, 'Primeiro').diaAlvo, 'The target is cleared');
  }

  @IsTest
  static void shouldSpreadUndatedTasksOverTheLightestDaysFromTheThird() {
    List<LOBA_AC_PlanoSemana.Item> items = new List<LOBA_AC_PlanoSemana.Item>();
    for (Integer i = 1; i <= 4; i++) {
      items.add(task('Tarefa ' + i, LOBA_AC_FontePlano.TAREFA, i, null));
    }

    LOBA_AC_PlanoSemana plan = plan(entrada(items));

    Assert.areEqual(
      MONDAY.addDays(2),
      itemOf(plan, 'Tarefa 1').dia,
      'Wednesday'
    );
    Assert.areEqual(
      MONDAY.addDays(3),
      itemOf(plan, 'Tarefa 2').dia,
      'Thursday'
    );
    Assert.areEqual(MONDAY.addDays(4), itemOf(plan, 'Tarefa 3').dia, 'Friday');
    Assert.areEqual(
      MONDAY.addDays(2),
      itemOf(plan, 'Tarefa 4').dia,
      'Wednesday again'
    );
  }

  @IsTest
  static void shouldPutAtMostTheConfiguredTasksADay() {
    List<LOBA_AC_PlanoSemana.Item> items = new List<LOBA_AC_PlanoSemana.Item>();
    for (Integer i = 1; i <= 8; i++) {
      items.add(task('Tarefa ' + i, LOBA_AC_FontePlano.CHAMADA, i, 1));
    }

    LOBA_AC_PlanoSemana plan = plan(entrada(items));

    Assert.areEqual(6, itemsOn(plan, MONDAY).size(), 'Six on Monday');
    Assert.areEqual(
      2,
      itemsOn(plan, MONDAY.addDays(1)).size(),
      'Two on Tuesday'
    );

    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_TASKS_PER_DAY, '2');
    LOBA_AC_PlanoSemana smaller = plan(entrada(items));
    Assert.areEqual(
      2,
      itemsOn(smaller, MONDAY).size(),
      'Two on Monday with a limit of two'
    );
    Assert.areEqual(
      2,
      itemsOn(smaller, MONDAY.addDays(3)).size(),
      'It reaches Thursday'
    );
  }

  @IsTest
  static void shouldOverflowToThePreviousDays_ThenNameWhatDoesNotFit() {
    List<LOBA_AC_PlanoSemana.Item> items = new List<LOBA_AC_PlanoSemana.Item>();
    for (Integer i = 1; i <= 31; i++) {
      items.add(task('Tarefa ' + i, LOBA_AC_FontePlano.TAREFA, i, 5));
    }

    LOBA_AC_PlanoSemana plan = plan(entrada(items));

    Assert.areEqual(30, plan.itens.size(), 'Five days of six');
    Assert.areEqual(
      6,
      itemsOn(plan, MONDAY).size(),
      'Monday, reached backwards from Friday'
    );
    Assert.areEqual(
      new List<String>{ 'Tarefa 31' },
      plan.naoCabem,
      'The last did not fit'
    );
  }

  @IsTest
  static void shouldKeepTheSourceOrderOfEqualRows() {
    List<LOBA_AC_PlanoSemana.Item> items = new List<LOBA_AC_PlanoSemana.Item>{
      task('Segunda linha A', LOBA_AC_FontePlano.CHAMADA, 2, 1),
      task('Primeira linha', LOBA_AC_FontePlano.CHAMADA, 1, 1),
      task('Segunda linha B', LOBA_AC_FontePlano.CHAMADA, 2, 1),
      task('Sem ordem', LOBA_AC_FontePlano.CHAMADA, null, 1)
    };

    LOBA_AC_PlanoSemana plan = plan(entrada(items));

    Assert.areEqual(
      new List<String>{
        'Primeira linha',
        'Segunda linha A',
        'Segunda linha B',
        'Sem ordem'
      },
      names(plan.itens),
      'By row order, then as the source gave them; a blank order is last'
    );
  }

  @IsTest
  static void shouldPutDatedTasksBeforeTheOthers() {
    LOBA_AC_PlanoSemana.Item dated = datedTask('Datada', MONDAY);
    dated.ordem = 50;
    List<LOBA_AC_PlanoSemana.Item> items = new List<LOBA_AC_PlanoSemana.Item>{
      task('Livre', LOBA_AC_FontePlano.CHAMADA, 1, 1),
      dated
    };

    LOBA_AC_PlanoSemana plan = plan(entrada(items));

    Assert.areEqual(
      new List<String>{ 'Datada', 'Livre' },
      names(plan.itens),
      'Dated first'
    );
  }

  // ─── Whole plan ──────────────────────────────────────────────────────

  @IsTest
  static void shouldNumberVisitsBeforeTasks_DayByDay() {
    List<LOBA_AC_PlanoSemana.Item> items = new List<LOBA_AC_PlanoSemana.Item>{
      task('Tarefa Segunda', LOBA_AC_FontePlano.CHAMADA, 1, 1),
      visit('Visita Segunda', 'Cidade A', 2),
      visit('Visita Terca', 'Cidade B', 3),
      task('Tarefa Terca', LOBA_AC_FontePlano.TAREFA, 4, 2)
    };

    LOBA_AC_PlanoSemana plan = plan(entrada(items));

    Assert.areEqual(
      new List<String>{
        'Visita Segunda',
        'Tarefa Segunda',
        'Visita Terca',
        'Tarefa Terca'
      },
      names(plan.itens),
      'Per day: the visit, then the tasks'
    );
    Assert.areEqual(4, plan.itens[3].numero, 'Numbered over the whole plan');
    Assert.areEqual(2, plan.visits(), 'Visits');
    Assert.areEqual(2, plan.tasks(), 'Tasks');
  }

  @IsTest
  static void shouldRecordTheWeekAndTheDayThePlanWasMade() {
    LOBA_AC_PlanoSemana plan = plan(entrada(visits(1, 'Lisboa')));

    Assert.areEqual('2030-W10', plan.semana, 'ISO week');
    Assert.areEqual(MONDAY, plan.inicio, 'First day');
    Assert.areEqual(MONDAY.addDays(4), plan.fim, 'Last working day');
    Assert.areEqual(TODAY, plan.geradoEm, 'Made on the Friday before');
  }

  @IsTest
  static void shouldLeaveOutItemsThatAlreadyHaveSomethingThatWeek() {
    List<LOBA_AC_PlanoSemana.Item> items = visits(4, 'Lisboa');
    LOBA_AC_PlanoFactos.Entrada input = entrada(items);
    items[1].whoId = fakeId(Contact.SObjectType);
    input.jaMarcados.add(items[0].whatId);
    input.jaMarcados.add(items[1].whoId);
    input.jaMarcados.add(items[2].contaId);
    items.add(items[0].copy());
    input.candidatos = items;

    LOBA_AC_PlanoSemana plan = plan(input);

    Assert.areEqual(1, plan.itens.size(), 'One left');
    Assert.areEqual(
      'Cliente 4',
      plan.itens[0].cliente,
      'The one with nothing planned'
    );
    Assert.areEqual(
      new List<String>{ 'Cliente 1', 'Cliente 2', 'Cliente 3' },
      plan.jaMarcadas,
      'Each name once'
    );
  }

  @IsTest
  static void shouldPlanThemAnyway_WhenSkippingPlannedIsOff() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_SKIP_PLANNED, 'não');
    List<LOBA_AC_PlanoSemana.Item> items = visits(2, 'Lisboa');
    LOBA_AC_PlanoFactos.Entrada input = entrada(items);
    input.jaMarcados.add(items[0].whatId);

    LOBA_AC_PlanoSemana plan = plan(input);

    Assert.areEqual(2, plan.itens.size(), 'Both planned');
    Assert.isTrue(plan.jaMarcadas.isEmpty(), 'Nothing left out');
  }

  @IsTest
  static void shouldListRemindersWithoutNumberingThem() {
    LOBA_AC_PlanoFactos.Entrada input = entrada(
      new List<LOBA_AC_PlanoSemana.Item>()
    );
    input.lembretes.add(reminder('Tarde', MONDAY.addDays(2), '15:00', 3));
    input.lembretes.add(reminder('Cedo', MONDAY.addDays(2), '09:00', 2));
    input.lembretes.add(reminder('Sabado', MONDAY.addDays(5), null, 1));
    input.lembretes.add(reminder('Passado', TODAY.addDays(-1), null, 1));
    input.lembretes.add(reminder('Depois', MONDAY.addDays(7), null, 1));

    LOBA_AC_PlanoSemana plan = plan(input);

    Assert.areEqual(0, plan.itens.size(), 'Never numbered');
    Assert.areEqual(
      new List<String>{ 'Cedo', 'Tarde', 'Sabado' },
      names(plan.lembretes),
      'From today to Sunday, by day and hour'
    );
    Assert.isNull(plan.lembretes[0].numero, 'No number');
    Assert.areEqual(
      LOBA_AC_PlanoSemana.TYPE_REMINDER,
      plan.lembretes[0].tipo,
      'Type'
    );
    Assert.areEqual('09:00', plan.lembretes[0].hora, 'Its local time');
  }

  @IsTest
  static void shouldKeepOnlyRemindersAndHolidays_WhenNoWorkingDayIsLeft() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_DAYS, '1');
    LOBA_AC_PlanoFactos.Entrada input = entrada(visits(2, 'Lisboa'));
    input.feriados.put(MONDAY, 'Feriado');
    input.lembretes.add(reminder('Lembrete', MONDAY.addDays(2), '10:00', 1));

    LOBA_AC_PlanoSemana plan = plan(input);

    Assert.areEqual(0, plan.itens.size(), 'Nothing to plan');
    Assert.areEqual(1, plan.feriados.size(), 'The holiday');
    Assert.areEqual(1, plan.lembretes.size(), 'The reminder');
  }

  @IsTest
  static void shouldUseTheConfiguredWorkingDays() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_DAYS, '1;2;3');
    List<LOBA_AC_PlanoSemana.Item> items = new List<LOBA_AC_PlanoSemana.Item>{
      task('Aponta ao fim', LOBA_AC_FontePlano.CHAMADA, 1, 5),
      datedTask('Quinta', MONDAY.addDays(3))
    };

    LOBA_AC_PlanoSemana plan = plan(entrada(items));

    Assert.areEqual(MONDAY.addDays(2), plan.fim, 'Last working day');
    Assert.areEqual(
      MONDAY.addDays(2),
      itemOf(plan, 'Aponta ao fim').dia,
      'The last day'
    );
    Assert.areEqual(
      MONDAY.addDays(2),
      itemOf(plan, 'Quinta').dia,
      'After the last working day: the last'
    );
  }

  @IsTest
  static void shouldBuildTheSamePlan_ForTheSameInput_AndNeverChangeIt() {
    List<LOBA_AC_PlanoSemana.Item> items = visits(4, 'Lisboa');
    items.add(task('Chama', LOBA_AC_FontePlano.CHAMADA, 5, null));
    items.add(datedTask('Datada', MONDAY.addDays(1)));
    LOBA_AC_PlanoFactos.Entrada input = entrada(items);
    String before = JSON.serialize(input.candidatos);

    String first = plan(input).toJson();
    String second = plan(input).toJson();

    Assert.areEqual(first, second, 'Deterministic');
    Assert.areEqual(
      before,
      JSON.serialize(input.candidatos),
      'The facts are untouched'
    );
  }

  @IsTest
  static void shouldReturnAnEmptyPlan_WhenThereAreNoCandidates() {
    LOBA_AC_PlanoSemana plan = plan(
      entrada(new List<LOBA_AC_PlanoSemana.Item>())
    );

    Assert.areEqual(0, plan.itens.size(), 'Nothing to plan');
    Assert.areEqual(0, plan.lembretes.size(), 'No reminders');
    Assert.areEqual('2030-W10', plan.semana, 'ISO week');
  }

  @IsTest
  static void shouldFindTheDistanceOnlyWhenBothPlacesHaveCoordinates() {
    LOBA_AC_PlanoSemana.Item a = visit('A', 'x', 1);
    LOBA_AC_PlanoSemana.Item b = visit('B', 'y', 2);

    Assert.isNull(LOBA_AC_PlaneadorDia.kmBetween(a, b), 'None known');
    at(a, CITY_A);
    Assert.isNull(LOBA_AC_PlaneadorDia.kmBetween(a, b), 'One known');
    at(b, CITY_B);
    Decimal km = LOBA_AC_PlaneadorDia.kmBetween(a, b);
    Assert.isTrue(km > 150 && km < 250, 'About 200 km: ' + km);
  }

  // ─── More of R5, R12 to R22 ──────────────────────────────────────────

  @IsTest
  static void shouldMoveADatedItemToTheNextWorkingDay_WhenNoneComesBefore() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_DAYS, '1;3;5');
    LOBA_AC_PlanoFactos.Entrada input = entrada(
      new List<LOBA_AC_PlanoSemana.Item>{
        datedTask('Feriado', MONDAY),
        datedTask('Terca', MONDAY.addDays(1)),
        datedTask('Quinta', MONDAY.addDays(3))
      }
    );
    input.feriados.put(MONDAY, 'Feriado');

    LOBA_AC_PlanoSemana plan = plan(input);

    Assert.areEqual(
      MONDAY.addDays(2),
      itemOf(plan, 'Feriado').dia,
      'A holiday on the first day: the next working day'
    );
    Assert.areEqual(
      MONDAY.addDays(2),
      itemOf(plan, 'Terca').dia,
      'Tuesday is not worked and Monday is a holiday: the next one'
    );
    Assert.areEqual(
      MONDAY.addDays(2),
      itemOf(plan, 'Quinta').dia,
      'Thursday is not worked: the previous working day'
    );
    Assert.isTrue(itemOf(plan, 'Quinta').fixo, 'Still dated by its source');
    Assert.areEqual(
      1,
      plan.feriados.size(),
      'Only the working holiday is listed'
    );
  }

  @IsTest
  static void shouldDropWhatIsBeforeToday_WhenThePlanStartsMidWeek() {
    LOBA_AC_PlanoFactos.Entrada input = entrada(
      new List<LOBA_AC_PlanoSemana.Item>{
        datedTask('Hoje', MONDAY.addDays(2)),
        datedTask('Ontem', MONDAY.addDays(1))
      }
    );
    input.janela = LOBA_AC_PlanoJanela.de(
      MONDAY,
      false,
      MONDAY.addDays(2),
      NOW.addDays(5)
    );

    LOBA_AC_PlanoSemana plan = plan(input);

    Assert.areEqual(1, plan.itens.size(), 'Only today is left');
    Assert.areEqual('Hoje', plan.itens[0].cliente, 'Today kept');
    Assert.areEqual(MONDAY.addDays(2), plan.inicio, 'The plan starts today');
  }

  @IsTest
  static void shouldGiveDatedVisitsTheSlotsInRowOrder_AndSkipABusyOne() {
    LOBA_AC_PlanoSemana.Item late = visit('Cliente Tarde', 'Cidade A', 5);
    late.dia = MONDAY;
    LOBA_AC_PlanoSemana.Item early = visit('Cliente Cedo', 'Cidade B', 2);
    early.dia = MONDAY;
    LOBA_AC_PlanoFactos.Entrada input = entrada(
      new List<LOBA_AC_PlanoSemana.Item>{ late, early }
    );
    Datetime ten = LOBA_AC_PlaneadorSemana.slotStart(MONDAY, '10:00');
    input.ocupados.add(busy(ten, ten.addMinutes(60)));

    LOBA_AC_PlanoSemana plan = plan(input);

    Assert.areEqual('11:30', itemOf(plan, 'Cliente Cedo').hora, 'Row 2 first');
    Assert.areEqual('14:30', itemOf(plan, 'Cliente Tarde').hora, 'Row 5 next');
  }

  @IsTest
  static void shouldNotCountABusyPeriodThatOnlyTouchesASlot() {
    List<LOBA_AC_PlanoFactos.Ocupado> busy = new List<LOBA_AC_PlanoFactos.Ocupado>{
      busy(
        LOBA_AC_PlaneadorSemana.slotStart(MONDAY, '09:00'),
        LOBA_AC_PlaneadorSemana.slotStart(MONDAY, '10:00')
      ),
      busy(
        LOBA_AC_PlaneadorSemana.slotStart(MONDAY, '11:00'),
        LOBA_AC_PlaneadorSemana.slotStart(MONDAY, '11:30')
      )
    };

    List<String> free = LOBA_AC_PlaneadorSemana.freeSlots(MONDAY, NOW, busy);

    Assert.areEqual(
      new List<String>{ '10:00', '11:30', '14:30', '16:30' },
      free,
      'Ending at 10:00 and starting at 11:00 take no slot (10:00 to 11:00)'
    );
  }

  @IsTest
  static void shouldTakeTheVisitsPerDayFromTheSettings() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_VISITS_PER_DAY, '2');
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_VISITS_PER_DAY_MAX, '3');

    LOBA_AC_PlanoSemana two = plan(entrada(visits(2, 'Lisboa')));
    LOBA_AC_PlanoSemana four = plan(entrada(visits(4, 'Lisboa')));

    Assert.areEqual(
      2,
      itemsOn(two, MONDAY).size(),
      'Two fit the normal number'
    );
    Assert.areEqual(
      3,
      itemsOn(four, MONDAY).size(),
      'More must-visits than two: the maximum of three'
    );
    Assert.areEqual(
      1,
      itemsOn(four, MONDAY.addDays(1)).size(),
      'The fourth on the next day'
    );
  }

  @IsTest
  static void shouldNeverGoOverTheFreeSlots_WhateverTheDailyNumber() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_VISITS_PER_DAY, '4');
    LOBA_AC_PlanoFactos.Entrada input = entrada(visits(4, 'Lisboa'));
    Datetime ten = LOBA_AC_PlaneadorSemana.slotStart(MONDAY, '10:00');
    input.ocupados.add(busy(ten, ten.addMinutes(30)));

    LOBA_AC_PlanoSemana plan = plan(input);

    Assert.areEqual(
      new List<String>{ '11:30', '14:30', '16:30' },
      hoursOn(plan, MONDAY),
      'Three free slots on Monday'
    );
    Assert.areEqual(
      new List<String>{ '10:00' },
      hoursOn(plan, MONDAY.addDays(1)),
      'The fourth on Tuesday'
    );
  }

  @IsTest
  static void shouldPutADatedTaskOnTheNextDay_WhenItsDayIsFull() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_TASKS_PER_DAY, '1');
    LOBA_AC_PlanoSemana.Item first = datedTask('Primeira', MONDAY.addDays(2));
    LOBA_AC_PlanoSemana.Item second = datedTask('Segunda', MONDAY.addDays(2));
    second.ordem = 2;

    LOBA_AC_PlanoSemana plan = plan(
      entrada(new List<LOBA_AC_PlanoSemana.Item>{ first, second })
    );

    Assert.areEqual(MONDAY.addDays(2), itemOf(plan, 'Primeira').dia, 'Its day');
    Assert.areEqual(MONDAY.addDays(3), itemOf(plan, 'Segunda').dia, 'The next');
  }

  @IsTest
  static void shouldNameWhatDoesNotFit_ByLinkedRecordThenAccountThenSubject() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_DAYS, '1');
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_TASKS_PER_DAY, '1');
    LOBA_AC_PlanoSemana.Item kept = task(
      'Cabe',
      LOBA_AC_FontePlano.TAREFA,
      1,
      1
    );
    LOBA_AC_PlanoSemana.Item byClient = task(
      'X',
      LOBA_AC_FontePlano.TAREFA,
      2,
      1
    );
    LOBA_AC_PlanoSemana.Item byAccount = task(
      'Y',
      LOBA_AC_FontePlano.TAREFA,
      3,
      1
    );
    byAccount.cliente = null;
    byAccount.conta = 'Conta Y';
    LOBA_AC_PlanoSemana.Item bySubject = task(
      'Z',
      LOBA_AC_FontePlano.TAREFA,
      4,
      1
    );
    bySubject.cliente = null;
    bySubject.conta = null;
    bySubject.assunto = 'Assunto Z';

    LOBA_AC_PlanoSemana plan = plan(
      entrada(
        new List<LOBA_AC_PlanoSemana.Item>{
          kept,
          byClient,
          byAccount,
          bySubject
        }
      )
    );

    Assert.areEqual(1, plan.itens.size(), 'One a day, one day');
    Assert.areEqual(
      new List<String>{ 'X', 'Conta Y', 'Assunto Z' },
      plan.naoCabem,
      'Linked record, else account, else subject'
    );
  }

  @IsTest
  static void shouldNameWhatIsAlreadyPlanned_ByAccountThenSubject() {
    LOBA_AC_PlanoSemana.Item byAccount = task(
      'A',
      LOBA_AC_FontePlano.TAREFA,
      1,
      1
    );
    byAccount.cliente = null;
    byAccount.conta = 'Conta A';
    LOBA_AC_PlanoSemana.Item bySubject = task(
      'B',
      LOBA_AC_FontePlano.TAREFA,
      2,
      1
    );
    bySubject.cliente = null;
    bySubject.conta = null;
    bySubject.assunto = 'Assunto B';
    LOBA_AC_PlanoFactos.Entrada input = entrada(
      new List<LOBA_AC_PlanoSemana.Item>{ byAccount, bySubject }
    );
    input.jaMarcados.add(byAccount.whatId);
    input.jaMarcados.add(bySubject.whatId);

    LOBA_AC_PlanoSemana plan = plan(input);

    Assert.areEqual(
      new List<String>{ 'Conta A', 'Assunto B' },
      plan.jaMarcadas,
      'The name the rep knows it by'
    );
  }

  @IsTest
  static void shouldNotNameAnItemTheDateAlreadyDropped_AsAlreadyPlanned() {
    LOBA_AC_PlanoSemana.Item past = datedTask('Passado', TODAY.addDays(-1));
    LOBA_AC_PlanoFactos.Entrada input = entrada(
      new List<LOBA_AC_PlanoSemana.Item>{ past }
    );
    input.jaMarcados.add(past.whatId);

    LOBA_AC_PlanoSemana plan = plan(input);

    Assert.isTrue(plan.jaMarcadas.isEmpty(), 'Dropped by its date, not listed');
  }

  @IsTest
  static void shouldTakeRemindersFromTheCandidatesToo_AndNeverPlaceThem() {
    LOBA_AC_PlanoSemana.Item inCandidates = reminder(
      'Do candidato',
      MONDAY.addDays(1),
      '09:30',
      4
    );
    LOBA_AC_PlanoSemana.Item undated = reminder('Sem dia', null, null, 5);
    LOBA_AC_PlanoFactos.Entrada input = entrada(
      new List<LOBA_AC_PlanoSemana.Item>{
        inCandidates,
        undated,
        task('Tarefa', LOBA_AC_FontePlano.TAREFA, 1, 1)
      }
    );

    LOBA_AC_PlanoSemana plan = plan(input);

    Assert.areEqual(
      new List<String>{ 'Do candidato' },
      names(plan.lembretes),
      'Dated reminders only'
    );
    Assert.areEqual(1, plan.itens.size(), 'Only the task is planned');
    Assert.areEqual(1, plan.tasks(), 'Reminders are never counted');
    Assert.areEqual(0, plan.visits(), 'Nor as visits');
    Assert.areEqual(1, plan.itens[0].numero, 'The task is number 1');
  }

  @IsTest
  static void shouldTurnAVisitIntoACall_WhenTodaysSlotsArePastAndItIsTheOnlyDay() {
    LOBA_AC_PlanoFactos.Entrada input = entrada(visits(1, 'Lisboa'));
    input.janela = LOBA_AC_PlanoJanela.de(
      MONDAY,
      false,
      MONDAY,
      LOBA_AC_PlaneadorSemana.slotStart(MONDAY, '17:00')
    );
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_DAYS, '1');

    LOBA_AC_PlanoSemana plan = plan(input);

    Assert.areEqual(1, plan.itens.size(), 'The visit is still in the plan');
    Assert.areEqual(
      LOBA_AC_PlanoSemana.TYPE_CALL,
      plan.itens[0].tipo,
      'No slot left today: a call to book it'
    );
    Assert.areEqual(MONDAY, plan.itens[0].dia, 'On the only day');
  }

  @IsTest
  static void shouldKeepADatedVisitOfAListedPlaceOnItsDay_AsACall() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_NO_VISIT_PLACES, 'Ilhas');
    LOBA_AC_PlanoSemana.Item island = visit('Cliente Ilha', 'Ilhas', 1);
    island.dia = MONDAY.addDays(2);

    LOBA_AC_PlanoSemana plan = plan(
      entrada(new List<LOBA_AC_PlanoSemana.Item>{ island })
    );

    LOBA_AC_PlanoSemana.Item placed = itemOf(plan, 'Cliente Ilha');
    Assert.areEqual(LOBA_AC_PlanoSemana.TYPE_CALL, placed.tipo, 'A call');
    Assert.areEqual(MONDAY.addDays(2), placed.dia, 'On its own day');
    Assert.isTrue(placed.fixo, 'Dated by its source');
    Assert.isNull(placed.hora, 'No hour');
  }

  @IsTest
  static void shouldPutAVisitWithoutCoordinatesLastOnTheRoute() {
    List<LOBA_AC_PlanoSemana.Item> items = visits(3, 'Algarve');
    at(items[0], CITY_B);
    at(items[2], new List<Decimal>{ CITY_B[0] + 0.05, CITY_B[1] });
    // items[1] has no coordinates: it goes last on the route.

    LOBA_AC_PlanoSemana plan = plan(entrada(items));

    Assert.areEqual('10:00', itemOf(plan, 'Cliente 1').hora, 'Row order first');
    Assert.areEqual('11:30', itemOf(plan, 'Cliente 3').hora, 'Nearest known');
    Assert.areEqual('14:30', itemOf(plan, 'Cliente 2').hora, 'Unknown last');
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static LOBA_AC_PlanoSemana plan(LOBA_AC_PlanoFactos.Entrada input) {
    return LOBA_AC_PlaneadorSemana.planear(input);
  }

  private static LOBA_AC_PlanoFactos.Entrada entrada(
    List<LOBA_AC_PlanoSemana.Item> items
  ) {
    LOBA_AC_PlanoFactos.Entrada input = new LOBA_AC_PlanoFactos.Entrada();
    input.janela = LOBA_AC_PlanoJanela.de(MONDAY, false, TODAY, NOW);
    input.candidatos = items;
    return input;
  }

  private static LOBA_AC_PlanoFactos.Ocupado busy(
    Datetime starts,
    Datetime ends
  ) {
    LOBA_AC_PlanoFactos.Ocupado period = new LOBA_AC_PlanoFactos.Ocupado();
    period.inicio = starts;
    period.fim = ends;
    return period;
  }

  /** A candidate item linked to a made-up record, undated. */
  private static LOBA_AC_PlanoSemana.Item candidate(
    String name,
    String action,
    Integer order
  ) {
    LOBA_AC_PlanoSemana.Item item = new LOBA_AC_PlanoSemana.Item();
    item.fonte = 'Fonte_' + order;
    item.ordem = order;
    item.acao = action;
    item.whatId = fakeId(Opportunity.SObjectType);
    item.contaId = fakeId(Account.SObjectType);
    item.cliente = name;
    item.conta = name;
    item.assunto = 'Visita · ' + name;
    item.motivo = 'Motivo ' + name;
    item.fixo = false;
    item.alta = false;
    return item;
  }

  private static LOBA_AC_PlanoSemana.Item visit(
    String name,
    String place,
    Integer order
  ) {
    LOBA_AC_PlanoSemana.Item item = candidate(
      name,
      LOBA_AC_FontePlano.VISITA,
      order
    );
    item.local = place;
    return item;
  }

  /** Visits "Cliente 1" ... "Cliente n" of one place, in row order. */
  private static List<LOBA_AC_PlanoSemana.Item> visits(
    Integer count,
    String place
  ) {
    List<LOBA_AC_PlanoSemana.Item> items = new List<LOBA_AC_PlanoSemana.Item>();
    for (Integer i = 1; i <= count; i++) {
      items.add(visit('Cliente ' + i, place, i));
    }
    return items;
  }

  private static LOBA_AC_PlanoSemana.Item task(
    String name,
    String action,
    Integer order,
    Integer targetDay
  ) {
    LOBA_AC_PlanoSemana.Item item = candidate(name, action, order);
    item.assunto = name;
    item.diaAlvo = targetDay;
    return item;
  }

  private static LOBA_AC_PlanoSemana.Item datedTask(String name, Date day) {
    LOBA_AC_PlanoSemana.Item item = task(
      name,
      LOBA_AC_FontePlano.TAREFA,
      1,
      null
    );
    item.dia = day;
    return item;
  }

  private static LOBA_AC_PlanoSemana.Item reminder(
    String name,
    Date day,
    String hour,
    Integer order
  ) {
    LOBA_AC_PlanoSemana.Item item = candidate(
      name,
      LOBA_AC_FontePlano.LEMBRETE,
      order
    );
    item.assunto = name;
    item.cliente = name;
    item.dia = day;
    item.hora = hour;
    return item;
  }

  private static void at(LOBA_AC_PlanoSemana.Item item, List<Decimal> point) {
    item.lat = point[0];
    item.lon = point[1];
  }

  /** The item of a linked record or subject, by name. */
  private static LOBA_AC_PlanoSemana.Item itemOf(
    LOBA_AC_PlanoSemana plan,
    String name
  ) {
    for (LOBA_AC_PlanoSemana.Item item : plan.itens) {
      if (item.cliente == name) {
        return item;
      }
    }
    Assert.fail('No item for ' + name + ': ' + plan.toJson());
    return null;
  }

  private static List<String> names(List<LOBA_AC_PlanoSemana.Item> items) {
    List<String> result = new List<String>();
    for (LOBA_AC_PlanoSemana.Item item : items) {
      result.add(item.cliente);
    }
    return result;
  }

  private static List<LOBA_AC_PlanoSemana.Item> itemsOn(
    LOBA_AC_PlanoSemana plan,
    Date day
  ) {
    List<LOBA_AC_PlanoSemana.Item> items = new List<LOBA_AC_PlanoSemana.Item>();
    for (LOBA_AC_PlanoSemana.Item item : plan.itens) {
      if (item.dia == day) {
        items.add(item);
      }
    }
    return items;
  }

  private static List<String> hoursOn(LOBA_AC_PlanoSemana plan, Date day) {
    List<String> hours = new List<String>();
    for (LOBA_AC_PlanoSemana.Item item : itemsOn(plan, day)) {
      if (item.isVisit()) {
        hours.add(item.hora);
      }
    }
    return hours;
  }

  private static Id fakeId(Schema.SObjectType objectType) {
    idCounter++;
    return Id.valueOf(
      objectType.getDescribe().getKeyPrefix() +
      String.valueOf(idCounter).leftPad(12, '0')
    );
  }
}
