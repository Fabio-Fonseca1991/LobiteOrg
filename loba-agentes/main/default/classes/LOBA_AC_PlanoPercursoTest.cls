/**
 * The whole planner path as a rep, on standard objects and fields only: plan the week from three source rows,
 * schedule it, delete one item of the returned list, then preview and run the cancellation of the rest. A second test
 * shows the same three actions with the planner switched off reading and writing nothing. The week is Monday 4 March
 * 2030, asked for with a day inside it, so the day the suite runs does not matter.
 */
@IsTest
private class LOBA_AC_PlanoPercursoTest {
  private static final String INSIDE_THE_WEEK = '2030-03-06';

  @TestSetup
  static void setup() {
    LOBA_AC_PlanoTestApoio.criarRep();
  }

  @IsTest
  static void shouldPlanScheduleDeleteOneAndCancelTheRest_AsARep() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.CAPABILITY_PLANNER, 'sim');
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Id me = UserInfo.getUserId();
      Account porto = LOBA_AC_PlanoTestApoio.conta('Cliente A', 'Porto', me);
      Account faro = LOBA_AC_PlanoTestApoio.conta('Cliente B', 'Faro', me);
      Account braga = LOBA_AC_PlanoTestApoio.conta('Cliente C', 'Braga', me);
      LOBA_AC_PlanoTestApoio.oportunidade(
        'Negocio A',
        Date.newInstance(2030, 4, 1),
        porto.Id,
        me
      );
      LOBA_AC_PlanoTestApoio.oportunidade(
        'Negocio B',
        Date.newInstance(2030, 4, 2),
        faro.Id,
        me
      );
      LOBA_AC_PlanoTestApoio.oportunidade(
        'Negocio C',
        Date.newInstance(2030, 4, 3),
        braga.Id,
        me
      );
      LOBA_AC_FontePlano.recordsOverride = new List<LOBA_AC_FontePlano>{
        row('Visitar', 'Negocio A', LOBA_AC_FontePlano.VISITA, 10, 'Visita'),
        row('ReverB', 'Negocio B', LOBA_AC_FontePlano.TAREFA, 20, 'ReverB'),
        row('ReverC', 'Negocio C', LOBA_AC_FontePlano.TAREFA, 30, 'ReverC')
      };

      // 1. The plan
      LOBA_AC_PlanearSemana.Request ask = new LOBA_AC_PlanearSemana.Request();
      ask.inicio = INSIDE_THE_WEEK;
      LOBA_AC_PlanearSemana.Response planned = LOBA_AC_PlanearSemana.planear(
        new List<LOBA_AC_PlanearSemana.Request>{ ask }
      )[0];
      Assert.isTrue(planned.sucesso, 'A plan: ' + planned.erro);
      Assert.areEqual(1, planned.visitas, 'One visit');
      Assert.areEqual(2, planned.tarefas, 'Two tasks');
      Assert.areEqual(
        0,
        [SELECT COUNT() FROM Task WHERE LOBA_Plano_Semana__c != NULL] +
        [SELECT COUNT() FROM Event WHERE LOBA_Plano_Semana__c != NULL],
        'Planning writes nothing'
      );

      // 2. Schedule it
      LOBA_AC_AgendarSemana.Request schedule = new LOBA_AC_AgendarSemana.Request();
      schedule.plano = planned.plano;
      LOBA_AC_AgendarSemana.Response done = LOBA_AC_AgendarSemana.agendar(
        new List<LOBA_AC_AgendarSemana.Request>{ schedule }
      )[0];
      Assert.isTrue(done.sucesso, 'Scheduled: ' + done.erro);
      Assert.areEqual(1, done.visitas, 'One visit created');
      Assert.areEqual(2, done.tarefas, 'Two tasks created');
      Assert.areEqual(
        1,
        [SELECT COUNT() FROM Event WHERE LOBA_Plano_Semana__c != NULL],
        'The visit is tagged'
      );
      Assert.areEqual(
        2,
        [SELECT COUNT() FROM Task WHERE LOBA_Plano_Semana__c != NULL],
        'The tasks are tagged'
      );

      // 3. Delete one item of the returned list (item 2, the first task)
      LOBA_AC_ApagarAtividade.Request one = new LOBA_AC_ApagarAtividade.Request();
      one.itens = done.itens;
      one.numero = 2;
      LOBA_AC_ApagarAtividade.Response preview = LOBA_AC_ApagarAtividade.apagar(
        new List<LOBA_AC_ApagarAtividade.Request>{ one }
      )[0];
      Assert.isTrue(preview.sucesso, 'Item 2 found: ' + preview.erro);
      Assert.isTrue(preview.resumo.contains('ReverB'), preview.resumo);
      LOBA_AC_ApagarAtividade.Request sure = new LOBA_AC_ApagarAtividade.Request();
      sure.confirmar = true;
      sure.pedido = preview.pedido;
      LOBA_AC_ApagarAtividade.Response deleted = LOBA_AC_ApagarAtividade.apagar(
        new List<LOBA_AC_ApagarAtividade.Request>{ sure }
      )[0];
      Assert.isTrue(deleted.sucesso, 'Deleted: ' + deleted.erro);
      Assert.areEqual(
        0,
        [SELECT COUNT() FROM Task WHERE Subject = 'ReverB'],
        'Item 2 is gone'
      );
      Assert.areEqual(
        1,
        [SELECT COUNT() FROM Task WHERE Subject = 'ReverC'],
        'The other task stays'
      );

      // 4. Cancel the rest: the preview deletes nothing, the confirm does
      LOBA_AC_AnularPlano.Request cancel = new LOBA_AC_AnularPlano.Request();
      cancel.confirmar = false;
      LOBA_AC_AnularPlano.Response review = LOBA_AC_AnularPlano.anular(
        new List<LOBA_AC_AnularPlano.Request>{ cancel }
      )[0];
      Assert.isTrue(review.sucesso, 'Preview: ' + review.erro);
      Assert.areEqual(1, review.visitas, 'One visit to cancel');
      Assert.areEqual(1, review.tarefas, 'One task to cancel');
      Assert.areNotEqual('', review.pedido, 'A token to confirm');
      Assert.areEqual(
        1,
        [SELECT COUNT() FROM Event WHERE LOBA_Plano_Semana__c != NULL],
        'The preview deletes nothing'
      );

      LOBA_AC_AnularPlano.Request confirm = new LOBA_AC_AnularPlano.Request();
      confirm.confirmar = true;
      confirm.pedido = review.pedido;
      LOBA_AC_AnularPlano.Response removed = LOBA_AC_AnularPlano.anular(
        new List<LOBA_AC_AnularPlano.Request>{ confirm }
      )[0];
      Assert.isTrue(removed.sucesso, 'Cancelled: ' + removed.erro);
      Assert.areEqual(
        0,
        [SELECT COUNT() FROM Event WHERE LOBA_Plano_Semana__c != NULL] +
        [SELECT COUNT() FROM Task WHERE LOBA_Plano_Semana__c != NULL],
        'Nothing of the plan is left'
      );
    }
  }

  @IsTest
  static void shouldReadAndWriteNothing_WhenThePlannerIsSwitchedOff() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.CAPABILITY_PLANNER, 'não');
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Integer queries = Limits.getQueries();
      Integer dml = Limits.getDmlStatements();

      LOBA_AC_PlanearSemana.Response planned = LOBA_AC_PlanearSemana.planear(
        new List<LOBA_AC_PlanearSemana.Request>{
          new LOBA_AC_PlanearSemana.Request()
        }
      )[0];
      LOBA_AC_AgendarSemana.Request schedule = new LOBA_AC_AgendarSemana.Request();
      schedule.plano = '{}';
      LOBA_AC_AgendarSemana.Response done = LOBA_AC_AgendarSemana.agendar(
        new List<LOBA_AC_AgendarSemana.Request>{ schedule }
      )[0];
      LOBA_AC_AnularPlano.Response cancelled = LOBA_AC_AnularPlano.anular(
        new List<LOBA_AC_AnularPlano.Request>{
          new LOBA_AC_AnularPlano.Request()
        }
      )[0];

      Assert.areEqual(queries, Limits.getQueries(), 'Nothing is read');
      Assert.areEqual(dml, Limits.getDmlStatements(), 'Nothing is written');
      Assert.isFalse(planned.sucesso, 'No plan');
      Assert.isFalse(done.sucesso, 'No scheduling');
      Assert.isFalse(cancelled.sucesso, 'No cancelling');
      Assert.areEqual(System.Label.LOBA_AC_Plano_Desligado, planned.erro);
      Assert.areEqual(System.Label.LOBA_AC_Plano_Desligado, done.erro);
      Assert.areEqual(System.Label.LOBA_AC_Plano_Desligado, cancelled.erro);
    }
  }

  @IsTest
  static void shouldLeaveOutADealWithAMeetingInTheWeek_WhenAReminderRowReadsEveryEvent() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.CAPABILITY_PLANNER, 'sim');
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Id me = UserInfo.getUserId();
      Account porto = LOBA_AC_PlanoTestApoio.conta('Cliente A', 'Porto', me);
      Opportunity deal = LOBA_AC_PlanoTestApoio.oportunidade(
        'Negocio A',
        Date.newInstance(2030, 4, 1),
        porto.Id,
        me
      );
      LOBA_AC_PlanoTestApoio.evento(
        'Reuniao com o cliente',
        Datetime.newInstanceGmt(2030, 3, 6, 12, 0, 0),
        deal.Id,
        null,
        me
      );
      LOBA_AC_FontePlano.recordsOverride = new List<LOBA_AC_FontePlano>{
        row('Visitar', 'Negocio A', LOBA_AC_FontePlano.VISITA, 10, 'Visita'),
        calendar()
      };

      LOBA_AC_PlanearSemana.Request ask = new LOBA_AC_PlanearSemana.Request();
      ask.inicio = INSIDE_THE_WEEK;
      LOBA_AC_PlanearSemana.Response planned = LOBA_AC_PlanearSemana.planear(
        new List<LOBA_AC_PlanearSemana.Request>{ ask }
      )[0];

      Assert.isTrue(planned.sucesso, 'A plan: ' + planned.erro);
      Assert.areEqual(0, planned.visitas, 'The deal already has its meeting');
      LOBA_AC_PlanoSemana plan = LOBA_AC_PlanoSemana.fromJson(planned.plano);
      Assert.areEqual(1, plan.jaMarcadas.size(), 'Named: ' + plan.jaMarcadas);
      Assert.areEqual(1, plan.lembretes.size(), 'The meeting shows as a reminder');
    }
  }

  @IsTest
  static void shouldNotProposeTheVisitAgain_WhenTheSameWeekIsPlannedAfterScheduling() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.CAPABILITY_PLANNER, 'sim');
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Id me = UserInfo.getUserId();
      Account porto = LOBA_AC_PlanoTestApoio.conta('Cliente A', 'Porto', me);
      LOBA_AC_PlanoTestApoio.oportunidade(
        'Negocio A',
        Date.newInstance(2030, 4, 1),
        porto.Id,
        me
      );
      LOBA_AC_FontePlano.recordsOverride = new List<LOBA_AC_FontePlano>{
        row('Visitar', 'Negocio A', LOBA_AC_FontePlano.VISITA, 10, 'Visita'),
        calendar()
      };
      LOBA_AC_PlanearSemana.Request ask = new LOBA_AC_PlanearSemana.Request();
      ask.inicio = INSIDE_THE_WEEK;
      LOBA_AC_PlanearSemana.Response first = LOBA_AC_PlanearSemana.planear(
        new List<LOBA_AC_PlanearSemana.Request>{ ask }
      )[0];
      Assert.areEqual(1, first.visitas, 'The first plan visits: ' + first.erro);
      LOBA_AC_AgendarSemana.Request schedule = new LOBA_AC_AgendarSemana.Request();
      schedule.plano = first.plano;
      LOBA_AC_AgendarSemana.Response done = LOBA_AC_AgendarSemana.agendar(
        new List<LOBA_AC_AgendarSemana.Request>{ schedule }
      )[0];
      Assert.isTrue(done.sucesso, 'Scheduled: ' + done.erro);
      Assert.areEqual(1, done.visitas, 'The visit is in the calendar');

      LOBA_AC_PlanearSemana.Response again = LOBA_AC_PlanearSemana.planear(
        new List<LOBA_AC_PlanearSemana.Request>{ ask }
      )[0];

      Assert.isTrue(again.sucesso, 'A second plan: ' + again.erro);
      Assert.areEqual(0, again.visitas, 'No second visit for the same deal');
      LOBA_AC_PlanoSemana plan = LOBA_AC_PlanoSemana.fromJson(again.plano);
      Assert.areEqual(1, plan.jaMarcadas.size(), 'Named: ' + plan.jaMarcadas);
    }
  }

  /** The catch-all reminder row over Event: «the meetings already in the calendar». */
  private static LOBA_AC_FontePlano calendar() {
    LOBA_AC_FontePlano source = LOBA_AC_PlanoTestApoio.fonte(
      'Calendario',
      'Event',
      null,
      LOBA_AC_FontePlano.LEMBRETE
    );
    source.ordem = 50;
    source.campoData = 'StartDateTime';
    source.assunto = '{Subject}';
    return source;
  }

  private static LOBA_AC_FontePlano row(
    String id,
    String deal,
    String action,
    Integer order,
    String subject
  ) {
    LOBA_AC_FontePlano source = LOBA_AC_PlanoTestApoio.fonte(
      id,
      'Opportunity',
      'Name = ' + deal,
      action
    );
    source.ordem = order;
    source.diaAlvo = 1;
    source.assunto = subject;
    return source;
  }
}
