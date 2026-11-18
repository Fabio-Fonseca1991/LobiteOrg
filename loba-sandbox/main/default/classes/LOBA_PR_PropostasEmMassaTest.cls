/**
 * Bulk safety of the Quotation Manager actions (Passo 7): the ones a button or a Flow can call (Validar, Submeter /
 * Retirar, Estado, Comentário da aprovação, Gerar PDF) take many quotes in one call within the limits; the agent-only
 * ones take one request and answer «uma de cada vez» to the others.
 * Clone of LOBA_PropostasEmMassaTest (Quotation Manager v28), 2026-11-18.
 */
@IsTest
private class LOBA_PR_PropostasEmMassaTest {
  private static final Integer MANY = 40;

  @TestSetup
  static void setup() {
    LOBA_PR_TestDataPropostas.createRuralProject(
      LOBA_PR_TestDataPropostas.createCatalogue()
    );
  }

  @IsTest
  static void shouldValidatePresentAndComment_WhenManyQuotesAtOnce() {
    List<Quote> quotes = newQuotes(1);

    Test.startTest();
    List<LOBA_PR_ValidarProposta.Response> validated = LOBA_PR_ValidarProposta.validar(
      validateRequests(quotes)
    );
    List<LOBA_PR_EstadoProposta.Response> presented = LOBA_PR_EstadoProposta.mudar(
      stateRequests(quotes, 'apresentada')
    );
    List<LOBA_PR_ComentarioAprovacao.Response> comments = LOBA_PR_ComentarioAprovacao.ler(
      commentRequests(quotes)
    );
    Test.stopTest();

    for (Integer i = 0; i < MANY; i++) {
      Assert.isTrue(validated[i].sucesso, 'Validated: ' + validated[i].erro);
      Assert.isTrue(presented[i].sucesso, 'Presented: ' + presented[i].erro);
      // Under the limits, with no approval history: the answer reads the quote (review fix F1, 2026-11-02).
      Assert.isTrue(
        comments[i].comentario.startsWith('Sem aprovação'),
        comments[i].comentario
      );
    }
    Assert.areEqual(
      MANY,
      [SELECT COUNT() FROM Quote WHERE Status = 'Presented' AND Id IN :quotes],
      'All presented'
    );
  }

  @IsTest
  static void shouldSaveThePdfs_WhenManyQuotesAtOnce() {
    List<Quote> quotes = newQuotes(1);
    LOBA_PR_ValidarProposta.validar(validateRequests(quotes));

    Test.startTest();
    List<LOBA_PR_GerarPdf.Response> pdfs = LOBA_PR_GerarPdf.gerar(
      pdfRequests(quotes)
    );
    Test.stopTest();

    for (LOBA_PR_GerarPdf.Response response : pdfs) {
      Assert.isTrue(response.sucesso, 'PDF: ' + response.erro);
    }
    Assert.areEqual(
      MANY,
      [SELECT COUNT() FROM QuoteDocument WHERE QuoteId IN :quotes],
      'One PDF each'
    );
  }

  @IsTest
  static void shouldSubmitAndRecall_WhenManyQuotesAtOnce() {
    User rep = LOBA_PR_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    System.runAs(new User(Id = UserInfo.getUserId())) {
      update new User(Id = rep.Id, ManagerId = UserInfo.getUserId());
    }
    List<LOBA_PR_SubmeterAprovacao.Response> submitted;
    List<LOBA_PR_SubmeterAprovacao.Response> recalled;
    List<Quote> quotes;

    System.runAs(rep) {
      quotes = newQuotes(3);
      LOBA_PR_ValidarProposta.validar(validateRequests(quotes));
      Test.startTest();
      submitted = LOBA_PR_SubmeterAprovacao.submeter(
        submitRequests(quotes, 'submeter')
      );
      recalled = LOBA_PR_SubmeterAprovacao.submeter(
        submitRequests(quotes, 'retirar')
      );
      Test.stopTest();
    }

    for (Integer i = 0; i < MANY; i++) {
      Assert.isTrue(submitted[i].sucesso, 'Submitted: ' + submitted[i].erro);
      Assert.isTrue(recalled[i].sucesso, 'Recalled: ' + recalled[i].erro);
    }
    Assert.areEqual(
      MANY,
      [SELECT COUNT() FROM Quote WHERE Status = 'Draft' AND Id IN :quotes],
      'Back to draft'
    );
  }

  @IsTest
  static void shouldTakeOneRequest_WhenAnAgentOnlyActionGetsSeveral() {
    LOBA_PR_LerProposta.Request first = new LOBA_PR_LerProposta.Request();
    first.oportunidade = LOBA_PR_TestDataPropostas.OPP_RURAL;
    LOBA_PR_LerProposta.Request second = new LOBA_PR_LerProposta.Request();
    second.oportunidade = LOBA_PR_TestDataPropostas.OPP_RURAL;

    List<LOBA_PR_LerProposta.Response> read = LOBA_PR_LerProposta.ler(
      new List<LOBA_PR_LerProposta.Request>{ first, second }
    );
    LOBA_PR_PrepararProposta.Request prepare = new LOBA_PR_PrepararProposta.Request();
    prepare.oportunidade = LOBA_PR_TestDataPropostas.OPP_RURAL;
    List<LOBA_PR_PrepararProposta.Response> prepared = LOBA_PR_PrepararProposta.preparar(
      new List<LOBA_PR_PrepararProposta.Request>{ prepare, prepare }
    );

    Assert.isTrue(read[0].sucesso, 'The first is read: ' + read[0].erro);
    Assert.areEqual(
      LOBA_PR_UmaDeCadaVez.ERROR,
      read[1].erro,
      'The second waits'
    );
    Assert.areEqual(LOBA_PR_UmaDeCadaVez.ERROR, prepared[1].erro, 'Same rule');
  }

  @IsTest
  static void shouldApplyTheRule_ToEveryAgentOnlyAction() {
    LOBA_PR_ProporProdutos.Request propose = new LOBA_PR_ProporProdutos.Request();
    LOBA_PR_GravarProdutos.Request save = new LOBA_PR_GravarProdutos.Request();
    LOBA_PR_GuardarNecessidades.Request needs = new LOBA_PR_GuardarNecessidades.Request();
    LOBA_PR_CriarProposta.Request create = new LOBA_PR_CriarProposta.Request();
    LOBA_PR_ResumirReunioes.Request summary = new LOBA_PR_ResumirReunioes.Request();

    List<String> second = new List<String>{
      LOBA_PR_ProporProdutos.propor(
          new List<LOBA_PR_ProporProdutos.Request>{ propose, propose }
        )[1]
        .erro,
      LOBA_PR_GravarProdutos.gravar(
          new List<LOBA_PR_GravarProdutos.Request>{ save, save }
        )[1]
        .erro,
      LOBA_PR_GuardarNecessidades.guardar(
          new List<LOBA_PR_GuardarNecessidades.Request>{ needs, needs }
        )[1]
        .erro,
      LOBA_PR_CriarProposta.criar(
          new List<LOBA_PR_CriarProposta.Request>{ create, create }
        )[1]
        .erro,
      LOBA_PR_ResumirReunioes.resumir(
          new List<LOBA_PR_ResumirReunioes.Request>{ summary, summary }
        )[1]
        .erro
    };

    for (String erro : second) {
      Assert.areEqual(LOBA_PR_UmaDeCadaVez.ERROR, erro, 'One at a time');
    }
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static List<Quote> newQuotes(Integer ovens) {
    Opportunity deal = [
      SELECT Id
      FROM Opportunity
      WHERE Name = :LOBA_PR_TestDataPropostas.OPP_RURAL
    ];
    List<Quote> quotes = new List<Quote>();
    for (Integer i = 0; i < MANY; i++) {
      quotes.add(
        new Quote(
          Name = 'Em massa ' + i,
          OpportunityId = deal.Id,
          Pricebook2Id = Test.getStandardPricebookId(),
          Status = 'Draft'
        )
      );
    }
    insert quotes;
    PricebookEntry oven = [
      SELECT Id, Product2Id, UnitPrice
      FROM PricebookEntry
      WHERE Product2.ProductCode = 'LOBA-CF-02'
    ];
    List<QuoteLineItem> lines = new List<QuoteLineItem>();
    for (Quote q : quotes) {
      lines.add(
        new QuoteLineItem(
          QuoteId = q.Id,
          PricebookEntryId = oven.Id,
          Product2Id = oven.Product2Id,
          Quantity = ovens,
          UnitPrice = oven.UnitPrice
        )
      );
    }
    insert lines;
    return quotes;
  }

  private static List<LOBA_PR_ValidarProposta.Request> validateRequests(
    List<Quote> quotes
  ) {
    List<LOBA_PR_ValidarProposta.Request> requests = new List<LOBA_PR_ValidarProposta.Request>();
    for (Quote q : quotes) {
      LOBA_PR_ValidarProposta.Request request = new LOBA_PR_ValidarProposta.Request();
      request.proposta = q.Id;
      requests.add(request);
    }
    return requests;
  }

  private static List<LOBA_PR_EstadoProposta.Request> stateRequests(
    List<Quote> quotes,
    String state
  ) {
    List<LOBA_PR_EstadoProposta.Request> requests = new List<LOBA_PR_EstadoProposta.Request>();
    for (Quote q : quotes) {
      LOBA_PR_EstadoProposta.Request request = new LOBA_PR_EstadoProposta.Request();
      request.proposta = q.Id;
      request.estado = state;
      requests.add(request);
    }
    return requests;
  }

  private static List<LOBA_PR_ComentarioAprovacao.Request> commentRequests(
    List<Quote> quotes
  ) {
    List<LOBA_PR_ComentarioAprovacao.Request> requests = new List<LOBA_PR_ComentarioAprovacao.Request>();
    for (Quote q : quotes) {
      LOBA_PR_ComentarioAprovacao.Request request = new LOBA_PR_ComentarioAprovacao.Request();
      request.proposta = q.Id;
      requests.add(request);
    }
    return requests;
  }

  private static List<LOBA_PR_GerarPdf.Request> pdfRequests(
    List<Quote> quotes
  ) {
    List<LOBA_PR_GerarPdf.Request> requests = new List<LOBA_PR_GerarPdf.Request>();
    for (Quote q : quotes) {
      LOBA_PR_GerarPdf.Request request = new LOBA_PR_GerarPdf.Request();
      request.proposta = q.Id;
      requests.add(request);
    }
    return requests;
  }

  private static List<LOBA_PR_SubmeterAprovacao.Request> submitRequests(
    List<Quote> quotes,
    String mode
  ) {
    List<LOBA_PR_SubmeterAprovacao.Request> requests = new List<LOBA_PR_SubmeterAprovacao.Request>();
    for (Quote q : quotes) {
      LOBA_PR_SubmeterAprovacao.Request request = new LOBA_PR_SubmeterAprovacao.Request();
      request.proposta = q.Id;
      request.modo = mode;
      requests.add(request);
    }
    return requests;
  }
}
