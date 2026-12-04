/**
 * Rules of the week status («Como vai a minha semana?», Passo 6): the week asked about, and what each task and client
 * meeting is: done, missed, still to do, or to confirm. Pure: works on records already read (LOBA_AC_EstadoSemanaSelector).
 *
 * A task is missed when it was due before today and is still open. A meeting is missed when the rep said it didn't
 * happen (Resultado «Não realizada»); an ended meeting with no Resultado is «por confirmar» (Salesforce records no
 * attendance), never missed. Items are numbered in the order the agent talks about them: the meetings to confirm
 * (oldest first), the missed tasks, the missed meetings, then the rest by date.
 */
public with sharing class LOBA_AC_EstadoSemanaRegras {
  public static final String TIPO_TAREFA = 'TAREFA';
  public static final String TIPO_REUNIAO = 'REUNIAO';
  public static final String FEITA = 'FEITA';
  public static final String FALHADA = 'FALHADA';
  public static final String POR_FAZER = 'POR_FAZER';
  public static final String REALIZADA = 'REALIZADA';
  public static final String NAO_REALIZADA = 'NAO_REALIZADA';
  public static final String REAGENDADA = 'REAGENDADA';
  public static final String POR_CONFIRMAR = 'POR_CONFIRMAR';

  /** Resultado (LOBA_Resultado__c API value) to item state. */
  private static final Map<String, String> STATE_BY_RESULT = new Map<String, String>{
    'Realizada' => REALIZADA,
    'Nao realizada' => NAO_REALIZADA,
    'Reagendada' => REAGENDADA
  };
  /** The order the agent talks about items in; the rest follow by date. */
  private static final List<String> FIRST_STATES = new List<String>{
    POR_CONFIRMAR,
    FALHADA,
    NAO_REALIZADA
  };
  /** 1 January 1900 was a Monday: weekdays are counted from it, whatever the user's locale. */
  private static final Date A_MONDAY = Date.newInstance(1900, 1, 1);

  /**
   * One task or meeting of the week, numbered for the agent and the writes that follow.
   */
  public class Item {
    public Integer numero;
    /** TIPO_TAREFA or TIPO_REUNIAO. */
    public String tipo;
    /** FEITA, FALHADA, POR_FAZER, REALIZADA, NAO_REALIZADA, REAGENDADA or POR_CONFIRMAR. */
    public String estado;
    public Id recordId;
    public String assunto;
    /** The related account or opportunity, else the contact; null when none. */
    public String cliente;
    /** A meeting's start. */
    public Datetime quando;
    /** A task's due date, or a meeting's day. */
    public Date dia;
  }

  /**
   * The week of a day: Monday to Sunday. On a Saturday or a Sunday it is the week that is ending.
   * @param today The day
   * @return Its Monday and its Sunday
   */
  public static List<Date> weekOf(Date today) {
    Date monday = today.addDays(-Math.mod(A_MONDAY.daysBetween(today), 7));
    return new List<Date>{ monday, monday.addDays(6) };
  }

  /**
   * What each task and meeting is, numbered in the order the agent talks about them.
   * @param tasks The rep's tasks of the week (LOBA_AC_EstadoSemanaSelector.selectTasks)
   * @param events The rep's client meetings of the week (LOBA_AC_EstadoSemanaSelector.selectClientEvents)
   * @param today Today
   * @param now Now
   * @return The items, numbered from 1
   */
  public static List<Item> classify(
    List<Task> tasks,
    List<Event> events,
    Date today,
    Datetime now
  ) {
    List<Item> items = new List<Item>();
    for (Task record : tasks ?? new List<Task>()) {
      Item item = base(record, TIPO_TAREFA);
      item.dia = record.ActivityDate;
      item.estado = record.IsClosed
        ? FEITA
        : (record.ActivityDate != null &&
            record.ActivityDate < today
            ? FALHADA
            : POR_FAZER);
      items.add(item);
    }
    for (Event record : events ?? new List<Event>()) {
      Item item = base(record, TIPO_REUNIAO);
      item.quando = record.StartDateTime;
      item.dia = LOBA_AC_DataHora.localDay(record.StartDateTime);
      Datetime ends = record.EndDateTime ?? record.StartDateTime;
      if (ends == null || ends > now) {
        item.estado = POR_FAZER;
      } else {
        item.estado = STATE_BY_RESULT.get(record.LOBA_Resultado__c) ??
          POR_CONFIRMAR;
      }
      items.add(item);
    }
    return numbered(items);
  }

  private static Item base(SObject record, String type) {
    Item item = new Item();
    item.tipo = type;
    item.recordId = record.Id;
    item.assunto = (String) record.get('Subject');
    item.cliente = nameOf(record, 'What') ?? nameOf(record, 'Who');
    return item;
  }

  private static String nameOf(SObject record, String relationship) {
    SObject related;
    try {
      related = record.getSObject(relationship);
    } catch (SObjectException e) {
      return null;
    }
    return related == null ? null : (String) related.get('Name');
  }

  /** Sorted as FIRST_STATES then by date, and numbered from 1. */
  private static List<Item> numbered(List<Item> items) {
    List<Ordered> ordered = new List<Ordered>();
    for (Item item : items) {
      ordered.add(new Ordered(item));
    }
    ordered.sort();
    List<Item> result = new List<Item>();
    for (Ordered entry : ordered) {
      entry.item.numero = result.size() + 1;
      result.add(entry.item);
    }
    return result;
  }

  private class Ordered implements Comparable {
    Item item;
    Integer rank;
    Datetime moment;

    Ordered(Item item) {
      this.item = item;
      Integer index = FIRST_STATES.indexOf(item.estado);
      this.rank = index < 0 ? FIRST_STATES.size() : index;
      this.moment = item.quando ??
        (item.dia == null
          ? null
          : LOBA_AC_DataHora.inZone(item.dia, Time.newInstance(0, 0, 0, 0)));
    }

    public Integer compareTo(Object other) {
      Ordered that = (Ordered) other;
      if (rank != that.rank) {
        return rank - that.rank;
      }
      if (moment == that.moment) {
        return 0;
      }
      if (moment == null) {
        return 1;
      }
      if (that.moment == null) {
        return -1;
      }
      return moment < that.moment ? -1 : 1;
    }
  }
}
