/**
 * Agent action "LOBA Anular plano" (Passo 6, task 5): takes back a week plan the agent put in the rep's calendar —
 * only what is still ahead: its future visits and its tasks not done yet. Done tasks and past visits stay (they are
 * the rep's history), and nothing he created by hand is touched: only records tagged with the plan's week
 * (LOBA_Plano_Semana__c) and owned by him. Nor is anything he changed after it was scheduled (a visit moved, notes
 * added to a task): it is his now, so it stays and the summary says how many (Fábio, 2026-10-16: nothing the rep
 * created or edited is ever deleted). That rule holds for «anular plano»; the one exception is an explicit request to
 * delete one task or meeting, answered «sim» after its summary (LOBA_ApagarAtividade), which may delete a record the
 * rep created or edited.
 *
 * Two steps, so a wrong word never deletes anything: without confirmar it says what would go; with confirmar (the
 * week the agent showed, in the next turn) it deletes. User mode.
 *
 * @example
 * "Anula o plano desta semana" → semana empty or "esta semana" (the latest plan with something left), confirmar false
 * "Sim" → semana = the week shown (e.g. 2026-W43), confirmar true
 */
public with sharing class LOBA_AnularPlano {
  private static final String ISO_WEEK = '\\d{4}-W\\d{2}';
  private static final String LATEST = 'latest';
  /** A save this soon after the creation is still the agent's (the same insert or an automation on it). */
  private static final Integer SAME_SAVE_SECONDS = 60;

  /**
   * Which plan, and whether to delete now.
   */
  public class Request {
    @InvocableVariable(
      label='Semana'
      description='Um dia da semana do plano (ex.: 30/11), «próxima semana» ou a semana do plano (ex.: 2026-W43); vazio ou «esta semana» para o último plano com algo por fazer'
    )
    public String semana;
    @InvocableVariable(
      label='Confirmar'
      description='Falso: só diz o que seria apagado. Verdadeiro: apaga, depois de o comercial confirmar'
    )
    public Boolean confirmar;
  }

  /**
   * What would be or was deleted.
   */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(
      label='Resumo'
      description='O que vai ser apagado (para o comercial confirmar) ou o que foi apagado'
    )
    public String resumo;
    @InvocableVariable(
      label='Semana do plano'
      description='A semana do plano a anular (ex.: 2026-W43), guardada para a confirmação; vazia quando não há nada a anular'
    )
    public String semanaPlano;
    @InvocableVariable(label='Visitas')
    public Integer visitas;
    @InvocableVariable(label='Tarefas')
    public Integer tarefas;
  }

  /**
   * Shows or deletes what is left of week plans of the running user.
   * @param requests Plan and step
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA Anular plano'
    description='Anula um plano da semana posto no calendário pelo agente: apaga só as visitas futuras e as tarefas por fazer desse plano, depois de o comercial confirmar. O que já foi feito e o que ele criou à mão ficam.'
    category='LOBA'
  )
  public static List<Response> anular(List<Request> requests) {
    Id rep = UserInfo.getUserId();
    Datetime now = Datetime.now();
    Date today = Date.today();
    String latestWeek;
    Boolean latestLoaded = false;
    List<Job> jobs = new List<Job>();
    Set<String> weeks = new Set<String>();
    for (Request request : requests) {
      Job job = new Job(request);
      if (
        request.confirmar == true &&
        !Pattern.matches(ISO_WEEK, (request.semana ?? '').trim())
      ) {
        // A deletion only ever follows a preview: it names the exact week shown to the rep.
        job.error = 'Para anular, diz primeiro que plano: mostro-te o que vai ser apagado antes de apagar.';
        jobs.add(job);
        continue;
      }
      try {
        job.week = weekOf(request.semana, today);
      } catch (TypeException e) {
        job.error =
          'Não percebi a semana «' +
          request.semana +
          '»: diz por exemplo «esta semana», «a próxima semana» ou um dia dela, como 30/11.';
      }
      if (job.week == LATEST) {
        if (!latestLoaded) {
          latestWeek = LOBA_CalendarSelector.selectLatestOpenPlanWeek(rep, now);
          latestLoaded = true;
        }
        job.week = latestWeek;
      }
      if (job.week != null) {
        weeks.add(job.week);
      }
      jobs.add(job);
    }
    loadItems(jobs, weeks, rep, now);
    deleteConfirmed(jobs);
    List<Response> responses = new List<Response>();
    for (Job job : jobs) {
      responses.add(job.response());
    }
    return responses;
  }

  /**
   * The plan week asked for: "2026-W43" as it is; empty or "esta semana" → LATEST (the latest plan with something
   * left: on a Friday, the rep's latest plan is often next week's); "próxima semana" → next week; else the week of a
   * day in the rep's words.
   * @param text What the rep said
   * @param today Today
   * @return The ISO week, or LATEST
   * @throws TypeException When the text is not a week or a day
   */
  @TestVisible
  private static String weekOf(String text, Date today) {
    String plain = LOBA_Pesquisa.plain(text);
    if (String.isBlank(plain) || plain.contains('esta')) {
      return LATEST;
    }
    if (Pattern.matches(ISO_WEEK, text.trim())) {
      return text.trim();
    }
    if (plain.contains('proxima')) {
      return LOBA_PlanoSemana.isoWeek(today.addDays(7));
    }
    return LOBA_PlanoSemana.isoWeek(
      LOBA_DataHora.parseDay(text, today, LOBA_DataHora.Direction.FUTURE)
    );
  }

  /**
   * Whether the rep changed a planned record after the agent created it (then it is his and stays).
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
  private static void loadItems(
    List<Job> jobs,
    Set<String> weeks,
    Id rep,
    Datetime now
  ) {
    if (weeks.isEmpty()) {
      return;
    }
    Map<String, List<Event>> eventsByWeek = new Map<String, List<Event>>();
    Map<String, Integer> changedEventsByWeek = new Map<String, Integer>();
    for (Event planned : LOBA_CalendarSelector.selectPlanEvents(rep, weeks)) {
      String week = planned.LOBA_Plano_Semana__c;
      if (planned.StartDateTime < now) {
        continue;
      }
      if (changedByRep(planned.CreatedDate, planned.LastModifiedDate)) {
        changedEventsByWeek.put(week, (changedEventsByWeek.get(week) ?? 0) + 1);
        continue;
      }
      if (!eventsByWeek.containsKey(week)) {
        eventsByWeek.put(week, new List<Event>());
      }
      eventsByWeek.get(week).add(planned);
    }
    Map<String, List<Task>> tasksByWeek = new Map<String, List<Task>>();
    Map<String, Integer> changedTasksByWeek = new Map<String, Integer>();
    for (Task planned : LOBA_CalendarSelector.selectPlanTasks(rep, weeks)) {
      String week = planned.LOBA_Plano_Semana__c;
      if (planned.IsClosed) {
        continue;
      }
      if (changedByRep(planned.CreatedDate, planned.LastModifiedDate)) {
        changedTasksByWeek.put(week, (changedTasksByWeek.get(week) ?? 0) + 1);
        continue;
      }
      if (!tasksByWeek.containsKey(week)) {
        tasksByWeek.put(week, new List<Task>());
      }
      tasksByWeek.get(week).add(planned);
    }
    for (Job job : jobs) {
      if (job.week != null) {
        job.events = eventsByWeek.get(job.week) ?? new List<Event>();
        job.tasks = tasksByWeek.get(job.week) ?? new List<Task>();
        job.changedEvents = changedEventsByWeek.get(job.week) ?? 0;
        job.changedTasks = changedTasksByWeek.get(job.week) ?? 0;
      }
    }
  }

  /** One delete for every confirmed request; each failure goes back to its request. */
  private static void deleteConfirmed(List<Job> jobs) {
    List<SObject> records = new List<SObject>();
    List<Job> owners = new List<Job>();
    List<Boolean> isEvent = new List<Boolean>();
    for (Job job : jobs) {
      if (!job.deletes()) {
        continue;
      }
      for (Event planned : job.events) {
        records.add(planned);
        owners.add(job);
        isEvent.add(true);
      }
      for (Task planned : job.tasks) {
        records.add(planned);
        owners.add(job);
        isEvent.add(false);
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
      owners[i].count(results[i], isEvent[i]);
    }
  }

  /**
   * One request: its plan week, what is left of it, and what was deleted.
   */
  private class Job {
    Request request;
    String week;
    String error;
    List<Event> events = new List<Event>();
    List<Task> tasks = new List<Task>();
    /** Future visits and open tasks of the plan that the rep changed: they stay. */
    Integer changedEvents = 0;
    Integer changedTasks = 0;
    Integer deletedEvents = 0;
    Integer deletedTasks = 0;
    String failure;

    Job(Request request) {
      this.request = request;
    }

    Boolean deletes() {
      return error == null &&
        week != null &&
        request.confirmar == true &&
        !(events.isEmpty() && tasks.isEmpty());
    }

    void count(Database.DeleteResult result, Boolean isEvent) {
      if (result.isSuccess()) {
        deletedEvents += isEvent ? 1 : 0;
        deletedTasks += isEvent ? 0 : 1;
      } else if (failure == null) {
        failure = result.getErrors()[0].getMessage();
      }
    }

    Response response() {
      Response response = new Response();
      response.semanaPlano = '';
      if (error != null) {
        response.sucesso = false;
        response.erro = error;
        return response;
      }
      response.sucesso = true;
      if (week == null) {
        response.resumo = 'Não tens nenhum plano do agente com visitas ou tarefas por fazer.';
        return response;
      }
      String label = label(week);
      if (events.isEmpty() && tasks.isEmpty()) {
        response.resumo = changedEvents + changedTasks == 0
          ? 'O plano da ' +
            label +
            ' não tem visitas futuras nem tarefas por fazer: nada a anular.'
          : 'O plano da ' +
            label +
            ' só tem ' +
            changedCounts() +
            ' que alteraste depois de agendar: ' +
            (changedEvents + changedTasks == 1 ? 'fica' : 'ficam') +
            ', nada a anular.';
        return response;
      }
      if (request.confirmar != true) {
        response.semanaPlano = week;
        response.visitas = events.size();
        response.tarefas = tasks.size();
        response.resumo =
          'Vou apagar do plano da ' +
          label +
          ': ' +
          counts(events.size(), tasks.size()) +
          ' por fazer. As tarefas feitas e as visitas que já passaram ficam, tal como o que criaste à mão.' +
          changedNote() +
          ' Confirmas?';
        return response;
      }
      response.visitas = deletedEvents;
      response.tarefas = deletedTasks;
      if (deletedEvents + deletedTasks == 0) {
        response.sucesso = false;
        response.erro = 'Não consegui apagar o plano: ' + failure;
        return response;
      }
      response.resumo =
        'Apaguei do plano da ' +
        label +
        ': ' +
        counts(deletedEvents, deletedTasks) +
        '.' +
        changedNote() +
        (failure == null
          ? ''
          : ' Alguns itens não foram apagados: ' + failure + '.');
      return response;
    }

    /** " Ficam também 1 visita e 2 tarefas que alteraste depois de agendar."; empty when he changed none. */
    String changedNote() {
      Integer changed = changedEvents + changedTasks;
      if (changed == 0) {
        return '';
      }
      return (changed == 1 ? ' Fica também ' : ' Ficam também ') +
        changedCounts() +
        ' que alteraste depois de agendar.';
    }

    /** "1 visita e 2 tarefas", leaving out a zero. */
    String changedCounts() {
      List<String> parts = new List<String>();
      if (changedEvents > 0) {
        parts.add(
          changedEvents + (changedEvents == 1 ? ' visita' : ' visitas')
        );
      }
      if (changedTasks > 0) {
        parts.add(changedTasks + (changedTasks == 1 ? ' tarefa' : ' tarefas'));
      }
      return String.join(parts, ' e ');
    }
  }

  /** "semana 43 · 19 a 23/10/2026". */
  private static String label(String week) {
    Date monday = LOBA_PlanoSemana.mondayOfIsoWeek(week);
    return monday == null
      ? 'semana ' + week
      : 'semana ' +
        Integer.valueOf(week.right(2)) +
        ' · ' +
        LOBA_PlanoSemanaTexto.period(monday, monday.addDays(4));
  }

  private static String counts(Integer events, Integer tasks) {
    return events +
      (events == 1 ? ' visita futura' : ' visitas futuras') +
      ' e ' +
      tasks +
      (tasks == 1 ? ' tarefa' : ' tarefas');
  }
}
