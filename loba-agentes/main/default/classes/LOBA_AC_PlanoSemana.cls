/**
 * The week plan: visits, calls, messages and tasks numbered in the order the rep reads them, plus the reminders already
 * in his calendar. Built by LOBA_AC_PlaneadorSemana, shown by LOBA_AC_PlanoSemanaTexto, carried between agent actions
 * as JSON (the agent's plan variable) and turned into events and tasks by "LOBA AC Agendar semana" after the rep's OK.
 *
 * @example
 * LOBA_AC_PlanoSemana plan = LOBA_AC_PlanoSemana.fromJson(json);
 * plan.remove(new Set<Integer>{ 3, 7 });
 * String adjusted = plan.toJson();
 */
public with sharing class LOBA_AC_PlanoSemana {
  /** What an item finally is in the plan: an event. */
  public static final String TYPE_VISIT = 'Visita';
  /** A task of subtype Call. */
  public static final String TYPE_CALL = 'Ligar';
  /** A task that is a message. */
  public static final String TYPE_MESSAGE = 'Mensagem';
  /** A plain task. */
  public static final String TYPE_TASK = 'Tarefa';
  /** Shown under "already marked", never numbered or created. */
  public static final String TYPE_REMINDER = 'Lembrete';

  /** ISO week of the plan, e.g. "2026-W43" (tags the records the plan creates). */
  public String semana;
  /** First day planned (Monday, or today when the week has started). */
  public Date inicio;
  /** Last configured working day of the week. */
  public Date fim;
  /** Day the plan was built: its facts are as of that day. */
  public Date geradoEm;
  /** Visits, calls, messages and tasks, in reading order (numero 1, 2, 3…); never a reminder. */
  public List<Item> itens;
  /** Reminders of the week (already in the calendar): not numbered, never created. */
  public List<Item> lembretes;
  /** Holidays on working days between inicio and fim, when nothing is planned. */
  public List<Feriado> feriados;
  /** Names left out because they already have an open task or a meeting that week. */
  public List<String> jaMarcadas;
  /** Names of what did not fit (more than the daily maximum on every day). */
  public List<String> naoCabem;

  /**
   * An empty plan.
   */
  public LOBA_AC_PlanoSemana() {
    this.itens = new List<Item>();
    this.lembretes = new List<Item>();
    this.feriados = new List<Feriado>();
    this.jaMarcadas = new List<String>();
    this.naoCabem = new List<String>();
  }

  /**
   * One visit (an event), call, message, task or reminder. The fields are public and in the order of the plan's JSON.
   */
  public class Item {
    /** Position in the plan, from 1; null on reminders and before numbering. */
    public Integer numero;
    /** What it finally is: one of the TYPE_ constants. */
    public String tipo;
    /** The action resolved before placement: Visita, Chamada, Mensagem, Tarefa or Lembrete, never Auto. A visit that did not fit keeps Visita while its tipo is Ligar. */
    public String acao;
    /** Id of the source row (LOBA_Fonte_Plano__mdt DeveloperName). */
    public String fonte;
    /** Order of the source row: lower comes first. */
    public Integer ordem;
    /** For an undated item, the working day it aims at (1 = first); cleared after placement. */
    public Integer diaAlvo;
    /** Day of the visit, or due date of the task. */
    public Date dia;
    /** Start "HH:mm" in the rep's time zone: visits, and reminders that come from a datetime; null otherwise. */
    public String hora;
    /** True when the source dated it. */
    public Boolean fixo;
    /** The record the item is linked to (never a Lead or Contact). */
    public Id whatId;
    /** The Lead or Contact the item is linked to. */
    public Id whoId;
    /** The account of the item. */
    public Id contaId;
    /** The account's name. */
    public String conta;
    /** Name of the linked record. */
    public String cliente;
    /** Name of the person (whoId). */
    public String contacto;
    /** The place text. */
    public String local;
    /** Latitude of the place; null without coordinates. */
    public Decimal lat;
    /** Longitude of the place; null without coordinates. */
    public Decimal lon;
    /** Subject of the event or task. */
    public String assunto;
    /** Why it is in the plan, short, for the chat. */
    public String motivo;
    /** The task gets Priority High. */
    public Boolean alta;

    /**
     * @return True for an event, false for a task or reminder
     */
    public Boolean isVisit() {
      return this.tipo == TYPE_VISIT;
    }

    /**
     * @return True for a reminder
     */
    public Boolean isReminder() {
      return this.tipo == TYPE_REMINDER;
    }

    /**
     * @return An independent copy (the planner never changes the facts it is given)
     */
    public Item copy() {
      return (Item) System.JSON.deserialize(
        System.JSON.serialize(this),
        Item.class
      );
    }
  }

  /**
   * A holiday inside the plan's days.
   */
  public class Feriado {
    /** Date. */
    public Date dia;
    /** Holiday name. */
    public String nome;
  }

  /**
   * Parses a plan returned by "LOBA Planear semana".
   * @param json Plan JSON
   * @return The plan
   * @throws JSONException When the text is not a plan
   */
  public static LOBA_AC_PlanoSemana fromJson(String json) {
    LOBA_AC_PlanoSemana plan = (LOBA_AC_PlanoSemana) System.JSON.deserialize(
      json,
      LOBA_AC_PlanoSemana.class
    );
    plan.itens = plan.itens ?? new List<Item>();
    plan.lembretes = plan.lembretes ?? new List<Item>();
    plan.feriados = plan.feriados ?? new List<Feriado>();
    plan.jaMarcadas = plan.jaMarcadas ?? new List<String>();
    plan.naoCabem = plan.naoCabem ?? new List<String>();
    return plan;
  }

  /**
   * @return The plan as compact JSON (empty fields left out)
   */
  public String toJson() {
    return System.JSON.serialize(this, true);
  }

  /**
   * @return How many visits the plan has
   */
  public Integer visits() {
    Integer count = 0;
    for (Item item : this.itens) {
      count += item.isVisit() ? 1 : 0;
    }
    return count;
  }

  /**
   * @return How many tasks the plan has
   */
  public Integer tasks() {
    return this.itens.size() - visits();
  }

  /**
   * Item numbers that are not in the plan.
   * @param numbers Numbers asked for
   * @return The unknown ones, in ascending order
   */
  public List<Integer> unknownNumbers(Set<Integer> numbers) {
    Set<Integer> known = new Set<Integer>();
    for (Item item : this.itens) {
      known.add(item.numero);
    }
    List<Integer> unknown = new List<Integer>();
    for (Integer value : numbers) {
      if (!known.contains(value)) {
        unknown.add(value);
      }
    }
    unknown.sort();
    return unknown;
  }

  /**
   * Takes items out of the plan and numbers the rest again from 1, keeping their order.
   * @param numbers Numbers of the items to take out
   */
  public void remove(Set<Integer> numbers) {
    List<Item> kept = new List<Item>();
    for (Item item : this.itens) {
      if (!numbers.contains(item.numero)) {
        kept.add(item);
      }
    }
    this.itens = kept;
    renumber();
  }

  /**
   * Numbers the items from 1 in their current order.
   */
  public void renumber() {
    for (Integer i = 0; i < this.itens.size(); i++) {
      this.itens[i].numero = i + 1;
    }
  }

  /**
   * ISO 8601 week of a day, e.g. "2026-W43": weeks start on Monday and belong to the year of their Thursday.
   * @param day Any day of the week
   * @return Year and week number
   */
  public static String isoWeek(Date day) {
    Date thursday = mondayOf(day).addDays(3);
    Integer week = (thursday.dayOfYear() - 1) / 7 + 1;
    return thursday.year() + '-W' + String.valueOf(week).leftPad(2, '0');
  }

  /**
   * Monday of an ISO week ("2026-W43" → 19/10/2026): week 1 is the one with 4 January.
   * @param isoWeek Year and week, as isoWeek returns them
   * @return Its Monday; null when the text is not an ISO week
   */
  public static Date mondayOfIsoWeek(String isoWeek) {
    if (isoWeek == null || !Pattern.matches('\\d{4}-W\\d{2}', isoWeek)) {
      return null;
    }
    Integer year = Integer.valueOf(isoWeek.left(4));
    Integer week = Integer.valueOf(isoWeek.right(2));
    return mondayOf(Date.newInstance(year, 1, 4)).addDays((week - 1) * 7);
  }

  /**
   * Monday of a day's week, whatever the user's locale.
   * @param day Any day
   * @return Its Monday
   */
  public static Date mondayOf(Date day) {
    return day.addDays(-weekdayIndex(day));
  }

  /**
   * Position of a day in its week: 0 Monday … 6 Sunday.
   * @param day Any day
   * @return 0 to 6
   */
  public static Integer weekdayIndex(Date day) {
    // 1 January 1900 was a Monday.
    return Math.mod(Date.newInstance(1900, 1, 1).daysBetween(day), 7);
  }
}
