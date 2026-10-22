/**
 * Tests for the agent action "LOBA Guardar necessidades" (confirmation 1).
 */
@IsTest
private class LOBA_GuardarNecessidadesTest {
  private static final String NEEDS = '1. forno combinado elétrico 10 GN · 1 · RFP\n2. placa de indução · 1 · reunião\nPRAZO 31/01/2027';

  @TestSetup
  static void setup() {
    LOBA_TestDataPropostas.createRuralProject(
      LOBA_TestDataPropostas.createCatalogue()
    );
  }

  @IsTest
  static void shouldSaveNeedsAndMoveTheStep_WhenValid() {
    LOBA_GuardarNecessidades.Response response = save(
      LOBA_TestDataPropostas.OPP_RURAL,
      NEEDS
    );

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Opportunity deal = rural();
    Assert.areEqual(
      NEEDS,
      deal.LOBA_Necessidades_Validadas__c,
      'Stored normalised'
    );
    Assert.isNotNull(deal.LOBA_Necessidades_Validadas_Em__c, 'When');
    Assert.areEqual(
      '2 · Necessidades validadas',
      deal.LOBA_Etapa_Proposta__c,
      'Step'
    );
    Assert.isTrue(
      response.resumo.startsWith(
        'Necessidades guardadas: 2 requisitos, prazo 31/01/2027.'
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldWriteNothing_WhenNeedsAreEmpty() {
    LOBA_GuardarNecessidades.Response response = save(
      LOBA_TestDataPropostas.OPP_RURAL,
      '  '
    );

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.areEqual(
      'Indica pelo menos um requisito.',
      response.erro,
      'Message'
    );
    Assert.isNull(rural().LOBA_Necessidades_Validadas__c, 'Nothing written');
  }

  @IsTest
  static void shouldWriteAsRep_WhenMinimumAccessUserWithPermissionSet() {
    User rep = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    LOBA_GuardarNecessidades.Response response;

    System.runAs(rep) {
      response = save(LOBA_TestDataPropostas.OPP_RURAL, NEEDS);
    }

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(
      NEEDS,
      rural().LOBA_Necessidades_Validadas__c,
      'Written by the rep'
    );
  }

  @IsTest
  static void shouldSayNotFound_WhenNoDealMatches() {
    LOBA_GuardarNecessidades.Response response = save('Nada parecido', NEEDS);

    Assert.isFalse(response.sucesso, 'Not found');
    Assert.isTrue(
      response.erro.startsWith('Oportunidade não encontrada ou sem acesso'),
      response.erro
    );
  }

  @IsTest
  static void shouldRefuse_WhenDealIsClosed() {
    Id lost = [SELECT Id FROM Opportunity WHERE Name = 'Perdida projeto 1'].Id;

    LOBA_GuardarNecessidades.Response response = save(lost, NEEDS);

    Assert.isFalse(response.sucesso, 'Closed');
    Assert.areEqual(
      LOBA_GuardarNecessidades.ERROR_CLOSED,
      response.erro,
      'Message'
    );
  }

  private static Opportunity rural() {
    return [
      SELECT
        LOBA_Necessidades_Validadas__c,
        LOBA_Necessidades_Validadas_Em__c,
        LOBA_Etapa_Proposta__c
      FROM Opportunity
      WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
    ];
  }

  private static LOBA_GuardarNecessidades.Response save(
    String deal,
    String needs
  ) {
    LOBA_GuardarNecessidades.Request request = new LOBA_GuardarNecessidades.Request();
    request.oportunidade = deal;
    request.necessidades = needs;
    return LOBA_GuardarNecessidades.guardar(
      new List<LOBA_GuardarNecessidades.Request>{ request }
    )[0];
  }
}
