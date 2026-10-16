/**
 * Days and times in the rep's own words, and Lisbon local time (Passo 6). The agent passes what the rep said
 * ("amanhã", "quinta", "dia 22", "22/10", "2026-10-22"; "15h", "15:30", "3 da tarde"), so Apex, not the model, turns
 * it into a date. Times are Europe/Lisbon whatever the user's time zone.
 *
 * @example
 * Date day = LOBA_DataHora.parseDay('quinta', Date.today(), LOBA_DataHora.Direction.FUTURE);
 * Datetime starts = LOBA_DataHora.lisbon(day, LOBA_DataHora.parseTime('15h'));
 */
public with sharing class LOBA_DataHora {
  /** The sales team's time zone. */
  public static final String LISBON = 'Europe/Lisbon';
  /** Weekdays without accents, Monday first (as LOBA_PlanoSemana.weekdayIndex counts them). */
  private static final List<String> WEEKDAYS = new List<String>{
    'segunda',
    'terca',
    'quarta',
    'quinta',
    'sexta',
    'sabado',
    'domingo'
  };
  private static final Map<String, Integer> DAYS_FROM_TODAY = new Map<String, Integer>{
    'hoje' => 0,
    'amanha' => 1,
    'depois de amanha' => 2,
    'ontem' => -1,
    'anteontem' => -2
  };

  /**
   * Which way a weekday or "dia 22" points: forward for tasks and meetings, back for logging what happened.
   */
  public enum Direction {
    FUTURE,
    PAST
  }

  private LOBA_DataHora() {
    // Static methods only.
  }

  /**
   * A day from the rep's words.
   *
   * Accepts "2026-10-22" (also with a time after it), "22/10/2026", "22/10/26", "22/10" (this year), "hoje",
   * "amanhã", "depois de amanhã", "ontem", "anteontem", a weekday ("quinta", "na quinta-feira", "próxima segunda":
   * the next one after today, or with PAST the last one before today) and "dia 22" (this month; FUTURE moves a
   * passed day to next month, PAST a coming day to last month).
   * @param text What the rep said
   * @param today Today
   * @param towards FUTURE or PAST, for weekdays and "dia N"
   * @return The day; null when the text is blank
   * @throws TypeException When the text is not a day
   */
  public static Date parseDay(String text, Date today, Direction towards) {
    if (String.isBlank(text)) {
      return null;
    }
    String value = text.trim();
    Matcher iso = Pattern.compile('^(\\d{4})-(\\d{1,2})-(\\d{1,2})')
      .matcher(value);
    if (iso.find()) {
      return validDay(iso.group(1), iso.group(2), iso.group(3), text);
    }
    Matcher numeric = Pattern.compile(
        '^(\\d{1,2})/(\\d{1,2})(?:/(\\d{2}|\\d{4}))?$'
      )
      .matcher(value);
    if (numeric.find()) {
      String year = numeric.group(3) == null
        ? String.valueOf(today.year())
        : (numeric.group(3).length() == 2
            ? '20' + numeric.group(3)
            : numeric.group(3));
      return validDay(year, numeric.group(2), numeric.group(1), text);
    }
    String words = LOBA_Pesquisa.plain(value)
      .replaceAll('[^a-z0-9 ]', ' ')
      .normalizeSpace();
    Date relative = relativeDay(words, today);
    if (relative != null) {
      return relative;
    }
    Integer weekday = weekdayIn(words);
    if (weekday != null) {
      return nearestWeekday(weekday, today, towards);
    }
    Matcher monthDay = Pattern.compile('^(?:dia )?(\\d{1,2})$').matcher(words);
    if (monthDay.find()) {
      return dayOfMonth(
        Integer.valueOf(monthDay.group(1)),
        today,
        towards,
        text
      );
    }
    throw new TypeException('Not a day: ' + text);
  }

  /**
   * A time from the rep's words: "15", "15h", "15h30", "15:30", "15.30", "às 9h", "3 da tarde", "8 da noite",
   * "meio-dia".
   * @param text What the rep said
   * @return The time; null when the text is blank
   * @throws TypeException When the text is not a time
   */
  public static Time parseTime(String text) {
    if (String.isBlank(text)) {
      return null;
    }
    String words = LOBA_Pesquisa.plain(text).replace('-', ' ').normalizeSpace();
    if (words.contains('meio dia')) {
      return Time.newInstance(12, 0, 0, 0);
    }
    Matcher clock = Pattern.compile('(\\d{1,2})\\s*(?:h|:|\\.)?\\s*(\\d{2})?')
      .matcher(words);
    if (!clock.find()) {
      throw new TypeException('Not a time: ' + text);
    }
    Integer hour = Integer.valueOf(clock.group(1));
    Integer minute = clock.group(2) == null
      ? 0
      : Integer.valueOf(clock.group(2));
    if ((words.contains('tarde') || words.contains('noite')) && hour < 12) {
      hour += 12;
    }
    if (hour > 23 || minute > 59) {
      throw new TypeException('Not a time: ' + text);
    }
    return Time.newInstance(hour, minute, 0, 0);
  }

  /**
   * A Lisbon local date and time as an instant (summer time included).
   * @param day The day
   * @param localTime The time in Lisbon
   * @return The instant
   */
  public static Datetime lisbon(Date day, Time localTime) {
    Datetime asGmt = Datetime.newInstanceGmt(day, localTime);
    return asGmt.addSeconds(
      -TimeZone.getTimeZone(LISBON).getOffset(asGmt) / 1000
    );
  }

  /**
   * "HH:mm" in Lisbon.
   * @param moment An instant
   * @return The time as the rep reads it
   */
  public static String lisbonTime(Datetime moment) {
    return moment.format('HH:mm', LISBON);
  }

  /**
   * The weekday's name, e.g. "quinta".
   * @param day A day
   * @return segunda, terça, quarta, quinta, sexta, sábado or domingo
   */
  public static String weekdayName(Date day) {
    return new List<String>{
      'segunda',
      'terça',
      'quarta',
      'quinta',
      'sexta',
      'sábado',
      'domingo'
    }[LOBA_PlanoSemana.weekdayIndex(day)];
  }

  private static Date relativeDay(String words, Date today) {
    String key = words.removeStart('para ').removeStart('de ');
    return DAYS_FROM_TODAY.containsKey(key)
      ? today.addDays(DAYS_FROM_TODAY.get(key))
      : null;
  }

  /** Index (0 Monday … 6 Sunday) of the first weekday named in the words; null when none. */
  private static Integer weekdayIn(String words) {
    for (String word : words.split(' ')) {
      Integer index = WEEKDAYS.indexOf(word);
      if (index >= 0) {
        return index;
      }
    }
    return null;
  }

  private static Date nearestWeekday(
    Integer weekday,
    Date today,
    Direction towards
  ) {
    Integer todayIndex = LOBA_PlanoSemana.weekdayIndex(today);
    if (towards == Direction.PAST) {
      Integer back = Math.mod(todayIndex - weekday + 7, 7);
      return today.addDays(-(back == 0 ? 7 : back));
    }
    Integer ahead = Math.mod(weekday - todayIndex + 7, 7);
    return today.addDays(ahead == 0 ? 7 : ahead);
  }

  private static Date dayOfMonth(
    Integer day,
    Date today,
    Direction towards,
    String text
  ) {
    Date month = today.toStartOfMonth();
    Date candidate = safeDay(month, day, text);
    if (towards == Direction.FUTURE && candidate < today) {
      candidate = safeDay(month.addMonths(1), day, text);
    } else if (towards == Direction.PAST && candidate > today) {
      candidate = safeDay(month.addMonths(-1), day, text);
    }
    return candidate;
  }

  private static Date safeDay(Date month, Integer day, String text) {
    if (day < 1 || day > Date.daysInMonth(month.year(), month.month())) {
      throw new TypeException('Not a day: ' + text);
    }
    return Date.newInstance(month.year(), month.month(), day);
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
}
