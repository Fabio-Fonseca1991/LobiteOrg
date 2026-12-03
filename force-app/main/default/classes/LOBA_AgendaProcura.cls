/**
 * The search of the rep's agenda, shared by «LOBA Apagar tarefa ou reunião» (LOBA_ApagarAtividade) and «LOBA Tarefas
 * e reuniões marcadas» (LOBA_ConsultarAgenda), so the same words find the same records: his open tasks and his
 * meetings not yet ended, from Apagar_Janela_Dias days before today to as many after (LOBA_CalendarSelector, user
 * mode), that fit what he said (LOBA_ApagarRegras.criteria and matches), soonest first; and the numbered list of them.
 *
 * When nothing fits, a second, wider search looks again in the same records (relaxed): the words that only name the
 * kind or the day («tarefa», «task», «amanhã», «quinta») are read as the kind and the day instead of being looked for
 * in the subject; words that say nothing about the record («marcada», «tenho», «apagar») are left out; and an hour no
 * longer leaves out a task when a day or a word still says which one. A meeting must still be at the hour he said,
 * and an hour said alone is never widened. The delete shows what it finds as usual: one record as the summary that
 * only a bare «sim» confirms, several as the numbered question.
 *
 * Why (live, 2026-11-29, Fábio on the published agent): after «marca-me uma tarefa para amanhã às 9h00», the model
 * sent «apaga a tarefa de amanhã» with the hour 9h00 of the earlier request; the words «task» and «tarefa de amanhã»
 * also reached the action as words of the subject. Each found nothing, so the rep was told he had no such task.
 */
public with sharing class LOBA_AgendaProcura {
  /** Words that only say what kind of record, as LOBA_ApagarRegras.criteria leaves them. */
  private static final Map<String, String> KIND_WORDS = new Map<String, String>{
    'tarefa' => LOBA_ApagarRegras.KIND_TASK,
    'tarefas' => LOBA_ApagarRegras.KIND_TASK,
    'task' => LOBA_ApagarRegras.KIND_TASK,
    'tasks' => LOBA_ApagarRegras.KIND_TASK,
    'reuniao' => LOBA_ApagarRegras.KIND_MEETING,
    'reunioes' => LOBA_ApagarRegras.KIND_MEETING,
    'evento' => LOBA_ApagarRegras.KIND_MEETING,
    'eventos' => LOBA_ApagarRegras.KIND_MEETING,
    'meeting' => LOBA_ApagarRegras.KIND_MEETING,
    'meetings' => LOBA_ApagarRegras.KIND_MEETING,
    'event' => LOBA_ApagarRegras.KIND_MEETING,
    'events' => LOBA_ApagarRegras.KIND_MEETING
  };
  /** Words that are a day on their own (LOBA_DataHora.parseDay reads each). */
  private static final Set<String> DAY_WORDS = new Set<String>{
    'hoje',
    'amanha',
    'ontem',
    'segunda',
    'terca',
    'quarta',
    'quinta',
    'sexta',
    'sabado',
    'domingo'
  };
  /** Words that say nothing about which record (words under 3 letters are already left out). */
  private static final Set<String> FILLER = new Set<String>{
    'que',
    'para',
    'com',
    'uma',
    'umas',
    'uns',
    'das',
    'dos',
    'nas',
    'nos',
    'pela',
    'pelo',
    'esta',
    'este',
    'essa',
    'esse',
    'minha',
    'minhas',
    'meu',
    'meus',
    'tenho',
    'tinha',
    'marcada',
    'marcadas',
    'marcado',
    'marcados',
    'agendada',
    'agendado',
    'aberta',
    'abertas',
    'apaga',
    'apagar',
    'elimina',
    'eliminar',
    'remove',
    'remover',
    'delete',
    'the',
    'for'
  };
  /**
   * Words of time: left out like the filler, but when none of them became a day and nothing else is left to go by,
   * there is no wider search (a subject such as «Feira passada» must not widen to every meeting).
   */
  private static final Set<String> TIME_WORDS = new Set<String>{
    'feira',
    'dia',
    'semana',
    'proxima',
    'proximo',
    'passada',
    'passado',
    'vem',
    'hora',
    'horas'
  };
  /** English day words, read as their Portuguese day. */
  private static final Map<String, String> ENGLISH_DAYS = new Map<String, String>{
    'today' => 'hoje',
    'tomorrow' => 'amanha'
  };
  /** Day words that are one day whatever week he names. */
  private static final Set<String> RELATIVE_DAYS = new Set<String>{
    'hoje',
    'amanha',
    'ontem'
  };
  /** Sorts a task with no due date after everything else. */
  private static final Datetime NO_DATE = Datetime.newInstanceGmt(
    4000,
    1,
    1,
    0,
    0,
    0
  );

  /** A numbered list of records: one line per record and the items in the shape of the week status. */
  public class Numbered {
    /** «1. tarefa «Ligar»: para segunda 30/11, cliente Hotel Sol», in the order of the numbers. */
    public List<String> lines = new List<String>();
    /** The items (LOBA_EstadoSemanaRegras.Item) as JSON, for the number the rep answers with. */
    public String lista = '';
  }

  private LOBA_AgendaProcura() {
    // Static methods only.
  }

  /**
   * The rep's records that fit what he said, soonest first: those his words fit, or else those the wider search fits.
   * Nothing is refused here (LOBA_ApagarAtividade checks what may be deleted).
   * @param wanted What he said (LOBA_ApagarRegras.criteria)
   * @param now Now
   * @param today Today in the zone of the organisation
   * @return The records, never null
   */
  public static List<SObject> find(
    LOBA_ApagarRegras.Criteria wanted,
    Datetime now,
    Date today
  ) {
    Integer window = LOBA_ApagarRegras.windowDays();
    List<Task> tasks = wanted.kind == LOBA_ApagarRegras.KIND_MEETING
      ? new List<Task>()
      : LOBA_CalendarSelector.selectDeletableTasks(
          UserInfo.getUserId(),
          today.addDays(-window),
          today.addDays(window)
        );
    List<Event> events = wanted.kind == LOBA_ApagarRegras.KIND_TASK
      ? new List<Event>()
      : LOBA_CalendarSelector.selectDeletableEvents(
          UserInfo.getUserId(),
          now,
          today,
          LOBA_DataHora.lisbon(
            today.addDays(window + 1),
            Time.newInstance(0, 0, 0, 0)
          )
        );
    List<SObject> found = fitting(tasks, events, wanted);
    // The wider search never widens the kind he named, so the records read above hold all it can find.
    LOBA_ApagarRegras.Criteria loose = found.isEmpty()
      ? relaxed(wanted, today)
      : null;
    return loose == null ? found : fitting(tasks, events, loose);
  }

  /**
   * The wider criteria, or null when there is nothing to widen.
   * @param wanted What the rep's words gave (LOBA_ApagarRegras.criteria), which found nothing
   * @param today Today in the zone of the organisation
   * @return The wider criteria; null when they would be the same, or would look for nothing
   */
  public static LOBA_ApagarRegras.Criteria relaxed(
    LOBA_ApagarRegras.Criteria wanted,
    Date today
  ) {
    LOBA_ApagarRegras.Criteria loose = new LOBA_ApagarRegras.Criteria();
    loose.kind = wanted.kind;
    loose.clock = wanted.clock;
    Boolean changed = false;
    Boolean timeWords = false;
    List<String> dayWords = new List<String>();
    for (String word : wanted.words) {
      String day = ENGLISH_DAYS.get(word) ?? word;
      if (KIND_WORDS.containsKey(word)) {
        loose.kind = loose.kind ?? KIND_WORDS.get(word);
        changed = true;
      } else if (DAY_WORDS.contains(day)) {
        dayWords.add(day);
        changed = true;
      } else if (FILLER.contains(word)) {
        changed = true;
      } else if (TIME_WORDS.contains(word)) {
        timeWords = true;
        changed = true;
      } else {
        loose.words.add(word);
      }
    }
    // The day he said wins over the day and week words among the words.
    loose.days.addAll(
      wanted.days.isEmpty()
        ? daysIn(wanted.words, dayWords, today)
        : wanted.days
    );
    Boolean anchored = !loose.days.isEmpty() || !loose.words.isEmpty();
    if (timeWords && !anchored) {
      return null;
    }
    if (
      loose.clock != null &&
      loose.kind != LOBA_ApagarRegras.KIND_MEETING &&
      anchored
    ) {
      loose.anyTaskTime = true;
      changed = true;
    }
    return changed && loose.any() ? loose : null;
  }

  /**
   * The days that words among the subject words name: a week («próxima semana», «semana que vem», «esta semana»,
   * «semana passada»; «semana» alone is this one), a day word, or a weekday of that week («quinta da próxima semana»).
   */
  private static Set<Date> daysIn(
    List<String> words,
    List<String> dayWords,
    Date today
  ) {
    Set<Date> week = null;
    if (words.contains('semana')) {
      week = LOBA_ApagarRegras.weekOf(String.join(words, ' '), today) ??
        LOBA_ApagarRegras.weekOf('esta semana', today);
    }
    Set<Date> days = new Set<Date>();
    for (String word : dayWords) {
      if (week == null || RELATIVE_DAYS.contains(word)) {
        days.add(
          LOBA_DataHora.parseDay(word, today, LOBA_DataHora.Direction.FUTURE)
        );
        days.add(
          LOBA_DataHora.parseDay(word, today, LOBA_DataHora.Direction.PAST)
        );
      } else {
        for (Date day : week) {
          if (LOBA_Pesquisa.plain(LOBA_DataHora.weekdayName(day)) == word) {
            days.add(day);
          }
        }
      }
    }
    return week != null && days.isEmpty() ? week : days;
  }

  /**
   * Tasks and meetings in the order they happen: soonest first, a task with no date last.
   * @param tasks Tasks by due date
   * @param events Events by start
   * @return Both lists, merged
   */
  public static List<SObject> byMoment(List<Task> tasks, List<Event> events) {
    List<SObject> merged = new List<SObject>();
    Integer t = 0;
    Integer e = 0;
    while (t < tasks.size() || e < events.size()) {
      if (
        e >= events.size() ||
        (t < tasks.size() &&
        moment(tasks[t]) <= moment(events[e]))
      ) {
        merged.add(tasks[t++]);
      } else {
        merged.add(events[e++]);
      }
    }
    return merged;
  }

  private static Datetime moment(SObject record) {
    if (record instanceof Task) {
      Date due = (Date) record.get('ActivityDate');
      return due == null
        ? NO_DATE
        : Datetime.newInstanceGmt(due, Time.newInstance(0, 0, 0, 0));
    }
    return (Datetime) record.get('StartDateTime');
  }

  /**
   * The first records numbered as the agent shows them (the week status' order: overdue tasks first, then by date).
   * @param found Records of find, soonest first
   * @param now Now
   * @param today Today in the zone of the organisation
   * @param max How many to number at most
   * @return The lines and the items
   */
  public static Numbered numbered(
    List<SObject> found,
    Datetime now,
    Date today,
    Integer max
  ) {
    List<Task> tasks = new List<Task>();
    List<Event> events = new List<Event>();
    Map<Id, SObject> shown = new Map<Id, SObject>();
    for (Integer i = 0; i < Math.min(found.size(), max); i++) {
      shown.put(found[i].Id, found[i]);
      if (found[i] instanceof Task) {
        tasks.add((Task) found[i]);
      } else {
        events.add((Event) found[i]);
      }
    }
    List<LOBA_EstadoSemanaRegras.Item> items = LOBA_EstadoSemanaRegras.classify(
      tasks,
      events,
      today,
      now
    );
    Numbered result = new Numbered();
    for (LOBA_EstadoSemanaRegras.Item item : items) {
      SObject record = shown.get(item.recordId);
      result.lines.add(
        String.format(
          LOBA_ApagarTextos.CANDIDATE_LINE,
          new List<String>{
            String.valueOf(item.numero),
            LOBA_ApagarRegras.noun(record),
            item.assunto ?? '',
            String.join(LOBA_ApagarRegras.details(record), ', ')
          }
        )
      );
    }
    result.lista = JSON.serialize(items);
    return result;
  }

  private static List<SObject> fitting(
    List<Task> readTasks,
    List<Event> readEvents,
    LOBA_ApagarRegras.Criteria wanted
  ) {
    List<Task> tasks = new List<Task>();
    for (Task task : readTasks) {
      if (LOBA_ApagarRegras.matches(task, wanted)) {
        tasks.add(task);
      }
    }
    List<Event> events = new List<Event>();
    for (Event meeting : readEvents) {
      if (LOBA_ApagarRegras.matches(meeting, wanted)) {
        events.add(meeting);
      }
    }
    return byMoment(tasks, events);
  }
}
