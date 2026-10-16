/**
 * Rules of the Agente Comercial's week plan (Passo 6; docs/passo6/agente-comercial-design.md, "Week plan rules",
 * with the visit rule decided by Fábio on 2026-10-16: every Alto deal gets a visit, whatever the channel).
 *
 * - Deals: Alto and Médio, plus Baixo closing by Friday; deals that already have a task or meeting that week are left
 *   out. Priority groups 1 Alto with escalated alert, 2 Alto with alert Por tratar, 3 other Alto, 4 Médio, 5 Baixo
 *   closing; inside a group, higher amount, then nearer close date.
 * - Visit or task: Alto, a decision-maker who prefers Presencial, or a project in Levantamento técnico → visit, never
 *   on the islands; otherwise a WhatsApp task (WhatsApp) or a call task (Telefone, Email, none); group 5 →
 *   "Confirmar fecho".
 * - Visits: one region per day, days in priority order; 3 per day, a 4th only when the region has more must-visits;
 *   slots 10:00, 11:30, 14:30, 16:30 Lisbon, skipping busy and past slots and holidays. Visits that don't fit
 *   become a call to book them. Free slots (up to 3 visits a day) go to nearby prospects (LOBA_ProspectosPerto).
 * - Tasks: groups 1–2 on the first day, group 3 on the second, the rest spread over the following days; "Confirmar
 *   fecho" by the close date; at most 6 a day.
 *
 * Pure logic: LOBA_PlanearSemana loads the facts, LOBA_PlanoSemanaMotivos words the items. Same input, same plan.
 */
public with sharing class LOBA_PlaneadorSemana {
  /** Visit start times, Lisbon. */
  public static final List<String> SLOTS = new List<String>{
    '10:00',
    '11:30',
    '14:30',
    '16:30'
  };
  public static final Integer VISIT_MINUTES = 60;
  public static final Integer VISITS_PER_DAY = 3;
  public static final Integer MAX_VISITS_PER_DAY = 4;
  public static final Integer MAX_TASKS_PER_DAY = 6;
  public static final Integer GROUP_ESCALATED = 1;
  public static final Integer GROUP_ALERT = 2;
  public static final Integer GROUP_HIGH = 3;
  public static final Integer GROUP_MEDIUM = 4;
  public static final Integer GROUP_CLOSING = 5;
  public static final Integer GROUP_PROSPECT = 6;
  /** LOBA_Regiao__c values never visited in a normal week. */
  public static final Set<String> ISLANDS = new Set<String>{
    'RA Acores',
    'RA Madeira'
  };
  /** Stage of a project's site survey: always a visit. */
  public static final String SURVEY_STAGE = 'Levantamento técnico';
  /** LOBA_Canal_Preferido__c values. */
  public static final String CHANNEL_IN_PERSON = 'Presencial';
  public static final String CHANNEL_PHONE = 'Telefone';
  public static final String CHANNEL_WHATSAPP = 'WhatsApp';
  public static final String CHANNEL_EMAIL = 'Email';

  private static final String HIGH = 'Alto';
  private static final String MEDIUM = 'Medio';

  private LOBA_PlaneadorSemana() {
    // Static methods only.
  }

  // ─── Plan ────────────────────────────────────────────────────────────

  /**
   * Builds the week plan.
   * @param input Facts
   * @return The plan, items numbered in reading order (by day; visits by time, then tasks by priority)
   */
  public static LOBA_PlanoSemana plan(LOBA_PlanoSemanaFactos.Input input) {
    LOBA_PlanoSemana plan = new LOBA_PlanoSemana();
    plan.semana = LOBA_PlanoSemana.isoWeek(input.firstDay);
    plan.inicio = input.firstDay;
    plan.fim = input.lastDay;
    plan.geradoEm = input.now == null ? input.firstDay : input.now.date();
    List<Date> days = workingDays(input, plan);
    if (days.isEmpty()) {
      return plan;
    }
    Week week = new Week(input, days, mustVisitsByRegion(input));
    List<Entry> tasks = new List<Entry>();
    for (Entry entry : entries(input, plan)) {
      if (entry.visit && !week.placeVisit(entry)) {
        entry.visit = false;
        entry.bookVisit = true;
      }
      if (!entry.visit) {
        tasks.add(entry);
      }
    }
    week.fillProspects(input.prospects);
    week.placeTasks(tasks, plan);
    plan.itens = week.items();
    plan.renumber();
    return plan;
  }

  /** Weekdays between firstDay and lastDay that are not holidays; the holidays go into the plan. */
  private static List<Date> workingDays(
    LOBA_PlanoSemanaFactos.Input input,
    LOBA_PlanoSemana plan
  ) {
    List<Date> days = new List<Date>();
    for (
      Date day = input.firstDay; day <= input.lastDay; day = day.addDays(1)
    ) {
      if (LOBA_PlanoSemana.weekdayIndex(day) > 4) {
        continue;
      }
      if (input.holidays.containsKey(day)) {
        LOBA_PlanoSemana.Feriado holiday = new LOBA_PlanoSemana.Feriado();
        holiday.dia = day;
        holiday.nome = input.holidays.get(day);
        plan.feriados.add(holiday);
      } else {
        days.add(day);
      }
    }
    return days;
  }

  /** The deals in the plan, in priority order. */
  private static List<Entry> entries(
    LOBA_PlanoSemanaFactos.Input input,
    LOBA_PlanoSemana plan
  ) {
    List<Entry> entries = new List<Entry>();
    for (LOBA_PlanoSemanaFactos.Deal deal : input.deals) {
      Integer priority = groupOf(deal, input.lastDay);
      if (priority == null) {
        continue;
      }
      if (input.alreadyPlanned.contains(deal.opportunityId)) {
        if (!plan.jaMarcadas.contains(deal.accountName)) {
          plan.jaMarcadas.add(deal.accountName);
        }
        continue;
      }
      entries.add(new Entry(deal, priority, input.firstDay, plan.geradoEm));
    }
    entries.sort(new EntryOrder());
    return entries;
  }

  /**
   * Priority group of a deal.
   * @param deal The deal
   * @param lastDay Friday of the plan
   * @return 1 to 5; null when the deal stays out of the plan
   */
  @TestVisible
  private static Integer groupOf(
    LOBA_PlanoSemanaFactos.Deal deal,
    Date lastDay
  ) {
    if (deal.riskLevel == HIGH) {
      if (deal.alertEscalated == true) {
        return GROUP_ESCALATED;
      }
      return deal.alertOpen == true ? GROUP_ALERT : GROUP_HIGH;
    }
    if (deal.riskLevel == MEDIUM) {
      return GROUP_MEDIUM;
    }
    if (deal.closeDate != null && deal.closeDate <= lastDay) {
      return GROUP_CLOSING;
    }
    return null;
  }

  /** Visits each region must have, to allow a 4th visit on its day. */
  private static Map<String, Integer> mustVisitsByRegion(
    LOBA_PlanoSemanaFactos.Input input
  ) {
    Map<String, Integer> counts = new Map<String, Integer>();
    for (LOBA_PlanoSemanaFactos.Deal deal : input.deals) {
      Integer priority = groupOf(deal, input.lastDay);
      if (
        priority != null &&
        !input.alreadyPlanned.contains(deal.opportunityId) &&
        needsVisit(deal, priority)
      ) {
        String key = regionKey(deal.region);
        counts.put(key, (counts.get(key) ?? 0) + 1);
      }
    }
    return counts;
  }

  /**
   * Whether a deal gets a visit (else a task).
   * @param deal The deal
   * @param priority Its group
   * @return True for a visit
   */
  @TestVisible
  private static Boolean needsVisit(
    LOBA_PlanoSemanaFactos.Deal deal,
    Integer priority
  ) {
    if (ISLANDS.contains(deal.region) || priority == GROUP_CLOSING) {
      return false;
    }
    return deal.riskLevel == HIGH ||
      deal.channel == CHANNEL_IN_PERSON ||
      deal.stage == SURVEY_STAGE;
  }

  private static String regionKey(String region) {
    return region ?? '';
  }

  /**
   * Start of a slot on a day, Lisbon time.
   * @param day The day
   * @param slot "HH:mm"
   * @return The instant
   */
  @TestVisible
  private static Datetime slotStart(Date day, String slot) {
    return LOBA_DataHora.lisbon(
      day,
      Time.newInstance(
        Integer.valueOf(slot.left(2)),
        Integer.valueOf(slot.right(2)),
        0,
        0
      )
    );
  }

  // ─── One deal in the plan ────────────────────────────────────────────

  /**
   * A deal with its group and what it gets.
   */
  private class Entry {
    LOBA_PlanoSemanaFactos.Deal deal;
    Integer priority;
    Boolean visit;
    /** A visit that did not fit: a call to book it. */
    Boolean bookVisit = false;
    Date firstDay;
    /** Day the plan is built. */
    Date today;

    Entry(
      LOBA_PlanoSemanaFactos.Deal deal,
      Integer priority,
      Date firstDay,
      Date today
    ) {
      this.deal = deal;
      this.priority = priority;
      this.visit = needsVisit(deal, priority);
      this.firstDay = firstDay;
      this.today = today;
    }

    String taskType() {
      if (priority == GROUP_CLOSING) {
        return LOBA_PlanoSemana.TYPE_CONFIRM_CLOSE;
      }
      return deal.channel == CHANNEL_WHATSAPP && !bookVisit
        ? LOBA_PlanoSemana.TYPE_WHATSAPP
        : LOBA_PlanoSemana.TYPE_CALL;
    }

    LOBA_PlanoSemana.Item visitItem(Date day, String slot) {
      LOBA_PlanoSemana.Item item = baseItem(day);
      item.tipo = LOBA_PlanoSemana.TYPE_VISIT;
      item.hora = slot;
      item.assunto = LOBA_PlanoSemanaMotivos.visitSubject(deal);
      item.motivo = LOBA_PlanoSemanaMotivos.visitReason(deal, priority);
      item.detalhe = LOBA_PlanoSemanaMotivos.detail(
        deal,
        priority,
        true,
        false,
        firstDay,
        today
      );
      return item;
    }

    LOBA_PlanoSemana.Item taskItem(Date day) {
      LOBA_PlanoSemana.Item item = baseItem(day);
      item.tipo = taskType();
      item.assunto = LOBA_PlanoSemanaMotivos.taskSubject(
        deal,
        item.tipo,
        bookVisit
      );
      item.motivo = LOBA_PlanoSemanaMotivos.taskReason(
        deal,
        priority,
        bookVisit,
        firstDay,
        today
      );
      item.detalhe = LOBA_PlanoSemanaMotivos.detail(
        deal,
        priority,
        false,
        bookVisit,
        firstDay,
        today
      );
      return item;
    }

    LOBA_PlanoSemana.Item baseItem(Date day) {
      LOBA_PlanoSemana.Item item = new LOBA_PlanoSemana.Item();
      item.dia = day;
      item.grupo = priority;
      item.prospecao = false;
      item.oportunidadeId = deal.opportunityId;
      item.oportunidade = deal.name;
      item.contaId = deal.accountId;
      item.conta = deal.accountName;
      item.regiao = deal.regionLabel;
      item.contactoId = deal.contactId;
      item.contacto = deal.contactName;
      item.alerta = deal.alertOpen == true;
      return item;
    }
  }

  /**
   * Priority order: group, higher amount, nearer close date, name.
   */
  private class EntryOrder implements Comparator<Entry> {
    /**
     * @param left One entry
     * @param right Another entry
     * @return Negative when left comes first
     */
    public Integer compare(Entry left, Entry right) {
      if (left.priority != right.priority) {
        return left.priority - right.priority;
      }
      Decimal leftAmount = left.deal.amount ?? -1;
      Decimal rightAmount = right.deal.amount ?? -1;
      if (leftAmount != rightAmount) {
        return leftAmount > rightAmount ? -1 : 1;
      }
      Date farAway = Date.newInstance(4000, 1, 1);
      Date leftClose = left.deal.closeDate ?? farAway;
      Date rightClose = right.deal.closeDate ?? farAway;
      if (leftClose != rightClose) {
        return leftClose < rightClose ? -1 : 1;
      }
      return (left.deal.name ?? '').compareTo(right.deal.name ?? '');
    }
  }

  // ─── The week ────────────────────────────────────────────────────────

  /**
   * Days, their region and visit slots, and the tasks of each day.
   */
  private class Week {
    LOBA_PlanoSemanaFactos.Input input;
    List<Date> days;
    Map<String, Integer> mustVisits;
    Map<Date, WorkDay> byDate = new Map<Date, WorkDay>();

    Week(
      LOBA_PlanoSemanaFactos.Input input,
      List<Date> days,
      Map<String, Integer> mustVisits
    ) {
      this.input = input;
      this.days = days;
      this.mustVisits = mustVisits;
      for (Date day : days) {
        byDate.put(day, new WorkDay(day, freeSlots(day)));
      }
    }

    /** Slots not in the past and not overlapping an event. */
    List<String> freeSlots(Date day) {
      List<String> free = new List<String>();
      for (String slot : SLOTS) {
        Datetime starts = slotStart(day, slot);
        Datetime ends = starts.addMinutes(VISIT_MINUTES);
        Boolean taken = input.now != null && starts < input.now;
        for (LOBA_PlanoSemanaFactos.Busy period : input.busy) {
          taken = taken || (period.starts < ends && period.ends > starts);
        }
        if (!taken) {
          free.add(slot);
        }
      }
      return free;
    }

    /** Puts a deal visit on its region's day, or on the next free day; false when no day can take it. */
    Boolean placeVisit(Entry entry) {
      String region = regionKey(entry.deal.region);
      for (Date workDate : days) {
        WorkDay day = byDate.get(workDate);
        if (day.region == region && day.hasRoom()) {
          day.deals.add(entry);
          return true;
        }
      }
      for (Date workDate : days) {
        WorkDay day = byDate.get(workDate);
        if (day.region == null && !day.free.isEmpty()) {
          day.region = region;
          day.capacity = Math.min(
            day.free.size(),
            (mustVisits.get(region) ?? 0) > VISITS_PER_DAY
              ? MAX_VISITS_PER_DAY
              : VISITS_PER_DAY
          );
          day.deals.add(entry);
          return true;
        }
      }
      return false;
    }

    /** Free visit slots, up to 3 visits a day, go to the best nearby prospects. */
    void fillProspects(List<LOBA_PlanoSemanaFactos.Prospect> prospects) {
      Set<Id> used = new Set<Id>();
      for (Date workDate : days) {
        for (Entry entry : byDate.get(workDate).deals) {
          used.add(entry.deal.accountId);
        }
      }
      for (Date workDate : days) {
        WorkDay day = byDate.get(workDate);
        Integer room =
          Math.min(VISITS_PER_DAY, day.capacity) - day.deals.size();
        if (day.deals.isEmpty() || room <= 0) {
          continue;
        }
        List<LOBA_ProspectosPerto.Candidate> ranked = LOBA_ProspectosPerto.rank(
          prospects,
          day.visitedDeals(),
          used
        );
        for (Integer i = 0; i < Math.min(room, ranked.size()); i++) {
          day.prospects.add(ranked[i]);
          used.add(ranked[i].prospect.accountId);
        }
      }
    }

    /** Tasks in priority order, each on its target day or the nearest day with room. */
    void placeTasks(List<Entry> tasks, LOBA_PlanoSemana plan) {
      for (Entry entry : tasks) {
        Date day = dayWithRoom(targetDay(entry));
        if (day == null) {
          plan.naoCabem.add(entry.deal.accountName);
        } else {
          byDate.get(day).tasks.add(entry);
        }
      }
    }

    Date targetDay(Entry entry) {
      Integer last = days.size() - 1;
      if (entry.priority <= GROUP_ALERT) {
        return days[0];
      }
      if (entry.priority == GROUP_HIGH) {
        return days[Math.min(1, last)];
      }
      if (entry.priority == GROUP_CLOSING) {
        Date target = days[0];
        for (Date day : days) {
          if (day <= entry.deal.closeDate) {
            target = day;
          }
        }
        return target;
      }
      Date lightest = null;
      for (Integer i = Math.min(2, last); i <= last; i++) {
        Date day = days[i];
        if (
          lightest == null ||
          byDate.get(day).tasks.size() < byDate.get(lightest).tasks.size()
        ) {
          lightest = day;
        }
      }
      return lightest;
    }

    /** The target day if it has room, else the next day with room, else the previous one; null when all are full. */
    Date dayWithRoom(Date target) {
      Integer start = days.indexOf(target);
      for (Integer i = start; i < days.size(); i++) {
        if (byDate.get(days[i]).tasks.size() < MAX_TASKS_PER_DAY) {
          return days[i];
        }
      }
      for (Integer i = start - 1; i >= 0; i--) {
        if (byDate.get(days[i]).tasks.size() < MAX_TASKS_PER_DAY) {
          return days[i];
        }
      }
      return null;
    }

    List<LOBA_PlanoSemana.Item> items() {
      List<LOBA_PlanoSemana.Item> items = new List<LOBA_PlanoSemana.Item>();
      for (Date workDate : days) {
        items.addAll(byDate.get(workDate).items());
      }
      return items;
    }
  }

  /**
   * One working day: its region, free slots, visits and tasks.
   */
  private class WorkDay {
    Date day;
    List<String> free;
    String region;
    Integer capacity = 0;
    List<Entry> deals = new List<Entry>();
    List<LOBA_ProspectosPerto.Candidate> prospects = new List<LOBA_ProspectosPerto.Candidate>();
    List<Entry> tasks = new List<Entry>();

    WorkDay(Date day, List<String> free) {
      this.day = day;
      this.free = free;
    }

    Boolean hasRoom() {
      return deals.size() < capacity;
    }

    List<LOBA_PlanoSemanaFactos.Deal> visitedDeals() {
      List<LOBA_PlanoSemanaFactos.Deal> visited = new List<LOBA_PlanoSemanaFactos.Deal>();
      for (Entry entry : deals) {
        visited.add(entry.deal);
      }
      return visited;
    }

    /** Deal visits first (priority order), then prospects, in slot order; then the tasks. */
    List<LOBA_PlanoSemana.Item> items() {
      List<LOBA_PlanoSemana.Item> items = new List<LOBA_PlanoSemana.Item>();
      Integer slot = 0;
      for (Entry entry : deals) {
        items.add(entry.visitItem(day, free[slot++]));
      }
      for (LOBA_ProspectosPerto.Candidate candidate : prospects) {
        items.add(candidate.item(day, free[slot++]));
      }
      for (Entry entry : tasks) {
        items.add(entry.taskItem(day));
      }
      return items;
    }
  }
}
