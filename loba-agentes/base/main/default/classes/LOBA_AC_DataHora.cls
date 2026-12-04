/**
 * Days and times in the rep's own words, and local time (Passo 6). The agent passes what the rep said
 * ("amanhã", "quinta", "dia 22", "22/10", "2026-10-22"; "15h", "15:30", "3 da tarde"), so Apex, not the model, turns
 * it into a date. Local means one zone for every action: the setting Fuso_Horario when the org sets a valid one, else
 * the running user's own time zone (zone()); "today" is the day there (today()), never the server's.
 *
 * @example
 * Date day = LOBA_AC_DataHora.parseDay('quinta', LOBA_AC_DataHora.today(), LOBA_AC_DataHora.Direction.FUTURE);
 * Datetime starts = LOBA_AC_DataHora.inZone(day, LOBA_AC_DataHora.parseTime('15h'));
 */
public with sharing class LOBA_AC_DataHora {
  /** Weekdays without accents, Monday first (as LOBA_AC_PlanoSemana.weekdayIndex counts them). */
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
  /** The words of «anula o plano da semana de dd/MM»: «semana de» before a numeric day names the same day. */
  private static final String WEEK_OF = '(?i:(?:a |da )?semana de )?';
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
  /** "daqui a 3 dias", "daqui a uma semana", "dentro de duas semanas". */
  private static final Pattern IN_DAYS = Pattern.compile(
    '^(?:daqui a|dentro de) ([a-z0-9]+) (dia|dias|semana|semanas)$'
  );
  /** Numbers said in words, without accents: hours ("às duas da tarde") and counts ("daqui a três dias"). */
  private static final Map<String, Integer> NUMBER_WORDS = new Map<String, Integer>{
    'um' => 1,
    'uma' => 1,
    'dois' => 2,
    'duas' => 2,
    'tres' => 3,
    'quatro' => 4,
    'cinco' => 5,
    'seis' => 6,
    'sete' => 7,
    'oito' => 8,
    'nove' => 9,
    'dez' => 10,
    'onze' => 11,
    'doze' => 12,
    'quinze' => 15
  };
  /** Minutes said after the hour; the longest phrase found wins ("e vinte e cinco" over "e vinte" and "e cinco"). */
  private static final Map<String, Integer> MINUTE_WORDS = new Map<String, Integer>{
    'e cinco' => 5,
    'e dez' => 10,
    'e um quarto' => 15,
    'e quarto' => 15,
    'e vinte' => 20,
    'e vinte e cinco' => 25,
    'e meia' => 30,
    'e trinta' => 30,
    'e trinta e cinco' => 35,
    'e quarenta' => 40,
    'e quarenta e cinco' => 45,
    'e tres quartos' => 45,
    'e cinquenta' => 50,
    'e cinquenta e cinco' => 55,
    'menos cinco' => -5,
    'menos dez' => -10,
    'menos um quarto' => -15,
    'menos quarto' => -15,
    'menos vinte' => -20,
    'menos vinte e cinco' => -25
  };

  /**
   * Which way a weekday or "dia 22" points: forward for tasks and meetings, back for logging what happened.
   */
  public enum Direction {
    FUTURE,
    PAST
  }

  private LOBA_AC_DataHora() {
    // Static methods only.
  }

  /**
   * A day from the rep's words.
   *
   * Accepts "2026-10-22" (also with a time after it), "22/10/2026", "22/10/26", "22/10" or "dia 22/10", "30 de
   * novembro", "30 nov 2026", "hoje", "amanhã", "depois de amanhã", "ontem", "anteontem", "daqui a 3 dias", "daqui a
   * uma semana", a weekday ("quinta", "na quinta-feira", "próxima segunda": the next one after today, or with PAST the
   * last one before today) and "dia 22" (this month; FUTURE moves a passed day to next month, PAST a coming day to last
   * month). A day and month without a year is the nearest one: "5/1" said in December is next January, "19/10" said on
   * 20/10 is yesterday.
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
    Matcher iso = Pattern.compile(
        '^' + WEEK_OF + '(\\d{4})-(\\d{1,2})-(\\d{1,2})'
      )
      .matcher(value);
    if (iso.find()) {
      return validDay(iso.group(1), iso.group(2), iso.group(3), text);
    }
    Matcher numeric = Pattern.compile(
        '^' + WEEK_OF + '(?:dia )?(\\d{1,2})/(\\d{1,2})(?:/(\\d{2}|\\d{4}))?$'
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
    String words = LOBA_AC_Pesquisa.plain(value)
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
   * "meio-dia", the hour in words ("às duas da tarde", "às dez") and the minutes in words or after "e" or "menos": "10 e
   * meia", "10 e um quarto", "10 e três quartos", "11 menos um quarto", "10 e vinte", "15 e 20", "11 menos 10".
   * @param text What the rep said
   * @return The time; null when the text is blank
   * @throws TypeException When the text is not a time
   */
  public static Time parseTime(String text) {
    if (String.isBlank(text)) {
      return null;
    }
    String words = LOBA_AC_Pesquisa.plain(text)
      .replace('-', ' ')
      .normalizeSpace();
    if (!words.containsAny('0123456789')) {
      words = hourInDigits(words);
    }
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

  /** "as duas da tarde" → "as 2 da tarde": the first number word becomes the hour; the minutes stay in words. */
  private static String hourInDigits(String words) {
    List<String> tokens = words.replaceAll('[^a-z ]', ' ')
      .normalizeSpace()
      .split(' ');
    for (Integer i = 0; i < tokens.size(); i++) {
      if (NUMBER_WORDS.containsKey(tokens[i])) {
        tokens[i] = String.valueOf(NUMBER_WORDS.get(tokens[i]));
        return String.join(tokens, ' ');
      }
    }
    return words;
  }

  /** Minutes after the hour: "e 20" 20, "menos 10" -10, or in words ("e meia" 30, "menos um quarto" -15); else 0. */
  private static Integer minutesInWords(String words) {
    String plain = words.replaceAll('[^a-z0-9 ]', ' ').normalizeSpace();
    Matcher digits = Pattern.compile('\\b(e|menos) (\\d{1,2})\\b')
      .matcher(plain);
    if (digits.find()) {
      Integer minutes = Integer.valueOf(digits.group(2));
      return digits.group(1) == 'e' ? minutes : -minutes;
    }
    String padded = ' ' + plain + ' ';
    String longest;
    for (String phrase : MINUTE_WORDS.keySet()) {
      if (
        padded.contains(' ' + phrase + ' ') &&
        (longest == null ||
        phrase.length() > longest.length())
      ) {
        longest = phrase;
      }
    }
    return longest == null ? 0 : MINUTE_WORDS.get(longest);
  }

  /**
   * Kept for code built on version 0.4: an org that upgrades installs the base before the agents, and until then their
   * old classes call these names. The zone is zone(), no longer always Lisbon. New code calls inZone().
   * @param day The day
   * @param localTime The local time
   * @return The instant
   */
  public static Datetime lisbon(Date day, Time localTime) {
    return inZone(day, localTime);
  }

  /**
   * «O mais cedo possível»: the next full local hour between 09:00 and 19:00 on a working day; later in the evening,
   * at the weekend or on a holiday (LOBA_AC_Feriados), 09:00 of the next working day. Never an hour that has passed.
   * @param now Now
   * @return The local day and time, as an instant
   */
  public static Datetime nextWorkingHour(Datetime now) {
    Date day = localDay(now);
    Integer hour = Math.max(Integer.valueOf(now.format('H', zone())) + 1, 9);
    Map<Date, String> holidays = LOBA_AC_Feriados.holidays(
      day,
      day.addDays(14)
    );
    if (hour > 19 || !isWorkingDay(day, holidays)) {
      hour = 9;
      day = day.addDays(1);
      while (!isWorkingDay(day, holidays)) {
        day = day.addDays(1);
      }
    }
    return inZone(day, Time.newInstance(hour, 0, 0, 0));
  }

  private static Boolean isWorkingDay(Date day, Map<Date, String> holidays) {
    return LOBA_AC_PlanoSemana.weekdayIndex(day) <= 4 &&
      !holidays.containsKey(day);
  }

  /**
   * Kept for code built on version 0.4 (see lisbon()): the day in zone(). New code calls localDay().
   * @param moment An instant
   * @return The local day
   */
  public static Date lisbonDay(Datetime moment) {
    return localDay(moment);
  }

  /**
   * Kept for code built on version 0.4 (see lisbon()): "HH:mm" in zone(). New code calls localTime().
   * @param moment An instant
   * @return The time as the rep reads it
   */
  public static String lisbonTime(Datetime moment) {
    return localTime(moment);
  }

  /**
   * Today in zone(): the rep's day, not the server's (Date.today() is the running user's, which is not the org's setting).
   * @return The local day now
   */
  public static Date today() {
    return localDay(Datetime.now());
  }

  /**
   * The zone every action uses: the setting Fuso_Horario when valid, else the running user's own time zone.
   * @return A time zone id, e.g. Europe/Lisbon
   */
  public static String zone() {
    String configured = LOBA_AC_Config.get(LOBA_AC_Config.TIME_ZONE);
    return configured != null && isValidZone(configured.trim())
      ? configured.trim()
      : UserInfo.getTimeZone().getID();
  }

  /** Whether a text is a time zone id the platform knows (it answers GMT for one it does not). */
  public static Boolean isValidZone(String id) {
    return String.isNotBlank(id) &&
      (id.equals('GMT') || TimeZone.getTimeZone(id).getID().equals(id));
  }

  /**
   * A local date and time in {@link #zone} as an instant.
   * @param day The day
   * @param localTime The time in that zone
   * @return The instant
   */
  public static Datetime inZone(Date day, Time localTime) {
    Datetime asGmt = Datetime.newInstanceGmt(day, localTime);
    TimeZone zoneOf = TimeZone.getTimeZone(zone());
    // The offset belongs to the real instant, which is not asGmt: correct once, so a change of summer time is right.
    Datetime guess = asGmt.addSeconds(-zoneOf.getOffset(asGmt) / 1000);
    return asGmt.addSeconds(-zoneOf.getOffset(guess) / 1000);
  }

  /** The day of an instant in {@link #zone}; null for none. */
  public static Date localDay(Datetime moment) {
    return moment == null
      ? null
      : Date.valueOf(moment.format('yyyy-MM-dd', zone()));
  }

  /** "HH:mm" of an instant in {@link #zone}; null for none. */
  public static String localTime(Datetime moment) {
    return moment == null ? null : moment.format('HH:mm', zone());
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
    }[LOBA_AC_PlanoSemana.weekdayIndex(day)];
  }

  private static Date relativeDay(String words, Date today) {
    String key = words.removeStart('para ').removeStart('de ');
    if (DAYS_FROM_TODAY.containsKey(key)) {
      return today.addDays(DAYS_FROM_TODAY.get(key));
    }
    Matcher ahead = IN_DAYS.matcher(key);
    if (!ahead.find()) {
      return null;
    }
    Integer count = ahead.group(1).isNumeric()
      ? Integer.valueOf(ahead.group(1))
      : NUMBER_WORDS.get(ahead.group(1));
    if (count == null) {
      return null;
    }
    return today.addDays(
      ahead.group(2).startsWith('semana') ? count * 7 : count
    );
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
    Integer todayIndex = LOBA_AC_PlanoSemana.weekdayIndex(today);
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
