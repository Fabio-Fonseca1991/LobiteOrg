/**
 * Tests for "LOBA Gerar PDF", as the Minimum Access rep with a manager: refused before validation, refused while the
 * manager's approval is missing, and one PDF in the quote's Quote PDFs when validated (and approved when needed).
 * Tests can't render a page, so the action uses a fixed blob in them.
 */
@IsTest
private class LOBA_GerarPdfTest {
  @TestSetup
  static void setup() {
    LOBA_TestDataPropostas.createRuralProject(
      LOBA_TestDataPropostas.createCatalogue()
    );
  }

  @IsTest
  static void shouldRefuse_WhenNotValidated() {
    User rep = rep();
    LOBA_GerarPdf.Response response;
    Quote small;

    System.runAs(rep) {
      small = newQuote(1);
      response = generate(small.Id);
    }

    Assert.isFalse(response.sucesso, 'Not validated');
    Assert.areEqual(LOBA_GerarPdf.ERROR_NOT_VALIDATED, response.erro, 'Why');
    Assert.areEqual(0, documents(small.Id), 'No PDF');
  }

  @IsTest
  static void shouldRefuse_WhenTheManagersApprovalIsMissing() {
    User rep = rep();
    LOBA_GerarPdf.Response response;
    Quote big;

    System.runAs(rep) {
      big = newQuote(3);
      validate(big.Id);
      response = generate(big.Id);
    }

    Assert.isFalse(response.sucesso, '3 ovens: above 40 000 €');
    Assert.areEqual(LOBA_GerarPdf.ERROR_NOT_APPROVED, response.erro, 'Why');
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
    LOBA_GerarPdf.Response response;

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
    LOBA_GerarPdf.Response response;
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
    LOBA_GerarPdf.Response response;
    Integer beforeTheJob;

    System.runAs(rep) {
      small = newQuote(1);
      validate(small.Id);
      LOBA_GerarPdf.Request request = new LOBA_GerarPdf.Request();
      request.proposta = small.Id;
      request.modo = 'fila';
      Test.startTest();
      response = LOBA_GerarPdf.gerar(
        new List<LOBA_GerarPdf.Request>{ request }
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
  static void shouldPointToTheTemplate_WhenItsIdIsWrongOrTheRenderFails() {
    Quote small = newQuote(1);
    validate(small.Id);
    LOBA_RegrasProposta.get().modeloPdf = '001000000000001';
    LOBA_GerarPdf.Response wrongId = generate(small.Id);
    LOBA_RegrasProposta.get().modeloPdf = '0EHbm00000RXYrN';
    LOBA_GerarPdf.renderFails = true;
    LOBA_GerarPdf.Response failed = generate(small.Id);

    Assert.areEqual(
      'O Id do modelo de PDF não é de um modelo de proposta (LOBA Regra Proposta · Padrão): fala com o administrador.',
      wrongId.erro,
      'Not a quote template Id'
    );
    Assert.areEqual(
      'Não foi possível gerar o PDF com o modelo da LOBA: fala com o administrador (o modelo pode ter sido apagado ou recriado).',
      failed.erro,
      'The render failed'
    );
    Assert.areEqual(0, documents(small.Id), 'Nothing saved');
  }

  @IsTest
  static void shouldSayWhatIsMissing_WhenNoTemplateOrNoQuote() {
    Quote small = newQuote(1);
    LOBA_RegrasProposta.get().modeloPdf = null;

    LOBA_GerarPdf.Response noTemplate = generate(small.Id);
    LOBA_GerarPdf.Response noQuote = generate('99999999');

    Assert.areEqual(LOBA_GerarPdf.ERROR_NO_TEMPLATE, noTemplate.erro, 'Why');
    Assert.isTrue(
      noQuote.erro.startsWith(LOBA_PropostaPesquisa.ERROR_NOT_FOUND),
      noQuote.erro
    );
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static User rep() {
    User u = LOBA_TestDataFactory.createUser(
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
      WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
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
    LOBA_ValidarProposta.Request request = new LOBA_ValidarProposta.Request();
    request.proposta = quoteId;
    LOBA_ValidarProposta.Response response = LOBA_ValidarProposta.validar(
      new List<LOBA_ValidarProposta.Request>{ request }
    )[0];
    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
  }

  private static void submit(Id quoteId) {
    LOBA_SubmeterAprovacao.Request request = new LOBA_SubmeterAprovacao.Request();
    request.proposta = quoteId;
    request.modo = 'submeter';
    LOBA_SubmeterAprovacao.Response response = LOBA_SubmeterAprovacao.submeter(
      new List<LOBA_SubmeterAprovacao.Request>{ request }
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

  private static LOBA_GerarPdf.Response generate(String quote) {
    LOBA_GerarPdf.Request request = new LOBA_GerarPdf.Request();
    request.proposta = quote;
    return LOBA_GerarPdf.gerar(new List<LOBA_GerarPdf.Request>{ request })[0];
  }

  private static Integer documents(Id quoteId) {
    return [SELECT COUNT() FROM QuoteDocument WHERE QuoteId = :quoteId];
  }
}
