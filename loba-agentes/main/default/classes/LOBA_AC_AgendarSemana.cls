/**
 * Agent action «LOBA AC Agendar semana»: after the rep's OK, puts the week plan in his calendar. Each visit becomes an
 * event (at the account's address, else the item's place, for the configured minutes), each call, message or task a
 * task (its day, High priority when the item says so). Every record carries the reason and a footer in its description
 * and the plan's ISO week in LOBA_Plano_Semana__c, so «LOBA AC Anular plano» takes back exactly what the planner
 * created. The Type field of an event or a task is never written (it is not readable in every org).
 *
 * Practical rules: only a plan built today (the facts change daily); items whose time has passed are skipped; items a
 * plan of the same week already created are not created again (a second «OK»); it only adds, nothing the rep has is
 * changed or deleted. The records go in with one insert in user mode, so the rep's own permissions and sharing apply
 * and a record that fails goes back to its item while the others are created. It answers first that the planner is not
 * switched on (Capacidade_Planeador) and reads nothing then.
 *
 * The hidden output «itens» lists what was created in the shape of the week status, numbered as the plan the rep read,
 * so «apaga a 3» works at once through LOBA_AC_ApagarAtividade.
 * @example «OK, põe no calendário» (after «Organiza a minha semana») → plano = the plan JSON kept by the agent
 */
public with sharing class LOBA_AC_AgendarSemana {
  /** Each plan costs a few queries, so a call answers only this many. */
  private static final Integer MAX_REQUESTS = 3;
  private static final String CALL_SUBTYPE = 'Call';
  private static final String TASK_SUBTYPE = 'Task';
  private static final String HIGH = 'High';
  private static final String NORMAL = 'Normal';
  private static final String BUSY = 'Busy';

  /**
   * The plan the rep approved.
   */
  public class Request {
    @InvocableVariable(
      label='Plano'
      description='O plano da semana (JSON) devolvido por LOBA AC Planear semana e aprovado pelo comercial'
      required=true
    )
    public String plano;
  }

  /**
   * What was put in the calendar.
   */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso = false;
    @InvocableVariable(
      label='Erro'
      description='Mensagem para o comercial quando nada foi agendado'
    )
    public String erro = '';
    @InvocableVariable(
      label='Mensagem'
      description='O que ficou no calendário e nas tarefas, o que não foi criado e porquê, e como desfazer'
    )
    public String mensagem = '';
    @InvocableVariable(label='Visitas criadas')
    public Integer visitas = 0;
    @InvocableVariable(label='Tarefas criadas')
    public Integer tarefas = 0;
    @InvocableVariable(
      label='Itens'
      description='Escondido: o que acabou de ser criado (JSON), com os números do plano que o comercial viu, para apagar um item pelo número; vazio quando nada foi criado'
    )
    public String itens = '';
  }

  /**
   * Puts each approved plan in the running user's calendar.
   * @param requests The plans
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA AC Agendar semana'
    description='Põe no calendário do comercial o plano da semana que ele aprovou: uma visita (evento) por visita e uma tarefa por chamada, mensagem ou tarefa, com o motivo. Só cria, nunca altera nem apaga.'
    category='LOBA'
  )
  public static List<Response> agendar(List<Request> requests) {
    if (!LOBA_AC_PlanoConfig.enabled()) {
      return failures(requests.size(), System.Label.LOBA_AC_Plano_Desligado);
    }
    Datetime now = Datetime.now();
    Date today = LOBA_AC_DataHora.localDay(now);
    List<Batch> batches = new List<Batch>();
    Set<String> weeks = new Set<String>();
    Set<Id> accountIds = new Set<Id>();
    for (Integer i = 0; i < requests.size() && i < MAX_REQUESTS; i++) {
      Batch batch = new Batch(requests[i], today);
      batches.add(batch);
      if (batch.error == null) {
        weeks.add(batch.plan.semana);
        for (LOBA_AC_PlanoSemana.Item item : batch.plan.itens) {
          if (item.isVisit() && item.contaId != null) {
            accountIds.add(item.contaId);
          }
        }
      }
    }
    Set<String> existing = existingKeys(weeks);
    Map<Id, Account> addresses = accountIds.isEmpty()
      ? new Map<Id, Account>()
      : LOBA_AC_CalendarSelector.selectAddresses(accountIds);
    List<SObject> records = new List<SObject>();
    for (Batch batch : batches) {
      if (batch.error == null) {
        batch.build(now, today, existing, addresses);
        records.addAll(batch.events);
        records.addAll(batch.tasks);
      }
    }
    insertAll(batches, records);
    List<Response> responses = new List<Response>();
    for (Batch batch : batches) {
      responses.add(batch.response());
    }
    for (Integer i = batches.size(); i < requests.size(); i++) {
      responses.addAll(failures(1, System.Label.LOBA_AC_Plano_PedidosDemais));
    }
    return responses;
  }

  private static List<Response> failures(Integer count, String message) {
    List<Response> responses = new List<Response>();
    for (Integer i = 0; i < count; i++) {
      Response response = new Response();
      response.erro = message;
      responses.add(response);
    }
    return responses;
  }

  /** Keys (subject, related record, day) of what the plans of these weeks already created. */
  private static Set<String> existingKeys(Set<String> weeks) {
    Set<String> keys = new Set<String>();
    if (weeks.isEmpty()) {
      return keys;
    }
    Id rep = UserInfo.getUserId();
    for (Event planned : LOBA_AC_PlanoSelector.selectPlanEvents(rep, weeks)) {
      keys.add(
        key(
          planned.Subject,
          planned.WhatId ?? planned.WhoId,
          LOBA_AC_DataHora.localDay(planned.StartDateTime)
        )
      );
    }
    for (Task planned : LOBA_AC_PlanoSelector.selectPlanTasks(rep, weeks)) {
      keys.add(
        key(
          planned.Subject,
          planned.WhatId ?? planned.WhoId,
          planned.ActivityDate
        )
      );
    }
    return keys;
  }

  private static String key(String subject, Id linked, Date day) {
    return subject + '|' + linked + '|' + day;
  }

  /** One insert for every plan; each record's failure goes back to its own plan. */
  private static void insertAll(List<Batch> batches, List<SObject> records) {
    if (records.isEmpty()) {
      return;
    }
    List<Database.SaveResult> results = Database.insert(
      records,
      false,
      AccessLevel.USER_MODE
    );
    Integer index = 0;
    for (Batch batch : batches) {
      if (batch.error != null) {
        continue;
      }
      for (Integer i = 0; i < batch.eventItems.size(); i++) {
        batch.record(results[index++], batch.eventItems[i], batch.events[i]);
      }
      for (Integer i = 0; i < batch.taskItems.size(); i++) {
        batch.record(results[index++], batch.taskItems[i], batch.tasks[i]);
      }
    }
  }

  /** A Lead goes in WhoId only: a Lead cannot be the «related to» of an activity. */
  private static Id whatOf(LOBA_AC_PlanoSemana.Item item) {
    return isLead(item.whoId) ? null : item.whatId;
  }

  private static Boolean isLead(Id who) {
    return who != null && who.getSobjectType() == Lead.SObjectType;
  }

  // ─── One plan ────────────────────────────────────────────────────────

  /**
   * One plan: its records, and what happened to each item.
   */
  private class Batch {
    LOBA_AC_PlanoSemana plan;
    String error;
    List<Event> events = new List<Event>();
    List<Task> tasks = new List<Task>();
    /** The plan item behind each event and each task, in the same order. */
    List<LOBA_AC_PlanoSemana.Item> eventItems = new List<LOBA_AC_PlanoSemana.Item>();
    List<LOBA_AC_PlanoSemana.Item> taskItems = new List<LOBA_AC_PlanoSemana.Item>();
    /** What was created, as the week status describes it, with the plan's own numbers (Response.itens). */
    List<LOBA_AC_EstadoSemanaRegras.Item> created = new List<LOBA_AC_EstadoSemanaRegras.Item>();
    Integer visits = 0;
    Integer taskCount = 0;
    Integer past = 0;
    Integer repeated = 0;
    List<String> failureTexts = new List<String>();

    Batch(Request request, Date today) {
      if (String.isBlank(request.plano)) {
        error = System.Label.LOBA_AC_Agendar_SemPlano;
        return;
      }
      try {
        plan = LOBA_AC_PlanoSemana.fromJson(request.plano);
      } catch (Exception e) {
        error = System.Label.LOBA_AC_Agendar_PlanoInvalido;
        return;
      }
      if (plan == null) {
        error = System.Label.LOBA_AC_Agendar_PlanoInvalido;
      } else if (plan.geradoEm != today) {
        error = plan.geradoEm == null
          ? System.Label.LOBA_AC_Agendar_PlanoSemData
          : String.format(
              System.Label.LOBA_AC_Agendar_PlanoDeOutroDia,
              new List<String>{
                LOBA_AC_OpportunityContextFormatter.formatDate(plan.geradoEm)
              }
            );
      } else if (plan.itens == null || plan.itens.isEmpty()) {
        error = System.Label.LOBA_AC_Agendar_PlanoVazio;
      } else if (
        String.isBlank(plan.semana) ||
        plan.inicio == null ||
        plan.fim == null
      ) {
        error = System.Label.LOBA_AC_Agendar_PlanoInvalido;
      }
    }

    void build(
      Datetime now,
      Date today,
      Set<String> existing,
      Map<Id, Account> addresses
    ) {
      String footer = String.format(
        System.Label.LOBA_AC_Plano_Rodape,
        new List<String>{
          LOBA_AC_PlanoSemanaTexto.weekLabel(plan),
          LOBA_AC_OpportunityContextFormatter.formatDate(today)
        }
      );
      for (LOBA_AC_PlanoSemana.Item item : plan.itens) {
        if (item.dia == null) {
          continue;
        }
        String subject = (item.assunto ?? '').left(255);
        if (
          existing.contains(key(subject, whatOf(item) ?? item.whoId, item.dia))
        ) {
          repeated++;
        } else if (item.isVisit()) {
          addEvent(item, subject, now, addresses, footer);
        } else if (item.dia < today) {
          past++;
        } else {
          tasks.add(task(item, subject, footer));
          taskItems.add(item);
        }
      }
    }

    private void addEvent(
      LOBA_AC_PlanoSemana.Item item,
      String subject,
      Datetime now,
      Map<Id, Account> addresses,
      String footer
    ) {
      Datetime starts;
      try {
        starts = LOBA_AC_DataHora.inZone(
          item.dia,
          LOBA_AC_DataHora.parseTime(item.hora)
        );
      } catch (Exception e) {
        failureTexts.add(
          String.format(
            System.Label.LOBA_AC_Agendar_SemHora,
            new List<String>{ subject }
          )
        );
        return;
      }
      if (starts < now) {
        past++;
        return;
      }
      events.add(
        new Event(
          Subject = subject,
          ActivityDateTime = starts,
          DurationInMinutes = LOBA_AC_PlanoConfig.visitMinutes(),
          WhatId = whatOf(item),
          WhoId = item.whoId,
          Location = (LOBA_AC_CalendarSelector.addressOf(
              addresses.get(item.contaId)
            ) ?? item.local)
            ?.left(255),
          Description = description(item, footer),
          ShowAs = BUSY,
          LOBA_Plano_Semana__c = plan.semana
        )
      );
      eventItems.add(item);
    }

    private Task task(
      LOBA_AC_PlanoSemana.Item item,
      String subject,
      String footer
    ) {
      return new Task(
        Subject = subject,
        ActivityDate = item.dia,
        WhatId = whatOf(item),
        WhoId = item.whoId,
        Priority = item.alta == true ? HIGH : NORMAL,
        TaskSubtype = item.tipo == LOBA_AC_PlanoSemana.TYPE_CALL
          ? CALL_SUBTYPE
          : TASK_SUBTYPE,
        Description = description(item, footer),
        LOBA_Plano_Semana__c = plan.semana
      );
    }

    private String description(LOBA_AC_PlanoSemana.Item item, String footer) {
      return (String.isBlank(item.motivo) ? '' : item.motivo + '\n\n') + footer;
    }

    /** Counts one insert result against its plan item. */
    void record(
      Database.SaveResult result,
      LOBA_AC_PlanoSemana.Item item,
      SObject inserted
    ) {
      if (!result.isSuccess()) {
        failureTexts.add(
          (item.assunto ?? '') + ': ' + result.getErrors()[0].getMessage()
        );
        return;
      }
      if (inserted instanceof Event) {
        visits++;
      } else {
        taskCount++;
      }
      created.add(listedItem(item, inserted));
    }

    /** The item as the week status lists it (POR_FAZER), numbered as the plan the rep read in the chat. */
    private LOBA_AC_EstadoSemanaRegras.Item listedItem(
      LOBA_AC_PlanoSemana.Item item,
      SObject inserted
    ) {
      LOBA_AC_EstadoSemanaRegras.Item listed = new LOBA_AC_EstadoSemanaRegras.Item();
      listed.numero = item.numero;
      listed.estado = LOBA_AC_EstadoSemanaRegras.POR_FAZER;
      listed.recordId = inserted.Id;
      listed.assunto = item.assunto;
      listed.cliente = item.cliente ?? item.conta;
      if (inserted instanceof Event) {
        Datetime starts = ((Event) inserted).ActivityDateTime;
        listed.tipo = LOBA_AC_EstadoSemanaRegras.TIPO_REUNIAO;
        listed.quando = starts;
        listed.dia = LOBA_AC_DataHora.localDay(starts);
      } else {
        listed.tipo = LOBA_AC_EstadoSemanaRegras.TIPO_TAREFA;
        listed.dia = item.dia;
      }
      return listed;
    }

    Response response() {
      Response response = new Response();
      if (error != null) {
        response.erro = error;
        return response;
      }
      response.visitas = visits;
      response.tarefas = taskCount;
      if (visits + taskCount == 0 && !failureTexts.isEmpty()) {
        response.erro = String.format(
          System.Label.LOBA_AC_Agendar_NaoConsegui,
          new List<String>{ failureTexts[0] }
        );
        return response;
      }
      response.sucesso = true;
      response.mensagem = message();
      response.itens = created.isEmpty() ? '' : JSON.serialize(created);
      return response;
    }

    private String message() {
      List<String> parts = new List<String>();
      String week = LOBA_AC_PlanoSemanaTexto.weekLabel(plan);
      if (visits + taskCount == 0) {
        parts.add(
          String.format(
            System.Label.LOBA_AC_Agendar_NadaNovo,
            new List<String>{ week }
          )
        );
      } else {
        parts.add(
          String.format(
            System.Label.LOBA_AC_Agendar_Agendei,
            new List<String>{
              count(
                visits,
                System.Label.LOBA_AC_Plano_Visita,
                System.Label.LOBA_AC_Plano_Visitas
              ),
              count(
                taskCount,
                System.Label.LOBA_AC_Plano_Tarefa,
                System.Label.LOBA_AC_Plano_Tarefas
              ),
              week
            }
          )
        );
      }
      if (repeated > 0) {
        parts.add(
          repeated == 1
            ? System.Label.LOBA_AC_Agendar_Repetido
            : String.format(
                System.Label.LOBA_AC_Agendar_Repetidos,
                new List<String>{ String.valueOf(repeated) }
              )
        );
      }
      if (past > 0) {
        parts.add(
          past == 1
            ? System.Label.LOBA_AC_Agendar_Passado
            : String.format(
                System.Label.LOBA_AC_Agendar_Passados,
                new List<String>{ String.valueOf(past) }
              )
        );
      }
      if (!failureTexts.isEmpty()) {
        parts.add(
          failureTexts.size() == 1
            ? String.format(
                System.Label.LOBA_AC_Agendar_Falhou,
                new List<String>{ failureTexts[0] }
              )
            : String.format(
                System.Label.LOBA_AC_Agendar_Falharam,
                new List<String>{
                  String.valueOf(failureTexts.size()),
                  failureTexts[0]
                }
              )
        );
      }
      // The plan's own Monday always finds this plan, even when it is not this week's.
      if (visits + taskCount > 0) {
        parts.add(
          String.format(
            System.Label.LOBA_AC_Agendar_Desfazer,
            new List<String>{ LOBA_AC_ApagarRegras.dayMonth(plan.inicio) }
          )
        );
      }
      return String.join(parts, ' ');
    }
  }

  private static String count(Integer value, String one, String many) {
    return String.format(
      value == 1 ? one : many,
      new List<String>{ String.valueOf(value) }
    );
  }
}
