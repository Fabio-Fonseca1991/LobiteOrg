/**
 * Tests for the week plan rules (LOBA_PlaneadorSemana). Pure logic: no records, fixed week (Monday 4 March 2030,
 * Lisbon on winter time), made-up Ids and coordinates around Lisboa, Albufeira and the Porto area.
 */
@IsTest
private class LOBA_PlaneadorSemanaTest {
  private static final Date MONDAY = Date.newInstance(2030, 3, 4);
  private static final Date FRIDAY = MONDAY.addDays(4);
  private static final String HOTELS = 'Empreendimento turistico';
  private static final String FOOD = 'Restauracao e bebidas';
  private static final Location LISBOA = Location.newInstance(38.7223, -9.1393);
  private static final Location ALBUFEIRA = Location.newInstance(
    37.0891,
    -8.2479
  );
  private static final Location PORTO = Location.newInstance(41.1579, -8.6291);
  private static final Location BRAGANCA = Location.newInstance(
    41.8061,
    -6.7567
  );
  private static final Location FUNCHAL = Location.newInstance(
    32.6669,
    -16.9241
  );
  private static Integer idCounter = 0;

  // ─── Visit or task ───────────────────────────────────────────────────

  @IsTest
  static void shouldVisitEveryAltoDeal_WhateverTheChannel() {
    LOBA_PlanoSemanaFactos.Deal phone = deal('Hotel Telefone', 'Alto', LISBOA);
    LOBA_PlanoSemanaFactos.Deal noContact = deal(
      'Hotel Sem Decisor',
      'Alto',
      LISBOA
    );
    noContact.contactId = null;
    noContact.contactName = null;
    noContact.channel = null;

    LOBA_PlanoSemana plan = plan(
      input(new List<LOBA_PlanoSemanaFactos.Deal>{ phone, noContact })
    );

    LOBA_PlanoSemana.Item phoneItem = itemOf(plan, 'Hotel Telefone');
    Assert.areEqual(
      LOBA_PlanoSemana.TYPE_VISIT,
      phoneItem.tipo,
      'Alto with a phone decision-maker'
    );
    Assert.areEqual('Visita · Hotel Telefone', phoneItem.assunto, 'Subject');
    Assert.areEqual(
      'Alto 60: sem atividade há 20 dias; liga antes a Decisor Hotel Telefone',
      phoneItem.motivo,
      'Short reason for the chat'
    );
    Assert.isTrue(
      phoneItem.detalhe.contains(
        'Decisor: Decisor Hotel Telefone, prefere telefone: confirma a visita antes por telefone.'
      ),
      phoneItem.detalhe
    );
    LOBA_PlanoSemana.Item noContactItem = itemOf(plan, 'Hotel Sem Decisor');
    Assert.areEqual(
      LOBA_PlanoSemana.TYPE_VISIT,
      noContactItem.tipo,
      'Alto without decision-maker'
    );
    Assert.isTrue(
      noContactItem.motivo.endsWith('; identificar o decisor no local'),
      noContactItem.motivo
    );
  }

  @IsTest
  static void shouldFollowThePreferredChannel_ForMedioDeals() {
    List<LOBA_PlanoSemanaFactos.Deal> deals = new List<LOBA_PlanoSemanaFactos.Deal>{
      dealWithChannel('Telefone'),
      dealWithChannel('WhatsApp'),
      dealWithChannel('Email'),
      dealWithChannel('Presencial'),
      dealWithChannel(null)
    };
    deals[4].contactId = null;
    deals[4].contactName = null;

    LOBA_PlanoSemana plan = plan(input(deals));

    Assert.areEqual(
      'Ligar a Decisor Telefone · Deal Telefone',
      itemOf(plan, 'Deal Telefone').assunto,
      'Phone: call'
    );
    Assert.areEqual(
      'WhatsApp a Decisor WhatsApp · Deal WhatsApp',
      itemOf(plan, 'Deal WhatsApp').assunto,
      'WhatsApp'
    );
    Assert.areEqual(
      LOBA_PlanoSemana.TYPE_CALL,
      itemOf(plan, 'Deal Email').tipo,
      'Email: call'
    );
    Assert.areEqual(
      LOBA_PlanoSemana.TYPE_VISIT,
      itemOf(plan, 'Deal Presencial').tipo,
      'In person: visit'
    );
    Assert.areEqual(
      'Identificar o decisor · Deal null',
      itemOf(plan, 'Deal null').assunto,
      'No decision-maker'
    );
  }

  @IsTest
  static void shouldVisitTheSite_WhenTheProjectIsInLevantamentoTecnico() {
    LOBA_PlanoSemanaFactos.Deal survey = deal(
      'Projeto Levantamento',
      'Medio',
      LISBOA
    );
    survey.channel = 'Email';
    survey.stage = 'Levantamento técnico';

    LOBA_PlanoSemana.Item item = itemOf(
      plan(input(new List<LOBA_PlanoSemanaFactos.Deal>{ survey })),
      'Projeto Levantamento'
    );

    Assert.areEqual(LOBA_PlanoSemana.TYPE_VISIT, item.tipo, 'Site survey');
    Assert.isTrue(
      item.motivo.contains('levantamento técnico no local'),
      item.motivo
    );
  }

  @IsTest
  static void shouldNeverVisitTheIslands() {
    LOBA_PlanoSemanaFactos.Deal island = deal('Hotel Madeira', 'Alto', FUNCHAL);
    island.region = 'RA Madeira';
    island.regionLabel = 'RA Madeira';

    LOBA_PlanoSemana.Item item = itemOf(
      plan(input(new List<LOBA_PlanoSemanaFactos.Deal>{ island })),
      'Hotel Madeira'
    );

    Assert.areEqual(LOBA_PlanoSemana.TYPE_CALL, item.tipo, 'Island: call');
    Assert.isTrue(item.motivo.contains('RA Madeira, sem visita'), item.motivo);
    Assert.isTrue(
      item.detalhe.contains(
        'RA Madeira: sem visita nesta semana, contacto à distância.'
      ),
      item.detalhe
    );
  }

  // ─── Visit days ──────────────────────────────────────────────────────

  @IsTest
  static void shouldGiveEachRegionItsOwnDay_InPriorityOrder() {
    LOBA_PlanoSemanaFactos.Deal escalated = deal(
      'Hotel Escalado',
      'Alto',
      ALBUFEIRA
    );
    escalated.region = 'Algarve';
    escalated.alertOpen = true;
    escalated.alertEscalated = true;
    escalated.amount = 1000;
    LOBA_PlanoSemanaFactos.Deal alert = deal('Hotel Alerta', 'Alto', PORTO);
    alert.region = 'Norte';
    alert.alertOpen = true;
    alert.amount = 90000;
    LOBA_PlanoSemanaFactos.Deal inPerson = dealWithChannel('Presencial');

    LOBA_PlanoSemana plan = plan(
      input(new List<LOBA_PlanoSemanaFactos.Deal>{ inPerson, alert, escalated })
    );

    Assert.areEqual(
      MONDAY,
      itemOf(plan, 'Hotel Escalado').dia,
      'Group 1 region first'
    );
    Assert.areEqual(
      MONDAY.addDays(1),
      itemOf(plan, 'Hotel Alerta').dia,
      'Group 2 region next'
    );
    Assert.areEqual(
      MONDAY.addDays(2),
      itemOf(plan, 'Deal Presencial').dia,
      'Médio region last'
    );
    Assert.areEqual('10:00', itemOf(plan, 'Hotel Escalado').hora, 'First slot');
    Assert.isTrue(
      itemOf(plan, 'Hotel Escalado')
        .motivo.startsWith('Alto 60, alerta escalado: '),
      itemOf(plan, 'Hotel Escalado').motivo
    );
  }

  @IsTest
  static void shouldPlanThreeVisitsADay_WhenTheRegionHasThree() {
    LOBA_PlanoSemana plan = plan(input(altoDeals(3, LISBOA)));

    Assert.areEqual(
      new List<String>{ '10:00', '11:30', '14:30' },
      hoursOn(plan, MONDAY),
      'Three visits on Monday'
    );
  }

  @IsTest
  static void shouldAddAFourthVisit_WhenTheRegionHasMoreMustVisits() {
    LOBA_PlanoSemana plan = plan(input(altoDeals(5, LISBOA)));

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
  static void shouldKeepADaysVisitsWithin50Km_AndMoveFarOnesToAnotherDay() {
    List<LOBA_PlanoSemanaFactos.Deal> deals = altoDeals(3, PORTO);
    for (LOBA_PlanoSemanaFactos.Deal regional : deals) {
      regional.region = 'Norte';
      regional.regionLabel = 'Norte';
    }
    deals[1].place = BRAGANCA; // about 170 km from Porto
    deals[2].place = near(PORTO, 0.1); // about 11 km from Porto

    LOBA_PlanoSemana plan = plan(input(deals));

    Assert.areEqual(MONDAY, itemOf(plan, 'Hotel 1').dia, 'Porto first');
    Assert.areEqual(
      MONDAY,
      itemOf(plan, 'Hotel 3').dia,
      'Near Porto: the same day'
    );
    Assert.areEqual(
      MONDAY.addDays(1),
      itemOf(plan, 'Hotel 2').dia,
      'Bragança: a day of its own'
    );
  }

  @IsTest
  static void shouldOrderADaysVisits_MostUrgentFirstThenNearest() {
    List<LOBA_PlanoSemanaFactos.Deal> deals = altoDeals(3, ALBUFEIRA);
    for (LOBA_PlanoSemanaFactos.Deal regional : deals) {
      regional.region = 'Algarve';
      regional.regionLabel = 'Algarve';
    }
    deals[0].amount = 30000;
    deals[1].amount = 20000;
    deals[1].place = near(ALBUFEIRA, 0.3); // about 33 km
    deals[2].place = near(ALBUFEIRA, 0.05); // about 6 km

    LOBA_PlanoSemana plan = plan(input(deals));

    Assert.areEqual(
      '10:00',
      itemOf(plan, 'Hotel 1').hora,
      'The most urgent first'
    );
    Assert.areEqual('11:30', itemOf(plan, 'Hotel 3').hora, 'Then the nearest');
    Assert.areEqual('14:30', itemOf(plan, 'Hotel 2').hora, 'The farthest last');
  }

  @IsTest
  static void shouldSkipSlotsTakenByAnEvent() {
    LOBA_PlanoSemanaFactos.Input facts = input(altoDeals(1, LISBOA));
    Datetime ten = LOBA_PlaneadorSemana.slotStart(MONDAY, '10:00');
    facts.busy.add(
      new LOBA_PlanoSemanaFactos.Busy(ten.addMinutes(-30), ten.addMinutes(30))
    );

    LOBA_PlanoSemana plan = plan(facts);

    Assert.areEqual(
      new List<String>{ '11:30' },
      hoursOn(plan, MONDAY),
      'Busy 09:30–10:30'
    );
  }

  @IsTest
  static void shouldSkipSlotsAlreadyPast() {
    LOBA_PlanoSemanaFactos.Input facts = input(altoDeals(1, LISBOA));
    facts.now = LOBA_PlaneadorSemana.slotStart(MONDAY, '11:00');

    LOBA_PlanoSemana plan = plan(facts);

    Assert.areEqual(
      new List<String>{ '11:30' },
      hoursOn(plan, MONDAY),
      'It is 11:00 on Monday'
    );
  }

  @IsTest
  static void shouldPlanNothingOnAHoliday() {
    LOBA_PlanoSemanaFactos.Input facts = input(altoDeals(1, LISBOA));
    LOBA_PlanoSemanaFactos.Deal call = dealWithChannel('Telefone');
    call.riskLevel = 'Alto';
    call.region = 'RA Acores';
    call.alertOpen = true;
    facts.deals.add(call);
    facts.holidays.put(MONDAY, 'Feriado de teste');

    LOBA_PlanoSemana plan = plan(facts);

    Assert.areEqual(0, itemsOn(plan, MONDAY).size(), 'Nothing on the holiday');
    Assert.areEqual(1, plan.feriados.size(), 'Holiday listed');
    Assert.areEqual('Feriado de teste', plan.feriados[0].nome, 'Holiday name');
    Assert.areEqual(
      MONDAY.addDays(1),
      itemOf(plan, 'Hotel 1').dia,
      'Visit on Tuesday'
    );
    Assert.areEqual(
      MONDAY.addDays(1),
      itemOf(plan, 'Deal Telefone').dia,
      'Group 2 task on the first working day'
    );
  }

  @IsTest
  static void shouldTurnAVisitThatDoesNotFitIntoACallToBookIt() {
    List<LOBA_PlanoSemanaFactos.Deal> deals = new List<LOBA_PlanoSemanaFactos.Deal>();
    for (Integer i = 1; i <= 6; i++) {
      LOBA_PlanoSemanaFactos.Deal regional = deal(
        'Hotel Regiao ' + i,
        'Alto',
        LISBOA
      );
      regional.region = 'Regiao ' + i;
      regional.amount = 100000 - i;
      deals.add(regional);
    }

    LOBA_PlanoSemana plan = plan(input(deals));

    LOBA_PlanoSemana.Item booking = itemOf(plan, 'Hotel Regiao 6');
    Assert.areEqual(
      LOBA_PlanoSemana.TYPE_CALL,
      booking.tipo,
      'Five days, five regions'
    );
    Assert.areEqual(
      'Marcar visita com Decisor Hotel Regiao 6 · Hotel Regiao 6',
      booking.assunto,
      'Subject'
    );
    Assert.isTrue(
      booking.motivo.contains('a visita não coube nesta semana'),
      booking.motivo
    );
  }

  // ─── Nearby prospects ────────────────────────────────────────────────

  @IsTest
  static void shouldFillFreeSlotsWithNearbyProspects_SameTypeThenSignalsThenNearest() {
    LOBA_PlanoSemanaFactos.Deal anchor = deal(
      'Grande Hotel',
      'Alto',
      ALBUFEIRA
    );
    anchor.parentId = fakeId(Account.SObjectType);
    LOBA_PlanoSemanaFactos.Input facts = input(
      new List<LOBA_PlanoSemanaFactos.Deal>{ anchor }
    );
    LOBA_PlanoSemanaFactos.Prospect sameGroup = prospect(
      'Hotel Mesmo Grupo',
      'Hotel',
      'A',
      near(ALBUFEIRA, 0.02)
    );
    sameGroup.parentId = anchor.parentId;
    sameGroup.signals.add('cozinha remodelada em 2011 (há 19 anos)');
    facts.prospects.add(
      prospect('Hotel Rural Perto', 'Hotel rural', 'A', near(ALBUFEIRA, 0.01))
    );
    facts.prospects.add(
      prospect('Hotel Mais Longe', 'Hotel', 'B', near(ALBUFEIRA, 0.1))
    );
    facts.prospects.add(sameGroup);

    LOBA_PlanoSemana plan = plan(facts);

    List<LOBA_PlanoSemana.Item> monday = itemsOn(plan, MONDAY);
    Assert.areEqual(3, monday.size(), 'Deal and two prospects');
    Assert.areEqual(
      'Hotel Mesmo Grupo',
      monday[1].conta,
      'Same type with signals first'
    );
    Assert.areEqual(
      'Hotel Mais Longe',
      monday[2].conta,
      'Same type before the nearer rural hotel'
    );
    Assert.isTrue(monday[1].prospecao, 'Prospect visit');
    Assert.areEqual(
      LOBA_PlaneadorSemana.GROUP_PROSPECT,
      monday[1].grupo,
      'Prospect group'
    );
    Assert.areEqual('11:30', monday[1].hora, 'After the deal');
    Assert.areEqual(
      'Hotel, Potencial A, a 2,2 km, mesmo grupo; cozinha remodelada em 2011 (há 19 anos)',
      monday[1].motivo,
      'Short: type, potential, distance, group, first signal'
    );
    Assert.areEqual(
      'Prospeção · Hotel Mesmo Grupo',
      monday[1].assunto,
      'Subject'
    );
    Assert.isTrue(
      monday[1]
        .detalhe.contains(
          'A 2,2 km de Grande Hotel, visita do mesmo dia, e do mesmo grupo.'
        ),
      monday[1].detalhe
    );
    Assert.isTrue(
      monday[1].detalhe.contains('Sinais: cozinha remodelada em 2011'),
      monday[1].detalhe
    );
  }

  @IsTest
  static void shouldLeaveOutProspects_OfPotencialC_OtherCategory_OrFurtherThan50Km() {
    LOBA_PlanoSemanaFactos.Input facts = input(
      new List<LOBA_PlanoSemanaFactos.Deal>{
        deal('Grande Hotel', 'Alto', ALBUFEIRA)
      }
    );
    facts.prospects.add(
      prospect('Hotel Potencial C', 'Hotel', 'C', near(ALBUFEIRA, 0.01))
    );
    LOBA_PlanoSemanaFactos.Prospect restaurant = prospect(
      'Restaurante Perto',
      'Restaurante',
      'A',
      near(ALBUFEIRA, 0.01)
    );
    restaurant.category = FOOD;
    facts.prospects.add(restaurant);
    facts.prospects.add(
      prospect('Hotel Longe', 'Hotel', 'A', near(ALBUFEIRA, 0.6))
    );

    LOBA_PlanoSemana plan = plan(facts);

    Assert.areEqual(
      1,
      plan.itens.size(),
      'Only the deal visit: ' + plan.toJson()
    );
  }

  @IsTest
  static void shouldNotAddProspectsBeyondThreeVisits() {
    LOBA_PlanoSemanaFactos.Input facts = input(altoDeals(3, ALBUFEIRA));
    facts.prospects.add(
      prospect('Hotel Livre', 'Hotel', 'A', near(ALBUFEIRA, 0.01))
    );

    LOBA_PlanoSemana plan = plan(facts);

    Assert.areEqual(3, plan.visits(), 'The day is full with three visits');
  }

  // ─── Tasks ───────────────────────────────────────────────────────────

  @IsTest
  static void shouldScheduleTasksByPriorityGroup() {
    LOBA_PlanoSemanaFactos.Deal alert = islandDeal('Alerta', 'Alto');
    alert.alertOpen = true;
    List<LOBA_PlanoSemanaFactos.Deal> deals = new List<LOBA_PlanoSemanaFactos.Deal>{
      alert,
      islandDeal('Alto', 'Alto'),
      islandDeal('Medio 1', 'Medio'),
      islandDeal('Medio 2', 'Medio'),
      islandDeal('Medio 3', 'Medio')
    };

    LOBA_PlanoSemana plan = plan(input(deals));

    Assert.areEqual(
      MONDAY,
      itemOf(plan, 'Ilha Alerta').dia,
      'Group 2 on Monday'
    );
    Assert.areEqual(
      MONDAY.addDays(1),
      itemOf(plan, 'Ilha Alto').dia,
      'Group 3 on Tuesday'
    );
    Assert.areEqual(
      MONDAY.addDays(2),
      itemOf(plan, 'Ilha Medio 1').dia,
      'Médio spread from Wednesday'
    );
    Assert.areEqual(
      MONDAY.addDays(3),
      itemOf(plan, 'Ilha Medio 2').dia,
      'Médio on Thursday'
    );
    Assert.areEqual(
      FRIDAY,
      itemOf(plan, 'Ilha Medio 3').dia,
      'Médio on Friday'
    );
  }

  @IsTest
  static void shouldPutAtMostSixTasksADay() {
    List<LOBA_PlanoSemanaFactos.Deal> deals = new List<LOBA_PlanoSemanaFactos.Deal>();
    for (Integer i = 1; i <= 8; i++) {
      LOBA_PlanoSemanaFactos.Deal alert = islandDeal('Alerta ' + i, 'Alto');
      alert.alertOpen = true;
      deals.add(alert);
    }

    LOBA_PlanoSemana plan = plan(input(deals));

    Assert.areEqual(
      LOBA_PlaneadorSemana.MAX_TASKS_PER_DAY,
      itemsOn(plan, MONDAY).size(),
      'Six on Monday'
    );
    Assert.areEqual(
      2,
      itemsOn(plan, MONDAY.addDays(1)).size(),
      'Two on Tuesday'
    );
  }

  @IsTest
  static void shouldConfirmTheCloseOfBaixoDeals_ByTheirCloseDate() {
    LOBA_PlanoSemanaFactos.Deal wednesday = dealWithChannel('Telefone');
    wednesday.name = 'Fecha quarta';
    wednesday.accountName = 'Fecha quarta';
    wednesday.riskLevel = 'Baixo';
    wednesday.closeDate = MONDAY.addDays(2);
    LOBA_PlanoSemanaFactos.Deal overdue = dealWithChannel('Presencial');
    overdue.name = 'Fecho atrasado';
    overdue.riskLevel = 'Baixo';
    overdue.closeDate = MONDAY.addDays(-10);
    LOBA_PlanoSemanaFactos.Deal later = dealWithChannel('Telefone');
    later.name = 'Fecha depois';
    later.riskLevel = 'Baixo';

    LOBA_PlanoSemana plan = plan(
      input(new List<LOBA_PlanoSemanaFactos.Deal>{ wednesday, overdue, later })
    );

    Assert.areEqual(
      2,
      plan.itens.size(),
      'The Baixo deal closing later stays out'
    );
    LOBA_PlanoSemana.Item onTime = itemOf(plan, 'Fecha quarta');
    Assert.areEqual(
      LOBA_PlanoSemana.TYPE_CONFIRM_CLOSE,
      onTime.tipo,
      'Confirm the close'
    );
    Assert.areEqual(
      'Confirmar fecho · Fecha quarta',
      onTime.assunto,
      'Subject'
    );
    Assert.areEqual(MONDAY.addDays(2), onTime.dia, 'On the close date');
    LOBA_PlanoSemana.Item late = itemOf(plan, 'Fecho atrasado');
    Assert.areEqual(MONDAY, late.dia, 'Overdue: first day');
    Assert.isTrue(
      late.motivo.contains('já passou: confirma ou atualiza a data'),
      late.motivo
    );
  }

  @IsTest
  static void shouldSayTheCloseIsBeforeTheWeek_WhenItHasNotPassedYet() {
    LOBA_PlanoSemanaFactos.Deal sunday = dealWithChannel('Telefone');
    sunday.name = 'Fecha domingo';
    sunday.riskLevel = 'Baixo';
    sunday.closeDate = MONDAY.addDays(-1);

    LOBA_PlanoSemana plan = plan(
      input(new List<LOBA_PlanoSemanaFactos.Deal>{ sunday })
    );

    LOBA_PlanoSemana.Item item = itemOf(plan, 'Fecha domingo');
    Assert.areEqual(MONDAY, item.dia, 'Before the week: first day');
    Assert.isTrue(
      item.motivo.endsWith(', antes desta semana: confirma ou atualiza a data'),
      'Planned on Friday, it has not passed yet: ' + item.motivo
    );
  }

  @IsTest
  static void shouldPutTheWholeWhyInTheDetail_AndKeepTheChatShort() {
    LOBA_PlanoSemanaFactos.Deal deal = deal('Hotel Detalhe', 'Alto', LISBOA);
    deal.name = 'Hotel Detalhe · Substituição de frio · 2030-02';
    deal.alertOpen = true;
    deal.riskReasons = new List<String>{
      'Sem atividade há 20 dias (limite 14)',
      'Os 2 últimos emails ao decisor não foram abertos (prefere Telefone)'
    };

    LOBA_PlanoSemana.Item item = itemOf(
      plan(input(new List<LOBA_PlanoSemanaFactos.Deal>{ deal })),
      'Hotel Detalhe'
    );

    Assert.isTrue(
      item.motivo.startsWith('Alto 60, alerta: sem atividade há 20 dias;'),
      'One reason, no limit: ' + item.motivo
    );
    List<String> lines = item.detalhe.split('\n');
    Assert.areEqual(
      'Oportunidade: Hotel Detalhe · Substituição de frio · 2030-02 · Proposta · 10 000 € · fecho 03/04/2030.',
      lines[0],
      'The deal'
    );
    Assert.areEqual(
      'Risco Alto 60, alerta por tratar: Sem atividade há 20 dias (limite 14); Os 2 últimos emails ao decisor não foram abertos (prefere Telefone).',
      lines[1],
      'Every reason, with its limit'
    );
    Assert.isTrue(item.alerta, 'Alert flag for the scheduling message');
  }

  @IsTest
  static void shouldShortenARiskReason() {
    Assert.areEqual(
      'sem atividade há 24 dias',
      LOBA_PlanoSemanaMotivos.shortReason(
        'Sem atividade há 24 dias (limite 14)'
      ),
      'No limit, lower case'
    );
    Assert.isNull(LOBA_PlanoSemanaMotivos.shortReason(' '), 'Blank');
  }

  // ─── Whole plan ──────────────────────────────────────────────────────

  @IsTest
  static void shouldRecordTheDayThePlanWasMade() {
    LOBA_PlanoSemana plan = plan(input(altoDeals(1, LISBOA)));

    Assert.areEqual(
      MONDAY.addDays(-3),
      plan.geradoEm,
      'Made on the Friday before'
    );
  }

  @IsTest
  static void shouldLeaveOutDealsThatAlreadyHaveSomethingThatWeek() {
    LOBA_PlanoSemanaFactos.Input facts = input(altoDeals(2, LISBOA));
    facts.alreadyPlanned.add(facts.deals[0].opportunityId);

    LOBA_PlanoSemana plan = plan(facts);

    Assert.areEqual(1, plan.itens.size(), 'One deal left');
    Assert.areEqual(
      new List<String>{ 'Hotel 1' },
      plan.jaMarcadas,
      'Listed as already planned'
    );
  }

  @IsTest
  static void shouldOrderInsideAGroup_ByAmountThenCloseDate() {
    List<LOBA_PlanoSemanaFactos.Deal> deals = altoDeals(3, LISBOA);
    deals[0].amount = 5000;
    deals[1].amount = 9000;
    deals[2].amount = 5000;
    deals[2].closeDate = deals[0].closeDate.addDays(-1);

    LOBA_PlanoSemana plan = plan(input(deals));

    Assert.areEqual('Hotel 2', plan.itens[0].conta, 'Highest amount first');
    Assert.areEqual(
      'Hotel 3',
      plan.itens[1].conta,
      'Then the nearer close date'
    );
    Assert.areEqual(1, plan.itens[0].numero, 'Numbered from 1');
  }

  @IsTest
  static void shouldBuildTheSamePlan_ForTheSameInput() {
    LOBA_PlanoSemanaFactos.Input facts = input(altoDeals(4, LISBOA));
    facts.deals.add(dealWithChannel('WhatsApp'));
    facts.prospects.add(
      prospect('Hotel Livre', 'Hotel', 'A', near(LISBOA, 0.01))
    );

    Assert.areEqual(
      plan(facts).toJson(),
      plan(facts).toJson(),
      'Deterministic'
    );
  }

  @IsTest
  static void shouldReturnAnEmptyPlan_WhenThereAreNoDeals() {
    LOBA_PlanoSemana plan = plan(
      input(new List<LOBA_PlanoSemanaFactos.Deal>())
    );

    Assert.areEqual(0, plan.itens.size(), 'Nothing to plan');
    Assert.areEqual('2030-W10', plan.semana, 'ISO week');
    Assert.areEqual(FRIDAY, plan.fim, 'Until Friday');
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static LOBA_PlanoSemana plan(LOBA_PlanoSemanaFactos.Input facts) {
    return LOBA_PlaneadorSemana.plan(facts);
  }

  private static LOBA_PlanoSemanaFactos.Input input(
    List<LOBA_PlanoSemanaFactos.Deal> deals
  ) {
    LOBA_PlanoSemanaFactos.Input facts = new LOBA_PlanoSemanaFactos.Input();
    facts.firstDay = MONDAY;
    facts.lastDay = FRIDAY;
    facts.now = LOBA_PlaneadorSemana.slotStart(MONDAY.addDays(-3), '09:00');
    facts.deals = deals;
    return facts;
  }

  private static LOBA_PlanoSemanaFactos.Deal deal(
    String name,
    String risk,
    Location place
  ) {
    LOBA_PlanoSemanaFactos.Deal deal = new LOBA_PlanoSemanaFactos.Deal();
    deal.opportunityId = fakeId(Opportunity.SObjectType);
    deal.name = name;
    deal.accountId = fakeId(Account.SObjectType);
    deal.accountName = name;
    deal.region = 'Grande Lisboa';
    deal.regionLabel = 'Grande Lisboa';
    deal.category = HOTELS;
    deal.establishmentType = 'Hotel';
    deal.place = place;
    deal.amount = 10000;
    deal.closeDate = MONDAY.addDays(30);
    deal.stage = 'Proposta';
    deal.riskLevel = risk;
    deal.riskLabel = risk == 'Medio' ? 'Médio' : risk;
    deal.riskScore = risk == 'Alto' ? 60 : 40;
    deal.riskReason = 'Sem atividade há 20 dias (limite 14)';
    deal.contactId = fakeId(Contact.SObjectType);
    deal.contactName = 'Decisor ' + name;
    deal.channel = 'Telefone';
    return deal;
  }

  private static LOBA_PlanoSemanaFactos.Deal dealWithChannel(String channel) {
    LOBA_PlanoSemanaFactos.Deal deal = deal('Deal ' + channel, 'Medio', LISBOA);
    deal.contactName = 'Decisor ' + channel;
    deal.channel = channel;
    return deal;
  }

  private static LOBA_PlanoSemanaFactos.Deal islandDeal(
    String suffix,
    String risk
  ) {
    LOBA_PlanoSemanaFactos.Deal deal = deal('Ilha ' + suffix, risk, FUNCHAL);
    deal.region = 'RA Madeira';
    deal.regionLabel = 'RA Madeira';
    return deal;
  }

  /** Alto deals "Hotel 1" … "Hotel n" in one region, same amount and close date (ordered by name). */
  private static List<LOBA_PlanoSemanaFactos.Deal> altoDeals(
    Integer count,
    Location place
  ) {
    List<LOBA_PlanoSemanaFactos.Deal> deals = new List<LOBA_PlanoSemanaFactos.Deal>();
    for (Integer i = 1; i <= count; i++) {
      deals.add(deal('Hotel ' + i, 'Alto', place));
    }
    return deals;
  }

  private static LOBA_PlanoSemanaFactos.Prospect prospect(
    String name,
    String establishmentType,
    String potential,
    Location place
  ) {
    LOBA_PlanoSemanaFactos.Prospect prospect = new LOBA_PlanoSemanaFactos.Prospect();
    prospect.accountId = fakeId(Account.SObjectType);
    prospect.name = name;
    prospect.regionLabel = 'Algarve';
    prospect.category = HOTELS;
    prospect.establishmentType = establishmentType;
    prospect.description = establishmentType;
    prospect.potential = potential;
    prospect.place = place;
    return prospect;
  }

  /** A point north of another, by degrees of latitude (0.01° ≈ 1.1 km). */
  private static Location near(Location origin, Decimal degreesNorth) {
    return Location.newInstance(
      origin.getLatitude() + degreesNorth,
      origin.getLongitude()
    );
  }

  private static LOBA_PlanoSemana.Item itemOf(
    LOBA_PlanoSemana plan,
    String name
  ) {
    for (LOBA_PlanoSemana.Item item : plan.itens) {
      if (item.conta == name || item.oportunidade == name) {
        return item;
      }
    }
    Assert.fail('No item for ' + name + ': ' + plan.toJson());
    return null;
  }

  private static List<LOBA_PlanoSemana.Item> itemsOn(
    LOBA_PlanoSemana plan,
    Date day
  ) {
    List<LOBA_PlanoSemana.Item> items = new List<LOBA_PlanoSemana.Item>();
    for (LOBA_PlanoSemana.Item item : plan.itens) {
      if (item.dia == day) {
        items.add(item);
      }
    }
    return items;
  }

  private static List<String> hoursOn(LOBA_PlanoSemana plan, Date day) {
    List<String> hours = new List<String>();
    for (LOBA_PlanoSemana.Item item : itemsOn(plan, day)) {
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
