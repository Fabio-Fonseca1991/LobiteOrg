/**
 * Tests for "LOBA AC Listar oportunidades": periods, order, the per-stage line, the weighted forecast and the cards;
 * and who lists the team's deals (LOBA_AC_Equipa): the custom permission LOBA_AC_Ver_Equipa, never View All Data.
 */
@IsTest
private class LOBA_AC_ListarOportunidadesTest {
  /** The permission set that grants the custom permission LOBA_AC_Ver_Equipa. */
  private static final String TEAM_PERMISSION_SET = 'LOBA_Assistente_Comercial_Equipa';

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

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(2, response.total, response.lista);
    Assert.isTrue(response.lista.contains('Por fase: '), response.lista);
    Assert.isTrue(
      response.lista.contains(
        LOBA_AC_Config.get(LOBA_AC_Config.STAGE_PROPOSAL) +
        ' (fase de proposta) 1'
      ),
      'The proposal stage is tagged: ' + response.lista
    );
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

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(1, response.total, response.lista);
    Assert.isTrue(response.lista.contains('AC Atrasada'), response.lista);
  }

  @IsTest
  static void shouldSayWhenNone_InTheNextWeek() {
    LOBA_AC_ListarOportunidades.Response response = listDeals(
      'próxima semana',
      'probabilidade'
    );

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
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
    // The premise is fixed: an install for all users gives every profile the team view (LOBA_AC_EquipaTest proves the
    // platform rule where nothing grants it).
    LOBA_AC_Equipa.teamViewForTests = false;
    User rep = newRep();
    insert rep;
    System.runAs(rep) {
      Assert.isFalse(LOBA_AC_Equipa.seesTheTeam(), 'A rep has no team view');
      LOBA_AC_ListarOportunidades.Response response = listDeals('', '');
      Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
      Assert.areEqual(0, response.total, 'The deals are the admin\'s');
    }
  }

  @IsTest
  static void shouldListOnlyHisOwn_WhenAnAdministratorLacksTheTeamPermission() {
    // View All Data (his profile's) lets him read every deal; without the team view he still lists only his own. The
    // premise is fixed: an install for admins only gives the System Administrator profile the team view, and
    // LOBA_AC_EquipaTest proves that View All Data alone does not.
    LOBA_AC_Equipa.teamViewForTests = false;
    User administrator = LOBA_AC_TestData.createUser(
      'System Administrator',
      null
    );

    System.runAs(administrator) {
      Assert.isFalse(
        LOBA_AC_Equipa.seesTheTeam(),
        'An administrator without the team view'
      );
      LOBA_AC_ListarOportunidades.Response response = listDeals('', '');
      Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
      Assert.areEqual(0, response.total, 'He owns no deal: ' + response.lista);
    }
  }

  @IsTest
  static void shouldListTheTeam_WhenTheUserHasTheTeamPermission() {
    // An administrator's profile, so the test reads the deals whatever the org's sharing model: the permission
    // widens the list from his own deals to every deal he can see, it gives no access.
    User manager = LOBA_AC_TestData.createUser(
      'System Administrator',
      TEAM_PERMISSION_SET
    );

    System.runAs(manager) {
      Assert.isTrue(
        LOBA_AC_Equipa.seesTheTeam(),
        'The permission set grants ' + LOBA_AC_Equipa.TEAM_PERMISSION
      );
      LOBA_AC_ListarOportunidades.Response response = listDeals('', '');
      Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
      Assert.areEqual(2, response.total, response.lista);
      Assert.isTrue(response.lista.contains(' da equipa'), response.lista);
      Assert.isTrue(
        response.lista.contains(
          [SELECT Owner.Name FROM Opportunity LIMIT 1].Owner.Name
        ),
        'Each deal with its owner: ' + response.lista
      );
    }
  }

  private static User newRep() {
    Id standard = LOBA_AC_TestData.profileId('Standard User');
    String unique = String.valueOf(Crypto.getRandomInteger()).replace('-', '');
    return new User(
      ProfileId = standard,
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
