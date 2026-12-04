/**
 * Tests for days and times in the rep's words (LOBA_AC_DataHora), from Wednesday 14 October 2026.
 */
@IsTest
private class LOBA_AC_DataHoraTest {
  private static final Date WEDNESDAY = Date.newInstance(2026, 10, 14);
  private static final LOBA_AC_DataHora.Direction FUTURE = LOBA_AC_DataHora.Direction.FUTURE;
  private static final LOBA_AC_DataHora.Direction PAST = LOBA_AC_DataHora.Direction.PAST;

  @IsTest
  static void shouldReadWrittenDates() {
    Date day = Date.newInstance(2026, 10, 22);
    Assert.areEqual(
      day,
      LOBA_AC_DataHora.parseDay('2026-10-22', WEDNESDAY, FUTURE),
      'ISO'
    );
    Assert.areEqual(
      day,
      LOBA_AC_DataHora.parseDay('2026-10-22T15:00:00Z', WEDNESDAY, FUTURE),
      'ISO with a time'
    );
    Assert.areEqual(
      day,
      LOBA_AC_DataHora.parseDay('22/10/2026', WEDNESDAY, FUTURE),
      'Portuguese'
    );
    Assert.areEqual(
      day,
      LOBA_AC_DataHora.parseDay('22/10/26', WEDNESDAY, FUTURE),
      'Two-digit year'
    );
    Assert.areEqual(
      day,
      LOBA_AC_DataHora.parseDay('22/10', WEDNESDAY, FUTURE),
      'This year'
    );
    Assert.isNull(LOBA_AC_DataHora.parseDay('  ', WEDNESDAY, FUTURE), 'Blank');
  }

  @IsTest
  static void shouldReadRelativeDays() {
    Assert.areEqual(
      WEDNESDAY,
      LOBA_AC_DataHora.parseDay('hoje', WEDNESDAY, FUTURE),
      'Today'
    );
    Assert.areEqual(
      WEDNESDAY.addDays(1),
      LOBA_AC_DataHora.parseDay('Amanhã', WEDNESDAY, FUTURE),
      'Tomorrow'
    );
    Assert.areEqual(
      WEDNESDAY.addDays(2),
      LOBA_AC_DataHora.parseDay('depois de amanhã', WEDNESDAY, FUTURE),
      'In two days'
    );
    Assert.areEqual(
      WEDNESDAY.addDays(-1),
      LOBA_AC_DataHora.parseDay('ontem', WEDNESDAY, PAST),
      'Yesterday'
    );
  }

  @IsTest
  static void shouldReadAWeekdayForward_AfterToday() {
    Assert.areEqual(
      Date.newInstance(2026, 10, 15),
      LOBA_AC_DataHora.parseDay('quinta', WEDNESDAY, FUTURE),
      'Tomorrow is Thursday'
    );
    Assert.areEqual(
      Date.newInstance(2026, 10, 15),
      LOBA_AC_DataHora.parseDay('na quinta-feira', WEDNESDAY, FUTURE),
      'With words around'
    );
    Assert.areEqual(
      Date.newInstance(2026, 10, 19),
      LOBA_AC_DataHora.parseDay('próxima segunda', WEDNESDAY, FUTURE),
      'Next Monday'
    );
    Assert.areEqual(
      Date.newInstance(2026, 10, 21),
      LOBA_AC_DataHora.parseDay('quarta', WEDNESDAY, FUTURE),
      'Today\'s weekday means next week'
    );
  }

  @IsTest
  static void shouldReadAWeekdayBack_BeforeToday() {
    Assert.areEqual(
      Date.newInstance(2026, 10, 12),
      LOBA_AC_DataHora.parseDay('segunda', WEDNESDAY, PAST),
      'Last Monday'
    );
    Assert.areEqual(
      Date.newInstance(2026, 10, 9),
      LOBA_AC_DataHora.parseDay('sexta', WEDNESDAY, PAST),
      'Last Friday'
    );
  }

  @IsTest
  static void shouldReadADayOfTheMonth_InTheRightMonth() {
    Assert.areEqual(
      Date.newInstance(2026, 10, 20),
      LOBA_AC_DataHora.parseDay('dia 20', WEDNESDAY, FUTURE),
      'Later this month'
    );
    Assert.areEqual(
      Date.newInstance(2026, 11, 10),
      LOBA_AC_DataHora.parseDay('dia 10', WEDNESDAY, FUTURE),
      'Passed: next month'
    );
    Assert.areEqual(
      Date.newInstance(2026, 9, 20),
      LOBA_AC_DataHora.parseDay('20', WEDNESDAY, PAST),
      'Coming: last month'
    );
  }

  @IsTest
  static void shouldReadMonthNames() {
    Assert.areEqual(
      Date.newInstance(2026, 11, 30),
      LOBA_AC_DataHora.parseDay('30 de novembro', WEDNESDAY, FUTURE),
      'Month name'
    );
    Assert.areEqual(
      Date.newInstance(2026, 11, 30),
      LOBA_AC_DataHora.parseDay(
        'a semana de 30 de novembro',
        WEDNESDAY,
        FUTURE
      ),
      'Inside other words'
    );
    Assert.areEqual(
      Date.newInstance(2027, 11, 30),
      LOBA_AC_DataHora.parseDay(
        'dia 30 de novembro de 2027',
        WEDNESDAY,
        FUTURE
      ),
      'With a year'
    );
    Assert.areEqual(
      Date.newInstance(2026, 3, 2),
      LOBA_AC_DataHora.parseDay('2 de março de 2026', WEDNESDAY, PAST),
      'Accents'
    );
  }

  @IsTest
  static void shouldTakeTheNearestYear_WhenTheDateHasNone() {
    Assert.areEqual(
      Date.newInstance(2027, 1, 5),
      LOBA_AC_DataHora.parseDay('5/1', WEDNESDAY, FUTURE),
      'Next January, not last'
    );
    Assert.areEqual(
      Date.newInstance(2027, 1, 5),
      LOBA_AC_DataHora.parseDay('5 jan', WEDNESDAY, FUTURE),
      'Short month name'
    );
    Assert.areEqual(
      Date.newInstance(2026, 10, 13),
      LOBA_AC_DataHora.parseDay('13/10', WEDNESDAY, FUTURE),
      'Yesterday stays this year'
    );
    Assert.areEqual(
      Date.newInstance(2026, 11, 30),
      LOBA_AC_DataHora.parseDay('dia 30/11', WEDNESDAY, FUTURE),
      'dia dd/mm'
    );
  }

  @IsTest
  static void shouldRefuseWordsThatAreNotADay() {
    for (
      String text : new List<String>{
        'em breve',
        '31/02/2026',
        '2026-13-01',
        'dia 32',
        '30 de fevereiro'
      }
    ) {
      try {
        LOBA_AC_DataHora.parseDay(text, WEDNESDAY, FUTURE);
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
      LOBA_AC_DataHora.parseTime('15h'),
      '15h'
    );
    Assert.areEqual(
      Time.newInstance(15, 30, 0, 0),
      LOBA_AC_DataHora.parseTime('15h30'),
      '15h30'
    );
    Assert.areEqual(
      Time.newInstance(15, 30, 0, 0),
      LOBA_AC_DataHora.parseTime('15:30'),
      '15:30'
    );
    Assert.areEqual(
      Time.newInstance(9, 0, 0, 0),
      LOBA_AC_DataHora.parseTime('às 9h'),
      'às 9h'
    );
    Assert.areEqual(
      Time.newInstance(15, 0, 0, 0),
      LOBA_AC_DataHora.parseTime('3 da tarde'),
      'afternoon'
    );
    Assert.areEqual(
      Time.newInstance(20, 0, 0, 0),
      LOBA_AC_DataHora.parseTime('8 da noite'),
      'evening'
    );
    Assert.areEqual(
      Time.newInstance(12, 0, 0, 0),
      LOBA_AC_DataHora.parseTime('meio-dia'),
      'noon'
    );
    Assert.isNull(LOBA_AC_DataHora.parseTime(null), 'Blank');
  }

  @IsTest
  static void shouldReadMinutesSaidInWords() {
    Map<String, Time> expected = new Map<String, Time>{
      '10 e meia' => Time.newInstance(10, 30, 0, 0),
      'às 10 e um quarto' => Time.newInstance(10, 15, 0, 0),
      '9 e três quartos' => Time.newInstance(9, 45, 0, 0),
      '11 menos um quarto' => Time.newInstance(10, 45, 0, 0),
      '3 e meia da tarde' => Time.newInstance(15, 30, 0, 0),
      'meio-dia e meia' => Time.newInstance(12, 30, 0, 0)
    };
    for (String text : expected.keySet()) {
      Assert.areEqual(
        expected.get(text),
        LOBA_AC_DataHora.parseTime(text),
        text
      );
    }
  }

  @IsTest
  static void shouldReadHoursAndMinutesSaidInWords() {
    Map<String, Time> expected = new Map<String, Time>{
      'às duas da tarde' => Time.newInstance(14, 0, 0, 0),
      'às dez' => Time.newInstance(10, 0, 0, 0),
      'onze e meia' => Time.newInstance(11, 30, 0, 0),
      'dez e vinte' => Time.newInstance(10, 20, 0, 0),
      'três e vinte e cinco da tarde' => Time.newInstance(15, 25, 0, 0),
      'onze menos um quarto' => Time.newInstance(10, 45, 0, 0),
      '15 e 20' => Time.newInstance(15, 20, 0, 0),
      '11 menos 10' => Time.newInstance(10, 50, 0, 0),
      'meio-dia e cinco' => Time.newInstance(12, 5, 0, 0),
      '10 e meia.' => Time.newInstance(10, 30, 0, 0)
    };
    for (String text : expected.keySet()) {
      Assert.areEqual(
        expected.get(text),
        LOBA_AC_DataHora.parseTime(text),
        text
      );
    }
  }

  @IsTest
  static void shouldCountDaysFromToday() {
    Assert.areEqual(
      WEDNESDAY.addDays(3),
      LOBA_AC_DataHora.parseDay('daqui a 3 dias', WEDNESDAY, FUTURE),
      'In 3 days'
    );
    Assert.areEqual(
      WEDNESDAY.addDays(7),
      LOBA_AC_DataHora.parseDay('daqui a uma semana', WEDNESDAY, FUTURE),
      'In a week'
    );
    Assert.areEqual(
      WEDNESDAY.addDays(14),
      LOBA_AC_DataHora.parseDay('dentro de duas semanas', WEDNESDAY, FUTURE),
      'In two weeks'
    );
  }

  @IsTest
  static void shouldSkipAHoliday_WhenLookingForTheSoonestHour() {
    // Tuesday 1 December 2026 as a holiday. The test says so: the org's Business Hours may have no holidays and a
    // test can't create them.
    LOBA_AC_Feriados.fixedHolidays = new Map<Date, String>{
      Date.newInstance(2026, 12, 1) => 'Restauração da Independência'
    };

    Datetime mondayEvening = LOBA_AC_DataHora.nextWorkingHour(
      LOBA_AC_DataHora.inZone(
        Date.newInstance(2026, 11, 30),
        Time.newInstance(20, 0, 0, 0)
      )
    );
    Datetime holidayMorning = LOBA_AC_DataHora.nextWorkingHour(
      LOBA_AC_DataHora.inZone(
        Date.newInstance(2026, 12, 1),
        Time.newInstance(10, 0, 0, 0)
      )
    );

    for (
      Datetime soonest : new List<Datetime>{ mondayEvening, holidayMorning }
    ) {
      Assert.areEqual(
        Date.newInstance(2026, 12, 2),
        LOBA_AC_DataHora.localDay(soonest),
        'Wednesday'
      );
      Assert.areEqual('09:00', LOBA_AC_DataHora.localTime(soonest), '09:00');
    }
  }

  @IsTest
  static void shouldSkipTheOrgsOwnHoliday_WhenItsBusinessHoursHasOne() {
    // No fixed holidays here: the org's own Business Hours, end to end.
    Map<Date, String> orgHolidays = LOBA_AC_Feriados.holidays(
      Date.newInstance(2026, 11, 1),
      Date.newInstance(2027, 4, 30)
    );
    if (orgHolidays.isEmpty()) {
      // The Business Hours the config points to has no holiday in these six months (LOBA's sandbox has none at all,
      // 2026-11-18) and a test can't create one: nothing to check. Skipping a holiday is checked above.
      return;
    }
    List<Date> days = new List<Date>(orgHolidays.keySet());
    days.sort();
    Date holiday = days[0];

    Datetime soonest = LOBA_AC_DataHora.nextWorkingHour(
      LOBA_AC_DataHora.inZone(holiday, Time.newInstance(10, 0, 0, 0))
    );

    Date landed = LOBA_AC_DataHora.localDay(soonest);
    Assert.isTrue(landed > holiday, 'A later day: ' + landed);
    Assert.isTrue(
      LOBA_AC_PlanoSemana.weekdayIndex(landed) < 5,
      'A weekday: ' + landed
    );
    Assert.isFalse(
      LOBA_AC_Feriados.holidays(landed, landed).containsKey(landed),
      'Not another holiday: ' + landed
    );
    Assert.areEqual('09:00', LOBA_AC_DataHora.localTime(soonest), '09:00');
  }

  @IsTest
  static void shouldRefuseWordsThatAreNotATime() {
    for (String text : new List<String>{ 'cedo', '25h', '10:75' }) {
      try {
        LOBA_AC_DataHora.parseTime(text);
        Assert.fail('Should refuse ' + text);
      } catch (TypeException e) {
        Assert.isTrue(e.getMessage().startsWith('Not a time'), e.getMessage());
      }
    }
  }

  @IsTest
  static void shouldConvertLisbonTime_InWinterAndSummer() {
    // Set, not assumed: whoever runs the tests has a time zone of their own.
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.TIME_ZONE, 'Europe/Lisbon');
    Assert.areEqual(
      Datetime.newInstanceGmt(2026, 12, 1, 15, 0, 0),
      LOBA_AC_DataHora.inZone(
        Date.newInstance(2026, 12, 1),
        Time.newInstance(15, 0, 0, 0)
      ),
      'Winter: GMT'
    );
    Datetime summer = LOBA_AC_DataHora.inZone(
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
      LOBA_AC_DataHora.localTime(summer),
      'Back to Lisbon time'
    );
    Assert.areEqual(
      'quarta',
      LOBA_AC_DataHora.weekdayName(WEDNESDAY),
      'Weekday name'
    );
  }

  @IsTest
  static void shouldUseTheOffsetOfTheRealInstant_OnTheDayBeforeASummerTimeChange() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.TIME_ZONE, 'Australia/Sydney');
    // Summer time starts at 02:00 on Sunday 4 October 2026: that Saturday is still +10.
    Assert.areEqual(
      Datetime.newInstanceGmt(2026, 10, 3, 6, 30, 0),
      LOBA_AC_DataHora.inZone(
        Date.newInstance(2026, 10, 3),
        Time.newInstance(16, 30, 0, 0)
      ),
      'Saturday before the change: +10'
    );
    // It ends at 03:00 on Sunday 4 April 2027: that Saturday is still +11.
    Assert.areEqual(
      Datetime.newInstanceGmt(2027, 4, 3, 5, 30, 0),
      LOBA_AC_DataHora.inZone(
        Date.newInstance(2027, 4, 3),
        Time.newInstance(16, 30, 0, 0)
      ),
      'Saturday before the change back: +11'
    );
  }

  @IsTest
  static void shouldUseTheConfiguredZone_ElseTheUsersOwn() {
    Assert.areEqual(
      UserInfo.getTimeZone().getID(),
      LOBA_AC_DataHora.zone(),
      'Blank: the user'
    );
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.TIME_ZONE, 'Atlantic/Azores');
    Assert.areEqual('Atlantic/Azores', LOBA_AC_DataHora.zone(), 'Configured');
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.TIME_ZONE, 'Mundo/Inventado');
    Assert.areEqual(
      UserInfo.getTimeZone().getID(),
      LOBA_AC_DataHora.zone(),
      'Invalid: the user'
    );
  }

  @IsTest
  static void shouldKnowAValidZoneId() {
    Assert.isTrue(LOBA_AC_DataHora.isValidZone('Europe/Lisbon'));
    Assert.isTrue(LOBA_AC_DataHora.isValidZone('GMT'));
    Assert.isFalse(LOBA_AC_DataHora.isValidZone('Mundo/Inventado'));
    Assert.isFalse(LOBA_AC_DataHora.isValidZone(''));
    Assert.isFalse(LOBA_AC_DataHora.isValidZone(null));
  }

  @IsTest
  static void shouldWriteAndReadAMomentInAZoneOtherThanLisbon() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.TIME_ZONE, 'America/New_York');
    Date day = Date.newInstance(2026, 7, 1);

    Datetime summer = LOBA_AC_DataHora.inZone(
      day,
      Time.newInstance(15, 0, 0, 0)
    );

    Assert.areEqual(
      Datetime.newInstanceGmt(2026, 7, 1, 19, 0, 0),
      summer,
      'New York summer: GMT-4'
    );
    Assert.areEqual(day, LOBA_AC_DataHora.localDay(summer), 'Local day');
    Assert.areEqual('15:00', LOBA_AC_DataHora.localTime(summer), 'Local time');
    Datetime winter = LOBA_AC_DataHora.inZone(
      Date.newInstance(2026, 1, 15),
      Time.newInstance(9, 30, 0, 0)
    );
    Assert.areEqual(
      Datetime.newInstanceGmt(2026, 1, 15, 14, 30, 0),
      winter,
      'New York winter: GMT-5'
    );
    // The local day differs from the GMT day near midnight.
    Datetime late = LOBA_AC_DataHora.inZone(day, Time.newInstance(22, 0, 0, 0));
    Assert.areEqual(Date.newInstance(2026, 7, 2), late.dateGmt(), 'GMT day');
    Assert.areEqual(
      day,
      LOBA_AC_DataHora.localDay(late),
      'Still the 1st there'
    );
  }

  @IsTest
  static void shouldKeepTheNamesOfVersion04_InTheConfiguredZone() {
    // While an org upgrades, the base installs before the agents and their 0.4 classes still call these names.
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.TIME_ZONE, 'America/New_York');
    Date day = Date.newInstance(2026, 7, 1);

    Datetime late = LOBA_AC_DataHora.lisbon(day, Time.newInstance(22, 0, 0, 0));

    Assert.areEqual(
      Datetime.newInstanceGmt(2026, 7, 2, 2, 0, 0),
      late,
      'lisbon() is inZone()'
    );
    Assert.areEqual(day, LOBA_AC_DataHora.lisbonDay(late), 'lisbonDay()');
    Assert.areEqual('22:00', LOBA_AC_DataHora.lisbonTime(late), 'lisbonTime()');
  }

  @IsTest
  static void shouldTellTodayInTheConfiguredZone() {
    // 24 hours apart, so at any moment the two are on different days: only the setting can tell them apart.
    Map<String, Date> todayIn = new Map<String, Date>();
    for (String zoneId : new List<String>{ 'Pacific/Kiritimati', 'Pacific/Honolulu' }) {
      Assert.isTrue(LOBA_AC_DataHora.isValidZone(zoneId), zoneId);
      LOBA_AC_Config.overrides.put(LOBA_AC_Config.TIME_ZONE, zoneId);
      todayIn.put(zoneId, LOBA_AC_DataHora.today());
    }

    Assert.areEqual(
      todayIn.get('Pacific/Honolulu').addDays(1),
      todayIn.get('Pacific/Kiritimati'),
      'A day ahead: ' + todayIn
    );
  }

  @IsTest
  static void shouldGiveNoDayOrTime_ForNoMoment() {
    Assert.isNull(LOBA_AC_DataHora.localDay(null), 'No day');
    Assert.isNull(LOBA_AC_DataHora.localTime(null), 'No time');
  }
}
