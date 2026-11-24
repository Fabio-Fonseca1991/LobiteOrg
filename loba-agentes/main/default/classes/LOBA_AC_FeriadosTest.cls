/**
 * Tests for the company's holidays (LOBA_AC_Feriados). Business Hours and Holidays are org configuration: a test sees
 * the org's own and can't create them (a Holiday can't be linked to a Business Hours by code). So nothing here expects
 * a Business Hours name or a holiday to exist: the tests read what the org has and check the answer against the
 * standard BusinessHours engine, and the naming rules run on Holiday rows kept in memory.
 */
@IsTest
private class LOBA_AC_FeriadosTest {
  private static final String MISSING = 'Horário que não existe (LOBA_AC_FeriadosTest)';
  /** Six months with a year end and an Easter in them. */
  private static final Date FIRST_DAY = Date.newInstance(2026, 11, 1);
  private static final Date LAST_DAY = Date.newInstance(2027, 4, 30);
  private static final List<String> OPENING_FIELDS = new List<String>{
    'MondayStartTime',
    'TuesdayStartTime',
    'WednesdayStartTime',
    'ThursdayStartTime',
    'FridayStartTime'
  };

  @IsTest
  static void shouldUseTheDefaultBusinessHours_WhenTheConfiguredOneDoesNotExist() {
    Assert.areEqual(
      0,
      [SELECT COUNT() FROM BusinessHours WHERE Name = :MISSING],
      'The test needs a name no Business Hours has'
    );
    BusinessHours orgDefault = [
      SELECT Id, Name
      FROM BusinessHours
      WHERE IsDefault = TRUE
    ];

    LOBA_AC_Config.overrides.put(LOBA_AC_Config.BUSINESS_HOURS, MISSING);
    Id forMissing = LOBA_AC_Feriados.calendar().Id;
    Map<Date, String> holidays = LOBA_AC_Feriados.holidays(FIRST_DAY, LAST_DAY);
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.BUSINESS_HOURS, '');
    Id forBlank = LOBA_AC_Feriados.calendar().Id;
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.BUSINESS_HOURS,
      orgDefault.Name
    );
    Map<Date, String> ofTheDefault = LOBA_AC_Feriados.holidays(
      FIRST_DAY,
      LAST_DAY
    );

    Assert.areEqual(orgDefault.Id, forMissing, 'A name that does not exist');
    Assert.areEqual(orgDefault.Id, forBlank, 'No name');
    // The default's own holidays, or none when it has none (LOBA's sandbox, 2026-11-18): read without an error.
    Assert.areEqual(ofTheDefault, holidays, 'The holidays of the default');
  }

  @IsTest
  static void shouldUseTheConfiguredBusinessHours_WhenItExists() {
    // Any active Business Hours of the org: one that is not the default when there is one, else the default itself.
    BusinessHours picked;
    for (BusinessHours row : [
      SELECT Name, IsDefault
      FROM BusinessHours
      WHERE IsActive = TRUE
      ORDER BY Id
    ]) {
      if (picked == null || (picked.IsDefault && !row.IsDefault)) {
        picked = row;
      }
    }
    Assert.isNotNull(picked, 'Every org has a default Business Hours');
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.BUSINESS_HOURS, picked.Name);

    BusinessHours company = LOBA_AC_Feriados.calendar();

    Assert.areEqual(picked.Name, company.Name, 'The one named in the config');
    Assert.isNotNull(company.TimeZoneSidKey, 'With its time zone');
  }

  @IsTest
  static void shouldCallAHoliday_OnlyAWeekdayTheBusinessHoursIsClosedAllDay() {
    // The org's own Business Hours, whatever it has: every answer is checked against the standard engine, which
    // says when the Business Hours next opens. In an org without holidays the loop proves no weekday is called one.
    BusinessHours company = LOBA_AC_Feriados.calendar();
    TimeZone zone = TimeZone.getTimeZone(company.TimeZoneSidKey);

    Map<Date, String> holidays = LOBA_AC_Feriados.holidays(FIRST_DAY, LAST_DAY);

    for (Date day = FIRST_DAY; day <= LAST_DAY; day = day.addDays(1)) {
      Integer weekday = LOBA_AC_PlanoSemana.weekdayIndex(day);
      Datetime nextOpening = BusinessHours.nextStartDate(
        company.Id,
        LOBA_AC_Feriados.startOfDay(day, zone)
      );
      Boolean opensThatDay =
        nextOpening < LOBA_AC_Feriados.startOfDay(day.addDays(1), zone);
      if (holidays.containsKey(day)) {
        Assert.isTrue(weekday < 5, 'At the weekend: ' + day);
        Assert.isFalse(opensThatDay, 'Called a holiday but opens: ' + day);
        Assert.isTrue(
          String.isNotBlank(holidays.get(day)),
          'A holiday without a name: ' + day
        );
      } else if (weekday < 5 && company.get(OPENING_FIELDS[weekday]) != null) {
        Assert.isTrue(
          opensThatDay,
          'Closed all day but not called a holiday: ' + day
        );
      }
    }
  }

  @IsTest
  static void shouldFindNoHoliday_WhenTheOrgHasNone() {
    if ([SELECT COUNT() FROM Holiday] > 0) {
      // Only an org without Holiday rows (LOBA's sandbox, 2026-11-18) can prove this; where there are holidays,
      // shouldCallAHoliday_OnlyAWeekdayTheBusinessHoursIsClosedAllDay checks each of them.
      return;
    }

    Map<Date, String> holidays = LOBA_AC_Feriados.holidays(FIRST_DAY, LAST_DAY);

    Assert.isTrue(holidays.isEmpty(), 'No Holiday rows: ' + holidays);
  }

  @IsTest
  static void shouldFindNoHoliday_AtAWeekend() {
    Map<Date, String> holidays = LOBA_AC_Feriados.holidays(
      Date.newInstance(2026, 10, 24),
      Date.newInstance(2026, 10, 25)
    );

    Assert.isTrue(holidays.isEmpty(), 'Weekends are not holidays: ' + holidays);
  }

  @IsTest
  static void shouldReturnNothing_WhenTheDatesAreMissingOrReversed() {
    Assert.isTrue(
      LOBA_AC_Feriados.holidays(null, Date.today()).isEmpty(),
      'No start'
    );
    Assert.isTrue(
      LOBA_AC_Feriados.holidays(Date.today(), null).isEmpty(),
      'No end'
    );
    Assert.isTrue(
      LOBA_AC_Feriados.holidays(Date.today(), Date.today().addDays(-1))
        .isEmpty(),
      'End before start'
    );
  }

  @IsTest
  static void shouldNameYearlyAndOneOffHolidays_FromTheirRows() {
    List<Holiday> rows = new List<Holiday>{
      new Holiday(
        Name = 'Restauração da Independência',
        IsRecurrence = true,
        RecurrenceType = 'RecursYearly',
        RecurrenceMonthOfYear = 'December',
        RecurrenceDayOfMonth = 1
      ),
      new Holiday(
        Name = 'Sexta-feira Santa 2027',
        ActivityDate = Date.newInstance(2027, 3, 26)
      ),
      new Holiday(
        Name = 'Sexta-feira Santa 2028',
        ActivityDate = Date.newInstance(2028, 4, 14)
      ),
      // 29 February has no date in a non-leap year: it is skipped there, not named on 1 March.
      new Holiday(
        Name = 'Bissexto',
        IsRecurrence = true,
        RecurrenceType = 'RecursYearly',
        RecurrenceMonthOfYear = 'February',
        RecurrenceDayOfMonth = 29
      ),
      // A yearly row without its month or day names nothing.
      new Holiday(
        Name = 'Incompleto',
        IsRecurrence = true,
        RecurrenceType = 'RecursYearly'
      )
    };

    Map<Date, String> names = LOBA_AC_Feriados.namesByDate(
      rows,
      Date.newInstance(2026, 11, 1),
      Date.newInstance(2028, 3, 31)
    );

    Assert.areEqual(
      new Map<Date, String>{
        Date.newInstance(2026, 12, 1) => 'Restauração da Independência',
        Date.newInstance(2027, 12, 1) => 'Restauração da Independência',
        Date.newInstance(2027, 3, 26) => 'Sexta-feira Santa 2027',
        Date.newInstance(2028, 2, 29) => 'Bissexto'
      },
      names,
      'Each 1 December, Good Friday 2027 and 29 February 2028 only (not 1 March 2027); April 2028 is outside the dates'
    );
  }

  @IsTest
  static void shouldGiveTheWeekdaysATestDictates_BetweenTheDates() {
    LOBA_AC_Feriados.fixedHolidays = new Map<Date, String>{
      Date.newInstance(2026, 12, 1) => 'Terça-feira',
      Date.newInstance(2026, 12, 5) => 'Sábado',
      Date.newInstance(2027, 1, 1) => 'Fora das datas'
    };

    Map<Date, String> holidays = LOBA_AC_Feriados.holidays(
      Date.newInstance(2026, 11, 30),
      Date.newInstance(2026, 12, 6)
    );

    Assert.areEqual(
      new Map<Date, String>{ Date.newInstance(2026, 12, 1) => 'Terça-feira' },
      holidays,
      'As the org read: weekdays only, between the dates'
    );
  }

  @IsTest
  static void shouldTakeTheStartOfTheDay_InTheBusinessHoursTimeZone() {
    TimeZone lisbon = TimeZone.getTimeZone('Europe/Lisbon');
    TimeZone newYork = TimeZone.getTimeZone('America/New_York');
    TimeZone sydney = TimeZone.getTimeZone('Australia/Sydney');

    Assert.areEqual(
      Datetime.newInstanceGmt(2026, 12, 1, 0, 0, 0),
      LOBA_AC_Feriados.startOfDay(Date.newInstance(2026, 12, 1), lisbon),
      'Winter: Lisbon is on GMT'
    );
    Assert.areEqual(
      Datetime.newInstanceGmt(2026, 6, 30, 23, 0, 0),
      LOBA_AC_Feriados.startOfDay(Date.newInstance(2026, 7, 1), lisbon),
      'Summer: Lisbon is GMT+1'
    );
    Assert.areEqual(
      Datetime.newInstanceGmt(2026, 12, 1, 5, 0, 0),
      LOBA_AC_Feriados.startOfDay(Date.newInstance(2026, 12, 1), newYork),
      'Winter: New York is GMT-5'
    );
    // Sunday 4 October 2026: Sydney's clocks go forward at 02:00, so its midnight is still on GMT+10.
    Assert.areEqual(
      Datetime.newInstanceGmt(2026, 10, 3, 14, 0, 0),
      LOBA_AC_Feriados.startOfDay(Date.newInstance(2026, 10, 4), sydney),
      'The offset at that midnight, on a clock-change day'
    );
  }
}
