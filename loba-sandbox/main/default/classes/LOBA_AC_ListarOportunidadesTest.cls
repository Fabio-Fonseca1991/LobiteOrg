/**
 * Tests for "LOBA AC Listar oportunidades": periods, order, the per-stage line, the weighted forecast and the cards.
 */
@IsTest
private class LOBA_AC_ListarOportunidadesTest {
  @TestSetup
  static void setup() {
    Account client = LOBA_AC_TestData.newAccount(LOBA_AC_TestData.ACCOUNT);
    insert client;
    Date today = Date.today();
    insert new List<Opportunity>{
      LOBA_AC_TestData.newOpportunity(
        client.Id,
        'AC Atrasada',
        LOBA_AC_Config.STAGE_PROPOSAL,
        5000,
        today.addDays(-3)
      ),
      LOBA_AC_TestData.newOpportunity(
        client.Id,
        'AC Longe',
        LOBA_AC_Config.STAGE_QUALIFY,
        20000,
        today.addDays(200)
      )
    };
  }

  private static LOBA_AC_ListarOportunidades.Response listDeals(
    String period,
    String order
  ) {
    LOBA_AC_TestData.useAmount();
    LOBA_AC_ListarOportunidades.Request request = new LOBA_AC_ListarOportunidades.Request();
    request.periodo = period;
    request.ordenar = order;
    return LOBA_AC_ListarOportunidades.listar(
      new List<LOBA_AC_ListarOportunidades.Request>{ request }
    )[0];
  }

  @IsTest
  static void shouldListAll_WithStagesTotalAndCards() {
    Test.startTest();
    LOBA_AC_ListarOportunidades.Response response = listDeals('', '');
    Test.stopTest();

    Assert.isTrue(response.sucesso, response.erro);
    Assert.areEqual(2, response.total, response.lista);
    Assert.isTrue(response.lista.contains('Por fase: '), response.lista);
    Assert.isTrue(
      response.lista.contains(
        'Valor total ' + LOBA_AC_OpportunityContextFormatter.formatMoney(25000)
      ),
      response.lista
    );
    Assert.isTrue(response.lista.contains('(atrasada)'), response.lista);
    Assert.areEqual(2, response.registos.size(), 'One card each');
    Assert.areEqual(
      'AC Longe',
      response.registos[0].Name,
      'Highest value first'
    );
  }

  @IsTest
  static void shouldKeepOverdueDeals_InTheCurrentMonth() {
    LOBA_AC_ListarOportunidades.Response response = listDeals(
      'este mês',
      'fecho'
    );

    Assert.isTrue(response.sucesso, response.erro);
    Assert.areEqual(1, response.total, response.lista);
    Assert.isTrue(response.lista.contains('AC Atrasada'), response.lista);
  }

  @IsTest
  static void shouldSayWhenNone_InTheNextWeek() {
    LOBA_AC_ListarOportunidades.Response response = listDeals(
      'próxima semana',
      'probabilidade'
    );

    Assert.isTrue(response.sucesso, response.erro);
    Assert.areEqual(0, response.total, response.lista);
    Assert.isTrue(
      response.lista.startsWith('Nenhuma oportunidade aberta'),
      response.lista
    );
  }

  @IsTest
  static void shouldRefuseAnUnknownPeriodOrOrder() {
    Assert.isFalse(listDeals('ontem', '').sucesso, 'Unknown period');
    Assert.isFalse(listDeals('', 'cor').sucesso, 'Unknown order');
  }

  @IsTest
  static void shouldComputePeriodBounds() {
    Date wednesday = Date.newInstance(2026, 11, 18);

    Assert.areEqual(
      Date.newInstance(2026, 11, 22),
      LOBA_AC_ListarOportunidades.periodEnd('semana', wednesday),
      'Sunday'
    );
    Assert.areEqual(
      Date.newInstance(2026, 12, 31),
      LOBA_AC_ListarOportunidades.periodEnd('trimestre', wednesday),
      'Quarter end'
    );
    Assert.areEqual(
      Date.newInstance(2026, 12, 1),
      LOBA_AC_ListarOportunidades.periodStart('proximo mes', wednesday),
      'Next month starts'
    );
    Assert.areEqual(
      Date.newInstance(2026, 12, 31),
      LOBA_AC_ListarOportunidades.periodEnd('proximo mes', wednesday),
      'Next month ends'
    );
    Assert.isNull(
      LOBA_AC_ListarOportunidades.periodEnd('todas', wednesday),
      'All'
    );
  }

  @IsTest
  static void shouldListOnlyHisOwn_ForARep() {
    User rep = newRep();
    if (rep == null) {
      return; // No Standard User profile in this org.
    }
    insert rep;
    System.runAs(rep) {
      LOBA_AC_ListarOportunidades.Response response = listDeals('', '');
      Assert.isTrue(response.sucesso, response.erro);
      Assert.areEqual(0, response.total, 'The deals are the admin\'s');
    }
  }

  private static User newRep() {
    List<Profile> profiles = [
      SELECT Id
      FROM Profile
      WHERE Name IN ('Standard User', 'Utilizador padrão')
      LIMIT 1
    ];
    if (profiles.isEmpty()) {
      return null;
    }
    Profile standard = profiles[0];
    String unique = String.valueOf(Crypto.getRandomInteger()).replace('-', '');
    return new User(
      ProfileId = standard.Id,
      LastName = 'Rep AC',
      FirstName = 'Teste',
      Alias = 'repac',
      Email = 'rep.ac@exemplo.invalid',
      Username = 'rep.ac.' + unique + '@exemplo.invalid',
      TimeZoneSidKey = 'Europe/Lisbon',
      LocaleSidKey = 'pt_PT',
      LanguageLocaleKey = 'en_US',
      EmailEncodingKey = 'UTF-8'
    );
  }
}
