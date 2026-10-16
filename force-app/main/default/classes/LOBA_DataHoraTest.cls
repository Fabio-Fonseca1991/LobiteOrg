/**
 * Tests for days and times in the rep's words (LOBA_DataHora), from Wednesday 14 October 2026.
 */
@IsTest
private class LOBA_DataHoraTest {
  private static final Date WEDNESDAY = Date.newInstance(2026, 10, 14);
  private static final LOBA_DataHora.Direction FUTURE = LOBA_DataHora.Direction.FUTURE;
  private static final LOBA_DataHora.Direction PAST = LOBA_DataHora.Direction.PAST;

  @IsTest
  static void shouldReadWrittenDates() {
    Date day = Date.newInstance(2026, 10, 22);
    Assert.areEqual(
      day,
      LOBA_DataHora.parseDay('2026-10-22', WEDNESDAY, FUTURE),
      'ISO'
    );
    Assert.areEqual(
      day,
      LOBA_DataHora.parseDay('2026-10-22T15:00:00Z', WEDNESDAY, FUTURE),
      'ISO with a time'
    );
    Assert.areEqual(
      day,
      LOBA_DataHora.parseDay('22/10/2026', WEDNESDAY, FUTURE),
      'Portuguese'
    );
    Assert.areEqual(
      day,
      LOBA_DataHora.parseDay('22/10/26', WEDNESDAY, FUTURE),
      'Two-digit year'
    );
    Assert.areEqual(
      day,
      LOBA_DataHora.parseDay('22/10', WEDNESDAY, FUTURE),
      'This year'
    );
    Assert.isNull(LOBA_DataHora.parseDay('  ', WEDNESDAY, FUTURE), 'Blank');
  }

  @IsTest
  static void shouldReadRelativeDays() {
    Assert.areEqual(
      WEDNESDAY,
      LOBA_DataHora.parseDay('hoje', WEDNESDAY, FUTURE),
      'Today'
    );
    Assert.areEqual(
      WEDNESDAY.addDays(1),
      LOBA_DataHora.parseDay('Amanhã', WEDNESDAY, FUTURE),
      'Tomorrow'
    );
    Assert.areEqual(
      WEDNESDAY.addDays(2),
      LOBA_DataHora.parseDay('depois de amanhã', WEDNESDAY, FUTURE),
      'In two days'
    );
    Assert.areEqual(
      WEDNESDAY.addDays(-1),
      LOBA_DataHora.parseDay('ontem', WEDNESDAY, PAST),
      'Yesterday'
    );
  }

  @IsTest
  static void shouldReadAWeekdayForward_AfterToday() {
    Assert.areEqual(
      Date.newInstance(2026, 10, 15),
      LOBA_DataHora.parseDay('quinta', WEDNESDAY, FUTURE),
      'Tomorrow is Thursday'
    );
    Assert.areEqual(
      Date.newInstance(2026, 10, 15),
      LOBA_DataHora.parseDay('na quinta-feira', WEDNESDAY, FUTURE),
      'With words around'
    );
    Assert.areEqual(
      Date.newInstance(2026, 10, 19),
      LOBA_DataHora.parseDay('próxima segunda', WEDNESDAY, FUTURE),
      'Next Monday'
    );
    Assert.areEqual(
      Date.newInstance(2026, 10, 21),
      LOBA_DataHora.parseDay('quarta', WEDNESDAY, FUTURE),
      'Today\'s weekday means next week'
    );
  }

  @IsTest
  static void shouldReadAWeekdayBack_BeforeToday() {
    Assert.areEqual(
      Date.newInstance(2026, 10, 12),
      LOBA_DataHora.parseDay('segunda', WEDNESDAY, PAST),
      'Last Monday'
    );
    Assert.areEqual(
      Date.newInstance(2026, 10, 9),
      LOBA_DataHora.parseDay('sexta', WEDNESDAY, PAST),
      'Last Friday'
    );
  }

  @IsTest
  static void shouldReadADayOfTheMonth_InTheRightMonth() {
    Assert.areEqual(
      Date.newInstance(2026, 10, 20),
      LOBA_DataHora.parseDay('dia 20', WEDNESDAY, FUTURE),
      'Later this month'
    );
    Assert.areEqual(
      Date.newInstance(2026, 11, 10),
      LOBA_DataHora.parseDay('dia 10', WEDNESDAY, FUTURE),
      'Passed: next month'
    );
    Assert.areEqual(
      Date.newInstance(2026, 9, 20),
      LOBA_DataHora.parseDay('20', WEDNESDAY, PAST),
      'Coming: last month'
    );
  }

  @IsTest
  static void shouldRefuseWordsThatAreNotADay() {
    for (
      String text : new List<String>{
        'em breve',
        '31/02/2026',
        '2026-13-01',
        'dia 32'
      }
    ) {
      try {
        LOBA_DataHora.parseDay(text, WEDNESDAY, FUTURE);
        Assert.fail('Should refuse ' + text);
      } catch (TypeException e) {
        Assert.isTrue(e.getMessage().startsWith('Not a day'), e.getMessage());
      }
    }
  }

  @IsTest
  static void shouldReadTimes() {
    Assert.areEqual(
      Time.newInstance(15, 0, 0, 0),
      LOBA_DataHora.parseTime('15h'),
      '15h'
    );
    Assert.areEqual(
      Time.newInstance(15, 30, 0, 0),
      LOBA_DataHora.parseTime('15h30'),
      '15h30'
    );
    Assert.areEqual(
      Time.newInstance(15, 30, 0, 0),
      LOBA_DataHora.parseTime('15:30'),
      '15:30'
    );
    Assert.areEqual(
      Time.newInstance(9, 0, 0, 0),
      LOBA_DataHora.parseTime('às 9h'),
      'às 9h'
    );
    Assert.areEqual(
      Time.newInstance(15, 0, 0, 0),
      LOBA_DataHora.parseTime('3 da tarde'),
      'afternoon'
    );
    Assert.areEqual(
      Time.newInstance(20, 0, 0, 0),
      LOBA_DataHora.parseTime('8 da noite'),
      'evening'
    );
    Assert.areEqual(
      Time.newInstance(12, 0, 0, 0),
      LOBA_DataHora.parseTime('meio-dia'),
      'noon'
    );
    Assert.isNull(LOBA_DataHora.parseTime(null), 'Blank');
  }

  @IsTest
  static void shouldRefuseWordsThatAreNotATime() {
    for (String text : new List<String>{ 'cedo', '25h', '10:75' }) {
      try {
        LOBA_DataHora.parseTime(text);
        Assert.fail('Should refuse ' + text);
      } catch (TypeException e) {
        Assert.isTrue(e.getMessage().startsWith('Not a time'), e.getMessage());
      }
    }
  }

  @IsTest
  static void shouldConvertLisbonTime_InWinterAndSummer() {
    Assert.areEqual(
      Datetime.newInstanceGmt(2026, 12, 1, 15, 0, 0),
      LOBA_DataHora.lisbon(
        Date.newInstance(2026, 12, 1),
        Time.newInstance(15, 0, 0, 0)
      ),
      'Winter: GMT'
    );
    Datetime summer = LOBA_DataHora.lisbon(
      Date.newInstance(2026, 7, 1),
      Time.newInstance(15, 0, 0, 0)
    );
    Assert.areEqual(
      Datetime.newInstanceGmt(2026, 7, 1, 14, 0, 0),
      summer,
      'Summer: GMT+1'
    );
    Assert.areEqual(
      '15:00',
      LOBA_DataHora.lisbonTime(summer),
      'Back to Lisbon time'
    );
    Assert.areEqual(
      'quarta',
      LOBA_DataHora.weekdayName(WEDNESDAY),
      'Weekday name'
    );
  }
}
