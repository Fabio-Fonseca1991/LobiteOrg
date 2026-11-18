/**
 * Tests for the agent action "LOBA Ler proposta".
 * Clone of LOBA_LerPropostaTest (Quotation Manager v28), 2026-11-18.
 */
@IsTest
private class LOBA_PR_LerPropostaTest {
  @TestSetup
  static void setup() {
    Map<String, PricebookEntry> entries = LOBA_PR_TestDataPropostas.createCatalogue();
    LOBA_PR_TestDataPropostas.createRuralProject(entries);
    LOBA_PR_TestDataPropostas.createClientReplacement(entries);
  }

  @IsTest
  static void shouldReturnContextAndStep_WhenOneDealMatches() {
    LOBA_PR_LerProposta.Response response = ask(
      LOBA_PR_TestDataPropostas.OPP_RURAL
    );

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(
      [
        SELECT Id
        FROM Opportunity
        WHERE Name = :LOBA_PR_TestDataPropostas.OPP_RURAL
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
      LOBA_PR_TestDataPropostas.OPP_RURAL,
      response.oportunidadeNome,
      'Its name, so the agent knows which deal is open'
    );
    Assert.isTrue(
      response.contexto.contains('RFP (texto do cliente'),
      response.contexto
    );
    Assert.areEqual(
      LOBA_PR_TestDataPropostas.OPP_RURAL,
      response.registo.Name,
      'Card record'
    );
    Assert.areEqual('', response.candidatos, 'No list waiting for a choice');
  }

  @IsTest
  static void shouldLabelTheDealsStage_ApartFromTheProposalStep() {
    // Fábio, 2026-10-29: «Em que fase está essa proposta?» got «etapa 4 · Proposta criada» while the deal was in
    // Levantamento técnico: the stage came unlabelled and only the step said «etapa».
    Opportunity deal = [
      SELECT StageName
      FROM Opportunity
      WHERE Name = :LOBA_PR_TestDataPropostas.OPP_RURAL
    ];

    LOBA_PR_LerProposta.Response response = ask(
      LOBA_PR_TestDataPropostas.OPP_RURAL
    );

    Assert.isTrue(
      response.contexto.contains('fase da oportunidade ' + deal.StageName),
      response.contexto
    );
    Assert.isTrue(
      response.contexto.contains('etapa da proposta 1 · Necessidades'),
      response.contexto
    );
  }

  @IsTest
  static void shouldNameTheQuoteStatus_AsTheQuotesPathShowsIt() {
    // Fábio, 2026-10-29: the agent said «rascunho»/«Apresentada» while the quote's path showed Draft/Presented. The
    // status now comes as Salesforce labels it for the user reading it (his own language), marked «estado».
    String denied;
    for (
      Schema.PicklistEntry entry : Quote.Status.getDescribe()
        .getPicklistValues()
    ) {
      if (entry.getValue() == 'Denied') {
        denied = entry.getLabel();
      }
    }

    LOBA_PR_LerProposta.Response response = ask(
      LOBA_PR_TestDataPropostas.OPP_RURAL
    );

    Assert.isTrue(
      response.contexto.contains('· estado ' + denied + ' ·'),
      response.contexto
    );
  }

  @IsTest
  static void shouldReturnCandidates_WhenNameMatchesTwoDeals() {
    LOBA_PR_LerProposta.Response response = ask('Teste Proposta');

    Assert.isFalse(response.sucesso, 'Ambiguous');
    Assert.areEqual(
      2,
      response.candidatos.split('\n').size(),
      response.candidatos
    );
  }

  @IsTest
  static void shouldSayNotFound_WhenUserCannotReadOpportunities() {
    User outsider = LOBA_PR_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      null
    );
    LOBA_PR_LerProposta.Response response;

    System.runAs(outsider) {
      response = ask(LOBA_PR_TestDataPropostas.OPP_RURAL);
    }

    Assert.isFalse(response.sucesso, 'No access');
    Assert.isTrue(
      response.erro.startsWith('Oportunidade não encontrada ou sem acesso'),
      response.erro
    );
  }

  @IsTest
  static void shouldGiveTheContext_ToMinimumAccessRepWithPermissionSet() {
    User rep = LOBA_PR_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    LOBA_PR_LerProposta.Response response;

    System.runAs(rep) {
      response = ask(LOBA_PR_TestDataPropostas.OPP_RURAL);
    }

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(
      3,
      response.contexto.countMatches('\nOUTRA PROPOSTA DO CLIENTE nº '),
      response.contexto
    );
  }

  @IsTest
  static void shouldReadTheQuotesDeal_WhenGivenAQuoteId() {
    Quote proposal = [
      SELECT Id, OpportunityId
      FROM Quote
      ORDER BY CreatedDate
      LIMIT 1
    ];

    LOBA_PR_LerProposta.Response response = ask(String.valueOf(proposal.Id));

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(
      String.valueOf(proposal.OpportunityId),
      response.oportunidadeId,
      'The quote open on the page means its deal'
    );
  }

  @IsTest
  static void shouldReadTheQuotesDeal_WhenTheIdComesAfterTheObjectName() {
    Quote proposal = [
      SELECT Id, OpportunityId
      FROM Quote
      ORDER BY CreatedDate
      LIMIT 1
    ];

    LOBA_PR_LerProposta.Response response = ask('Quote ' + proposal.Id);

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(
      String.valueOf(proposal.OpportunityId),
      response.oportunidadeId,
      'The model may copy the page line «Quote <Id>»'
    );
  }

  @IsTest
  static void shouldReadTheDeal_WhenTheIdComesAfterTheObjectName() {
    Opportunity deal = [
      SELECT Id
      FROM Opportunity
      WHERE Name = :LOBA_PR_TestDataPropostas.OPP_RURAL
    ];

    LOBA_PR_LerProposta.Response response = ask('Opportunity ' + deal.Id);

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(String.valueOf(deal.Id), response.oportunidadeId, 'Deal');
  }

  @IsTest
  static void shouldReadTheOpenDeal_WhenGivenAnAccountIdWithOne() {
    Account hotel = establishment('Hotel Página Única', null);
    Opportunity deal = openDeal('Teste Página Única', hotel.Id);

    LOBA_PR_LerProposta.Response response = ask(String.valueOf(hotel.Id));

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(String.valueOf(deal.Id), response.oportunidadeId, 'Deal');
  }

  @IsTest
  static void shouldListTheOpenDeals_WhenGivenAnEntityWithSeveral() {
    Account entity = LOBA_PR_TestDataFactory.newEntity('Grupo Página Teste');
    insert entity;
    openDeal(
      'Teste Página Lisboa',
      establishment('Hotel Página Lisboa', entity.Id).Id
    );
    openDeal(
      'Teste Página Porto',
      establishment('Hotel Página Porto', entity.Id).Id
    );

    LOBA_PR_LerProposta.Response response = ask(String.valueOf(entity.Id));

    Assert.isFalse(response.sucesso, 'Two deals: the rep picks one');
    Assert.areEqual(LOBA_PR_LerProposta.ERROR_SEVERAL, response.erro, 'Error');
    Assert.isTrue(
      response.candidatos.contains('Teste Página Lisboa') &&
      response.candidatos.contains('Teste Página Porto'),
      response.candidatos
    );
  }

  @IsTest
  static void shouldSayTheAccountHasNoOpenDeal_WhenGivenAnAccountIdWithNone() {
    Account hotel = establishment('Hotel Página Vazio', null);

    LOBA_PR_LerProposta.Response response = ask(String.valueOf(hotel.Id));

    Assert.isFalse(response.sucesso, 'Nothing to read');
    Assert.areEqual(
      LOBA_PR_LerProposta.ERROR_NO_OPEN_DEAL,
      response.erro,
      'No Id in the message'
    );
  }

  private static Account establishment(String name, Id parentId) {
    Account hotel = LOBA_PR_TestDataFactory.newEstablishment(
      name,
      'Empreendimento turistico',
      'Hotel rural'
    );
    hotel.LOBA_Regiao__c = 'Norte';
    hotel.ParentId = parentId;
    insert hotel;
    return hotel;
  }

  private static Opportunity openDeal(String name, Id accountId) {
    Opportunity deal = LOBA_PR_TestDataFactory.newOpportunity(
      name,
      accountId,
      LOBA_PR_TestDataFactory.RT_PROJECT,
      'Qualificação',
      Date.today().addDays(60)
    );
    insert deal;
    return deal;
  }

  private static LOBA_PR_LerProposta.Response ask(String term) {
    LOBA_PR_LerProposta.Request request = new LOBA_PR_LerProposta.Request();
    request.oportunidade = term;
    return LOBA_PR_LerProposta.ler(
      new List<LOBA_PR_LerProposta.Request>{ request }
    )[0];
  }
}
