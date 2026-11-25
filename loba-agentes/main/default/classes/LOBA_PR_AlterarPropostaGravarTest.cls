/**
 * Tests of LOBA_PR_AlterarProposta, the save («gravar»): it reads only the token, re-checks the proposal and its deal,
 * changes the proposal as the user and leaves nothing written when anything fails. The review is tested in
 * LOBA_PR_AlterarPropostaTest and LOBA_PR_AlterarPropostaPrevTest. Quote.Tax stands in for a client's proposal-level
 * discount field in an empty org.
 */
@IsTest
private class LOBA_PR_AlterarPropostaGravarTest {
  private static final String NORTE = LOBA_PR_AlterarPropostaTestHelp.NORTE;
  private static final String SUL = LOBA_PR_AlterarPropostaTestHelp.SUL;
  private static final String BETA = LOBA_PR_AlterarPropostaTestHelp.BETA;
  private static final String GAMA = LOBA_PR_AlterarPropostaTestHelp.GAMA;

  @TestSetup
  static void makeData() {
    LOBA_PR_AlterarPropostaTestHelp.setup();
  }

  private static String reviewToken(LOBA_PR_AlterarProposta.Request request) {
    return LOBA_PR_AlterarPropostaTestHelp.token(request);
  }

  private static String reviewToken() {
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.quantidades = NORTE + ': 5';
    return reviewToken(request);
  }

  private static Map<String, QuoteLineItem> lines() {
    return LOBA_PR_AlterarPropostaTestHelp.lines(
      LOBA_PR_AlterarPropostaTestHelp.quote().Id
    );
  }

  private static void assertUntouched() {
    Map<String, QuoteLineItem> now = lines();
    Assert.areEqual(3, now.size());
    Assert.areEqual(3, now.get(NORTE).Quantity);
    Assert.areEqual(2, now.get(SUL).Quantity);
    Assert.areEqual(1, now.get(BETA).Quantity);
    Assert.areEqual(
      LOBA_PR_AlterarPropostaTestHelp.TOTAL,
      LOBA_PR_AlterarPropostaTestHelp.quote().TotalPrice
    );
  }

  @IsTest
  static void shouldChangeLinesAndConditions_WhenTheTokenIsValid() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_CONDITION_FIELDS,
      'Description;ExpirationDate'
    );
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.tirar = 'Beta';
    request.quantidades = 'Norte: 5';
    request.descontosLinhas = 'Sul: 10 %';
    request.acrescentar = '2 Gama @ 5 %';
    request.condicoes = 'Description: Entrega em duas fases; ExpirationDate: 31/12/2030';
    String token = reviewToken(request);

    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.save(
      token
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Quote quote = LOBA_PR_AlterarPropostaTestHelp.quote();
    Map<String, QuoteLineItem> now = LOBA_PR_AlterarPropostaTestHelp.lines(
      quote.Id
    );
    Assert.areEqual(3, now.size());
    Assert.isFalse(now.containsKey(BETA));
    Assert.areEqual(5, now.get(NORTE).Quantity);
    Assert.areEqual(100, now.get(NORTE).UnitPrice);
    Assert.areEqual(2, now.get(SUL).Quantity);
    Assert.areEqual(10, now.get(SUL).Discount);
    Assert.areEqual(2, now.get(GAMA).Quantity);
    Assert.areEqual(60, now.get(GAMA).UnitPrice);
    Assert.areEqual(5, now.get(GAMA).Discount);
    Assert.areEqual('Entrega em duas fases', quote.Description);
    Assert.areEqual(Date.newInstance(2030, 12, 31), quote.ExpirationDate);
    Assert.areEqual(500 + 450.9 + 114, quote.TotalPrice);
  }

  @IsTest
  static void shouldSayWhatWasChangedAndWhatTheOrgDid_WhenSaved() {
    String token = reviewToken();

    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.save(
      token
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Quote quote = LOBA_PR_AlterarPropostaTestHelp.quote();
    Assert.isTrue(
      response.resumo.startsWith(
        String.format(
          System.Label.LOBA_PR_AlterarProposta_Alterada,
          new List<String>{
            quote.QuoteNumber,
            LOBA_PR_AlterarPropostaTestHelp.DEAL
          }
        )
      ),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_Resultado_PropostaAgora,
          new List<String>{
            quote.QuoteNumber,
            LOBA_AC_PicklistLabels.labelOf(Schema.Quote.Status, quote.Status),
            LOBA_AC_OpportunityContextFormatter.formatMoney(quote.TotalPrice)
          }
        )
      ),
      response.resumo
    );
    Assert.areEqual(quote.QuoteNumber, response.propostaNumero);
    Assert.areEqual(String.valueOf(quote.Id), response.propostaId);
    Assert.areEqual(1, response.registos.size());
    Assert.areEqual(quote.Id, response.registos[0].Id);
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldGiveTheDiscountToTheLines_WhenTheOrgHasNoDiscountField() {
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.desconto = '10';
    request.acrescentar = '1 Gama';
    String token = reviewToken(request);

    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.save(
      token
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    for (QuoteLineItem line : lines().values()) {
      Assert.areEqual(10, line.Discount, line.Product2.Name);
    }
    Assert.areEqual(4, lines().size());
  }

  @IsTest
  static void shouldPutTheDiscountInTheOrgsField_WhenItNamesOne() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_DISCOUNT_FIELD, 'Tax');
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.desconto = '5';
    String token = reviewToken(request);

    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.save(
      token
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.areEqual(5, LOBA_PR_AlterarPropostaTestHelp.quote().Tax);
    for (QuoteLineItem line : lines().values()) {
      Assert.isNull(line.Discount, line.Product2.Name);
    }
  }

  @IsTest
  static void shouldTakeALineDiscountOff_WhenTheDiscountAskedIsZero() {
    QuoteLineItem discounted = lines().get(NORTE);
    LOBA_PR_AlterarPropostaTestHelp.setDiscount(discounted.Id, 5);
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.descontosLinhas = 'Norte: 0';

    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.save(
      reviewToken(request)
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isNull(lines().get(NORTE).Discount);
  }

  @IsTest
  static void shouldNotSave_WhenThereIsNoToken() {
    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.save(
      null
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_NONE, response.erro);
    assertUntouched();
  }

  @IsTest
  static void shouldNotSave_WhenTheTokenWasEdited() {
    String token = reviewToken();

    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.save(
      token.left(token.length() - 3) + 'xyz'
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_BROKEN, response.erro);
    assertUntouched();
  }

  @IsTest
  static void shouldNotSave_WhenTheTokenIsOfAnotherKind() {
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(reviewToken());
    String other = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.CRIAR,
      parts.registo,
      parts.visto,
      parts.carga
    );

    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.save(
      other
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_OTHER_KIND, response.erro);
    assertUntouched();
  }

  @IsTest
  static void shouldNotSave_WhenTheTokenIsOfAnotherUser() {
    String token = reviewToken();
    User rep = LOBA_PR_TestData.createRep();

    LOBA_PR_AlterarProposta.Response response;
    System.runAs(rep) {
      response = LOBA_PR_AlterarPropostaTestHelp.save(token);
    }

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_OTHER_USER, response.erro);
    assertUntouched();
  }

  @IsTest
  static void shouldNotSave_WhenTheProposalChangedSinceTheReview() {
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(reviewToken());
    String stale = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.ALTERAR,
      parts.registo,
      parts.visto.addMinutes(-5),
      parts.carga
    );

    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.save(
      stale
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_CHANGED, response.erro);
    assertUntouched();
  }

  @IsTest
  static void shouldNotSave_WhenTheStatusNoLongerChanges() {
    String token = reviewToken();
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_EDITABLE_STATUSES,
      'Presented'
    );
    Quote quote = LOBA_PR_AlterarPropostaTestHelp.quote();

    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.save(
      token
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_AlterarProposta_NaoMuda,
        new List<String>{
          quote.QuoteNumber,
          LOBA_AC_PicklistLabels.labelOf(Schema.Quote.Status, quote.Status)
        }
      ),
      response.erro
    );
    assertUntouched();
  }

  @IsTest
  static void shouldNotSave_WhenTheDealWasClosedSinceTheReview() {
    String token = reviewToken();
    Opportunity deal = [
      SELECT Id, Name, StageName
      FROM Opportunity
      WHERE Name = :LOBA_PR_AlterarPropostaTestHelp.DEAL
    ];
    deal.StageName = LOBA_AC_Config.get(LOBA_AC_Config.STAGE_LOST);
    update deal;
    deal = [
      SELECT Id, Name, StageName, IsClosed
      FROM Opportunity
      WHERE Id = :deal.Id
    ];

    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.save(
      token
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_NegocioAlvo.closedReason(deal), response.erro);
    assertUntouched();
  }

  @IsTest
  static void shouldNotSave_WhenALineIsNoLongerTheProposals() {
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.tirar = 'Beta';
    String token = reviewToken(request);
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(token);
    Quote quote = LOBA_PR_AlterarPropostaTestHelp.quote();
    delete lines().get(BETA);
    String same = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.ALTERAR,
      quote.Id,
      LOBA_PR_AlterarPropostaTestHelp.quote().SystemModstamp,
      parts.carga
    );

    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.save(
      same
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_CHANGED, response.erro);
    Assert.areEqual(2, lines().size());
  }

  @IsTest
  static void shouldChangeTheProposalAsTheUser_WhenARepSavesHisOwnReview() {
    User rep = LOBA_PR_TestData.createRep();

    LOBA_PR_AlterarProposta.Response response;
    System.runAs(rep) {
      LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
        'rever'
      );
      request.quantidades = NORTE + ': 5';
      request.tirar = 'Beta';
      request.acrescentar = '1 Gama';
      response = LOBA_PR_AlterarPropostaTestHelp.save(reviewToken(request));
    }

    Assert.isTrue(response.sucesso, '' + response.erro);
    Map<String, QuoteLineItem> now = lines();
    Assert.areEqual(5, now.get(NORTE).Quantity);
    Assert.isFalse(now.containsKey(BETA));
    Assert.areEqual(1, now.get(GAMA).Quantity);
  }
}
