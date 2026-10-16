/**
 * Agent action "LOBA Planear semana" (Passo 6): the rep's week plan, built from the org and saved nowhere. It
 * returns the plan as text for the rep (numbered) and as JSON for "LOBA Agendar semana", which creates the events and
 * tasks only after the rep's OK. Given the previous plan and item numbers ("3, 7"), it takes those items out instead.
 *
 * Week: Monday to Friday of the current week, from today; from Friday on, or when asked, the next week; or the week
 * of the day asked for. The rules are in LOBA_PlaneadorSemana. Everything is read in user mode, so the plan holds only what the
 * rep may see.
 *
 * @example
 * "Organiza a minha semana por prioridade" → no inputs
 * "Tira a 3 e a 7" → remover "3, 7", planoAnterior = the plan JSON returned before
 */
public with sharing class LOBA_PlanearSemana {
  private static final String ESTABLISHMENT = 'LOBA_Estabelecimento';
  private static final String ALERT_OPEN = 'Por tratar';
  private static final String LISBON = 'Europe/Lisbon';
  private static final Integer PURCHASE_DAYS = 365;
  /** Fridays (index 4) and weekends plan the next week. */
  private static final Integer FIRST_DAY_OF_NEXT_WEEK = 4;

  /**
   * Which week, or which items to take out of the previous plan.
   */
  public class Request {
    /** Text, not Date: the agent sends "" for "no day", which an Apex Date input refuses. */
    @InvocableVariable(
      label='Dia da semana'
      description='Um dia da semana a planear (AAAA-MM-DD); vazio para esta semana (a partir de sexta, a próxima)'
    )
    public String inicio;
    @InvocableVariable(
      label='Próxima semana'
      description='Verdadeiro para planear a próxima semana (segunda a sexta), sem indicar um dia'
    )
    public Boolean proximaSemana;
    @InvocableVariable(
      label='Remover'
      description='Números dos itens a tirar do plano anterior, por exemplo "3, 7"; vazio para um plano novo'
    )
    public String remover;
    @InvocableVariable(
      label='Plano anterior'
      description='O plano (JSON) devolvido antes por esta ação, para lhe tirar itens'
    )
    public String planoAnterior;
  }

  /**
   * The plan.
   */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso;
    @InvocableVariable(
      label='Erro'
      description='Mensagem para o comercial quando não há plano'
    )
    public String erro;
    @InvocableVariable(
      label='Resumo'
      description='O plano por dia: visitas numeradas com hora e motivo, depois as tarefas'
    )
    public String resumo;
    @InvocableVariable(
      label='Plano'
      description='O plano em JSON, para ajustar ou agendar depois do OK do comercial'
    )
    public String plano;
    @InvocableVariable(label='Visitas')
    public Integer visitas;
    @InvocableVariable(label='Tarefas')
    public Integer tarefas;
  }

  /**
   * Builds or adjusts the week plan of the running user.
   * @param requests Week, or items to take out of a previous plan
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA Planear semana'
    description='Prepara o plano da semana do comercial sem gravar nada: visitas por região e tarefas pelo canal preferido do decisor, por prioridade de risco, com estabelecimentos semelhantes e perto para preencher as visitas. Também tira itens de um plano anterior.'
    category='LOBA'
  )
  public static List<Response> planear(List<Request> requests) {
    Date today = Date.today();
    Datetime now = Datetime.now();
    List<Week> weeks = new List<Week>();
    Date fromDate;
    Date toDate;
    for (Request request : requests) {
      Week week = String.isBlank(request.remover)
        ? weekFor(request, today)
        : null;
      weeks.add(week);
      if (week != null && week.error == null) {
        fromDate = fromDate == null ||
          week.firstDay < fromDate
          ? week.firstDay
          : fromDate;
        toDate = toDate == null ||
          week.lastDay > toDate
          ? week.lastDay
          : toDate;
      }
    }
    Facts facts;
    String loadError;
    if (fromDate != null) {
      try {
        facts = new Facts(fromDate, toDate, today);
      } catch (QueryException e) {
        loadError = 'Não foi possível preparar o plano: ' + e.getMessage();
      } catch (LOBA_OpportunityContextService.ContextException e) {
        loadError = 'Não foi possível preparar o plano: ' + e.getMessage();
      }
    }
    List<Response> responses = new List<Response>();
    for (Integer i = 0; i < requests.size(); i++) {
      Week week = weeks[i];
      if (week == null) {
        responses.add(adjust(requests[i]));
      } else if (week.error != null || loadError != null) {
        responses.add(failure(week.error ?? loadError));
      } else {
        responses.add(
          success(LOBA_PlaneadorSemana.plan(facts.inputFor(week, now)))
        );
      }
    }
    return responses;
  }

  // ─── Week ────────────────────────────────────────────────────────────

  /** The week of a request, or an error when its day can't be read. */
  private static Week weekFor(Request request, Date today) {
    Date requested;
    try {
      requested = dayOf(request.inicio);
    } catch (TypeException e) {
      Week week = new Week();
      week.error =
        'Não percebi o dia "' +
        request.inicio +
        '": indica-o como 2026-10-19 ou 19/10/2026.';
      return week;
    }
    return weekOf(requested, request.proximaSemana, today);
  }

  /**
   * A day from the agent's text: "2026-10-19" (also with a time after it) or "19/10/2026".
   * @param text The day as text
   * @return The day; null when the text is blank
   * @throws TypeException when the text is not a day
   */
  @TestVisible
  private static Date dayOf(String text) {
    if (String.isBlank(text)) {
      return null;
    }
    String value = text.trim();
    Matcher iso = Pattern.compile('^(\\d{4})-(\\d{1,2})-(\\d{1,2})')
      .matcher(value);
    if (iso.find()) {
      return validDay(iso.group(1), iso.group(2), iso.group(3), text);
    }
    Matcher portuguese = Pattern.compile('^(\\d{1,2})/(\\d{1,2})/(\\d{4})$')
      .matcher(value);
    if (portuguese.find()) {
      return validDay(
        portuguese.group(3),
        portuguese.group(2),
        portuguese.group(1),
        text
      );
    }
    throw new TypeException('Not a day: ' + text);
  }

  private static Date validDay(
    String year,
    String month,
    String day,
    String text
  ) {
    Integer y = Integer.valueOf(year);
    Integer m = Integer.valueOf(month);
    Integer d = Integer.valueOf(day);
    if (m < 1 || m > 12 || d < 1 || d > Date.daysInMonth(y, m)) {
      throw new TypeException('Not a day: ' + text);
    }
    return Date.newInstance(y, m, d);
  }

  /**
   * The days to plan for a requested day.
   * @param requested A day of the week asked for; null for this week (the next one from Friday on)
   * @param nextWeek True for next week when no day is asked for
   * @param today Today
   * @return First and last day, or an error when the week is over
   */
  @TestVisible
  private static Week weekOf(Date requested, Boolean nextWeek, Date today) {
    Date monday = LOBA_PlanoSemana.mondayOf(requested ?? today);
    if (
      requested == null &&
      (nextWeek == true ||
      LOBA_PlanoSemana.weekdayIndex(today) >= FIRST_DAY_OF_NEXT_WEEK)
    ) {
      monday = monday.addDays(7);
    }
    Week week = new Week();
    week.lastDay = monday.addDays(4);
    week.firstDay = monday < today ? today : monday;
    if (week.lastDay < today) {
      week.error =
        'A semana de ' +
        LOBA_OpportunityContextFormatter.formatDate(monday) +
        ' já passou: escolhe esta semana ou uma seguinte.';
    }
    return week;
  }

  /**
   * Days to plan.
   */
  @TestVisible
  private class Week {
    @TestVisible
    Date firstDay;
    @TestVisible
    Date lastDay;
    @TestVisible
    String error;
  }

  // ─── Adjust ──────────────────────────────────────────────────────────

  private static Response adjust(Request request) {
    if (String.isBlank(request.planoAnterior)) {
      return failure(
        'Não tenho o plano anterior para ajustar: pede um plano novo.'
      );
    }
    LOBA_PlanoSemana plan;
    try {
      plan = LOBA_PlanoSemana.fromJson(request.planoAnterior);
    } catch (JSONException e) {
      return failure(
        'O plano anterior não é válido: pede um plano novo. (' +
          e.getMessage() +
          ')'
      );
    }
    Set<Integer> numbers = numbersIn(request.remover);
    if (numbers.isEmpty()) {
      return failure(
        'Indica os números dos itens a tirar, por exemplo "3, 7".'
      );
    }
    List<Integer> unknown = plan.unknownNumbers(numbers);
    if (!unknown.isEmpty()) {
      return failure(
        'O plano não tem ' +
          (unknown.size() == 1 ? 'o item ' : 'os itens ') +
          String.join(unknown, ', ') +
          '. Tem ' +
          plan.itens.size() +
          ' itens.'
      );
    }
    plan.remove(numbers);
    return success(plan);
  }

  /** The whole numbers in a text ("3, 7 e 10" → 3, 7, 10). */
  @TestVisible
  private static Set<Integer> numbersIn(String text) {
    Set<Integer> numbers = new Set<Integer>();
    Matcher digits = Pattern.compile('\\d+').matcher(text ?? '');
    while (digits.find()) {
      numbers.add(Integer.valueOf(digits.group()));
    }
    return numbers;
  }

  private static Response success(LOBA_PlanoSemana plan) {
    Response response = new Response();
    response.sucesso = true;
    response.resumo = LOBA_PlanoSemanaTexto.summary(plan);
    response.plano = plan.toJson();
    response.visitas = plan.visits();
    response.tarefas = plan.tasks();
    return response;
  }

  private static Response failure(String message) {
    Response response = new Response();
    response.sucesso = false;
    response.erro = message;
    return response;
  }

  // ─── Facts ───────────────────────────────────────────────────────────

  /**
   * What the plan reads, loaded once for all requests: the rep's open deals with risk and alert, his
   * establishments that may be visited as prospects, his events and the deals' open tasks, and the holidays.
   */
  private class Facts {
    List<LOBA_PlanoSemanaFactos.Deal> deals = new List<LOBA_PlanoSemanaFactos.Deal>();
    List<LOBA_PlanoSemanaFactos.Prospect> prospects = new List<LOBA_PlanoSemanaFactos.Prospect>();
    List<Event> events = new List<Event>();
    Map<Id, List<Date>> plannedDates = new Map<Id, List<Date>>();
    Map<Date, String> holidays;

    Facts(Date fromDate, Date toDate, Date today) {
      Id rep = UserInfo.getUserId();
      Set<Id> opportunityIds = LOBA_AgentSelector.selectOwnedOpenOpportunityIds(
        rep,
        null
      );
      Map<Id, LOBA_OpportunityContext> contexts = opportunityIds.isEmpty()
        ? new Map<Id, LOBA_OpportunityContext>()
        : LOBA_OpportunityContextService.getContexts(opportunityIds);
      Set<Id> dealAccountIds = new Set<Id>();
      for (LOBA_OpportunityContext context : contexts.values()) {
        dealAccountIds.add(context.accountId);
      }
      Map<Id, Account> accounts = new Map<Id, Account>(
        LOBA_AgentSelector.selectPlanAccounts(rep, dealAccountIds)
      );
      loadDeals(contexts, accounts);
      loadProspects(accounts, dealAccountIds, rep, today);
      this.events = LOBA_AgentSelector.selectEvents(rep, fromDate, toDate);
      for (Event meeting : this.events) {
        addPlanned(meeting.WhatId, meeting.ActivityDate);
      }
      for (
        Task open : LOBA_AgentSelector.selectOpenTasks(
          rep,
          opportunityIds,
          fromDate,
          toDate
        )
      ) {
        addPlanned(open.WhatId, open.ActivityDate);
      }
      this.holidays = LOBA_Feriados.holidays(fromDate, toDate);
    }

    void loadDeals(
      Map<Id, LOBA_OpportunityContext> contexts,
      Map<Id, Account> accounts
    ) {
      LOBA_RiskRules rules = LOBA_RiskRules.load();
      Map<Id, LOBA_Alerta__c> alerts = LOBA_AgentSelector.selectLatestAlerts(
        contexts.keySet()
      );
      for (LOBA_OpportunityContext context : contexts.values()) {
        LOBA_RiskScoringService.Result risk = LOBA_RiskScoringService.score(
          context,
          rules
        );
        LOBA_Alerta__c alert = alerts.get(context.opportunityId);
        deals.add(deal(context, risk, alert, accounts.get(context.accountId)));
      }
    }

    void loadProspects(
      Map<Id, Account> accounts,
      Set<Id> dealAccountIds,
      Id rep,
      Date today
    ) {
      Set<Id> ownedIds = new Set<Id>();
      for (Account record : accounts.values()) {
        if (
          record.OwnerId == rep &&
          record.RecordType.DeveloperName == ESTABLISHMENT &&
          !dealAccountIds.contains(record.Id)
        ) {
          ownedIds.add(record.Id);
        }
      }
      Set<Id> excluded = new Set<Id>();
      for (
        Opportunity open : LOBA_AgentSelector.selectOpenOpportunities(ownedIds)
      ) {
        excluded.add(open.AccountId);
      }
      for (
        Opportunity won : LOBA_AgentSelector.selectWonSince(
          ownedIds,
          today.addDays(-PURCHASE_DAYS)
        )
      ) {
        excluded.add(won.AccountId);
      }
      for (Id accountId : ownedIds) {
        if (!excluded.contains(accountId)) {
          prospects.add(prospect(accounts.get(accountId), today));
        }
      }
    }

    void addPlanned(Id whatId, Date day) {
      if (whatId == null || day == null) {
        return;
      }
      if (!plannedDates.containsKey(whatId)) {
        plannedDates.put(whatId, new List<Date>());
      }
      plannedDates.get(whatId).add(day);
    }

    /** The planner input for one week. */
    LOBA_PlanoSemanaFactos.Input inputFor(Week week, Datetime now) {
      LOBA_PlanoSemanaFactos.Input input = new LOBA_PlanoSemanaFactos.Input();
      input.firstDay = week.firstDay;
      input.lastDay = week.lastDay;
      input.now = now;
      input.deals = deals;
      input.prospects = prospects;
      for (Event meeting : events) {
        if (
          meeting.ActivityDate >= week.firstDay &&
          meeting.ActivityDate <= week.lastDay
        ) {
          input.busy.add(busy(meeting));
        }
      }
      for (Id whatId : plannedDates.keySet()) {
        for (Date day : plannedDates.get(whatId)) {
          if (day >= week.firstDay && day <= week.lastDay) {
            input.alreadyPlanned.add(whatId);
          }
        }
      }
      for (Date day : holidays.keySet()) {
        if (day >= week.firstDay && day <= week.lastDay) {
          input.holidays.put(day, holidays.get(day));
        }
      }
      return input;
    }
  }

  // ─── Mapping ─────────────────────────────────────────────────────────

  private static LOBA_PlanoSemanaFactos.Deal deal(
    LOBA_OpportunityContext context,
    LOBA_RiskScoringService.Result risk,
    LOBA_Alerta__c alert,
    Account record
  ) {
    LOBA_PlanoSemanaFactos.Deal deal = new LOBA_PlanoSemanaFactos.Deal();
    deal.opportunityId = context.opportunityId;
    deal.name = context.name;
    deal.accountId = context.accountId;
    deal.accountName = context.accountName;
    deal.amount = context.amount;
    deal.closeDate = context.closeDate;
    deal.stage = context.stage;
    deal.riskLevel = risk.level;
    deal.riskLabel = LOBA_PicklistLabels.labelOf(
      Opportunity.LOBA_Risco_Nivel__c,
      risk.level
    );
    deal.riskScore = risk.score;
    deal.riskReason = risk.reasons == null || risk.reasons.isEmpty()
      ? null
      : risk.reasons[0];
    deal.alertOpen = alert != null && alert.LOBA_Estado__c == ALERT_OPEN;
    deal.alertEscalated = deal.alertOpen && alert.LOBA_Escalado_Em__c != null;
    if (context.decisionMaker != null) {
      deal.contactId = context.decisionMaker.contactId;
      deal.contactName = context.decisionMaker.name;
      deal.channel = context.decisionMaker.preferredChannel;
    }
    if (record != null) {
      deal.parentId = record.ParentId;
      deal.region = record.LOBA_Regiao__c;
      deal.regionLabel = LOBA_PicklistLabels.labelOf(
        Account.LOBA_Regiao__c,
        record.LOBA_Regiao__c
      );
      deal.category = record.LOBA_Categoria__c;
      deal.establishmentType = record.LOBA_Tipo_Estabelecimento__c;
      deal.place = place(record);
    }
    return deal;
  }

  private static LOBA_PlanoSemanaFactos.Prospect prospect(
    Account record,
    Date today
  ) {
    LOBA_PlanoSemanaFactos.Prospect prospect = new LOBA_PlanoSemanaFactos.Prospect();
    prospect.accountId = record.Id;
    prospect.name = record.Name;
    prospect.parentId = record.ParentId;
    prospect.regionLabel = LOBA_PicklistLabels.labelOf(
      Account.LOBA_Regiao__c,
      record.LOBA_Regiao__c
    );
    prospect.category = record.LOBA_Categoria__c;
    prospect.establishmentType = record.LOBA_Tipo_Estabelecimento__c;
    prospect.description = description(record);
    prospect.potential = record.LOBA_Potencial__c;
    prospect.place = place(record);
    prospect.signals = LOBA_SinaisConta.signals(record, today);
    return prospect;
  }

  /** "Hotel 4 estrelas", or just the type when there are no stars. */
  private static String description(Account record) {
    String type = LOBA_PicklistLabels.labelOf(
      Account.LOBA_Tipo_Estabelecimento__c,
      record.LOBA_Tipo_Estabelecimento__c
    );
    String stars = record.LOBA_Classificacao__c;
    if (String.isBlank(stars) || stars.startsWith('Sem')) {
      return type;
    }
    return type +
      ' ' +
      LOBA_PicklistLabels.labelOf(Account.LOBA_Classificacao__c, stars);
  }

  private static Location place(Account record) {
    return record.BillingLatitude == null ||
      record.BillingLongitude == null
      ? null
      : Location.newInstance(record.BillingLatitude, record.BillingLongitude);
  }

  /** An event as a busy period; an all-day event takes the whole day, Lisbon time. */
  private static LOBA_PlanoSemanaFactos.Busy busy(Event meeting) {
    if (meeting.IsAllDayEvent || meeting.StartDateTime == null) {
      Datetime midnight = Datetime.newInstanceGmt(
        meeting.ActivityDate,
        Time.newInstance(0, 0, 0, 0)
      );
      Datetime starts = midnight.addSeconds(
        -TimeZone.getTimeZone(LISBON).getOffset(midnight) / 1000
      );
      return new LOBA_PlanoSemanaFactos.Busy(starts, starts.addDays(1));
    }
    return new LOBA_PlanoSemanaFactos.Busy(
      meeting.StartDateTime,
      meeting.EndDateTime ?? meeting.StartDateTime.addHours(1)
    );
  }
}
