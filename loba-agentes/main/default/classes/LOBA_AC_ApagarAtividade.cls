/**
 * Agent action «LOBA AC Apagar tarefa ou reunião»: deletes one task or one meeting of the rep, after he said yes. Custom
 * Apex because Salesforce has no standard agent action that deletes a record. In two steps, like LOBA AC Reagendar:
 *
 * Without confirmar it never deletes. It finds the record, from the number of the last numbered list the agent showed
 * (itens, numero) or from his words (tipo, dia, hora, palavras), checks every refusal and returns the summary with a
 * token (pedido). When his words fit several records it returns a numbered question instead (at most 10, soonest
 * first) and the candidates in lista, in the shape of the week status, so the next call can pick a number. With
 * confirmar = true and the token it reads the record again in user mode, checks every refusal again and deletes it
 * (to the Recycle Bin, 15 days), unless it changed since the summary. A failed confirm never deletes and returns no token.
 *
 * What it refuses is in LOBA_AC_ApagarRegras. Reads and the delete run in user mode. The switch
 * Capacidade_Apagar_Atividade turns the whole action off. The agent sends one request at a time: each request is
 * answered in order, and a request costs a handful of queries (no query runs inside a loop over the candidates).
 *
 * @example
 * numero 2 of the list → «Vou apagar a reunião «Visita» (quinta 03/12 às 10:00, cliente Hotel Sol). Fica 15 dias na Reciclagem. Confirmas? Responde só «sim».»
 */
public with sharing class LOBA_AC_ApagarAtividade {
  private static final Integer MAX_CANDIDATES = 10;
  /** Each request costs a handful of queries, so a call answers only this many; the rest are asked to repeat. */
  private static final Integer MAX_REQUESTS = 5;

  /**
   * What to delete (by number or by words), or the token to carry out.
   */
  public class Request {
    @InvocableVariable(
      label='Confirmar'
      description='Falso: só prepara e mostra o resumo, nunca apaga. Verdadeiro: apaga o que o pedido preparado diz, depois de o comercial responder «sim»'
    )
    public Boolean confirmar;
    @InvocableVariable(
      label='Pedido'
      description='O pedido preparado (só com confirmar)'
    )
    public String pedido;
    @InvocableVariable(
      label='Itens'
      description='A última lista numerada que o comercial viu (JSON); serve para o número'
    )
    public String itens;
    @InvocableVariable(
      label='Número'
      description='O número do item da última lista numerada'
    )
    public Integer numero;
    @InvocableVariable(
      label='Tipo'
      description='tarefa ou reunião, nas palavras do comercial (opcional)'
    )
    public String tipo;
    @InvocableVariable(
      label='Dia'
      description='O dia nas palavras do comercial (hoje, quinta, 30/11)'
    )
    public String dia;
    @InvocableVariable(
      label='Hora'
      description='A hora nas palavras do comercial (10h, 15:30); só reuniões têm hora'
    )
    public String hora;
    @InvocableVariable(
      label='Palavras'
      description='Palavras do assunto, do cliente ou do contacto'
    )
    public String palavras;
  }

  /**
   * The summary to confirm, the numbered candidates, or what was done.
   */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso = false;
    @InvocableVariable(label='Erro')
    public String erro = '';
    @InvocableVariable(
      label='Resumo'
      description='O que vai ser apagado (para confirmar), a pergunta com os candidatos numerados, ou o que foi apagado'
    )
    public String resumo = '';
    @InvocableVariable(
      label='Pedido'
      description='O pedido preparado, guardado para a confirmação; vazio quando não há nada para confirmar'
    )
    public String pedido = '';
    @InvocableVariable(
      label='Lista'
      description='Escondido: os candidatos numerados quando são vários, senão a lista recebida sem mudar'
    )
    public String lista = '';
  }

  /**
   * Prepares or carries out the deletes.
   * @param requests One delete each
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA AC Apagar tarefa ou reunião'
    description='Apaga uma tarefa ou reunião do comercial: primeiro mostra o resumo, depois de o comercial responder «sim» apaga.'
    category='LOBA'
  )
  public static List<Response> apagar(List<Request> requests) {
    List<Response> responses = new List<Response>();
    Integer handled = 0;
    for (Request request : requests) {
      Response response = new Response();
      response.lista = request.itens ?? '';
      if (++handled > MAX_REQUESTS) {
        responses.add(
          fail(response, System.Label.LOBA_AC_Apagar_PedidosDemais)
        );
      } else if (
        !LOBA_AC_Config.isOn(LOBA_AC_Config.CAPABILITY_DELETE_ACTIVITY)
      ) {
        responses.add(fail(response, System.Label.LOBA_AC_Apagar_Desligada));
      } else if (request.confirmar == true) {
        responses.add(carryOut(request, response));
      } else {
        responses.add(prepare(request, response));
      }
    }
    return responses;
  }

  // ─── Prepare ─────────────────────────────────────────────────────────

  private static Response prepare(Request request, Response response) {
    Datetime now = Datetime.now();
    Date today = LOBA_AC_DataHora.localDay(now);
    SObject record;
    if (request.numero != null && request.numero > 0) {
      Id listed = idOfItem(request);
      if (listed == null) {
        return fail(
          response,
          String.format(
            System.Label.LOBA_AC_Apagar_ItemInexistente,
            new List<String>{ String.valueOf(request.numero) }
          )
        );
      }
      record = LOBA_AC_CalendarSelector.selectActivity(listed);
    } else {
      LOBA_AC_ApagarRegras.Criteria wanted;
      try {
        wanted = LOBA_AC_ApagarRegras.criteria(
          request.tipo,
          request.dia,
          request.hora,
          request.palavras,
          today
        );
      } catch (TypeException e) {
        return fail(response, System.Label.LOBA_AC_Apagar_NaoPercebi);
      }
      if (!wanted.any()) {
        return fail(response, System.Label.LOBA_AC_Apagar_SemPedido);
      }
      List<SObject> found = candidates(wanted, now, today);
      if (found.isEmpty()) {
        return fail(response, System.Label.LOBA_AC_Apagar_NadaEncontrado);
      }
      // candidates() keeps refused records only when every match is refused: then a list to pick from would only
      // lead to the refusal, so the rep hears it now (live draft, 2026-11-27: three protected meetings were listed).
      String allRefused = LOBA_AC_ApagarRegras.refusal(found[0], now, false);
      if (found.size() > 1 && allRefused != null) {
        return fail(response, allRefused);
      }
      if (found.size() > 1) {
        return choose(found, now, today, response);
      }
      record = LOBA_AC_CalendarSelector.selectActivity(found[0].Id);
    }
    if (record == null) {
      return fail(response, System.Label.LOBA_AC_Apagar_JaNaoExiste);
    }
    String refused = LOBA_AC_ApagarRegras.refusal(record, now);
    if (refused != null) {
      return fail(response, refused);
    }
    response.sucesso = true;
    response.pedido = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.APAGAR,
      record.Id,
      (Datetime) record.get('SystemModstamp'),
      new Map<String, Object>{
        't' => LOBA_AC_ApagarRegras.isTask(record)
          ? LOBA_AC_ApagarRegras.KIND_TASK
          : LOBA_AC_ApagarRegras.KIND_MEETING
      }
    );
    response.resumo = String.format(
      System.Label.LOBA_AC_Apagar_Resumo,
      new List<String>{
        LOBA_AC_ApagarRegras.article(record),
        LOBA_AC_ApagarRegras.subject(record),
        String.join(LOBA_AC_ApagarRegras.details(record), ', ')
      }
    );
    return response;
  }

  /** The rep's open tasks and not-yet-ended meetings around today that fit his words, soonest first. */
  private static List<SObject> candidates(
    LOBA_AC_ApagarRegras.Criteria wanted,
    Datetime now,
    Date today
  ) {
    Integer window = LOBA_AC_Config.getPositiveInteger(
      LOBA_AC_Config.DELETE_WINDOW_DAYS,
      LOBA_AC_Config.DELETE_WINDOW_DEFAULT
    );
    List<Task> tasks = new List<Task>();
    if (wanted.kind != LOBA_AC_ApagarRegras.KIND_MEETING) {
      for (
        Task task : LOBA_AC_CalendarSelector.selectDeletableTasks(
          UserInfo.getUserId(),
          today.addDays(-window),
          today.addDays(window)
        )
      ) {
        if (LOBA_AC_ApagarRegras.matches(task, wanted)) {
          tasks.add(task);
        }
      }
    }
    List<Event> events = new List<Event>();
    if (wanted.kind != LOBA_AC_ApagarRegras.KIND_TASK) {
      for (
        Event meeting : LOBA_AC_CalendarSelector.selectDeletableEvents(
          UserInfo.getUserId(),
          now,
          today,
          LOBA_AC_DataHora.inZone(
            today.addDays(window + 1),
            Time.newInstance(0, 0, 0, 0)
          )
        )
      ) {
        if (LOBA_AC_ApagarRegras.matches(meeting, wanted)) {
          events.add(meeting);
        }
      }
    }
    List<SObject> all = LOBA_AC_ApagarRegras.byMoment(tasks, events);
    List<SObject> allowed = new List<SObject>();
    for (SObject record : all) {
      // No email question here: the task query already left those out, and it would be one query per candidate.
      if (LOBA_AC_ApagarRegras.refusal(record, now, false) == null) {
        allowed.add(record);
      }
    }
    // When every match is refused, keep them all so the rep hears the reason.
    return allowed.isEmpty() ? all : allowed;
  }

  /** Several records fit: the numbered question, and the candidates in lista for the number he answers with. */
  private static Response choose(
    List<SObject> found,
    Datetime now,
    Date today,
    Response response
  ) {
    List<Task> tasks = new List<Task>();
    List<Event> events = new List<Event>();
    Map<Id, SObject> shown = new Map<Id, SObject>();
    for (Integer i = 0; i < Math.min(found.size(), MAX_CANDIDATES); i++) {
      shown.put(found[i].Id, found[i]);
      if (found[i] instanceof Task) {
        tasks.add((Task) found[i]);
      } else {
        events.add((Event) found[i]);
      }
    }
    List<LOBA_AC_EstadoSemanaRegras.Item> items = LOBA_AC_EstadoSemanaRegras.classify(
      tasks,
      events,
      today,
      now
    );
    List<String> lines = new List<String>{
      String.format(
        System.Label.LOBA_AC_Apagar_VariosPergunta,
        new List<String>{ String.valueOf(found.size()) }
      )
    };
    for (LOBA_AC_EstadoSemanaRegras.Item item : items) {
      SObject record = shown.get(item.recordId);
      lines.add(
        String.format(
          System.Label.LOBA_AC_Apagar_Linha,
          new List<String>{
            String.valueOf(item.numero),
            LOBA_AC_ApagarRegras.noun(record),
            item.assunto ?? '',
            String.join(LOBA_AC_ApagarRegras.details(record), ', ')
          }
        )
      );
    }
    if (found.size() > MAX_CANDIDATES) {
      lines.add(
        String.format(
          System.Label.LOBA_AC_Apagar_MaisDeDez,
          new List<String>{ String.valueOf(MAX_CANDIDATES) }
        )
      );
    }
    response.sucesso = true;
    response.resumo = String.join(lines, '\n');
    response.lista = JSON.serialize(items);
    return response;
  }

  /** The record behind a number of the list the agent showed, or null when there is none. */
  private static Id idOfItem(Request request) {
    if (String.isBlank(request.itens)) {
      return null;
    }
    try {
      for (
        LOBA_AC_EstadoSemanaRegras.Item item : (List<LOBA_AC_EstadoSemanaRegras.Item>) JSON.deserialize(
          request.itens,
          List<LOBA_AC_EstadoSemanaRegras.Item>.class
        )
      ) {
        if (item.numero == request.numero) {
          return item.recordId;
        }
      }
    } catch (JSONException e) {
      return null;
    }
    return null;
  }

  // ─── Carry out ───────────────────────────────────────────────────────

  private static Response carryOut(Request request, Response response) {
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(request.pedido);
    String problem = LOBA_PR_Pedido.check(parts, LOBA_PR_Pedido.APAGAR);
    if (problem != null) {
      return fail(response, ownWords(problem));
    }
    SObject record = LOBA_AC_CalendarSelector.selectActivity(parts.registo);
    if (record == null) {
      return fail(response, System.Label.LOBA_AC_Apagar_JaNaoExiste);
    }
    String kind = LOBA_AC_ApagarRegras.isTask(record)
      ? LOBA_AC_ApagarRegras.KIND_TASK
      : LOBA_AC_ApagarRegras.KIND_MEETING;
    if ((String) parts.carga.get('t') != kind) {
      return fail(response, System.Label.LOBA_AC_Apagar_PedidoInvalido);
    }
    String refused = LOBA_AC_ApagarRegras.refusal(record, Datetime.now());
    if (refused != null) {
      return fail(response, refused);
    }
    Database.DeleteResult result = Database.delete(
      new List<SObject>{ record },
      false,
      AccessLevel.USER_MODE
    )[0];
    String error = LOBA_PR_Erros.fromDelete(result);
    if (error != null) {
      return fail(
        response,
        String.format(
          System.Label.LOBA_AC_Apagar_NaoApagou,
          new List<String>{ error }
        )
      );
    }
    response.sucesso = true;
    response.resumo = String.format(
      System.Label.LOBA_AC_Apagar_Feito,
      new List<String>{
        LOBA_AC_ApagarRegras.article(record),
        LOBA_AC_ApagarRegras.subject(record)
      }
    );
    return response;
  }

  /** The sentence of this action for a refusal of the token, which speaks of a «pré-visualização». */
  private static String ownWords(String tokenError) {
    if (tokenError == LOBA_PR_Pedido.ERROR_NONE) {
      return System.Label.LOBA_AC_Apagar_PedidoNenhum;
    }
    if (tokenError == LOBA_PR_Pedido.ERROR_OTHER_KIND) {
      return System.Label.LOBA_AC_Apagar_PedidoOutraCoisa;
    }
    if (tokenError == LOBA_PR_Pedido.ERROR_OTHER_USER) {
      return System.Label.LOBA_AC_Apagar_PedidoOutraPessoa;
    }
    if (tokenError == LOBA_PR_Pedido.ERROR_CHANGED) {
      return System.Label.LOBA_AC_Apagar_RecusaMudou;
    }
    return System.Label.LOBA_AC_Apagar_PedidoInvalido;
  }

  /** A refusal: nothing deleted, no token to confirm. */
  private static Response fail(Response response, String message) {
    response.sucesso = false;
    response.erro = message;
    response.resumo = '';
    response.pedido = '';
    return response;
  }
}
