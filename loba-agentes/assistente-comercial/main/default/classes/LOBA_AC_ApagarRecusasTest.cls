/**
 * Tests for the agent action «LOBA AC Apagar tarefa ou reunião», part 2: what it refuses, when preparing and again when
 * confirming (not the rep's, done, ended, email, protected subject, invitees), and the switch that turns it off.
 */
@IsTest
private class LOBA_AC_ApagarRecusasTest {
  @TestSetup
  static void setup() {
    LOBA_AC_ApagarDados.setup();
  }

  // ─── Refusals ────────────────────────────────────────────────────────

  @IsTest
  static void shouldRefuseTheRecordOfAnotherPerson_WhenTheNumberPointsAtIt() {
    // Owned by the admin running the test, on an account the rep owns, so the rep can read it.
    Account shared = [
      SELECT Id
      FROM Account
      WHERE Name = :LOBA_AC_ApagarDados.CLIENT
    ];
    Task foreign = (Task) LOBA_AC_TestData.fillRequired(
      new Task(
        Subject = 'Do administrador',
        WhatId = shared.Id,
        OwnerId = UserInfo.getUserId()
      )
    );
    insert foreign;
    LOBA_AC_ApagarAtividade.Response response;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      response = LOBA_AC_ApagarDados.pick(
        LOBA_AC_ApagarDados.listOf(foreign.Id, 'TAREFA', foreign.Subject, 1),
        1
      );
    }

    Assert.isFalse(response.sucesso);
    Assert.areEqual(System.Label.LOBA_AC_Apagar_RecusaNaoTua, response.erro);
    Assert.areEqual(1, [SELECT COUNT() FROM Task WHERE Id = :foreign.Id]);
  }

  @IsTest
  static void shouldRefuseATaskThatIsDone_WhenPreparingAndConfirming() {
    LOBA_AC_ApagarAtividade.Response prepared;
    LOBA_AC_ApagarAtividade.Response confirmed;
    Task done;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      done = LOBA_AC_ApagarDados.task(
        'Já feita',
        LOBA_AC_ApagarDados.today(),
        null,
        null
      );
      done.Status = 'Completed';
      insert done;
      prepared = LOBA_AC_ApagarDados.pick(
        LOBA_AC_ApagarDados.listOf(done.Id, 'TAREFA', done.Subject, 1),
        1
      );
      confirmed = LOBA_AC_ApagarDados.confirm(
        LOBA_AC_ApagarDados.forgedToken(done.Id, null, 'tarefa')
      );
    }

    String expected = String.format(
      System.Label.LOBA_AC_Apagar_RecusaFeita,
      new List<String>{ 'Já feita' }
    );
    Assert.areEqual(expected, prepared.erro);
    Assert.areEqual(expected, confirmed.erro);
    Assert.areEqual(1, [SELECT COUNT() FROM Task WHERE Id = :done.Id]);
  }

  @IsTest
  static void shouldRefuseAMeetingThatHasEnded_WhenPreparingAndConfirming() {
    LOBA_AC_ApagarAtividade.Response prepared;
    LOBA_AC_ApagarAtividade.Response confirmed;
    Event past;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      past = LOBA_AC_ApagarDados.meeting(
        'Já passou',
        LOBA_AC_ApagarDados.today().addDays(-2),
        9,
        null
      );
      insert past;
      prepared = LOBA_AC_ApagarDados.pick(
        LOBA_AC_ApagarDados.listOf(past.Id, 'REUNIAO', past.Subject, 1),
        1
      );
      confirmed = LOBA_AC_ApagarDados.confirm(
        LOBA_AC_ApagarDados.forgedToken(past.Id, null, 'reuniao')
      );
    }

    String expected = String.format(
      System.Label.LOBA_AC_Apagar_RecusaTerminada,
      new List<String>{ 'Já passou' }
    );
    Assert.areEqual(expected, prepared.erro);
    Assert.areEqual(expected, confirmed.erro);
    Assert.areEqual('', confirmed.pedido);
    Assert.areEqual(1, [SELECT COUNT() FROM Event WHERE Id = :past.Id]);
  }

  @IsTest
  static void shouldRefuseAnEmailTask_WhenItsSubtypeIsEmail() {
    LOBA_AC_ApagarAtividade.Response response;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      Task email = LOBA_AC_ApagarDados.task(
        'Email: proposta',
        null,
        null,
        null
      );
      email.TaskSubtype = 'Email';
      insert email;
      response = LOBA_AC_ApagarDados.pick(
        LOBA_AC_ApagarDados.listOf(email.Id, 'TAREFA', email.Subject, 1),
        1
      );
    }

    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Apagar_RecusaEmail,
        new List<String>{ 'Email: proposta' }
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldRefuseAProtectedSubject_WithoutCaseOrAccents() {
    LOBA_AC_ApagarAtividade.Response response;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      LOBA_AC_Config.overrides.put(
        LOBA_AC_Config.DELETE_PROTECTED_SUBJECTS,
        'outro assunto; ENVIAR CATALOGO'
      );
      response = LOBA_AC_ApagarDados.ask('tarefa', null, null, 'catalogo');
    }

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      'Não apago «' +
        LOBA_AC_ApagarDados.CATALOGUE +
        '» aqui: é gerido por outro processo; muda-o no registo de onde veio.',
      response.erro
    );
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldRefuseWhenConfirming_WhenTheSubjectBecameProtectedAfterTheSummary() {
    LOBA_AC_ApagarAtividade.Response prepared;
    LOBA_AC_ApagarAtividade.Response confirmed;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      prepared = LOBA_AC_ApagarDados.ask('tarefa', null, null, 'catalogo');
      LOBA_AC_Config.overrides.put(
        LOBA_AC_Config.DELETE_PROTECTED_SUBJECTS,
        LOBA_AC_ApagarDados.CATALOGUE
      );
      confirmed = LOBA_AC_ApagarDados.confirm(prepared.pedido);
    }

    Assert.isTrue(prepared.sucesso, prepared.erro);
    Assert.isFalse(confirmed.sucesso);
    Assert.isTrue(confirmed.erro.startsWith('Não apago «'), confirmed.erro);
    Assert.areEqual(
      1,
      [SELECT COUNT() FROM Task WHERE Subject = :LOBA_AC_ApagarDados.CATALOGUE]
    );
  }

  @IsTest
  static void shouldRefuseAMeetingWithInvitees_UnlessTheSwitchIsOn() {
    User guest = LOBA_AC_TestData.createUser(
      'Standard User',
      'LOBA_Assistente_Comercial'
    );
    LOBA_AC_ApagarAtividade.Response refused;
    LOBA_AC_ApagarAtividade.Response allowed;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      Event group1 = LOBA_AC_ApagarDados.meeting(
        'Com convidado',
        LOBA_AC_ApagarDados.today().addDays(1),
        17,
        null
      );
      insert group1;
      insert new EventRelation(EventId = group1.Id, RelationId = guest.Id);
      String items = LOBA_AC_ApagarDados.listOf(
        group1.Id,
        'REUNIAO',
        group1.Subject,
        1
      );
      refused = LOBA_AC_ApagarDados.pick(items, 1);
      LOBA_AC_Config.overrides.put(
        LOBA_AC_Config.DELETE_MEETING_WITH_GUESTS,
        'sim'
      );
      allowed = LOBA_AC_ApagarDados.pick(items, 1);
    }

    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Apagar_RecusaConvidados,
        new List<String>{ 'Com convidado' }
      ),
      refused.erro
    );
    Assert.isTrue(allowed.sucesso, allowed.erro);
  }

  @IsTest
  static void shouldDoNothing_WhenTheSwitchIsOff() {
    LOBA_AC_ApagarAtividade.Response response;
    LOBA_AC_ApagarAtividade.Response confirmed;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      String token = LOBA_AC_ApagarDados.ask('tarefa', null, null, 'catalogo')
        .pedido;
      LOBA_AC_Config.overrides.put(
        LOBA_AC_Config.CAPABILITY_DELETE_ACTIVITY,
        'não'
      );
      response = LOBA_AC_ApagarDados.ask('tarefa', null, null, 'catalogo');
      confirmed = LOBA_AC_ApagarDados.confirm(token);
    }

    Assert.isFalse(response.sucesso);
    Assert.areEqual(System.Label.LOBA_AC_Apagar_Desligada, response.erro);
    Assert.areEqual(System.Label.LOBA_AC_Apagar_Desligada, confirmed.erro);
    Assert.areEqual(
      1,
      [SELECT COUNT() FROM Task WHERE Subject = :LOBA_AC_ApagarDados.CATALOGUE]
    );
  }

  @IsTest
  static void shouldRefuseAProtectedSubject_WhenTheListedWordIsOnlyPartOfIt() {
    LOBA_AC_ApagarAtividade.Response response;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      LOBA_AC_Config.overrides.put(
        LOBA_AC_Config.DELETE_PROTECTED_SUBJECTS,
        'Contrato;CATALOGO'
      );
      response = LOBA_AC_ApagarDados.ask('tarefa', null, null, 'enviar');
    }

    Assert.isFalse(response.sucesso);
    Assert.areEqual('', response.pedido);
    Assert.isTrue(response.erro.startsWith('Não apago «'), response.erro);
  }

  @IsTest
  static void shouldSearchByWords_WhenNumeroIsZero() {
    LOBA_AC_ApagarAtividade.Response response;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      LOBA_AC_ApagarAtividade.Request request = LOBA_AC_ApagarDados.request(
        'tarefa',
        null,
        null,
        'catalogo'
      );
      request.numero = 0;
      response = LOBA_AC_ApagarAtividade.apagar(
        new List<LOBA_AC_ApagarAtividade.Request>{ request }
      )[0];
    }

    Assert.isTrue(response.sucesso, response.erro);
    Assert.isTrue(response.resumo.contains(LOBA_AC_ApagarDados.CATALOGUE));
    Assert.areNotEqual('', response.pedido);
  }

  @IsTest
  static void shouldLeaveOutRefusedMatches_WhenOneCanStillBeDeleted() {
    LOBA_AC_ApagarAtividade.Response response;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      LOBA_AC_Config.overrides.put(
        LOBA_AC_Config.DELETE_PROTECTED_SUBJECTS,
        LOBA_AC_ApagarDados.CALL_SEA
      );
      response = LOBA_AC_ApagarDados.ask('tarefa', null, null, 'ligar');
    }

    Assert.isTrue(response.sucesso, response.erro);
    Assert.areNotEqual('', response.pedido);
    Assert.isTrue(response.resumo.contains(LOBA_AC_ApagarDados.CALL_SUN));
  }

  @IsTest
  static void shouldSayWhyAtOnce_WhenEveryMatchIsRefused() {
    LOBA_AC_ApagarAtividade.Response response;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      LOBA_AC_Config.overrides.put(
        LOBA_AC_Config.DELETE_PROTECTED_SUBJECTS,
        'Ligar ao Hotel'
      );
      response = LOBA_AC_ApagarDados.ask('tarefa', null, null, 'ligar');
    }

    Assert.isFalse(response.sucesso);
    Assert.areEqual('', response.pedido);
    Assert.isTrue(
      response.erro.startsWith(
        System.Label.LOBA_AC_Apagar_RecusaProtegida.substringBefore('{0}')
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldAnswerOnlyTheFirstRequests_WhenTheCallHasTooMany() {
    List<LOBA_AC_ApagarAtividade.Response> responses;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      List<LOBA_AC_ApagarAtividade.Request> requests = new List<LOBA_AC_ApagarAtividade.Request>();
      for (Integer i = 0; i < 6; i++) {
        requests.add(
          LOBA_AC_ApagarDados.request('tarefa', null, null, 'catalogo')
        );
      }
      responses = LOBA_AC_ApagarAtividade.apagar(requests);
    }

    Assert.areEqual(6, responses.size());
    Assert.isTrue(responses[4].sucesso, responses[4].erro);
    Assert.isFalse(responses[5].sucesso);
    Assert.areEqual(
      System.Label.LOBA_AC_Apagar_PedidosDemais,
      responses[5].erro
    );
  }

  // ─── Many candidates, all-day meetings ───────────────────────────────

  @IsTest
  static void shouldNotQueryOncePerCandidate_WhenManyTasksMatch() {
    LOBA_AC_ApagarAtividade.Response response;
    Integer queries;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      List<Task> many = new List<Task>();
      for (Integer i = 0; i < 40; i++) {
        many.add(
          LOBA_AC_ApagarDados.task(
            'Lote ' + i,
            LOBA_AC_ApagarDados.today().addDays(3),
            null,
            null
          )
        );
      }
      insert many;
      Test.startTest();
      response = LOBA_AC_ApagarDados.ask('tarefa', null, null, 'lote');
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
    LOBA_AC_ApagarAtividade.Response prepared;
    LOBA_AC_ApagarAtividade.Response confirmed;
    Event fair;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      fair = allDay('Feira do setor', LOBA_AC_ApagarDados.today());
      insert fair;
      prepared = LOBA_AC_ApagarDados.ask('reunião', 'hoje', null, 'feira');
      confirmed = LOBA_AC_ApagarDados.confirm(prepared.pedido);
    }

    Assert.isTrue(prepared.sucesso, prepared.erro);
    Assert.isTrue(
      prepared.resumo.contains(
        String.format(
          System.Label.LOBA_AC_Apagar_QuandoDiaInteiro,
          new List<String>{
            LOBA_AC_DataHora.weekdayName(LOBA_AC_ApagarDados.today()) +
            ' ' +
            LOBA_AC_ApagarRegras.dayMonth(LOBA_AC_ApagarDados.today())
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
    LOBA_AC_ApagarAtividade.Response byWords;
    LOBA_AC_ApagarAtividade.Response byNumber;
    Event fair;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      fair = allDay('Feira passada', LOBA_AC_ApagarDados.today().addDays(-1));
      insert fair;
      byWords = LOBA_AC_ApagarDados.ask('reunião', null, null, 'feira passada');
      byNumber = LOBA_AC_ApagarDados.pick(
        LOBA_AC_ApagarDados.listOf(fair.Id, 'REUNIAO', fair.Subject, 1),
        1
      );
    }

    Assert.areEqual(System.Label.LOBA_AC_Apagar_NadaEncontrado, byWords.erro);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Apagar_RecusaTerminada,
        new List<String>{ 'Feira passada' }
      ),
      byNumber.erro
    );
    Assert.areEqual(1, [SELECT COUNT() FROM Event WHERE Id = :fair.Id]);
  }

  private static Event allDay(String subject, Date day) {
    return (Event) LOBA_AC_TestData.fillRequired(
      new Event(
        Subject = subject,
        IsAllDayEvent = true,
        ActivityDate = day,
        DurationInMinutes = 1440
      )
    );
  }
}
