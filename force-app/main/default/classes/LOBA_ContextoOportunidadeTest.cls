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
  static void shouldAnalyseTheDeal_WhenTheIdComesAfterTheObjectName() {
    // The record open on the rep's page, as the model may pass it: «Opportunity <Id>».
    Id comercialId = opportunityId(LOBA_TestDataFactory.OPP_COMERCIAL);

    LOBA_ContextoOportunidade.Response response = ask(
      'Opportunity ' + comercialId
    );

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(comercialId, response.opportunityId, 'The open deal');
  }

  @IsTest
  static void shouldAnalyseTheQuotesDeal_WhenGivenAQuoteId() {
    Quote proposal = [
      SELECT Id, OpportunityId
      FROM Quote
      WHERE Opportunity.Name = :LOBA_TestDataFactory.OPP_COMERCIAL
      LIMIT 1
    ];

    LOBA_ContextoOportunidade.Response response = ask(
      String.valueOf(proposal.Id)
    );

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(
      proposal.OpportunityId,
      response.opportunityId,
      'The quote open on the page means its deal'
    );
  }

  @IsTest
  static void shouldAnalyseTheOpenDeal_WhenGivenAnAccountIdWithOne() {
    Account entity = [SELECT Id FROM Account WHERE Name = 'Entidade Teste'];

    LOBA_ContextoOportunidade.Response response = ask('Account ' + entity.Id);

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(
      opportunityId(LOBA_TestDataFactory.OPP_VAZIA),
      response.opportunityId,
      'The account\'s only open deal'
    );
  }

  @IsTest
  static void shouldSayTheAccountHasNoOpenDeal_WhenGivenAnAccountIdWithNone() {
    Account hotel = LOBA_TestDataFactory.newEstablishment(
      'Hotel Sem Oportunidades',
      'Empreendimento turistico',
      'Hotel rural'
    );
    insert hotel;

    LOBA_ContextoOportunidade.Response response = ask(String.valueOf(hotel.Id));

    Assert.isFalse(response.sucesso, 'Nothing to analyse');
    Assert.areEqual(
      LOBA_ContextoOportunidade.ERROR_NO_OPEN_DEAL,
      response.erro,
      'No Id in the message'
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
      'Minimum Access - Salesforce',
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
    Assert.isTrue(
      response.contexto.contains('\nPITCH (fase Proposta)\n'),
      'The pitch fields are readable: ' + response.contexto
    );
  }

  @IsTest
  static void shouldAddPitch_WhenDealIsInProposta() {
    LOBA_RiskRules.recordsOverride = LOBA_RiskTestData.riskRules();

    LOBA_ContextoOportunidade.Response response = ask(
      LOBA_TestDataFactory.OPP_COMERCIAL
    );

    Assert.isTrue(
      response.contexto.contains('\nPITCH (fase Proposta)\n'),
      response.contexto
    );
    Assert.isTrue(
      response.contexto.contains(
        '\nPEDIDO numa chamada com ' + LOBA_TestDataFactory.DECISOR_COMERCIAL
      ),
      response.contexto
    );
    Assert.isTrue(
      response.contexto.contains('\nANTES a proposta expirou a '),
      'Expired proposal: ' + response.contexto
    );
    Assert.areEqual(
      response.opportunityId,
      response.registo.Id,
      'The card opens the deal'
    );
    Assert.areEqual(
      LOBA_TestDataFactory.OPP_COMERCIAL,
      response.registo.Name,
      'Card name'
    );
    Assert.areEqual('Proposta', response.registo.StageName, 'Card stage');
  }

  @IsTest
  static void shouldLeaveOutPitch_WhenNotAskedBeforeProposta() {
    LOBA_ContextoOportunidade.Response response = ask(
      LOBA_TestDataFactory.OPP_QUOTATION
    );

    Assert.isTrue(response.sucesso, 'Context found: ' + response.erro);
    Assert.isFalse(response.contexto.contains('PITCH'), response.contexto);
  }

  @IsTest
  static void shouldAddPitch_WhenAskedAtAnyStage() {
    LOBA_ContextoOportunidade.Response response = ask(
      LOBA_TestDataFactory.OPP_QUOTATION,
      true
    );

    Assert.isTrue(
      response.contexto.contains('\nPITCH (fase Levantamento técnico)\n'),
      response.contexto
    );
    Assert.isTrue(
      response.contexto.contains(
        ': validar as necessidades e marcar a apresentação da proposta'
      ),
      response.contexto
    );
  }

  @IsTest
  static void shouldRaiseProposalDoubts_AsFirstObjection() {
    Quote proposal = [
      SELECT Id
      FROM Quote
      WHERE Opportunity.Name = :LOBA_TestDataFactory.OPP_CONTROLO
      LIMIT 1
    ];
    proposal.LOBA_Duvidas__c = 'Prazo de instalação';
    update proposal;

    LOBA_ContextoOportunidade.Response response = ask(
      LOBA_TestDataFactory.OPP_CONTROLO
    );

    Assert.isTrue(
      response.contexto.contains(
        '\nOBJEÇÃO 1: dúvida registada na proposta: Prazo de instalação'
      ),
      response.contexto
    );
  }

  private static LOBA_ContextoOportunidade.Response ask(String term) {
    return ask(term, null);
  }

  private static LOBA_ContextoOportunidade.Response ask(
    String term,
    Boolean pitch
  ) {
    LOBA_ContextoOportunidade.Request request = new LOBA_ContextoOportunidade.Request();
    request.oportunidade = term;
    request.pitch = pitch;
    return LOBA_ContextoOportunidade.obter(
      new List<LOBA_ContextoOportunidade.Request>{ request }
    )[0];
  }

  private static Id opportunityId(String name) {
    return [SELECT Id FROM Opportunity WHERE Name = :name LIMIT 1].Id;
  }
}
