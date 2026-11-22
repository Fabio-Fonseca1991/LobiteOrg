/**
 * The capability switches (LOBA_Capacidades) on the Quotation Manager's side: each action whose capability is off
 * refuses in one sentence before it reads or writes anything, and the three rules (discounts, gifts, conta corrente)
 * are neither computed nor shown. With no record every capability is on and nothing changes (the other tests).
 */
@IsTest
private class LOBA_CapacidadesAcoesTest {
  @TestSetup
  static void setup() {
    LOBA_TestDataPropostas.createRuralProject(
      LOBA_TestDataPropostas.createCatalogue()
    );
  }

  // ─── Actions ─────────────────────────────────────────────────────────

  @IsTest
  static void needsRefuseWhenOff() {
    LOBA_Config.setSwitch(LOBA_Capacidades.NEEDS, false);
    LOBA_GuardarNecessidades.Request request = new LOBA_GuardarNecessidades.Request();
    request.oportunidade = 'Qualquer';
    request.necessidades = '1. Forno · 1 · RFP';
    Integer queries = Limits.getQueries();
    Integer writes = Limits.getDmlStatements();

    List<LOBA_GuardarNecessidades.Response> responses = LOBA_GuardarNecessidades.guardar(
      new List<LOBA_GuardarNecessidades.Request>{ request, request }
    );

    // The agent sends one request at a time: the refusal answers it, the rest get the one-at-a-time rule.
    Assert.areEqual(2, responses.size());
    assertRefused(
      responses[0].sucesso,
      responses[0].erro,
      LOBA_Capacidades.NEEDS
    );
    Assert.areEqual(LOBA_UmaDeCadaVez.ERROR, responses[1].erro);
    Assert.areEqual(queries, Limits.getQueries(), 'Nothing read');
    Assert.areEqual(writes, Limits.getDmlStatements(), 'Nothing written');
  }

  @IsTest
  static void needsAreOnByDefault() {
    LOBA_GuardarNecessidades.Request request = new LOBA_GuardarNecessidades.Request();
    request.oportunidade = 'Oportunidade que não existe';
    request.necessidades = '1. Forno · 1 · RFP';

    LOBA_GuardarNecessidades.Response response = LOBA_GuardarNecessidades.guardar(
      new List<LOBA_GuardarNecessidades.Request>{ request }
    )[0];

    Assert.isTrue(
      response.erro.startsWith(LOBA_LerProposta.ERROR_NOT_FOUND),
      response.erro
    );
  }

  @IsTest
  static void productsRefuseInBothActionsWhenOff() {
    LOBA_Config.setSwitch(LOBA_Capacidades.PRODUCTS, false);
    LOBA_ProporProdutos.Request propose = new LOBA_ProporProdutos.Request();
    propose.oportunidade = 'Qualquer';
    LOBA_GravarProdutos.Request save = new LOBA_GravarProdutos.Request();
    save.oportunidade = 'Qualquer';
    save.linhasJson = '[]';
    Integer queries = Limits.getQueries();

    LOBA_ProporProdutos.Response proposed = LOBA_ProporProdutos.propor(
      new List<LOBA_ProporProdutos.Request>{ propose }
    )[0];
    List<LOBA_GravarProdutos.Response> saved = LOBA_GravarProdutos.gravar(
      new List<LOBA_GravarProdutos.Request>{ save, save }
    );

    assertRefused(proposed.sucesso, proposed.erro, LOBA_Capacidades.PRODUCTS);
    Assert.areEqual(2, saved.size());
    assertRefused(saved[0].sucesso, saved[0].erro, LOBA_Capacidades.PRODUCTS);
    Assert.areEqual(LOBA_UmaDeCadaVez.ERROR, saved[1].erro);
    Assert.areEqual(queries, Limits.getQueries(), 'Nothing read');
  }

  @IsTest
  static void productsAreOnByDefault() {
    LOBA_ProporProdutos.Request propose = new LOBA_ProporProdutos.Request();
    propose.oportunidade = 'Oportunidade que não existe';

    LOBA_ProporProdutos.Response proposed = LOBA_ProporProdutos.propor(
      new List<LOBA_ProporProdutos.Request>{ propose }
    )[0];

    Assert.isTrue(
      proposed.erro.startsWith(LOBA_LerProposta.ERROR_NOT_FOUND),
      proposed.erro
    );
  }

  @IsTest
  static void paymentRefusesWhenOff() {
    LOBA_Config.setSwitch(LOBA_Capacidades.PAYMENT, false);
    LOBA_DefinirPagamento.Request request = new LOBA_DefinirPagamento.Request();
    request.proposta = 'Qualquer';
    request.prazo = '60 dias';
    request.modo = 'rever';
    Integer queries = Limits.getQueries();

    List<LOBA_DefinirPagamento.Response> responses = LOBA_DefinirPagamento.definir(
      new List<LOBA_DefinirPagamento.Request>{ request, request }
    );

    Assert.areEqual(2, responses.size());
    for (LOBA_DefinirPagamento.Response response : responses) {
      assertRefused(response.sucesso, response.erro, LOBA_Capacidades.PAYMENT);
    }
    Assert.areEqual(queries, Limits.getQueries(), 'Nothing read');
  }

  @IsTest
  static void paymentIsOnByDefault() {
    LOBA_DefinirPagamento.Request request = new LOBA_DefinirPagamento.Request();
    request.proposta = 'Proposta que não existe';
    request.modo = 'rever';

    LOBA_DefinirPagamento.Response response = LOBA_DefinirPagamento.definir(
      new List<LOBA_DefinirPagamento.Request>{ request }
    )[0];

    Assert.isFalse(response.sucesso);
    Assert.isFalse(
      response.erro.startsWith('Esta organização não '),
      response.erro
    );
  }

  @IsTest
  static void approvalRefusesSubmittingAndTheManagersComment() {
    LOBA_Config.setSwitch(LOBA_Capacidades.APPROVAL, false);
    LOBA_SubmeterAprovacao.Request submit = new LOBA_SubmeterAprovacao.Request();
    submit.proposta = 'Qualquer';
    LOBA_SubmeterAprovacao.Request recall = new LOBA_SubmeterAprovacao.Request();
    recall.proposta = 'Qualquer';
    recall.modo = 'retirar';
    LOBA_ComentarioAprovacao.Request comment = new LOBA_ComentarioAprovacao.Request();
    comment.proposta = 'Qualquer';
    Integer queries = Limits.getQueries();

    List<LOBA_SubmeterAprovacao.Response> submitted = LOBA_SubmeterAprovacao.submeter(
      new List<LOBA_SubmeterAprovacao.Request>{ submit, recall }
    );
    LOBA_ComentarioAprovacao.Response commented = LOBA_ComentarioAprovacao.ler(
      new List<LOBA_ComentarioAprovacao.Request>{ comment }
    )[0];

    Assert.areEqual(2, submitted.size());
    for (LOBA_SubmeterAprovacao.Response response : submitted) {
      assertRefused(response.sucesso, response.erro, LOBA_Capacidades.APPROVAL);
    }
    assertRefused(commented.sucesso, commented.erro, LOBA_Capacidades.APPROVAL);
    Assert.areEqual(queries, Limits.getQueries(), 'Nothing read');
  }

  @IsTest
  static void approvalIsOnByDefault() {
    LOBA_SubmeterAprovacao.Request submit = new LOBA_SubmeterAprovacao.Request();
    submit.proposta = 'Proposta que não existe';
    LOBA_ComentarioAprovacao.Request comment = new LOBA_ComentarioAprovacao.Request();
    comment.proposta = 'Proposta que não existe';

    LOBA_SubmeterAprovacao.Response submitted = LOBA_SubmeterAprovacao.submeter(
      new List<LOBA_SubmeterAprovacao.Request>{ submit }
    )[0];
    LOBA_ComentarioAprovacao.Response commented = LOBA_ComentarioAprovacao.ler(
      new List<LOBA_ComentarioAprovacao.Request>{ comment }
    )[0];

    Assert.isFalse(
      submitted.erro.startsWith('Esta organização não '),
      submitted.erro
    );
    Assert.isFalse(
      commented.erro.startsWith('Esta organização não '),
      commented.erro
    );
  }

  @IsTest
  static void validatingABigQuoteSaysItCannotBeSubmittedWhenApprovalIsOff() {
    // 3 ovens are 53 400 €: above the limit, so with approval on the quote needs the manager and can be submitted.
    Quote quote = newQuote(3);
    LOBA_Config.setSwitch(LOBA_Capacidades.APPROVAL, false);
    LOBA_ValidarProposta.Request request = new LOBA_ValidarProposta.Request();
    request.proposta = quote.Id;

    LOBA_ValidarProposta.Response response = LOBA_ValidarProposta.validar(
      new List<LOBA_ValidarProposta.Request>{ request }
    )[0];

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.isFalse(response.podeSubmeter, 'No approval in this organisation');
    Assert.areEqual(
      LOBA_Capacidades.refusal(LOBA_Capacidades.APPROVAL),
      response.motivoSubmeter
    );
    Assert.areEqual(String.valueOf(quote.Id), response.propostaId);
  }

  @IsTest
  static void theGateSaysNoWhenApprovalIsOffAndTheUsualReasonWhenOn() {
    Quote draft = new Quote(Status = 'Draft');
    LOBA_ValidarProposta.Response enabled = new LOBA_ValidarProposta.Response();
    LOBA_ValidarProposta.gate(enabled, draft);
    LOBA_Config.setSwitch(LOBA_Capacidades.APPROVAL, false);
    LOBA_ValidarProposta.Response disabled = new LOBA_ValidarProposta.Response();
    LOBA_ValidarProposta.gate(disabled, draft);

    Assert.isFalse(enabled.podeSubmeter);
    Assert.areEqual(
      LOBA_SubmeterAprovacao.ERROR_NOT_VALIDATED,
      enabled.motivoSubmeter
    );
    Assert.isFalse(disabled.podeSubmeter);
    Assert.areEqual(
      LOBA_Capacidades.refusal(LOBA_Capacidades.APPROVAL),
      disabled.motivoSubmeter
    );
  }

  @IsTest
  static void aSwitchedOffCallWithNoRequestsStillAnswersWithNothing() {
    LOBA_Config.setSwitch(LOBA_Capacidades.NEEDS, false);
    LOBA_Config.setSwitch(LOBA_Capacidades.PRODUCTS, false);
    LOBA_Config.setSwitch(LOBA_Capacidades.MEETINGS, false);

    Assert.isTrue(
      LOBA_GuardarNecessidades.guardar(
          new List<LOBA_GuardarNecessidades.Request>()
        )
        .isEmpty()
    );
    Assert.isTrue(
      LOBA_ProporProdutos.propor(new List<LOBA_ProporProdutos.Request>())
        .isEmpty()
    );
    Assert.isTrue(
      LOBA_GravarProdutos.gravar(new List<LOBA_GravarProdutos.Request>())
        .isEmpty()
    );
    Assert.isTrue(
      LOBA_ResumirReunioes.resumir(new List<LOBA_ResumirReunioes.Request>())
        .isEmpty()
    );
  }

  @IsTest
  static void pdfRefusesEveryCallerAndEveryRequest() {
    LOBA_Config.setSwitch(LOBA_Capacidades.PDF, false);
    LOBA_GerarPdf.Request now = new LOBA_GerarPdf.Request();
    now.proposta = 'Qualquer';
    // The button's mode (queued), in bulk: more than one request.
    LOBA_GerarPdf.Request queued = new LOBA_GerarPdf.Request();
    queued.proposta = 'Outra';
    queued.modo = 'fila';
    Integer queries = Limits.getQueries();
    Integer writes = Limits.getDmlStatements();

    List<LOBA_GerarPdf.Response> responses = LOBA_GerarPdf.gerar(
      new List<LOBA_GerarPdf.Request>{ now, queued, queued }
    );

    Assert.areEqual(3, responses.size(), 'One answer per request');
    for (LOBA_GerarPdf.Response response : responses) {
      assertRefused(response.sucesso, response.erro, LOBA_Capacidades.PDF);
      Assert.isNull(response.documentoId);
    }
    Assert.areEqual(0, Limits.getQueueableJobs(), 'Nothing queued');
    Assert.areEqual(queries, Limits.getQueries(), 'Nothing read');
    Assert.areEqual(writes, Limits.getDmlStatements(), 'Nothing written');
  }

  @IsTest
  static void pdfIsOnByDefault() {
    LOBA_GerarPdf.Request request = new LOBA_GerarPdf.Request();
    request.proposta = 'Proposta que não existe';

    LOBA_GerarPdf.Response response = LOBA_GerarPdf.gerar(
      new List<LOBA_GerarPdf.Request>{ request }
    )[0];

    Assert.isFalse(response.sucesso);
    Assert.isFalse(
      response.erro.startsWith('Esta organização não '),
      response.erro
    );
  }

  @IsTest
  static void meetingsSummaryRefusesWhenOff() {
    LOBA_Config.setSwitch(LOBA_Capacidades.MEETINGS, false);
    LOBA_ResumirReunioes.Request request = new LOBA_ResumirReunioes.Request();
    request.oportunidade = 'Qualquer';
    request.resumo = 'Reunião de 3 de novembro: pediram forno.';
    Integer queries = Limits.getQueries();

    List<LOBA_ResumirReunioes.Response> responses = LOBA_ResumirReunioes.resumir(
      new List<LOBA_ResumirReunioes.Request>{ request, request }
    );

    Assert.areEqual(2, responses.size());
    assertRefused(
      responses[0].sucesso,
      responses[0].erro,
      LOBA_Capacidades.MEETINGS
    );
    Assert.areEqual(LOBA_UmaDeCadaVez.ERROR, responses[1].erro);
    Assert.areEqual(queries, Limits.getQueries(), 'Nothing read');
  }

  @IsTest
  static void meetingsSummaryIsOnByDefault() {
    LOBA_ResumirReunioes.Request request = new LOBA_ResumirReunioes.Request();
    request.oportunidade = 'Oportunidade que não existe';
    request.resumo = 'Reunião de 3 de novembro: pediram forno.';

    LOBA_ResumirReunioes.Response response = LOBA_ResumirReunioes.resumir(
      new List<LOBA_ResumirReunioes.Request>{ request }
    )[0];

    Assert.isTrue(
      response.erro.startsWith(LOBA_LerProposta.ERROR_NOT_FOUND),
      response.erro
    );
  }

  @IsTest
  static void stageFollowUpRefusesWhenOff() {
    LOBA_Config.setSwitch(LOBA_Capacidades.STAGE, false);
    LOBA_FaseOportunidade.Request propose = new LOBA_FaseOportunidade.Request();
    propose.oportunidade = 'Qualquer';
    LOBA_FaseOportunidade.Request move = new LOBA_FaseOportunidade.Request();
    move.oportunidade = 'Qualquer';
    move.modo = 'mudar';
    Integer queries = Limits.getQueries();

    List<LOBA_FaseOportunidade.Response> responses = LOBA_FaseOportunidade.fase(
      new List<LOBA_FaseOportunidade.Request>{ propose, move }
    );

    Assert.areEqual(2, responses.size());
    for (LOBA_FaseOportunidade.Response response : responses) {
      assertRefused(response.sucesso, response.erro, LOBA_Capacidades.STAGE);
      Assert.isNull(response.fase);
    }
    Assert.areEqual(queries, Limits.getQueries(), 'Nothing read');
  }

  @IsTest
  static void stageFollowUpIsOnByDefault() {
    LOBA_FaseOportunidade.Request request = new LOBA_FaseOportunidade.Request();
    request.oportunidade = 'Oportunidade que não existe';

    LOBA_FaseOportunidade.Response response = LOBA_FaseOportunidade.fase(
      new List<LOBA_FaseOportunidade.Request>{ request }
    )[0];

    Assert.isFalse(response.sucesso);
    Assert.isFalse(
      response.erro.startsWith('Esta organização não '),
      response.erro
    );
  }

  // ─── Ler proposta ────────────────────────────────────────────────────

  @IsTest
  static void theListOfCapabilitiesComesWithAFailedAnswerToo() {
    LOBA_Config.setSwitch(LOBA_Capacidades.PDF, false);
    LOBA_LerProposta.Request request = new LOBA_LerProposta.Request();
    request.oportunidade = 'Oportunidade que não existe';

    LOBA_LerProposta.Response failed = LOBA_LerProposta.ler(
      new List<LOBA_LerProposta.Request>{ request }
    )[0];

    Assert.isFalse(failed.sucesso);
    Assert.areEqual(
      'Necessidades;Produtos;Descontos;Ofertas;Plano_Pagamento;Conta_Corrente;Aprovacao;Resumo_Reunioes;Fase_Oportunidade',
      failed.capacidades
    );
  }

  @IsTest
  static void theListOfCapabilitiesIsFullByDefaultAndForTheOthersOfABulkCall() {
    LOBA_LerProposta.Request request = new LOBA_LerProposta.Request();
    request.oportunidade = 'Oportunidade que não existe';

    List<LOBA_LerProposta.Response> responses = LOBA_LerProposta.ler(
      new List<LOBA_LerProposta.Request>{ request, request }
    );

    Assert.areEqual(2, responses.size());
    for (LOBA_LerProposta.Response response : responses) {
      Assert.areEqual(LOBA_Capacidades.active(), response.capacidades);
      Assert.areEqual(10, response.capacidades.split(';').size());
    }
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  /** A Draft quote on the rural project with this many Premium ovens (17 800 € each at list price). */
  private static Quote newQuote(Integer ovens) {
    Quote q = new Quote(
      Name = 'Teste capacidades',
      OpportunityId = [
        SELECT Id
        FROM Opportunity
        WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
      ]
      .Id,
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
    return q;
  }

  private static void assertRefused(
    Boolean success,
    String error,
    String capability
  ) {
    Assert.isFalse(success, 'sucesso must be false');
    Assert.areEqual(
      LOBA_Capacidades.refusal(capability),
      error,
      'One sentence naming what the organisation does not use'
    );
    Assert.isTrue(error.startsWith('Esta organização não '), error);
  }
}
