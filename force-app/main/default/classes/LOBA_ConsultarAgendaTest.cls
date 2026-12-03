/**
 * Tests for the agent action «LOBA Tarefas e reuniões marcadas» (LOBA_ConsultarAgenda), as the rep of LOBA_ApagarDados
 * (two tasks due in two days, one with no date, two meetings tomorrow at 10:00 and 15:00, one task and one meeting
 * of the client Hotel Sol): everything open, one day, one client, nothing found, a day not understood, never someone
 * else's record, and the number of the list taken by the delete that follows.
 */
@IsTest
private class LOBA_ConsultarAgendaTest {
  private static final String OTHERS = 'Tarefa de outra pessoa';

  @TestSetup
  static void setup() {
    LOBA_ApagarDados.setup();
    // The running user's own task: never in the rep's list.
    insert new Task(
      Subject = OTHERS,
      ActivityDate = LOBA_ApagarDados.today().addDays(1)
    );
  }

  private static LOBA_ConsultarAgenda.Response consult(
    String tipo,
    String dia,
    String palavras
  ) {
    LOBA_ConsultarAgenda.Request request = new LOBA_ConsultarAgenda.Request();
    request.tipo = tipo;
    request.dia = dia;
    request.palavras = palavras;
    return LOBA_ConsultarAgenda.consultar(
      new List<LOBA_ConsultarAgenda.Request>{ request }
    )[0];
  }

  private static List<LOBA_EstadoSemanaRegras.Item> items(String lista) {
    return (List<LOBA_EstadoSemanaRegras.Item>) JSON.deserialize(
      lista,
      List<LOBA_EstadoSemanaRegras.Item>.class
    );
  }

  @IsTest
  static void shouldListEverythingOpenNumbered_WhenNothingIsSaid() {
    LOBA_ConsultarAgenda.Response response;
    System.runAs(LOBA_ApagarDados.rep()) {
      response = consult(null, null, null);
    }

    Assert.isTrue(response.sucesso, response.erro);
    Assert.isTrue(
      response.resumo.startsWith('Tarefas e reuniões por fazer (5):'),
      response.resumo
    );
    for (
      String subject : new List<String>{
        LOBA_ApagarDados.CALL_SUN,
        LOBA_ApagarDados.CALL_SEA,
        LOBA_ApagarDados.CATALOGUE,
        LOBA_ApagarDados.VISIT,
        LOBA_ApagarDados.INTERNAL
      }
    ) {
      Assert.isTrue(response.resumo.contains('«' + subject + '»'), subject);
    }
    Assert.isFalse(response.resumo.contains(OTHERS), 'Only his records');
    Assert.isFalse(response.resumo.contains('apagar'), 'A list, not a delete');
    List<LOBA_EstadoSemanaRegras.Item> listed = items(response.lista);
    Assert.areEqual(5, listed.size());
    Assert.areEqual(1, listed[0].numero);
    Assert.isTrue(response.resumo.contains('\n1. '), response.resumo);
  }

  @IsTest
  static void shouldListOneDay_AndOneClient() {
    LOBA_ConsultarAgenda.Response tomorrow;
    LOBA_ConsultarAgenda.Response client;
    System.runAs(LOBA_ApagarDados.rep()) {
      tomorrow = consult(null, 'amanhã', null);
      client = consult(null, null, LOBA_ApagarDados.CLIENT);
    }

    Assert.isTrue(
      tomorrow.resumo.startsWith('Tarefas e reuniões por fazer (2):'),
      tomorrow.resumo
    );
    Assert.isTrue(tomorrow.resumo.contains(LOBA_ApagarDados.VISIT));
    Assert.isTrue(tomorrow.resumo.contains(LOBA_ApagarDados.INTERNAL));
    Assert.isTrue(
      client.resumo.startsWith('Tarefas e reuniões por fazer (2):'),
      client.resumo
    );
    Assert.isTrue(client.resumo.contains(LOBA_ApagarDados.CALL_SUN));
    Assert.isTrue(client.resumo.contains(LOBA_ApagarDados.VISIT));
    Assert.isFalse(client.resumo.contains(LOBA_ApagarDados.CALL_SEA));
  }

  @IsTest
  static void shouldListTheTasksOfADay_FromTheWordsAlone() {
    LOBA_ConsultarAgenda.Response response;
    System.runAs(LOBA_ApagarDados.rep()) {
      response = consult(
        null,
        null,
        'tarefas de ' +
        LOBA_DataHora.weekdayName(LOBA_ApagarDados.today().addDays(2))
      );
    }

    Assert.isTrue(response.sucesso, response.erro);
    Assert.isTrue(
      response.resumo.startsWith('Tarefas e reuniões por fazer (2):'),
      'The two tasks of that day, no meeting: ' + response.resumo
    );
    Assert.isTrue(response.resumo.contains(LOBA_ApagarDados.CALL_SUN));
    Assert.isTrue(response.resumo.contains(LOBA_ApagarDados.CALL_SEA));
  }

  @IsTest
  static void shouldSayWhenNothingIsFound_OrTheDayIsNotUnderstood() {
    LOBA_ConsultarAgenda.Response none;
    LOBA_ConsultarAgenda.Response wrong;
    System.runAs(LOBA_ApagarDados.rep()) {
      none = consult(null, null, 'xpto');
      wrong = consult(null, 'dia de São Nunca', null);
    }

    Assert.isTrue(none.sucesso);
    Assert.areEqual(LOBA_ApagarTextos.AGENDA_NONE, none.resumo);
    Assert.areEqual('', none.lista);
    Assert.isFalse(wrong.sucesso);
    Assert.areEqual(LOBA_ApagarTextos.NOT_UNDERSTOOD, wrong.erro);
  }

  @IsTest
  static void shouldLetTheDeleteThatFollowsTakeTheNumber() {
    LOBA_ApagarAtividade.Response chosen;
    System.runAs(LOBA_ApagarDados.rep()) {
      LOBA_ConsultarAgenda.Response listed = consult(null, null, null);
      Integer visitNumber;
      for (LOBA_EstadoSemanaRegras.Item item : items(listed.lista)) {
        if (item.assunto == LOBA_ApagarDados.VISIT) {
          visitNumber = item.numero;
        }
      }
      chosen = LOBA_ApagarDados.pick(listed.lista, visitNumber);
    }

    Assert.isTrue(chosen.sucesso, chosen.erro);
    Assert.isTrue(
      chosen.resumo.startsWith(
        'Vou apagar a reunião «' + LOBA_ApagarDados.VISIT + '»'
      ),
      chosen.resumo
    );
  }

  @IsTest
  static void shouldAnswerAtMostFiveRequests() {
    List<LOBA_ConsultarAgenda.Request> requests = new List<LOBA_ConsultarAgenda.Request>();
    for (Integer i = 0; i < 6; i++) {
      requests.add(new LOBA_ConsultarAgenda.Request());
    }
    List<LOBA_ConsultarAgenda.Response> responses;
    System.runAs(LOBA_ApagarDados.rep()) {
      responses = LOBA_ConsultarAgenda.consultar(requests);
    }

    Assert.areEqual(6, responses.size());
    Assert.isTrue(responses[4].sucesso);
    Assert.areEqual(LOBA_ApagarTextos.TOO_MANY, responses[5].erro);
  }

  @IsTest
  static void shouldShowTenAndCountTheRest() {
    LOBA_ConsultarAgenda.Response response;
    System.runAs(LOBA_ApagarDados.rep()) {
      List<Task> more = new List<Task>();
      for (Integer i = 0; i < 12; i++) {
        more.add(
          LOBA_ApagarDados.task(
            'Seguimento ' + i,
            LOBA_ApagarDados.today().addDays(3 + i),
            null,
            null
          )
        );
      }
      insert more;
      response = consult(null, null, null);
    }

    Assert.isTrue(
      response.resumo.startsWith('Tarefas e reuniões por fazer (17):'),
      'The count is everything found: ' + response.resumo
    );
    Assert.isTrue(response.resumo.contains('\n10. '), response.resumo);
    Assert.isFalse(response.resumo.contains('\n11. '), 'At most 10 lines');
    Assert.isTrue(
      response.resumo.endsWith(
        String.format(LOBA_ApagarTextos.AGENDA_MORE, new List<String>{ '7' })
      ),
      response.resumo
    );
    Assert.areEqual(10, items(response.lista).size());
  }
}
