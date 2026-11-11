/**
 * Tests for the agent action "LOBA Planear semana" on records: the showcases (the Comercial deal is Alto 60 at
 * Hotel Teste, in the Algarve) with coordinates, plus a prospect hotel 2 km away. Plans are for next week, so no slot
 * is in the past.
 */
@IsTest
private class LOBA_PlanearSemanaTest {
  private static final String PROSPECT = 'Hotel Perto Teste';
  private static final String DEAL_HOTEL = 'Hotel Teste';

  @TestSetup
  static void setup() {
    LOBA_TestDataFactory.createShowcases();
    Account hotel = [SELECT Id FROM Account WHERE Name = :DEAL_HOTEL];
    hotel.BillingLatitude = 37.0891;
    hotel.BillingLongitude = -8.2479;
    update hotel;
    Account nearby = LOBA_TestDataFactory.newEstablishment(
      PROSPECT,
      'Empreendimento turistico',
      'Hotel'
    );
    nearby.LOBA_Num_Quartos__c = 120;
    nearby.LOBA_Regiao__c = 'Algarve';
    nearby.LOBA_Ano_Ultima_Remodelacao__c = Date.today().year() - 15;
    nearby.BillingLatitude = 37.1091;
    nearby.BillingLongitude = -8.2479;
    insert nearby;
  }

  @IsTest
  static void shouldVisitTheAltoDeal_AndTheProspectNearby() {
    Test.startTest();
    LOBA_PlanearSemana.Response response = planNextWeek();
    Test.stopTest();

    Assert.isTrue(response.sucesso, 'Planned: ' + response.erro);
    LOBA_PlanoSemana plan = LOBA_PlanoSemana.fromJson(response.plano);
    LOBA_PlanoSemana.Item visit = itemFor(plan, DEAL_HOTEL);
    Assert.areEqual(LOBA_PlanoSemana.TYPE_VISIT, visit.tipo, 'Alto: visit');
    Assert.isTrue(
      visit.motivo.startsWith('Alto 60: sem atividade há'),
      visit.motivo
    );
    Assert.isTrue(
      visit.motivo.endsWith('; liga antes a Rui Matos'),
      visit.motivo
    );
    Assert.isTrue(
      visit.detalhe.contains(
        'Os 2 últimos emails ao decisor não foram abertos'
      ),
      'Every risk reason in the detail: ' + visit.detalhe
    );
    LOBA_PlanoSemana.Item prospect = itemFor(plan, PROSPECT);
    Assert.areEqual(visit.dia, prospect.dia, 'Same day as the deal visit');
    Assert.isTrue(prospect.prospecao, 'Prospect visit');
    Assert.isTrue(prospect.motivo.contains('a 2,2 km'), prospect.motivo);
    Assert.isTrue(
      prospect.motivo.contains('; cozinha remodelada'),
      prospect.motivo
    );
    Assert.isTrue(
      prospect.detalhe.contains('A 2,2 km de ' + DEAL_HOTEL),
      prospect.detalhe
    );
    Assert.areEqual(plan.visits(), response.visitas, 'Visit count');
    Assert.isTrue(
      response.resumo.contains('Visita · ' + DEAL_HOTEL),
      response.resumo
    );
  }

  @IsTest
  static void shouldStartAfterTheRepsMeeting_WhenTheFirstSlotIsTaken() {
    Date monday = LOBA_PlanoSemana.mondayOf(Date.today().addDays(7));
    List<Event> meetings = new List<Event>();
    for (Integer i = 0; i < 5; i++) {
      meetings.add(
        new Event(
          Subject = 'Reunião interna',
          ActivityDateTime = LOBA_PlaneadorSemana.slotStart(
            monday.addDays(i),
            '09:30'
          ),
          DurationInMinutes = 60
        )
      );
    }
    insert meetings;

    LOBA_PlanoSemana plan = LOBA_PlanoSemana.fromJson(planNextWeek().plano);

    Assert.areEqual(
      '11:30',
      itemFor(plan, DEAL_HOTEL).hora,
      '09:30–10:30 is taken every day'
    );
  }

  @IsTest
  static void shouldLeaveOutTheDeal_WhenItAlreadyHasATaskThatWeek() {
    Opportunity comercial = [
      SELECT Id, Name
      FROM Opportunity
      WHERE Name = :LOBA_TestDataFactory.OPP_COMERCIAL
    ];
    insert new Task(
      WhatId = comercial.Id,
      Subject = 'Ligar ao decisor',
      Status = 'Not Started',
      ActivityDate = LOBA_PlanoSemana.mondayOf(Date.today().addDays(7))
        .addDays(2)
    );

    LOBA_PlanoSemana plan = LOBA_PlanoSemana.fromJson(planNextWeek().plano);

    Assert.isTrue(
      plan.jaMarcadas.contains(DEAL_HOTEL),
      'Listed as already planned: ' + plan.jaMarcadas
    );
    for (LOBA_PlanoSemana.Item item : plan.itens) {
      Assert.areNotEqual(
        comercial.Id,
        item.oportunidadeId,
        'Not planned again'
      );
    }
  }

  @IsTest
  static void shouldNotSuggestAProspect_AlreadyVisitedThatWeek() {
    Account nearby = [SELECT Id FROM Account WHERE Name = :PROSPECT];
    insert new Event(
      Subject = 'Visita já marcada',
      WhatId = nearby.Id,
      ActivityDateTime = LOBA_PlaneadorSemana.slotStart(
        LOBA_PlanoSemana.mondayOf(Date.today().addDays(7)).addDays(3),
        '09:00'
      ),
      DurationInMinutes = 30
    );

    LOBA_PlanoSemana plan = LOBA_PlanoSemana.fromJson(planNextWeek().plano);

    for (LOBA_PlanoSemana.Item item : plan.itens) {
      Assert.areNotEqual(PROSPECT, item.conta, 'Already has a visit that week');
    }
  }

  @IsTest
  static void shouldTakeItemsOut_OfThePreviousPlan() {
    LOBA_PlanearSemana.Response first = planNextWeek();
    LOBA_PlanearSemana.Request request = new LOBA_PlanearSemana.Request();
    request.remover = 'tira a 1';
    request.planoAnterior = first.plano;

    LOBA_PlanearSemana.Response adjusted = run(request);

    Assert.isTrue(adjusted.sucesso, 'Adjusted: ' + adjusted.erro);
    LOBA_PlanoSemana before = LOBA_PlanoSemana.fromJson(first.plano);
    LOBA_PlanoSemana after = LOBA_PlanoSemana.fromJson(adjusted.plano);
    Assert.areEqual(
      before.itens.size() - 1,
      after.itens.size(),
      'One item less'
    );
    Assert.areEqual(
      before.itens[1].assunto,
      after.itens[0].assunto,
      'The second is now first'
    );
    Assert.areEqual(1, after.itens[0].numero, 'Numbered again');
  }

  @IsTest
  static void shouldSayWhichNumbersAreMissing_WhenThePlanDoesNotHaveThem() {
    LOBA_PlanearSemana.Request request = new LOBA_PlanearSemana.Request();
    request.remover = '99';
    request.planoAnterior = planNextWeek().plano;

    LOBA_PlanearSemana.Response response = run(request);

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.isTrue(
      response.erro.startsWith('O plano não tem o item 99.'),
      response.erro
    );
  }

  @IsTest
  static void shouldAskForANewPlan_WhenThereIsNoPreviousPlan() {
    LOBA_PlanearSemana.Request request = new LOBA_PlanearSemana.Request();
    request.remover = '3';

    LOBA_PlanearSemana.Response response = run(request);

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.isTrue(
      response.erro.startsWith('Não tenho o plano anterior'),
      response.erro
    );
  }

  @IsTest
  static void shouldAskForANewPlan_WhenThePreviousPlanIsNotValid() {
    LOBA_PlanearSemana.Request request = new LOBA_PlanearSemana.Request();
    request.remover = '3';
    request.planoAnterior = 'isto não é um plano';

    LOBA_PlanearSemana.Response response = run(request);

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.isTrue(
      response.erro.startsWith('O plano anterior não é válido'),
      response.erro
    );
  }

  @IsTest
  static void shouldRefuseAWeekThatIsOver() {
    LOBA_PlanearSemana.Request request = new LOBA_PlanearSemana.Request();
    request.inicio = String.valueOf(Date.today().addDays(-14));

    LOBA_PlanearSemana.Response response = run(request);

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.isTrue(response.erro.contains('já passou'), response.erro);
  }

  @IsTest
  static void shouldSayThereIsNothingToPlan_WhenTheRepHasNoDeals() {
    User rep = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    LOBA_PlanearSemana.Response response;

    System.runAs(rep) {
      response = planNextWeek();
    }

    Assert.isTrue(response.sucesso, 'Planned: ' + response.erro);
    Assert.areEqual(0, response.visitas, 'No visits');
    Assert.areEqual(0, response.tarefas, 'No tasks');
    Assert.isTrue(
      response.resumo.contains('nada novo a planear'),
      response.resumo
    );
  }

  @IsTest
  static void shouldPlanNextWeek_FromFridayOn() {
    Date friday = Date.newInstance(2026, 10, 16);

    LOBA_PlanearSemana.Week week = LOBA_PlanearSemana.weekOf(
      null,
      null,
      friday
    );

    Assert.areEqual(
      Date.newInstance(2026, 10, 19),
      week.firstDay,
      'Next Monday'
    );
    Assert.areEqual(
      Date.newInstance(2026, 10, 23),
      week.lastDay,
      'Next Friday'
    );
    Assert.isNull(week.error, 'No error');
  }

  @IsTest
  static void shouldPlanFromToday_WhenTheWeekHasStarted() {
    Date wednesday = Date.newInstance(2026, 10, 14);

    LOBA_PlanearSemana.Week week = LOBA_PlanearSemana.weekOf(
      null,
      null,
      wednesday
    );

    Assert.areEqual(wednesday, week.firstDay, 'From today');
    Assert.areEqual(
      Date.newInstance(2026, 10, 16),
      week.lastDay,
      'Until Friday'
    );
  }

  @IsTest
  static void shouldPlanNextWeek_WhenAskedMidWeek() {
    Date wednesday = Date.newInstance(2026, 10, 14);

    LOBA_PlanearSemana.Week week = LOBA_PlanearSemana.weekOf(
      null,
      true,
      wednesday
    );

    Assert.areEqual(
      Date.newInstance(2026, 10, 19),
      week.firstDay,
      'Next Monday'
    );
    Assert.areEqual(
      Date.newInstance(2026, 10, 23),
      week.lastDay,
      'Next Friday'
    );
  }

  @IsTest
  static void shouldPlanTheWeekOfTheDayAskedFor() {
    LOBA_PlanearSemana.Week week = LOBA_PlanearSemana.weekOf(
      Date.newInstance(2026, 12, 3),
      null,
      Date.newInstance(2026, 10, 16)
    );

    Assert.areEqual(
      Date.newInstance(2026, 11, 30),
      week.firstDay,
      'Its Monday'
    );
    Assert.areEqual(Date.newInstance(2026, 12, 4), week.lastDay, 'Its Friday');
  }

  @IsTest
  static void shouldReadTheDay_AsTheAgentSendsIt() {
    Date day = Date.newInstance(2026, 10, 19);
    Assert.isNull(LOBA_PlanearSemana.dayOf(''), 'Empty: no day');
    Assert.isNull(LOBA_PlanearSemana.dayOf(null), 'Null: no day');
    Assert.areEqual(day, LOBA_PlanearSemana.dayOf('2026-10-19'), 'ISO');
    Assert.areEqual(
      day,
      LOBA_PlanearSemana.dayOf(' 2026-10-19T00:00:00Z '),
      'ISO with a time'
    );
    Assert.areEqual(day, LOBA_PlanearSemana.dayOf('19/10/2026'), 'Portuguese');
  }

  @IsTest
  static void shouldPlanThisWeek_WhenTheDayIsEmpty() {
    LOBA_PlanearSemana.Request request = new LOBA_PlanearSemana.Request();
    request.inicio = '';

    LOBA_PlanearSemana.Response response = run(request);

    Assert.isTrue(response.sucesso, 'Planned: ' + response.erro);
  }

  @IsTest
  static void shouldRefuseADayItCannotRead() {
    for (
      String text : new List<String>{ 'em breve', '2026-13-01', '31/02/2026' }
    ) {
      LOBA_PlanearSemana.Request request = new LOBA_PlanearSemana.Request();
      request.inicio = text;

      LOBA_PlanearSemana.Response response = run(request);

      Assert.isFalse(response.sucesso, 'Refused: ' + text);
      Assert.isTrue(
        response.erro.startsWith('Não percebi o dia'),
        response.erro
      );
    }
  }

  @IsTest
  static void shouldReadTheItemNumbers_FromTheRepsWords() {
    Assert.areEqual(
      new Set<Integer>{ 3, 7, 10 },
      LOBA_PlanearSemana.numbersIn('tira a 3, a 7 e a 10'),
      'Numbers in the text'
    );
    Assert.areEqual(
      new Set<Integer>(),
      LOBA_PlanearSemana.numbersIn(null),
      'No text'
    );
  }

  private static LOBA_PlanearSemana.Response planNextWeek() {
    LOBA_PlanearSemana.Request request = new LOBA_PlanearSemana.Request();
    request.inicio = String.valueOf(Date.today().addDays(7));
    return run(request);
  }

  private static LOBA_PlanearSemana.Response run(
    LOBA_PlanearSemana.Request request
  ) {
    return LOBA_PlanearSemana.planear(
      new List<LOBA_PlanearSemana.Request>{ request }
    )[0];
  }

  private static LOBA_PlanoSemana.Item itemFor(
    LOBA_PlanoSemana plan,
    String accountName
  ) {
    for (LOBA_PlanoSemana.Item item : plan.itens) {
      if (item.conta == accountName) {
        return item;
      }
    }
    Assert.fail('No item for ' + accountName + ': ' + plan.toJson());
    return null;
  }
}
