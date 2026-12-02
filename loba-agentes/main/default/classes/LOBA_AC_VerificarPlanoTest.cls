/**
 * Tests for LOBA_AC_VerificarPlano: the planner's part of the self-check. Source rows are dictated through
 * LOBA_AC_FontePlano.recordsOverride, settings through LOBA_AC_Config.overrides, the company's opening times through
 * horarioOverride and its holidays through LOBA_AC_Feriados.fixedHolidays (a test cannot create Business Hours). Time is
 * GMT on both sides, so a slot reads the same in the planner's zone and in the Business Hours'.
 */
@IsTest
private class LOBA_AC_VerificarPlanoTest {
  private static final String SLOTS = LOBA_AC_Config.PLAN_VISIT_SLOTS;

  /** A planner that works: switch on, two slots an hour and a half apart, Monday to Friday 08:00-18:00, a holiday ahead. */
  private static void healthyPlanner() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.CAPABILITY_PLANNER, 'sim');
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.TIME_ZONE, 'GMT');
    LOBA_AC_Config.overrides.put(SLOTS, '09:00;10:30');
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_VISIT_MINUTES, '60');
    openingTimes(new Set<Integer>{ 1, 2, 3, 4, 5 }, 480, 1080);
    LOBA_AC_Feriados.fixedHolidays = new Map<Date, String>{
      holidayAhead() => 'Feriado de teste'
    };
    String channel = firstChannelValue();
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_CHANNEL_VISIT, channel);
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_CHANNEL_MESSAGE, channel);
  }

  private static Date holidayAhead() {
    Date day = Date.today().addDays(40);
    return LOBA_AC_PlanoSemana.weekdayIndex(day) < 5 ? day : day.addDays(2);
  }

  private static void openingTimes(
    Set<Integer> days,
    Integer opens,
    Integer closes
  ) {
    LOBA_AC_VerificarPlano.Horario hours = new LOBA_AC_VerificarPlano.Horario();
    hours.zona = 'GMT';
    for (Integer day : days) {
      hours.dias.put(day, new List<Integer>{ opens, closes });
    }
    LOBA_AC_VerificarPlano.horarioOverride = hours;
  }

  /** An active API value of the package's channel field on Contact. */
  private static String firstChannelValue() {
    for (
      Schema.PicklistEntry entry : Contact.LOBA_Canal_Preferido__c.getDescribe()
        .getPicklistValues()
    ) {
      if (entry.isActive()) {
        return entry.getValue();
      }
    }
    return null;
  }

  private static LOBA_AC_FontePlano row(
    String id,
    Boolean active,
    String objectName
  ) {
    LOBA_AC_FontePlano row = new LOBA_AC_FontePlano();
    row.id = id;
    row.nome = id;
    row.ativa = active;
    row.objeto = objectName;
    row.acao = LOBA_AC_FontePlano.TAREFA;
    row.diaAlvo = 1;
    row.filtro = '';
    row.campoData = '';
    row.semProximoPasso = false;
    row.prioridadeAlta = false;
    return row;
  }

  private static String joined(List<String> lines) {
    return String.join(lines, '\n');
  }

  private static List<String> check() {
    List<String> found = new List<String>();
    LOBA_AC_VerificarPlano.check(found);
    return found;
  }

  private static String keyLine(String label, List<String> values) {
    return String.format(label, values);
  }

  // ─── Off and silent ───

  @IsTest
  static void shouldSayNothing_WhenTheSwitchIsOffAndNoRowIsActive() {
    LOBA_AC_Config.overrides.put(SLOTS, '03:00;03:10');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.PLAN_CHANNEL_FIELD,
      'Nao_Existe__c'
    );
    LOBA_AC_Feriados.fixedHolidays = new Map<Date, String>();
    LOBA_AC_FontePlano.recordsOverride = new List<LOBA_AC_FontePlano>{
      row('Parada', false, 'Nao_Existe__c')
    };

    Assert.areEqual(new List<String>(), check());
  }

  @IsTest
  static void shouldSayNothing_WhenThePlannerIsSound() {
    healthyPlanner();
    LOBA_AC_FontePlano.recordsOverride = new List<LOBA_AC_FontePlano>{
      row('Boa', true, 'Opportunity')
    };

    List<String> found = check();

    Assert.areEqual(new List<String>(), found, joined(found));
  }

  @IsTest
  static void shouldCheckWithTheSwitchOffAndNoRows_WhenARowIsActiveOnly() {
    healthyPlanner();
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.CAPABILITY_PLANNER, '');
    LOBA_AC_Feriados.fixedHolidays = new Map<Date, String>();
    LOBA_AC_FontePlano.recordsOverride = new List<LOBA_AC_FontePlano>{
      row('Ativa', true, 'Opportunity')
    };

    List<String> found = check();

    Assert.areEqual(1, found.size(), joined(found));
    Assert.isTrue(
      found[0]
        .startsWith(
          keyLine(
            System.Label.LOBA_AC_Plano_VerSemFeriados,
            new List<String>{ LOBA_AC_Config.BUSINESS_HOURS }
          )
        )
    );
  }

  // ─── Rows ───

  @IsTest
  static void shouldReportTheProblemsOfAnActiveRow_WithItsPrefix() {
    healthyPlanner();
    LOBA_AC_FontePlano broken = row(
      'Estragada',
      true,
      'Objeto_Que_Nao_Existe__c'
    );
    LOBA_AC_FontePlano.recordsOverride = new List<LOBA_AC_FontePlano>{
      broken,
      row('Inativa', false, 'Objeto_Que_Nao_Existe__c')
    };
    List<String> expected = LOBA_AC_FiltroPlano.problemas(broken);

    List<String> found = check();

    Assert.isFalse(expected.isEmpty(), 'The row must be invalid');
    Assert.areEqual(expected, found, joined(found));
    Assert.isTrue(found[0].startsWith('Fonte_Estragada: '), found[0]);
  }

  @IsTest
  static void shouldNameTheRowsBeyondTheLimit_WhenMoreThanTwentyAreActive() {
    healthyPlanner();
    List<LOBA_AC_FontePlano> rows = new List<LOBA_AC_FontePlano>();
    for (Integer i = 0; i < 22; i++) {
      LOBA_AC_FontePlano one = row(
        'R' + String.valueOf(i).leftPad(2, '0'),
        true,
        'Opportunity'
      );
      one.ordem = i;
      rows.add(one);
    }
    LOBA_AC_FontePlano.recordsOverride = rows;
    String tooMany = String.format(
      System.Label.LOBA_AC_Plano_FonteDemais,
      new List<String>{ String.valueOf(LOBA_AC_FontePlano.MAX_ACTIVE) }
    );

    List<String> found = check();

    Assert.areEqual(
      new List<String>{
        String.format(
          System.Label.LOBA_AC_Plano_FontePrefixo,
          new List<String>{ 'R20', tooMany }
        ),
        String.format(
          System.Label.LOBA_AC_Plano_FontePrefixo,
          new List<String>{ 'R21', tooMany }
        )
      },
      found,
      joined(found)
    );
  }

  // ─── Slots ───

  @IsTest
  static void shouldReportASlotBeforeOpening_AndNameTheDayAndTheHours() {
    healthyPlanner();
    LOBA_AC_Config.overrides.put(SLOTS, '07:30;09:00');

    List<String> found = check();

    Assert.areEqual(
      new List<String>{
        keyLine(
          System.Label.LOBA_AC_Plano_VerSlotFora,
          new List<String>{ SLOTS, '07:30', 'segunda', '08:00 às 18:00' }
        )
      },
      found,
      joined(found)
    );
  }

  @IsTest
  static void shouldReportASlotThatEndsAfterClosing() {
    healthyPlanner();
    LOBA_AC_Config.overrides.put(SLOTS, '16:30;17:30');

    List<String> found = check();

    Assert.areEqual(
      new List<String>{
        keyLine(
          System.Label.LOBA_AC_Plano_VerSlotFora,
          new List<String>{ SLOTS, '17:30', 'segunda', '08:00 às 18:00' }
        )
      },
      found,
      joined(found)
    );
  }

  @IsTest
  static void shouldReportASlotOnAWorkingDayTheCompanyIsClosed() {
    healthyPlanner();
    openingTimes(new Set<Integer>{ 1, 2, 4, 5 }, 480, 1080);

    List<String> found = check();

    Assert.areEqual(
      new List<String>{
        keyLine(
          System.Label.LOBA_AC_Plano_VerSlotFechado,
          new List<String>{ SLOTS, '09:00', 'quarta' }
        ),
        keyLine(
          System.Label.LOBA_AC_Plano_VerSlotFechado,
          new List<String>{ SLOTS, '10:30', 'quarta' }
        )
      },
      found,
      joined(found)
    );
  }

  @IsTest
  static void shouldIgnoreAClosedDay_WhenItIsNotAWorkingDayOfThePlanner() {
    healthyPlanner();
    openingTimes(new Set<Integer>{ 1, 2, 3, 4, 5 }, 480, 1080);
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_DAYS, '1;2;3');

    Assert.areEqual(new List<String>(), check());
  }

  @IsTest
  static void shouldReportAVisitLengthThatDoesNotFitBetweenSlots() {
    healthyPlanner();
    LOBA_AC_Config.overrides.put(SLOTS, '09:00;09:30;11:00');

    List<String> found = check();

    Assert.areEqual(
      new List<String>{
        keyLine(
          System.Label.LOBA_AC_Plano_VerDuracao,
          new List<String>{
            LOBA_AC_Config.PLAN_VISIT_MINUTES,
            '60',
            '09:00',
            '09:30',
            SLOTS
          }
        )
      },
      found,
      joined(found)
    );
  }

  @IsTest
  static void shouldTreatAnEndAtMidnightAsTheEndOfTheDay() {
    healthyPlanner();
    openingTimes(new Set<Integer>{ 1, 2, 3, 4, 5 }, 0, 1440);
    LOBA_AC_Config.overrides.put(SLOTS, '00:00;23:00');

    Assert.areEqual(new List<String>(), check());
  }

  @IsTest
  static void shouldReadTheOrgsBusinessHours_WhenNoneIsDictated() {
    healthyPlanner();
    LOBA_AC_VerificarPlano.horarioOverride = null;
    LOBA_AC_Config.overrides.put(SLOTS, '10:00');
    Boolean wholeWeek = true;
    for (BusinessHours hours : [
      SELECT
        MondayStartTime,
        MondayEndTime,
        TuesdayStartTime,
        TuesdayEndTime,
        WednesdayStartTime,
        WednesdayEndTime,
        ThursdayStartTime,
        ThursdayEndTime,
        FridayStartTime,
        FridayEndTime
      FROM BusinessHours
      WHERE IsDefault = TRUE
    ]) {
      wholeWeek =
        hours.MondayStartTime == Time.newInstance(0, 0, 0, 0) &&
        hours.MondayEndTime == Time.newInstance(0, 0, 0, 0) &&
        hours.TuesdayStartTime == Time.newInstance(0, 0, 0, 0) &&
        hours.TuesdayEndTime == Time.newInstance(0, 0, 0, 0) &&
        hours.WednesdayStartTime == Time.newInstance(0, 0, 0, 0) &&
        hours.WednesdayEndTime == Time.newInstance(0, 0, 0, 0) &&
        hours.ThursdayStartTime == Time.newInstance(0, 0, 0, 0) &&
        hours.ThursdayEndTime == Time.newInstance(0, 0, 0, 0) &&
        hours.FridayStartTime == Time.newInstance(0, 0, 0, 0) &&
        hours.FridayEndTime == Time.newInstance(0, 0, 0, 0);
    }

    List<String> found = check();

    if (wholeWeek) {
      Assert.areEqual(
        new List<String>(),
        found,
        'A default Business Hours open all day holds 10:00'
      );
    } else {
      Assert.isNotNull(found);
    }
  }

  // ─── Channel ───

  @IsTest
  static void shouldReportAChannelFieldThatIsNotAContactField() {
    healthyPlanner();
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.PLAN_CHANNEL_FIELD,
      'Nao_Existe__c'
    );

    List<String> found = check();

    Assert.areEqual(
      new List<String>{
        keyLine(
          System.Label.LOBA_AC_Plano_VerCanalCampo,
          new List<String>{ LOBA_AC_Config.PLAN_CHANNEL_FIELD, 'Nao_Existe__c' }
        )
      },
      found,
      joined(found)
    );
  }

  @IsTest
  static void shouldReportChannelValuesThatAreNotInThePicklist_WithoutCase() {
    healthyPlanner();
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.PLAN_CHANNEL_VISIT,
      firstChannelValue().toUpperCase()
    );
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.PLAN_CHANNEL_MESSAGE,
      'Pombo-correio'
    );

    List<String> found = check();

    Assert.areEqual(
      new List<String>{
        keyLine(
          System.Label.LOBA_AC_Plano_VerCanalValor,
          new List<String>{
            LOBA_AC_Config.PLAN_CHANNEL_MESSAGE,
            'Pombo-correio',
            'LOBA_Canal_Preferido__c'
          }
        )
      },
      found,
      joined(found)
    );
  }

  @IsTest
  static void shouldAcceptAnyValue_WhenTheChannelFieldIsNotAPicklist() {
    healthyPlanner();
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_CHANNEL_FIELD, 'Title');
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_CHANNEL_VISIT, 'Qualquer');

    Assert.areEqual(new List<String>(), check());
  }

  // ─── Holidays ───

  @IsTest
  static void shouldWarnThatVisitsWouldFallOnHolidays_WhenTheYearHasNone() {
    healthyPlanner();
    LOBA_AC_Feriados.fixedHolidays = new Map<Date, String>();

    List<String> found = check();

    Assert.areEqual(
      new List<String>{
        keyLine(
          System.Label.LOBA_AC_Plano_VerSemFeriados,
          new List<String>{ LOBA_AC_Config.BUSINESS_HOURS }
        )
      },
      found,
      joined(found)
    );
    Assert.isTrue(found[0].contains('feriados'), found[0]);
  }

  @IsTest
  static void shouldNotWarn_WhenTheHolidayIsAfterTheYear() {
    healthyPlanner();
    LOBA_AC_Feriados.fixedHolidays = new Map<Date, String>{
      Date.today().addMonths(14) => 'Longe demais'
    };

    Assert.areEqual(1, check().size());
  }

  // ─── Capability lines ───

  @IsTest
  static void shouldSayYesWithTheNumberOfActiveRows_WhenThePlannerIsOn() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.CAPABILITY_PLANNER, 'sim');
    LOBA_AC_FontePlano.recordsOverride = new List<LOBA_AC_FontePlano>{
      row('A', true, 'Opportunity'),
      row('B', true, 'Lead'),
      row('C', false, 'Lead')
    };

    List<String> lines = LOBA_AC_VerificarPlano.capabilityLines();

    Assert.areEqual(
      keyLine(
        System.Label.LOBA_AC_Plano_CapSim,
        new List<String>{ LOBA_AC_Config.CAPABILITY_PLANNER, '2' }
      ),
      lines[0]
    );
    Assert.isTrue(lines[0].startsWith('Planear a semana: sim'), lines[0]);
  }

  @IsTest
  static void shouldSayNo_WhenThePlannerIsOff() {
    LOBA_AC_FontePlano.recordsOverride = new List<LOBA_AC_FontePlano>();

    List<String> lines = LOBA_AC_VerificarPlano.capabilityLines();

    Assert.areEqual(
      keyLine(
        System.Label.LOBA_AC_Plano_CapNao,
        new List<String>{ LOBA_AC_Config.CAPABILITY_PLANNER, '0' }
      ),
      lines[0]
    );
    Assert.isTrue(lines[0].contains('não'), lines[0]);
  }

  @IsTest
  static void shouldCountTheAccountsWithCoordinates_ForTheDistanceLine() {
    Assert.areEqual(
      keyLine(System.Label.LOBA_AC_Plano_CapDistNao, new List<String>{ '0' }),
      LOBA_AC_VerificarPlano.capabilityLines()[1]
    );
    LOBA_AC_VerificarPlano.geocoded = null;
    insert new List<Account>{
      new Account(
        Name = 'Com coordenadas',
        BillingLatitude = 41.1,
        BillingLongitude = -8.6
      ),
      new Account(
        Name = 'Outra',
        BillingLatitude = 38.7,
        BillingLongitude = -9.1
      ),
      new Account(Name = 'Sem coordenadas')
    };

    List<String> lines = LOBA_AC_VerificarPlano.capabilityLines();

    Assert.areEqual(2, lines.size());
    Assert.areEqual(
      keyLine(System.Label.LOBA_AC_Plano_CapDistSim, new List<String>{ '2' }),
      lines[1]
    );
  }

  @IsTest
  static void shouldCountZero_WhenTheUserCannotReadTheCoordinates() {
    User rep = LOBA_AC_TestData.createUser(
      'Standard User',
      'LOBA_Assistente_Comercial'
    );
    LOBA_AC_TestData.grantActivities(rep.Id);

    List<String> lines;
    System.runAs(rep) {
      lines = LOBA_AC_VerificarPlano.capabilityLines();
    }

    Assert.areEqual(2, lines.size());
    Assert.isTrue(lines[1].startsWith('Distância entre visitas: '), lines[1]);
  }
}
