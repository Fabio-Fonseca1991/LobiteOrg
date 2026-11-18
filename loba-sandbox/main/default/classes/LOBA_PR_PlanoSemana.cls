/**
 * The Agente Comercial's week plan (Passo 6): visits and tasks, numbered in the order the rep reads them.
 * Built by LOBA_PlaneadorSemana, shown by LOBA_PlanoSemanaTexto, carried between agent actions as JSON
 * (the agent's plano_semana variable) and turned into events and tasks by "LOBA Agendar semana" after the rep's OK.
 *
 * @example
 * LOBA_PR_PlanoSemana plan = LOBA_PR_PlanoSemana.fromJson(json);
 * plan.remove(new Set<Integer>{ 3, 7 });
 * String adjusted = plan.toJson();
 * Clone of LOBA_PlanoSemana (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_PlanoSemana {
  public static final String TYPE_VISIT = 'Visita';
  public static final String TYPE_CALL = 'Ligar';
  public static final String TYPE_WHATSAPP = 'WhatsApp';
  public static final String TYPE_CONFIRM_CLOSE = 'Confirmar fecho';

  /** ISO week of the plan, e.g. "2026-W43" (tags the records the plan creates). */
  public String semana;
  /** First day planned (Monday, or today when the week has started). */
  public Date inicio;
  /** Friday of the week. */
  public Date fim;
  /** Day the plan was built: its facts (risk, days without activity, signals) are as of that day. */
  public Date geradoEm;
  /** Visits and tasks, in reading order (numero 1, 2, 3…). */
  public List<Item> itens;
  /** Holidays between inicio and fim, when nothing is planned. */
  public List<Feriado> feriados;
  /** Deals left out because they already have an open task or a meeting that week. */
  public List<String> jaMarcadas;
  /** Tasks that did not fit (more than the daily maximum on every day). */
  public List<String> naoCabem;

  /**
   * An empty plan.
   */
  public LOBA_PR_PlanoSemana() {
    this.itens = new List<Item>();
    this.feriados = new List<Feriado>();
    this.jaMarcadas = new List<String>();
    this.naoCabem = new List<String>();
  }

  /**
   * One visit (an event) or one task.
   */
  public class Item {
    /** Position in the plan, from 1. */
    public Integer numero;
    /** TYPE_VISIT, TYPE_CALL, TYPE_WHATSAPP or TYPE_CONFIRM_CLOSE. */
    public String tipo;
    /** Day of the visit, or due date of the task. */
    public Date dia;
    /** Visit start, Lisbon time ("10:00"); null for tasks. */
    public String hora;
    /** Priority group: 1 Alto with escalated alert … 5 Baixo closing; 6 for nearby prospects. */
    public Integer grupo;
    /** True for a visit to a nearby prospect (no opportunity). */
    public Boolean prospecao;
    /** Opportunity Id; null for prospects. */
    public Id oportunidadeId;
    /** Opportunity name. */
    public String oportunidade;
    /** Account Id. */
    public Id contaId;
    /** Account name. */
    public String conta;
    /** Account region (label). */
    public String regiao;
    /** Decision-maker Id; null when there is none. */
    public Id contactoId;
    /** Decision-maker name. */
    public String contacto;
    /** Subject of the event or task. */
    public String assunto;
    /** Why it is in the plan, short, for the chat (risk, alert, what to do). */
    public String motivo;
    /** The full why, for the description of the event or task. */
    public String detalhe;
    /** The deal has an alert Por tratar (scheduling it gives the alert its next step). */
    public Boolean alerta;
    /** For prospects: straight-line distance in km to that day's visit. */
    public Decimal distanciaKm;

    /**
     * @return True for an event, false for a task
     */
    public Boolean isVisit() {
      return this.tipo == TYPE_VISIT;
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
  public static LOBA_PR_PlanoSemana fromJson(String json) {
    LOBA_PR_PlanoSemana plan = (LOBA_PR_PlanoSemana) System.JSON.deserialize(
      json,
      LOBA_PR_PlanoSemana.class
    );
    plan.itens = plan.itens ?? new List<Item>();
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
