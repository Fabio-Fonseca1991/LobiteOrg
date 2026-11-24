/**
 * Agent action "LOBA Registar resultado" (Passo 6): the rep's answer about a meeting of the week status («Estiveste na
 * visita à Cervejaria Ramiro?»), saved in its Resultado (LOBA_Resultado__c): Realizada or Não realizada. The agent's
 * question is the summary and the rep's answer the confirmation, so it saves at once; the agent only offers this tool
 * in a turn after the status. Never overwrites a Resultado the rep set himself, and refuses a meeting that hasn't
 * ended. User mode.
 *
 * @example
 * Item 1 of the status, «sim, estive» → Realizada; «não fui» → Não realizada, and reagendar true
 */
public with sharing class LOBA_AC_RegistarResultado {
  private static final String HELD = 'Realizada';
  private static final String NOT_HELD = 'Nao realizada';
  private static final Map<String, String> RESULT_LABEL = new Map<String, String>{
    'Realizada' => 'realizada',
    'Nao realizada' => 'não realizada',
    'Reagendada' => 'reagendada'
  };
  private static final Set<String> NO_WORDS = new Set<String>{
    'nao',
    'faltei',
    'falhei',
    'cancelada',
    'cancelei',
    'adiada'
  };
  private static final Set<String> YES_WORDS = new Set<String>{
    'sim',
    'estive',
    'fui',
    'realizada',
    'aconteceu',
    'correu',
    'feita'
  };

  /**
   * Which meeting and what the rep said.
   */
  public class Request {
    @InvocableVariable(
      label='Estado'
      description='Os itens numerados do último estado da semana'
    )
    public String estado;
    @InvocableVariable(
      label='Número'
      description='O número da reunião no estado da semana'
    )
    public Integer numero;
    @InvocableVariable(
      label='Resultado'
      description='A resposta do comercial nas palavras dele (sim, estive, não fui, faltei)'
    )
    public String resultado;
  }

  /**
   * What was saved.
   */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(
      label='Resumo'
      description='O que foi marcado, para mostrar ao comercial'
    )
    public String resumo;
    @InvocableVariable(
      label='Reagendar'
      description='Verdadeiro quando a reunião não se realizou: o agente oferece reagendá-la'
    )
    public Boolean reagendar;
    @InvocableVariable(
      label='Próxima'
      description='A próxima reunião por confirmar do estado da semana («2. Visita · Hotel · terça 20/10 às 10:00»), para perguntar por ela; vazia quando não há'
    )
    public String proxima;
  }

  /**
   * Saves the rep's answers.
   * @param requests One answer each
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA AC Registar resultado'
    description='Regista se uma reunião do estado da semana se realizou ou não, com a resposta do comercial.'
    category='LOBA'
  )
  public static List<Response> registar(List<Request> requests) {
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      responses.add(registarUma(request));
    }
    return responses;
  }

  private static Response registarUma(Request request) {
    Response response = new Response();
    response.sucesso = false;
    response.reagendar = false;
    List<LOBA_AC_EstadoSemanaRegras.Item> items = itemsOf(request.estado);
    LOBA_AC_EstadoSemanaRegras.Item item = numbered(items, request.numero);
    if (item == null || item.tipo != LOBA_AC_EstadoSemanaRegras.TIPO_REUNIAO) {
      response.erro =
        'Não há a reunião do item ' +
        request.numero +
        ': diz o número de uma reunião do estado da semana.';
      return response;
    }
    String result = resultOf(request.resultado);
    if (result == null) {
      response.erro =
        'Diz se a reunião «' +
        item.assunto +
        '» se realizou (sim) ou não (não).';
      return response;
    }
    List<Event> records = [
      SELECT Id, Subject, EndDateTime, LOBA_Resultado__c
      FROM Event
      WHERE Id = :item.recordId
      WITH USER_MODE
      LIMIT 1
    ];
    if (records.isEmpty()) {
      response.erro = 'Já não encontro a reunião «' + item.assunto + '».';
      return response;
    }
    Event record = records[0];
    if (String.isNotBlank(record.LOBA_Resultado__c)) {
      response.erro =
        'A reunião «' +
        record.Subject +
        '» já está marcada como ' +
        RESULT_LABEL.get(record.LOBA_Resultado__c) +
        '.';
      return response;
    }
    if (record.EndDateTime != null && record.EndDateTime > Datetime.now()) {
      response.erro = 'A reunião «' + record.Subject + '» ainda não acabou.';
      return response;
    }
    record.LOBA_Resultado__c = result;
    Database.SaveResult saved = Database.update(
      record,
      false,
      AccessLevel.USER_MODE
    );
    if (!saved.isSuccess()) {
      response.erro =
        'Não foi possível marcar a reunião: ' +
        saved.getErrors()[0].getMessage();
      return response;
    }
    response.sucesso = true;
    response.reagendar = result == NOT_HELD;
    response.proxima = nextToConfirm(items, item.numero);
    response.resumo =
      'Marquei a reunião «' +
      record.Subject +
      '» como ' +
      RESULT_LABEL.get(result) +
      '.';
    return response;
  }

  private static List<LOBA_AC_EstadoSemanaRegras.Item> itemsOf(String estado) {
    if (String.isBlank(estado)) {
      return new List<LOBA_AC_EstadoSemanaRegras.Item>();
    }
    try {
      return (List<LOBA_AC_EstadoSemanaRegras.Item>) JSON.deserialize(
        estado,
        List<LOBA_AC_EstadoSemanaRegras.Item>.class
      );
    } catch (JSONException e) {
      return new List<LOBA_AC_EstadoSemanaRegras.Item>();
    }
  }

  private static LOBA_AC_EstadoSemanaRegras.Item numbered(
    List<LOBA_AC_EstadoSemanaRegras.Item> items,
    Integer numero
  ) {
    for (LOBA_AC_EstadoSemanaRegras.Item item : items) {
      if (numero != null && item.numero == numero) {
        return item;
      }
    }
    return null;
  }

  /** The next meeting to confirm after the one answered ("2. Visita · Hotel · terça 20/10 às 10:00"), or null. */
  private static String nextToConfirm(
    List<LOBA_AC_EstadoSemanaRegras.Item> items,
    Integer answered
  ) {
    for (LOBA_AC_EstadoSemanaRegras.Item item : items) {
      if (
        item.tipo == LOBA_AC_EstadoSemanaRegras.TIPO_REUNIAO &&
        item.estado == LOBA_AC_EstadoSemanaRegras.POR_CONFIRMAR &&
        item.numero > answered
      ) {
        return item.numero + '. ' + LOBA_AC_EstadoSemana.describe(item);
      }
    }
    return null;
  }

  /** Realizada or Não realizada from the rep's words; a "não" anywhere wins; null when unclear. */
  @TestVisible
  private static String resultOf(String words) {
    List<String> said = LOBA_AC_Pesquisa.plain(words)
      .replaceAll('[^a-z ]', ' ')
      .normalizeSpace()
      .split(' ');
    Set<String> wordSet = new Set<String>(said);
    for (String word : NO_WORDS) {
      if (wordSet.contains(word)) {
        return NOT_HELD;
      }
    }
    for (String word : YES_WORDS) {
      if (wordSet.contains(word)) {
        return HELD;
      }
    }
    return null;
  }
}
