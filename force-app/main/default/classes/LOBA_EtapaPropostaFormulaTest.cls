/**
 * LOBA_EtapaProposta against the real thing: at every step of a deal's path, the step LOBA Ler proposta returns
 * (the text and the neutral code, derived in Apex from the deal's facts) is the text the formula field
 * LOBA_Etapa_Proposta__c writes on the same record, with no configuration. One method per pair of steps keeps each
 * transaction within the SOQL limits.
 */
@IsTest
private class LOBA_EtapaPropostaFormulaTest {
  @TestSetup
  static void setup() {
    LOBA_TestDataPropostas.createRuralProject(
      LOBA_TestDataPropostas.createCatalogue()
    );
  }

  @IsTest
  static void shouldAgreeWithTheFormula_WhenNeedsAreNotValidatedAndWhenTheyAre() {
    Id dealId = dealId();

    assertStep(dealId, LOBA_EtapaProposta.NEEDS_TO_VALIDATE);

    update new Opportunity(
      Id = dealId,
      LOBA_Necessidades_Validadas__c = 'Cozinha elétrica.',
      LOBA_Necessidades_Validadas_Em__c = Datetime.now()
    );

    assertStep(dealId, LOBA_EtapaProposta.NEEDS_VALIDATED);
  }

  @IsTest
  static void shouldAgreeWithTheFormula_WhenTheDealHasLinesAndThenASyncedDraftQuote() {
    Id dealId = dealId();
    PricebookEntry oven = oven();
    insert new OpportunityLineItem(
      OpportunityId = dealId,
      PricebookEntryId = oven.Id,
      Quantity = 1,
      UnitPrice = oven.UnitPrice
    );

    assertStep(dealId, LOBA_EtapaProposta.PRODUCTS_ADDED);

    Quote draft = newQuote(dealId, 1);
    update new Opportunity(Id = dealId, SyncedQuoteId = draft.Id);

    assertStep(dealId, LOBA_EtapaProposta.QUOTE_CREATED);
  }

  @IsTest
  static void shouldAgreeWithTheFormula_WhenTheQuoteIsInApprovalAndThenApproved() {
    Id dealId = dealId();
    User rep = repWithManager();
    Quote big;
    System.runAs(rep) {
      big = newQuote(dealId, 3);
      update new Quote(Id = big.Id, LOBA_Validada__c = true);
      Approval.process(submitRequest(big.Id));
    }
    update new Opportunity(Id = dealId, SyncedQuoteId = big.Id);
    Assert.areEqual('In Review', status(big.Id), 'Sent to the manager');

    assertStep(dealId, LOBA_EtapaProposta.IN_APPROVAL);

    Approval.process(decision(big.Id));
    Assert.areEqual('Approved', status(big.Id), 'Approved by the manager');

    assertStep(dealId, LOBA_EtapaProposta.APPROVED);
  }

  @IsTest
  static void shouldAgreeWithTheFormula_WhenTheQuoteIsPresentedAndThenAccepted() {
    Id dealId = dealId();
    Quote small = syncedApprovedQuote(dealId);

    update new Quote(Id = small.Id, Status = 'Presented');
    assertStep(dealId, LOBA_EtapaProposta.PRESENTED);

    update new Quote(Id = small.Id, Status = 'Accepted');
    assertStep(dealId, LOBA_EtapaProposta.ACCEPTED);
  }

  @IsTest
  static void shouldAgreeWithTheFormula_WhenTheQuoteIsDenied() {
    Id dealId = dealId();
    Quote small = syncedApprovedQuote(dealId);
    update new Quote(Id = small.Id, Status = 'Presented');

    update new Quote(
      Id = small.Id,
      Status = 'Denied',
      LOBA_Motivo_Recusa__c = 'Preco',
      LOBA_Palavras_Cliente__c = 'Achou caro.'
    );

    assertStep(dealId, LOBA_EtapaProposta.REFUSED);
  }

  /** Both outputs of the action against the formula on the record, and the code the step should have. */
  private static void assertStep(Id dealId, String expectedCode) {
    LOBA_LerProposta.Request request = new LOBA_LerProposta.Request();
    request.oportunidade = String.valueOf(dealId);
    LOBA_LerProposta.Response response = LOBA_LerProposta.ler(
      new List<LOBA_LerProposta.Request>{ request }
    )[0];
    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(expectedCode, response.etapaCodigo, 'Code');
    String formula = [
      SELECT LOBA_Etapa_Proposta__c
      FROM Opportunity
      WHERE Id = :dealId
    ]
    .LOBA_Etapa_Proposta__c;
    Assert.areEqual(
      formula,
      response.etapa,
      'Step ' + expectedCode + ': Apex and the formula field must say the same'
    );
    Assert.areEqual(
      formula,
      LOBA_EtapaProposta.label(expectedCode),
      'Step ' + expectedCode + ': the label of the code is the formula\'s text'
    );
  }

  private static Id dealId() {
    return [
      SELECT Id
      FROM Opportunity
      WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
    ]
    .Id;
  }

  private static PricebookEntry oven() {
    return [
      SELECT Id, Product2Id, UnitPrice
      FROM PricebookEntry
      WHERE Product2.ProductCode = 'LOBA-CF-02'
    ];
  }

  private static Quote newQuote(Id dealId, Integer ovens) {
    Quote q = new Quote(
      Name = 'Teste etapa',
      OpportunityId = dealId,
      Pricebook2Id = Test.getStandardPricebookId(),
      Status = 'Draft'
    );
    insert q;
    PricebookEntry oven = oven();
    insert new QuoteLineItem(
      QuoteId = q.Id,
      PricebookEntryId = oven.Id,
      Product2Id = oven.Product2Id,
      Quantity = ovens,
      UnitPrice = oven.UnitPrice
    );
    return q;
  }

  /** A quote under the limits: validating it approves it (no manager involved), then it is the deal's synced quote. */
  private static Quote syncedApprovedQuote(Id dealId) {
    Quote small = newQuote(dealId, 1);
    update new Quote(Id = small.Id, LOBA_Validada__c = true);
    update new Opportunity(Id = dealId, SyncedQuoteId = small.Id);
    Assert.areEqual('Approved', status(small.Id), 'Ready to present');
    return small;
  }

  private static String status(Id quoteId) {
    return [SELECT Status FROM Quote WHERE Id = :quoteId].Status;
  }

  private static User repWithManager() {
    User rep = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    System.runAs(new User(Id = UserInfo.getUserId())) {
      update new User(Id = rep.Id, ManagerId = UserInfo.getUserId());
    }
    return rep;
  }

  private static Approval.ProcessSubmitRequest submitRequest(Id quoteId) {
    Approval.ProcessSubmitRequest request = new Approval.ProcessSubmitRequest();
    request.setObjectId(quoteId);
    request.setComments('Teste');
    return request;
  }

  private static Approval.ProcessWorkitemRequest decision(Id quoteId) {
    Approval.ProcessWorkitemRequest request = new Approval.ProcessWorkitemRequest();
    request.setWorkitemId(
      [
        SELECT Id
        FROM ProcessInstanceWorkitem
        WHERE ProcessInstance.TargetObjectId = :quoteId
      ]
      .Id
    );
    request.setAction('Approve');
    request.setComments('OK');
    return request;
  }
}
