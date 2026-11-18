/**
 * Tests for the holidays read from the Business Hours "LOBA Portugal" (LOBA_PR_Feriados). Business hours and holidays
 * are org configuration, deployed with Passo 6 (settings/BusinessHours.settings-meta.xml), and visible in tests.
 * Clone of LOBA_FeriadosTest (Quotation Manager v28), 2026-11-18.
 */
@IsTest
private class LOBA_PR_FeriadosTest {
  @IsTest
  static void shouldFindAYearlyNationalHoliday() {
    Map<Date, String> holidays = LOBA_PR_Feriados.holidays(
      Date.newInstance(2026, 11, 30),
      Date.newInstance(2026, 12, 4)
    );

    Assert.areEqual(
      new Map<Date, String>{
        Date.newInstance(2026, 12, 1) => 'Restauração da Independência'
      },
      holidays,
      'Only 1 December that week'
    );
  }

  @IsTest
  static void shouldFindAMovableHoliday() {
    Map<Date, String> holidays = LOBA_PR_Feriados.holidays(
      Date.newInstance(2027, 3, 22),
      Date.newInstance(2027, 3, 26)
    );

    Assert.areEqual(
      'Sexta-feira Santa 2027',
      holidays.get(Date.newInstance(2027, 3, 26)),
      'Good Friday 2027'
    );
    Assert.areEqual(1, holidays.size(), 'No other holiday that week');
  }

  @IsTest
  static void shouldFindNoHoliday_InANormalWeek() {
    Map<Date, String> holidays = LOBA_PR_Feriados.holidays(
      Date.newInstance(2026, 10, 19),
      Date.newInstance(2026, 10, 25)
    );

    Assert.isTrue(holidays.isEmpty(), 'Weekends are not holidays: ' + holidays);
  }

  @IsTest
  static void shouldReturnNothing_WhenTheDatesAreMissingOrReversed() {
    Assert.isTrue(
      LOBA_PR_Feriados.holidays(null, Date.today()).isEmpty(),
      'No start'
    );
    Assert.isTrue(
      LOBA_PR_Feriados.holidays(Date.today(), Date.today().addDays(-1))
        .isEmpty(),
      'End before start'
    );
  }

  @IsTest
  static void shouldTakeMiddayInLisbon_InWinterAndSummer() {
    Assert.areEqual(
      Datetime.newInstanceGmt(2026, 12, 1, 12, 0, 0),
      LOBA_PR_Feriados.middayInLisbon(Date.newInstance(2026, 12, 1)),
      'Winter: Lisbon is on GMT'
    );
    Assert.areEqual(
      Datetime.newInstanceGmt(2026, 7, 1, 11, 0, 0),
      LOBA_PR_Feriados.middayInLisbon(Date.newInstance(2026, 7, 1)),
      'Summer: Lisbon is GMT+1'
    );
  }
}
