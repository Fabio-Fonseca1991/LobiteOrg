/**
 * Tests for the search of LOBA_PR_PropostaLeitura on stored proposals: by deal name, quote number and Id, by the deal's
 * or account's page, candidates when a name fits several deals, a deal without proposals, and the team rule. They build
 * a deal with the LOBA_AC_TestData factory, so an org whose own rules refuse the factory's deals fails them here only.
 */
@IsTest
private class LOBA_PR_PropostaLeituraDadosTest {
  /** The permission set that grants the custom permission LOBA_AC_Ver_Equipa. */
  private static final String TEAM_PERMISSION_SET = 'LOBA_Assistente_Comercial_Equipa';

  @TestSetup
  static void setup() {
    Opportunity deal = LOBA_AC_TestData.createDealWithDecisionMaker();
    LOBA_PR_TestData.createQuote(deal.Id, 'Primeira versão');
    LOBA_PR_TestData.createQuote(deal.Id, 'Segunda versão');
  }

  // ─── Stored records ──────────────────────────────────────────────────

  private static Opportunity deal() {
    return [SELECT Id, AccountId, Name FROM Opportunity LIMIT 1];
  }

  @IsTest
  static void shouldFindTheCurrentProposalByDealName_AndSayWhichRuleChoseIt() {
    LOBA_PR_PropostaLeitura.Encontrada found = LOBA_PR_PropostaLeitura.find(
      'Sales Cloud Teste',
      null
    );

    Assert.isNotNull(found.proposta, 'Erro: ' + found.erro);
    Assert.areEqual(
      'Segunda versão',
      found.proposta.Name,
      'The latest, none is synced'
    );
    Assert.areEqual(1, found.outras.size(), 'The other version');
    Assert.areEqual(
      LOBA_PR_PropostaLeitura.RULE_LATEST,
      found.regra,
      'The rule is said'
    );
  }

  @IsTest
  static void shouldFindAProposalByItsNumberItsIdAndItsDealOrAccountPage() {
    Quote first = [
      SELECT Id, QuoteNumber
      FROM Quote
      WHERE Name = 'Primeira versão'
    ];

    LOBA_PR_PropostaLeitura.Encontrada byNumber = LOBA_PR_PropostaLeitura.find(
      'nº ' + Integer.valueOf(first.QuoteNumber),
      null
    );
    LOBA_PR_PropostaLeitura.Encontrada byId = LOBA_PR_PropostaLeitura.find(
      'Quote ' + first.Id,
      null
    );
    LOBA_PR_PropostaLeitura.Encontrada byDeal = LOBA_PR_PropostaLeitura.find(
      String.valueOf(deal().Id),
      null
    );
    LOBA_PR_PropostaLeitura.Encontrada byAccount = LOBA_PR_PropostaLeitura.find(
      '',
      deal().AccountId
    );
    LOBA_PR_PropostaLeitura.Encontrada byWordsThenPage = LOBA_PR_PropostaLeitura.find(
      'esta proposta',
      first.Id
    );

    Assert.areEqual(
      first.Id,
      byNumber.proposta?.Id,
      'By number: ' + byNumber.erro
    );
    Assert.areEqual(first.Id, byId.proposta?.Id, 'By Id: ' + byId.erro);
    Assert.areEqual(
      '',
      byId.regra,
      'The rep named the proposal: no rule to say'
    );
    Assert.areEqual(
      'Segunda versão',
      byDeal.proposta?.Name,
      'By the deal Id: ' + byDeal.erro
    );
    Assert.areEqual(
      'Segunda versão',
      byAccount.proposta?.Name,
      'By the account page: ' + byAccount.erro
    );
    Assert.areEqual(
      first.Id,
      byWordsThenPage.proposta?.Id,
      'Words that find nothing fall back to the page record: ' +
      byWordsThenPage.erro
    );
  }

  @IsTest
  static void shouldOfferTheDealsAsCandidates_WhenTheNameFitsSeveral() {
    insert LOBA_AC_TestData.newOpportunity(
      deal().AccountId,
      LOBA_AC_TestData.DEAL + ' Fase 2',
      LOBA_AC_Config.STAGE_QUALIFY,
      5000,
      Date.today().addDays(60)
    );
    LOBA_PR_TestData.createQuote(
      [SELECT Id FROM Opportunity WHERE Name LIKE '%Fase 2'].Id,
      'Fase 2'
    );

    LOBA_PR_PropostaLeitura.Encontrada found = LOBA_PR_PropostaLeitura.find(
      'Sales Cloud Teste',
      null
    );

    Assert.isNull(found.proposta, 'Two deals: the rep chooses');
    Assert.areEqual(
      LOBA_PR_PropostaLeitura.ERROR_SEVERAL,
      found.erro,
      'Asks which'
    );
    Assert.areEqual(2, found.candidatos.split('\n').size(), found.candidatos);
  }

  @IsTest
  static void shouldSayTheDealHasNoProposal() {
    Account client = LOBA_AC_TestData.newAccount('Cliente Sem Proposta');
    insert client;
    insert LOBA_AC_TestData.newOpportunity(
      client.Id,
      'Negócio sem proposta',
      LOBA_AC_Config.STAGE_QUALIFY,
      1000,
      Date.today().addDays(30)
    );

    LOBA_PR_PropostaLeitura.Encontrada found = LOBA_PR_PropostaLeitura.find(
      'Negócio sem proposta',
      null
    );

    Assert.isNull(found.proposta, 'No proposal');
    Assert.areEqual(
      LOBA_PR_PropostaLeitura.ERROR_NONE,
      found.erro,
      'The deal exists, the proposal does not'
    );
  }

  @IsTest
  static void shouldSearchTheTeamsProposalsByName_OnlyWithTheTeamPermission() {
    User administrator = LOBA_AC_TestData.createUser(
      'System Administrator',
      null
    );
    User manager = LOBA_AC_TestData.createUser(
      'System Administrator',
      TEAM_PERMISSION_SET
    );

    // The first premise is fixed: an install of the base gives the team view to administrators (for admins only) or to
    // everyone (for all users); LOBA_AC_EquipaTest proves the platform rule. The second half asks the platform again.
    LOBA_AC_Equipa.teamViewForTests = false;
    System.runAs(administrator) {
      Assert.isFalse(LOBA_AC_Equipa.seesTheTeam(), 'No team view');
      LOBA_PR_PropostaLeitura.Encontrada own = LOBA_PR_PropostaLeitura.find(
        'Sales Cloud Teste',
        null
      );
      Assert.isNull(
        own.proposta,
        'He searches his own; these are another user\'s'
      );
      Assert.areEqual(
        LOBA_PR_PropostaLeitura.ERROR_OTHER_OWNER,
        own.erro,
        'And is told they are not his'
      );
    }
    LOBA_AC_Equipa.teamViewForTests = null;
    System.runAs(manager) {
      Assert.isTrue(LOBA_AC_Equipa.seesTheTeam(), 'Team view');
      LOBA_PR_PropostaLeitura.Encontrada found = LOBA_PR_PropostaLeitura.find(
        'Sales Cloud Teste',
        null
      );
      Assert.isNotNull(found.proposta, 'The team\'s proposal: ' + found.erro);
    }
  }
}
