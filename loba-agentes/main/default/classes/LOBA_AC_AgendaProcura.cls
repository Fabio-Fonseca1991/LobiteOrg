/**
 * The search of the rep's agenda, shared by «LOBA AC Apagar tarefa ou reunião» (LOBA_AC_ApagarAtividade) and «LOBA AC
 * Tarefas e reuniões marcadas» (LOBA_AC_ConsultarAgenda), so the same words find the same records: his open tasks and
 * his meetings not yet ended, from Apagar_Janela_Dias days before today to as many after (LOBA_AC_CalendarSelector, user
 * mode), that fit what he said (LOBA_AC_ApagarRegras.criteria and matches), soonest first; and the numbered list of them.
 *
 * When nothing fits, a second, wider search looks again in the same records (relaxed): the words that only name the
 * kind or the day («tarefa», «task», «amanhã», «quinta») are read as the kind and the day instead of being looked for
 * in the subject; words that say nothing about the record («marcada», «tenho», «apagar») are left out; and an hour no
 * longer leaves out a task when a day or a word still says which one. A meeting must still be at the hour he said,
 * and an hour said alone is never widened. The delete shows what it finds as usual: one record as the summary that
 * only a bare «sim» confirms, several as the numbered question.
 *
 * Why (Lobite, live, 2026-11-29): after «marca-me uma tarefa para amanhã às 9h00», the model sent «apaga a tarefa de
 * amanhã» with the hour 9h00 of the earlier request, and the words «task» and «tarefa de amanhã» as words of the
 * subject. Each found nothing, so the rep was told he had no such task. The word lists are Portuguese and English,
 * the languages the agent is spoken to in; they name no client.
 */
public with sharing class LOBA_AC_AgendaProcura {
  /** Words that only say what kind of record, as LOBA_AC_ApagarRegras.criteria leaves them. */
  private static final Map<String, String> KIND_WORDS = new Map<String, String>{
    'tarefa' => LOBA_AC_ApagarRegras.KIND_TASK,
    'tarefas' => LOBA_AC_ApagarRegras.KIND_TASK,
    'task' => LOBA_AC_ApagarRegras.KIND_TASK,
    'tasks' => LOBA_AC_ApagarRegras.KIND_TASK,
    'reuniao' => LOBA_AC_ApagarRegras.KIND_MEETING,
    'reunioes' => LOBA_AC_ApagarRegras.KIND_MEETING,
    'evento' => LOBA_AC_ApagarRegras.KIND_MEETING,
    'eventos' => LOBA_AC_ApagarRegras.KIND_MEETING,
    'meeting' => LOBA_AC_ApagarRegras.KIND_MEETING,
    'meetings' => LOBA_AC_ApagarRegras.KIND_MEETING,
    'event' => LOBA_AC_ApagarRegras.KIND_MEETING,
    'events' => LOBA_AC_ApagarRegras.KIND_MEETING
  };
  /** Words that are a day on their own (LOBA_AC_DataHora.parseDay reads each). */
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
    'feira',
    'dia',
    'semana',
    'proxima',
    'proximo',
    'hora',
    'horas',
    'apaga',
    'apagar',
    'elimina',
    'eliminar',
    'remove',
    'remover',
    'delete',
    'the',
    'for',
    'today',
    'tomorrow'
  };

  /** A numbered list of records: one line per record and the items in the shape of the week status. */
  public class Numbered {
    /** «1. tarefa «Ligar»: para segunda 30/11, cliente Hotel Sol», in the order of the numbers. */
    public List<String> lines = new List<String>();
    /** The items (LOBA_AC_EstadoSemanaRegras.Item) as JSON, for the number the rep answers with. */
    public String lista = '';
  }

  private LOBA_AC_AgendaProcura() {
    // Static methods only.
  }

  /**
   * The rep's records that fit what he said, soonest first: those his words fit, or else those the wider search fits.
   * Nothing is refused here (LOBA_AC_ApagarAtividade checks what may be deleted).
   * @param wanted What he said (LOBA_AC_ApagarRegras.criteria)
   * @param now Now
   * @param today Today in the zone of the organisation
   * @return The records, never null
   */
  public static List<SObject> find(
    LOBA_AC_ApagarRegras.Criteria wanted,
    Datetime now,
    Date today
  ) {
    Integer window = LOBA_AC_Config.getPositiveInteger(
      LOBA_AC_Config.DELETE_WINDOW_DAYS,
      LOBA_AC_Config.DELETE_WINDOW_DEFAULT
    );
    List<Task> tasks = wanted.kind == LOBA_AC_ApagarRegras.KIND_MEETING
      ? new List<Task>()
      : LOBA_AC_CalendarSelector.selectDeletableTasks(
          UserInfo.getUserId(),
          today.addDays(-window),
          today.addDays(window)
        );
    List<Event> events = wanted.kind == LOBA_AC_ApagarRegras.KIND_TASK
      ? new List<Event>()
      : LOBA_AC_CalendarSelector.selectDeletableEvents(
          UserInfo.getUserId(),
          now,
          today,
          LOBA_AC_DataHora.inZone(
            today.addDays(window + 1),
            Time.newInstance(0, 0, 0, 0)
          )
        );
    List<SObject> found = fitting(tasks, events, wanted);
    // The wider search never widens the kind he named, so the records read above hold all it can find.
    LOBA_AC_ApagarRegras.Criteria loose = found.isEmpty()
      ? relaxed(wanted, today)
      : null;
    return loose == null ? found : fitting(tasks, events, loose);
  }

  /**
   * The wider criteria, or null when there is nothing to widen.
   * @param wanted What the rep's words gave (LOBA_AC_ApagarRegras.criteria), which found nothing
   * @param today Today in the zone of the organisation
   * @return The wider criteria; null when they would be the same, or would look for nothing
   */
  public static LOBA_AC_ApagarRegras.Criteria relaxed(
    LOBA_AC_ApagarRegras.Criteria wanted,
    Date today
  ) {
    LOBA_AC_ApagarRegras.Criteria loose = new LOBA_AC_ApagarRegras.Criteria();
    loose.kind = wanted.kind;
    loose.days.addAll(wanted.days);
    loose.clock = wanted.clock;
    Boolean changed = false;
    for (String word : wanted.words) {
      if (KIND_WORDS.containsKey(word)) {
        loose.kind = loose.kind ?? KIND_WORDS.get(word);
        changed = true;
      } else if (DAY_WORDS.contains(word)) {
        // The day he said wins over a day word among the words.
        if (wanted.days.isEmpty()) {
          loose.days.add(
            LOBA_AC_DataHora.parseDay(
              word,
              today,
              LOBA_AC_DataHora.Direction.FUTURE
            )
          );
          loose.days.add(
            LOBA_AC_DataHora.parseDay(
              word,
              today,
              LOBA_AC_DataHora.Direction.PAST
            )
          );
        }
        changed = true;
      } else if (FILLER.contains(word)) {
        changed = true;
      } else {
        loose.words.add(word);
      }
    }
    Boolean anchored = !loose.days.isEmpty() || !loose.words.isEmpty();
    if (
      loose.clock != null &&
      loose.kind != LOBA_AC_ApagarRegras.KIND_MEETING &&
      anchored
    ) {
      loose.anyTaskTime = true;
      changed = true;
    }
    return changed && loose.any() ? loose : null;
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
    List<LOBA_AC_EstadoSemanaRegras.Item> items = LOBA_AC_EstadoSemanaRegras.classify(
      tasks,
      events,
      today,
      now
    );
    Numbered result = new Numbered();
    for (LOBA_AC_EstadoSemanaRegras.Item item : items) {
      SObject record = shown.get(item.recordId);
      result.lines.add(
        String.format(
          System.Label.LOBA_AC_Apagar_Linha,
          new List<String>{
            String.valueOf(item.numero),
            LOBA_AC_ApagarRegras.noun(record),
            item.assunto ?? '',
            String.join(LOBA_AC_ApagarRegras.details(record), ', ')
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
    LOBA_AC_ApagarRegras.Criteria wanted
  ) {
    List<Task> tasks = new List<Task>();
    for (Task task : readTasks) {
      if (LOBA_AC_ApagarRegras.matches(task, wanted)) {
        tasks.add(task);
      }
    }
    List<Event> events = new List<Event>();
    for (Event meeting : readEvents) {
      if (LOBA_AC_ApagarRegras.matches(meeting, wanted)) {
        events.add(meeting);
      }
    }
    return LOBA_AC_ApagarRegras.byMoment(tasks, events);
  }
}
