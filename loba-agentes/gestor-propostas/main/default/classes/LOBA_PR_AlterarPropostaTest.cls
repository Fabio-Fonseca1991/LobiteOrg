/**
 * Tests of LOBA_PR_AlterarProposta, the review («rever»), when it stops: a proposal that no longer changes, a closed deal,
 * nothing asked, the questions (a word that fits two lines or none, a new line not resolved), the values it cannot read, and
 * the calls that are not a review. What a good review shows is tested in LOBA_PR_AlterarPropostaPrevTest and the save in
 * LOBA_PR_AlterarPropostaGravarTest. Standard objects only; the org's words come from LOBA_AC_Config overrides and the
 * expected sentences from the Custom Labels.
 */
@IsTest
private class LOBA_PR_AlterarPropostaTest {
  @TestSetup
  static void makeData() {
    LOBA_PR_AlterarPropostaTestHelp.setup();
  }

  private static LOBA_PR_AlterarProposta.Response review(
    LOBA_PR_AlterarProposta.Request request
  ) {
    return LOBA_PR_AlterarPropostaTestHelp.run(request);
  }

  private static void assertNoToken(
    LOBA_PR_AlterarProposta.Response response,
    String expected
  ) {
    Assert.isFalse(response.sucesso, '' + response.resumo);
    Assert.areEqual(expected, response.erro);
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldWriteNothing_WhenReviewing() {
    Quote before = LOBA_PR_AlterarPropostaTestHelp.quote();
    Integer lines = [SELECT COUNT() FROM QuoteLineItem];

    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.reviewQuantities(
      LOBA_PR_AlterarPropostaTestHelp.NORTE + ': 5'
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.areEqual(lines, [SELECT COUNT() FROM QuoteLineItem]);
    Quote after = LOBA_PR_AlterarPropostaTestHelp.quote();
    Assert.areEqual(before.SystemModstamp, after.SystemModstamp);
    Assert.areEqual(before.TotalPrice, after.TotalPrice);
    Assert.areEqual(
      3,
      LOBA_PR_AlterarPropostaTestHelp.lines(after.Id)
        .get(LOBA_PR_AlterarPropostaTestHelp.NORTE)
        .Quantity
    );
  }

  @IsTest
  static void shouldGiveTheProposalAndTheDeal_WhenReviewing() {
    Quote quote = LOBA_PR_AlterarPropostaTestHelp.quote();

    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.reviewQuantities(
      LOBA_PR_AlterarPropostaTestHelp.NORTE + ': 5'
    );

    Assert.areEqual(String.valueOf(quote.Id), response.propostaId);
    Assert.areEqual(quote.QuoteNumber, response.propostaNumero);
    Assert.areEqual(
      String.valueOf(quote.OpportunityId),
      response.oportunidadeId
    );
    Assert.areEqual(
      LOBA_PR_AlterarPropostaTestHelp.DEAL,
      response.oportunidadeNome
    );
    Assert.areEqual(
      LOBA_AC_PicklistLabels.labelOf(Schema.Quote.Status, quote.Status),
      response.estado
    );
  }

  @IsTest
  static void shouldRefuse_WhenTheDealIsClosed() {
    Quote closed = LOBA_PR_AlterarPropostaTestHelp.quote(
      LOBA_PR_AlterarPropostaTestHelp.CLOSED_QUOTE_NAME
    );
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.proposta = String.valueOf(closed.Id);
    request.quantidades = LOBA_PR_AlterarPropostaTestHelp.NORTE + ': 5';
    Opportunity deal = [
      SELECT Name, StageName, IsClosed
      FROM Opportunity
      WHERE Id = :closed.OpportunityId
    ];

    assertNoToken(review(request), LOBA_PR_NegocioAlvo.closedReason(deal));
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Geral_NegocioFechado,
        new List<String>{
          deal.Name,
          LOBA_AC_PicklistLabels.labelOf(
            Schema.Opportunity.StageName,
            deal.StageName
          )
        }
      ),
      review(request).erro
    );
  }

  @IsTest
  static void shouldSayTheStatusAndThatANewProposalIsTheWay_WhenTheStatusNoLongerChanges() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_EDITABLE_STATUSES,
      'Presented'
    );
    Quote quote = LOBA_PR_AlterarPropostaTestHelp.quote();

    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.reviewQuantities(
      LOBA_PR_AlterarPropostaTestHelp.NORTE + ': 5'
    );

    assertNoToken(
      response,
      String.format(
        System.Label.LOBA_PR_AlterarProposta_NaoMuda,
        new List<String>{
          quote.QuoteNumber,
          LOBA_AC_PicklistLabels.labelOf(Schema.Quote.Status, quote.Status)
        }
      )
    );
  }

  @IsTest
  static void shouldAskWhatToChange_WhenNothingIsAsked() {
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.quantidades = '   ';

    assertNoToken(
      review(request),
      String.format(
        System.Label.LOBA_PR_AlterarProposta_NadaPedido,
        new List<String>{ LOBA_PR_AlterarPropostaTestHelp.quote().QuoteNumber }
      )
    );
  }

  @IsTest
  static void shouldGiveCandidates_WhenTheNameFitsSeveralDeals() {
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.proposta = 'Negocio Alterar';
    request.quantidades = LOBA_PR_AlterarPropostaTestHelp.NORTE + ': 5';

    LOBA_PR_AlterarProposta.Response response = review(request);

    Assert.isFalse(response.sucesso);
    Assert.areEqual('', response.pedido);
    Assert.areEqual(LOBA_PR_PropostaLeitura.ERROR_SEVERAL, response.erro);
    Assert.isTrue(
      response.candidatos.contains(LOBA_PR_AlterarPropostaTestHelp.DEAL),
      response.candidatos
    );
    Assert.isTrue(
      response.candidatos.contains(LOBA_PR_AlterarPropostaTestHelp.CLOSED_DEAL),
      response.candidatos
    );
  }

  @IsTest
  static void shouldFindTheProposal_WhenOnlyThePageRecordIsGiven() {
    Quote quote = LOBA_PR_AlterarPropostaTestHelp.quote();
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.proposta = null;
    request.registoAberto = String.valueOf(quote.OpportunityId);
    request.quantidades = LOBA_PR_AlterarPropostaTestHelp.NORTE + ': 5';

    LOBA_PR_AlterarProposta.Response response = review(request);

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.areEqual(String.valueOf(quote.Id), response.propostaId);
  }

  @IsTest
  static void shouldSayItIsNotFound_WhenTheProposalDoesNotExist() {
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.proposta = 'Zzz Nao Existe';
    request.quantidades = LOBA_PR_AlterarPropostaTestHelp.NORTE + ': 5';

    LOBA_PR_AlterarProposta.Response response = review(request);

    Assert.isFalse(response.sucesso);
    Assert.areEqual('', response.pedido);
    Assert.isTrue(
      response.erro.startsWith(LOBA_PR_PropostaLeitura.ERROR_NOT_FOUND),
      response.erro
    );
  }

  @IsTest
  static void shouldAskWhichLine_WhenAWordFitsTwoLines() {
    Quote quote = LOBA_PR_AlterarPropostaTestHelp.quote();

    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.reviewQuantities(
      'Alfa: 5'
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual('', response.pedido);
    Assert.isTrue(
      response.erro.startsWith(
        String.format(
            System.Label.LOBA_PR_AlterarProposta_LinhaVarias,
            new List<String>{ 'Alfa', '2', quote.QuoteNumber, '' }
          )
          .substringBefore(':')
      ),
      response.erro
    );
    Assert.isTrue(
      response.erro.contains(LOBA_PR_AlterarPropostaTestHelp.NORTE),
      response.erro
    );
    Assert.isTrue(
      response.erro.contains(LOBA_PR_AlterarPropostaTestHelp.SUL),
      response.erro
    );
  }

  @IsTest
  static void shouldAskAgain_WhenAWordFitsNoLine() {
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.tirar = 'Gama';

    assertNoToken(
      review(request),
      String.format(
        System.Label.LOBA_PR_AlterarProposta_LinhaNenhuma,
        new List<String>{
          LOBA_PR_AlterarPropostaTestHelp.quote().QuoteNumber,
          'Gama'
        }
      )
    );
  }

  @IsTest
  static void shouldGiveNoToken_WhenANewLineIsNotResolved() {
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.acrescentar = '1 Produto Inexistente Zzz';

    LOBA_PR_AlterarProposta.Response response = review(request);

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
  static void shouldRefuse_WhenEveryLineWouldLeave() {
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.tirar = 'Norte; Sul; Beta';

    assertNoToken(
      review(request),
      String.format(
        System.Label.LOBA_PR_AlterarProposta_TirarTudo,
        new List<String>{ LOBA_PR_AlterarPropostaTestHelp.quote().QuoteNumber }
      )
    );
  }

  @IsTest
  static void shouldAcceptRemovingEveryLine_WhenANewOneEnters() {
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.tirar = 'Norte; Sul; Beta';
    request.acrescentar = '1 Gama';

    LOBA_PR_AlterarProposta.Response response = review(request);

    Assert.isTrue(response.sucesso, '' + response.erro);
  }

  @IsTest
  static void shouldSayNothingChanges_WhenTheQuantityIsAlreadyThat() {
    assertNoToken(
      LOBA_PR_AlterarPropostaTestHelp.reviewQuantities(
        LOBA_PR_AlterarPropostaTestHelp.NORTE + ': 3'
      ),
      String.format(
        System.Label.LOBA_PR_AlterarProposta_JaEAssim,
        new List<String>{ LOBA_PR_AlterarPropostaTestHelp.quote().QuoteNumber }
      )
    );
  }

  @IsTest
  static void shouldRefuse_WhenAConditionIsBad() {
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.condicoes = 'Campo Que Nao Existe: 1';

    LOBA_PR_AlterarProposta.Response response = review(request);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      LOBA_PR_CamposEscrita.parse(
          'Quote',
          LOBA_AC_Config.QUOTE_CONDITION_FIELDS,
          request.condicoes,
          false
        )
        .errorText(),
      response.erro
    );
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldRefuse_WhenTheProposalDiscountIsOutOfRange() {
    for (String bad : new List<String>{ '150', '-3', 'muito', '101 %' }) {
      LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
        'rever'
      );
      request.desconto = bad;

      assertNoToken(
        review(request),
        String.format(
          System.Label.LOBA_PR_CriarProposta_DescontoInvalido,
          new List<String>{ bad }
        )
      );
    }
  }

  @IsTest
  static void shouldRefuse_WhenTheDiscountFieldIsNotUsable() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_DISCOUNT_FIELD,
      'Campo_Que_Nao_Existe__c'
    );
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.desconto = '5';

    assertNoToken(
      review(request),
      String.format(
        System.Label.LOBA_PR_CriarProposta_CampoDescontoInvalido,
        new List<String>{ 'Campo_Que_Nao_Existe__c' }
      )
    );
  }

  @IsTest
  static void shouldRefuse_WhenALineValueIsNotUnderstood() {
    assertNoToken(
      LOBA_PR_AlterarPropostaTestHelp.reviewQuantities('Norte: muitos'),
      String.format(
        System.Label.LOBA_PR_AlterarProposta_QuantidadeInvalida,
        new List<String>{ 'Norte: muitos' }
      )
    );
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.descontosLinhas = 'Norte: 150 %';
    assertNoToken(
      review(request),
      String.format(
        System.Label.LOBA_PR_AlterarProposta_DescontoLinhaInvalido,
        new List<String>{ 'Norte: 150 %' }
      )
    );
  }

  @IsTest
  static void shouldRefuse_WhenALineLeavesAndChanges() {
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.tirar = 'Beta';
    request.quantidades = 'Beta: 2';

    assertNoToken(
      review(request),
      String.format(
        System.Label.LOBA_PR_AlterarProposta_TiraEMuda,
        new List<String>{ LOBA_PR_AlterarPropostaTestHelp.BETA }
      )
    );
  }

  @IsTest
  static void shouldRefuseASecondRequest_WhenTwoComeInOneCall() {
    List<LOBA_PR_AlterarProposta.Response> responses = LOBA_PR_AlterarProposta.alterar(
      new List<LOBA_PR_AlterarProposta.Request>{
        LOBA_PR_AlterarPropostaTestHelp.request('rever'),
        LOBA_PR_AlterarPropostaTestHelp.request('rever')
      }
    );

    Assert.areEqual(2, responses.size());
    Assert.areEqual(System.Label.LOBA_PR_Geral_UmaDeCadaVez, responses[1].erro);
  }

  @IsTest
  static void shouldRefuse_WhenTheModeIsInvalid() {
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'apagar'
    );

    assertNoToken(
      review(request),
      System.Label.LOBA_PR_CriarProposta_ModoInvalido
    );
  }
}
