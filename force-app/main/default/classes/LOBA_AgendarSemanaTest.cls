/**
 * Tests for "LOBA Agendar semana": a plan for next week, built by hand on the showcase records (the Comercial deal on
 * Hotel Teste, decision-maker Rui Matos) and a prospect hotel, turned into events and tasks.
 */
@IsTest
private class LOBA_AgendarSemanaTest {
  private static final Date MONDAY = LOBA_PlanoSemana.mondayOf(
    Date.today().addDays(7)
  );
  private static final String HOTEL = 'Hotel Teste';
  private static final String PROSPECT = 'Hotel Prospeto Teste';

  @TestSetup
  static void setup() {
    LOBA_TestDataFactory.createShowcases();
    Account hotel = [SELECT Id FROM Account WHERE Name = :HOTEL];
    hotel.BillingStreet = 'Rua das Flores, 10';
    hotel.BillingPostalCode = '8200-001';
    hotel.BillingCity = 'Albufeira';
    update hotel;
    insert LOBA_TestDataFactory.newEstablishment(
      PROSPECT,
      'Empreendimento turistico',
      'Hotel'
    );
  }

  @IsTest
  static void shouldCreateTheVisitsAndTasks_WithTheFullWhy() {
    LOBA_PlanoSemana plan = samplePlan();

    Test.startTest();
    LOBA_AgendarSemana.Response response = schedule(plan);
    Test.stopTest();

    Assert.isTrue(response.sucesso, 'Scheduled: ' + response.erro);
    Assert.areEqual(2, response.visitas, 'Deal visit and prospect visit');
    Assert.areEqual(2, response.tarefas, 'Call and WhatsApp');
    Opportunity deal = comercial();
    Event visit = [
      SELECT
        Subject,
        StartDateTime,
        DurationInMinutes,
        WhatId,
        WhoId,
        Location,
        Description,
        LOBA_Plano_Semana__c
      FROM Event
      WHERE WhatId = :deal.Id AND LOBA_Plano_Semana__c != NULL
    ];
    Assert.areEqual('Visita · Hotel Teste', visit.Subject, 'Subject');
    Assert.areEqual(
      LOBA_DataHora.lisbon(MONDAY, Time.newInstance(10, 0, 0, 0)),
      visit.StartDateTime,
      '10:00 in Lisbon'
    );
    Assert.areEqual(60, visit.DurationInMinutes, 'One hour');
    Assert.areEqual(decisionMakerId(), visit.WhoId, 'With the decision-maker');
    Assert.areEqual(
      'Rua das Flores, 10, 8200-001 Albufeira',
      visit.Location,
      'Where to go'
    );
    Assert.isTrue(
      visit.Description.startsWith('Risco Alto 60'),
      visit.Description
    );
    Assert.isTrue(
      visit.Description.endsWith(
        'Plano da ' +
          LOBA_PlanoSemanaTexto.weekLabel(plan) +
          ' · criado pelo Agente Comercial LOBA a ' +
          LOBA_OpportunityContextFormatter.formatDate(Date.today()) +
          '.'
      ),
      visit.Description
    );
    Assert.areEqual(
      plan.semana,
      visit.LOBA_Plano_Semana__c,
      'Tagged with the week'
    );
    Task call = [
      SELECT
        Subject,
        ActivityDate,
        Priority,
        TaskSubtype,
        WhoId,
        LOBA_Plano_Semana__c
      FROM Task
      WHERE Subject LIKE 'Ligar a%'
    ];
    Assert.areEqual(MONDAY.addDays(1), call.ActivityDate, 'Due Tuesday');
    Assert.areEqual('High', call.Priority, 'Alert: high priority');
    Assert.areEqual('Call', call.TaskSubtype, 'A call');
    Assert.areEqual(plan.semana, call.LOBA_Plano_Semana__c, 'Tagged');
    Task whatsapp = [
      SELECT Priority, TaskSubtype
      FROM Task
      WHERE Subject LIKE 'WhatsApp a%'
    ];
    Assert.areEqual('Normal', whatsapp.Priority, 'Médio: normal priority');
    Assert.areEqual('Task', whatsapp.TaskSubtype, 'Not a call');
    Event prospectVisit = [
      SELECT WhatId, WhoId
      FROM Event
      WHERE Subject = 'Prospeção · Hotel Prospeto Teste'
    ];
    Assert.isNull(prospectVisit.WhoId, 'No contact for a prospect');
  }

  @IsTest
  static void shouldSayWhichAlertsGetTheirNextStep_AndHowToUndo() {
    LOBA_AgendarSemana.Response response = schedule(samplePlan());

    Assert.isTrue(
      response.mensagem.startsWith(
        'Agendei 2 visitas e 2 tarefas da ' +
          LOBA_PlanoSemanaTexto.weekLabel(samplePlan()) +
          ':'
      ),
      response.mensagem
    );
    Assert.isTrue(
      response.mensagem.contains(
        'As oportunidades com alerta (Hotel Teste) ficam com próximo passo marcado'
      ),
      response.mensagem
    );
    Assert.isTrue(
      response.mensagem.endsWith(
        'Para desfazer, diz «anula o plano da semana de ' +
          LOBA_OpportunityContextFormatter.formatDate(samplePlan().inicio)
            .left(5) +
          '».'
      ),
      response.mensagem
    );
  }

  @IsTest
  static void shouldNotClaimTheAlert_WhenTheNextStepIsTooFarAhead() {
    LOBA_RiskRules.recordsOverride = LOBA_RiskTestData.riskRules();
    Date later = Date.today().addDays(LOBA_RiskAlertCheck.nextStepDays() + 3);
    LOBA_PlanoSemana plan = new LOBA_PlanoSemana();
    plan.semana = LOBA_PlanoSemana.isoWeek(later);
    plan.inicio = LOBA_PlanoSemana.mondayOf(later);
    plan.fim = plan.inicio.addDays(4);
    plan.geradoEm = Date.today();
    LOBA_PlanoSemana.Item call = item(
      LOBA_PlanoSemana.TYPE_CALL,
      later,
      null,
      'Ligar a Rui Matos · Hotel Teste',
      comercial(),
      decisionMakerId()
    );
    call.alerta = true;
    plan.itens.add(call);
    plan.renumber();

    LOBA_AgendarSemana.Response response = schedule(plan);

    Assert.areEqual(1, response.tarefas, 'The call is scheduled');
    Assert.isFalse(
      response.mensagem.contains('deixa de escalar'),
      'Too late to treat the alert: ' + response.mensagem
    );
    Assert.isTrue(
      response.mensagem.contains(
        'Nas oportunidades com alerta (Hotel Teste) o que agendei fica para depois de'
      ),
      response.mensagem
    );
  }

  @IsTest
  static void shouldNotCreateTwice_WhenTheRepSaysOkAgain() {
    schedule(samplePlan());

    LOBA_AgendarSemana.Response again = schedule(samplePlan());

    Assert.isTrue(again.sucesso, 'Not an error: ' + again.erro);
    Assert.areEqual(0, again.visitas + again.tarefas, 'Nothing new');
    Assert.isTrue(
      again.mensagem.contains('4 itens já estavam agendados e não os repeti.'),
      again.mensagem
    );
    Assert.areEqual(
      2,
      [SELECT COUNT() FROM Event WHERE LOBA_Plano_Semana__c != NULL],
      'Still two visits'
    );
  }

  @IsTest
  static void shouldReturnWhatItCreated_WithTheNumbersOfThePlanTheRepRead() {
    LOBA_PlanoSemana plan = samplePlan();

    LOBA_AgendarSemana.Response response = schedule(plan);

    Assert.isTrue(response.sucesso, 'Scheduled: ' + response.erro);
    List<LOBA_EstadoSemanaRegras.Item> items = listed(response.itens);
    Assert.areEqual(4, items.size());
    for (Integer i = 0; i < items.size(); i++) {
      LOBA_EstadoSemanaRegras.Item listed = items[i];
      LOBA_PlanoSemana.Item planned = plan.itens[i];
      Assert.areEqual(planned.numero, listed.numero, 'The plan number');
      Assert.areEqual(planned.assunto, listed.assunto);
      Assert.areEqual(LOBA_EstadoSemanaRegras.POR_FAZER, listed.estado);
      Assert.areEqual(planned.oportunidade ?? planned.conta, listed.cliente);
      if (planned.isVisit()) {
        Assert.areEqual(LOBA_EstadoSemanaRegras.TIPO_REUNIAO, listed.tipo);
        Assert.areEqual(
          LOBA_DataHora.lisbon(
            planned.dia,
            LOBA_DataHora.parseTime(planned.hora)
          ),
          [SELECT StartDateTime FROM Event WHERE Id = :listed.recordId]
          .StartDateTime
        );
        Assert.areEqual(
          [SELECT StartDateTime FROM Event WHERE Id = :listed.recordId]
          .StartDateTime,
          listed.quando
        );
      } else {
        Assert.areEqual(LOBA_EstadoSemanaRegras.TIPO_TAREFA, listed.tipo);
        Assert.areEqual(planned.dia, listed.dia);
        Assert.areEqual(
          planned.assunto,
          [SELECT Subject FROM Task WHERE Id = :listed.recordId].Subject
        );
      }
    }
  }

  @IsTest
  static void shouldLeaveOutOfItemsWhatWasSkippedOrNotCreated() {
    LOBA_PlanoSemana past = samplePlan();
    past.itens[0].dia = Date.today().addDays(-1);

    LOBA_AgendarSemana.Response skippedPast = schedule(past);
    LOBA_AgendarSemana.Response later = schedule(samplePlan());
    LOBA_AgendarSemana.Response again = schedule(samplePlan());
    LOBA_PlanoSemana old = samplePlan();
    old.geradoEm = Date.today().addDays(-1);
    LOBA_AgendarSemana.Response refused = schedule(old);

    Set<Integer> numbers = new Set<Integer>();
    for (LOBA_EstadoSemanaRegras.Item item : listed(skippedPast.itens)) {
      numbers.add(item.numero);
    }
    Assert.areEqual(
      new Set<Integer>{ 2, 3, 4 },
      numbers,
      'Item 1 passed: it has no record and no number'
    );
    Assert.areEqual(
      1,
      listed(later.itens).size(),
      'Only item 1 is new the second time'
    );
    Assert.areEqual(1, listed(later.itens)[0].numero);
    Assert.areEqual('', again.itens, 'Repeats are not new records');
    Assert.areEqual('', refused.itens, 'Nothing created');
  }

  @IsTest
  static void shouldRefuseAPlanFromAnotherDay() {
    LOBA_PlanoSemana plan = samplePlan();
    plan.geradoEm = Date.today().addDays(-1);

    LOBA_AgendarSemana.Response response = schedule(plan);

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.isTrue(
      response.erro.contains('pede um plano novo para usar os dados de hoje'),
      response.erro
    );
    Assert.areEqual(
      0,
      [SELECT COUNT() FROM Event WHERE LOBA_Plano_Semana__c != NULL],
      'Nothing created'
    );
  }

  @IsTest
  static void shouldSkipAVisitWhoseTimeHasPassed() {
    LOBA_PlanoSemana plan = samplePlan();
    plan.itens[0].dia = Date.today().addDays(-1);

    LOBA_AgendarSemana.Response response = schedule(plan);

    Assert.areEqual(1, response.visitas, 'Only the prospect visit');
    Assert.isTrue(
      response.mensagem.contains('1 item já tinha passado e não foi agendado.'),
      response.mensagem
    );
  }

  @IsTest
  static void shouldRefuse_WhenThereIsNoPlan() {
    LOBA_AgendarSemana.Request request = new LOBA_AgendarSemana.Request();

    LOBA_AgendarSemana.Response response = LOBA_AgendarSemana.agendar(
      new List<LOBA_AgendarSemana.Request>{ request }
    )[0];

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.isTrue(
      response.erro.startsWith('Não tenho nenhum plano para agendar'),
      response.erro
    );
  }

  @IsTest
  static void shouldLetARepWithThePermissionSetScheduleOnHisOwnDeals() {
    // The rep's real profile: it hides Event.Location, which only the permission set gives.
    User rep = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    Opportunity deal = comercial();
    Account hotel = [SELECT Id FROM Account WHERE Name = :HOTEL];
    hotel.OwnerId = rep.Id;
    update hotel;
    deal.OwnerId = rep.Id;
    update deal;
    LOBA_PlanoSemana plan = samplePlan();
    plan.itens.remove(3);
    plan.itens.remove(2);
    plan.itens.remove(1);
    LOBA_AgendarSemana.Response response;

    System.runAs(rep) {
      response = schedule(plan);
    }

    Assert.isTrue(response.sucesso, 'Scheduled as the rep: ' + response.erro);
    Event visit = [
      SELECT OwnerId, LOBA_Plano_Semana__c
      FROM Event
      WHERE WhatId = :deal.Id AND LOBA_Plano_Semana__c != NULL
    ];
    Assert.areEqual(rep.Id, visit.OwnerId, 'In the rep\'s calendar');
    Assert.areEqual(
      plan.semana,
      visit.LOBA_Plano_Semana__c,
      'Tag written with his permissions'
    );
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static List<LOBA_EstadoSemanaRegras.Item> listed(String json) {
    return String.isBlank(json)
      ? new List<LOBA_EstadoSemanaRegras.Item>()
      : (List<LOBA_EstadoSemanaRegras.Item>) System.JSON.deserialize(
          json,
          List<LOBA_EstadoSemanaRegras.Item>.class
        );
  }

  private static LOBA_AgendarSemana.Response schedule(LOBA_PlanoSemana plan) {
    LOBA_AgendarSemana.Request request = new LOBA_AgendarSemana.Request();
    request.plano = plan.toJson();
    return LOBA_AgendarSemana.agendar(
      new List<LOBA_AgendarSemana.Request>{ request }
    )[0];
  }

  /** Monday: the deal visit (alert) and a prospect; Tuesday: a call (alert); Wednesday: a WhatsApp (Médio). */
  private static LOBA_PlanoSemana samplePlan() {
    Opportunity deal = comercial();
    Id decisionMaker = decisionMakerId();
    Account prospect = [SELECT Id FROM Account WHERE Name = :PROSPECT];
    LOBA_PlanoSemana plan = new LOBA_PlanoSemana();
    plan.semana = LOBA_PlanoSemana.isoWeek(MONDAY);
    plan.inicio = MONDAY;
    plan.fim = MONDAY.addDays(4);
    plan.geradoEm = Date.today();
    LOBA_PlanoSemana.Item visit = item(
      LOBA_PlanoSemana.TYPE_VISIT,
      MONDAY,
      '10:00',
      'Visita · Hotel Teste',
      deal,
      decisionMaker
    );
    visit.detalhe = 'Risco Alto 60, alerta por tratar: Sem atividade há 23 dias (limite 14).';
    visit.alerta = true;
    visit.grupo = LOBA_PlaneadorSemana.GROUP_ALERT;
    plan.itens.add(visit);
    LOBA_PlanoSemana.Item prospectVisit = item(
      LOBA_PlanoSemana.TYPE_VISIT,
      MONDAY,
      '11:30',
      'Prospeção · Hotel Prospeto Teste',
      null,
      null
    );
    prospectVisit.contaId = prospect.Id;
    prospectVisit.grupo = LOBA_PlaneadorSemana.GROUP_PROSPECT;
    plan.itens.add(prospectVisit);
    LOBA_PlanoSemana.Item call = item(
      LOBA_PlanoSemana.TYPE_CALL,
      MONDAY.addDays(1),
      null,
      'Ligar a Rui Matos · Hotel Teste',
      deal,
      decisionMaker
    );
    call.alerta = true;
    call.grupo = LOBA_PlaneadorSemana.GROUP_ALERT;
    plan.itens.add(call);
    LOBA_PlanoSemana.Item message = item(
      LOBA_PlanoSemana.TYPE_WHATSAPP,
      MONDAY.addDays(2),
      null,
      'WhatsApp a Rui Matos · Hotel Teste',
      deal,
      decisionMaker
    );
    message.grupo = LOBA_PlaneadorSemana.GROUP_MEDIUM;
    plan.itens.add(message);
    plan.renumber();
    return plan;
  }

  private static LOBA_PlanoSemana.Item item(
    String type,
    Date day,
    String hour,
    String subject,
    Opportunity deal,
    Id contactId
  ) {
    LOBA_PlanoSemana.Item item = new LOBA_PlanoSemana.Item();
    item.tipo = type;
    item.dia = day;
    item.hora = hour;
    item.assunto = subject;
    item.motivo = 'Motivo curto';
    item.alerta = false;
    item.prospecao = deal == null;
    if (deal != null) {
      item.oportunidadeId = deal.Id;
      item.oportunidade = deal.Name;
      item.contaId = deal.AccountId;
      item.conta = HOTEL;
      item.contactoId = contactId;
    } else {
      item.conta = PROSPECT;
    }
    return item;
  }

  private static Opportunity comercial() {
    return [
      SELECT Id, Name, AccountId
      FROM Opportunity
      WHERE Name = :LOBA_TestDataFactory.OPP_COMERCIAL
    ];
  }

  private static Id decisionMakerId() {
    return [SELECT Id FROM Contact WHERE LastName = 'Matos' LIMIT 1].Id;
  }
}
