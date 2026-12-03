/**
 * Tests for the agent action «LOBA Apagar tarefa ou reunião», part 2: what it refuses, when preparing and again when
 * confirming (not the rep's, done, ended, email, protected subject, invitees), and the switch that turns it off.
 */
@IsTest
private class LOBA_ApagarRecusasTest {
  @TestSetup
  static void setup() {
    LOBA_ApagarDados.setup();
  }

  // ─── Refusals ────────────────────────────────────────────────────────

  @IsTest
  static void shouldRefuseTheRecordOfAnotherPerson_WhenTheNumberPointsAtIt() {
    // Owned by the admin running the test, on an account the rep owns, so the rep can read it.
    Account shared = [
      SELECT Id
      FROM Account
      WHERE Name = :LOBA_ApagarDados.CLIENT
    ];
    Task foreign = new Task(
      Subject = 'Do administrador',
      WhatId = shared.Id,
      OwnerId = UserInfo.getUserId()
    );
    insert foreign;
    LOBA_ApagarAtividade.Response response;
    System.runAs(LOBA_ApagarDados.rep()) {
      response = LOBA_ApagarDados.pick(
        LOBA_ApagarDados.listOf(foreign.Id, 'TAREFA', foreign.Subject, 1),
        1
      );
    }

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_ApagarTextos.REFUSE_NOT_YOURS, response.erro);
    Assert.areEqual(1, [SELECT COUNT() FROM Task WHERE Id = :foreign.Id]);
  }

  @IsTest
  static void shouldRefuseATaskThatIsDone_WhenPreparingAndConfirming() {
    LOBA_ApagarAtividade.Response prepared;
    LOBA_ApagarAtividade.Response confirmed;
    Task done;
    System.runAs(LOBA_ApagarDados.rep()) {
      done = LOBA_ApagarDados.task(
        'Já feita',
        LOBA_ApagarDados.today(),
        null,
        null
      );
      done.Status = 'Completed';
      insert done;
      prepared = LOBA_ApagarDados.pick(
        LOBA_ApagarDados.listOf(done.Id, 'TAREFA', done.Subject, 1),
        1
      );
      confirmed = LOBA_ApagarDados.confirm(
        LOBA_ApagarDados.forgedToken(done.Id, null, 'tarefa')
      );
    }

    String expected = String.format(
      LOBA_ApagarTextos.REFUSE_DONE,
      new List<String>{ 'Já feita' }
    );
    Assert.areEqual(expected, prepared.erro);
    Assert.areEqual(expected, confirmed.erro);
    Assert.areEqual(1, [SELECT COUNT() FROM Task WHERE Id = :done.Id]);
  }

  @IsTest
  static void shouldRefuseAMeetingThatHasEnded_WhenPreparingAndConfirming() {
    LOBA_ApagarAtividade.Response prepared;
    LOBA_ApagarAtividade.Response confirmed;
    Event past;
    System.runAs(LOBA_ApagarDados.rep()) {
      past = LOBA_ApagarDados.meeting(
        'Já passou',
        LOBA_ApagarDados.today().addDays(-2),
        9,
        null
      );
      insert past;
      prepared = LOBA_ApagarDados.pick(
        LOBA_ApagarDados.listOf(past.Id, 'REUNIAO', past.Subject, 1),
        1
      );
      confirmed = LOBA_ApagarDados.confirm(
        LOBA_ApagarDados.forgedToken(past.Id, null, 'reuniao')
      );
    }

    String expected = String.format(
      LOBA_ApagarTextos.REFUSE_ENDED,
      new List<String>{ 'Já passou' }
    );
    Assert.areEqual(expected, prepared.erro);
    Assert.areEqual(expected, confirmed.erro);
    Assert.areEqual('', confirmed.pedido);
    Assert.areEqual(1, [SELECT COUNT() FROM Event WHERE Id = :past.Id]);
  }

  @IsTest
  static void shouldRefuseAnEmailTask_WhenItsSubtypeIsEmail() {
    LOBA_ApagarAtividade.Response response;
    System.runAs(LOBA_ApagarDados.rep()) {
      Task email = LOBA_ApagarDados.task('Email: proposta', null, null, null);
      email.TaskSubtype = 'Email';
      insert email;
      response = LOBA_ApagarDados.pick(
        LOBA_ApagarDados.listOf(email.Id, 'TAREFA', email.Subject, 1),
        1
      );
    }

    Assert.areEqual(
      String.format(
        LOBA_ApagarTextos.REFUSE_EMAIL,
        new List<String>{ 'Email: proposta' }
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldRefuseAProtectedSubject_WithoutCaseOrAccents() {
    LOBA_ApagarAtividade.Response response;
    System.runAs(LOBA_ApagarDados.rep()) {
      LOBA_Config.setText(
        LOBA_ApagarRegras.KEY_PROTECTED_SUBJECTS,
        'outro assunto; ENVIAR CATALOGO'
      );
      response = LOBA_ApagarDados.ask('tarefa', null, null, 'catalogo');
    }

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      'Não apago «' +
        LOBA_ApagarDados.CATALOGUE +
        '» aqui: é gerido por outro processo; muda-o no registo de onde veio.',
      response.erro
    );
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldRefuseWhenConfirming_WhenTheSubjectBecameProtectedAfterTheSummary() {
    LOBA_ApagarAtividade.Response prepared;
    LOBA_ApagarAtividade.Response confirmed;
    System.runAs(LOBA_ApagarDados.rep()) {
      prepared = LOBA_ApagarDados.ask('tarefa', null, null, 'catalogo');
      LOBA_Config.setText(
        LOBA_ApagarRegras.KEY_PROTECTED_SUBJECTS,
        LOBA_ApagarDados.CATALOGUE
      );
      confirmed = LOBA_ApagarDados.confirm(prepared.pedido);
    }

    Assert.isTrue(prepared.sucesso, prepared.erro);
    Assert.isFalse(confirmed.sucesso);
    Assert.isTrue(confirmed.erro.startsWith('Não apago «'), confirmed.erro);
    Assert.areEqual(
      1,
      [SELECT COUNT() FROM Task WHERE Subject = :LOBA_ApagarDados.CATALOGUE]
    );
  }

  @IsTest
  static void shouldRefuseAMeetingWithInvitees_UnlessTheSwitchIsOn() {
    User guest = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    LOBA_ApagarAtividade.Response refused;
    LOBA_ApagarAtividade.Response allowed;
    System.runAs(LOBA_ApagarDados.rep()) {
      Event group1 = LOBA_ApagarDados.meeting(
        'Com convidado',
        LOBA_ApagarDados.today().addDays(1),
        17,
        null
      );
      insert group1;
      insert new EventRelation(EventId = group1.Id, RelationId = guest.Id);
      String items = LOBA_ApagarDados.listOf(
        group1.Id,
        'REUNIAO',
        group1.Subject,
        1
      );
      refused = LOBA_ApagarDados.pick(items, 1);
      LOBA_Config.setText(LOBA_ApagarRegras.KEY_MEETING_WITH_GUESTS, 'sim');
      allowed = LOBA_ApagarDados.pick(items, 1);
    }

    Assert.areEqual(
      String.format(
        LOBA_ApagarTextos.REFUSE_GUESTS,
        new List<String>{ 'Com convidado' }
      ),
      refused.erro
    );
    Assert.isTrue(allowed.sucesso, allowed.erro);
  }

  @IsTest
  static void shouldDoNothing_WhenTheSwitchIsOff() {
    LOBA_ApagarAtividade.Response response;
    LOBA_ApagarAtividade.Response confirmed;
    System.runAs(LOBA_ApagarDados.rep()) {
      String token = LOBA_ApagarDados.ask('tarefa', null, null, 'catalogo')
        .pedido;
      LOBA_Config.setSwitch(LOBA_Capacidades.DELETE_ACTIVITY, false);
      response = LOBA_ApagarDados.ask('tarefa', null, null, 'catalogo');
      confirmed = LOBA_ApagarDados.confirm(token);
    }

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_ApagarTextos.SWITCHED_OFF, response.erro);
    Assert.areEqual(LOBA_ApagarTextos.SWITCHED_OFF, confirmed.erro);
    Assert.areEqual(
      1,
      [SELECT COUNT() FROM Task WHERE Subject = :LOBA_ApagarDados.CATALOGUE]
    );
  }

  @IsTest
  static void shouldRefuseAProtectedSubject_WhenTheListedWordIsOnlyPartOfIt() {
    LOBA_ApagarAtividade.Response response;
    System.runAs(LOBA_ApagarDados.rep()) {
      LOBA_Config.setText(
        LOBA_ApagarRegras.KEY_PROTECTED_SUBJECTS,
        'Contrato;CATALOGO'
      );
      response = LOBA_ApagarDados.ask('tarefa', null, null, 'enviar');
    }

    Assert.isFalse(response.sucesso);
    Assert.areEqual('', response.pedido);
    Assert.isTrue(response.erro.startsWith('Não apago «'), response.erro);
  }

  @IsTest
  static void shouldSearchByWords_WhenNumeroIsZero() {
    LOBA_ApagarAtividade.Response response;
    System.runAs(LOBA_ApagarDados.rep()) {
      LOBA_ApagarAtividade.Request request = LOBA_ApagarDados.request(
        'tarefa',
        null,
        null,
        'catalogo'
      );
      request.numero = 0;
      response = LOBA_ApagarAtividade.apagar(
        new List<LOBA_ApagarAtividade.Request>{ request }
      )[0];
    }

    Assert.isTrue(response.sucesso, response.erro);
    Assert.isTrue(response.resumo.contains(LOBA_ApagarDados.CATALOGUE));
    Assert.areNotEqual('', response.pedido);
  }

  @IsTest
  static void shouldLeaveOutRefusedMatches_WhenOneCanStillBeDeleted() {
    LOBA_ApagarAtividade.Response response;
    System.runAs(LOBA_ApagarDados.rep()) {
      LOBA_Config.setText(
        LOBA_ApagarRegras.KEY_PROTECTED_SUBJECTS,
        LOBA_ApagarDados.CALL_SEA
      );
      response = LOBA_ApagarDados.ask('tarefa', null, null, 'ligar');
    }

    Assert.isTrue(response.sucesso, response.erro);
    Assert.areNotEqual('', response.pedido);
    Assert.isTrue(response.resumo.contains(LOBA_ApagarDados.CALL_SUN));
  }

  @IsTest
  static void shouldSayWhyAtOnce_WhenEveryMatchIsRefused() {
    LOBA_ApagarAtividade.Response response;
    System.runAs(LOBA_ApagarDados.rep()) {
      LOBA_Config.setText(
        LOBA_ApagarRegras.KEY_PROTECTED_SUBJECTS,
        'Ligar ao Hotel'
      );
      response = LOBA_ApagarDados.ask('tarefa', null, null, 'ligar');
    }

    Assert.isFalse(response.sucesso);
    Assert.areEqual('', response.pedido);
    Assert.isTrue(
      response.erro.startsWith(
        LOBA_ApagarTextos.REFUSE_PROTECTED.substringBefore('{0}')
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldAnswerOnlyTheFirstRequests_WhenTheCallHasTooMany() {
    List<LOBA_ApagarAtividade.Response> responses;
    System.runAs(LOBA_ApagarDados.rep()) {
      List<LOBA_ApagarAtividade.Request> requests = new List<LOBA_ApagarAtividade.Request>();
      for (Integer i = 0; i < 6; i++) {
        requests.add(
          LOBA_ApagarDados.request('tarefa', null, null, 'catalogo')
        );
      }
      responses = LOBA_ApagarAtividade.apagar(requests);
    }

    Assert.areEqual(6, responses.size());
    Assert.isTrue(responses[4].sucesso, responses[4].erro);
    Assert.isFalse(responses[5].sucesso);
    Assert.areEqual(LOBA_ApagarTextos.TOO_MANY, responses[5].erro);
  }

  // ─── Many candidates, all-day meetings ───────────────────────────────

  @IsTest
  static void shouldNotQueryOncePerCandidate_WhenManyTasksMatch() {
    LOBA_ApagarAtividade.Response response;
    Integer queries;
    System.runAs(LOBA_ApagarDados.rep()) {
      List<Task> many = new List<Task>();
      for (Integer i = 0; i < 40; i++) {
        many.add(
          LOBA_ApagarDados.task(
            'Lote ' + i,
            LOBA_ApagarDados.today().addDays(3),
            null,
            null
          )
        );
      }
      insert many;
      Test.startTest();
      response = LOBA_ApagarDados.ask('tarefa', null, null, 'lote');
      queries = Limits.getQueries();
      Test.stopTest();
    }

    Assert.isTrue(response.sucesso, response.erro);
    Assert.isTrue(String.isNotBlank(response.lista));
    Assert.isTrue(
      queries < 10,
      'One query per candidate would be 40 or more: ' + queries
    );
  }

  @IsTest
  static void shouldDeleteAnAllDayMeetingOfToday_AndCallItAllDay() {
    LOBA_ApagarAtividade.Response prepared;
    LOBA_ApagarAtividade.Response confirmed;
    Event fair;
    System.runAs(LOBA_ApagarDados.rep()) {
      fair = allDay('Feira do setor', LOBA_ApagarDados.today());
      insert fair;
      prepared = LOBA_ApagarDados.ask('reunião', 'hoje', null, 'feira');
      confirmed = LOBA_ApagarDados.confirm(prepared.pedido);
    }

    Assert.isTrue(prepared.sucesso, prepared.erro);
    Assert.isTrue(
      prepared.resumo.contains(
        String.format(
          LOBA_ApagarTextos.WHEN_ALL_DAY,
          new List<String>{
            LOBA_DataHora.weekdayName(LOBA_ApagarDados.today()) +
            ' ' +
            LOBA_ApagarRegras.dayMonth(LOBA_ApagarDados.today())
          }
        )
      ),
      prepared.resumo
    );
    Assert.isFalse(prepared.resumo.contains('00:00'), prepared.resumo);
    Assert.isTrue(confirmed.sucesso, confirmed.erro);
    Assert.areEqual(0, [SELECT COUNT() FROM Event WHERE Id = :fair.Id]);
  }

  @IsTest
  static void shouldNotOfferAnAllDayMeetingOfYesterday() {
    LOBA_ApagarAtividade.Response byWords;
    LOBA_ApagarAtividade.Response byNumber;
    Event fair;
    System.runAs(LOBA_ApagarDados.rep()) {
      fair = allDay('Feira passada', LOBA_ApagarDados.today().addDays(-1));
      insert fair;
      byWords = LOBA_ApagarDados.ask('reunião', null, null, 'feira passada');
      byNumber = LOBA_ApagarDados.pick(
        LOBA_ApagarDados.listOf(fair.Id, 'REUNIAO', fair.Subject, 1),
        1
      );
    }

    Assert.areEqual(LOBA_ApagarTextos.NOTHING_FOUND, byWords.erro);
    Assert.areEqual(
      String.format(
        LOBA_ApagarTextos.REFUSE_ENDED,
        new List<String>{ 'Feira passada' }
      ),
      byNumber.erro
    );
    Assert.areEqual(1, [SELECT COUNT() FROM Event WHERE Id = :fair.Id]);
  }

  private static Event allDay(String subject, Date day) {
    return new Event(
      Subject = subject,
      IsAllDayEvent = true,
      ActivityDate = day,
      DurationInMinutes = 1440
    );
  }
}
