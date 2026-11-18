/**
 * Tests for "LOBA Gerar PDF", as the Minimum Access rep with a manager: refused before validation, refused while the
 * manager's approval is missing, and one PDF in the quote's Quote PDFs when validated (and approved when needed).
 * Tests can't render a page, so the action uses a fixed blob in them.
 * Clone of LOBA_GerarPdfTest (Quotation Manager v28), 2026-11-18.
 */
@IsTest
private class LOBA_PR_GerarPdfTest {
  @TestSetup
  static void setup() {
    LOBA_PR_TestDataPropostas.createRuralProject(
      LOBA_PR_TestDataPropostas.createCatalogue()
    );
  }

  @IsTest
  static void shouldRefuse_WhenNotValidated() {
    User rep = rep();
    LOBA_PR_GerarPdf.Response response;
    Quote small;

    System.runAs(rep) {
      small = newQuote(1);
      response = generate(small.Id);
    }

    Assert.isFalse(response.sucesso, 'Not validated');
    Assert.areEqual(LOBA_PR_GerarPdf.ERROR_NOT_VALIDATED, response.erro, 'Why');
    Assert.areEqual(0, documents(small.Id), 'No PDF');
  }

  @IsTest
  static void shouldRefuse_WhenTheManagersApprovalIsMissing() {
    User rep = rep();
    LOBA_PR_GerarPdf.Response response;
    Quote big;

    System.runAs(rep) {
      big = newQuote(3);
      validate(big.Id);
      response = generate(big.Id);
    }

    Assert.isFalse(response.sucesso, '3 ovens: above 40 000 €');
    Assert.areEqual(LOBA_PR_GerarPdf.ERROR_NOT_APPROVED, response.erro, 'Why');
    Assert.areEqual(0, documents(big.Id), 'No PDF');
  }

  @IsTest
  static void shouldSaveOnePdf_WhenApprovedByTheManager() {
    User rep = rep();
    Quote big;
    System.runAs(rep) {
      big = newQuote(3);
      validate(big.Id);
      submit(big.Id);
    }
    approve(big.Id);
    LOBA_PR_GerarPdf.Response response;

    System.runAs(rep) {
      response = generate(big.QuoteNumber);
    }

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(1, documents(big.Id), 'One PDF in Quote PDFs');
    Assert.areEqual(
      [SELECT Id FROM QuoteDocument WHERE QuoteId = :big.Id].Id,
      response.documentoId,
      'Its Id'
    );
    Assert.isTrue(response.resumo.contains(big.QuoteNumber), response.resumo);
  }

  @IsTest
  static void shouldSaveThePdf_WhenValidatedAndNoApprovalNeeded() {
    User rep = rep();
    LOBA_PR_GerarPdf.Response response;
    Quote small;

    System.runAs(rep) {
      small = newQuote(1);
      validate(small.Id);
      response = generate(small.Id);
    }

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(1, documents(small.Id), 'One PDF');
  }

  @IsTest
  static void shouldQueueThePdf_WhenTheButtonAsks() {
    User rep = rep();
    Quote small;
    LOBA_PR_GerarPdf.Response response;
    Integer beforeTheJob;

    System.runAs(rep) {
      small = newQuote(1);
      validate(small.Id);
      LOBA_PR_GerarPdf.Request request = new LOBA_PR_GerarPdf.Request();
      request.proposta = small.Id;
      request.modo = 'fila';
      Test.startTest();
      response = LOBA_PR_GerarPdf.gerar(
        new List<LOBA_PR_GerarPdf.Request>{ request }
      )[0];
      beforeTheJob = documents(small.Id);
      Test.stopTest();
    }

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.isTrue(
      response.resumo.contains('aparece nos PDFs da proposta'),
      response.resumo
    );
    Assert.areEqual(0, beforeTheJob, 'Rendered by the job, not in the click');
    Assert.areEqual(1, documents(small.Id), 'Saved by the job');
  }

  @IsTest
  static void shouldSaveNothingAndLogWhy_WhenTheRenderFails() {
    Quote small = newQuote(1);
    validate(small.Id);
    LOBA_PR_GerarPdf.renderFailsFor.add(small.Id);

    LOBA_PR_GerarPdf.Response failed = generate(small.Id);

    Assert.areEqual(LOBA_PR_GerarPdf.ERROR_RENDER, failed.erro, 'Why');
    Assert.areEqual(0, documents(small.Id), 'Nothing saved');
    LOBA_Falha_Tecnica__c logged = failure(small.Id);
    Assert.areEqual('RenderException', logged.LOBA_Passo__c, 'The cause');
  }

  @IsTest
  static void shouldLogTheFailureAndSaveTheOthers_WhenOneQueuedPdfFails() {
    User rep = rep();
    Quote bad;
    Quote good;
    System.runAs(rep) {
      bad = newQuote(1);
      good = newQuote(1);
      validate(bad.Id);
      validate(good.Id);
      LOBA_PR_GerarPdf.renderFailsFor.add(bad.Id);
      Test.startTest();
      queue(new List<Id>{ bad.Id, good.Id });
      Test.stopTest();
    }

    Assert.areEqual(0, documents(bad.Id), 'No PDF for the failed one');
    Assert.areEqual(1, documents(good.Id), 'The other one still saved');
    Assert.areEqual(
      'RenderException',
      failure(bad.Id).LOBA_Passo__c,
      'The administrator sees why'
    );
  }

  @IsTest
  static void shouldLogTheFailure_WhenTheQuoteIsGoneBeforeTheJob() {
    Quote small = newQuote(1);
    delete small;

    Test.startTest();
    System.enqueueJob(new LOBA_PR_GerarPdf.EmFila(new List<Id>{ small.Id }));
    Test.stopTest();

    Assert.areEqual(
      'RenderException',
      failure(small.Id).LOBA_Passo__c,
      'No empty PDF: a logged failure'
    );
  }

  @IsTest
  static void shouldSayWhatIsMissing_WhenNoQuote() {
    LOBA_PR_GerarPdf.Response noQuote = generate('99999999');

    Assert.isTrue(
      noQuote.erro.startsWith(LOBA_PR_PropostaPesquisa.ERROR_NOT_FOUND),
      noQuote.erro
    );
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static User rep() {
    User u = LOBA_PR_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    System.runAs(new User(Id = UserInfo.getUserId())) {
      update new User(Id = u.Id, ManagerId = UserInfo.getUserId());
    }
    return u;
  }

  private static Quote newQuote(Integer ovens) {
    Opportunity deal = [
      SELECT Id
      FROM Opportunity
      WHERE Name = :LOBA_PR_TestDataPropostas.OPP_RURAL
    ];
    Quote q = new Quote(
      Name = 'Teste PDF',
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
    return [SELECT Id, QuoteNumber FROM Quote WHERE Id = :q.Id];
  }

  private static void validate(Id quoteId) {
    LOBA_PR_ValidarProposta.Request request = new LOBA_PR_ValidarProposta.Request();
    request.proposta = quoteId;
    LOBA_PR_ValidarProposta.Response response = LOBA_PR_ValidarProposta.validar(
      new List<LOBA_PR_ValidarProposta.Request>{ request }
    )[0];
    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
  }

  private static void submit(Id quoteId) {
    LOBA_PR_SubmeterAprovacao.Request request = new LOBA_PR_SubmeterAprovacao.Request();
    request.proposta = quoteId;
    request.modo = 'submeter';
    LOBA_PR_SubmeterAprovacao.Response response = LOBA_PR_SubmeterAprovacao.submeter(
      new List<LOBA_PR_SubmeterAprovacao.Request>{ request }
    )[0];
    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
  }

  private static void approve(Id quoteId) {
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
    Approval.process(request);
  }

  private static LOBA_PR_GerarPdf.Response generate(String quote) {
    LOBA_PR_GerarPdf.Request request = new LOBA_PR_GerarPdf.Request();
    request.proposta = quote;
    return LOBA_PR_GerarPdf.gerar(
      new List<LOBA_PR_GerarPdf.Request>{ request }
    )[0];
  }

  private static void queue(List<Id> quoteIds) {
    List<LOBA_PR_GerarPdf.Request> requests = new List<LOBA_PR_GerarPdf.Request>();
    for (Id quoteId : quoteIds) {
      LOBA_PR_GerarPdf.Request request = new LOBA_PR_GerarPdf.Request();
      request.proposta = quoteId;
      request.modo = 'fila';
      requests.add(request);
    }
    for (
      LOBA_PR_GerarPdf.Response response : LOBA_PR_GerarPdf.gerar(requests)
    ) {
      Assert.isTrue(response.sucesso, 'Queued: ' + response.erro);
    }
  }

  private static LOBA_Falha_Tecnica__c failure(Id quoteId) {
    List<LOBA_Falha_Tecnica__c> logged = [
      SELECT LOBA_Operacao__c, LOBA_Passo__c
      FROM LOBA_Falha_Tecnica__c
      WHERE LOBA_Registo_Id__c = :String.valueOf(quoteId)
      WITH SYSTEM_MODE
    ];
    Assert.areEqual(1, logged.size(), 'One failure logged for the quote');
    Assert.areEqual(
      LOBA_PR_FalhasTecnicas.PDF_PROPOSTA,
      logged[0].LOBA_Operacao__c,
      'Operation'
    );
    return logged[0];
  }

  private static Integer documents(Id quoteId) {
    return [SELECT COUNT() FROM QuoteDocument WHERE QuoteId = :quoteId];
  }
}
