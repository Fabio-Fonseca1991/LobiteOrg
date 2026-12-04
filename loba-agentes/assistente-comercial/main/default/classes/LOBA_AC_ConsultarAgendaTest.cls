/**
 * Tests for the agent action «LOBA AC Tarefas e reuniões marcadas» (LOBA_AC_ConsultarAgenda), as the rep of
 * LOBA_AC_ApagarDados (two tasks due in two days, one with no date, two meetings tomorrow at 10:00 and 15:00, one task
 * and one meeting of the client Hotel Sol): everything open, one day, one client, the words alone, nothing found, a
 * day not understood, never someone else's record, and the number of the list taken by the delete that follows.
 */
@IsTest
private class LOBA_AC_ConsultarAgendaTest {
  private static final String OTHERS = 'Tarefa de outra pessoa';

  @TestSetup
  static void setup() {
    LOBA_AC_ApagarDados.setup();
    // The running user's own task: never in the rep's list.
    insert LOBA_AC_ApagarDados.task(
      OTHERS,
      LOBA_AC_ApagarDados.today().addDays(1),
      null,
      null
    );
  }

  private static LOBA_AC_ConsultarAgenda.Response consult(
    String tipo,
    String dia,
    String palavras
  ) {
    LOBA_AC_ConsultarAgenda.Request request = new LOBA_AC_ConsultarAgenda.Request();
    request.tipo = tipo;
    request.dia = dia;
    request.palavras = palavras;
    return LOBA_AC_ConsultarAgenda.consultar(
      new List<LOBA_AC_ConsultarAgenda.Request>{ request }
    )[0];
  }

  private static String header(Integer count) {
    return String.format(
      System.Label.LOBA_AC_Agenda_Cabecalho,
      new List<String>{ String.valueOf(count) }
    );
  }

  private static List<LOBA_AC_EstadoSemanaRegras.Item> items(String lista) {
    return (List<LOBA_AC_EstadoSemanaRegras.Item>) JSON.deserialize(
      lista,
      List<LOBA_AC_EstadoSemanaRegras.Item>.class
    );
  }

  @IsTest
  static void shouldListEverythingOpenNumbered_WhenNothingIsSaid() {
    LOBA_AC_ConsultarAgenda.Response response;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      response = consult(null, null, null);
    }

    Assert.isTrue(response.sucesso, response.erro);
    List<String> lines = response.resumo.split('\n');
    Assert.areEqual(header(5), lines[0]);
    Assert.areEqual(6, lines.size(), response.resumo);
    for (
      String subject : new List<String>{
        LOBA_AC_ApagarDados.CALL_SUN,
        LOBA_AC_ApagarDados.CALL_SEA,
        LOBA_AC_ApagarDados.CATALOGUE,
        LOBA_AC_ApagarDados.VISIT,
        LOBA_AC_ApagarDados.INTERNAL
      }
    ) {
      Assert.isTrue(response.resumo.contains('«' + subject + '»'), subject);
    }
    Assert.isFalse(response.resumo.contains(OTHERS), 'Only his records');
    List<LOBA_AC_EstadoSemanaRegras.Item> listed = items(response.lista);
    Assert.areEqual(5, listed.size());
    Assert.areEqual(1, listed[0].numero);
    Assert.isTrue(lines[1].startsWith('1. '), lines[1]);
  }

  @IsTest
  static void shouldListOneDay_AndOneClient() {
    LOBA_AC_ConsultarAgenda.Response tomorrow;
    LOBA_AC_ConsultarAgenda.Response client;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      tomorrow = consult(null, 'amanhã', null);
      client = consult(null, null, LOBA_AC_ApagarDados.CLIENT);
    }

    Assert.isTrue(tomorrow.resumo.startsWith(header(2)), tomorrow.resumo);
    Assert.isTrue(tomorrow.resumo.contains(LOBA_AC_ApagarDados.VISIT));
    Assert.isTrue(tomorrow.resumo.contains(LOBA_AC_ApagarDados.INTERNAL));
    Assert.isTrue(client.resumo.startsWith(header(2)), client.resumo);
    Assert.isTrue(client.resumo.contains(LOBA_AC_ApagarDados.CALL_SUN));
    Assert.isTrue(client.resumo.contains(LOBA_AC_ApagarDados.VISIT));
    Assert.isFalse(client.resumo.contains(LOBA_AC_ApagarDados.CALL_SEA));
  }

  @IsTest
  static void shouldListTheTasksOfADay_FromTheWordsAlone() {
    LOBA_AC_ConsultarAgenda.Response response;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      response = consult(
        null,
        null,
        'tarefas de ' +
        LOBA_AC_DataHora.weekdayName(LOBA_AC_ApagarDados.today().addDays(2))
      );
    }

    Assert.isTrue(response.sucesso, response.erro);
    Assert.isTrue(
      response.resumo.startsWith(header(2)),
      'The two tasks of that day, no meeting: ' + response.resumo
    );
    Assert.isTrue(response.resumo.contains(LOBA_AC_ApagarDados.CALL_SUN));
    Assert.isTrue(response.resumo.contains(LOBA_AC_ApagarDados.CALL_SEA));
  }

  @IsTest
  static void shouldListTheTaskAndTheMeetingOfADeal_ByTheNameOfItsAccount() {
    LOBA_AC_ConsultarAgenda.Response response;
    LOBA_AC_ConsultarAgenda.Response other;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      LOBA_AC_ApagarDados.onDeal(
        'Pousada Aurora',
        'Projeto cozinha 2027',
        'Rever orcamento',
        'Reuniao de obra'
      );
      response = consult(null, null, 'pousada aurora');
      other = consult(null, null, 'pousada aurora hotel');
    }

    Assert.isTrue(response.sucesso, response.erro);
    Assert.isTrue(response.resumo.startsWith(header(2)), response.resumo);
    Assert.isTrue(response.resumo.contains('Rever orcamento'), response.resumo);
    Assert.isTrue(response.resumo.contains('Reuniao de obra'), response.resumo);
    Assert.isFalse(
      response.resumo.contains(LOBA_AC_ApagarDados.CALL_SUN),
      'A record of another account is not found by this account name'
    );
    Assert.areEqual(
      System.Label.LOBA_AC_Agenda_Nenhuma,
      other.resumo,
      'All the words must be found: no record holds both names'
    );
  }

  @IsTest
  static void shouldSayWhenNothingIsFound_OrTheDayIsNotUnderstood() {
    LOBA_AC_ConsultarAgenda.Response none;
    LOBA_AC_ConsultarAgenda.Response wrong;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      none = consult(null, null, 'xpto');
      wrong = consult(null, 'dia de São Nunca', null);
    }

    Assert.isTrue(none.sucesso);
    Assert.areEqual(System.Label.LOBA_AC_Agenda_Nenhuma, none.resumo);
    Assert.areEqual('', none.lista);
    Assert.isFalse(wrong.sucesso);
    Assert.areEqual(System.Label.LOBA_AC_Apagar_NaoPercebi, wrong.erro);
  }

  @IsTest
  static void shouldLetTheDeleteThatFollowsTakeTheNumber() {
    LOBA_AC_ApagarAtividade.Response chosen;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      LOBA_AC_ConsultarAgenda.Response listed = consult(null, null, null);
      Integer visitNumber;
      for (LOBA_AC_EstadoSemanaRegras.Item item : items(listed.lista)) {
        if (item.assunto == LOBA_AC_ApagarDados.VISIT) {
          visitNumber = item.numero;
        }
      }
      chosen = LOBA_AC_ApagarDados.pick(listed.lista, visitNumber);
    }

    Assert.isTrue(chosen.sucesso, chosen.erro);
    Assert.areNotEqual('', chosen.pedido);
    Assert.isTrue(
      chosen.resumo.contains('«' + LOBA_AC_ApagarDados.VISIT + '»'),
      chosen.resumo
    );
  }

  @IsTest
  static void shouldShowTenAndCountTheRest() {
    LOBA_AC_ConsultarAgenda.Response response;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      List<Task> more = new List<Task>();
      for (Integer i = 0; i < 12; i++) {
        more.add(
          LOBA_AC_ApagarDados.task(
            'Seguimento ' + i,
            LOBA_AC_ApagarDados.today().addDays(3 + i),
            null,
            null
          )
        );
      }
      insert more;
      response = consult(null, null, null);
    }

    List<String> lines = response.resumo.split('\n');
    Assert.areEqual(header(17), lines[0], 'The count is everything found');
    Assert.isTrue(response.resumo.contains('\n10. '), response.resumo);
    Assert.isFalse(response.resumo.contains('\n11. '), 'At most 10 lines');
    Assert.areEqual(
      String.format(System.Label.LOBA_AC_Agenda_Mais, new List<String>{ '7' }),
      lines[lines.size() - 1]
    );
    Assert.areEqual(10, items(response.lista).size());
  }

  @IsTest
  static void shouldAnswerAtMostFiveRequests() {
    List<LOBA_AC_ConsultarAgenda.Request> requests = new List<LOBA_AC_ConsultarAgenda.Request>();
    for (Integer i = 0; i < 6; i++) {
      requests.add(new LOBA_AC_ConsultarAgenda.Request());
    }
    List<LOBA_AC_ConsultarAgenda.Response> responses;
    System.runAs(LOBA_AC_ApagarDados.rep()) {
      responses = LOBA_AC_ConsultarAgenda.consultar(requests);
    }

    Assert.areEqual(6, responses.size());
    Assert.isTrue(responses[4].sucesso);
    Assert.areEqual(
      System.Label.LOBA_AC_Apagar_PedidosDemais,
      responses[5].erro
    );
  }
}
