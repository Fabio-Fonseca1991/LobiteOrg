/**
 * The placement rules of the week plan (docs/produto/planeador.md, rules R5 and R11 to R22). Pure logic: the same input
 * gives the same plan, nothing is queried and the facts are never changed (every item is copied). Limits come from the
 * planner settings (LOBA_AC_PlanoConfig), the work comes from the source rows in the order they dictate.
 *
 * - Dated items go on their day (moved to the nearest working day when it is not one); undated ones go to the day
 *   their row aims at, or to the lightest day.
 * - A visit takes a free slot (not past, not busy). Undated visits go by place: a day holds the visits of one place and
 *   those within the distance limit of each other, in driving order. A visit that finds no day or slot becomes a call
 *   «Marcar visita».
 * - Calls, messages and tasks take a day with fewer than the daily maximum; overflow goes to the next days, then the
 *   previous ones, then to «não cabem».
 * - Reminders are listed with their day and never numbered.
 */
public with sharing class LOBA_AC_PlaneadorSemana {
  private static final Integer LAST_ORDER = 999999;

  private LOBA_AC_PlaneadorSemana() {
    // Static methods only.
  }

  /**
   * Builds the week plan.
   * @param entrada The window, the candidates, the busy periods, the holidays and what is already planned
   * @return The plan, its items numbered in reading order (by day: visits by hour, then the tasks)
   */
  public static LOBA_AC_PlanoSemana planear(
    LOBA_AC_PlanoFactos.Entrada entrada
  ) {
    LOBA_AC_PlanoJanela window = entrada.janela;
    LOBA_AC_PlanoSemana plan = new LOBA_AC_PlanoSemana();
    plan.semana = LOBA_AC_PlanoSemana.isoWeek(window.segunda);
    plan.inicio = window.primeiroDia;
    plan.fim = window.fim;
    plan.geradoEm = window.hoje;
    plan.lembretes = reminders(entrada);
    List<Date> days = workingDays(entrada, plan);
    if (days.isEmpty()) {
      return plan;
    }
    Week week = new Week(entrada, days);
    List<Entry> visits = new List<Entry>();
    List<Entry> tasks = new List<Entry>();
    Set<String> noVisit = LOBA_AC_PlanoConfig.noVisitPlaces();
    Boolean skipPlanned = LOBA_AC_PlanoConfig.skipAlreadyPlanned();
    Integer seq = 0;
    for (LOBA_AC_PlanoSemana.Item source : entrada.candidatos) {
      seq++;
      if (source == null || source.acao == LOBA_AC_FontePlano.LEMBRETE) {
        continue;
      }
      LOBA_AC_PlanoSemana.Item item = source.copy();
      if (!settleDay(item, days, window)) {
        continue;
      }
      if (skipPlanned && isPlanned(item, entrada.jaMarcados)) {
        addOnce(plan.jaMarcadas, nameOf(item));
        continue;
      }
      if (
        item.acao == LOBA_AC_FontePlano.VISITA &&
        noVisit.contains(LOBA_AC_Pesquisa.plain(item.local))
      ) {
        item.acao = LOBA_AC_FontePlano.CHAMADA;
      }
      item.tipo = typeOf(item.acao);
      (item.isVisit() ? visits : tasks).add(new Entry(item, seq));
    }
    visits.sort();
    week.countMustVisits(visits);
    for (Entry visit : visits) {
      if (!week.placeVisit(visit.item)) {
        bookVisit(visit.item);
        tasks.add(visit);
      }
    }
    tasks.sort();
    week.placeTasks(tasks, plan);
    plan.itens = week.items();
    for (LOBA_AC_PlanoSemana.Item placed : plan.itens) {
      placed.diaAlvo = null; // a target day is only an aim, cleared once the item is placed
    }
    plan.renumber();
    return plan;
  }

  // ─── Days ────────────────────────────────────────────────────────────

  /** The working days from the first plannable day: configured weekdays that are not holidays; the holidays go in the plan. */
  private static List<Date> workingDays(
    LOBA_AC_PlanoFactos.Entrada entrada,
    LOBA_AC_PlanoSemana plan
  ) {
    Set<Integer> weekdays = new Set<Integer>(LOBA_AC_PlanoConfig.workDays());
    List<Date> days = new List<Date>();
    LOBA_AC_PlanoJanela window = entrada.janela;
    for (
      Date day = window.primeiroDia; day <= window.fim; day = day.addDays(1)
    ) {
      if (!weekdays.contains(LOBA_AC_PlanoSemana.weekdayIndex(day) + 1)) {
        continue;
      }
      if (entrada.feriados.containsKey(day)) {
        LOBA_AC_PlanoSemana.Feriado holiday = new LOBA_AC_PlanoSemana.Feriado();
        holiday.dia = day;
        holiday.nome = entrada.feriados.get(day);
        plan.feriados.add(holiday);
      } else {
        days.add(day);
      }
    }
    return days;
  }

  /**
   * Fixes the day of a dated item (R5): before today or after Sunday it is dropped; before the first working day it
   * goes to the first; after the last working day (up to Sunday) to the last; on a day that is not a working day to the
   * previous working day. An undated item stays undated.
   * @return False when the item is dropped
   */
  private static Boolean settleDay(
    LOBA_AC_PlanoSemana.Item item,
    List<Date> days,
    LOBA_AC_PlanoJanela window
  ) {
    item.fixo = item.dia != null;
    if (item.dia == null) {
      return true;
    }
    if (item.dia < window.hoje || item.dia > window.domingo) {
      return false;
    }
    Date target = days[0];
    for (Date day : days) {
      if (day <= item.dia) {
        target = day;
      }
    }
    item.dia = target;
    return true;
  }

  // ─── Items ───────────────────────────────────────────────────────────

  /** What an action finally is: Visita an event, Mensagem a message, Tarefa a task; every other action is a call. */
  private static String typeOf(String action) {
    if (action == LOBA_AC_FontePlano.VISITA) {
      return LOBA_AC_PlanoSemana.TYPE_VISIT;
    }
    if (action == LOBA_AC_FontePlano.MENSAGEM) {
      return LOBA_AC_PlanoSemana.TYPE_MESSAGE;
    }
    return action == LOBA_AC_FontePlano.TAREFA
      ? LOBA_AC_PlanoSemana.TYPE_TASK
      : LOBA_AC_PlanoSemana.TYPE_CALL;
  }

  /** A visit that found no day or slot: a call to book it (its action stays Visita). */
  private static void bookVisit(LOBA_AC_PlanoSemana.Item item) {
    item.tipo = LOBA_AC_PlanoSemana.TYPE_CALL;
    item.hora = null;
    item.assunto = String.format(
      System.Label.LOBA_AC_Plano_MarcarVisita,
      new List<String>{ item.assunto ?? '' }
    );
  }

  /** Whether the item's record, person or account already has something in the week (R11). */
  private static Boolean isPlanned(
    LOBA_AC_PlanoSemana.Item item,
    Set<Id> planned
  ) {
    return planned.contains(item.whatId) ||
      planned.contains(item.whoId) ||
      planned.contains(item.contaId);
  }

  /** The name an item goes by in «already planned» and «did not fit»: the linked record, else the account, else the subject. */
  private static String nameOf(LOBA_AC_PlanoSemana.Item item) {
    return String.isNotBlank(item.cliente)
      ? item.cliente
      : String.isNotBlank(item.conta) ? item.conta : item.assunto ?? '';
  }

  private static void addOnce(List<String> names, String name) {
    if (!names.contains(name)) {
      names.add(name);
    }
  }

  /** Reminders from today to Sunday, by day and hour, copied; never numbered (R21). */
  private static List<LOBA_AC_PlanoSemana.Item> reminders(
    LOBA_AC_PlanoFactos.Entrada entrada
  ) {
    List<LOBA_AC_PlanoSemana.Item> sources = new List<LOBA_AC_PlanoSemana.Item>(
      entrada.lembretes
    );
    for (LOBA_AC_PlanoSemana.Item item : entrada.candidatos) {
      if (item != null && item.acao == LOBA_AC_FontePlano.LEMBRETE) {
        sources.add(item);
      }
    }
    Map<String, LOBA_AC_PlanoSemana.Item> byKey = new Map<String, LOBA_AC_PlanoSemana.Item>();
    Integer seq = 0;
    for (LOBA_AC_PlanoSemana.Item source : sources) {
      seq++;
      if (
        source == null ||
        source.dia == null ||
        source.dia < entrada.janela.hoje ||
        source.dia > entrada.janela.domingo
      ) {
        continue;
      }
      LOBA_AC_PlanoSemana.Item item = source.copy();
      item.tipo = LOBA_AC_PlanoSemana.TYPE_REMINDER;
      item.acao = LOBA_AC_FontePlano.LEMBRETE;
      item.numero = null;
      byKey.put(
        String.valueOf(item.dia) +
          '|' +
          (item.hora ?? '') +
          '|' +
          String.valueOf(item.ordem ?? LAST_ORDER).leftPad(6, '0') +
          '|' +
          String.valueOf(seq).leftPad(6, '0'),
        item
      );
    }
    List<String> keys = new List<String>(byKey.keySet());
    keys.sort();
    List<LOBA_AC_PlanoSemana.Item> result = new List<LOBA_AC_PlanoSemana.Item>();
    for (String key : keys) {
      result.add(byKey.get(key));
    }
    return result;
  }

  /**
   * Start of a slot on a day, in the rep's time zone.
   * @param day The day
   * @param slot "HH:mm"
   * @return The instant
   */
  @TestVisible
  private static Datetime slotStart(Date day, String slot) {
    return LOBA_AC_DataHora.inZone(
      day,
      Time.newInstance(
        Integer.valueOf(slot.left(2)),
        Integer.valueOf(slot.right(2)),
        0,
        0
      )
    );
  }

  /**
   * The visit slots of a day that are not past and overlap no busy period (R13).
   * @param day The day
   * @param now Now: a slot that has started is taken
   * @param busy The rep's busy periods
   * @return The free slots, "HH:mm", in time order
   */
  @TestVisible
  private static List<String> freeSlots(
    Date day,
    Datetime now,
    List<LOBA_AC_PlanoFactos.Ocupado> busy
  ) {
    Integer minutes = LOBA_AC_PlanoConfig.visitMinutes();
    List<String> free = new List<String>();
    for (String slot : LOBA_AC_PlanoConfig.visitSlots()) {
      Datetime starts = slotStart(day, slot);
      Datetime ends = starts.addMinutes(minutes);
      Boolean taken = now != null && starts < now;
      for (LOBA_AC_PlanoFactos.Ocupado period : busy) {
        taken = taken || (period.inicio < ends && period.fim > starts);
      }
      if (!taken) {
        free.add(slot);
      }
    }
    return free;
  }

  // ─── Order of work ───────────────────────────────────────────────────

  /** An item with its position in the source order: dated first, then by row order, then as the source gave it (R14). */
  private class Entry implements Comparable {
    LOBA_AC_PlanoSemana.Item item;
    Integer seq;

    Entry(LOBA_AC_PlanoSemana.Item item, Integer seq) {
      this.item = item;
      this.seq = seq;
    }

    public Integer compareTo(Object other) {
      Entry b = (Entry) other;
      Boolean fixedA = item.fixo == true;
      if (fixedA != (b.item.fixo == true)) {
        return fixedA ? -1 : 1;
      }
      Integer orderA = item.ordem ?? LAST_ORDER;
      Integer orderB = b.item.ordem ?? LAST_ORDER;
      return orderA != orderB ? (orderA < orderB ? -1 : 1) : seq - b.seq;
    }
  }

  // ─── The week ────────────────────────────────────────────────────────

  /** The working days and what each holds; the placement rules that look across days. */
  private class Week {
    List<Date> days;
    Map<Date, LOBA_AC_PlaneadorDia> byDate = new Map<Date, LOBA_AC_PlaneadorDia>();
    /** Visits each place must have, to allow the larger daily number on its day. */
    Map<String, Integer> mustVisits = new Map<String, Integer>();
    Integer perDay = LOBA_AC_PlanoConfig.visitsPerDay();
    Integer perDayMax = LOBA_AC_PlanoConfig.visitsPerDayMax();
    Integer tasksPerDay = LOBA_AC_PlanoConfig.tasksPerDay();
    Boolean onePlace = LOBA_AC_PlanoConfig.onePlacePerDay();
    Decimal maxKm = LOBA_AC_PlanoConfig.maxKm();

    Week(LOBA_AC_PlanoFactos.Entrada entrada, List<Date> days) {
      this.days = days;
      for (Date day : days) {
        byDate.put(
          day,
          new LOBA_AC_PlaneadorDia(
            day,
            freeSlots(day, entrada.janela.agora, entrada.ocupados)
          )
        );
      }
    }

    void countMustVisits(List<Entry> visits) {
      for (Entry visit : visits) {
        String key = LOBA_AC_Pesquisa.plain(visit.item.local);
        if (String.isNotBlank(key)) {
          mustVisits.put(key, (mustVisits.get(key) ?? 0) + 1);
        }
      }
    }

    /** Places a visit; false when no day or slot can take it. */
    Boolean placeVisit(LOBA_AC_PlanoSemana.Item item) {
      if (item.fixo == true) {
        return byDate.get(item.dia).takeFixed(item);
      }
      String key = LOBA_AC_Pesquisa.plain(item.local);
      for (Date day : days) {
        LOBA_AC_PlaneadorDia candidate = byDate.get(day);
        if (
          String.isNotBlank(key) &&
          candidate.locais.contains(key) &&
          candidate.hasRoom() &&
          candidate.isNear(item, maxKm)
        ) {
          candidate.add(item, key, capacityFor(key));
          return true;
        }
      }
      for (Date day : days) {
        LOBA_AC_PlaneadorDia candidate = byDate.get(day);
        Boolean room = candidate.isEmpty()
          ? !candidate.livres.isEmpty() && !(onePlace && candidate.hasFixed())
          : !onePlace && candidate.hasRoom();
        if (room && candidate.isNear(item, maxKm)) {
          candidate.add(item, key, capacityFor(key));
          return true;
        }
      }
      return false;
    }

    /** The larger daily number only for a place with more must-visits than the normal one. */
    Integer capacityFor(String key) {
      return (mustVisits.get(key) ?? 0) > perDay ? perDayMax : perDay;
    }

    /** Calls, messages and tasks in order, each on its day or the nearest day with room; what fits nowhere is named. */
    void placeTasks(List<Entry> tasks, LOBA_AC_PlanoSemana plan) {
      for (Entry entry : tasks) {
        LOBA_AC_PlanoSemana.Item item = entry.item;
        Date chosen = dayWithRoom(
          item.fixo == true ? item.dia : targetDay(item)
        );
        if (chosen == null) {
          addOnce(plan.naoCabem, nameOf(item));
        } else {
          item.dia = chosen;
          item.diaAlvo = null;
          item.hora = null;
          byDate.get(chosen).tarefas.add(item);
        }
      }
    }

    /** The day an undated item aims at: the Nth working day (the last when fewer), else the lightest from the third on. */
    Date targetDay(LOBA_AC_PlanoSemana.Item item) {
      Integer last = days.size() - 1;
      if (item.diaAlvo != null) {
        return days[Math.max(0, Math.min(item.diaAlvo - 1, last))];
      }
      Date lightest = null;
      for (Integer i = Math.min(2, last); i <= last; i++) {
        if (
          lightest == null ||
          byDate.get(days[i]).tarefas.size() <
          byDate.get(lightest).tarefas.size()
        ) {
          lightest = days[i];
        }
      }
      return lightest;
    }

    /** The target day if it has room, else the next day with room, else the previous one; null when all are full. */
    Date dayWithRoom(Date target) {
      Integer start = days.indexOf(target);
      for (Integer i = start; i < days.size(); i++) {
        if (byDate.get(days[i]).tarefas.size() < tasksPerDay) {
          return days[i];
        }
      }
      for (Integer i = start - 1; i >= 0; i--) {
        if (byDate.get(days[i]).tarefas.size() < tasksPerDay) {
          return days[i];
        }
      }
      return null;
    }

    List<LOBA_AC_PlanoSemana.Item> items() {
      List<LOBA_AC_PlanoSemana.Item> items = new List<LOBA_AC_PlanoSemana.Item>();
      for (Date day : days) {
        items.addAll(byDate.get(day).items());
      }
      return items;
    }
  }
}
