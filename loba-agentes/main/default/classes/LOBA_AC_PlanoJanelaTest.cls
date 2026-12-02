/**
 * Tests for LOBA_AC_PlanoJanela: the days a planning request covers (R1). Pure dates; no records.
 * December 2026: Monday 7, Wednesday 9, Friday 11, Saturday 12, Sunday 13, Monday 14.
 */
@IsTest
private class LOBA_AC_PlanoJanelaTest {
  private static final Date MONDAY = Date.newInstance(2026, 12, 7);
  private static final Datetime NOW = Datetime.newInstanceGmt(
    2026,
    12,
    9,
    10,
    0,
    0
  );

  @IsTest
  static void shouldPlanThisWeek_WhenTodayIsBeforeTheCutover() {
    // Default cutover: from Friday (weekday 5) on, an empty request plans next week.
    LOBA_AC_PlanoJanela window = LOBA_AC_PlanoJanela.de(
      null,
      false,
      Date.newInstance(2026, 12, 9),
      NOW
    );

    Assert.isNull(window.erro, 'Usable');
    Assert.areEqual(MONDAY, window.segunda, 'Monday');
    Assert.areEqual(Date.newInstance(2026, 12, 13), window.domingo, 'Sunday');
    Assert.areEqual(Date.newInstance(2026, 12, 11), window.fim, 'Friday');
    Assert.areEqual(
      Date.newInstance(2026, 12, 9),
      window.primeiroDia,
      'Starts today'
    );
    Assert.areEqual(Date.newInstance(2026, 12, 9), window.hoje, 'Today');
    Assert.areEqual(NOW, window.agora, 'Now');
  }

  @IsTest
  static void shouldPlanNextWeek_FromTheCutoverDay() {
    for (
      Date today : new List<Date>{
        Date.newInstance(2026, 12, 11),
        Date.newInstance(2026, 12, 12),
        Date.newInstance(2026, 12, 13)
      }
    ) {
      LOBA_AC_PlanoJanela window = LOBA_AC_PlanoJanela.de(
        null,
        false,
        today,
        NOW
      );

      Assert.isNull(window.erro, 'Usable on ' + today);
      Assert.areEqual(
        Date.newInstance(2026, 12, 14),
        window.segunda,
        'Next Monday'
      );
      Assert.areEqual(
        Date.newInstance(2026, 12, 14),
        window.primeiroDia,
        'First day is the Monday, not today'
      );
      Assert.areEqual(Date.newInstance(2026, 12, 18), window.fim, 'Friday');
    }
  }

  @IsTest
  static void shouldFollowTheCutoverKey() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_NEXT_WEEK_DAY, '3');
    LOBA_AC_PlanoJanela wednesday = LOBA_AC_PlanoJanela.de(
      null,
      false,
      Date.newInstance(2026, 12, 9),
      NOW
    );
    Assert.areEqual(
      Date.newInstance(2026, 12, 14),
      wednesday.segunda,
      'From Wednesday'
    );
    LOBA_AC_PlanoJanela tuesday = LOBA_AC_PlanoJanela.de(
      null,
      false,
      Date.newInstance(2026, 12, 8),
      NOW
    );
    Assert.areEqual(MONDAY, tuesday.segunda, 'Tuesday is still this week');

    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_NEXT_WEEK_DAY, '8');
    LOBA_AC_PlanoJanela friday = LOBA_AC_PlanoJanela.de(
      null,
      false,
      Date.newInstance(2026, 12, 11),
      NOW
    );
    Assert.areEqual(MONDAY, friday.segunda, 'Never switches to next week');
  }

  @IsTest
  static void shouldPlanNextWeek_WhenAsked() {
    LOBA_AC_PlanoJanela window = LOBA_AC_PlanoJanela.de(
      null,
      true,
      Date.newInstance(2026, 12, 8),
      NOW
    );

    Assert.areEqual(
      Date.newInstance(2026, 12, 14),
      window.segunda,
      'Next Monday'
    );
    Assert.areEqual(
      Date.newInstance(2026, 12, 14),
      window.primeiroDia,
      'Monday'
    );
  }

  @IsTest
  static void shouldUseTheWeekOfTheRequestedDay() {
    // A requested day wins over the cutover and over «next week».
    LOBA_AC_PlanoJanela later = LOBA_AC_PlanoJanela.de(
      Date.newInstance(2026, 12, 23),
      true,
      Date.newInstance(2026, 12, 9),
      NOW
    );
    Assert.areEqual(
      Date.newInstance(2026, 12, 21),
      later.segunda,
      'Week of 23/12'
    );
    Assert.areEqual(
      Date.newInstance(2026, 12, 21),
      later.primeiroDia,
      'Monday'
    );

    LOBA_AC_PlanoJanela same = LOBA_AC_PlanoJanela.de(
      Date.newInstance(2026, 12, 8),
      false,
      Date.newInstance(2026, 12, 11),
      NOW
    );
    Assert.areEqual(
      MONDAY,
      same.segunda,
      'The requested week, past the cutover'
    );
    Assert.areEqual(Date.newInstance(2026, 12, 11), same.primeiroDia, 'Today');
  }

  @IsTest
  static void shouldEndOnTheLastConfiguredWorkingDay() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_DAYS, '1;2;3;4;5;6');
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_NEXT_WEEK_DAY, '8');
    LOBA_AC_PlanoJanela saturday = LOBA_AC_PlanoJanela.de(
      null,
      false,
      Date.newInstance(2026, 12, 12),
      NOW
    );
    Assert.isNull(saturday.erro, 'Saturday is a working day');
    Assert.areEqual(Date.newInstance(2026, 12, 12), saturday.fim, 'Saturday');
    Assert.areEqual(Date.newInstance(2026, 12, 13), saturday.domingo, 'Sunday');

    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_DAYS, '1;2;3');
    LOBA_AC_PlanoJanela shortWeek = LOBA_AC_PlanoJanela.de(
      null,
      false,
      Date.newInstance(2026, 12, 8),
      NOW
    );
    Assert.areEqual(Date.newInstance(2026, 12, 9), shortWeek.fim, 'Wednesday');
    Assert.isNull(shortWeek.erro, 'Tuesday is before the end');
  }

  @IsTest
  static void shouldSayTheWeekIsOver_WhenItsLastWorkingDayHasPassed() {
    // Past the cutover is impossible to be over by default (next week is planned), so a requested past week or a
    // cutover of «never» shows it.
    LOBA_AC_PlanoJanela past = LOBA_AC_PlanoJanela.de(
      Date.newInstance(2026, 12, 2),
      false,
      Date.newInstance(2026, 12, 9),
      NOW
    );
    Assert.isNotNull(past.erro, 'Week of 30/11 is over');
    Assert.isTrue(past.erro.contains('30/11/2026'), past.erro);

    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_NEXT_WEEK_DAY, '8');
    LOBA_AC_PlanoJanela saturday = LOBA_AC_PlanoJanela.de(
      null,
      false,
      Date.newInstance(2026, 12, 12),
      NOW
    );
    Assert.isNotNull(saturday.erro, 'Saturday with no next-week switch');
    Assert.isTrue(saturday.erro.contains('07/12/2026'), saturday.erro);
  }

  @IsTest
  static void shouldBeUsableOnTheLastWorkingDay() {
    LOBA_AC_PlanoJanela window = LOBA_AC_PlanoJanela.de(
      Date.newInstance(2026, 12, 11),
      false,
      Date.newInstance(2026, 12, 11),
      NOW
    );

    Assert.isNull(window.erro, 'Friday is still plannable');
    Assert.areEqual(
      Date.newInstance(2026, 12, 11),
      window.primeiroDia,
      'Today'
    );
  }

  @IsTest
  static void shouldTakeTodayFromTheClock_WhenNotGiven() {
    LOBA_AC_PlanoJanela window = LOBA_AC_PlanoJanela.de(null, true, null, null);

    Assert.isNotNull(window.hoje, 'Today');
    Assert.isNotNull(window.agora, 'Now');
    Assert.areEqual(
      LOBA_AC_PlanoSemana.mondayOf(window.hoje).addDays(7),
      window.segunda,
      'Next week'
    );
  }
}
