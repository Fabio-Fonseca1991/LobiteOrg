/**
 * Tests for LOBA_AC_PlanoConfig: the planner's settings, typed, with the default for every value that cannot be read
 * and one «Chave: » line for it in problems(). Values are test overrides; no records.
 */
@IsTest
private class LOBA_AC_PlanoConfigTest {
  private static void put(String key, String value) {
    LOBA_AC_Config.overrides.put(key, value);
  }

  @IsTest
  static void shouldGiveTheDefaults_WhenNothingIsSet() {
    Assert.isFalse(LOBA_AC_PlanoConfig.enabled(), 'Planner is off');
    Assert.areEqual(
      new List<Integer>{ 1, 2, 3, 4, 5 },
      LOBA_AC_PlanoConfig.workDays(),
      'Days'
    );
    Assert.areEqual(5, LOBA_AC_PlanoConfig.nextWeekFromDay(), 'Next week day');
    Assert.areEqual(
      new List<String>{ '10:00', '11:30', '14:30', '16:30' },
      LOBA_AC_PlanoConfig.visitSlots(),
      'Slots'
    );
    Assert.areEqual(60, LOBA_AC_PlanoConfig.visitMinutes(), 'Minutes');
    Assert.areEqual(3, LOBA_AC_PlanoConfig.visitsPerDay(), 'Visits');
    Assert.areEqual(4, LOBA_AC_PlanoConfig.visitsPerDayMax(), 'Visits max');
    Assert.areEqual(6, LOBA_AC_PlanoConfig.tasksPerDay(), 'Tasks');
    Assert.isTrue(LOBA_AC_PlanoConfig.onePlacePerDay(), 'One place a day');
    Assert.areEqual(
      new List<String>{ 'Account.BillingCity' },
      LOBA_AC_PlanoConfig.placePaths(),
      'Place'
    );
    Assert.isTrue(LOBA_AC_PlanoConfig.noVisitPlaces().isEmpty(), 'No places');
    Assert.areEqual(50, LOBA_AC_PlanoConfig.maxKm(), 'Km');
    Assert.areEqual(
      'LOBA_Canal_Preferido__c',
      LOBA_AC_PlanoConfig.channelField(),
      'Channel field'
    );
    Assert.areEqual(
      'Presencial',
      LOBA_AC_PlanoConfig.channelVisit(),
      'Visit channel'
    );
    Assert.areEqual(
      'WhatsApp',
      LOBA_AC_PlanoConfig.channelMessage(),
      'Message channel'
    );
    Assert.isTrue(LOBA_AC_PlanoConfig.skipAlreadyPlanned(), 'Skip planned');
    Assert.isTrue(LOBA_AC_PlanoConfig.problems().isEmpty(), 'No problems');
  }

  @IsTest
  static void shouldBeOn_OnlyWhenTheSwitchSaysSo() {
    put(LOBA_AC_Config.CAPABILITY_PLANNER, 'sim');
    Assert.isTrue(LOBA_AC_PlanoConfig.enabled(), 'sim');
    put(LOBA_AC_Config.CAPABILITY_PLANNER, ' Sim ');
    Assert.isTrue(LOBA_AC_PlanoConfig.enabled(), 'Trimmed, any case');
    for (String off : new List<String>{ '', 'não', 'talvez', 'false' }) {
      put(LOBA_AC_Config.CAPABILITY_PLANNER, off);
      Assert.isFalse(LOBA_AC_PlanoConfig.enabled(), 'Off for «' + off + '»');
    }
  }

  @IsTest
  static void shouldReadValidValues() {
    put(LOBA_AC_Config.PLAN_DAYS, ' 1; 2 ;3;4;5;6 ');
    put(LOBA_AC_Config.PLAN_NEXT_WEEK_DAY, '8');
    put(LOBA_AC_Config.PLAN_VISIT_SLOTS, '9:00;13:15');
    put(LOBA_AC_Config.PLAN_VISIT_MINUTES, '45');
    put(LOBA_AC_Config.PLAN_VISITS_PER_DAY, '2');
    put(LOBA_AC_Config.PLAN_VISITS_PER_DAY_MAX, '5');
    put(LOBA_AC_Config.PLAN_TASKS_PER_DAY, '10');
    put(LOBA_AC_Config.PLAN_ONE_PLACE_PER_DAY, 'não');
    put(
      LOBA_AC_Config.PLAN_PLACE,
      'Account.ShippingCity | Account.BillingCity:6 '
    );
    put(LOBA_AC_Config.PLAN_NO_VISIT_PLACES, ' Funchal ; Ponta Delgada;;');
    put(LOBA_AC_Config.PLAN_MAX_KM, '12.5');
    put(LOBA_AC_Config.PLAN_CHANNEL_FIELD, ' Canal__c ');
    put(LOBA_AC_Config.PLAN_CHANNEL_VISIT, 'Visit');
    put(LOBA_AC_Config.PLAN_CHANNEL_MESSAGE, 'Chat');
    put(LOBA_AC_Config.PLAN_SKIP_PLANNED, 'nao');

    Assert.areEqual(
      new List<Integer>{ 1, 2, 3, 4, 5, 6 },
      LOBA_AC_PlanoConfig.workDays(),
      'Days'
    );
    Assert.areEqual(8, LOBA_AC_PlanoConfig.nextWeekFromDay(), 'Never');
    Assert.areEqual(
      new List<String>{ '09:00', '13:15' },
      LOBA_AC_PlanoConfig.visitSlots(),
      'Slots normalised to HH:mm'
    );
    Assert.areEqual(45, LOBA_AC_PlanoConfig.visitMinutes(), 'Minutes');
    Assert.areEqual(2, LOBA_AC_PlanoConfig.visitsPerDay(), 'Visits');
    Assert.areEqual(5, LOBA_AC_PlanoConfig.visitsPerDayMax(), 'Max');
    Assert.areEqual(10, LOBA_AC_PlanoConfig.tasksPerDay(), 'Tasks');
    Assert.isFalse(LOBA_AC_PlanoConfig.onePlacePerDay(), 'Several places');
    Assert.areEqual(
      new List<String>{ 'Account.ShippingCity', 'Account.BillingCity:6' },
      LOBA_AC_PlanoConfig.placePaths(),
      'Paths'
    );
    Assert.areEqual(
      new Set<String>{ 'funchal', 'ponta delgada' },
      LOBA_AC_PlanoConfig.noVisitPlaces(),
      'Places, as plain text'
    );
    Assert.areEqual(12.5, LOBA_AC_PlanoConfig.maxKm(), 'Km');
    Assert.areEqual('Canal__c', LOBA_AC_PlanoConfig.channelField(), 'Field');
    Assert.areEqual('Visit', LOBA_AC_PlanoConfig.channelVisit(), 'Visit');
    Assert.areEqual('Chat', LOBA_AC_PlanoConfig.channelMessage(), 'Message');
    Assert.isFalse(LOBA_AC_PlanoConfig.skipAlreadyPlanned(), 'Do not skip');
    Assert.isTrue(LOBA_AC_PlanoConfig.problems().isEmpty(), 'No problems');
  }

  @IsTest
  static void shouldFallBackAndReport_WhenWorkingDaysAreInvalid() {
    for (
      String bad : new List<String>{ '0;1', '1;8', '3;1', '1;1;2', 'a', '1,2' }
    ) {
      put(LOBA_AC_Config.PLAN_DAYS, bad);
      Assert.areEqual(
        new List<Integer>{ 1, 2, 3, 4, 5 },
        LOBA_AC_PlanoConfig.workDays(),
        'Default for «' + bad + '»'
      );
      assertOneProblem(LOBA_AC_Config.PLAN_DAYS, bad);
    }
    put(LOBA_AC_Config.PLAN_DAYS, ';;');
    Assert.areEqual(
      5,
      LOBA_AC_PlanoConfig.workDays().size(),
      'Only separators: default'
    );
    assertOneProblem(LOBA_AC_Config.PLAN_DAYS, ';;');
  }

  @IsTest
  static void shouldFallBackAndReport_WhenTheNextWeekDayIsInvalid() {
    for (String bad : new List<String>{ '0', '9', 'x', '-1', '2.5' }) {
      put(LOBA_AC_Config.PLAN_NEXT_WEEK_DAY, bad);
      Assert.areEqual(
        5,
        LOBA_AC_PlanoConfig.nextWeekFromDay(),
        'Default for «' + bad + '»'
      );
      assertOneProblem(LOBA_AC_Config.PLAN_NEXT_WEEK_DAY, bad);
    }
  }

  @IsTest
  static void shouldFallBackAndReport_WhenSlotsAreInvalid() {
    for (
      String bad : new List<String>{
        '25:00',
        '10:60',
        '10',
        '10:00;10:00',
        '11:00;10:00',
        'dez horas',
        '00:00;01:00;02:00;03:00;04:00;05:00;06:00;07:00;08:00;09:00;10:00',
        '10:00;;'.replace('10', 'x')
      }
    ) {
      put(LOBA_AC_Config.PLAN_VISIT_SLOTS, bad);
      Assert.areEqual(
        new List<String>{ '10:00', '11:30', '14:30', '16:30' },
        LOBA_AC_PlanoConfig.visitSlots(),
        'Default for «' + bad + '»'
      );
      assertOneProblem(LOBA_AC_Config.PLAN_VISIT_SLOTS, bad);
    }
    put(
      LOBA_AC_Config.PLAN_VISIT_SLOTS,
      '00:00;01:00;02:00;03:00;04:00;05:00;06:00;07:00;08:00;09:00'
    );
    Assert.areEqual(
      10,
      LOBA_AC_PlanoConfig.visitSlots().size(),
      'Ten is allowed'
    );
    Assert.isTrue(LOBA_AC_PlanoConfig.problems().isEmpty(), 'No problem');
  }

  @IsTest
  static void shouldFallBackAndReport_WhenANumberIsOutOfRange() {
    Map<String, Integer> defaults = new Map<String, Integer>{
      LOBA_AC_Config.PLAN_VISIT_MINUTES => 60,
      LOBA_AC_Config.PLAN_VISITS_PER_DAY => 3,
      LOBA_AC_Config.PLAN_TASKS_PER_DAY => 6
    };
    for (String key : defaults.keySet()) {
      for (
        String bad : new List<String>{
          '0',
          'abc',
          '-2',
          '1.5',
          '99999999999999999999',
          '1000'
        }
      ) {
        put(key, bad);
        Integer actual = key == LOBA_AC_Config.PLAN_VISIT_MINUTES
          ? LOBA_AC_PlanoConfig.visitMinutes()
          : key == LOBA_AC_Config.PLAN_VISITS_PER_DAY
              ? LOBA_AC_PlanoConfig.visitsPerDay()
              : LOBA_AC_PlanoConfig.tasksPerDay();
        Assert.areEqual(defaults.get(key), actual, key + ' «' + bad + '»');
        assertOneProblem(key, bad);
      }
      LOBA_AC_Config.overrides.remove(key);
    }
  }

  @IsTest
  static void shouldKeepTheMaximumAtLeastTheNormalNumber() {
    put(LOBA_AC_Config.PLAN_VISITS_PER_DAY, '6');
    Assert.areEqual(6, LOBA_AC_PlanoConfig.visitsPerDay(), 'Normal');
    Assert.areEqual(
      6,
      LOBA_AC_PlanoConfig.visitsPerDayMax(),
      'Blank maximum: the larger of 4 and the normal number'
    );
    Assert.isTrue(LOBA_AC_PlanoConfig.problems().isEmpty(), 'Blank is fine');

    put(LOBA_AC_Config.PLAN_VISITS_PER_DAY_MAX, '2');
    Assert.areEqual(
      6,
      LOBA_AC_PlanoConfig.visitsPerDayMax(),
      'A maximum below the normal number is raised to it'
    );
    assertOneProblem(LOBA_AC_Config.PLAN_VISITS_PER_DAY_MAX, '2');

    put(LOBA_AC_Config.PLAN_VISITS_PER_DAY, '1');
    put(LOBA_AC_Config.PLAN_VISITS_PER_DAY_MAX, 'muitas');
    Assert.areEqual(
      4,
      LOBA_AC_PlanoConfig.visitsPerDayMax(),
      'Invalid maximum: max(4, normal)'
    );
    assertOneProblem(LOBA_AC_Config.PLAN_VISITS_PER_DAY_MAX, 'muitas');
  }

  @IsTest
  static void shouldFallBackAndReport_WhenTheDistanceIsInvalid() {
    for (String bad : new List<String>{ '0', '-5', 'perto', '1,5', '5 km' }) {
      put(LOBA_AC_Config.PLAN_MAX_KM, bad);
      Assert.areEqual(
        50,
        LOBA_AC_PlanoConfig.maxKm(),
        'Default for «' + bad + '»'
      );
      assertOneProblem(LOBA_AC_Config.PLAN_MAX_KM, bad);
    }
    put(LOBA_AC_Config.PLAN_MAX_KM, '80');
    Assert.areEqual(80, LOBA_AC_PlanoConfig.maxKm(), 'Whole number');
  }

  @IsTest
  static void shouldReportASwitchThatIsNeitherOnNorOff() {
    for (
      String key : new List<String>{
        LOBA_AC_Config.CAPABILITY_PLANNER,
        LOBA_AC_Config.PLAN_ONE_PLACE_PER_DAY,
        LOBA_AC_Config.PLAN_SKIP_PLANNED
      }
    ) {
      put(key, 'talvez');
      assertOneProblem(key, 'talvez');
      put(key, 'não');
      Assert.isTrue(
        LOBA_AC_PlanoConfig.problems().isEmpty(),
        key + ' «não» is a valid off'
      );
      put(key, 'sim');
      Assert.isTrue(
        LOBA_AC_PlanoConfig.problems().isEmpty(),
        key + ' «sim» is a valid on'
      );
      LOBA_AC_Config.overrides.remove(key);
    }
  }

  @IsTest
  static void shouldTreatABlankKeyAsTheDefault_NeverAsAProblem() {
    for (
      String key : new List<String>{
        LOBA_AC_Config.PLAN_DAYS,
        LOBA_AC_Config.PLAN_VISIT_SLOTS,
        LOBA_AC_Config.PLAN_VISIT_MINUTES,
        LOBA_AC_Config.PLAN_MAX_KM,
        LOBA_AC_Config.PLAN_NEXT_WEEK_DAY,
        LOBA_AC_Config.PLAN_PLACE,
        LOBA_AC_Config.PLAN_CHANNEL_FIELD,
        LOBA_AC_Config.PLAN_CHANNEL_VISIT,
        LOBA_AC_Config.PLAN_CHANNEL_MESSAGE
      }
    ) {
      put(key, '  ');
    }

    Assert.isTrue(LOBA_AC_PlanoConfig.problems().isEmpty(), 'No problems');
    Assert.areEqual(5, LOBA_AC_PlanoConfig.workDays().size(), 'Days');
    Assert.areEqual(4, LOBA_AC_PlanoConfig.visitSlots().size(), 'Slots');
    Assert.areEqual(
      new List<String>{ 'Account.BillingCity' },
      LOBA_AC_PlanoConfig.placePaths(),
      'Place'
    );
    Assert.areEqual('Presencial', LOBA_AC_PlanoConfig.channelVisit(), 'Visit');
    Assert.areEqual(
      'LOBA_Canal_Preferido__c',
      LOBA_AC_PlanoConfig.channelField(),
      'Field'
    );
  }

  @IsTest
  static void shouldGiveOneLinePerInvalidKey_AllStartingWithTheKey() {
    put(LOBA_AC_Config.PLAN_DAYS, 'x');
    put(LOBA_AC_Config.PLAN_VISIT_MINUTES, '0');
    put(LOBA_AC_Config.PLAN_MAX_KM, '-1');

    List<String> lines = LOBA_AC_PlanoConfig.problems();

    Assert.areEqual(3, lines.size(), String.join(lines, ' | '));
    Assert.isTrue(
      lines[0].startsWith(LOBA_AC_Config.PLAN_DAYS + ': '),
      lines[0]
    );
    Assert.isTrue(
      lines[1].startsWith(LOBA_AC_Config.PLAN_VISIT_MINUTES + ': '),
      lines[1]
    );
    Assert.isTrue(
      lines[2].startsWith(LOBA_AC_Config.PLAN_MAX_KM + ': '),
      lines[2]
    );
  }

  @IsTest
  static void shouldHaveInCodeDefaultsThatTheReadersAccept() {
    // The readers parse LOBA_AC_Config.defaultValue when a value is blank or invalid: it must always be valid.
    for (
      String key : new List<String>{
        LOBA_AC_Config.PLAN_DAYS,
        LOBA_AC_Config.PLAN_NEXT_WEEK_DAY,
        LOBA_AC_Config.PLAN_VISIT_SLOTS,
        LOBA_AC_Config.PLAN_VISIT_MINUTES,
        LOBA_AC_Config.PLAN_VISITS_PER_DAY,
        LOBA_AC_Config.PLAN_TASKS_PER_DAY,
        LOBA_AC_Config.PLAN_MAX_KM,
        LOBA_AC_Config.PLAN_PLACE,
        LOBA_AC_Config.PLAN_CHANNEL_FIELD,
        LOBA_AC_Config.PLAN_CHANNEL_VISIT,
        LOBA_AC_Config.PLAN_CHANNEL_MESSAGE
      }
    ) {
      Assert.isTrue(
        String.isNotBlank(LOBA_AC_Config.defaultValue(key)),
        key + ' has a default'
      );
      put(key, 'valor?invalido');
    }
    Assert.areEqual(
      '',
      LOBA_AC_Config.defaultValue(LOBA_AC_Config.CAPABILITY_PLANNER),
      'The planner is off by default'
    );
    // Everything invalid, so every reader answers its default without throwing.
    Assert.areEqual(5, LOBA_AC_PlanoConfig.workDays().size(), 'Days');
    Assert.areEqual(5, LOBA_AC_PlanoConfig.nextWeekFromDay(), 'Next week');
    Assert.areEqual(4, LOBA_AC_PlanoConfig.visitSlots().size(), 'Slots');
    Assert.areEqual(60, LOBA_AC_PlanoConfig.visitMinutes(), 'Minutes');
    Assert.areEqual(3, LOBA_AC_PlanoConfig.visitsPerDay(), 'Visits');
    Assert.areEqual(4, LOBA_AC_PlanoConfig.visitsPerDayMax(), 'Max');
    Assert.areEqual(6, LOBA_AC_PlanoConfig.tasksPerDay(), 'Tasks');
    Assert.areEqual(50, LOBA_AC_PlanoConfig.maxKm(), 'Km');
  }

  private static void assertOneProblem(String key, String value) {
    List<String> lines = LOBA_AC_PlanoConfig.problems();
    Assert.areEqual(
      1,
      lines.size(),
      'One problem for «' + value + '»: ' + String.join(lines, ' | ')
    );
    Assert.isTrue(lines[0].startsWith(key + ': '), lines[0]);
    Assert.isTrue(lines[0].contains(value), 'Names the value: ' + lines[0]);
  }
}
