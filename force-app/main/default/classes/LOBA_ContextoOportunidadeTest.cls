/**
 * Tests for the agent action "LOBA Contexto da oportunidade" on the showcase records.
 */
@IsTest
private class LOBA_ContextoOportunidadeTest {
  @TestSetup
  static void setup() {
    LOBA_TestDataFactory.createShowcases();
  }

  @IsTest
  static void shouldReturnFactsRiskAlertAndProbability_WhenOneDealMatches() {
    LOBA_RiskRules.recordsOverride = LOBA_RiskTestData.riskRules();

    Test.startTest();
    LOBA_ContextoOportunidade.Response response = ask(
      LOBA_TestDataFactory.OPP_COMERCIAL
    );
    Test.stopTest();

    Assert.isTrue(response.sucesso, 'Context found: ' + response.erro);
    Assert.areEqual(
      opportunityId(LOBA_TestDataFactory.OPP_COMERCIAL),
      response.opportunityId,
      'Id'
    );
    Assert.isTrue(
      response.contexto.startsWith(
        'OPORTUNIDADE ' + LOBA_TestDataFactory.OPP_COMERCIAL
      ),
      response.contexto
    );
    Assert.isTrue(
      response.contexto.contains('\nRISCO Alto 60: Sem atividade há'),
      response.contexto
    );
    Assert.isTrue(
      response.contexto.contains('\nALERTA nenhum'),
      response.contexto
    );
    Assert.isTrue(
      response.contexto.contains('\nPROBABILIDADE '),
      response.contexto
    );
    Assert.isTrue(
      response.contexto.contains('+10 Potencial A'),
      response.contexto
    );
  }

  @IsTest
  static void shouldDescribeOpenAlert_WhenOneExists() {
    LOBA_RiskRules.recordsOverride = LOBA_RiskTestData.riskRules();
    insert new LOBA_Alerta__c(
      LOBA_Oportunidade__c = opportunityId(LOBA_TestDataFactory.OPP_COMERCIAL),
      LOBA_Estado__c = LOBA_RiskAlertCheck.STATE_OPEN,
      LOBA_Email_Enviado_Em__c = Datetime.now(),
      LOBA_Escalado_Em__c = Datetime.now()
    );

    LOBA_ContextoOportunidade.Response response = ask(
      LOBA_TestDataFactory.OPP_COMERCIAL
    );

    Assert.isTrue(
      response.contexto.contains('\nALERTA Por tratar desde '),
      response.contexto
    );
    Assert.isTrue(
      response.contexto.contains(
        'email ao comercial enviado, escalado ao gestor'
      ),
      response.contexto
    );
  }

  @IsTest
  static void shouldListCandidates_WhenSeveralDealsMatch() {
    LOBA_ContextoOportunidade.Response response = ask('Teste');

    Assert.isFalse(response.sucesso, 'Needs a choice');
    Assert.isTrue(
      response.erro.startsWith('Há várias oportunidades'),
      response.erro
    );
    Assert.areEqual(
      LOBA_Pesquisa.MAX_CANDIDATES,
      response.candidatos.split('\n').size(),
      response.candidatos
    );
  }

  @IsTest
  static void shouldSayNotFound_WhenNothingMatches() {
    LOBA_ContextoOportunidade.Response response = ask('Inexistente');

    Assert.isFalse(response.sucesso, 'Not found');
    Assert.areEqual(
      'Oportunidade não encontrada ou sem acesso: Inexistente.',
      response.erro,
      'Message'
    );
  }

  @IsTest
  static void shouldAskForDeal_WhenBlank() {
    LOBA_ContextoOportunidade.Response response = ask(' ');

    Assert.isFalse(response.sucesso, 'Nothing asked');
    Assert.areEqual('Indica a oportunidade.', response.erro, 'Message');
  }

  @IsTest
  static void shouldSayNotFound_WhenUserCannotReadOpportunities() {
    User outsider = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      null
    );
    LOBA_ContextoOportunidade.Response response;

    System.runAs(outsider) {
      response = ask(LOBA_TestDataFactory.OPP_COMERCIAL);
    }

    Assert.isFalse(response.sucesso, 'No access');
    Assert.isTrue(
      response.erro.startsWith('Oportunidade não encontrada ou sem acesso'),
      response.erro
    );
  }

  @IsTest
  static void shouldGiveFullContext_ToRepWithPermissionSet() {
    LOBA_RiskRules.recordsOverride = LOBA_RiskTestData.riskRules();
    User rep = LOBA_TestDataFactory.createUser(
      'Standard User',
      'LOBA_Agentes_Vendas'
    );
    LOBA_ContextoOportunidade.Response response;

    System.runAs(rep) {
      response = ask(LOBA_TestDataFactory.OPP_COMERCIAL);
    }

    Assert.isTrue(response.sucesso, 'Context found: ' + response.erro);
    Assert.isTrue(
      response.contexto.contains('\nPROBABILIDADE '),
      response.contexto
    );
  }

  private static LOBA_ContextoOportunidade.Response ask(String term) {
    LOBA_ContextoOportunidade.Request request = new LOBA_ContextoOportunidade.Request();
    request.oportunidade = term;
    return LOBA_ContextoOportunidade.obter(
      new List<LOBA_ContextoOportunidade.Request>{ request }
    )[0];
  }

  private static Id opportunityId(String name) {
    return [SELECT Id FROM Opportunity WHERE Name = :name LIMIT 1].Id;
  }
}
