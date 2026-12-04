/**
 * Tests of LOBA_PR_CriarProposta, the review («rever»), when it refuses: the reason, the candidates, no token. What the
 * review shows is tested in LOBA_PR_CriarPropostaPrevTest and the save in LOBA_PR_CriarPropostaGravarTest. Standard objects
 * only; the org's words come from LOBA_AC_Config overrides and the expected sentences from the Custom Labels.
 */
@IsTest
private class LOBA_PR_CriarPropostaTest {
  @TestSetup
  static void makeData() {
    LOBA_PR_CriarPropostaTestHelp.setup();
  }

  @IsTest
  static void shouldListCandidates_WhenTheDealsNameFitsSeveral() {
    Account client = [SELECT Id FROM Account LIMIT 1];
    LOBA_PR_TestData.createDeal(client.Id, 'Gemeo Um Criar');
    LOBA_PR_TestData.createDeal(client.Id, 'Gemeo Dois Criar');

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.review(
      'Gemeo',
      LOBA_PR_CriarPropostaTestHelp.LINES
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(System.Label.LOBA_PR_NegocioAlvo_Varios, response.erro);
    Assert.isTrue(response.candidatos.contains('Gemeo Um Criar'));
    Assert.isTrue(response.candidatos.contains('Gemeo Dois Criar'));
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldRefuse_WhenTheDealIsNotFound() {
    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.review(
      'Negocio que nao existe',
      LOBA_PR_CriarPropostaTestHelp.LINES
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_NegocioAlvo_NaoEncontrado,
        new List<String>{ 'Negocio que nao existe' }
      ),
      response.erro
    );
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldRefuse_WhenTheDealIsClosed() {
    Opportunity closed = LOBA_PR_CriarPropostaTestHelp.deal(
      LOBA_PR_CriarPropostaTestHelp.CLOSED_DEAL
    );

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.review(
      String.valueOf(closed.Id),
      LOBA_PR_CriarPropostaTestHelp.LINES
    );

    Assert.isFalse(response.sucesso);
    Assert.isTrue(
      response.erro.startsWith(
        System.Label.LOBA_PR_Geral_NegocioFechado.substringBefore('{0}')
      ),
      response.erro
    );
    Assert.isTrue(response.erro.contains(closed.Name), response.erro);
    Assert.areEqual('', response.pedido);
    Assert.areEqual('', response.etapaSugerida);
  }

  @IsTest
  static void shouldRefuseAndSuggestTheStage_WhenOnlyTheStageBlocks() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_STAGES,
      'Etapa Inventada;Outra Etapa'
    );
    Opportunity deal = LOBA_PR_CriarPropostaTestHelp.deal(
      LOBA_PR_CriarPropostaTestHelp.DEAL
    );

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.review(
      LOBA_PR_CriarPropostaTestHelp.DEAL,
      LOBA_PR_CriarPropostaTestHelp.LINES
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_NegocioAlvo.quoteReason(deal), response.erro);
    Assert.areEqual('Etapa Inventada', response.etapaSugerida);
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldLeaveTheSuggestionBlank_WhenTheDealTakesProposals() {
    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.review(
      LOBA_PR_CriarPropostaTestHelp.DEAL,
      LOBA_PR_CriarPropostaTestHelp.LINES
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.areEqual('', response.etapaSugerida);
  }

  @IsTest
  static void shouldRefuse_WhenTheDealHasNoPriceBook() {
    Opportunity deal = LOBA_PR_CriarPropostaTestHelp.deal(
      LOBA_PR_CriarPropostaTestHelp.DEAL
    );
    update new Opportunity(Id = deal.Id, Pricebook2Id = null);

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.review(
      LOBA_PR_CriarPropostaTestHelp.DEAL,
      LOBA_PR_CriarPropostaTestHelp.LINES
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_CriarProposta_SemPrecos,
        new List<String>{ deal.Name }
      ),
      response.erro
    );
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldRefuse_WhenAProposalIsWaitingForApproval() {
    Opportunity deal = LOBA_PR_CriarPropostaTestHelp.deal(
      LOBA_PR_CriarPropostaTestHelp.DEAL
    );
    Quote waiting = LOBA_PR_TestData.createQuote(deal.Id, 'Em aprovacao');
    waiting.Status = LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_IN_REVIEW);
    update waiting;
    String quoteNumber = [SELECT QuoteNumber FROM Quote WHERE Id = :waiting.Id]
    .QuoteNumber;

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.review(
      LOBA_PR_CriarPropostaTestHelp.DEAL,
      LOBA_PR_CriarPropostaTestHelp.LINES
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_CriarProposta_EmAprovacao,
        new List<String>{ deal.Name, quoteNumber }
      ),
      response.erro
    );
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldSayWhatIsNeeded_WhenNoLinesAreAsked() {
    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.review(
      LOBA_PR_CriarPropostaTestHelp.DEAL,
      '  '
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      System.Label.LOBA_PR_CriarProposta_SemLinhas,
      response.erro
    );
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldGiveNoToken_WhenALineIsNotResolved() {
    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.review(
      LOBA_PR_CriarPropostaTestHelp.DEAL,
      '1 Produto Criar A; 1 Produto Inexistente Zzz'
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      System.Label.LOBA_PR_CriarProposta_LinhasPorResolver,
      response.erro
    );
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_LinhasPedido_NaoEncontrado,
          new List<String>{ 'Produto Inexistente Zzz' }
        )
      ),
      response.resumo
    );
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldGiveNoToken_WhenSeveralProductsFitALine() {
    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.review(
      LOBA_PR_CriarPropostaTestHelp.DEAL,
      '2 Produto Criar'
    );

    Assert.isFalse(response.sucesso);
    Assert.isTrue(
      response.resumo.contains(LOBA_PR_CriarPropostaTestHelp.PRODUCT_A)
    );
    Assert.isTrue(
      response.resumo.contains(LOBA_PR_CriarPropostaTestHelp.PRODUCT_B)
    );
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldRefuse_WhenAConditionIsBad() {
    LOBA_PR_CriarProposta.Request request = LOBA_PR_CriarPropostaTestHelp.request(
      'rever',
      LOBA_PR_CriarPropostaTestHelp.DEAL,
      LOBA_PR_CriarPropostaTestHelp.LINES
    );
    request.condicoes = 'Campo Que Nao Existe: 1';

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.run(
      request
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      LOBA_PR_CamposEscrita.parse(
          'Quote',
          LOBA_AC_Config.QUOTE_CONDITION_FIELDS,
          request.condicoes,
          true
        )
        .errorText(),
      response.erro
    );
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldRefuse_WhenTheDiscountIsOutOfRange() {
    for (String bad : new List<String>{ '150', '-3', 'muito', '101 %' }) {
      LOBA_PR_CriarProposta.Request request = LOBA_PR_CriarPropostaTestHelp.request(
        'rever',
        LOBA_PR_CriarPropostaTestHelp.DEAL,
        LOBA_PR_CriarPropostaTestHelp.LINES
      );
      request.desconto = bad;

      LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.run(
        request
      );

      Assert.isFalse(response.sucesso, bad);
      Assert.areEqual(
        String.format(
          System.Label.LOBA_PR_CriarProposta_DescontoInvalido,
          new List<String>{ bad }
        ),
        response.erro,
        bad
      );
      Assert.areEqual('', response.pedido, bad);
    }
  }

  @IsTest
  static void shouldRefuse_WhenTheConfiguredDiscountFieldIsUnusable() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_DISCOUNT_FIELD,
      'Campo_Inexistente__c'
    );
    LOBA_PR_CriarProposta.Request request = LOBA_PR_CriarPropostaTestHelp.request(
      'rever',
      LOBA_PR_CriarPropostaTestHelp.DEAL,
      LOBA_PR_CriarPropostaTestHelp.LINES
    );
    request.desconto = '4';

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.run(
      request
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_CriarProposta_CampoDescontoInvalido,
        new List<String>{ 'Campo_Inexistente__c' }
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldRefuseTheSecondRequest_WhenTwoComeInOneCall() {
    List<LOBA_PR_CriarProposta.Response> responses = LOBA_PR_CriarProposta.criar(
      new List<LOBA_PR_CriarProposta.Request>{
        LOBA_PR_CriarPropostaTestHelp.request(
          'rever',
          LOBA_PR_CriarPropostaTestHelp.DEAL,
          LOBA_PR_CriarPropostaTestHelp.LINES
        ),
        LOBA_PR_CriarPropostaTestHelp.request(
          'rever',
          LOBA_PR_CriarPropostaTestHelp.DEAL,
          LOBA_PR_CriarPropostaTestHelp.LINES
        )
      }
    );

    Assert.areEqual(2, responses.size());
    Assert.isTrue(responses[0].sucesso, '' + responses[0].erro);
    Assert.isFalse(responses[1].sucesso);
    Assert.areEqual(System.Label.LOBA_PR_Geral_UmaDeCadaVez, responses[1].erro);
    Assert.isNull(responses[1].pedido);
  }

  @IsTest
  static void shouldRefuse_WhenTheModeIsUnknown() {
    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.run(
      LOBA_PR_CriarPropostaTestHelp.request(
        'talvez',
        LOBA_PR_CriarPropostaTestHelp.DEAL,
        LOBA_PR_CriarPropostaTestHelp.LINES
      )
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      System.Label.LOBA_PR_CriarProposta_ModoInvalido,
      response.erro
    );
  }
}
