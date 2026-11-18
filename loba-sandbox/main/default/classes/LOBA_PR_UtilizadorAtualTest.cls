/**
 * Tests for the name and the moment the agents greet with (LOBA_PR_UtilizadorAtual). Holidays come from the Business
 * Hours "LOBA Portugal", visible in tests (see LOBA_PR_FeriadosTest).
 * Clone of LOBA_UtilizadorAtualTest (Quotation Manager v28), 2026-11-18.
 */
@IsTest
private class LOBA_PR_UtilizadorAtualTest {
  private static final TimeZone LISBOA = TimeZone.getTimeZone('Europe/Lisbon');

  @IsTest
  static void shouldReturnFirstNameAndMoment() {
    User rep = LOBA_PR_TestDataFactory.createUser('Standard User', null);
    LOBA_PR_UtilizadorAtual.agora = Datetime.newInstanceGmt(
      2026,
      11,
      2,
      9,
      0,
      0
    );

    List<LOBA_PR_UtilizadorAtual.Response> responses;
    System.runAs(rep) {
      responses = LOBA_PR_UtilizadorAtual.ler(
        new List<LOBA_PR_UtilizadorAtual.Request>{
          new LOBA_PR_UtilizadorAtual.Request()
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
    LOBA_PR_UtilizadorAtual.agora = Datetime.newInstanceGmt(
      2026,
      11,
      2,
      9,
      0,
      0
    );
    LOBA_PR_UtilizadorAtual.Request novaIorque = new LOBA_PR_UtilizadorAtual.Request();
    novaIorque.fusoHorario = 'America/New_York';
    LOBA_PR_UtilizadorAtual.Request lisboa = new LOBA_PR_UtilizadorAtual.Request();
    lisboa.fusoHorario = 'Europe/Lisbon';

    List<LOBA_PR_UtilizadorAtual.Response> responses = LOBA_PR_UtilizadorAtual.ler(
      new List<LOBA_PR_UtilizadorAtual.Request>{ novaIorque, lisboa }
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
    User rep = LOBA_PR_TestDataFactory.createUser('Standard User', null);
    rep.FirstName = null;
    System.runAs(new User(Id = UserInfo.getUserId())) {
      update rep;
    }
    rep = [SELECT Id, LastName FROM User WHERE Id = :rep.Id];

    List<LOBA_PR_UtilizadorAtual.Response> responses;
    System.runAs(rep) {
      responses = LOBA_PR_UtilizadorAtual.ler(
        new List<LOBA_PR_UtilizadorAtual.Request>{ null }
      );
    }

    Assert.areEqual(rep.LastName, responses[0].primeiroNome, 'Last name');
  }

  @IsTest
  static void shouldSayFridayAfternoonBeforeTheWeekend() {
    String momento = LOBA_PR_UtilizadorAtual.momento(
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
    String momento = LOBA_PR_UtilizadorAtual.momento(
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
    String momento = LOBA_PR_UtilizadorAtual.momento(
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
    String momento = LOBA_PR_UtilizadorAtual.momento(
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
    Assert.areEqual(
      'sábado, 7 de novembro; manhã; fim de semana',
      LOBA_PR_UtilizadorAtual.momento(
        Datetime.newInstanceGmt(2026, 11, 7, 11, 0, 0),
        LISBOA
      ),
      'Saturday'
    );
    Assert.areEqual(
      'terça-feira, 1 de dezembro; tarde; hoje é feriado (Restauração da Independência)',
      LOBA_PR_UtilizadorAtual.momento(
        Datetime.newInstanceGmt(2026, 12, 1, 14, 0, 0),
        LISBOA
      ),
      'Holiday'
    );
  }
}
