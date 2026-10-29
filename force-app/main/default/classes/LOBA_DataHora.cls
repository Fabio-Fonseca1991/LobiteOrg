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
  /** Months by their first three letters without accents, January first. */
  private static final List<String> MONTHS = new List<String>{
    'jan',
    'fev',
    'mar',
    'abr',
    'mai',
    'jun',
    'jul',
    'ago',
    'set',
    'out',
    'nov',
    'dez'
  };
  /** "30 de novembro", "30 nov", "30 de novembro de 2026", inside other words ("a semana de 30 de novembro"). */
  private static final Pattern MONTH_NAME = Pattern.compile(
    '\\b(\\d{1,2}) (?:de )?(jan|fev|mar|abr|mai|jun|jul|ago|set|out|nov|dez)[a-z]*(?: (?:de )?(\\d{4}))?\\b'
  );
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
   * Accepts "2026-10-22" (also with a time after it), "22/10/2026", "22/10/26", "22/10" or "dia 22/10", "30 de
   * novembro", "30 nov 2026", "hoje", "amanhã", "depois de amanhã", "ontem", "anteontem", a weekday ("quinta", "na
   * quinta-feira", "próxima segunda": the next one after today, or with PAST the last one before today) and "dia 22"
   * (this month; FUTURE moves a passed day to next month, PAST a coming day to last month). A day and month without a
   * year is the nearest one: "5/1" said in December is next January, "19/10" said on 20/10 is yesterday.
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
        '^(?:dia )?(\\d{1,2})/(\\d{1,2})(?:/(\\d{2}|\\d{4}))?$'
      )
      .matcher(value.toLowerCase());
    if (numeric.find()) {
      if (numeric.group(3) == null) {
        return nearestOccurrence(
          Integer.valueOf(numeric.group(1)),
          Integer.valueOf(numeric.group(2)),
          today,
          text
        );
      }
      String year = numeric.group(3).length() == 2
        ? '20' + numeric.group(3)
        : numeric.group(3);
      return validDay(year, numeric.group(2), numeric.group(1), text);
    }
    String words = LOBA_Pesquisa.plain(value)
      .replaceAll('[^a-z0-9 ]', ' ')
      .normalizeSpace();
    Matcher named = MONTH_NAME.matcher(words);
    if (named.find()) {
      Integer month = MONTHS.indexOf(named.group(2)) + 1;
      return named.group(3) == null
        ? nearestOccurrence(Integer.valueOf(named.group(1)), month, today, text)
        : validDay(named.group(3), String.valueOf(month), named.group(1), text);
    }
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
   * "meio-dia", and the minutes in words: "10 e meia", "10 e um quarto", "10 e três quartos", "11 menos um quarto".
   * @param text What the rep said
   * @return The time; null when the text is blank
   * @throws TypeException When the text is not a time
   */
  public static Time parseTime(String text) {
    if (String.isBlank(text)) {
      return null;
    }
    String words = LOBA_Pesquisa.plain(text).replace('-', ' ').normalizeSpace();
    Integer hour;
    Integer minute;
    if (words.contains('meio dia')) {
      hour = 12;
      minute = minutesInWords(words);
    } else {
      Matcher clock = Pattern.compile('(\\d{1,2})\\s*(?:h|:|\\.)?\\s*(\\d{2})?')
        .matcher(words);
      if (!clock.find()) {
        throw new TypeException('Not a time: ' + text);
      }
      hour = Integer.valueOf(clock.group(1));
      minute = clock.group(2) == null
        ? minutesInWords(words)
        : Integer.valueOf(clock.group(2));
      if ((words.contains('tarde') || words.contains('noite')) && hour < 12) {
        hour += 12;
      }
    }
    if (minute < 0) {
      hour -= 1;
      minute += 60;
    }
    if (hour < 0 || hour > 23 || minute > 59) {
      throw new TypeException('Not a time: ' + text);
    }
    return Time.newInstance(hour, minute, 0, 0);
  }

  /** Minutes said in words after the hour: "e meia" 30, "e um quarto" 15, "e três quartos" 45, "menos um quarto" -15. */
  private static Integer minutesInWords(String words) {
    if (words.contains('e meia')) {
      return 30;
    }
    if (words.contains('e tres quartos')) {
      return 45;
    }
    if (words.contains('e um quarto') || words.contains('e quarto')) {
      return 15;
    }
    if (words.contains('menos um quarto') || words.contains('menos quarto')) {
      return -15;
    }
    return 0;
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
   * «O mais cedo possível»: the next full hour in Lisbon between 09:00 and 19:00 on a weekday; later in the evening or
   * at the weekend, 09:00 of the next weekday. Never an hour that has passed.
   * @param now Now
   * @return The Lisbon day and time, as an instant
   */
  public static Datetime nextWorkingHour(Datetime now) {
    Date day = Date.valueOf(now.format('yyyy-MM-dd', LISBON));
    Integer hour = Math.max(Integer.valueOf(now.format('H', LISBON)) + 1, 9);
    if (hour > 19 || LOBA_PlanoSemana.weekdayIndex(day) > 4) {
      hour = 9;
      day = day.addDays(1);
      while (LOBA_PlanoSemana.weekdayIndex(day) > 4) {
        day = day.addDays(1);
      }
    }
    return lisbon(day, Time.newInstance(hour, 0, 0, 0));
  }

  /**
   * The Lisbon day of an instant.
   * @param moment An instant
   * @return The day in Lisbon
   */
  public static Date lisbonDay(Datetime moment) {
    return Date.valueOf(moment.format('yyyy-MM-dd', LISBON));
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

  /** A day and month without a year: the occurrence nearest to today, last year, this year or next. */
  private static Date nearestOccurrence(
    Integer day,
    Integer month,
    Date today,
    String text
  ) {
    Date nearest;
    for (Integer year = today.year() - 1; year <= today.year() + 1; year++) {
      if (
        month >= 1 &&
        month <= 12 &&
        day >= 1 &&
        day <= Date.daysInMonth(year, month)
      ) {
        Date candidate = Date.newInstance(year, month, day);
        if (
          nearest == null ||
          Math.abs(today.daysBetween(candidate)) <
          Math.abs(today.daysBetween(nearest))
        ) {
          nearest = candidate;
        }
      }
    }
    if (nearest == null) {
      throw new TypeException('Not a day: ' + text);
    }
    return nearest;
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
