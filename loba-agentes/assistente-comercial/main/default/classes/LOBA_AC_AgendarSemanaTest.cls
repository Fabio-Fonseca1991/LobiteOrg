/**
 * Tests for LOBA_AC_AgendarSemana, the action «LOBA AC Agendar semana», as a rep: the switch reads nothing (the plan
 * is not even opened), R23 (a plan that does not parse, one not made today, one with no items; repeats; items in the
 * past; the counts in the message), R24 and R25 field by field, R26 (Type never written), R27 (the footer), R28 (one
 * insert, a failed record goes back to its item, how to undo) and section 6.2 (the itens the agent keeps, numbered as
 * the plan, and used at once by «apagar» and «reagendar»). The plans are built by hand on standard records, for the
 * week after the one the suite runs in, so no visit is in the past.
 */
@IsTest
private class LOBA_AC_AgendarSemanaTest {
  private static final Date TODAY = LOBA_AC_DataHora.localDay(Datetime.now());
  private static final Date MONDAY = LOBA_AC_PlanoSemana.mondayOf(TODAY)
    .addDays(7);
  private static final String ADDRESS = 'Rua Um, 1, 4000-001 Porto';

  @TestSetup
  static void setup() {
    LOBA_AC_PlanoTestApoio.criarRep();
  }

  // ─── The switch and the limit ────────────────────────────────────────

  @IsTest
  static void shouldAnswerNotSwitchedOn_ReadingNothing_WhenTheSwitchIsOff() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.CAPABILITY_PLANNER, 'não');

    List<LOBA_AC_AgendarSemana.Response> responses;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Integer queries = Limits.getQueries();
      Integer statements = Limits.getDmlStatements();
      responses = LOBA_AC_AgendarSemana.agendar(
        new List<LOBA_AC_AgendarSemana.Request>{
          request('{}'),
          request(null),
          request('x'),
          request('{}'),
          request('{}')
        }
      );
      Assert.areEqual(queries, Limits.getQueries(), 'Nothing is read');
      Assert.areEqual(
        statements,
        Limits.getDmlStatements(),
        'Nothing is written'
      );
    }

    Assert.areEqual(5, responses.size(), 'One response per request');
    for (LOBA_AC_AgendarSemana.Response response : responses) {
      Assert.isFalse(response.sucesso, 'Nothing scheduled');
      Assert.areEqual(
        System.Label.LOBA_AC_Plano_Desligado,
        response.erro,
        'Switch'
      );
      Assert.areEqual('', response.mensagem, 'No message');
      Assert.areEqual('', response.itens, 'No list');
    }
  }

  @IsTest
  static void shouldAnswerOnlyThreePlans_AndAskTheRestToRepeat() {
    switchOn();

    List<LOBA_AC_AgendarSemana.Response> responses;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      responses = LOBA_AC_AgendarSemana.agendar(
        new List<LOBA_AC_AgendarSemana.Request>{
          request(''),
          request(''),
          request(''),
          request(''),
          request('')
        }
      );
    }

    Assert.areEqual(5, responses.size(), 'One response per request, in order');
    for (Integer i = 0; i < 3; i++) {
      Assert.areEqual(
        System.Label.LOBA_AC_Agendar_SemPlano,
        responses[i].erro,
        'Answered'
      );
    }
    for (Integer i = 3; i < 5; i++) {
      Assert.areEqual(
        System.Label.LOBA_AC_Plano_PedidosDemais,
        responses[i].erro,
        'Asked to repeat'
      );
    }
  }

  // ─── R23: what a plan must be ────────────────────────────────────────

  @IsTest
  static void shouldRefuseAPlanThatIsMissingOrDoesNotParse() {
    switchOn();

    List<LOBA_AC_AgendarSemana.Response> responses;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      responses = LOBA_AC_AgendarSemana.agendar(
        new List<LOBA_AC_AgendarSemana.Request>{
          request(null),
          request('isto não é um plano'),
          request('null')
        }
      );
    }

    Assert.areEqual(
      System.Label.LOBA_AC_Agendar_SemPlano,
      responses[0].erro,
      'No plan'
    );
    Assert.areEqual(
      System.Label.LOBA_AC_Agendar_PlanoInvalido,
      responses[1].erro,
      'Not JSON'
    );
    Assert.areEqual(
      System.Label.LOBA_AC_Agendar_PlanoInvalido,
      responses[2].erro,
      'JSON null'
    );
    for (LOBA_AC_AgendarSemana.Response response : responses) {
      Assert.isFalse(response.sucesso, 'Nothing scheduled');
      Assert.areEqual(
        0,
        response.visitas + response.tarefas,
        'Nothing created'
      );
    }
  }

  @IsTest
  static void shouldRefuseAPlanNotMadeToday_AndOneWithoutItems() {
    switchOn();
    LOBA_AC_PlanoSemana yesterday = plan(
      new List<LOBA_AC_PlanoSemana.Item>{ newTask(1, 'Ligar', null) }
    );
    yesterday.geradoEm = TODAY.addDays(-1);
    LOBA_AC_PlanoSemana undated = plan(
      new List<LOBA_AC_PlanoSemana.Item>{ newTask(1, 'Ligar', null) }
    );
    undated.geradoEm = null;
    LOBA_AC_PlanoSemana empty = plan(new List<LOBA_AC_PlanoSemana.Item>());

    List<LOBA_AC_AgendarSemana.Response> responses;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      responses = LOBA_AC_AgendarSemana.agendar(
        new List<LOBA_AC_AgendarSemana.Request>{
          request(yesterday.toJson()),
          request(undated.toJson()),
          request(empty.toJson())
        }
      );
    }

    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Agendar_PlanoDeOutroDia,
        new List<String>{
          LOBA_AC_OpportunityContextFormatter.formatDate(TODAY.addDays(-1))
        }
      ),
      responses[0].erro,
      'Made yesterday: the day is named'
    );
    Assert.areEqual(
      System.Label.LOBA_AC_Agendar_PlanoSemData,
      responses[1].erro,
      'No day'
    );
    Assert.areEqual(
      System.Label.LOBA_AC_Agendar_PlanoVazio,
      responses[2].erro,
      'No items'
    );
    Assert.areEqual(
      0,
      [SELECT COUNT() FROM Task WHERE LOBA_Plano_Semana__c != NULL],
      'Nothing created'
    );
  }

  // ─── R24 to R27: the records ─────────────────────────────────────────

  @IsTest
  static void shouldCreateTheVisitAsAnEvent_FieldByField() {
    switchOn();
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_VISIT_MINUTES, '45');
    LOBA_AC_AgendarSemana.Response response;
    Event visit;
    Data data;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      data = makeData();
      LOBA_AC_PlanoSemana.Item item = newVisit(
        1,
        'Visita · Cliente A',
        '10:00',
        data
      );
      item.motivo = 'Fecha em breve';
      response = schedule(plan(new List<LOBA_AC_PlanoSemana.Item>{ item }));
      visit = [
        SELECT
          Subject,
          StartDateTime,
          DurationInMinutes,
          WhatId,
          WhoId,
          Location,
          Description,
          ShowAs,
          LOBA_Plano_Semana__c
        FROM Event
        WHERE LOBA_Plano_Semana__c != NULL
      ];
    }

    Assert.isTrue(response.sucesso, 'Scheduled: ' + response.erro);
    Assert.areEqual(1, response.visitas, 'One visit');
    Assert.areEqual(0, response.tarefas, 'No task');
    Assert.areEqual('Visita · Cliente A', visit.Subject, 'Subject');
    Assert.areEqual(
      LOBA_AC_DataHora.inZone(MONDAY, Time.newInstance(10, 0, 0, 0)),
      visit.StartDateTime,
      '10:00 in the configured zone'
    );
    Assert.areEqual(45, visit.DurationInMinutes, 'The configured minutes');
    Assert.areEqual(data.account.Id, visit.WhatId, 'Linked to the account');
    Assert.areEqual(data.contact.Id, visit.WhoId, 'With the contact');
    Assert.areEqual(
      ADDRESS,
      visit.Location,
      'The account address wins over the place text'
    );
    Assert.areEqual('Busy', visit.ShowAs, 'Busy');
    Assert.areEqual(
      LOBA_AC_PlanoSemana.isoWeek(MONDAY),
      visit.LOBA_Plano_Semana__c,
      'Tagged with the week'
    );
    Assert.isTrue(
      visit.Description.startsWith('Fecha em breve\n\n'),
      'Reason, blank line: ' + visit.Description
    );
    Assert.areEqual(
      'Fecha em breve\n\n' +
      String.format(
        System.Label.LOBA_AC_Plano_Rodape,
        new List<String>{
          LOBA_AC_PlanoSemanaTexto.weekLabel(
            plan(new List<LOBA_AC_PlanoSemana.Item>())
          ),
          LOBA_AC_OpportunityContextFormatter.formatDate(TODAY)
        }
      ),
      visit.Description,
      'R27: the footer is the label, with no client name'
    );
  }

  @IsTest
  static void shouldUseThePlaceText_WhenTheAccountHasNoAddress() {
    switchOn();
    Event visit;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Account bare = new Account(Name = 'Sem morada');
      insert bare;
      LOBA_AC_PlanoSemana.Item item = newVisit(1, 'Visita', '10:00', null);
      item.contaId = bare.Id;
      item.whatId = bare.Id;
      item.local = 'Braga';
      item.motivo = null;
      schedule(plan(new List<LOBA_AC_PlanoSemana.Item>{ item }));
      visit = [
        SELECT Location, Description
        FROM Event
        WHERE LOBA_Plano_Semana__c != NULL
      ];
    }

    Assert.areEqual('Braga', visit.Location, 'The place text');
    Assert.isFalse(
      visit.Description.startsWith('\n'),
      'No blank line without a reason'
    );
  }

  @IsTest
  static void shouldCreateTheTasks_WithTheRightPriorityAndSubtype() {
    switchOn();
    LOBA_AC_AgendarSemana.Response response;
    Map<String, Task> bySubject = new Map<String, Task>();
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Data data = makeData();
      LOBA_AC_PlanoSemana.Item call = newTask(1, 'Ligar a Rui', data);
      call.tipo = LOBA_AC_PlanoSemana.TYPE_CALL;
      call.alta = true;
      call.dia = MONDAY.addDays(1);
      LOBA_AC_PlanoSemana.Item message = newTask(2, 'Mensagem a Rui', data);
      message.tipo = LOBA_AC_PlanoSemana.TYPE_MESSAGE;
      LOBA_AC_PlanoSemana.Item other = newTask(3, 'Rever contrato', data);
      other.alta = false;
      response = schedule(
        plan(new List<LOBA_AC_PlanoSemana.Item>{ call, message, other })
      );
      for (Task created : [
        SELECT
          Subject,
          ActivityDate,
          Priority,
          TaskSubtype,
          WhatId,
          WhoId,
          Description,
          LOBA_Plano_Semana__c
        FROM Task
        WHERE LOBA_Plano_Semana__c != NULL
      ]) {
        bySubject.put(created.Subject, created);
      }
    }

    Assert.areEqual(3, response.tarefas, 'Three tasks');
    Assert.areEqual(0, response.visitas, 'No visit');
    Task call = bySubject.get('Ligar a Rui');
    Assert.areEqual('High', call.Priority, 'Priority High only with alta');
    Assert.areEqual('Call', call.TaskSubtype, 'R25: a call');
    Assert.areEqual(
      MONDAY.addDays(1),
      call.ActivityDate,
      'Due the day of the item'
    );
    Assert.areEqual(
      'Normal',
      bySubject.get('Mensagem a Rui').Priority,
      'No alta: Normal'
    );
    Assert.areEqual(
      'Task',
      bySubject.get('Mensagem a Rui').TaskSubtype,
      'A message is not a call'
    );
    Assert.areEqual(
      'Task',
      bySubject.get('Rever contrato').TaskSubtype,
      'A task is not a call'
    );
    Assert.areEqual(
      'Normal',
      bySubject.get('Rever contrato').Priority,
      'alta false'
    );
    Assert.areEqual(
      LOBA_AC_PlanoSemana.isoWeek(MONDAY),
      call.LOBA_Plano_Semana__c,
      'Tagged'
    );
    Assert.isTrue(
      call.Description.contains(
        LOBA_AC_PlanoSemanaTexto.weekLabel(
          plan(new List<LOBA_AC_PlanoSemana.Item>())
        )
      ),
      'Footer'
    );
  }

  @IsTest
  static void shouldWriteALeadInWhoIdOnly_ForAVisitAndATask() {
    switchOn();
    Event visit;
    Task call;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Lead prospect = new Lead(LastName = 'Prospeto', Company = 'Empresa P');
      insert prospect;
      Data data = makeData();
      LOBA_AC_PlanoSemana.Item meeting = newVisit(
        1,
        'Visita ao prospeto',
        '10:00',
        data
      );
      meeting.whoId = prospect.Id;
      LOBA_AC_PlanoSemana.Item chase = newTask(2, 'Ligar ao prospeto', data);
      chase.tipo = LOBA_AC_PlanoSemana.TYPE_CALL;
      chase.whoId = prospect.Id;
      LOBA_AC_AgendarSemana.Response response = schedule(
        plan(new List<LOBA_AC_PlanoSemana.Item>{ meeting, chase })
      );
      Assert.isTrue(
        response.sucesso,
        'Scheduled: ' + response.erro + ' ' + response.mensagem
      );
      Assert.areEqual(1, response.visitas, 'The visit was created');
      Assert.areEqual(1, response.tarefas, 'The task was created');
      visit = [
        SELECT WhoId, WhatId
        FROM Event
        WHERE LOBA_Plano_Semana__c != NULL
      ];
      call = [
        SELECT WhoId, WhatId
        FROM Task
        WHERE LOBA_Plano_Semana__c != NULL
      ];
      Assert.areEqual(prospect.Id, visit.WhoId, 'The lead is the who');
      Assert.areEqual(prospect.Id, call.WhoId, 'The lead is the who');
    }

    Assert.isNull(visit.WhatId, 'A lead has no WhatId on the event');
    Assert.isNull(call.WhatId, 'A lead has no WhatId on the task');
  }

  @IsTest
  static void shouldNeverNameEventTypeOrTaskType_AndLeaveThemEmpty() {
    switchOn();
    String body = [
      SELECT Body
      FROM ApexClass
      WHERE Name = 'LOBA_AC_AgendarSemana'
    ]
    .Body;
    Assert.isFalse(
      Pattern.compile('(?<![A-Za-z])Type\\s*=|\\b(Event|Task)\\.Type\\b')
        .matcher(body)
        .find(),
      'R26: the code never writes Type'
    );
    Id eventId;
    Id taskId;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Data data = makeData();
      schedule(
        plan(
          new List<LOBA_AC_PlanoSemana.Item>{
            newVisit(1, 'Visita', '10:00', data),
            newTask(2, 'Rever', data)
          }
        )
      );
      eventId = [SELECT Id FROM Event WHERE LOBA_Plano_Semana__c != NULL].Id;
      taskId = [SELECT Id FROM Task WHERE LOBA_Plano_Semana__c != NULL].Id;
    }

    // The field is not in every org (that is why the code never names it): where it exists it stays empty.
    List<SObject> typed;
    try {
      typed = Database.query('SELECT Type FROM Event WHERE Id = :eventId');
      typed.addAll(Database.query('SELECT Type FROM Task WHERE Id = :taskId'));
    } catch (QueryException e) {
      typed = new List<SObject>(); // Not readable in this org: nothing to compare.
    }
    for (SObject record : typed) {
      Assert.isNull(record.get('Type'), 'The type is left empty');
    }
  }

  // ─── R23: repeats and the past ───────────────────────────────────────

  @IsTest
  static void shouldNotCreateTwice_WhenTheRepSaysOkAgain() {
    switchOn();
    LOBA_AC_AgendarSemana.Response again;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Data data = makeData();
      LOBA_AC_PlanoSemana thePlan = plan(
        new List<LOBA_AC_PlanoSemana.Item>{
          newVisit(1, 'Visita · A', '10:00', data),
          newTask(2, 'Rever A', data),
          newTask(3, 'Rever B', null)
        }
      );
      schedule(thePlan);

      again = schedule(thePlan);

      Assert.areEqual(
        1,
        [SELECT COUNT() FROM Event WHERE LOBA_Plano_Semana__c != NULL],
        'Still one visit'
      );
      Assert.areEqual(
        2,
        [SELECT COUNT() FROM Task WHERE LOBA_Plano_Semana__c != NULL],
        'Still two tasks'
      );
    }

    Assert.isTrue(again.sucesso, 'Not an error: ' + again.erro);
    Assert.areEqual(0, again.visitas + again.tarefas, 'Nothing new');
    Assert.areEqual('', again.itens, 'Nothing created: no list');
    Assert.isTrue(
      again.mensagem.contains(
        String.format(
          System.Label.LOBA_AC_Agendar_Repetidos,
          new List<String>{ '3' }
        )
      ),
      again.mensagem
    );
    Assert.isTrue(
      again.mensagem.startsWith(
        String.format(
          System.Label.LOBA_AC_Agendar_NadaNovo,
          new List<String>{
            LOBA_AC_PlanoSemanaTexto.weekLabel(
              plan(new List<LOBA_AC_PlanoSemana.Item>())
            )
          }
        )
      ),
      again.mensagem
    );
    Assert.isFalse(
      again.mensagem.contains(System.Label.LOBA_AC_Agendar_Desfazer.left(10)),
      'Nothing to undo'
    );
  }

  @IsTest
  static void shouldKeyARepeatBySubjectLinkedRecordAndDay() {
    switchOn();
    LOBA_AC_AgendarSemana.Response second;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Data data = makeData();
      LOBA_AC_PlanoSemana.Item first = newTask(1, 'Rever', data);
      schedule(plan(new List<LOBA_AC_PlanoSemana.Item>{ first }));
      LOBA_AC_PlanoSemana.Item otherDay = newTask(1, 'Rever', data);
      otherDay.dia = MONDAY.addDays(2);
      LOBA_AC_PlanoSemana.Item otherSubject = newTask(
        2,
        'Rever outra coisa',
        data
      );
      LOBA_AC_PlanoSemana.Item otherRecord = newTask(3, 'Rever', null);

      second = schedule(
        plan(
          new List<LOBA_AC_PlanoSemana.Item>{
            first,
            otherDay,
            otherSubject,
            otherRecord
          }
        )
      );
    }

    Assert.areEqual(
      3,
      second.tarefas,
      'Only the same subject, record and day is a repeat'
    );
    Assert.isTrue(
      second.mensagem.contains(System.Label.LOBA_AC_Agendar_Repetido),
      second.mensagem
    );
  }

  @IsTest
  static void shouldSkipItemsInThePast_AndCountThem() {
    switchOn();
    LOBA_AC_AgendarSemana.Response response;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Data data = makeData();
      LOBA_AC_PlanoSemana.Item late = newTask(1, 'Atrasada', data);
      late.dia = TODAY.addDays(-1);
      LOBA_AC_PlanoSemana.Item gone = newVisit(
        2,
        'Visita passada',
        '10:00',
        data
      );
      gone.dia = TODAY.addDays(-1);
      LOBA_AC_PlanoSemana.Item ahead = newTask(3, 'Futura', data);
      response = schedule(
        plan(new List<LOBA_AC_PlanoSemana.Item>{ late, gone, ahead })
      );
      Assert.areEqual(
        0,
        [SELECT COUNT() FROM Event],
        'The past visit is not created'
      );
      Assert.areEqual(
        1,
        [SELECT COUNT() FROM Task WHERE LOBA_Plano_Semana__c != NULL],
        'The past task is not created'
      );
    }

    Assert.isTrue(response.sucesso, response.erro);
    Assert.areEqual(1, response.tarefas, 'Only the one ahead');
    Assert.isTrue(
      response.mensagem.contains(
        String.format(
          System.Label.LOBA_AC_Agendar_Passados,
          new List<String>{ '2' }
        )
      ),
      response.mensagem
    );
  }

  @IsTest
  static void shouldSkipAVisitOfTodayWhoseHourHasPassed() {
    switchOn();
    LOBA_AC_AgendarSemana.Response response;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Data data = makeData();
      // 00:00 today has passed whatever the clock says (but the first second of the day).
      LOBA_AC_PlanoSemana.Item early = newVisit(
        1,
        'Visita cedo',
        '00:00',
        data
      );
      early.dia = LOBA_AC_DataHora.localDay(Datetime.now());
      response = schedule(
        plan(
          new List<LOBA_AC_PlanoSemana.Item>{
            early,
            newTask(2, 'Futura', data)
          }
        )
      );
      Assert.areEqual(
        0,
        [SELECT COUNT() FROM Event],
        'A visit today at an hour that has passed is not created'
      );
    }

    Assert.isTrue(response.sucesso, response.erro);
    Assert.areEqual(0, response.visitas, 'Counted as past, not created');
    Assert.isTrue(
      response.mensagem.contains(System.Label.LOBA_AC_Agendar_Passado),
      response.mensagem
    );
  }

  @IsTest
  static void shouldCreateNothing_ForAUserWithoutAccessToThePlanFields() {
    switchOn();
    // A user without the package's permission set cannot write the field that tags the plan: user mode refuses.
    User plain = LOBA_AC_TestData.createUser('Standard User', null);
    Boolean refused = false;
    System.runAs(plain) {
      try {
        schedule(
          plan(new List<LOBA_AC_PlanoSemana.Item>{ newTask(1, 'Futura', null) })
        );
      } catch (QueryException e) {
        refused = true; // user mode: the plan's field is not readable for him
      }
      Assert.areEqual(
        0,
        [SELECT COUNT() FROM Task WHERE Subject = 'Futura'],
        'Nothing is created without access'
      );
    }

    Assert.isTrue(
      refused,
      'The read of the plan field is refused, not made as the system'
    );
  }

  @IsTest
  static void shouldCountOnePastItemInTheSingular() {
    switchOn();
    LOBA_AC_AgendarSemana.Response response;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      LOBA_AC_PlanoSemana.Item late = newTask(1, 'Atrasada', null);
      late.dia = TODAY.addDays(-2);
      response = schedule(
        plan(
          new List<LOBA_AC_PlanoSemana.Item>{ late, newTask(2, 'Futura', null) }
        )
      );
    }

    Assert.isTrue(
      response.mensagem.contains(System.Label.LOBA_AC_Agendar_Passado),
      response.mensagem
    );
  }

  @IsTest
  static void shouldFailAVisitWithoutAUsableHour_AndCreateTheRest() {
    switchOn();
    LOBA_AC_AgendarSemana.Response response;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      LOBA_AC_PlanoSemana.Item noHour = newVisit(
        1,
        'Visita sem hora',
        null,
        null
      );
      response = schedule(
        plan(
          new List<LOBA_AC_PlanoSemana.Item>{
            noHour,
            newTask(2, 'Rever', null)
          }
        )
      );
    }

    Assert.isTrue(response.sucesso, response.erro);
    Assert.areEqual(1, response.tarefas, 'The task is created');
    Assert.areEqual(0, response.visitas, 'The visit is not');
    Assert.isTrue(
      response.mensagem.contains(
        String.format(
          System.Label.LOBA_AC_Agendar_Falhou,
          new List<String>{
            String.format(
              System.Label.LOBA_AC_Agendar_SemHora,
              new List<String>{ 'Visita sem hora' }
            )
          }
        )
      ),
      response.mensagem
    );
  }

  // ─── R28: one insert, a failure goes back to its item ────────────────

  @IsTest
  static void shouldGiveAFailedRecordBackToItsItem_WhileTheOthersAreCreated() {
    switchOn();
    LOBA_AC_AgendarSemana.Response response;
    List<LOBA_AC_EstadoSemanaRegras.Item> listed;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Data data = makeData();
      LOBA_AC_PlanoSemana.Item broken = newTask(2, 'Tarefa que falha', null);
      // A lead cannot be the «related to» of a task, and no WhoId lets the code drop it.
      broken.whatId = LOBA_AC_PlanoTestApoio.fakeId(Lead.SObjectType);
      response = schedule(
        plan(
          new List<LOBA_AC_PlanoSemana.Item>{
            newTask(1, 'Boa 1', data),
            broken,
            newTask(3, 'Boa 3', data)
          }
        )
      );
      listed = (List<LOBA_AC_EstadoSemanaRegras.Item>) JSON.deserialize(
        response.itens,
        List<LOBA_AC_EstadoSemanaRegras.Item>.class
      );
    }

    Assert.isTrue(response.sucesso, 'The others went in: ' + response.erro);
    Assert.areEqual(2, response.tarefas, 'Two created');
    Assert.areEqual(2, listed.size(), 'Two listed');
    Assert.areEqual(1, listed[0].numero, 'Plan number 1');
    Assert.areEqual(
      3,
      listed[1].numero,
      'Plan number 3: the failed item leaves a gap'
    );
    Assert.isTrue(
      response.mensagem.contains('Tarefa que falha: '),
      'The failure names its item: ' + response.mensagem
    );
    Assert.isTrue(
      response.mensagem.endsWith(
        String.format(
          System.Label.LOBA_AC_Agendar_Desfazer,
          new List<String>{ LOBA_AC_ApagarRegras.dayMonth(MONDAY) }
        )
      ),
      'How to undo, by the plan Monday: ' + response.mensagem
    );
  }

  @IsTest
  static void shouldAnswerAnErrorWithTheFirstFailure_WhenNothingCouldBeCreated() {
    switchOn();
    LOBA_AC_AgendarSemana.Response response;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      LOBA_AC_PlanoSemana.Item broken = newTask(1, 'Falha 1', null);
      broken.whatId = LOBA_AC_PlanoTestApoio.fakeId(Lead.SObjectType);
      LOBA_AC_PlanoSemana.Item brokenToo = newTask(2, 'Falha 2', null);
      brokenToo.whatId = LOBA_AC_PlanoTestApoio.fakeId(Lead.SObjectType);
      response = schedule(
        plan(new List<LOBA_AC_PlanoSemana.Item>{ broken, brokenToo })
      );
    }

    Assert.isFalse(response.sucesso, 'Nothing created');
    Assert.isTrue(
      response.erro.startsWith('Não consegui agendar: Falha 1: '),
      response.erro
    );
    Assert.areEqual('', response.itens, 'No list');
    Assert.areEqual(0, response.tarefas, 'No task');
  }

  @IsTest
  static void shouldCountSeveralFailuresTogether() {
    switchOn();
    LOBA_AC_AgendarSemana.Response response;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      LOBA_AC_PlanoSemana.Item broken = newTask(1, 'Falha 1', null);
      broken.whatId = LOBA_AC_PlanoTestApoio.fakeId(Lead.SObjectType);
      LOBA_AC_PlanoSemana.Item brokenToo = newTask(2, 'Falha 2', null);
      brokenToo.whatId = LOBA_AC_PlanoTestApoio.fakeId(Lead.SObjectType);
      response = schedule(
        plan(
          new List<LOBA_AC_PlanoSemana.Item>{
            broken,
            brokenToo,
            newTask(3, 'Boa', null)
          }
        )
      );
    }

    Assert.isTrue(response.sucesso, response.erro);
    Assert.isTrue(
      response.mensagem.contains(
        String.format(
            System.Label.LOBA_AC_Agendar_Falharam,
            new List<String>{ '2', 'Falha 1: ' }
          )
          .substringBefore('Falha 1: ')
      ),
      response.mensagem
    );
  }

  @IsTest
  static void shouldInsertEveryPlanWithOneStatement_WhenSeveralArrive() {
    switchOn();
    Integer statements;
    List<LOBA_AC_AgendarSemana.Response> responses;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Data data = makeData();
      LOBA_AC_PlanoSemana first = plan(
        new List<LOBA_AC_PlanoSemana.Item>{ newTask(1, 'Primeira', data) }
      );
      LOBA_AC_PlanoSemana second = plan(
        new List<LOBA_AC_PlanoSemana.Item>{
          newTask(1, 'Segunda', data),
          newVisit(2, 'Visita', '11:30', data)
        }
      );
      Integer before = Limits.getDmlStatements();
      responses = LOBA_AC_AgendarSemana.agendar(
        new List<LOBA_AC_AgendarSemana.Request>{
          request(first.toJson()),
          request(second.toJson())
        }
      );
      statements = Limits.getDmlStatements() - before;
    }

    Assert.areEqual(1, statements, 'One insert for all plans');
    Assert.areEqual(1, responses[0].tarefas, 'First plan');
    Assert.areEqual(1, responses[1].tarefas, 'Second plan: its own task');
    Assert.areEqual(1, responses[1].visitas, 'Second plan: its own visit');
  }

  // ─── Section 6.2: the itens, and what works on them ──────────────────

  @IsTest
  static void shouldReturnTheItemsNumberedAsThePlan_WithGapsForSkippedItems() {
    switchOn();
    LOBA_AC_AgendarSemana.Response response;
    Id visitId;
    Id taskId;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Data data = makeData();
      LOBA_AC_PlanoSemana.Item skipped = newTask(3, 'Já passou', data);
      skipped.dia = TODAY.addDays(-1);
      response = schedule(
        plan(
          new List<LOBA_AC_PlanoSemana.Item>{
            newVisit(1, 'Visita · A', '10:00', data),
            newTask(2, 'Rever A', data),
            skipped,
            newTask(4, 'Rever B', data)
          }
        )
      );
      visitId = [SELECT Id FROM Event WHERE LOBA_Plano_Semana__c != NULL].Id;
      taskId = [SELECT Id FROM Task WHERE Subject = 'Rever A'].Id;
    }

    List<LOBA_AC_EstadoSemanaRegras.Item> listed = (List<LOBA_AC_EstadoSemanaRegras.Item>) JSON.deserialize(
      response.itens,
      List<LOBA_AC_EstadoSemanaRegras.Item>.class
    );
    Assert.areEqual(3, listed.size(), 'One element per record created');
    Assert.areEqual(1, listed[0].numero, 'Plan number');
    Assert.areEqual(2, listed[1].numero, 'Plan number');
    Assert.areEqual(4, listed[2].numero, 'The skipped number 3 is a gap');
    Assert.areEqual(
      LOBA_AC_EstadoSemanaRegras.TIPO_REUNIAO,
      listed[0].tipo,
      'A visit is a REUNIAO'
    );
    Assert.areEqual(
      LOBA_AC_EstadoSemanaRegras.TIPO_TAREFA,
      listed[1].tipo,
      'A task is a TAREFA'
    );
    Assert.areEqual(
      LOBA_AC_EstadoSemanaRegras.POR_FAZER,
      listed[0].estado,
      'POR_FAZER'
    );
    Assert.areEqual(visitId, listed[0].recordId, 'The record Id');
    Assert.areEqual(taskId, listed[1].recordId, 'The record Id');
    Assert.areEqual('Visita · A', listed[0].assunto, 'Subject');
    Assert.areEqual('Cliente A', listed[0].cliente, 'The item cliente');
    Assert.areEqual(
      LOBA_AC_DataHora.inZone(MONDAY, Time.newInstance(10, 0, 0, 0)),
      listed[0].quando,
      'When'
    );
    Assert.areEqual(MONDAY, listed[0].dia, 'The day of the event');
    Assert.areEqual(MONDAY, listed[1].dia, 'The day of the task');
  }

  @IsTest
  static void shouldFallBackToTheAccountName_WhenTheItemHasNoLinkedName() {
    switchOn();
    LOBA_AC_AgendarSemana.Response response;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      LOBA_AC_PlanoSemana.Item item = newTask(1, 'Rever', null);
      item.cliente = null;
      item.conta = 'Conta X';
      response = schedule(plan(new List<LOBA_AC_PlanoSemana.Item>{ item }));
    }

    Assert.areEqual(
      'Conta X',
      ((List<LOBA_AC_EstadoSemanaRegras.Item>) JSON.deserialize(
          response.itens,
          List<LOBA_AC_EstadoSemanaRegras.Item>.class
        ))[0]
        .cliente,
      'The account name'
    );
  }

  @IsTest
  static void shouldLetApagarDeleteItem2OfTheList_AndReagendarAcceptTheList() {
    switchOn();
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Data data = makeData();
      LOBA_AC_PlanoSemana.Item skipped = newTask(3, 'Já passou', data);
      skipped.dia = TODAY.addDays(-1);
      LOBA_AC_AgendarSemana.Response response = schedule(
        plan(
          new List<LOBA_AC_PlanoSemana.Item>{
            newVisit(1, 'Visita · A', '10:00', data),
            newTask(2, 'Rever A', data),
            skipped,
            newTask(4, 'Rever B', data)
          }
        )
      );
      Assert.areNotEqual('', response.itens, 'A list to work on');

      LOBA_AC_Reagendar.Request move = new LOBA_AC_Reagendar.Request();
      move.estado = response.itens;
      move.numero = 4;
      move.dia = String.valueOf(MONDAY.addDays(2));
      LOBA_AC_Reagendar.Response moved = LOBA_AC_Reagendar.reagendar(
        new List<LOBA_AC_Reagendar.Request>{ move }
      )[0];
      Assert.isTrue(
        moved.sucesso,
        'Reagendar finds item 4 of the list: ' + moved.erro
      );
      Assert.isNotNull(moved.pedido, 'Reagendar prepared the move');

      LOBA_AC_ApagarAtividade.Request ask = new LOBA_AC_ApagarAtividade.Request();
      ask.itens = response.itens;
      ask.numero = 2;
      LOBA_AC_ApagarAtividade.Response preview = LOBA_AC_ApagarAtividade.apagar(
        new List<LOBA_AC_ApagarAtividade.Request>{ ask }
      )[0];
      Assert.isTrue(preview.sucesso, 'Apagar finds item 2: ' + preview.erro);
      Assert.isTrue(
        preview.resumo.contains('Rever A'),
        'It names the task: ' + preview.resumo
      );
      Assert.areNotEqual('', preview.pedido, 'A token to confirm');
      Assert.areEqual(
        1,
        [SELECT COUNT() FROM Task WHERE Subject = 'Rever A'],
        'Nothing deleted yet'
      );

      LOBA_AC_ApagarAtividade.Request sure = new LOBA_AC_ApagarAtividade.Request();
      sure.confirmar = true;
      sure.pedido = preview.pedido;
      LOBA_AC_ApagarAtividade.Response done = LOBA_AC_ApagarAtividade.apagar(
        new List<LOBA_AC_ApagarAtividade.Request>{ sure }
      )[0];

      Assert.isTrue(done.sucesso, 'Deleted: ' + done.erro);
      Assert.areEqual(
        0,
        [SELECT COUNT() FROM Task WHERE Subject = 'Rever A'],
        'Item 2 is gone'
      );
      Assert.areEqual(
        1,
        [SELECT COUNT() FROM Task WHERE Subject = 'Rever B'],
        'The others stay'
      );
      Assert.areEqual(
        1,
        [SELECT COUNT() FROM Event WHERE LOBA_Plano_Semana__c != NULL],
        'The visit stays'
      );
    }
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private class Data {
    Account account;
    Contact contact;
  }

  /** An account with an address and a contact, owned by the running rep. */
  private static Data makeData() {
    Data data = new Data();
    data.account = new Account(
      Name = 'Cliente A',
      BillingStreet = 'Rua Um, 1',
      BillingPostalCode = '4000-001',
      BillingCity = 'Porto'
    );
    insert data.account;
    data.contact = new Contact(LastName = 'Rui', AccountId = data.account.Id);
    insert data.contact;
    return data;
  }

  private static void switchOn() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.CAPABILITY_PLANNER, 'sim');
  }

  private static LOBA_AC_AgendarSemana.Request request(String json) {
    LOBA_AC_AgendarSemana.Request request = new LOBA_AC_AgendarSemana.Request();
    request.plano = json;
    return request;
  }

  private static LOBA_AC_AgendarSemana.Response schedule(
    LOBA_AC_PlanoSemana thePlan
  ) {
    return LOBA_AC_AgendarSemana.agendar(
      new List<LOBA_AC_AgendarSemana.Request>{ request(thePlan.toJson()) }
    )[0];
  }

  /** A plan made today for next week from these items, numbered as given. */
  private static LOBA_AC_PlanoSemana plan(
    List<LOBA_AC_PlanoSemana.Item> items
  ) {
    LOBA_AC_PlanoSemana thePlan = new LOBA_AC_PlanoSemana();
    thePlan.semana = LOBA_AC_PlanoSemana.isoWeek(MONDAY);
    thePlan.inicio = MONDAY;
    thePlan.fim = MONDAY.addDays(4);
    thePlan.geradoEm = TODAY;
    thePlan.itens = items;
    return thePlan;
  }

  /** A visit on the plan's Monday at an hour; linked to the data when given. */
  private static LOBA_AC_PlanoSemana.Item newVisit(
    Integer position,
    String subject,
    String hour,
    Data data
  ) {
    LOBA_AC_PlanoSemana.Item item = new LOBA_AC_PlanoSemana.Item();
    item.numero = position;
    item.tipo = LOBA_AC_PlanoSemana.TYPE_VISIT;
    item.acao = 'Visita';
    item.dia = MONDAY;
    item.hora = hour;
    item.assunto = subject;
    link(item, data);
    return item;
  }

  /** A task on the plan's Monday; linked to the data when given. */
  private static LOBA_AC_PlanoSemana.Item newTask(
    Integer position,
    String subject,
    Data data
  ) {
    LOBA_AC_PlanoSemana.Item item = new LOBA_AC_PlanoSemana.Item();
    item.numero = position;
    item.tipo = LOBA_AC_PlanoSemana.TYPE_TASK;
    item.acao = 'Tarefa';
    item.dia = MONDAY;
    item.assunto = subject;
    link(item, data);
    return item;
  }

  private static void link(LOBA_AC_PlanoSemana.Item item, Data data) {
    if (data != null) {
      item.whatId = data.account.Id;
      item.whoId = data.contact.Id;
      item.contaId = data.account.Id;
      item.conta = 'Cliente A';
      item.cliente = 'Cliente A';
    }
  }
}
