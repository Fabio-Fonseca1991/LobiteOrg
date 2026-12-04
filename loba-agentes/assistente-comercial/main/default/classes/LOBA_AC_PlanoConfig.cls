/**
 * The week planner's settings (LOBA_Config_Org__mdt keys Capacidade_Planeador and Plano_*), typed and validated. A value
 * that cannot be read never breaks an action: the reader gives the default (LOBA_AC_Config.defaultValue) and
 * problems() names the key and the value. A blank key is the default and never a problem. No client word lives here.
 *
 * @example
 * if (LOBA_AC_PlanoConfig.enabled()) {
 *   List<String> slots = LOBA_AC_PlanoConfig.visitSlots();
 * }
 */
public with sharing class LOBA_AC_PlanoConfig {
  private static final Integer MAX_SLOTS = 10;
  private static final Integer DEFAULT_MAX_VISITS_FLOOR = 4;
  private static final Pattern SLOT_FORMAT = Pattern.compile(
    '([01]?\\d|2[0-3]):[0-5]\\d'
  );
  private static final Pattern POSITIVE_DECIMAL = Pattern.compile(
    '\\d{1,6}(\\.\\d{1,4})?'
  );
  /** What a switch says when off, as LOBA_AC_Pesquisa.plain writes it (the on words are LOBA_AC_Config's). */
  private static final Set<String> OFF_VALUES = new Set<String>{
    'nao',
    'n',
    'false',
    '0',
    'no'
  };

  private LOBA_AC_PlanoConfig() {
    // Static methods only.
  }

  /** Capacidade_Planeador is on. Blank, absent or any other word: off. */
  public static Boolean enabled() {
    return LOBA_AC_Config.isOn(LOBA_AC_Config.CAPABILITY_PLANNER);
  }

  /** ISO weekdays worked (1 Monday ... 7 Sunday), ascending, no repeats; invalid or empty value gives 1..5. */
  public static List<Integer> workDays() {
    List<Integer> days = parseDays(raw(LOBA_AC_Config.PLAN_DAYS));
    return days != null
      ? days
      : parseDays(LOBA_AC_Config.defaultValue(LOBA_AC_Config.PLAN_DAYS));
  }

  /** From this ISO weekday on an empty request plans next week; 1..8 (8 = never); invalid gives 5. */
  public static Integer nextWeekFromDay() {
    return intOf(LOBA_AC_Config.PLAN_NEXT_WEEK_DAY, 1, 8);
  }

  /** Visit start times "HH:mm" (zone()), valid, ascending, no repeats, at most 10; invalid or empty gives the default four. */
  public static List<String> visitSlots() {
    List<String> slots = parseSlots(raw(LOBA_AC_Config.PLAN_VISIT_SLOTS));
    return slots != null
      ? slots
      : parseSlots(
          LOBA_AC_Config.defaultValue(LOBA_AC_Config.PLAN_VISIT_SLOTS)
        );
  }

  /** Minutes per visit, 1..480; invalid gives 60. */
  public static Integer visitMinutes() {
    return intOf(LOBA_AC_Config.PLAN_VISIT_MINUTES, 1, 480);
  }

  /** Visits per day (normal), 1..10; invalid gives 3. */
  public static Integer visitsPerDay() {
    return intOf(LOBA_AC_Config.PLAN_VISITS_PER_DAY, 1, 10);
  }

  /** Visits per day (maximum), never below visitsPerDay; invalid gives max(4, visitsPerDay). */
  public static Integer visitsPerDayMax() {
    Integer normal = visitsPerDay();
    Integer parsed = parseInt(
      raw(LOBA_AC_Config.PLAN_VISITS_PER_DAY_MAX),
      1,
      10
    );
    return Math.max(parsed != null ? parsed : DEFAULT_MAX_VISITS_FLOOR, normal);
  }

  /** Tasks per day, 1..50; invalid gives 6. */
  public static Integer tasksPerDay() {
    return intOf(LOBA_AC_Config.PLAN_TASKS_PER_DAY, 1, 50);
  }

  /** Plano_Um_Local_Por_Dia: a day holds the visits of one place only (isOn). */
  public static Boolean onePlacePerDay() {
    return LOBA_AC_Config.isOn(LOBA_AC_Config.PLAN_ONE_PLACE_PER_DAY);
  }

  /** Plano_Local split on "|": the default place paths, first non-blank wins. Never empty (default Account.BillingCity). */
  public static List<String> placePaths() {
    List<String> paths = splitPaths(raw(LOBA_AC_Config.PLAN_PLACE));
    return paths.isEmpty()
      ? splitPaths(LOBA_AC_Config.defaultValue(LOBA_AC_Config.PLAN_PLACE))
      : paths;
  }

  /** Plano_Sem_Visita (";" list) as LOBA_AC_Pesquisa.plain texts: places whose visits become calls. */
  public static Set<String> noVisitPlaces() {
    Set<String> places = new Set<String>();
    for (
      String place : LOBA_AC_Config.getList(LOBA_AC_Config.PLAN_NO_VISIT_PLACES)
    ) {
      String key = LOBA_AC_Pesquisa.plain(place).trim();
      if (String.isNotBlank(key)) {
        places.add(key);
      }
    }
    return places;
  }

  /** Plano_Km_Max, positive; invalid gives 50. */
  public static Decimal maxKm() {
    Decimal km = parseKm(raw(LOBA_AC_Config.PLAN_MAX_KM));
    return km != null
      ? km
      : parseKm(LOBA_AC_Config.defaultValue(LOBA_AC_Config.PLAN_MAX_KM));
  }

  /** Contact field with the preferred channel (Plano_Campo_Canal). */
  public static String channelField() {
    return textOf(LOBA_AC_Config.PLAN_CHANNEL_FIELD);
  }

  /** Channel API value that means a visit (Plano_Canal_Visita). */
  public static String channelVisit() {
    return textOf(LOBA_AC_Config.PLAN_CHANNEL_VISIT);
  }

  /** Channel API value that means a message (Plano_Canal_Mensagem). */
  public static String channelMessage() {
    return textOf(LOBA_AC_Config.PLAN_CHANNEL_MESSAGE);
  }

  /** Plano_Saltar_Ja_Marcados (isOn). */
  public static Boolean skipAlreadyPlanned() {
    return LOBA_AC_Config.isOn(LOBA_AC_Config.PLAN_SKIP_PLANNED);
  }

  /**
   * Syntactic problems of the planner keys, one pt-PT sentence each, every line starting with «Chave: » (the
   * convention of LOBA_AC_VerificarConfig.keep). A blank key is never a problem; a value that cannot be read is.
   * @return The lines; empty when every key can be read
   */
  public static List<String> problems() {
    List<String> found = new List<String>();
    String days = raw(LOBA_AC_Config.PLAN_DAYS);
    if (String.isNotBlank(days) && parseDays(days) == null) {
      found.add(
        String.format(
          System.Label.LOBA_AC_Plano_CfgDias,
          new List<String>{
            LOBA_AC_Config.PLAN_DAYS,
            days,
            LOBA_AC_Config.defaultValue(LOBA_AC_Config.PLAN_DAYS)
          }
        )
      );
    }
    checkInt(found, LOBA_AC_Config.PLAN_NEXT_WEEK_DAY, 1, 8, null);
    String slots = raw(LOBA_AC_Config.PLAN_VISIT_SLOTS);
    if (String.isNotBlank(slots) && parseSlots(slots) == null) {
      found.add(
        String.format(
          System.Label.LOBA_AC_Plano_CfgHoras,
          new List<String>{
            LOBA_AC_Config.PLAN_VISIT_SLOTS,
            slots,
            LOBA_AC_Config.defaultValue(LOBA_AC_Config.PLAN_VISIT_SLOTS)
          }
        )
      );
    }
    checkInt(found, LOBA_AC_Config.PLAN_VISIT_MINUTES, 1, 480, null);
    checkInt(found, LOBA_AC_Config.PLAN_VISITS_PER_DAY, 1, 10, null);
    checkMaxVisits(found);
    checkInt(found, LOBA_AC_Config.PLAN_TASKS_PER_DAY, 1, 50, null);
    String km = raw(LOBA_AC_Config.PLAN_MAX_KM);
    if (String.isNotBlank(km) && parseKm(km) == null) {
      found.add(
        String.format(
          System.Label.LOBA_AC_Plano_CfgKm,
          new List<String>{
            LOBA_AC_Config.PLAN_MAX_KM,
            km,
            LOBA_AC_Config.defaultValue(LOBA_AC_Config.PLAN_MAX_KM)
          }
        )
      );
    }
    for (
      String key : new List<String>{
        LOBA_AC_Config.CAPABILITY_PLANNER,
        LOBA_AC_Config.PLAN_ONE_PLACE_PER_DAY,
        LOBA_AC_Config.PLAN_SKIP_PLANNED
      }
    ) {
      String value = raw(key);
      if (
        String.isNotBlank(value) &&
        !LOBA_AC_Config.isOn(key) &&
        !OFF_VALUES.contains(LOBA_AC_Pesquisa.plain(value).trim())
      ) {
        found.add(
          String.format(
            System.Label.LOBA_AC_Verificar_InterrutorInvalido,
            new List<String>{ key, value }
          )
        );
      }
    }
    return found;
  }

  // ─── Readers ───

  /** A key's value, trimmed; '' when blank. */
  private static String raw(String key) {
    String value = LOBA_AC_Config.get(key);
    return value == null ? '' : value.trim();
  }

  /** A text key: its value, else the default. */
  private static String textOf(String key) {
    String value = raw(key);
    return String.isBlank(value) ? LOBA_AC_Config.defaultValue(key) : value;
  }

  /** A whole-number key: its value when valid, else the default (always valid). */
  private static Integer intOf(String key, Integer lowest, Integer highest) {
    Integer parsed = parseInt(raw(key), lowest, highest);
    return parsed != null
      ? parsed
      : parseInt(LOBA_AC_Config.defaultValue(key), lowest, highest);
  }

  private static List<String> splitPaths(String text) {
    List<String> paths = new List<String>();
    for (String part : text.split('\\|')) {
      if (String.isNotBlank(part)) {
        paths.add(part.trim());
      }
    }
    return paths;
  }

  // ─── Parsers: null for a blank or invalid value ───

  /** A whole number from lowest to highest; null when it is not one. */
  private static Integer parseInt(
    String text,
    Integer lowest,
    Integer highest
  ) {
    if (String.isBlank(text) || !text.isNumeric() || text.length() > 9) {
      return null;
    }
    Integer parsed = Integer.valueOf(text);
    return parsed >= lowest && parsed <= highest ? parsed : null;
  }

  /** ISO weekdays, ";" between, strictly ascending; null when blank, empty or invalid. */
  private static List<Integer> parseDays(String text) {
    List<Integer> days = new List<Integer>();
    for (String part : text.split(';')) {
      if (String.isBlank(part)) {
        continue;
      }
      Integer day = parseInt(part.trim(), 1, 7);
      if (day == null || (!days.isEmpty() && day <= days[days.size() - 1])) {
        return null;
      }
      days.add(day);
    }
    return days.isEmpty() ? null : days;
  }

  /** "H:mm" or "HH:mm" times, ";" between, strictly ascending, at most 10; written as HH:mm. Null when invalid. */
  private static List<String> parseSlots(String text) {
    List<String> slots = new List<String>();
    for (String part : text.split(';')) {
      if (String.isBlank(part)) {
        continue;
      }
      String slot = part.trim();
      if (!SLOT_FORMAT.matcher(slot).matches()) {
        return null;
      }
      slot = slot.leftPad(5, '0');
      if (
        (!slots.isEmpty() && slot.compareTo(slots[slots.size() - 1]) <= 0) ||
        slots.size() >= MAX_SLOTS
      ) {
        return null;
      }
      slots.add(slot);
    }
    return slots.isEmpty() ? null : slots;
  }

  /** A positive decimal with a point; null otherwise. */
  private static Decimal parseKm(String text) {
    if (String.isBlank(text) || !POSITIVE_DECIMAL.matcher(text).matches()) {
      return null;
    }
    Decimal km = Decimal.valueOf(text);
    return km > 0 ? km : null;
  }

  // ─── Problems ───

  private static void checkInt(
    List<String> found,
    String key,
    Integer lowest,
    Integer highest,
    Integer fallback
  ) {
    String value = raw(key);
    if (String.isNotBlank(value) && parseInt(value, lowest, highest) == null) {
      found.add(
        String.format(
          System.Label.LOBA_AC_Plano_CfgNumero,
          new List<String>{
            key,
            value,
            String.valueOf(lowest),
            String.valueOf(highest),
            fallback != null
              ? String.valueOf(fallback)
              : LOBA_AC_Config.defaultValue(key)
          }
        )
      );
    }
  }

  private static void checkMaxVisits(List<String> found) {
    String key = LOBA_AC_Config.PLAN_VISITS_PER_DAY_MAX;
    String value = raw(key);
    if (String.isBlank(value)) {
      return;
    }
    Integer parsed = parseInt(value, 1, 10);
    if (parsed == null) {
      checkInt(found, key, 1, 10, visitsPerDayMax());
    } else if (parsed < visitsPerDay()) {
      found.add(
        String.format(
          System.Label.LOBA_AC_Plano_CfgMaximo,
          new List<String>{ key, value, String.valueOf(visitsPerDayMax()) }
        )
      );
    }
  }
}
