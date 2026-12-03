/**
 * Agent action "LOBA Agendar semana" (Passo 6, task 5): after the rep's OK, puts the week plan in his calendar. Each
 * visit becomes an event (Lisbon time, 60 minutes, at the account's address, linked to the deal or to the prospect,
 * with the decision-maker); each call, WhatsApp or close to confirm becomes a task (its day, High priority for
 * alerts and priority groups 1–2). Every record carries the full why in its description and the plan's week in
 * LOBA_Plano_Semana__c, so "LOBA Anular plano" can take back exactly what the agent created.
 *
 * Practical rules: only a plan built today (the facts change daily); items whose time has passed are skipped;
 * items already created from this week's plan are not created again (a second "OK"); it only adds — nothing the rep
 * has is changed or deleted. User mode: the rep's own permissions and sharing. Creating a task or a meeting on a deal
 * with a risk alert gives the alert its next step (LOBA_RiskAlertCheck), so the alert ladder stops escalating it.
 *
 * @example
 * "OK, põe no calendário" (after "Organiza a minha semana") → plano = the plan JSON kept by the agent
 */
public with sharing class LOBA_AgendarSemana {
  private static final Integer VISIT_MINUTES = LOBA_PlaneadorSemana.VISIT_MINUTES;
  private static final String CALL_SUBTYPE = 'Call';
  private static final String TASK_SUBTYPE = 'Task';
  private static final String HIGH = 'High';
  private static final String NORMAL = 'Normal';

  /**
   * The plan the rep approved.
   */
  public class Request {
    @InvocableVariable(
      label='Plano'
      description='O plano da semana (JSON) devolvido por LOBA Planear semana e aprovado pelo comercial'
      required=true
    )
    public String plano;
  }

  /**
   * What was put in the calendar.
   */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso;
    @InvocableVariable(
      label='Erro'
      description='Mensagem para o comercial quando nada foi agendado'
    )
    public String erro;
    @InvocableVariable(
      label='Mensagem'
      description='O que ficou no calendário e nas tarefas, o que não foi criado e porquê, e como desfazer'
    )
    public String mensagem;
    @InvocableVariable(label='Visitas criadas')
    public Integer visitas;
    @InvocableVariable(label='Tarefas criadas')
    public Integer tarefas;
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
    label='LOBA Agendar semana'
    description='Põe no calendário do comercial o plano da semana que ele aprovou: uma visita (evento) por visita e uma tarefa por chamada, mensagem ou fecho a confirmar, com o motivo completo. Só cria, nunca altera nem apaga.'
    category='LOBA'
  )
  public static List<Response> agendar(List<Request> requests) {
    Date today = Date.today();
    Datetime now = Datetime.now();
    List<Batch> batches = new List<Batch>();
    Set<String> weeks = new Set<String>();
    Set<Id> accountIds = new Set<Id>();
    for (Request request : requests) {
      Batch batch = new Batch(request, today);
      batches.add(batch);
      if (batch.error == null) {
        weeks.add(batch.plan.semana);
        for (LOBA_PlanoSemana.Item item : batch.plan.itens) {
          accountIds.add(item.contaId);
        }
      }
    }
    Set<String> existing = existingKeys(weeks);
    Map<Id, Account> addresses = LOBA_CalendarSelector.selectAddresses(
      accountIds
    );
    Date nextStepLimit = today.addDays(LOBA_RiskAlertCheck.nextStepDays());
    List<SObject> records = new List<SObject>();
    for (Batch batch : batches) {
      if (batch.error == null) {
        batch.nextStepLimit = nextStepLimit;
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
    return responses;
  }

  /** Keys (subject, related record, day) of what the plans of these weeks already created. */
  private static Set<String> existingKeys(Set<String> weeks) {
    Set<String> keys = new Set<String>();
    if (weeks.isEmpty()) {
      return keys;
    }
    Id rep = UserInfo.getUserId();
    for (Event planned : LOBA_CalendarSelector.selectPlanEvents(rep, weeks)) {
      keys.add(key(planned.Subject, planned.WhatId, planned.ActivityDate));
    }
    for (Task planned : LOBA_CalendarSelector.selectPlanTasks(rep, weeks)) {
      keys.add(key(planned.Subject, planned.WhatId, planned.ActivityDate));
    }
    return keys;
  }

  private static String key(String subject, Id whatId, Date day) {
    return subject + '|' + whatId + '|' + day;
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

  // ─── One plan ────────────────────────────────────────────────────────

  /**
   * One plan: its records, and what happened to each item.
   */
  private class Batch {
    LOBA_PlanoSemana plan;
    String error;
    List<Event> events = new List<Event>();
    List<Task> tasks = new List<Task>();
    /** The plan item behind each event and each task, in the same order. */
    List<LOBA_PlanoSemana.Item> eventItems = new List<LOBA_PlanoSemana.Item>();
    List<LOBA_PlanoSemana.Item> taskItems = new List<LOBA_PlanoSemana.Item>();
    /** Accounts whose alert the new items treat, and those whose new items come too late for it. */
    List<String> alertAccounts = new List<String>();
    List<String> lateAlertAccounts = new List<String>();
    /** The last day a new item may be due and still treat an alert (LOBA_RiskAlertCheck.nextStepDays). */
    Date nextStepLimit;
    /** What was created, as the week status describes it, with the plan's own numbers (Response.itens). */
    List<LOBA_EstadoSemanaRegras.Item> created = new List<LOBA_EstadoSemanaRegras.Item>();
    Integer visits = 0;
    Integer taskCount = 0;
    Integer past = 0;
    Integer repeated = 0;
    List<String> failures = new List<String>();

    Batch(Request request, Date today) {
      if (String.isBlank(request.plano)) {
        error = 'Não tenho nenhum plano para agendar: pede primeiro o plano da semana.';
        return;
      }
      try {
        plan = LOBA_PlanoSemana.fromJson(request.plano);
      } catch (JSONException e) {
        error = 'O plano não é válido: pede um plano novo.';
        return;
      }
      if (plan.geradoEm != today) {
        error =
          'Este plano foi preparado ' +
          (plan.geradoEm == null
            ? 'noutro dia'
            : 'a ' +
              LOBA_OpportunityContextFormatter.formatDate(plan.geradoEm)) +
          ': pede um plano novo para usar os dados de hoje.';
      } else if (plan.itens.isEmpty()) {
        error = 'O plano não tem nada para agendar.';
      }
    }

    void build(
      Datetime now,
      Date today,
      Set<String> existing,
      Map<Id, Account> addresses
    ) {
      String footer =
        'Plano da ' +
        LOBA_PlanoSemanaTexto.weekLabel(plan) +
        ' · criado pelo Agente Comercial LOBA a ' +
        LOBA_OpportunityContextFormatter.formatDate(today) +
        '.';
      for (LOBA_PlanoSemana.Item item : plan.itens) {
        Id whatId = item.oportunidadeId ?? item.contaId;
        // A repeated item was created before, maybe before the alert: it is not claimed as the alert's next step.
        if (existing.contains(key(item.assunto, whatId, item.dia))) {
          repeated++;
          continue;
        }
        if (item.isVisit()) {
          Datetime starts = LOBA_DataHora.lisbon(
            item.dia,
            LOBA_DataHora.parseTime(item.hora)
          );
          if (starts < now) {
            past++;
            continue;
          }
          events.add(event(item, whatId, starts, addresses, footer));
          eventItems.add(item);
        } else {
          if (item.dia < today) {
            past++;
            continue;
          }
          tasks.add(task(item, whatId, footer));
          taskItems.add(item);
        }
      }
    }

    Event event(
      LOBA_PlanoSemana.Item item,
      Id whatId,
      Datetime starts,
      Map<Id, Account> addresses,
      String footer
    ) {
      return new Event(
        Subject = item.assunto.left(255),
        ActivityDateTime = starts,
        DurationInMinutes = VISIT_MINUTES,
        WhatId = whatId,
        WhoId = item.contactoId,
        Location = LOBA_CalendarSelector.addressOf(addresses.get(item.contaId)),
        Description = description(item, footer),
        ShowAs = 'Busy',
        LOBA_Plano_Semana__c = plan.semana
      );
    }

    Task task(LOBA_PlanoSemana.Item item, Id whatId, String footer) {
      return new Task(
        Subject = item.assunto.left(255),
        ActivityDate = item.dia,
        WhatId = whatId,
        WhoId = item.contactoId,
        Priority = item.alerta == true ||
          (item.grupo != null &&
          item.grupo <= LOBA_PlaneadorSemana.GROUP_ALERT)
          ? HIGH
          : NORMAL,
        TaskSubtype = item.tipo == LOBA_PlanoSemana.TYPE_CALL
          ? CALL_SUBTYPE
          : TASK_SUBTYPE,
        Description = description(item, footer),
        LOBA_Plano_Semana__c = plan.semana
      );
    }

    String description(LOBA_PlanoSemana.Item item, String footer) {
      String body = String.isNotBlank(item.detalhe)
        ? item.detalhe
        : item.motivo;
      return (String.isBlank(body) ? '' : body + '\n\n') + footer;
    }

    /** Counts one insert result against its plan item. */
    void record(
      Database.SaveResult result,
      LOBA_PlanoSemana.Item item,
      SObject inserted
    ) {
      if (!result.isSuccess()) {
        failures.add(item.assunto + ': ' + result.getErrors()[0].getMessage());
        return;
      }
      if (inserted instanceof Event) {
        visits++;
      } else {
        taskCount++;
      }
      created.add(listedItem(item, inserted));
      noteAlert(item);
    }

    /** The item as the week status lists it (POR_FAZER), numbered as the plan the rep read in the chat. */
    LOBA_EstadoSemanaRegras.Item listedItem(
      LOBA_PlanoSemana.Item item,
      SObject inserted
    ) {
      LOBA_EstadoSemanaRegras.Item listed = new LOBA_EstadoSemanaRegras.Item();
      listed.numero = item.numero;
      listed.estado = LOBA_EstadoSemanaRegras.POR_FAZER;
      listed.recordId = inserted.Id;
      listed.assunto = item.assunto;
      listed.cliente = item.oportunidade ?? item.conta;
      if (inserted instanceof Event) {
        Datetime starts = ((Event) inserted).ActivityDateTime;
        listed.tipo = LOBA_EstadoSemanaRegras.TIPO_REUNIAO;
        listed.quando = starts;
        listed.dia = starts.date();
      } else {
        listed.tipo = LOBA_EstadoSemanaRegras.TIPO_TAREFA;
        listed.dia = item.dia;
      }
      return listed;
    }

    /** LOBA_RiskAlertCheck treats an alert with a new task or meeting on the deal due within «Próximo passo (dias)». */
    void noteAlert(LOBA_PlanoSemana.Item item) {
      if (item?.alerta != true || item.oportunidadeId == null) {
        return;
      }
      List<String> accounts = item.dia <= nextStepLimit
        ? alertAccounts
        : lateAlertAccounts;
      if (!accounts.contains(item.conta)) {
        accounts.add(item.conta);
      }
    }

    Response response() {
      Response response = new Response();
      response.visitas = visits;
      response.tarefas = taskCount;
      if (error != null) {
        response.sucesso = false;
        response.erro = error;
        return response;
      }
      if (visits + taskCount == 0 && !failures.isEmpty()) {
        response.sucesso = false;
        response.erro = 'Não consegui agendar: ' + failures[0];
        return response;
      }
      response.sucesso = true;
      response.mensagem = message();
      response.itens = created.isEmpty() ? '' : JSON.serialize(created);
      return response;
    }

    String message() {
      List<String> parts = new List<String>();
      if (visits + taskCount == 0) {
        parts.add(
          'Nada novo para agendar da ' +
            LOBA_PlanoSemanaTexto.weekLabel(plan) +
            '.'
        );
      } else {
        parts.add(
          'Agendei ' +
            count(visits, 'visita', 'visitas') +
            ' e ' +
            count(taskCount, 'tarefa', 'tarefas') +
            ' da ' +
            LOBA_PlanoSemanaTexto.weekLabel(plan) +
            ': as visitas estão no teu Calendário e as tarefas nas tuas Tarefas, cada uma com o motivo completo.'
        );
      }
      if (!alertAccounts.isEmpty()) {
        parts.add(
          'As oportunidades com alerta (' +
            String.join(alertAccounts, ', ') +
            ') ficam com próximo passo marcado: o alerta deixa de escalar.'
        );
      }
      List<String> late = new List<String>();
      for (String account : lateAlertAccounts) {
        if (!alertAccounts.contains(account)) {
          late.add(account);
        }
      }
      if (!late.isEmpty()) {
        parts.add(
          'Nas oportunidades com alerta (' +
            String.join(late, ', ') +
            ') o que agendei fica para depois de ' +
            LOBA_OpportunityContextFormatter.formatDate(nextStepLimit).left(5) +
            ': para o alerta ficar tratado, marca um contacto até lá.'
        );
      }
      if (repeated > 0) {
        parts.add(
          repeated == 1
            ? '1 item já estava agendado e não o repeti.'
            : repeated + ' itens já estavam agendados e não os repeti.'
        );
      }
      if (past > 0) {
        parts.add(
          past == 1
            ? '1 item já tinha passado e não foi agendado.'
            : past + ' itens já tinham passado e não foram agendados.'
        );
      }
      if (!failures.isEmpty()) {
        parts.add(
          (failures.size() == 1
              ? '1 item não foi criado: '
              : failures.size() + ' itens não foram criados, por exemplo: ') +
            failures[0] +
            '.'
        );
      }
      // The plan's own Monday always finds this plan, even when it is not this week's (on a Friday it is next week's).
      if (visits + taskCount > 0) {
        parts.add(
          'Para desfazer, diz «anula o plano da semana de ' +
            LOBA_OpportunityContextFormatter.formatDate(plan.inicio).left(5) +
            '».'
        );
      }
      return String.join(parts, ' ');
    }
  }

  private static String count(Integer value, String one, String many) {
    return value + ' ' + (value == 1 ? one : many);
  }
}
