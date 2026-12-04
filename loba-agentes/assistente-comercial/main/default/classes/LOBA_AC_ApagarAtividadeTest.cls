/**
 * Tests for the agent action «LOBA AC Apagar tarefa ou reunião», part 1: the summary comes first and nothing is deleted
 * without the token; the record is found by the number of the last list or by the rep's words; confirming deletes it
 * (task and meeting) unless the token is not for this user, this action or this state. Everything runs as a rep who owns
 * the records (LOBA_AC_ApagarDados), because the action reads and deletes in user mode. The refusals are in
 * LOBA_AC_ApagarRecusasTest, and those that need a record Salesforce will not build in a test (an invitee's own copy,
 * a recurring series) in LOBA_AC_ApagarRegrasTest, on records built in memory: in a scratch org adding an invitee
 * creates the group event but no copy for him.
 */
@IsTest
private class LOBA_AC_ApagarAtividadeTest {
  @TestSetup
  static void setup() {
    LOBA_AC_ApagarDados.setup();
  }

  // ─── Preparing: finding the record ───────────────────────────────────

  @IsTest
  static void shouldPrepareATaskWithTheSummaryAndTheToken_WhenOneMatches() {
    LOBA_AC_ApagarAtividade.Response response;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      response = LOBA_AC_ApagarDados.ask('tarefa', null, null, 'catalogo');
    }

    Assert.isTrue(response.sucesso, response.erro);
    Assert.areNotEqual('', response.pedido);
    Assert.areEqual(
      'Vou apagar a tarefa «' +
        LOBA_AC_ApagarDados.CATALOGUE +
        '» (sem data). Fica 15 dias na Reciclagem. Confirmas? Responde só «sim».',
      response.resumo
    );
    LOBA_AC_ApagarDados.assertNoNulls(response);
    Assert.areEqual(
      1,
      [SELECT COUNT() FROM Task WHERE Subject = :LOBA_AC_ApagarDados.CATALOGUE],
      'Nothing deleted yet'
    );
  }

  @IsTest
  static void shouldPrepareTheTaskOfADeal_WhenTheWordsAreTheNameOfItsAccount() {
    LOBA_AC_ApagarAtividade.Response response;
    LOBA_AC_ApagarAtividade.Response meeting;
    LOBA_AC_ApagarAtividade.Response otherAccount;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      LOBA_AC_ApagarDados.onDeal(
        'Pousada Aurora',
        'Projeto cozinha 2027',
        'Rever orcamento',
        'Reuniao de obra'
      );
      response = LOBA_AC_ApagarDados.ask('tarefa', null, null, 'pousada aurora');
      meeting = LOBA_AC_ApagarDados.ask('reuniao', null, null, 'pousada aurora');
      otherAccount = LOBA_AC_ApagarDados.ask(null, null, null, 'pousada hotel');
    }

    Assert.isTrue(response.sucesso, response.erro);
    Assert.areNotEqual('', response.pedido, 'One match: ready to confirm');
    Assert.isTrue(response.resumo.contains('«Rever orcamento»'), response.resumo);
    Assert.isTrue(meeting.sucesso, meeting.erro);
    Assert.areNotEqual('', meeting.pedido);
    Assert.isTrue(meeting.resumo.contains('«Reuniao de obra»'), meeting.resumo);
    Assert.areEqual(
      '',
      otherAccount.pedido,
      'Nothing holds both account names: nothing to delete'
    );
  }

  @IsTest
  static void shouldDescribeAMeetingWithItsDayHourAndClient_WhenTheDayAndHourAreGiven() {
    LOBA_AC_ApagarAtividade.Response response;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      response = LOBA_AC_ApagarDados.ask(null, 'amanhã', '10h', null);
    }

    Assert.isTrue(response.sucesso, response.erro);
    Date tomorrow = LOBA_AC_ApagarDados.today().addDays(1);
    Assert.areEqual(
      'Vou apagar a reunião «' +
        LOBA_AC_ApagarDados.VISIT +
        '» (' +
        LOBA_AC_DataHora.weekdayName(tomorrow) +
        ' ' +
        LOBA_AC_ApagarRegras.dayMonth(tomorrow) +
        ' às 10:00, cliente ' +
        LOBA_AC_ApagarDados.CLIENT +
        '). Fica 15 dias na Reciclagem. Confirmas? Responde só «sim».',
      response.resumo
    );
  }

  @IsTest
  static void shouldSayThePlanWeekInTheRepsWords_WhenTheTaskIsFromThePlan() {
    LOBA_AC_ApagarAtividade.Response response;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      response = LOBA_AC_ApagarDados.ask('tarefa', null, null, 'ligar sol');
    }

    Assert.isTrue(response.sucesso, response.erro);
    Date monday = LOBA_AC_PlanoSemana.mondayOf(
      LOBA_AC_ApagarDados.today().addDays(1)
    );
    Assert.isTrue(
      response.resumo.contains(
        ', do plano da semana de ' + LOBA_AC_ApagarRegras.dayMonth(monday) + ')'
      ),
      response.resumo
    );
    Assert.isFalse(response.resumo.contains('-W'), 'Never the ISO week');
    Assert.isTrue(
      response.resumo.contains(
        'para ' +
        LOBA_AC_DataHora.weekdayName(LOBA_AC_ApagarDados.today().addDays(2))
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldAskWhichOne_WhenSeveralMatchAndTakeTheNumberFromTheReturnedList() {
    LOBA_AC_ApagarAtividade.Response question;
    LOBA_AC_ApagarAtividade.Response chosen;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      question = LOBA_AC_ApagarDados.ask(null, null, null, 'hotel');
      List<LOBA_AC_EstadoSemanaRegras.Item> items = (List<LOBA_AC_EstadoSemanaRegras.Item>) JSON.deserialize(
        question.lista,
        List<LOBA_AC_EstadoSemanaRegras.Item>.class
      );
      Integer visitNumber;
      for (LOBA_AC_EstadoSemanaRegras.Item item : items) {
        if (item.assunto == LOBA_AC_ApagarDados.VISIT) {
          visitNumber = item.numero;
        }
      }
      chosen = LOBA_AC_ApagarDados.pick(question.lista, visitNumber);
    }

    Assert.isTrue(question.sucesso);
    Assert.areEqual('', question.pedido, 'No token until he has chosen');
    Assert.isTrue(
      question.resumo.startsWith('Encontrei 3 tarefas e reuniões'),
      question.resumo
    );
    Assert.isTrue(
      question.resumo.contains('«' + LOBA_AC_ApagarDados.CALL_SEA + '»')
    );
    Assert.isTrue(
      question.resumo.contains('reunião «' + LOBA_AC_ApagarDados.VISIT + '»')
    );
    Assert.isTrue(chosen.sucesso, chosen.erro);
    Assert.areNotEqual('', chosen.pedido);
    Assert.isTrue(
      chosen.resumo.contains('«' + LOBA_AC_ApagarDados.VISIT + '»'),
      chosen.resumo
    );
    Assert.areEqual(
      question.lista,
      chosen.lista,
      'The list stays when a record was picked'
    );
  }

  @IsTest
  static void shouldCutTheQuestionAtTenAndSayHowMany_WhenMoreMatch() {
    LOBA_AC_ApagarAtividade.Response response;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      List<Task> more = new List<Task>();
      for (Integer i = 0; i < 12; i++) {
        more.add(
          LOBA_AC_ApagarDados.task(
            'Lote ' + i,
            LOBA_AC_ApagarDados.today().addDays(3),
            null,
            null
          )
        );
      }
      insert more;
      response = LOBA_AC_ApagarDados.ask(null, null, null, 'lote');
    }

    Assert.isTrue(response.sucesso, response.erro);
    Assert.isTrue(response.resumo.startsWith('Encontrei 12 tarefas'));
    Assert.isTrue(
      response.resumo.endsWith(
        'Mostro só as 10 primeiras: diz mais um dia, uma hora ou uma palavra para afinar.'
      ),
      response.resumo
    );
    Assert.areEqual(
      10,
      ((List<Object>) JSON.deserializeUntyped(response.lista)).size()
    );
  }

  @IsTest
  static void shouldTakeTheRecordOfTheNumber_WhenItIsInTheList() {
    LOBA_AC_ApagarAtividade.Response response;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      response = LOBA_AC_ApagarDados.pick(
        LOBA_AC_ApagarDados.listOf(
          LOBA_AC_ApagarDados.taskId(LOBA_AC_ApagarDados.CATALOGUE),
          'TAREFA',
          LOBA_AC_ApagarDados.CATALOGUE,
          4
        ),
        4
      );
    }

    Assert.isTrue(response.sucesso, response.erro);
    Assert.isTrue(
      response.resumo.contains('«' + LOBA_AC_ApagarDados.CATALOGUE + '»')
    );
  }

  @IsTest
  static void shouldSayThereIsNoSuchItem_WhenTheNumberIsNotInTheList() {
    LOBA_AC_ApagarAtividade.Response inList;
    LOBA_AC_ApagarAtividade.Response noList;
    LOBA_AC_ApagarAtividade.Response broken;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      inList = LOBA_AC_ApagarDados.pick(
        LOBA_AC_ApagarDados.listOf(
          LOBA_AC_ApagarDados.taskId(LOBA_AC_ApagarDados.CATALOGUE),
          'TAREFA',
          LOBA_AC_ApagarDados.CATALOGUE,
          1
        ),
        7
      );
      noList = LOBA_AC_ApagarDados.pick(null, 1);
      broken = LOBA_AC_ApagarDados.pick('isto não é json', 1);
    }

    for (
      LOBA_AC_ApagarAtividade.Response response : new List<LOBA_AC_ApagarAtividade.Response>{
        inList,
        noList,
        broken
      }
    ) {
      Assert.isFalse(response.sucesso);
      Assert.isTrue(response.erro.startsWith('Não há o item '), response.erro);
      Assert.areEqual('', response.pedido);
      LOBA_AC_ApagarDados.assertNoNulls(response);
    }
    Assert.isTrue(inList.erro.contains('item 7'));
  }

  @IsTest
  static void shouldSayItIsGone_WhenTheNumberPointsAtARecordThatNoLongerExists() {
    LOBA_AC_ApagarAtividade.Response response;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      Task gone = LOBA_AC_ApagarDados.task('Já foi', null, null, null);
      insert gone;
      String items = LOBA_AC_ApagarDados.listOf(
        gone.Id,
        'TAREFA',
        gone.Subject,
        1
      );
      delete gone;
      response = LOBA_AC_ApagarDados.pick(items, 1);
    }

    Assert.isFalse(response.sucesso);
    Assert.areEqual(System.Label.LOBA_AC_Apagar_JaNaoExiste, response.erro);
  }

  @IsTest
  static void shouldAskWhatToDelete_WhenNothingIsGiven() {
    LOBA_AC_ApagarAtividade.Response response;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      response = LOBA_AC_ApagarDados.ask(' ', ' ', null, 'a de');
    }

    Assert.isFalse(response.sucesso);
    Assert.areEqual(System.Label.LOBA_AC_Apagar_SemPedido, response.erro);
    LOBA_AC_ApagarDados.assertNoNulls(response);
  }

  @IsTest
  static void shouldSayNothingWasFound_WhenNothingMatches() {
    LOBA_AC_ApagarAtividade.Response none;
    LOBA_AC_ApagarAtividade.Response taskAtAnHour;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      none = LOBA_AC_ApagarDados.ask(null, null, null, 'zzzzzz');
      taskAtAnHour = LOBA_AC_ApagarDados.ask('tarefa', null, '10h', null);
    }

    Assert.areEqual(System.Label.LOBA_AC_Apagar_NadaEncontrado, none.erro);
    Assert.areEqual(
      System.Label.LOBA_AC_Apagar_NadaEncontrado,
      taskAtAnHour.erro,
      'A task has no time'
    );
    Assert.isFalse(none.sucesso);
    LOBA_AC_ApagarDados.assertNoNulls(none);
  }

  @IsTest
  static void shouldSaySoWithoutGuessing_WhenTheDayIsNotUnderstood() {
    LOBA_AC_ApagarAtividade.Response response;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      response = LOBA_AC_ApagarDados.ask(null, 'quando calhar', null, null);
    }

    Assert.areEqual(System.Label.LOBA_AC_Apagar_NaoPercebi, response.erro);
  }

  @IsTest
  static void shouldKeepToTheWindowAroundToday_WhenTheSettingIsSmall() {
    LOBA_AC_ApagarAtividade.Response small;
    LOBA_AC_ApagarAtividade.Response normal;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      insert LOBA_AC_ApagarDados.task(
        'Muito longe',
        LOBA_AC_ApagarDados.today().addDays(20),
        null,
        null
      );
      LOBA_AC_Config.overrides.put(LOBA_AC_Config.DELETE_WINDOW_DAYS, '5');
      small = LOBA_AC_ApagarDados.ask(null, null, null, 'longe');
      LOBA_AC_Config.overrides.put(LOBA_AC_Config.DELETE_WINDOW_DAYS, 'x');
      normal = LOBA_AC_ApagarDados.ask(null, null, null, 'longe');
    }

    Assert.areEqual(System.Label.LOBA_AC_Apagar_NadaEncontrado, small.erro);
    Assert.isTrue(
      normal.sucesso,
      'A bad setting gives the 31 days: ' + normal.erro
    );
  }

  // ─── Confirming ──────────────────────────────────────────────────────

  @IsTest
  static void shouldDeleteTheTask_WhenConfirmedWithTheToken() {
    LOBA_AC_ApagarAtividade.Response confirmed;
    Id taskId = LOBA_AC_ApagarDados.taskId(LOBA_AC_ApagarDados.CATALOGUE);
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      confirmed = LOBA_AC_ApagarDados.confirm(
        LOBA_AC_ApagarDados.ask('tarefa', null, null, 'catalogo').pedido
      );
    }

    Assert.isTrue(confirmed.sucesso, confirmed.erro);
    Assert.areEqual(
      'Apaguei a tarefa «' +
        LOBA_AC_ApagarDados.CATALOGUE +
        '». Fica 15 dias na Reciclagem.',
      confirmed.resumo
    );
    Assert.areEqual('', confirmed.pedido, 'The token is used up');
    LOBA_AC_ApagarDados.assertNoNulls(confirmed);
    Assert.areEqual(0, [SELECT COUNT() FROM Task WHERE Id = :taskId]);
    Assert.isTrue(
      [SELECT IsDeleted FROM Task WHERE Id = :taskId ALL ROWS].IsDeleted,
      'In the Recycle Bin'
    );
  }

  @IsTest
  static void shouldDeleteTheMeeting_WhenConfirmedWithTheToken() {
    LOBA_AC_ApagarAtividade.Response confirmed;
    Id eventId = [
      SELECT Id
      FROM Event
      WHERE Subject = :LOBA_AC_ApagarDados.INTERNAL
    ]
    .Id;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      confirmed = LOBA_AC_ApagarDados.confirm(
        LOBA_AC_ApagarDados.ask(null, 'amanhã', '15h', null).pedido
      );
    }

    Assert.isTrue(confirmed.sucesso, confirmed.erro);
    Assert.isTrue(
      confirmed.resumo.startsWith(
        'Apaguei a reunião «' + LOBA_AC_ApagarDados.INTERNAL + '»'
      )
    );
    Assert.areEqual(0, [SELECT COUNT() FROM Event WHERE Id = :eventId]);
    Assert.isTrue(
      [SELECT IsDeleted FROM Event WHERE Id = :eventId ALL ROWS].IsDeleted
    );
  }

  @IsTest
  static void shouldNotDelete_WhenTheRecordChangedSinceTheSummary() {
    LOBA_AC_ApagarAtividade.Response confirmed;
    Id taskId = LOBA_AC_ApagarDados.taskId(LOBA_AC_ApagarDados.CATALOGUE);
    Datetime stamp = [SELECT SystemModstamp FROM Task WHERE Id = :taskId]
    .SystemModstamp;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      confirmed = LOBA_AC_ApagarDados.confirm(
        LOBA_AC_ApagarDados.forgedToken(taskId, stamp.addMinutes(-5), 'tarefa')
      );
    }

    Assert.isFalse(confirmed.sucesso);
    Assert.areEqual(System.Label.LOBA_AC_Apagar_RecusaMudou, confirmed.erro);
    Assert.areEqual('', confirmed.pedido);
    Assert.areEqual(1, [SELECT COUNT() FROM Task WHERE Id = :taskId]);
  }

  @IsTest
  static void shouldNotDelete_WhenTheTokenIsOfAnotherUserKindOrBroken() {
    Id taskId = LOBA_AC_ApagarDados.taskId(LOBA_AC_ApagarDados.CATALOGUE);
    User other = LOBA_AC_TestData.createUser('Standard User', null);
    Datetime stamp = [SELECT SystemModstamp FROM Task WHERE Id = :taskId]
    .SystemModstamp;
    Map<String, Object> payload = new Map<String, Object>{ 't' => 'tarefa' };
    List<LOBA_AC_ApagarAtividade.Response> responses = new List<LOBA_AC_ApagarAtividade.Response>();
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      responses.add(
        LOBA_AC_ApagarDados.confirm(
          LOBA_PR_Pedido.build(
            LOBA_PR_Pedido.APAGAR,
            taskId,
            stamp,
            other.Id,
            payload,
            null
          )
        )
      );
      responses.add(
        LOBA_AC_ApagarDados.confirm(
          LOBA_PR_Pedido.build(LOBA_PR_Pedido.CRIAR, taskId, stamp, payload)
        )
      );
      responses.add(LOBA_AC_ApagarDados.confirm('isto.não é um pedido'));
      responses.add(LOBA_AC_ApagarDados.confirm(null));
      responses.add(LOBA_AC_ApagarDados.confirm(''));
      responses.add(
        LOBA_AC_ApagarDados.confirm(
          LOBA_AC_ApagarDados.forgedToken(taskId, stamp, 'reuniao')
        )
      );
    }

    List<String> expected = new List<String>{
      System.Label.LOBA_AC_Apagar_PedidoOutraPessoa,
      System.Label.LOBA_AC_Apagar_PedidoOutraCoisa,
      System.Label.LOBA_AC_Apagar_PedidoInvalido,
      System.Label.LOBA_AC_Apagar_PedidoNenhum,
      System.Label.LOBA_AC_Apagar_PedidoNenhum,
      System.Label.LOBA_AC_Apagar_PedidoInvalido
    };
    for (Integer i = 0; i < responses.size(); i++) {
      Assert.isFalse(responses[i].sucesso, 'Case ' + i);
      Assert.areEqual(expected[i], responses[i].erro, 'Case ' + i);
      Assert.areEqual('', responses[i].pedido, 'Case ' + i);
      LOBA_AC_ApagarDados.assertNoNulls(responses[i]);
    }
    Assert.areEqual(1, [SELECT COUNT() FROM Task WHERE Id = :taskId]);
  }

  @IsTest
  static void shouldAnswerEveryRequestInOrder_WhenSeveralAreSent() {
    List<LOBA_AC_ApagarAtividade.Response> responses;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      responses = LOBA_AC_ApagarAtividade.apagar(
        new List<LOBA_AC_ApagarAtividade.Request>{
          LOBA_AC_ApagarDados.request(null, null, null, 'catalogo'),
          LOBA_AC_ApagarDados.request(null, null, null, 'zzzzzz')
        }
      );
    }

    Assert.areEqual(2, responses.size());
    Assert.isTrue(responses[0].sucesso);
    Assert.isFalse(responses[1].sucesso);
  }
}
