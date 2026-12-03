/**
 * Rules of «LOBA Apagar tarefa ou reunião» (LOBA_ApagarAtividade): what a rep may delete, which of his tasks and
 * meetings match his words, and how a record is described to him. Works on records already read (LOBA_CalendarSelector),
 * except the check for an email saved on a task, which asks the database once.
 *
 * Settings (LOBA_Config, each with its default in code, so an org without records behaves as Lobite does): the window
 * of days the word search looks at (Apagar_Janela_Dias, 31), the subjects nothing may delete (Apagar_Assuntos_Protegidos,
 * none) and whether a meeting with invitees may go (Apagar_Reuniao_Com_Convidados, no).
 *
 * A record is refused, in this order: not the user's; an invitee's copy; a meeting with invitees (unless the setting
 * Apagar_Reuniao_Com_Convidados says yes); one of a recurring series; the record of an email; a task already done; a
 * meeting that has ended; a subject the organisation protects (Apagar_Assuntos_Protegidos). The sentences are in LOBA_ApagarTextos.
 */
public with sharing class LOBA_ApagarRegras {
  public static final String KIND_TASK = 'tarefa';
  public static final String KIND_MEETING = 'reuniao';
  /** LOBA_Config key: days around today the word search looks at. */
  public static final String KEY_WINDOW_DAYS = 'Apagar_Janela_Dias';
  /** LOBA_Config key: subjects (separated by «;») that are never deleted here. */
  public static final String KEY_PROTECTED_SUBJECTS = 'Apagar_Assuntos_Protegidos';
  /** LOBA_Config key: «sim» lets a meeting with invitees be deleted. */
  public static final String KEY_MEETING_WITH_GUESTS = 'Apagar_Reuniao_Com_Convidados';
  public static final Integer DEFAULT_WINDOW_DAYS = 31;

  private static final Integer MIN_WORD = 3;
  private static final Set<String> YES = new Set<String>{
    'sim',
    's',
    'yes',
    'true',
    '1'
  };
  private static final Set<String> EMAIL_SUBTYPES = new Set<String>{
    'email',
    'listemail'
  };

  /** What the rep said about the record, ready to compare. */
  public class Criteria {
    /** KIND_TASK, KIND_MEETING, or null for both. */
    public String kind;
    /** The days he may have meant (a weekday can be the next one or the last one); empty when none was said. */
    public Set<Date> days = new Set<Date>();
    /** The local start time of a meeting, or null. */
    public Time clock;
    /** Plain words of 3 letters or more. */
    public List<String> words = new List<String>();
    /** True in the wider search (LOBA_AgendaProcura): the hour no longer leaves out a task, only a meeting. */
    public Boolean anyTaskTime = false;

    /**
     * @return True when he said anything to look for
     */
    public Boolean any() {
      return kind != null ||
        !days.isEmpty() ||
        clock != null ||
        !words.isEmpty();
    }
  }

  private LOBA_ApagarRegras() {
    // Static methods only.
  }

  /**
   * What the rep said, read.
   * @param tipo «tarefa» or «reunião» in his words, or blank
   * @param dia The day in his words, or a week («esta semana», «próxima semana»), or blank
   * @param hora The time in his words, or blank
   * @param palavras Words of the subject, client or contact, or blank
   * @param today Today in the zone of the organisation
   * @return The criteria
   * @throws TypeException When the day or the time is not understood
   */
  public static Criteria criteria(
    String tipo,
    String dia,
    String hora,
    String palavras,
    Date today
  ) {
    Criteria wanted = new Criteria();
    String kind = LOBA_Pesquisa.plain(tipo);
    if (kind.startsWith('tarefa') || kind.startsWith('task')) {
      wanted.kind = KIND_TASK;
    } else if (
      kind.startsWith('reuni') ||
      kind.startsWith('event') ||
      kind.startsWith('meeting')
    ) {
      wanted.kind = KIND_MEETING;
    }
    Set<Date> week = weekOf(dia, today);
    if (week != null) {
      wanted.days.addAll(week);
    } else {
      Date next = LOBA_DataHora.parseDay(
        dia,
        today,
        LOBA_DataHora.Direction.FUTURE
      );
      if (next != null) {
        wanted.days.add(next);
        wanted.days.add(
          LOBA_DataHora.parseDay(dia, today, LOBA_DataHora.Direction.PAST)
        );
      }
    }
    wanted.clock = LOBA_DataHora.parseTime(hora);
    for (String word : cleaned(palavras).split(' ')) {
      if (word.length() >= MIN_WORD) {
        wanted.words.add(word);
      }
    }
    return wanted;
  }

  /**
   * The seven days of a week the rep named instead of a day: «esta semana», «próxima semana», «semana que vem»,
   * «para a semana», «semana passada». Null when he named no week (a day, or nothing).
   * @param text His words (a day, a week, or words that hold one)
   * @param today Today in the zone of the organisation
   * @return Monday to Sunday of that week, or null
   */
  public static Set<Date> weekOf(String text, Date today) {
    String words = cleaned(text);
    Integer offset = null;
    if (
      words.contains('proxima semana') ||
      words.contains('semana que vem') ||
      words.contains('para a semana') ||
      words.contains('para semana')
    ) {
      offset = 7;
    } else if (words.contains('semana passada')) {
      offset = -7;
    } else if (words.contains('esta semana')) {
      offset = 0;
    }
    if (offset == null) {
      return null;
    }
    Date monday = LOBA_PlanoSemana.mondayOf(today).addDays(offset);
    Set<Date> days = new Set<Date>();
    for (Integer i = 0; i < 7; i++) {
      days.add(monday.addDays(i));
    }
    return days;
  }

  /**
   * Whether a task or meeting is what the rep described. A task's hour is its reminder (LOBA Criar tarefa sets it at
   * the hour he said): a task without one never matches an hour, except in the wider search (anyTaskTime).
   * @param record A Task or an Event
   * @param wanted What he said
   * @return True when it matches everything he said
   */
  public static Boolean matches(SObject record, Criteria wanted) {
    Boolean task = isTask(record);
    if (wanted.kind != null && (wanted.kind == KIND_TASK) != task) {
      return false;
    }
    if (
      wanted.clock != null &&
      !(task && wanted.anyTaskTime) &&
      !startsAt(record, wanted.clock)
    ) {
      return false;
    }
    if (!wanted.days.isEmpty() && !wanted.days.contains(dayOf(record))) {
      return false;
    }
    String haystack = cleaned(
      subject(record) +
        ' ' +
        (nameOf(record, 'What') ?? '') +
        ' ' +
        (nameOf(record, 'Who') ?? '')
    );
    for (String word : wanted.words) {
      if (!haystack.contains(word)) {
        return false;
      }
    }
    return true;
  }

  /**
   * Why a record may not be deleted.
   * @param record A Task or an Event, read in user mode with the fields of LOBA_CalendarSelector.selectActivity
   * @param now Now
   * @return The sentence to say, or null when it may go
   */
  public static String refusal(SObject record, Datetime now) {
    return refusal(record, now, true);
  }

  /**
   * Why a record may not be deleted, with or without the question to the database about an email saved on a task.
   * @param record A Task or an Event, read in user mode with the fields of LOBA_CalendarSelector.selectActivity
   * @param now Now
   * @param askForEmail False for records of LOBA_CalendarSelector.selectDeletableTasks, which already leaves those
   * tasks out: a list of candidates is then checked without one query per record
   * @return The sentence to say, or null when it may go
   */
  public static String refusal(
    SObject record,
    Datetime now,
    Boolean askForEmail
  ) {
    Boolean task = isTask(record);
    String name = subject(record);
    if ((Id) record.get('OwnerId') != UserInfo.getUserId()) {
      return LOBA_ApagarTextos.REFUSE_NOT_YOURS;
    }
    if (!task && record.get('IsChild') == true) {
      return format(LOBA_ApagarTextos.REFUSE_INVITEE_COPY, name);
    }
    if (!task && record.get('IsGroupEvent') == true && !guestsAllowed()) {
      return format(LOBA_ApagarTextos.REFUSE_GUESTS, name);
    }
    if (recurring(record)) {
      return format(LOBA_ApagarTextos.REFUSE_RECURRING, name);
    }
    if (task && isEmailTask(record, askForEmail)) {
      return format(LOBA_ApagarTextos.REFUSE_EMAIL, name);
    }
    if (task && record.get('IsClosed') == true) {
      return format(LOBA_ApagarTextos.REFUSE_DONE, name);
    }
    if (!task && endOf(record) <= now) {
      return format(LOBA_ApagarTextos.REFUSE_ENDED, name);
    }
    if (isProtected(name)) {
      return format(LOBA_ApagarTextos.REFUSE_PROTECTED, name);
    }
    return null;
  }

  /**
   * What the rep sees of a record: «quinta 03/12 às 10:00», «para quinta 03/12» or «sem data», then the client, the
   * contact and the plan week when there are any.
   * @param record A Task or an Event
   * @return The pieces, in that order
   */
  public static List<String> details(SObject record) {
    List<String> pieces = new List<String>{ whenText(record) };
    String client = nameOf(record, 'What');
    if (client != null) {
      pieces.add(format(LOBA_ApagarTextos.DETAIL_CLIENT, client));
    }
    String contact = nameOf(record, 'Who');
    if (contact != null) {
      pieces.add(format(LOBA_ApagarTextos.DETAIL_CONTACT, contact));
    }
    Date monday = LOBA_PlanoSemana.mondayOfIsoWeek(
      (String) record.get('LOBA_Plano_Semana__c')
    );
    if (monday != null) {
      pieces.add(format(LOBA_ApagarTextos.DETAIL_PLAN, dayMonth(monday)));
    }
    return pieces;
  }

  /**
   * «a tarefa» or «a reunião».
   * @param record A Task or an Event
   * @return The words
   */
  public static String article(SObject record) {
    return isTask(record)
      ? LOBA_ApagarTextos.ARTICLE_TASK
      : LOBA_ApagarTextos.ARTICLE_MEETING;
  }

  /**
   * «tarefa» or «reunião».
   * @param record A Task or an Event
   * @return The word
   */
  public static String noun(SObject record) {
    return isTask(record)
      ? LOBA_ApagarTextos.NOUN_TASK
      : LOBA_ApagarTextos.NOUN_MEETING;
  }

  /**
   * @param record A Task or an Event
   * @return True for a task
   */
  public static Boolean isTask(SObject record) {
    return record instanceof Task;
  }

  /**
   * @param record A Task or an Event
   * @return Its subject, never null
   */
  public static String subject(SObject record) {
    return (String) record.get('Subject') ?? '';
  }

  /**
   * «30/11» (day and month).
   * @param day A day
   * @return dd/MM
   */
  public static String dayMonth(Date day) {
    return String.valueOf(day.day()).leftPad(2, '0') +
      '/' +
      String.valueOf(day.month()).leftPad(2, '0');
  }

  /** «quinta 03/12». */
  private static String dayText(Date day) {
    return LOBA_DataHora.weekdayName(day) + ' ' + dayMonth(day);
  }

  private static String whenText(SObject record) {
    if (isTask(record)) {
      Date due = (Date) record.get('ActivityDate');
      if (due == null) {
        return LOBA_ApagarTextos.NO_DATE;
      }
      // The reminder's hour, when it is on the due day: the hour the rep gave when he made it.
      Datetime reminder = reminderOf(record);
      return reminder != null &&
        LOBA_DataHora.lisbonDay(reminder) == due
        ? String.format(
            LOBA_ApagarTextos.WHEN_TASK_HOUR,
            new List<String>{ dayText(due), LOBA_DataHora.lisbonTime(reminder) }
          )
        : format(LOBA_ApagarTextos.WHEN_TASK, dayText(due));
    }
    Datetime starts = (Datetime) record.get('StartDateTime');
    if (allDay(record)) {
      return format(LOBA_ApagarTextos.WHEN_ALL_DAY, dayText(starts.dateGmt()));
    }
    return String.format(
      LOBA_ApagarTextos.WHEN_MEETING,
      new List<String>{
        dayText(LOBA_DataHora.lisbonDay(starts)),
        LOBA_DataHora.lisbonTime(starts)
      }
    );
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  /** The day a record is on: a task's due date, a meeting's day in the organisation's zone; null when none. */
  private static Date dayOf(SObject record) {
    if (isTask(record)) {
      return (Date) record.get('ActivityDate');
    }
    Datetime starts = (Datetime) record.get('StartDateTime');
    if (starts == null) {
      return null;
    }
    return allDay(record) ? starts.dateGmt() : LOBA_DataHora.lisbonDay(starts);
  }

  /**
   * An all-day meeting is stored on its days at midnight GMT, whatever the zone: its day is that date, it has no
   * time, and it ends when its last day ends.
   */
  private static Boolean allDay(SObject record) {
    return !isTask(record) && record.get('IsAllDayEvent') == true;
  }

  /** A meeting's start, or a task's reminder when one is set. */
  private static Boolean startsAt(SObject record, Time clock) {
    Datetime starts = isTask(record)
      ? reminderOf(record)
      : (Datetime) record.get('StartDateTime');
    return starts != null &&
      !allDay(record) &&
      LOBA_DataHora.lisbonTime(starts) ==
      String.valueOf(clock.hour()).leftPad(2, '0') + ':' +
      String.valueOf(clock.minute()).leftPad(2, '0');
  }

  /** A task's reminder when one is set, read only when the record carries the fields; null otherwise. */
  private static Datetime reminderOf(SObject record) {
    Map<String, Object> fields = record.getPopulatedFieldsAsMap();
    return fields.get('IsReminderSet') == true
      ? (Datetime) fields.get('ReminderDateTime')
      : null;
  }

  private static Datetime endOf(SObject record) {
    Datetime ends = (Datetime) (record.get('EndDateTime') ??
      record.get('StartDateTime'));
    if (ends != null && allDay(record)) {
      return LOBA_DataHora.lisbon(
        ends.dateGmt().addDays(1),
        Time.newInstance(0, 0, 0, 0)
      );
    }
    return ends;
  }

  private static Boolean recurring(SObject record) {
    if (
      record.get('IsRecurrence') == true ||
      record.get('RecurrenceActivityId') != null
    ) {
      return true;
    }
    // IsRecurrence2 is read only in orgs that have it (LOBA_CalendarSelector asks for it then).
    return record.getPopulatedFieldsAsMap().containsKey('IsRecurrence2') &&
      record.get('IsRecurrence2') == true;
  }

  private static Boolean isEmailTask(SObject record, Boolean askForEmail) {
    String subtype = (String) record.get('TaskSubtype');
    return (subtype != null &&
      EMAIL_SUBTYPES.contains(subtype.toLowerCase())) ||
      (askForEmail && LOBA_CalendarSelector.hasEmail(record.Id));
  }

  /**
   * The days around today the word search looks at.
   * @return Apagar_Janela_Dias, or 31 when it is not set or not above zero
   */
  public static Integer windowDays() {
    Integer days = LOBA_Config.integerOf(KEY_WINDOW_DAYS, DEFAULT_WINDOW_DAYS);
    return days > 0 ? days : DEFAULT_WINDOW_DAYS;
  }

  private static Boolean guestsAllowed() {
    return YES.contains(
      LOBA_Config.fold(LOBA_Config.textOf(KEY_MEETING_WITH_GUESTS, '')).trim()
    );
  }

  private static Boolean isProtected(String name) {
    String plainName = cleaned(name);
    for (
      String listed : LOBA_Config.listOf(
        KEY_PROTECTED_SUBJECTS,
        new List<String>()
      )
    ) {
      String word = cleaned(listed);
      if (String.isNotBlank(word) && plainName.contains(word)) {
        return true;
      }
    }
    return false;
  }

  /** The name of the record a task or meeting points at (What or Who), null when none. */
  private static String nameOf(SObject record, String relationship) {
    SObject related;
    try {
      related = record.getSObject(relationship);
    } catch (SObjectException e) {
      return null;
    }
    return related == null ? null : (String) related.get('Name');
  }

  /** Plain text with only letters and digits, single spaces. */
  private static String cleaned(String text) {
    return LOBA_Pesquisa.plain(text)
      .replaceAll('[^a-z0-9]+', ' ')
      .normalizeSpace();
  }

  private static String format(String label, String value) {
    return String.format(label, new List<String>{ value });
  }
}
