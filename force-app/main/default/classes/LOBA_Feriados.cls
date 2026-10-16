/**
 * Holidays of the LOBA sales team, from the standard Business Hours "LOBA Portugal" (Monday to Friday, 09:00–18:00
 * Lisbon) and its Holidays: the Portuguese national holidays (source in settings/BusinessHours.settings-meta.xml;
 * Setup → Business Hours). The week plan books nothing on them.
 *
 * Business hours and holidays are configuration, not business data, and reps may lack View Setup, so they are
 * read in system mode; nothing else is read or written.
 *
 * @example
 * Map<Date, String> holidays = LOBA_Feriados.holidays(Date.newInstance(2026, 11, 30), Date.newInstance(2026, 12, 4));
 * // {2026-12-01 => 'Restauração da Independência'}
 */
public with sharing class LOBA_Feriados {
  /** Name of the Business Hours whose holidays the plan respects. */
  public static final String BUSINESS_HOURS = 'LOBA Portugal';
  private static final String LISBON = 'Europe/Lisbon';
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

  private LOBA_Feriados() {
    // Static methods only.
  }

  /**
   * Weekdays between two dates that fall outside LOBA Portugal's business hours (holidays).
   * @param fromDate First day
   * @param toDate Last day
   * @return Holiday name by date; empty when LOBA Portugal does not exist or the dates are missing
   */
  public static Map<Date, String> holidays(Date fromDate, Date toDate) {
    Map<Date, String> result = new Map<Date, String>();
    if (fromDate == null || toDate == null || toDate < fromDate) {
      return result;
    }
    List<BusinessHours> hours = [
      SELECT Id
      FROM BusinessHours
      WHERE Name = :BUSINESS_HOURS AND IsActive = TRUE
      WITH SYSTEM_MODE
      LIMIT 1
    ];
    if (hours.isEmpty()) {
      return result;
    }
    Map<Date, String> names = holidayNames(fromDate, toDate);
    for (Date day = fromDate; day <= toDate; day = day.addDays(1)) {
      if (
        LOBA_PlanoSemana.weekdayIndex(day) < 5 &&
        !BusinessHours.isWithin(hours[0].Id, middayInLisbon(day))
      ) {
        result.put(day, names.get(day) ?? UNNAMED);
      }
    }
    return result;
  }

  /**
   * 12:00 in Lisbon on a day, as an instant.
   * @param day The day
   * @return The instant
   */
  @TestVisible
  private static Datetime middayInLisbon(Date day) {
    Datetime asGmt = Datetime.newInstanceGmt(
      day,
      Time.newInstance(12, 0, 0, 0)
    );
    return asGmt.addSeconds(
      -TimeZone.getTimeZone(LISBON).getOffset(asGmt) / 1000
    );
  }

  /** Names of the holidays (one-off or yearly) that fall between two dates. */
  private static Map<Date, String> holidayNames(Date fromDate, Date toDate) {
    Map<Date, String> names = new Map<Date, String>();
    for (Holiday holiday : [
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
    ]) {
      for (Date day : occurrences(holiday, fromDate, toDate)) {
        names.put(day, holiday.Name);
      }
    }
    return names;
  }

  private static List<Date> occurrences(
    Holiday holiday,
    Date fromDate,
    Date toDate
  ) {
    List<Date> days = new List<Date>();
    if (holiday.IsRecurrence && holiday.RecurrenceType == YEARLY) {
      Integer month = MONTHS.indexOf(holiday.RecurrenceMonthOfYear) + 1;
      for (Integer year = fromDate.year(); year <= toDate.year(); year++) {
        if (month > 0 && holiday.RecurrenceDayOfMonth != null) {
          addIfWithin(
            days,
            Date.newInstance(year, month, holiday.RecurrenceDayOfMonth),
            fromDate,
            toDate
          );
        }
      }
    } else {
      addIfWithin(days, holiday.ActivityDate, fromDate, toDate);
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
