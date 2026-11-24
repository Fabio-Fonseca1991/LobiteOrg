/**
 * Tests for the name and the moment the agents greet with (LOBA_AC_UtilizadorAtual). The holidays are the org's
 * (LOBA_AC_Feriados) and a test can't create them, so each test whose words depend on them says which days are
 * holidays (LOBA_AC_Feriados.fixedHolidays); the last test reads the org's own Business Hours, when it has a holiday.
 */
@IsTest
private class LOBA_AC_UtilizadorAtualTest {
  private static final TimeZone LISBOA = TimeZone.getTimeZone('Europe/Lisbon');
  private static final Map<Date, String> NO_HOLIDAYS = new Map<Date, String>();
  /** Tuesday 1 December 2026. */
  private static final Map<Date, String> FIRST_OF_DECEMBER = new Map<Date, String>{
    Date.newInstance(2026, 12, 1) => 'Restauração da Independência'
  };

  @IsTest
  static void shouldReturnFirstNameAndMoment() {
    User rep = LOBA_AC_TestData.createUser('Standard User', null);
    LOBA_AC_Feriados.fixedHolidays = NO_HOLIDAYS;
    LOBA_AC_UtilizadorAtual.agora = Datetime.newInstanceGmt(
      2026,
      11,
      2,
      9,
      0,
      0
    );

    List<LOBA_AC_UtilizadorAtual.Response> responses;
    System.runAs(rep) {
      responses = LOBA_AC_UtilizadorAtual.ler(
        new List<LOBA_AC_UtilizadorAtual.Request>{
          new LOBA_AC_UtilizadorAtual.Request()
        }
      );
    }

    Assert.areEqual(1, responses.size(), 'One response');
    Assert.areEqual('Teste', responses[0].primeiroNome, 'First name');
    Assert.areEqual(
      'segunda-feira, 2 de novembro; manhã; primeiro dia útil depois do fim de semana',
      responses[0].momento,
      'Monday morning in Lisbon'
    );
  }

  @IsTest
  static void shouldUseTheTimeZoneAsked() {
    // 09:00 in Lisbon is 04:00 in New York: still night there.
    LOBA_AC_UtilizadorAtual.agora = Datetime.newInstanceGmt(
      2026,
      11,
      2,
      9,
      0,
      0
    );
    LOBA_AC_UtilizadorAtual.Request novaIorque = new LOBA_AC_UtilizadorAtual.Request();
    novaIorque.fusoHorario = 'America/New_York';
    LOBA_AC_UtilizadorAtual.Request lisboa = new LOBA_AC_UtilizadorAtual.Request();
    lisboa.fusoHorario = 'Europe/Lisbon';

    List<LOBA_AC_UtilizadorAtual.Response> responses = LOBA_AC_UtilizadorAtual.ler(
      new List<LOBA_AC_UtilizadorAtual.Request>{ novaIorque, lisboa }
    );

    Assert.areEqual(2, responses.size(), 'One response per request');
    Assert.isTrue(
      responses[0].momento.startsWith('segunda-feira, 2 de novembro; noite'),
      responses[0].momento
    );
    Assert.isTrue(
      responses[1].momento.startsWith('segunda-feira, 2 de novembro; manhã'),
      responses[1].momento
    );
  }

  @IsTest
  static void shouldReturnLastName_WhenNoFirstName() {
    User rep = LOBA_AC_TestData.createUser('Standard User', null);
    rep.FirstName = null;
    System.runAs(new User(Id = UserInfo.getUserId())) {
      update rep;
    }
    rep = [SELECT Id, LastName FROM User WHERE Id = :rep.Id];

    List<LOBA_AC_UtilizadorAtual.Response> responses;
    System.runAs(rep) {
      responses = LOBA_AC_UtilizadorAtual.ler(
        new List<LOBA_AC_UtilizadorAtual.Request>{ null }
      );
    }

    Assert.areEqual(rep.LastName, responses[0].primeiroNome, 'Last name');
  }

  @IsTest
  static void shouldSayFridayAfternoonBeforeTheWeekend() {
    LOBA_AC_Feriados.fixedHolidays = NO_HOLIDAYS;

    String momento = LOBA_AC_UtilizadorAtual.momento(
      Datetime.newInstanceGmt(2026, 11, 6, 15, 0, 0),
      LISBOA
    );

    Assert.areEqual(
      'sexta-feira, 6 de novembro; tarde; último dia útil antes do fim de semana',
      momento,
      'Friday'
    );
  }

  @IsTest
  static void shouldSayHolidayEveAndMonthEnd() {
    // Monday 30 November 2026: Tuesday 1 December is a holiday, so the next working day is in December.
    LOBA_AC_Feriados.fixedHolidays = FIRST_OF_DECEMBER;

    String momento = LOBA_AC_UtilizadorAtual.momento(
      Datetime.newInstanceGmt(2026, 11, 30, 21, 0, 0),
      LISBOA
    );

    Assert.areEqual(
      'segunda-feira, 30 de novembro; noite; primeiro dia útil depois do fim de semana; ' +
      'último dia útil antes do feriado (Restauração da Independência); último dia útil do mês',
      momento,
      'Holiday eve at month end'
    );
  }

  @IsTest
  static void shouldSayTheDayAfterAHoliday() {
    LOBA_AC_Feriados.fixedHolidays = FIRST_OF_DECEMBER;

    String momento = LOBA_AC_UtilizadorAtual.momento(
      Datetime.newInstanceGmt(2026, 12, 2, 10, 0, 0),
      LISBOA
    );

    Assert.areEqual(
      'quarta-feira, 2 de dezembro; manhã; primeiro dia útil depois do feriado (Restauração da Independência)',
      momento,
      'Day after 1 December'
    );
  }

  @IsTest
  static void shouldSayTheDayAfterALongWeekend() {
    // Good Friday 2027 is 26 March: the Monday after is the first working day after a long weekend.
    LOBA_AC_Feriados.fixedHolidays = new Map<Date, String>{
      Date.newInstance(2027, 3, 26) => 'Sexta-feira Santa 2027'
    };

    String momento = LOBA_AC_UtilizadorAtual.momento(
      Datetime.newInstanceGmt(2027, 3, 29, 9, 0, 0),
      LISBOA
    );

    Assert.areEqual(
      'segunda-feira, 29 de março; manhã; primeiro dia útil depois de um fim de semana prolongado (Sexta-feira Santa 2027)',
      momento,
      'Monday after Good Friday'
    );
  }

  @IsTest
  static void shouldSayWeekendAndHoliday() {
    LOBA_AC_Feriados.fixedHolidays = FIRST_OF_DECEMBER;

    Assert.areEqual(
      'sábado, 7 de novembro; manhã; fim de semana',
      LOBA_AC_UtilizadorAtual.momento(
        Datetime.newInstanceGmt(2026, 11, 7, 11, 0, 0),
        LISBOA
      ),
      'Saturday'
    );
    Assert.areEqual(
      'terça-feira, 1 de dezembro; tarde; hoje é feriado (Restauração da Independência)',
      LOBA_AC_UtilizadorAtual.momento(
        Datetime.newInstanceGmt(2026, 12, 1, 14, 0, 0),
        LISBOA
      ),
      'Holiday'
    );
  }

  @IsTest
  static void shouldSayTodayIsAHoliday_WhenTheOrgsBusinessHoursHasOne() {
    // No fixed holidays here: the org's own Business Hours, end to end.
    Map<Date, String> orgHolidays = LOBA_AC_Feriados.holidays(
      Date.newInstance(2026, 11, 1),
      Date.newInstance(2027, 4, 30)
    );
    if (orgHolidays.isEmpty()) {
      // The Business Hours the config points to has no holiday in these six months (LOBA's sandbox has none at all,
      // 2026-11-18) and a test can't create one: nothing to check. The words for a holiday are checked above.
      return;
    }
    List<Date> days = new List<Date>(orgHolidays.keySet());
    days.sort();

    String momento = LOBA_AC_UtilizadorAtual.momento(
      Datetime.newInstanceGmt(days[0], Time.newInstance(12, 0, 0, 0)),
      TimeZone.getTimeZone('GMT')
    );

    Assert.isTrue(
      momento.endsWith('hoje é feriado (' + orgHolidays.get(days[0]) + ')'),
      momento
    );
  }
}
