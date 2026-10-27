/**
 * Tests for the agent action "LOBA Ler proposta".
 */
@IsTest
private class LOBA_LerPropostaTest {
  @TestSetup
  static void setup() {
    Map<String, PricebookEntry> entries = LOBA_TestDataPropostas.createCatalogue();
    LOBA_TestDataPropostas.createRuralProject(entries);
    LOBA_TestDataPropostas.createClientReplacement(entries);
  }

  @IsTest
  static void shouldReturnContextAndStep_WhenOneDealMatches() {
    LOBA_LerProposta.Response response = ask(LOBA_TestDataPropostas.OPP_RURAL);

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(
      [
        SELECT Id
        FROM Opportunity
        WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
      ]
      .Id,
      response.opportunityId,
      'Deal'
    );
    Assert.areEqual(
      String.valueOf(response.opportunityId),
      response.oportunidadeId,
      'The deal as text, for the agent'
    );
    Assert.areEqual('1 · Necessidades por validar', response.etapa, 'Step');
    Assert.areEqual(
      LOBA_TestDataPropostas.OPP_RURAL,
      response.oportunidadeNome,
      'Its name, so the agent knows which deal is open'
    );
    Assert.isTrue(
      response.contexto.contains('RFP (texto do cliente'),
      response.contexto
    );
    Assert.areEqual(
      LOBA_TestDataPropostas.OPP_RURAL,
      response.registo.Name,
      'Card record'
    );
  }

  @IsTest
  static void shouldReturnCandidates_WhenNameMatchesTwoDeals() {
    LOBA_LerProposta.Response response = ask('Teste Proposta');

    Assert.isFalse(response.sucesso, 'Ambiguous');
    Assert.areEqual(
      2,
      response.candidatos.split('\n').size(),
      response.candidatos
    );
  }

  @IsTest
  static void shouldSayNotFound_WhenUserCannotReadOpportunities() {
    User outsider = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      null
    );
    LOBA_LerProposta.Response response;

    System.runAs(outsider) {
      response = ask(LOBA_TestDataPropostas.OPP_RURAL);
    }

    Assert.isFalse(response.sucesso, 'No access');
    Assert.isTrue(
      response.erro.startsWith('Oportunidade não encontrada ou sem acesso'),
      response.erro
    );
  }

  @IsTest
  static void shouldGiveTheContext_ToMinimumAccessRepWithPermissionSet() {
    User rep = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    LOBA_LerProposta.Response response;

    System.runAs(rep) {
      response = ask(LOBA_TestDataPropostas.OPP_RURAL);
    }

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(
      3,
      response.contexto.countMatches('\nPROPOSTA nº '),
      response.contexto
    );
  }

  private static LOBA_LerProposta.Response ask(String term) {
    LOBA_LerProposta.Request request = new LOBA_LerProposta.Request();
    request.oportunidade = term;
    return LOBA_LerProposta.ler(
      new List<LOBA_LerProposta.Request>{ request }
    )[0];
  }
}
