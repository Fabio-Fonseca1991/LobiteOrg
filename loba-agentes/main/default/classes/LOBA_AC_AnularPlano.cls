/**
 * Agent action «LOBA AC Anular plano»: takes back a week plan the planner put in the rep's calendar, and only what is
 * still ahead: its future visits and its tasks not done yet. Done tasks and past visits stay (they are the rep's
 * history), and nothing he created by hand is touched: only records tagged with the plan's week
 * (LOBA_Plano_Semana__c) and owned by him. Nor is anything he changed after it was scheduled (a visit moved, notes added
 * to a task): it is his now, so it stays and the answer says how many. The one exception is an explicit request to delete
 * one task or meeting, answered «sim» after its summary (LOBA_AC_ApagarAtividade).
 *
 * Two steps, so a wrong word never deletes anything. Without confirmar it deletes nothing: it says what would go and
 * returns a token (pedido, LOBA_PR_Pedido.ANULAR_PLANO) holding the week and the Ids shown (at most 250). With confirmar
 * and that token the Ids are read again in user mode, only those that still qualify are deleted, and the answer counts
 * what was deleted, what no longer qualified and what failed. A confirm never deletes by the name of a week alone. It
 * answers first that the planner is not switched on (Capacidade_Planeador) and reads nothing then.
 * @example «Anula o plano desta semana» → confirmar false; «Sim» → confirmar true, pedido = the token returned before
 */
public with sharing class LOBA_AC_AnularPlano {
  private static final String ISO_WEEK = '\\d{4}-W\\d{2}';
  private static final String LATEST = 'latest';
  /** A save this soon after the creation is still the planner's. */
  private static final Integer SAME_SAVE_SECONDS = 60;
  /** Each request reads a few queries: a call answers only this many. */
  private static final Integer MAX_REQUESTS = 3;
  /** The most Ids one token holds. */
  private static final Integer MAX_IDS = 250;

  /**
   * Which plan, and whether to delete now.
   */
  public class Request {
    @InvocableVariable(
      label='Semana'
      description='Um dia da semana do plano (ex.: 30/11), «próxima semana» ou a semana do plano (ex.: 2026-W50); vazio ou «esta semana» para o último plano com algo por fazer'
    )
    public String semana;
    @InvocableVariable(
      label='Confirmar'
      description='Falso só diz o que seria apagado; verdadeiro apaga o que o pedido preparado diz, depois de o comercial responder «sim»'
    )
    public Boolean confirmar;
    @InvocableVariable(
      label='Pedido'
      description='O pedido preparado (só com confirmar)'
    )
    public String pedido;
  }

  /**
   * What would be or was deleted.
   */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso = false;
    @InvocableVariable(label='Erro')
    public String erro = '';
    @InvocableVariable(
      label='Resumo'
      description='O que vai ser apagado (para confirmar) ou o que foi apagado'
    )
    public String resumo = '';
    @InvocableVariable(
      label='Pedido'
      description='Escondido: o pedido preparado, guardado para a confirmação; vazio quando não há nada a confirmar'
    )
    public String pedido = '';
    @InvocableVariable(label='Visitas')
    public Integer visitas = 0;
    @InvocableVariable(label='Tarefas')
    public Integer tarefas = 0;
  }

  /**
   * Shows or deletes what is left of week plans of the running user.
   * @param requests Plan and step
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA AC Anular plano'
    description='Anula um plano da semana posto no calendário pelo agente: primeiro diz o que vai apagar, depois de o comercial responder «sim» apaga só as visitas futuras e as tarefas por fazer desse plano. O que já foi feito e o que ele criou ou alterou à mão fica.'
    category='LOBA'
  )
  public static List<Response> anular(List<Request> requests) {
    List<Response> responses = new List<Response>();
    if (!LOBA_AC_PlanoConfig.enabled()) {
      for (Request request : requests) {
        responses.add(fail(System.Label.LOBA_AC_Plano_Desligado));
      }
      return responses;
    }
    Id rep = UserInfo.getUserId();
    Datetime now = Datetime.now();
    Date today = LOBA_AC_DataHora.localDay(now);
    List<Job> jobs = new List<Job>();
    Set<String> weeks = new Set<String>();
    Set<Id> eventIds = new Set<Id>();
    Set<Id> taskIds = new Set<Id>();
    String latestWeek;
    Boolean latestLoaded = false;
    for (Integer i = 0; i < requests.size() && i < MAX_REQUESTS; i++) {
      Job job = new Job(requests[i], now);
      if (job.confirm) {
        job.readToken();
        eventIds.addAll(job.tokenEvents);
        taskIds.addAll(job.tokenTasks);
      } else {
        job.chooseWeek(today);
        if (job.week == LATEST) {
          if (!latestLoaded) {
            latestWeek = LOBA_AC_PlanoSelector.selectLatestOpenPlanWeek(
              rep,
              now
            );
            latestLoaded = true;
          }
          job.week = latestWeek;
        }
        if (job.week != null) {
          weeks.add(job.week);
        }
      }
      jobs.add(job);
    }
    loadByWeek(jobs, weeks, rep);
    loadByIds(jobs, eventIds, taskIds, rep);
    deleteConfirmed(jobs);
    for (Job job : jobs) {
      responses.add(job.response());
    }
    for (Integer i = jobs.size(); i < requests.size(); i++) {
      responses.add(fail(System.Label.LOBA_AC_Plano_PedidosDemais));
    }
    return responses;
  }

  /**
   * The plan week asked for: «2026-W50» as it is; empty or «esta semana» gives LATEST (the latest plan with something
   * left: on a Friday, the rep's latest plan is often next week's); «próxima semana» gives next week; else the week of
   * a day in the rep's words.
   * @param text What the rep said
   * @param today Today
   * @return The ISO week, or LATEST
   * @throws TypeException When the text is not a week or a day
   */
  @TestVisible
  private static String weekOf(String text, Date today) {
    String plain = LOBA_AC_Pesquisa.plain(text);
    if (String.isBlank(plain) || plain.contains('esta')) {
      return LATEST;
    }
    if (Pattern.matches(ISO_WEEK, text.trim())) {
      return text.trim();
    }
    if (plain.contains('proxima')) {
      return LOBA_AC_PlanoSemana.isoWeek(today.addDays(7));
    }
    return LOBA_AC_PlanoSemana.isoWeek(
      LOBA_AC_DataHora.parseDay(text, today, LOBA_AC_DataHora.Direction.FUTURE)
    );
  }

  /**
   * Whether the rep changed a planned record after the planner created it (then it is his and stays).
   * @param created When it was created
   * @param lastModified When it was last changed
   * @return True when it was saved again later than the creation itself
   */
  @TestVisible
  private static Boolean changedByRep(Datetime created, Datetime lastModified) {
    return created != null &&
      lastModified != null &&
      lastModified > created.addSeconds(SAME_SAVE_SECONDS);
  }

  /** The future visits and open tasks of every week asked for, in two queries; the ones the rep changed are only counted. */
  private static void loadByWeek(List<Job> jobs, Set<String> weeks, Id rep) {
    if (weeks.isEmpty()) {
      return;
    }
    Datetime now = Datetime.now();
    List<Event> allEvents = LOBA_AC_PlanoSelector.selectPlanEvents(rep, weeks);
    List<Task> allTasks = LOBA_AC_PlanoSelector.selectPlanTasks(rep, weeks);
    for (Job job : jobs) {
      if (job.week == null || job.confirm || job.error != null) {
        continue;
      }
      for (Event planned : allEvents) {
        if (planned.LOBA_Plano_Semana__c == job.week) {
          job.sort(planned, now);
        }
      }
      for (Task planned : allTasks) {
        if (planned.LOBA_Plano_Semana__c == job.week) {
          job.sort(planned, now);
        }
      }
    }
  }

  /** The records a token names, read again in two queries for every confirm; only those still qualifying are kept. */
  private static void loadByIds(
    List<Job> jobs,
    Set<Id> eventIds,
    Set<Id> taskIds,
    Id rep
  ) {
    if (eventIds.isEmpty() && taskIds.isEmpty()) {
      return;
    }
    Datetime now = Datetime.now();
    List<Event> allEvents = eventIds.isEmpty()
      ? new List<Event>()
      : LOBA_AC_PlanoSelector.selectPlanEventsById(rep, eventIds);
    List<Task> allTasks = taskIds.isEmpty()
      ? new List<Task>()
      : LOBA_AC_PlanoSelector.selectPlanTasksById(rep, taskIds);
    for (Job job : jobs) {
      if (!job.confirm || job.error != null) {
        continue;
      }
      for (Event planned : allEvents) {
        if (
          job.tokenEvents.contains(planned.Id) &&
          job.weeks.contains(planned.LOBA_Plano_Semana__c)
        ) {
          job.sort(planned, now);
        }
      }
      for (Task planned : allTasks) {
        if (
          job.tokenTasks.contains(planned.Id) &&
          job.weeks.contains(planned.LOBA_Plano_Semana__c)
        ) {
          job.sort(planned, now);
        }
      }
    }
  }

  /** One delete for every confirmed request; each failure goes back to its request. */
  private static void deleteConfirmed(List<Job> jobs) {
    List<SObject> records = new List<SObject>();
    List<Job> owners = new List<Job>();
    for (Job job : jobs) {
      if (job.confirm && job.error == null) {
        for (SObject planned : job.records()) {
          records.add(planned);
          owners.add(job);
        }
      }
    }
    if (records.isEmpty()) {
      return;
    }
    List<Database.DeleteResult> results = Database.delete(
      records,
      false,
      AccessLevel.USER_MODE
    );
    for (Integer i = 0; i < results.size(); i++) {
      owners[i].count(results[i], records[i] instanceof Event);
    }
  }

  private static Response fail(String message) {
    Response response = new Response();
    response.erro = message;
    return response;
  }

  /**
   * One request: its plan week, what is left of it, and what was deleted.
   */
  private class Job {
    Request request;
    Boolean confirm;
    Datetime now;
    String week;
    String error;
    /** Confirm only: what the token named. */
    Set<String> weeks = new Set<String>();
    Set<Id> tokenEvents = new Set<Id>();
    Set<Id> tokenTasks = new Set<Id>();
    /** Future visits and open tasks of the plan that still qualify. */
    List<Event> events = new List<Event>();
    List<Task> tasks = new List<Task>();
    /** Future visits and open tasks of the plan that the rep changed: they stay. */
    Integer changedEvents = 0;
    Integer changedTasks = 0;
    Integer deletedEvents = 0;
    Integer deletedTasks = 0;
    Integer failed = 0;
    String failure;

    Job(Request request, Datetime now) {
      this.request = request;
      this.now = now;
      this.confirm = request.confirmar == true;
    }

    void chooseWeek(Date today) {
      try {
        week = weekOf(request.semana, today);
      } catch (TypeException e) {
        error = String.format(
          System.Label.LOBA_AC_Anular_SemanaInvalida,
          new List<String>{ request.semana }
        );
      }
    }

    /** Reads the token: kind and user checked, Ids and weeks taken out; the error is its refusal. */
    void readToken() {
      LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(request.pedido);
      String problem = LOBA_PR_Pedido.check(parts, LOBA_PR_Pedido.ANULAR_PLANO);
      if (problem != null) {
        error = LOBA_AC_AnularPlanoTexto.ownWords(problem);
        return;
      }
      try {
        for (Object value : listOf(parts.carga.get('s'))) {
          weeks.add((String) value);
          week = (String) value;
        }
        for (Object value : listOf(parts.carga.get('e'))) {
          tokenEvents.add(Id.valueOf((String) value));
        }
        for (Object value : listOf(parts.carga.get('t'))) {
          tokenTasks.add(Id.valueOf((String) value));
        }
      } catch (Exception e) {
        error = System.Label.LOBA_AC_Anular_PedidoInvalido;
      }
      if (error == null && week == null) {
        error = System.Label.LOBA_AC_Anular_PedidoInvalido;
      }
    }

    private List<Object> listOf(Object value) {
      return value instanceof List<Object>
        ? (List<Object>) value
        : new List<Object>();
    }

    /** Puts a planned record with those that qualify, with those the rep changed (counted), or aside. */
    void sort(SObject planned, Datetime moment) {
      Boolean isEvent = planned instanceof Event;
      Boolean ahead = isEvent
        ? ((Event) planned).StartDateTime >= moment
        : !((Task) planned).IsClosed;
      if (!ahead) {
        return;
      }
      if (
        changedByRep(
          (Datetime) planned.get('CreatedDate'),
          (Datetime) planned.get('LastModifiedDate')
        )
      ) {
        changedEvents += isEvent ? 1 : 0;
        changedTasks += isEvent ? 0 : 1;
      } else if (isEvent) {
        events.add((Event) planned);
      } else {
        tasks.add((Task) planned);
      }
    }

    /** What qualifies, events first: what a confirm deletes. */
    List<SObject> records() {
      List<SObject> all = new List<SObject>();
      all.addAll(events);
      all.addAll(tasks);
      return all;
    }

    void count(Database.DeleteResult result, Boolean isEvent) {
      if (result.isSuccess()) {
        deletedEvents += isEvent ? 1 : 0;
        deletedTasks += isEvent ? 0 : 1;
      } else {
        failed++;
        failure = failure ?? result.getErrors()[0].getMessage();
      }
    }

    Response response() {
      if (error != null) {
        return fail(error);
      }
      Response response = new Response();
      response.sucesso = true;
      if (!confirm && week == null) {
        response.resumo = System.Label.LOBA_AC_Anular_SemPlanos;
      } else if (confirm) {
        confirmed(response);
      } else if (events.isEmpty() && tasks.isEmpty()) {
        response.resumo = LOBA_AC_AnularPlanoTexto.nothing(
          week,
          changedEvents,
          changedTasks
        );
      } else {
        preview(response);
      }
      return response;
    }

    /** The preview and its token: nothing is deleted. */
    private void preview(Response response) {
      List<String> eventIds = new List<String>();
      List<String> taskIds = new List<String>();
      for (SObject planned : records()) {
        if (eventIds.size() + taskIds.size() < MAX_IDS) {
          (planned instanceof Event ? eventIds : taskIds).add(planned.Id);
        }
      }
      response.visitas = eventIds.size();
      response.tarefas = taskIds.size();
      response.pedido = LOBA_PR_Pedido.build(
        LOBA_PR_Pedido.ANULAR_PLANO,
        null,
        null,
        new Map<String, Object>{
          's' => new List<String>{ week },
          'e' => eventIds,
          't' => taskIds
        }
      );
      List<String> parts = new List<String>{
        String.format(
          System.Label.LOBA_AC_Anular_Previa,
          new List<String>{
            LOBA_AC_AnularPlanoTexto.label(week),
            LOBA_AC_AnularPlanoTexto.future(eventIds.size(), taskIds.size())
          }
        )
      };
      String note = LOBA_AC_AnularPlanoTexto.note(changedEvents, changedTasks);
      if (note != '') {
        parts.add(note);
      }
      if (events.size() + tasks.size() > MAX_IDS) {
        parts.add(
          String.format(
            System.Label.LOBA_AC_Anular_Limite,
            new List<String>{ String.valueOf(MAX_IDS) }
          )
        );
      }
      parts.add(System.Label.LOBA_AC_Anular_Confirmas);
      response.resumo = String.join(parts, ' ');
    }

    /** The answer of a confirm: what was deleted, what no longer qualified, what failed. */
    private void confirmed(Response response) {
      response.visitas = deletedEvents;
      response.tarefas = deletedTasks;
      Integer named = tokenEvents.size() + tokenTasks.size();
      Integer noLonger = named - deletedEvents - deletedTasks - failed;
      if (deletedEvents + deletedTasks == 0 && failed > 0) {
        response.sucesso = false;
        response.erro = String.format(
          System.Label.LOBA_AC_Anular_NaoConsegui,
          new List<String>{ failure }
        );
        return;
      }
      List<String> parts = new List<String>();
      parts.add(
        deletedEvents + deletedTasks == 0
          ? System.Label.LOBA_AC_Anular_NadaParaApagar
          : String.format(
              System.Label.LOBA_AC_Anular_Apaguei,
              new List<String>{
                LOBA_AC_AnularPlanoTexto.label(week),
                LOBA_AC_AnularPlanoTexto.future(deletedEvents, deletedTasks)
              }
            )
      );
      if (noLonger > 0) {
        parts.add(
          noLonger == 1
            ? System.Label.LOBA_AC_Anular_JaNaoServe
            : String.format(
                System.Label.LOBA_AC_Anular_JaNaoServem,
                new List<String>{ String.valueOf(noLonger) }
              )
        );
      }
      if (failed > 0) {
        parts.add(
          String.format(
            System.Label.LOBA_AC_Anular_Falhas,
            new List<String>{ failure }
          )
        );
      }
      response.resumo = String.join(parts, ' ');
    }
  }
}
