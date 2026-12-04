/**
 * The week planner's part of the self-check (LOBA_AC_VerificarConfig, LOBA_AC_VerificarCapacidades): what the planner's
 * settings and source rows say that the org cannot honour. The syntax of the keys is LOBA_AC_PlanoConfig.problems(); this
 * class reads the org: each active row (LOBA_AC_FiltroPlano.problemas), the visit slots against the company's Business
 * Hours, the visit length against the gaps between slots, the channel field and its values on Contact, and whether the
 * Business Hours has any holiday in the next 12 months.
 *
 * Nothing is checked, and nothing read, when the switch is off and no row is active: an org that does not use the planner
 * never sees a line about it. Every line of a key starts «Chave: », every line of a row «Fonte_<id>: ».
 *
 * A time zone that is not one is reported by LOBA_AC_VerificarConfig (Fuso_Horario is shared with the other actions).
 *
 * @example
 * "Plano_Horas_Visita: «08:00» não cabe no horário de expediente de segunda (09:00 às 18:00); o plano marcaria visitas fora de horas."
 * "Planear a semana: sim (Capacidade_Planeador; 3 fontes ativas)."
 */
public with sharing class LOBA_AC_VerificarPlano {
  private static final List<String> START_FIELDS = new List<String>{
    'MondayStartTime',
    'TuesdayStartTime',
    'WednesdayStartTime',
    'ThursdayStartTime',
    'FridayStartTime',
    'SaturdayStartTime',
    'SundayStartTime'
  };
  private static final List<String> END_FIELDS = new List<String>{
    'MondayEndTime',
    'TuesdayEndTime',
    'WednesdayEndTime',
    'ThursdayEndTime',
    'FridayEndTime',
    'SaturdayEndTime',
    'SundayEndTime'
  };
  private static final Integer FULL_DAY = 1440;

  /** The opening times of the company's Business Hours: minutes since midnight in its own zone, by ISO weekday. */
  public class Horario {
    public String zona = 'GMT';
    /** ISO weekday (1 Monday) to [opens, closes]; a day it never opens is absent. */
    public Map<Integer, List<Integer>> dias = new Map<Integer, List<Integer>>();
  }

  /** Test only: the opening times a test dictates (a test cannot create Business Hours). Null reads the org. */
  @TestVisible
  private static Horario horarioOverride;

  /** The accounts with coordinates, read once per transaction (the check is asked once per request). */
  @TestVisible
  private static Integer geocoded;

  private LOBA_AC_VerificarPlano() {
    // Static methods only.
  }

  /**
   * Appends the planner's semantic problems to a list.
   * @param found The problems found so far; this adds to it
   */
  public static void check(List<String> found) {
    List<LOBA_AC_FontePlano> active = activeRows();
    if (!LOBA_AC_PlanoConfig.enabled() && active.isEmpty()) {
      return;
    }
    checkRows(found, active);
    checkSlots(found);
    checkChannel(found);
    checkHolidays(found);
  }

  /**
   * The capability lines of the planner and of the distance between visits.
   * @return Two lines
   */
  public static List<String> capabilityLines() {
    Integer geocoded = geocodedAccounts();
    return new List<String>{
      String.format(
        LOBA_AC_PlanoConfig.enabled()
          ? System.Label.LOBA_AC_Plano_CapSim
          : System.Label.LOBA_AC_Plano_CapNao,
        new List<String>{
          LOBA_AC_Config.CAPABILITY_PLANNER,
          String.valueOf(activeRows().size())
        }
      ),
      String.format(
        geocoded > 0
          ? System.Label.LOBA_AC_Plano_CapDistSim
          : System.Label.LOBA_AC_Plano_CapDistNao,
        new List<String>{ String.valueOf(geocoded) }
      )
    };
  }

  // ─── Rows ───

  /** Every active row, in the planner's order, however many there are. */
  private static List<LOBA_AC_FontePlano> activeRows() {
    List<LOBA_AC_FontePlano> active = new List<LOBA_AC_FontePlano>();
    for (LOBA_AC_FontePlano row : LOBA_AC_FontePlano.todas()) {
      if (row.ativa == true) {
        active.add(row);
      }
    }
    return active;
  }

  /** The rows the planner reads have their problems listed; the ones beyond the limit are only named. */
  private static void checkRows(
    List<String> found,
    List<LOBA_AC_FontePlano> active
  ) {
    Integer position = 0;
    for (LOBA_AC_FontePlano row : active) {
      if (++position > LOBA_AC_FontePlano.MAX_ACTIVE) {
        found.add(
          String.format(
            System.Label.LOBA_AC_Plano_FontePrefixo,
            new List<String>{
              row.id,
              String.format(
                System.Label.LOBA_AC_Plano_FonteDemais,
                new List<String>{
                  String.valueOf(LOBA_AC_FontePlano.MAX_ACTIVE)
                }
              )
            }
          )
        );
      } else {
        found.addAll(LOBA_AC_FiltroPlano.problemas(row));
      }
    }
  }

  // ─── Visit slots ───

  private static void checkSlots(List<String> found) {
    List<String> slots = LOBA_AC_PlanoConfig.visitSlots();
    Integer minutes = LOBA_AC_PlanoConfig.visitMinutes();
    String key = LOBA_AC_Config.PLAN_VISIT_SLOTS;
    for (Integer i = 0; i + 1 < slots.size(); i++) {
      if (minutesOf(slots[i + 1]) - minutesOf(slots[i]) < minutes) {
        found.add(
          String.format(
            System.Label.LOBA_AC_Plano_VerDuracao,
            new List<String>{
              LOBA_AC_Config.PLAN_VISIT_MINUTES,
              String.valueOf(minutes),
              slots[i],
              slots[i + 1],
              key
            }
          )
        );
      }
    }
    Horario hours = horario();
    if (hours == null) {
      return;
    }
    Date monday = LOBA_AC_PlanoSemana.mondayOf(
      LOBA_AC_DataHora.localDay(Datetime.now())
    );
    for (String slot : slots) {
      String line = lineOutside(slot, minutes, monday, hours);
      if (line != null) {
        found.add(line);
      }
    }
  }

  /** The first working day on which a slot does not fit the opening times, as a line; null when it fits every one. */
  private static String lineOutside(
    String slot,
    Integer minutes,
    Date monday,
    Horario hours
  ) {
    for (Integer weekday : LOBA_AC_PlanoConfig.workDays()) {
      Date day = monday.addDays(weekday - 1);
      Datetime start = LOBA_AC_DataHora.inZone(day, timeOf(slot));
      Integer opens = minutesOf(start.format('HH:mm', hours.zona));
      List<Integer> open = hours.dias.get(weekday);
      String name = LOBA_AC_DataHora.weekdayName(day);
      if (open == null) {
        return String.format(
          System.Label.LOBA_AC_Plano_VerSlotFechado,
          new List<String>{ LOBA_AC_Config.PLAN_VISIT_SLOTS, slot, name }
        );
      }
      if (opens < open[0] || opens + minutes > open[1]) {
        return String.format(
          System.Label.LOBA_AC_Plano_VerSlotFora,
          new List<String>{
            LOBA_AC_Config.PLAN_VISIT_SLOTS,
            slot,
            name,
            clock(open[0]) +
            ' às ' +
            clock(open[1])
          }
        );
      }
    }
    return null;
  }

  /**
   * The Business Hours named by Horario_Empresa when active, else the org's default (as LOBA_AC_Feriados finds it).
   * Setup metadata, the same for everyone: read in system mode.
   * @return The opening times; null when the org shows no Business Hours
   */
  private static Horario horario() {
    if (horarioOverride != null) {
      return horarioOverride;
    }
    String configured = String.valueOf(
        LOBA_AC_Config.get(LOBA_AC_Config.BUSINESS_HOURS) ?? ''
      )
      .trim();
    BusinessHours chosen;
    for (BusinessHours candidate : [
      SELECT
        Id,
        IsDefault,
        TimeZoneSidKey,
        MondayStartTime,
        MondayEndTime,
        TuesdayStartTime,
        TuesdayEndTime,
        WednesdayStartTime,
        WednesdayEndTime,
        ThursdayStartTime,
        ThursdayEndTime,
        FridayStartTime,
        FridayEndTime,
        SaturdayStartTime,
        SaturdayEndTime,
        SundayStartTime,
        SundayEndTime
      FROM BusinessHours
      WHERE (Name = :configured AND IsActive = TRUE) OR IsDefault = TRUE
      WITH SYSTEM_MODE
      ORDER BY Id
    ]) {
      if (chosen == null || (chosen.IsDefault && !candidate.IsDefault)) {
        chosen = candidate;
      }
    }
    if (chosen == null) {
      return null;
    }
    Horario result = new Horario();
    result.zona = chosen.TimeZoneSidKey;
    for (Integer i = 0; i < START_FIELDS.size(); i++) {
      Time opens = (Time) chosen.get(START_FIELDS[i]);
      Time closes = (Time) chosen.get(END_FIELDS[i]);
      if (opens != null && closes != null) {
        Integer starts = opens.hour() * 60 + opens.minute();
        Integer ends = closes.hour() * 60 + closes.minute();
        // 00:00 to 00:00 is the whole day; an end at 00:00 is midnight.
        result.dias.put(
          i + 1,
          new List<Integer>{ starts, ends == 0 ? FULL_DAY : ends }
        );
      }
    }
    return result;
  }

  private static Integer minutesOf(String clock) {
    return Integer.valueOf(clock.substringBefore(':')) * 60 +
      Integer.valueOf(clock.substringAfter(':'));
  }

  private static Time timeOf(String clock) {
    Integer total = minutesOf(clock);
    return Time.newInstance(total / 60, Math.mod(total, 60), 0, 0);
  }

  private static String clock(Integer minutes) {
    Integer hour = Math.min(minutes / 60, 24);
    return String.valueOf(hour).leftPad(2, '0') +
      ':' +
      String.valueOf(Math.mod(minutes, 60)).leftPad(2, '0');
  }

  // ─── Channel ───

  private static void checkChannel(List<String> found) {
    String key = LOBA_AC_Config.PLAN_CHANNEL_FIELD;
    String fieldName = LOBA_AC_PlanoConfig.channelField();
    Schema.SObjectField field = Schema.SObjectType.Contact.fields.getMap()
      .get(fieldName);
    if (field == null || !field.getDescribe().isAccessible()) {
      found.add(
        String.format(
          System.Label.LOBA_AC_Plano_VerCanalCampo,
          new List<String>{ key, fieldName }
        )
      );
      return;
    }
    Schema.DescribeFieldResult describe = field.getDescribe();
    if (describe.getType() != Schema.DisplayType.PICKLIST) {
      return;
    }
    Set<String> values = new Set<String>();
    for (Schema.PicklistEntry entry : describe.getPicklistValues()) {
      if (entry.isActive()) {
        values.add(entry.getValue().toLowerCase());
      }
    }
    for (
      List<String> pair : new List<List<String>>{
        new List<String>{
          LOBA_AC_Config.PLAN_CHANNEL_VISIT,
          LOBA_AC_PlanoConfig.channelVisit()
        },
        new List<String>{
          LOBA_AC_Config.PLAN_CHANNEL_MESSAGE,
          LOBA_AC_PlanoConfig.channelMessage()
        }
      }
    ) {
      if (!values.contains(pair[1].toLowerCase())) {
        found.add(
          String.format(
            System.Label.LOBA_AC_Plano_VerCanalValor,
            new List<String>{ pair[0], pair[1], fieldName }
          )
        );
      }
    }
  }

  // ─── Holidays ───

  /** The planner skips holidays only when the Business Hours knows them: none in a year is almost surely a gap. */
  private static void checkHolidays(List<String> found) {
    Date today = LOBA_AC_DataHora.localDay(Datetime.now());
    if (LOBA_AC_Feriados.holidays(today, today.addMonths(12)).isEmpty()) {
      found.add(
        String.format(
          System.Label.LOBA_AC_Plano_VerSemFeriados,
          new List<String>{ LOBA_AC_Config.BUSINESS_HOURS }
        )
      );
    }
  }

  // ─── Capabilities ───

  /** Accounts the user can see with coordinates; 0 when the object or the field is out of reach. Read once per transaction. */
  private static Integer geocodedAccounts() {
    if (geocoded == null) {
      geocoded = 0;
      Schema.DescribeFieldResult latitude = Account.BillingLatitude.getDescribe();
      if (
        Schema.SObjectType.Account.isAccessible() && latitude.isAccessible()
      ) {
        geocoded = [
          SELECT COUNT()
          FROM Account
          WHERE BillingLatitude != NULL
          WITH USER_MODE
        ];
      }
    }
    return geocoded;
  }
}
