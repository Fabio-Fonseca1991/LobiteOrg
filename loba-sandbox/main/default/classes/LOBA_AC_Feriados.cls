/**
 * The company's holidays, from the org's standard Business Hours and Holidays (Setup → Business Hours). Which Business
 * Hours is the config key Horario_Empresa (LOBA_Config_Org__mdt); when no active one has that name, the org's default
 * Business Hours is used, so the agent keeps working in an org that never created its own. A Business Hours without
 * holidays gives none.
 *
 * A holiday is a Monday-to-Friday day on which the Business Hours opens in a normal week and has no working time at
 * all that day (BusinessHours.diff over the whole day, in the Business Hours' own time zone): the standard engine
 * decides, whatever the hours, the time zone or the way the holiday repeats. The Holiday rows only give the name.
 *
 * Business hours and holidays are configuration, not business data, and reps may lack View Setup, so they are
 * read in system mode; nothing else is read or written.
 *
 * @example
 * Map<Date, String> holidays = LOBA_AC_Feriados.holidays(Date.newInstance(2026, 11, 30), Date.newInstance(2026, 12, 4));
 * // {2026-12-01 => 'Restauração da Independência'} where the Business Hours has that holiday; {} where it has none
 */
public with sharing class LOBA_AC_Feriados {
  private static final String UNNAMED = 'feriado';
  private static final String YEARLY = 'RecursYearly';
  private static final List<String> MONTHS = new List<String>{
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December'
  };
  /** The Business Hours field with each weekday's opening time, Monday first; blank on a day it never opens. */
  private static final List<String> OPENING_FIELDS = new List<String>{
    'MondayStartTime',
    'TuesdayStartTime',
    'WednesdayStartTime',
    'ThursdayStartTime',
    'FridayStartTime'
  };

  /**
   * Holidays a test dictates, by date. A test can't link a Holiday to a Business Hours, and the org's own may have
   * none, so the tests of the callers say which days are holidays. Null, as always outside tests, reads the org.
   */
  @TestVisible
  private static Map<Date, String> fixedHolidays;

  /** The Business Hours found for each configured name, read once per transaction. */
  private static Map<String, BusinessHours> calendars = new Map<String, BusinessHours>();

  private LOBA_AC_Feriados() {
    // Static methods only.
  }

  /**
   * Weekdays between two dates on which the company's Business Hours is closed for a holiday.
   * @param fromDate First day
   * @param toDate Last day
   * @return Holiday name by date; empty when there are no holidays or the dates are missing or reversed
   */
  public static Map<Date, String> holidays(Date fromDate, Date toDate) {
    Map<Date, String> result = new Map<Date, String>();
    if (fromDate == null || toDate == null || toDate < fromDate) {
      return result;
    }
    if (fixedHolidays != null) {
      for (Date day : fixedHolidays.keySet()) {
        if (day >= fromDate && day <= toDate && isWeekday(day)) {
          result.put(day, fixedHolidays.get(day));
        }
      }
      return result;
    }
    BusinessHours company = calendar();
    if (company == null) {
      return result;
    }
    TimeZone zone = TimeZone.getTimeZone(company.TimeZoneSidKey);
    Map<Date, String> names;
    for (Date day = fromDate; day <= toDate; day = day.addDays(1)) {
      if (
        isWeekday(day) &&
        opensOn(company, day) &&
        isClosed(company, zone, day)
      ) {
        // The names are read only when there is a holiday to name.
        names = names ?? holidayNames(fromDate, toDate);
        result.put(day, names.get(day) ?? UNNAMED);
      }
    }
    return result;
  }

  /**
   * The Business Hours whose holidays count: the active one with the configured name, else the org's default.
   * @return The Business Hours, with its time zone and weekday opening times; null only when the org shows none
   */
  @TestVisible
  private static BusinessHours calendar() {
    String configured = LOBA_AC_Config.get(LOBA_AC_Config.BUSINESS_HOURS);
    String key = String.isBlank(configured) ? '' : configured.toLowerCase();
    if (!calendars.containsKey(key)) {
      BusinessHours chosen;
      // A row that is not the default was found by its name, so it wins over the default.
      for (BusinessHours candidate : [
        SELECT
          Id,
          Name,
          IsDefault,
          TimeZoneSidKey,
          MondayStartTime,
          TuesdayStartTime,
          WednesdayStartTime,
          ThursdayStartTime,
          FridayStartTime
        FROM BusinessHours
        WHERE (Name = :configured AND IsActive = TRUE) OR IsDefault = TRUE
        WITH SYSTEM_MODE
        ORDER BY Id
      ]) {
        if (chosen == null || (chosen.IsDefault && !candidate.IsDefault)) {
          chosen = candidate;
        }
      }
      calendars.put(key, chosen);
    }
    return calendars.get(key);
  }

  /**
   * 00:00 of a day in a time zone, as an instant.
   * @param day The day
   * @param zone The time zone
   * @return The instant
   */
  @TestVisible
  private static Datetime startOfDay(Date day, TimeZone zone) {
    Datetime asGmt = Datetime.newInstanceGmt(day, Time.newInstance(0, 0, 0, 0));
    // The zone's offset at the instant itself: on a clock-change day it differs from the one at the same hour in GMT.
    Datetime guess = asGmt.addSeconds(-zone.getOffset(asGmt) / 1000);
    return asGmt.addSeconds(-zone.getOffset(guess) / 1000);
  }

  /**
   * The name of each holiday date between two dates, from Holiday rows (one-off, or yearly on a fixed date).
   * @param rows The org's Holiday rows
   * @param fromDate First day
   * @param toDate Last day
   * @return Holiday name by date
   */
  @TestVisible
  private static Map<Date, String> namesByDate(
    List<Holiday> rows,
    Date fromDate,
    Date toDate
  ) {
    Map<Date, String> byDate = new Map<Date, String>();
    for (Holiday row : rows) {
      for (Date day : occurrences(row, fromDate, toDate)) {
        byDate.put(day, row.Name);
      }
    }
    return byDate;
  }

  private static Boolean isWeekday(Date day) {
    return LOBA_AC_PlanoSemana.weekdayIndex(day) < 5;
  }

  /** Whether the Business Hours opens on that day's weekday in a normal week. */
  private static Boolean opensOn(BusinessHours company, Date day) {
    return company.get(OPENING_FIELDS[LOBA_AC_PlanoSemana.weekdayIndex(day)]) !=
      null;
  }

  /** Whether the Business Hours has no working time at all on that day. */
  private static Boolean isClosed(
    BusinessHours company,
    TimeZone zone,
    Date day
  ) {
    return BusinessHours.diff(
        company.Id,
        startOfDay(day, zone),
        startOfDay(day.addDays(1), zone)
      ) == 0;
  }

  private static Map<Date, String> holidayNames(Date fromDate, Date toDate) {
    return namesByDate(
      [
        SELECT
          Name,
          ActivityDate,
          IsRecurrence,
          RecurrenceType,
          RecurrenceMonthOfYear,
          RecurrenceDayOfMonth
        FROM Holiday
        WITH SYSTEM_MODE
        ORDER BY Name
      ],
      fromDate,
      toDate
    );
  }

  /** Holiday names are matched by date across all Holiday rows of the org, not only those of the chosen Business Hours. */
  private static List<Date> occurrences(
    Holiday row,
    Date fromDate,
    Date toDate
  ) {
    List<Date> days = new List<Date>();
    if (row.IsRecurrence == true && row.RecurrenceType == YEARLY) {
      Integer month = MONTHS.indexOf(row.RecurrenceMonthOfYear) + 1;
      for (Integer year = fromDate.year(); year <= toDate.year(); year++) {
        if (
          month > 0 &&
          row.RecurrenceDayOfMonth != null &&
          row.RecurrenceDayOfMonth <= Date.daysInMonth(year, month)
        ) {
          addIfWithin(
            days,
            Date.newInstance(year, month, row.RecurrenceDayOfMonth),
            fromDate,
            toDate
          );
        }
      }
    } else {
      addIfWithin(days, row.ActivityDate, fromDate, toDate);
    }
    return days;
  }

  private static void addIfWithin(
    List<Date> days,
    Date day,
    Date fromDate,
    Date toDate
  ) {
    if (day != null && day >= fromDate && day <= toDate) {
      days.add(day);
    }
  }
}
