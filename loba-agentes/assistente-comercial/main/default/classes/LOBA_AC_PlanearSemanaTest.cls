/**
 * Tests for LOBA_AC_PlanearSemana, the action «LOBA AC Planear semana»: the switch, the week (R1), the limit of three
 * requests, a day the rep names badly, a holiday, adjusting a previous plan without reading the org, and an end-to-end
 * plan as a rep from two source rows on standard fields. The week of the end-to-end tests is Monday 4 March 2030 (asked
 * for with a day inside it), so the day the suite runs does not matter.
 */
@IsTest
private class LOBA_AC_PlanearSemanaTest {
  private static final Date MONDAY = Date.newInstance(2030, 3, 4);
  private static final String INSIDE_THE_WEEK = '2030-03-06';

  @TestSetup
  static void setup() {
    LOBA_AC_PlanoTestApoio.criarRep();
  }

  // ─── The switch ──────────────────────────────────────────────────────

  @IsTest
  static void shouldAnswerNotSwitchedOn_ReadingNothing_WhenTheSwitchIsOff() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.CAPABILITY_PLANNER, 'não');
    Integer queries = Limits.getQueries();

    List<LOBA_AC_PlanearSemana.Response> responses;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      queries = Limits.getQueries();
      responses = LOBA_AC_PlanearSemana.planear(
        new List<LOBA_AC_PlanearSemana.Request>{
          request(INSIDE_THE_WEEK, null, null, null),
          request(null, true, null, null),
          request(null, null, '3', '{}'),
          request(null, null, null, null),
          request(null, null, null, null)
        }
      );
      Assert.areEqual(queries, Limits.getQueries(), 'Nothing is read');
    }

    Assert.areEqual(5, responses.size(), 'One response per request');
    for (LOBA_AC_PlanearSemana.Response response : responses) {
      Assert.isFalse(response.sucesso, 'No plan');
      Assert.areEqual(
        System.Label.LOBA_AC_Plano_Desligado,
        response.erro,
        'The switch answer, even past the third request'
      );
      Assert.areEqual('', response.resumo, 'No text');
      Assert.areEqual('', response.plano, 'No plan');
    }
  }

  @IsTest
  static void shouldBeOffByDefault_WhenNoSettingSaysOtherwise() {
    List<LOBA_AC_PlanearSemana.Response> responses;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      responses = LOBA_AC_PlanearSemana.planear(
        new List<LOBA_AC_PlanearSemana.Request>{
          request(null, null, null, null)
        }
      );
    }

    Assert.areEqual(
      System.Label.LOBA_AC_Plano_Desligado,
      responses[0].erro,
      'Dormant until switched on'
    );
  }

  // ─── The week (R1) ───────────────────────────────────────────────────

  @IsTest
  static void shouldPlanTheWeekOfTheDayTheRepNames() {
    switchOn();
    LOBA_AC_FontePlano.recordsOverride = new List<LOBA_AC_FontePlano>();

    LOBA_AC_PlanearSemana.Response response = plan(
      request(INSIDE_THE_WEEK, null, null, null)
    );

    Assert.isTrue(response.sucesso, 'A plan: ' + response.erro);
    LOBA_AC_PlanoSemana plan = LOBA_AC_PlanoSemana.fromJson(response.plano);
    Assert.areEqual('2030-W10', plan.semana, 'The week of 6 March 2030');
    Assert.areEqual(MONDAY, plan.inicio, 'From the Monday');
    Assert.areEqual(MONDAY.addDays(4), plan.fim, 'To the Friday');
    Assert.isTrue(
      response.resumo.contains('Plano da semana 10 · 04 a 08/03/2030'),
      'The text names the week: ' + response.resumo
    );
  }

  @IsTest
  static void shouldPlanNextWeek_WhenTheRepAsksForItWithoutADay() {
    switchOn();
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_NEXT_WEEK_DAY, '8');
    LOBA_AC_FontePlano.recordsOverride = new List<LOBA_AC_FontePlano>();
    Date nextMonday = LOBA_AC_PlanoSemana.mondayOf(
        LOBA_AC_DataHora.localDay(Datetime.now())
      )
      .addDays(7);

    LOBA_AC_PlanearSemana.Response response = plan(
      request(null, true, null, null)
    );

    Assert.isTrue(response.sucesso, 'A plan: ' + response.erro);
    Assert.areEqual(
      nextMonday,
      LOBA_AC_PlanoSemana.fromJson(response.plano).inicio,
      'Next Monday, though the cutover is never'
    );
  }

  @IsTest
  static void shouldPlanNextWeek_FromTheConfiguredCutoverDay() {
    switchOn();
    // From Monday on, an empty request plans next week: true on every day the suite can run.
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_NEXT_WEEK_DAY, '1');
    LOBA_AC_FontePlano.recordsOverride = new List<LOBA_AC_FontePlano>();
    Date nextMonday = LOBA_AC_PlanoSemana.mondayOf(
        LOBA_AC_DataHora.localDay(Datetime.now())
      )
      .addDays(7);

    LOBA_AC_PlanearSemana.Response response = plan(
      request(null, null, null, null)
    );

    Assert.isTrue(response.sucesso, 'A plan: ' + response.erro);
    Assert.areEqual(
      nextMonday,
      LOBA_AC_PlanoSemana.fromJson(response.plano).inicio,
      'The cutover moved the plan to next week'
    );
  }

  @IsTest
  static void shouldAnswerTheLabel_ReadingNothing_WhenTheWeekIsOver() {
    switchOn();
    Integer queries = Limits.getQueries();

    LOBA_AC_PlanearSemana.Response response = plan(
      request('2020-01-08', null, null, null)
    );

    Assert.isFalse(response.sucesso, 'No plan');
    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Plano_SemanaPassou,
        new List<String>{ '06/01/2020' }
      ),
      response.erro,
      'The week-over label, with the Monday'
    );
    Assert.areEqual(queries, Limits.getQueries(), 'Nothing is read');
    Assert.areEqual('', response.plano, 'No plan');
  }

  @IsTest
  static void shouldRefuseADayItCannotRead() {
    switchOn();
    Integer queries = Limits.getQueries();

    LOBA_AC_PlanearSemana.Response response = plan(
      request('quando calhar', null, null, null)
    );

    Assert.isFalse(response.sucesso, 'No plan');
    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Plano_DiaInvalido,
        new List<String>{ 'quando calhar' }
      ),
      response.erro,
      'The invalid day, quoted'
    );
    Assert.areEqual(queries, Limits.getQueries(), 'Nothing is read');
  }

  // ─── Requests per call ───────────────────────────────────────────────

  @IsTest
  static void shouldAnswerTheFirstThreeRequests_AndAskToRepeatTheOthers() {
    switchOn();
    String previous = twoTaskPlan().toJson();
    List<LOBA_AC_PlanearSemana.Request> requests = new List<LOBA_AC_PlanearSemana.Request>();
    for (Integer i = 0; i < 5; i++) {
      requests.add(
        request(null, null, String.valueOf(1 + Math.mod(i, 2)), previous)
      );
    }
    requests[1].remover = '9';

    List<LOBA_AC_PlanearSemana.Response> responses = LOBA_AC_PlanearSemana.planear(
      requests
    );

    Assert.areEqual(5, responses.size(), 'One response per request');
    Assert.isTrue(responses[0].sucesso, 'First answered');
    Assert.isFalse(responses[1].sucesso, 'Second answered, with its own error');
    Assert.areNotEqual(
      System.Label.LOBA_AC_Plano_PedidosDemais,
      responses[1].erro,
      'The second error is its own'
    );
    Assert.isTrue(responses[2].sucesso, 'Third answered');
    for (Integer i = 3; i < 5; i++) {
      Assert.isFalse(responses[i].sucesso, 'No answer for request ' + i);
      Assert.areEqual(
        System.Label.LOBA_AC_Plano_PedidosDemais,
        responses[i].erro,
        'Asked to repeat request ' + i
      );
    }
  }

  // ─── A holiday (R2) ──────────────────────────────────────────────────

  @IsTest
  static void shouldListAHoliday_AndPutNothingOnIt() {
    switchOn();
    Date holiday = MONDAY.addDays(2);
    LOBA_AC_Feriados.fixedHolidays = new Map<Date, String>{
      holiday => 'Feriado de teste'
    };
    LOBA_AC_PlanearSemana.Response response;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      LOBA_AC_PlanoTestApoio.oportunidade(
        'Negócio A',
        MONDAY.addDays(30),
        LOBA_AC_PlanoTestApoio.conta('Cliente A', 'Porto', UserInfo.getUserId())
          .Id,
        UserInfo.getUserId()
      );
      LOBA_AC_FontePlano row = LOBA_AC_PlanoTestApoio.fonte(
        'Tarefas',
        'Opportunity',
        'IsClosed = false',
        LOBA_AC_FontePlano.TAREFA
      );
      row.diaAlvo = 3;
      row.assunto = 'Rever · {Account.Name}';
      LOBA_AC_FontePlano.recordsOverride = new List<LOBA_AC_FontePlano>{ row };

      response = plan(request(INSIDE_THE_WEEK, null, null, null));
    }

    Assert.isTrue(response.sucesso, 'A plan: ' + response.erro);
    LOBA_AC_PlanoSemana plan = LOBA_AC_PlanoSemana.fromJson(response.plano);
    Assert.areEqual(1, plan.feriados.size(), 'The holiday is listed');
    Assert.areEqual(holiday, plan.feriados[0].dia, 'On its day');
    Assert.areEqual(1, plan.itens.size(), 'The task is placed');
    Assert.areEqual(
      MONDAY.addDays(3),
      plan.itens[0].dia,
      'The third working day is the Thursday: the holiday takes no item'
    );
    Assert.isTrue(
      response.resumo.contains('quarta 06/03 (Feriado de teste)'),
      'The text names the holiday: ' + response.resumo
    );
  }

  // ─── Adjusting a plan ────────────────────────────────────────────────

  @IsTest
  static void shouldTakeItemsOutOfThePreviousPlan_ReadingNothing() {
    switchOn();
    LOBA_AC_PlanoSemana previous = twoTaskPlan();
    Integer queries = Limits.getQueries();

    LOBA_AC_PlanearSemana.Response response = plan(
      request(null, null, 'tira o 1', previous.toJson())
    );

    Assert.areEqual(queries, Limits.getQueries(), 'The org is not read');
    Assert.isTrue(response.sucesso, 'Adjusted: ' + response.erro);
    LOBA_AC_PlanoSemana adjusted = LOBA_AC_PlanoSemana.fromJson(response.plano);
    Assert.areEqual(1, adjusted.itens.size(), 'One item left');
    Assert.areEqual(
      'Tarefa dois',
      adjusted.itens[0].assunto,
      'The other one stays'
    );
    Assert.areEqual(1, adjusted.itens[0].numero, 'Renumbered from 1');
    Assert.areEqual(0, response.visitas, 'No visits');
    Assert.areEqual(1, response.tarefas, 'One task');
    Assert.isTrue(
      response.resumo.contains('- (1) Tarefa dois'),
      response.resumo
    );
    Assert.isFalse(
      response.resumo.contains('Tarefa um'),
      'The removed one is gone'
    );
  }

  @IsTest
  static void shouldRefuseToAdjust_WithADistinctLabelForEachCase() {
    switchOn();
    String valid = twoTaskPlan().toJson();

    List<String> errors = new List<String>{
      plan(request(null, null, '1', null)).erro,
      plan(request(null, null, '1', 'isto não é um plano')).erro,
      plan(request(null, null, '1', 'null')).erro,
      plan(request(null, null, 'o primeiro', valid)).erro,
      plan(request(null, null, '7', valid)).erro,
      plan(request(null, null, '7 e 8', valid)).erro
    };

    Assert.areEqual(
      System.Label.LOBA_AC_Plano_SemPlanoAnterior,
      errors[0],
      'No previous plan'
    );
    Assert.areEqual(
      System.Label.LOBA_AC_Plano_PlanoInvalido,
      errors[1],
      'An invalid plan'
    );
    Assert.areEqual(
      System.Label.LOBA_AC_Plano_PlanoInvalido,
      errors[2],
      'The text null is an invalid plan, not a fault'
    );
    Assert.areEqual(
      System.Label.LOBA_AC_Plano_SemNumeros,
      errors[3],
      'No numbers'
    );
    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Plano_ItemDesconhecido,
        new List<String>{ '7', '2' }
      ),
      errors[4],
      'One unknown number, with the size of the plan'
    );
    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Plano_ItensDesconhecidos,
        new List<String>{ '7, 8', '2' }
      ),
      errors[5],
      'Several unknown numbers'
    );
    Assert.areEqual(
      5,
      new Set<String>(errors).size(),
      'Each refusal has its own sentence'
    );
  }

  @IsTest
  static void shouldTakeTheNumbersOutOfAText() {
    Assert.areEqual(
      new Set<Integer>{ 3, 7, 10 },
      LOBA_AC_PlanearSemana.numbersIn('3, 7 e 10'),
      'Numbers in a sentence'
    );
    Assert.areEqual(
      new Set<Integer>{ 3 },
      LOBA_AC_PlanearSemana.numbersIn('tira o 3 e o 3'),
      'No repeats'
    );
    Assert.isTrue(
      LOBA_AC_PlanearSemana.numbersIn(null).isEmpty(),
      'Null has none'
    );
    Assert.isTrue(
      LOBA_AC_PlanearSemana.numbersIn('nenhum').isEmpty(),
      'Words have none'
    );
  }

  // ─── End to end, as a rep ────────────────────────────────────────────

  @IsTest
  static void shouldBuildAPlanFromTwoSourceRows_AsARep() {
    switchOn();
    LOBA_AC_PlanearSemana.Response response;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Id me = UserInfo.getUserId();
      Account porto = LOBA_AC_PlanoTestApoio.conta('Cliente A', 'Porto', me);
      Account faro = LOBA_AC_PlanoTestApoio.conta('Cliente B', 'Faro', me);
      LOBA_AC_PlanoTestApoio.oportunidade(
        'Visita A',
        MONDAY.addDays(20),
        porto.Id,
        me
      );
      LOBA_AC_PlanoTestApoio.oportunidade(
        'Tarefa B',
        MONDAY.addDays(21),
        faro.Id,
        me
      );
      LOBA_AC_FontePlano visit = LOBA_AC_PlanoTestApoio.fonte(
        'Visitar',
        'Opportunity',
        'Name = Visita A',
        LOBA_AC_FontePlano.VISITA
      );
      visit.ordem = 10;
      visit.diaAlvo = 1;
      visit.assunto = 'Visita · {Account.Name}';
      visit.motivo = 'Fecha a {CloseDate}';
      LOBA_AC_FontePlano task = LOBA_AC_PlanoTestApoio.fonte(
        'Rever',
        'Opportunity',
        'Name = Tarefa B',
        LOBA_AC_FontePlano.TAREFA
      );
      task.ordem = 20;
      task.diaAlvo = 1;
      task.assunto = 'Rever · {Account.Name}';
      LOBA_AC_FontePlano.recordsOverride = new List<LOBA_AC_FontePlano>{
        visit,
        task
      };

      response = plan(request(INSIDE_THE_WEEK, null, null, null));
    }

    Assert.isTrue(response.sucesso, 'A plan: ' + response.erro);
    Assert.areEqual('', response.erro, 'No error');
    Assert.areEqual(1, response.visitas, 'One visit');
    Assert.areEqual(1, response.tarefas, 'One task');
    LOBA_AC_PlanoSemana plan = LOBA_AC_PlanoSemana.fromJson(response.plano);
    Assert.areEqual(2, plan.itens.size(), 'Two items');
    Assert.areEqual('Visita', plan.itens[0].tipo, 'The visit first');
    Assert.areEqual('10:00', plan.itens[0].hora, 'At the first slot');
    Assert.areEqual('Visitar', plan.itens[0].fonte, 'From its row');
    Assert.areEqual('Rever', plan.itens[1].fonte, 'Then the task');
    Assert.areEqual(1, plan.itens[0].numero, 'Numbered from 1');
    Assert.areEqual(2, plan.itens[1].numero, 'Then 2');
    Assert.isTrue(
      response.resumo.contains(
        '- (1) 10:00 Visita · Cliente A — Fecha a 24/03'
      ),
      'The visit line has its hour and reason: ' + response.resumo
    );
    Assert.isTrue(
      response.resumo.contains('- (2) Rever · Cliente B'),
      'The task line has no hour: ' + response.resumo
    );
    Assert.isTrue(
      response.resumo.contains('Segunda 04/03'),
      'The day heading: ' + response.resumo
    );
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static void switchOn() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.CAPABILITY_PLANNER, 'sim');
  }

  private static LOBA_AC_PlanearSemana.Request request(
    String day,
    Boolean nextWeek,
    String remove,
    String previous
  ) {
    LOBA_AC_PlanearSemana.Request request = new LOBA_AC_PlanearSemana.Request();
    request.inicio = day;
    request.proximaSemana = nextWeek;
    request.remover = remove;
    request.planoAnterior = previous;
    return request;
  }

  private static LOBA_AC_PlanearSemana.Response plan(
    LOBA_AC_PlanearSemana.Request request
  ) {
    return LOBA_AC_PlanearSemana.planear(
      new List<LOBA_AC_PlanearSemana.Request>{ request }
    )[0];
  }

  /** A plan made by hand: two tasks on two days, as an earlier answer would have returned it. */
  private static LOBA_AC_PlanoSemana twoTaskPlan() {
    LOBA_AC_PlanoSemana plan = new LOBA_AC_PlanoSemana();
    plan.semana = '2030-W10';
    plan.inicio = MONDAY;
    plan.fim = MONDAY.addDays(4);
    plan.geradoEm = MONDAY;
    plan.itens.add(task('Tarefa um', MONDAY));
    plan.itens.add(task('Tarefa dois', MONDAY.addDays(1)));
    plan.renumber();
    return plan;
  }

  private static LOBA_AC_PlanoSemana.Item task(String subject, Date day) {
    LOBA_AC_PlanoSemana.Item item = new LOBA_AC_PlanoSemana.Item();
    item.tipo = LOBA_AC_PlanoSemana.TYPE_TASK;
    item.acao = LOBA_AC_FontePlano.TAREFA;
    item.assunto = subject;
    item.dia = day;
    item.fixo = false;
    item.alta = false;
    return item;
  }
}
