/**
 * Tests for the quote lifecycle (Passo 7): the Quote rules, LOBA_QuoteHandler (answer date, validity, validation and
 * approval cleared on any change, an Approved or Presented quote back to Draft), LOBA_ResumoPropostas (denied
 * summaries on the deal and the establishment) and the approval process LOBA_Aprovacao_Proposta (submit as the rep,
 * approve or reject as their manager).
 */
@IsTest
private class LOBA_QuoteLifecycleTest {
  @TestSetup
  static void setup() {
    LOBA_TestDataPropostas.createRuralProject(
      LOBA_TestDataPropostas.createCatalogue()
    );
  }

  @IsTest
  static void shouldClearValidation_WhenALineChangesOnAValidatedDraft() {
    Quote draft = newQuote('Draft', 1);
    validate(draft.Id);

    changeQuantity(draft.Id, 2);

    Assert.isFalse(read(draft.Id).LOBA_Validada__c, 'Validation cleared');
  }

  @IsTest
  static void shouldGoBackToDraft_WhenALineChangesOnAnApprovedQuote() {
    User rep = repWithManager();
    Quote approved;
    System.runAs(rep) {
      approved = newQuote('Draft', 3);
      validate(approved.Id);
      Approval.process(submitRequest(approved.Id));
    }
    Approval.process(decision(approved.Id, 'Approve'));
    Assert.areEqual('Approved', read(approved.Id).Status, 'Approved first');

    changeQuantity(approved.Id, 2);

    Quote after = read(approved.Id);
    Assert.areEqual('Draft', after.Status, 'Back to draft');
    Assert.isFalse(after.LOBA_Validada__c, 'Validation cleared');
    Assert.isFalse(after.LOBA_Aprovada__c, 'Approval cleared');
  }

  @IsTest
  static void shouldClearValidation_WhenALineIsAddedOrRemoved() {
    Quote draft = newQuote('Draft', 1);
    validate(draft.Id);

    QuoteLineItem added = addOven(draft.Id);
    Assert.isFalse(read(draft.Id).LOBA_Validada__c, 'Line added');
    validate(draft.Id);
    delete added;

    Assert.isFalse(read(draft.Id).LOBA_Validada__c, 'Line removed');
  }

  @IsTest
  static void shouldClearValidation_WhenALinesDiscountOrPriceChanges() {
    Quote draft = newQuote('Draft', 1);
    validate(draft.Id);
    QuoteLineItem line = [
      SELECT Id, UnitPrice
      FROM QuoteLineItem
      WHERE QuoteId = :draft.Id
      LIMIT 1
    ];

    update new QuoteLineItem(Id = line.Id, Discount = 5);
    Assert.isFalse(read(draft.Id).LOBA_Validada__c, 'Discount changed');
    validate(draft.Id);
    update new QuoteLineItem(Id = line.Id, UnitPrice = line.UnitPrice - 100);

    Assert.isFalse(read(draft.Id).LOBA_Validada__c, 'Price changed');
  }

  @IsTest
  static void shouldGoBackToDraft_WhenTheQuotesDiscountChangesAfterApproval() {
    User rep = repWithManager();
    Quote approved;
    System.runAs(rep) {
      approved = newQuote('Draft', 3);
      validate(approved.Id);
      Approval.process(submitRequest(approved.Id));
    }
    Approval.process(decision(approved.Id, 'Approve'));

    update new Quote(Id = approved.Id, LOBA_Desconto_Comercial__c = 8);

    Quote after = read(approved.Id);
    Assert.areEqual('Draft', after.Status, 'Back to draft');
    Assert.isFalse(after.LOBA_Validada__c, 'Validation cleared');
    Assert.isFalse(after.LOBA_Aprovada__c, 'Approval cleared');
  }

  @IsTest
  static void shouldStampWhoValidated_AndKeepTheControlFieldsReadOnlyForTheRep() {
    User rep = repWithManager();
    Quote draft;
    Map<String, Boolean> editable = new Map<String, Boolean>();
    System.runAs(rep) {
      draft = newQuote('Draft', 1);
      Database.update(
        new Quote(Id = draft.Id, LOBA_Validada__c = true),
        AccessLevel.USER_MODE
      );
      Map<String, Schema.SObjectField> fields = Schema.SObjectType.Quote.fields.getMap();
      for (
        String name : new List<String>{
          'LOBA_Validada__c',
          'LOBA_Validada_Por__c',
          'LOBA_Validada_Em__c',
          'LOBA_Substituida__c'
        }
      ) {
        editable.put(name, fields.get(name).getDescribe().isUpdateable());
      }
    }

    Quote after = [
      SELECT LOBA_Validada_Por__c, LOBA_Validada_Em__c
      FROM Quote
      WHERE Id = :draft.Id
    ];
    Assert.areEqual(rep.Id, after.LOBA_Validada_Por__c, 'Stamped: who');
    Assert.isNotNull(after.LOBA_Validada_Em__c, 'Stamped: when');
    Assert.isTrue(editable.get('LOBA_Validada__c'), 'The rep validates');
    Assert.isFalse(editable.get('LOBA_Validada_Por__c'), 'Who: read-only');
    Assert.isFalse(editable.get('LOBA_Validada_Em__c'), 'When: read-only');
    Assert.isFalse(editable.get('LOBA_Substituida__c'), 'Replaced: read-only');
  }

  @IsTest
  static void shouldGoBackToDraft_WhenALineChangesOnAPresentedQuote() {
    // Fábio, 2026-11-02 (D3 of the end-to-end review): a presented quote changed by hand kept its validation and its
    // approval, so it could end Accepted with a price nobody checked. Now it goes back to Draft, as an Approved one.
    User rep = repWithManager();
    Quote presented;
    System.runAs(rep) {
      presented = newQuote('Draft', 3);
      validate(presented.Id);
      Approval.process(submitRequest(presented.Id));
    }
    Approval.process(decision(presented.Id, 'Approve'));
    update new Quote(Id = presented.Id, Status = 'Presented');

    changeQuantity(presented.Id, 2);

    Quote after = read(presented.Id);
    Assert.areEqual('Draft', after.Status, 'Back to draft');
    Assert.isFalse(after.LOBA_Validada__c, 'Validate again');
    Assert.isFalse(after.LOBA_Aprovada__c, 'Approve again');
    Assert.isNull(after.LOBA_Aprovada_Em__c, 'No approval date');
  }

  @IsTest
  static void shouldGoBackToDraft_WhenALineIsAddedToAPresentedQuote() {
    Quote presented = newQuote('Presented', 1);

    addOven(presented.Id);

    Quote after = read(presented.Id);
    Assert.areEqual('Draft', after.Status, 'Back to draft');
    Assert.isFalse(after.LOBA_Validada__c, 'Validate again');
  }

  @IsTest
  static void shouldGoBackToDraft_WhenThePresentedQuotesDiscountChanges() {
    Quote presented = newQuote('Presented', 1);

    update new Quote(Id = presented.Id, LOBA_Desconto_Comercial__c = 3);

    Quote after = read(presented.Id);
    Assert.areEqual('Draft', after.Status, 'Back to draft');
    Assert.isFalse(after.LOBA_Validada__c, 'Validate again');
  }

  @IsTest
  static void shouldRefuseTheAnswer_WhenTheDiscountChangesInTheSameSave() {
    Quote presented = newQuote('Presented', 1);
    String error;

    try {
      update new Quote(
        Id = presented.Id,
        Status = 'Accepted',
        LOBA_Desconto_Comercial__c = 3
      );
    } catch (DmlException e) {
      error = e.getDmlMessage(0);
    }

    Assert.areEqual(
      'Valida a proposta e, acima dos limites, pede aprovação antes de a apresentar.',
      error,
      'Never accepted with a discount nobody checked'
    );
    Assert.areEqual('Presented', read(presented.Id).Status, 'Nothing saved');
  }

  @IsTest
  static void shouldClearValidation_WhenAPresentedQuoteIsSetBackToDraftByHand() {
    Quote presented = newQuote('Presented', 1);

    update new Quote(Id = presented.Id, Status = 'Draft');

    Quote after = read(presented.Id);
    Assert.areEqual('Draft', after.Status, 'Draft, as asked');
    Assert.isFalse(after.LOBA_Validada__c, 'Validate again to present it');
  }

  @IsTest
  static void shouldKeepAPresentedQuote_WhenALineIsSavedWithoutAChange() {
    // The platform saves lines on its own (quote sync): a save with the same content is not a change.
    Quote presented = newQuote('Presented', 1);
    QuoteLineItem line = [
      SELECT Id, Quantity
      FROM QuoteLineItem
      WHERE QuoteId = :presented.Id
      LIMIT 1
    ];

    update line;

    Quote after = read(presented.Id);
    Assert.areEqual('Presented', after.Status, 'Still presented');
    Assert.isTrue(after.LOBA_Validada__c, 'Still validated');
  }

  @IsTest
  static void shouldKeepValidation_WhenTheLoaderInsertsAPresentedQuoteWithLines() {
    Quote loaded = new Quote(
      Name = 'Histórico apresentado',
      OpportunityId = [
        SELECT Id
        FROM Opportunity
        WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
      ]
      .Id,
      Pricebook2Id = Test.getStandardPricebookId(),
      Status = 'Presented',
      LOBA_Validada__c = true
    );
    LOBA_TestDataFactory.insertHistoricalQuotes(new List<Quote>{ loaded });
    System.runAs(LOBA_TestDataFactory.historicalLoader()) {
      addOven(loaded.Id);
    }

    Quote after = read(loaded.Id);
    Assert.areEqual('Presented', after.Status, 'The loader adds its own lines');
    Assert.isTrue(after.LOBA_Validada__c, 'Loader quote untouched');
  }

  @IsTest
  static void shouldApprove_WhenTheRepValidatesAQuoteThatNeedsNoApproval() {
    // Fábio, 2026-10-30: a validated quote left in Draft looked unfinished on the path; under the limits validating
    // is the whole check, so the quote is ready: Approved, without the manager's mark.
    Quote small = newQuote('Draft', 1);

    validate(small.Id);

    Quote after = read(small.Id);
    Assert.areEqual('Approved', after.Status, 'Ready to present');
    Assert.isTrue(after.LOBA_Validada__c, 'Validated');
    Assert.isFalse(after.LOBA_Aprovada__c, 'No manager approved it');
  }

  @IsTest
  static void shouldClearValidation_WhenAnApprovedQuoteIsSetBackToDraftByHand() {
    // Fábio, 2026-10-30: «Mark as Current Status» on Draft left a validated Draft, which validating now never leaves.
    Quote small = newQuote('Draft', 1);
    validate(small.Id);

    update new Quote(Id = small.Id, Status = 'Draft');

    Quote after = read(small.Id);
    Assert.areEqual('Draft', after.Status, 'Back to draft');
    Assert.isFalse(after.LOBA_Validada__c, 'Validate again to approve it');
    validate(small.Id);
    Assert.areEqual('Approved', read(small.Id).Status, 'Approved again');
  }

  @IsTest
  static void shouldStayInDraft_WhenTheValidatedQuoteNeedsApproval() {
    Quote big = newQuote('Draft', 3);

    validate(big.Id);

    Assert.areEqual('Draft', read(big.Id).Status, 'Waits for the submission');
  }

  @IsTest
  static void shouldBlock_WhenInReviewOrApprovedIsSetByHand() {
    Quote draft = newQuote('Draft', 3);
    validate(draft.Id);
    Quote small = newQuote('Draft', 1);

    String error = statusError(draft.Id, 'In Review');

    Assert.areEqual(
      'A aprovação é pedida pelo Quotation Manager ou pelo botão Validar proposta.',
      error,
      'Blocked'
    );
    Assert.areEqual(
      'A aprovação é pedida pelo Quotation Manager ou pelo botão Validar proposta.',
      statusError(draft.Id, 'Approved'),
      'Blocked'
    );
    Assert.areEqual(
      'A aprovação é pedida pelo Quotation Manager ou pelo botão Validar proposta.',
      statusError(small.Id, 'Approved'),
      'Not validated: blocked even under the limits'
    );
  }

  @IsTest
  static void shouldBlockPresenting_WhenNotValidatedOrNotApproved() {
    Quote small = newQuote('Draft', 1);
    Quote big = newQuote('Draft', 3);
    validate(big.Id);
    String message = 'Valida a proposta e, acima dos limites, pede aprovação antes de a apresentar.';

    Assert.areEqual(
      message,
      statusError(small.Id, 'Presented'),
      'Not validated'
    );
    Assert.areEqual(
      message,
      statusError(big.Id, 'Presented'),
      'Above 40 000 € and not approved'
    );
  }

  @IsTest
  static void shouldPresentWithValidity_WhenValidatedAndNoApprovalNeeded() {
    Quote small = newQuote('Draft', 1);
    validate(small.Id);

    update new Quote(Id = small.Id, Status = 'Presented');

    Assert.areEqual(
      Date.today().addDays(30),
      read(small.Id).ExpirationDate,
      'Valid 30 days from today'
    );
  }

  @IsTest
  static void shouldBlockAnswers_WhenNotPresentedOrDeniedWithoutTheClientsWords() {
    Quote draft = newQuote('Draft', 1);
    validate(draft.Id);
    Quote presented = newQuoteValidated('Presented', 1);

    Assert.areEqual(
      'Só uma proposta apresentada pode ser aceite ou recusada.',
      statusError(draft.Id, 'Accepted'),
      'From draft'
    );
    Assert.areEqual(
      'Indica o motivo da recusa e as palavras do cliente.',
      statusError(presented.Id, 'Denied'),
      'No reason'
    );
  }

  @IsTest
  static void shouldFillTheAnswerDateAndTheSummaries_WhenDenied() {
    Quote presented = newQuoteValidated('Presented', 1);

    update new Quote(
      Id = presented.Id,
      Status = 'Denied',
      LOBA_Motivo_Recusa__c = 'Preco',
      LOBA_Palavras_Cliente__c = 'Achou caro.'
    );

    Quote after = read(presented.Id);
    Assert.areEqual(Date.today(), after.LOBA_Data_Resposta__c, 'Answer date');
    Opportunity deal = [
      SELECT LOBA_Resumo_Recusas__c, LOBA_Propostas_Recusadas__c
      FROM Opportunity
      WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
    ];
    Assert.areEqual(1, deal.LOBA_Propostas_Recusadas__c, 'Roll-up');
    Assert.isTrue(
      deal.LOBA_Resumo_Recusas__c.contains(' · Preço · «Achou caro.»'),
      deal.LOBA_Resumo_Recusas__c
    );
    Account site = [
      SELECT
        LOBA_Propostas_Recusadas__c,
        LOBA_Valor_Recusado__c,
        LOBA_Resumo_Recusas__c
      FROM Account
      WHERE Name = :LOBA_TestDataPropostas.ACCOUNT_RURAL
    ];
    Assert.areEqual(
      4,
      site.LOBA_Propostas_Recusadas__c,
      'The three of the setup and this one'
    );
    Assert.areEqual(
      4,
      site.LOBA_Resumo_Recusas__c.split('\n').size(),
      site.LOBA_Resumo_Recusas__c
    );
    Assert.isTrue(
      site.LOBA_Resumo_Recusas__c.startsWith('nº ' + after.QuoteNumber),
      'Newest first: ' + site.LOBA_Resumo_Recusas__c
    );
  }

  @IsTest
  static void shouldRouteToTheManagerAndApprove_WhenTheRepSubmits() {
    User rep = repWithManager();
    Quote big;
    System.runAs(rep) {
      big = newQuote('Draft', 3);
      validate(big.Id);
      Approval.ProcessResult submitted = Approval.process(
        submitRequest(big.Id)
      );
      Assert.isTrue(submitted.isSuccess(), 'Submitted');
    }
    Assert.areEqual('In Review', read(big.Id).Status, 'In Review');

    Approval.process(decision(big.Id, 'Approve'));

    Quote after = read(big.Id);
    Assert.areEqual('Approved', after.Status, 'Approved');
    Assert.isTrue(after.LOBA_Aprovada__c, 'Marked approved');
    Assert.isNotNull(after.LOBA_Aprovada_Em__c, 'When');
  }

  @IsTest
  static void shouldGoBackToDraftWithoutValidation_WhenTheManagerRejects() {
    User rep = repWithManager();
    Quote big;
    System.runAs(rep) {
      big = newQuote('Draft', 3);
      validate(big.Id);
      Approval.process(submitRequest(big.Id));
    }

    Approval.process(decision(big.Id, 'Reject'));

    Quote after = read(big.Id);
    Assert.areEqual('Draft', after.Status, 'Back to the rep');
    Assert.isFalse(after.LOBA_Validada__c, 'Validate again after changing it');
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static Quote newQuote(String status, Integer ovens) {
    Opportunity deal = [
      SELECT Id
      FROM Opportunity
      WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
    ];
    Quote q = new Quote(
      Name = 'Teste ciclo',
      OpportunityId = deal.Id,
      Pricebook2Id = Test.getStandardPricebookId(),
      Status = 'Draft'
    );
    insert q;
    PricebookEntry oven = [
      SELECT Id, Product2Id, UnitPrice
      FROM PricebookEntry
      WHERE Product2.ProductCode = 'LOBA-CF-02'
    ];
    insert new QuoteLineItem(
      QuoteId = q.Id,
      PricebookEntryId = oven.Id,
      Product2Id = oven.Product2Id,
      Quantity = ovens,
      UnitPrice = oven.UnitPrice
    );
    if (status != 'Draft') {
      validate(q.Id);
      update new Quote(Id = q.Id, Status = status);
      q.Status = status;
    }
    return q;
  }

  private static Quote newQuoteValidated(String status, Integer ovens) {
    Quote q = newQuote('Draft', ovens);
    validate(q.Id);
    if (status != 'Draft') {
      update new Quote(Id = q.Id, Status = status);
      q.Status = status;
    }
    return q;
  }

  private static void validate(Id quoteId) {
    update new Quote(Id = quoteId, LOBA_Validada__c = true);
  }

  private static QuoteLineItem addOven(Id quoteId) {
    PricebookEntry oven = [
      SELECT Id, Product2Id, UnitPrice
      FROM PricebookEntry
      WHERE Product2.ProductCode = 'LOBA-CF-02'
    ];
    QuoteLineItem line = new QuoteLineItem(
      QuoteId = quoteId,
      PricebookEntryId = oven.Id,
      Product2Id = oven.Product2Id,
      Quantity = 1,
      UnitPrice = oven.UnitPrice
    );
    Database.insert(line, AccessLevel.SYSTEM_MODE);
    return line;
  }

  private static void changeQuantity(Id quoteId, Integer quantity) {
    QuoteLineItem line = [
      SELECT Id
      FROM QuoteLineItem
      WHERE QuoteId = :quoteId
      LIMIT 1
    ];
    line.Quantity = quantity;
    update line;
  }

  private static String statusError(Id quoteId, String status) {
    try {
      update new Quote(Id = quoteId, Status = status);
      return null;
    } catch (DmlException e) {
      return e.getDmlMessage(0);
    }
  }

  private static Quote read(Id quoteId) {
    return [
      SELECT
        Status,
        QuoteNumber,
        ExpirationDate,
        LOBA_Validada__c,
        LOBA_Aprovada__c,
        LOBA_Aprovada_Em__c,
        LOBA_Data_Resposta__c
      FROM Quote
      WHERE Id = :quoteId
    ];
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

  private static Approval.ProcessWorkitemRequest decision(
    Id quoteId,
    String action
  ) {
    Approval.ProcessWorkitemRequest request = new Approval.ProcessWorkitemRequest();
    request.setWorkitemId(
      [
        SELECT Id
        FROM ProcessInstanceWorkitem
        WHERE ProcessInstance.TargetObjectId = :quoteId
      ]
      .Id
    );
    request.setAction(action);
    request.setComments(action == 'Reject' ? 'Desconto alto demais.' : 'OK');
    return request;
  }
}
