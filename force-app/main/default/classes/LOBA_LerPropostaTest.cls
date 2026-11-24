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
      LOBA_EtapaProposta.NEEDS_TO_VALIDATE,
      response.etapaCodigo,
      'The neutral code the agent compares'
    );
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
    Assert.areEqual('', response.candidatos, 'No list waiting for a choice');
  }

  @IsTest
  static void shouldListEveryCapability_WhenNoneIsSwitchedOff() {
    LOBA_LerProposta.Response response = ask(LOBA_TestDataPropostas.OPP_RURAL);

    Assert.areEqual(LOBA_Capacidades.active(), response.capacidades);
    Assert.areEqual(10, response.capacidades.split(';').size());
    // One yes/no per capability that owns tools: the agent's script can only compare, not search a list.
    Assert.isTrue(response.usaNecessidades, 'Needs');
    Assert.isTrue(response.usaProdutos, 'Products');
    Assert.isTrue(response.usaPagamento, 'Payment plan');
    Assert.isTrue(response.usaAprovacao, 'Approval');
    Assert.isTrue(response.usaPdf, 'PDF');
    Assert.isTrue(response.usaResumoReunioes, 'Meetings summary');
    Assert.isTrue(response.usaFase, 'Stage follow-up');
  }

  @IsTest
  static void shouldLeaveOutTheSwitchedOffCapabilities_AndSaySubmittingIsNotPossible() {
    Opportunity deal = [
      SELECT Id
      FROM Opportunity
      WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
    ];
    Quote draft = new Quote(
      Name = 'Rascunho',
      OpportunityId = deal.Id,
      Pricebook2Id = Test.getStandardPricebookId(),
      Status = 'Draft'
    );
    insert draft;
    update new Opportunity(Id = deal.Id, SyncedQuoteId = draft.Id);
    LOBA_Config.setSwitch(LOBA_Capacidades.APPROVAL, false);
    LOBA_Config.setSwitch(LOBA_Capacidades.PDF, false);

    LOBA_LerProposta.Response response = ask(String.valueOf(deal.Id));

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.isFalse(response.capacidades.contains('Aprovacao'));
    Assert.isFalse(response.capacidades.contains('Pdf'));
    Assert.isTrue(response.capacidades.contains('Necessidades'));
    Assert.isFalse(
      response.usaAprovacao,
      'The script hides the approval tools'
    );
    Assert.isFalse(response.usaPdf, 'The script hides the PDF tool');
    Assert.isTrue(response.usaNecessidades, 'The others stay on');
    Assert.isTrue(response.usaFase, 'The others stay on');
    Assert.isFalse(response.podeSubmeter, 'No approval in this organisation');
    Assert.areEqual(
      LOBA_Capacidades.refusal(LOBA_Capacidades.APPROVAL),
      response.motivoSubmeter
    );
  }

  @IsTest
  static void shouldLabelTheDealsStage_ApartFromTheProposalStep() {
    // Fábio, 2026-10-29: «Em que fase está essa proposta?» got «etapa 4 · Proposta criada» while the deal was in
    // Levantamento técnico: the stage came unlabelled and only the step said «etapa».
    Opportunity deal = [
      SELECT StageName
      FROM Opportunity
      WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
    ];

    LOBA_LerProposta.Response response = ask(LOBA_TestDataPropostas.OPP_RURAL);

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
  static void shouldGiveTheCodeAndTheFormulasText_WhenTheDealHasASyncedQuote() {
    Opportunity deal = [
      SELECT Id
      FROM Opportunity
      WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
    ];
    Quote draft = new Quote(
      Name = 'Rascunho',
      OpportunityId = deal.Id,
      Pricebook2Id = Test.getStandardPricebookId(),
      Status = 'Draft'
    );
    insert draft;
    update new Opportunity(Id = deal.Id, SyncedQuoteId = draft.Id);

    LOBA_LerProposta.Response response = ask(String.valueOf(deal.Id));

    Assert.areEqual(
      LOBA_EtapaProposta.QUOTE_CREATED,
      response.etapaCodigo,
      'A synced Draft quote'
    );
    Assert.areEqual(
      [SELECT LOBA_Etapa_Proposta__c FROM Opportunity WHERE Id = :deal.Id]
      .LOBA_Etapa_Proposta__c,
      response.etapa,
      'Without configuration the text is the formula text'
    );
  }

  @IsTest
  static void shouldReadTheStepsTextFromConfiguration_AndKeepTheCode() {
    LOBA_Config.setText('Passo_Proposta_1', 'Passo A · Por validar');

    LOBA_LerProposta.Response response = ask(LOBA_TestDataPropostas.OPP_RURAL);

    Assert.areEqual('Passo A · Por validar', response.etapa, 'Configured text');
    Assert.areEqual('1', response.etapaCodigo, 'The code does not change');
    Assert.isTrue(
      response.contexto.contains('etapa da proposta Passo A · Por validar'),
      response.contexto
    );
  }

  @IsTest
  static void shouldNameTheQuoteStatus_InTheRepsWord() {
    // Fábio, 2026-10-29: the agent and the page must say the same. Since W1 (2026-11-21) both say the status word
    // of LOBA_QuoteStatus (pt-PT, the client's when configured), marked «estado»; the Salesforce label stays English.
    String denied = LOBA_QuoteStatus.rotulo('Denied');

    LOBA_LerProposta.Response response = ask(LOBA_TestDataPropostas.OPP_RURAL);

    Assert.isTrue(
      response.contexto.contains('· estado ' + denied + ' ·'),
      response.contexto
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

    LOBA_LerProposta.Response response = ask(String.valueOf(proposal.Id));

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

    LOBA_LerProposta.Response response = ask('Quote ' + proposal.Id);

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
      WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
    ];

    LOBA_LerProposta.Response response = ask('Opportunity ' + deal.Id);

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(String.valueOf(deal.Id), response.oportunidadeId, 'Deal');
  }

  @IsTest
  static void shouldReadTheOpenDeal_WhenGivenAnAccountIdWithOne() {
    Account hotel = establishment('Hotel Página Única', null);
    Opportunity deal = openDeal('Teste Página Única', hotel.Id);

    LOBA_LerProposta.Response response = ask(String.valueOf(hotel.Id));

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(String.valueOf(deal.Id), response.oportunidadeId, 'Deal');
  }

  @IsTest
  static void shouldListTheOpenDeals_WhenGivenAnEntityWithSeveral() {
    Account entity = LOBA_TestDataFactory.newEntity('Grupo Página Teste');
    insert entity;
    openDeal(
      'Teste Página Lisboa',
      establishment('Hotel Página Lisboa', entity.Id).Id
    );
    openDeal(
      'Teste Página Porto',
      establishment('Hotel Página Porto', entity.Id).Id
    );

    LOBA_LerProposta.Response response = ask(String.valueOf(entity.Id));

    Assert.isFalse(response.sucesso, 'Two deals: the rep picks one');
    Assert.areEqual(LOBA_LerProposta.ERROR_SEVERAL, response.erro, 'Error');
    Assert.isTrue(
      response.candidatos.contains('Teste Página Lisboa') &&
      response.candidatos.contains('Teste Página Porto'),
      response.candidatos
    );
  }

  @IsTest
  static void shouldSayTheAccountHasNoOpenDeal_WhenGivenAnAccountIdWithNone() {
    Account hotel = establishment('Hotel Página Vazio', null);

    LOBA_LerProposta.Response response = ask(String.valueOf(hotel.Id));

    Assert.isFalse(response.sucesso, 'Nothing to read');
    Assert.areEqual(
      LOBA_LerProposta.ERROR_NO_OPEN_DEAL,
      response.erro,
      'No Id in the message'
    );
  }

  private static Account establishment(String name, Id parentId) {
    Account hotel = LOBA_TestDataFactory.newEstablishment(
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
    Opportunity deal = LOBA_TestDataFactory.newOpportunity(
      name,
      accountId,
      LOBA_TestDataFactory.RT_PROJECT,
      'Qualificação',
      Date.today().addDays(60)
    );
    insert deal;
    return deal;
  }

  private static LOBA_LerProposta.Response ask(String term) {
    LOBA_LerProposta.Request request = new LOBA_LerProposta.Request();
    request.oportunidade = term;
    return LOBA_LerProposta.ler(
      new List<LOBA_LerProposta.Request>{ request }
    )[0];
  }
}
