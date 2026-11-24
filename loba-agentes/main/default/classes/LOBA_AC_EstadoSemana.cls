/**
 * Agent action "LOBA Estado da semana" (Passo 6): «Como vai a minha semana?». The rep's week so far: tasks done,
 * missed and still to do; client meetings held, not held, rescheduled, to confirm and still to come; client emails
 * answered and still to answer. Then one line per meeting to confirm (at most 3, the agent asks about them), missed
 * task and meeting not held, numbered; `estado` carries the numbered items for the writes that follow (LOBA Registar
 * resultado, LOBA Reagendar). With a detail (tarefas, reuniões, emails) it lists that kind, with cards for tasks and
 * meetings. Read-only, user mode. Rules in LOBA_AC_EstadoSemanaRegras.
 *
 * @example
 * "Como vai a minha semana?" → detalhe empty
 * "Mostra-me as tarefas" → detalhe "tarefas"
 */
public with sharing class LOBA_AC_EstadoSemana {
  public static final String ERROR_DETAIL = 'Diz tarefas, reuniões ou emails.';
  private static final String STATUS = 'estado';
  private static final String TASKS = 'tarefas';
  private static final String MEETINGS = 'reunioes';
  private static final String EMAILS = 'emails';
  private static final String LISBON = 'Europe/Lisbon';
  private static final Integer MAX_TO_CONFIRM = 3;
  private static final Integer MAX_LINES = 10;
  private static final Map<String, String> STATE_LABEL = new Map<String, String>{
    LOBA_AC_EstadoSemanaRegras.FEITA => 'FEITA',
    LOBA_AC_EstadoSemanaRegras.FALHADA => 'FALHADA',
    LOBA_AC_EstadoSemanaRegras.POR_FAZER => 'POR FAZER',
    LOBA_AC_EstadoSemanaRegras.REALIZADA => 'REALIZADA',
    LOBA_AC_EstadoSemanaRegras.NAO_REALIZADA => 'NÃO REALIZADA',
    LOBA_AC_EstadoSemanaRegras.REAGENDADA => 'REAGENDADA',
    LOBA_AC_EstadoSemanaRegras.POR_CONFIRMAR => 'POR CONFIRMAR'
  };

  /** Now, fixed by the tests. */
  @TestVisible
  private static Datetime nowOverride;

  /**
   * The status, or the detail of one kind.
   */
  public class Request {
    @InvocableVariable(
      label='Detalhe'
      description='Vazio para o estado da semana; tarefas, reuniões ou emails para a lista desse tipo'
    )
    public String detalhe;
  }

  /**
   * The week, as text lines, items and cards.
   */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(
      label='Resumo'
      description='SEMANA, as contagens de TAREFAS, REUNIÕES e EMAILS, e uma linha numerada por reunião por confirmar, tarefa falhada e reunião não realizada'
    )
    public String resumo;
    @InvocableVariable(
      label='Estado'
      description='Os itens numerados da semana, para registar o resultado de uma reunião ou reagendar'
    )
    public String estado;
    @InvocableVariable(
      label='Registos'
      description='As tarefas ou reuniões do detalhe pedido (até 5), que o painel mostra como cartões'
    )
    public List<SObject> registos;
  }

  /**
   * The rep's week so far.
   * @param requests The status or a detail
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA AC Estado da semana'
    description='Como vai a semana do comercial: tarefas feitas e falhadas, reuniões realizadas, não realizadas e por confirmar, emails de clientes respondidos e por responder; ou o detalhe de um desses tipos.'
    category='LOBA'
  )
  public static List<Response> obter(List<Request> requests) {
    Week week = new Week(nowOverride ?? Datetime.now());
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      responses.add(week.respond(request));
    }
    return responses;
  }

  /** The kind of answer asked for; null when the words name none. */
  private static String kindOf(String text) {
    String plain = LOBA_AC_Pesquisa.plain(text);
    if (String.isBlank(plain) || plain.contains('semana')) {
      return STATUS;
    }
    if (plain.contains('taref')) {
      return TASKS;
    }
    if (
      plain.contains('reuni') ||
      plain.contains('visit') ||
      plain.contains('evento')
    ) {
      return MEETINGS;
    }
    if (plain.contains('mail')) {
      return EMAILS;
    }
    return null;
  }

  /**
   * Everything read for one call: the week's items and its emails.
   */
  private class Week {
    Datetime now;
    List<Date> days;
    List<LOBA_AC_EstadoSemanaRegras.Item> items;
    Integer emailsReceived;
    List<LOBA_AC_EmailsPrioridade.Email> pendingThisWeek = new List<LOBA_AC_EmailsPrioridade.Email>();
    Integer pendingOlder = 0;

    Week(Datetime now) {
      this.now = now;
      Id rep = UserInfo.getUserId();
      Date today = Date.valueOf(now.format('yyyy-MM-dd', LISBON));
      days = LOBA_AC_EstadoSemanaRegras.weekOf(today);
      Datetime starts = LOBA_AC_DataHora.lisbon(
        days[0],
        Time.newInstance(0, 0, 0, 0)
      );
      Datetime ends = LOBA_AC_DataHora.lisbon(
        days[1].addDays(1),
        Time.newInstance(0, 0, 0, 0)
      );
      items = LOBA_AC_EstadoSemanaRegras.classify(
        LOBA_AC_EstadoSemanaSelector.selectTasks(rep, days[0], days[1]),
        LOBA_AC_EstadoSemanaSelector.selectClientEvents(rep, starts, ends),
        today,
        now
      );
      emailsReceived = LOBA_AC_EmailSelector.countClientEmailsSince(
        rep,
        starts
      );
      for (LOBA_AC_EmailsPrioridade.Email email : pending(rep)) {
        if (email.received >= starts) {
          pendingThisWeek.add(email);
        } else {
          pendingOlder++;
        }
      }
    }

    /** The rep's unanswered client emails; none without access to emails. */
    List<LOBA_AC_EmailsPrioridade.Email> pending(Id rep) {
      try {
        return LOBA_AC_EmailsPorResponder.pending(rep, now);
      } catch (QueryException e) {
        return new List<LOBA_AC_EmailsPrioridade.Email>();
      }
    }

    Response respond(Request request) {
      Response response = new Response();
      response.registos = new List<SObject>();
      response.estado = JSON.serialize(items);
      String kind = kindOf(request.detalhe);
      if (kind == null) {
        response.sucesso = false;
        response.erro = ERROR_DETAIL;
        return response;
      }
      List<String> lines = new List<String>{ header() };
      if (kind == STATUS) {
        lines.addAll(counts());
        lines.addAll(statusItems());
      } else if (kind == EMAILS) {
        lines.add(emailCount());
        for (LOBA_AC_EmailsPrioridade.Email email : pendingThisWeek) {
          lines.add(LOBA_AC_EmailsPrioridade.contextLine(email, now));
        }
      } else {
        String type = kind == TASKS
          ? LOBA_AC_EstadoSemanaRegras.TIPO_TAREFA
          : LOBA_AC_EstadoSemanaRegras.TIPO_REUNIAO;
        for (LOBA_AC_EstadoSemanaRegras.Item item : items) {
          if (item.tipo != type) {
            continue;
          }
          lines.add(line(item));
          if (response.registos.size() < LOBA_AC_Cartoes.MAX_CARDS) {
            response.registos.add(card(item));
          }
        }
        if (lines.size() == 1) {
          lines.add(
            kind == TASKS
              ? 'Nenhuma tarefa esta semana.'
              : 'Nenhuma reunião com clientes esta semana.'
          );
        }
      }
      response.sucesso = true;
      response.resumo = String.join(lines, '\n');
      return response;
    }

    String header() {
      Integer weekNumber = Integer.valueOf(
        LOBA_AC_PlanoSemana.isoWeek(days[0]).substringAfter('-W')
      );
      return 'SEMANA ' +
        weekNumber +
        ' · ' +
        dayMonth(days[0]) +
        ' a ' +
        dayMonth(days[1]) +
        ' (até agora)';
    }

    List<String> counts() {
      Map<String, Integer> tasks = tally(
        LOBA_AC_EstadoSemanaRegras.TIPO_TAREFA
      );
      Map<String, Integer> meetings = tally(
        LOBA_AC_EstadoSemanaRegras.TIPO_REUNIAO
      );
      return new List<String>{
        'TAREFAS feitas ' +
        count(tasks, LOBA_AC_EstadoSemanaRegras.FEITA) +
        ' · falhadas ' +
        count(tasks, LOBA_AC_EstadoSemanaRegras.FALHADA) +
        ' · por fazer ' +
        count(tasks, LOBA_AC_EstadoSemanaRegras.POR_FAZER),
        'REUNIÕES realizadas ' +
        count(meetings, LOBA_AC_EstadoSemanaRegras.REALIZADA) +
        ' · não realizadas ' +
        count(meetings, LOBA_AC_EstadoSemanaRegras.NAO_REALIZADA) +
        ' · reagendadas ' +
        count(meetings, LOBA_AC_EstadoSemanaRegras.REAGENDADA) +
        ' · por confirmar ' +
        count(meetings, LOBA_AC_EstadoSemanaRegras.POR_CONFIRMAR) +
        ' · por fazer ' +
        count(meetings, LOBA_AC_EstadoSemanaRegras.POR_FAZER),
        emailCount()
      };
    }

    String emailCount() {
      Integer answered = Math.max(0, emailsReceived - pendingThisWeek.size());
      return 'EMAILS respondidos ' +
        answered +
        ' · por responder ' +
        pendingThisWeek.size() +
        (pendingOlder == 0
          ? ''
          : ' (e mais ' + pendingOlder + ' de semanas anteriores)');
    }

    /** Meetings to confirm (at most 3), missed tasks, meetings not held; at most MAX_LINES lines. */
    List<String> statusItems() {
      List<String> lines = new List<String>();
      Integer toConfirm = 0;
      Integer left = 0;
      for (LOBA_AC_EstadoSemanaRegras.Item item : items) {
        Boolean shown =
          item.estado == LOBA_AC_EstadoSemanaRegras.FALHADA ||
          item.estado == LOBA_AC_EstadoSemanaRegras.NAO_REALIZADA ||
          (item.estado == LOBA_AC_EstadoSemanaRegras.POR_CONFIRMAR &&
          toConfirm++ < MAX_TO_CONFIRM);
        if (!shown) {
          continue;
        }
        if (lines.size() < MAX_LINES) {
          lines.add(line(item));
        } else {
          left++;
        }
      }
      if (left > 0) {
        lines.add('… e mais ' + left);
      }
      return lines;
    }

    Map<String, Integer> tally(String type) {
      Map<String, Integer> byState = new Map<String, Integer>();
      for (LOBA_AC_EstadoSemanaRegras.Item item : items) {
        if (item.tipo == type) {
          byState.put(item.estado, count(byState, item.estado) + 1);
        }
      }
      return byState;
    }

    Integer count(Map<String, Integer> byState, String state) {
      return byState.get(state) ?? 0;
    }

    /** "1. REUNIÃO POR CONFIRMAR Visita · Hotel X · terça 20/10 às 11:00". */
    String line(LOBA_AC_EstadoSemanaRegras.Item item) {
      return item.numero +
        '. ' +
        (item.tipo == LOBA_AC_EstadoSemanaRegras.TIPO_REUNIAO
          ? 'REUNIÃO '
          : 'TAREFA ') +
        STATE_LABEL.get(item.estado) +
        ' ' +
        describe(item);
    }

    SObject card(LOBA_AC_EstadoSemanaRegras.Item item) {
      if (item.tipo == LOBA_AC_EstadoSemanaRegras.TIPO_REUNIAO) {
        return new Event(
          Id = item.recordId,
          Subject = item.assunto,
          StartDateTime = item.quando
        );
      }
      return new Task(
        Id = item.recordId,
        Subject = item.assunto,
        ActivityDate = item.dia
      );
    }
  }

  /**
   * An item in words: "Visita · Hotel X · terça 20/10 às 11:00", or "Ligar · Hotel X · prevista para terça 20/10".
   * @param item A task or meeting of the week
   * @return Its subject, client and when
   */
  public static String describe(LOBA_AC_EstadoSemanaRegras.Item item) {
    List<String> parts = new List<String>{ item.assunto };
    if (String.isNotBlank(item.cliente)) {
      parts.add(item.cliente);
    }
    if (
      item.tipo == LOBA_AC_EstadoSemanaRegras.TIPO_REUNIAO &&
      item.quando != null
    ) {
      Date day = Date.valueOf(item.quando.format('yyyy-MM-dd', LISBON));
      parts.add(
        LOBA_AC_DataHora.weekdayName(day) +
          ' ' +
          dayMonth(day) +
          ' às ' +
          LOBA_AC_DataHora.lisbonTime(item.quando)
      );
    } else if (item.dia != null) {
      parts.add(
        'prevista para ' +
          LOBA_AC_DataHora.weekdayName(item.dia) +
          ' ' +
          dayMonth(item.dia)
      );
    }
    return String.join(parts, ' · ');
  }

  private static String dayMonth(Date day) {
    return String.valueOf(day.day()).leftPad(2, '0') +
      '/' +
      String.valueOf(day.month()).leftPad(2, '0');
  }
}
