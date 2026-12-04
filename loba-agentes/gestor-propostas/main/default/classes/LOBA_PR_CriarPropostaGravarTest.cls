/**
 * Tests of LOBA_PR_CriarProposta, the save («gravar»): it reads only the token, re-checks the deal, creates the quote and
 * its lines as the user and leaves nothing written when anything fails. The review is tested in
 * LOBA_PR_CriarPropostaTest. Quote.Tax stands in for a client's proposal-level discount field in an empty org.
 */
@IsTest
private class LOBA_PR_CriarPropostaGravarTest {
  @TestSetup
  static void makeData() {
    LOBA_PR_CriarPropostaTestHelp.setup();
  }

  private static String reviewToken(LOBA_PR_CriarProposta.Request request) {
    return LOBA_PR_CriarPropostaTestHelp.token(request);
  }

  private static String reviewToken() {
    return reviewToken(
      LOBA_PR_CriarPropostaTestHelp.request(
        'rever',
        LOBA_PR_CriarPropostaTestHelp.DEAL,
        LOBA_PR_CriarPropostaTestHelp.LINES
      )
    );
  }

  private static Quote quoteOf(Id quoteId) {
    return [
      SELECT
        Id,
        Name,
        QuoteNumber,
        Status,
        OpportunityId,
        Pricebook2Id,
        Description,
        ExpirationDate,
        Tax,
        TotalPrice,
        CreatedById
      FROM Quote
      WHERE Id = :quoteId
    ];
  }

  private static List<QuoteLineItem> linesOf(Id quoteId) {
    return [
      SELECT Quantity, UnitPrice, Discount, Product2.Name
      FROM QuoteLineItem
      WHERE QuoteId = :quoteId
      ORDER BY Product2.Name
    ];
  }

  @IsTest
  static void shouldCreateTheQuoteAndItsLinesAtCataloguePrices_WhenTheTokenIsValid() {
    Opportunity deal = LOBA_PR_CriarPropostaTestHelp.deal(
      LOBA_PR_CriarPropostaTestHelp.DEAL
    );
    String token = reviewToken();

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.save(
      token
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Quote created = quoteOf(response.propostaId);
    Assert.areEqual(deal.Id, created.OpportunityId);
    Assert.areEqual(deal.Pricebook2Id, created.Pricebook2Id);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_CriarProposta_NomePadrao,
        new List<String>{ deal.Name }
      ),
      created.Name
    );
    List<QuoteLineItem> lines = linesOf(created.Id);
    Assert.areEqual(2, lines.size());
    Assert.areEqual(
      LOBA_PR_CriarPropostaTestHelp.PRODUCT_A,
      lines[0].Product2.Name
    );
    Assert.areEqual(3, lines[0].Quantity);
    Assert.areEqual(100, lines[0].UnitPrice);
    Assert.areEqual(2, lines[1].Quantity);
    Assert.areEqual(250.5, lines[1].UnitPrice);
    Assert.areEqual(801, created.TotalPrice);
    Assert.areEqual(created.QuoteNumber, response.propostaNumero);
    Assert.areEqual(deal.Id, response.oportunidadeId);
    Assert.areEqual(deal.Name, response.oportunidadeNome);
    Assert.areEqual(1, response.registos.size());
    Assert.areEqual(created.Id, response.registos[0].Id);
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldKeepTheNameAsked_WhenAGivenName() {
    LOBA_PR_CriarProposta.Request request = LOBA_PR_CriarPropostaTestHelp.request(
      'rever',
      LOBA_PR_CriarPropostaTestHelp.DEAL,
      LOBA_PR_CriarPropostaTestHelp.LINES
    );
    request.nome = 'Frota de inverno';

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.save(
      reviewToken(request)
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.areEqual('Frota de inverno', quoteOf(response.propostaId).Name);
  }

  @IsTest
  static void shouldSayWhatWasCreatedAndWhatTheOrgDid_WhenSaved() {
    String token = reviewToken();

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.save(
      token
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Quote created = quoteOf(response.propostaId);
    Assert.isTrue(
      response.resumo.startsWith(
        String.format(
          System.Label.LOBA_PR_CriarProposta_Criada,
          new List<String>{
            created.QuoteNumber,
            LOBA_PR_CriarPropostaTestHelp.DEAL
          }
        )
      ),
      response.resumo
    );
    String status = LOBA_AC_PicklistLabels.labelOf(
      Quote.Status,
      created.Status
    );
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_Resultado_PropostaAgora,
          new List<String>{
            created.QuoteNumber,
            status,
            LOBA_AC_OpportunityContextFormatter.formatMoney(created.TotalPrice)
          }
        )
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldNotSave_WhenThereIsNoToken() {
    Integer quotes = [SELECT COUNT() FROM Quote];

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.save(
      null
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_NONE, response.erro);
    Assert.areEqual(quotes, [SELECT COUNT() FROM Quote]);
  }

  @IsTest
  static void shouldNotSave_WhenTheTokenWasEdited() {
    String token = reviewToken();

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.save(
      token.left(token.length() - 3) + 'xyz'
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_BROKEN, response.erro);
  }

  @IsTest
  static void shouldNotSave_WhenTheTokenIsOfAnotherKind() {
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(reviewToken());
    String other = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.ALTERAR,
      parts.registo,
      parts.visto,
      parts.carga
    );

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.save(
      other
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_OTHER_KIND, response.erro);
    Assert.areEqual(0, [SELECT COUNT() FROM Quote]);
  }

  @IsTest
  static void shouldNotSave_WhenTheTokenIsOfAnotherUser() {
    String token = reviewToken();
    User rep = LOBA_PR_TestData.createRep();

    LOBA_PR_CriarProposta.Response response;
    System.runAs(rep) {
      response = LOBA_PR_CriarPropostaTestHelp.save(token);
    }

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_OTHER_USER, response.erro);
    Assert.areEqual(0, [SELECT COUNT() FROM Quote]);
  }

  @IsTest
  static void shouldNotSave_WhenTheDealChangedSinceTheReview() {
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(reviewToken());
    String stale = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.CRIAR,
      parts.registo,
      parts.visto.addMinutes(-5),
      parts.carga
    );

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.save(
      stale
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_CHANGED, response.erro);
    Assert.areEqual(0, [SELECT COUNT() FROM Quote]);
  }

  @IsTest
  static void shouldSayTheDealIsClosed_WhenItWasClosedSinceTheReview() {
    String token = reviewToken();
    Opportunity deal = LOBA_PR_CriarPropostaTestHelp.deal(
      LOBA_PR_CriarPropostaTestHelp.DEAL
    );
    update new Opportunity(
      Id = deal.Id,
      StageName = LOBA_AC_Config.get(LOBA_AC_Config.STAGE_WON)
    );

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.save(
      token
    );

    Assert.isFalse(response.sucesso);
    Assert.isTrue(
      response.erro.contains(LOBA_PR_CriarPropostaTestHelp.DEAL),
      response.erro
    );
    Assert.areNotEqual(LOBA_PR_Pedido.ERROR_CHANGED, response.erro);
    Assert.areEqual(0, [SELECT COUNT() FROM Quote]);
  }

  @IsTest
  static void shouldRefuse_WhenAProposalWentIntoApprovalSinceTheReview() {
    String token = reviewToken();
    Opportunity deal = LOBA_PR_CriarPropostaTestHelp.deal(
      LOBA_PR_CriarPropostaTestHelp.DEAL
    );
    Quote waiting = LOBA_PR_TestData.createQuote(deal.Id, 'Entretanto');
    waiting.Status = LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_IN_REVIEW);
    update waiting;
    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.save(
      token
    );

    Assert.isFalse(response.sucesso);
    Assert.isTrue(
      response.erro.startsWith(
        System.Label.LOBA_PR_CriarProposta_EmAprovacao.substringBefore('{0}')
      ),
      response.erro
    );
    Assert.areEqual(1, [SELECT COUNT() FROM Quote]);
  }

  @IsTest
  static void shouldRefuse_WhenTheDealIsGoneSinceTheReview() {
    String token = reviewToken();
    delete [
      SELECT Id
      FROM Opportunity
      WHERE Name = :LOBA_PR_CriarPropostaTestHelp.DEAL
    ];

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.save(
      token
    );

    Assert.isFalse(response.sucesso);
    Assert.isNotNull(response.erro);
    Assert.areEqual(0, [SELECT COUNT() FROM Quote]);
  }

  @IsTest
  static void shouldRefuseAndWriteNothing_WhenAProductWentInactiveSinceTheReview() {
    String token = reviewToken();
    PricebookEntry entry = LOBA_PR_CriarPropostaTestHelp.entry(
      LOBA_PR_CriarPropostaTestHelp.PRODUCT_B
    );
    update new PricebookEntry(Id = entry.Id, IsActive = false);

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.save(
      token
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_LinhasPedido_EntradaInativa,
        new List<String>{ LOBA_PR_CriarPropostaTestHelp.PRODUCT_B }
      ),
      response.erro
    );
    Assert.areEqual(0, [SELECT COUNT() FROM Quote]);
  }

  @IsTest
  static void shouldGiveTheOrgsMessageAndWriteNothing_WhenTheQuoteIsRefused() {
    LOBA_PR_CriarProposta.Request request = LOBA_PR_CriarPropostaTestHelp.request(
      'rever',
      LOBA_PR_CriarPropostaTestHelp.DEAL,
      LOBA_PR_CriarPropostaTestHelp.LINES
    );
    request.nome = 'N'.repeat(300);
    String token = reviewToken(request);

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.save(
      token
    );

    Assert.isFalse(response.sucesso);
    Assert.isNotNull(response.erro);
    Assert.areEqual(0, [SELECT COUNT() FROM Quote]);
    Assert.areEqual(0, [SELECT COUNT() FROM QuoteLineItem]);
    Assert.isNull(response.propostaId);
  }

  @IsTest
  static void shouldRollBackTheQuote_WhenTheLinesAreRefused() {
    // A line discount over 100 is refused by the org when the line is inserted, after the quote was: the quote must go.
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(reviewToken());
    List<Object> lines = (List<Object>) parts.carga.get(
      LOBA_PR_CriarProposta.KEY_LINES
    );
    ((Map<String, Object>) lines[0]).put('d', 150);
    String bent = LOBA_PR_Pedido.build(
      parts.acao,
      parts.registo,
      parts.visto,
      parts.utilizador,
      parts.carga,
      null
    );

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.save(
      bent
    );

    Assert.isFalse(response.sucesso);
    Assert.isNotNull(response.erro);
    Assert.areEqual(0, [SELECT COUNT() FROM Quote]);
    Assert.areEqual(0, [SELECT COUNT() FROM QuoteLineItem]);
    Assert.isNull(response.propostaId);
  }

  @IsTest
  static void shouldPutTheDiscountOnTheLines_WhenTheOrgHasNoDiscountField() {
    LOBA_PR_CriarProposta.Request request = LOBA_PR_CriarPropostaTestHelp.request(
      'rever',
      LOBA_PR_CriarPropostaTestHelp.DEAL,
      '1 Produto Criar A; 1 Produto Criar B @ 10 %'
    );
    request.desconto = '4 %';

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.save(
      reviewToken(request)
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    List<QuoteLineItem> lines = linesOf(response.propostaId);
    Assert.areEqual(4, lines[0].Discount, 'A: no discount of its own');
    Assert.areEqual(10, lines[1].Discount, 'B: its own discount wins');
    Assert.isNull(quoteOf(response.propostaId).Tax);
  }

  @IsTest
  static void shouldPutTheDiscountOnTheQuote_WhenTheOrgHasADiscountField() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_DISCOUNT_FIELD, 'Tax');
    LOBA_PR_CriarProposta.Request request = LOBA_PR_CriarPropostaTestHelp.request(
      'rever',
      LOBA_PR_CriarPropostaTestHelp.DEAL,
      LOBA_PR_CriarPropostaTestHelp.LINES
    );
    request.desconto = '4';

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.save(
      reviewToken(request)
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.areEqual(4, quoteOf(response.propostaId).Tax);
    for (QuoteLineItem line : linesOf(response.propostaId)) {
      Assert.isTrue(line.Discount == null || line.Discount == 0);
    }
  }

  @IsTest
  static void shouldRefuse_WhenTheDiscountFieldCannotBeUsedAtTheSave() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_DISCOUNT_FIELD, 'Tax');
    LOBA_PR_CriarProposta.Request request = LOBA_PR_CriarPropostaTestHelp.request(
      'rever',
      LOBA_PR_CriarPropostaTestHelp.DEAL,
      LOBA_PR_CriarPropostaTestHelp.LINES
    );
    request.desconto = '4';
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(reviewToken(request));
    parts.carga.put(
      LOBA_PR_CriarProposta.KEY_DISCOUNT_FIELD,
      'Campo_Inexistente__c'
    );
    String bent = LOBA_PR_Pedido.build(
      parts.acao,
      parts.registo,
      parts.visto,
      parts.utilizador,
      parts.carga,
      null
    );

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.save(
      bent
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_CriarProposta_CampoDescontoInvalido,
        new List<String>{ 'Campo_Inexistente__c' }
      ),
      response.erro
    );
    Assert.areEqual(0, [SELECT COUNT() FROM Quote]);
  }

  @IsTest
  static void shouldWriteTheConditionsOnTheQuote_WhenSaved() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_CONDITION_FIELDS,
      'Description;ExpirationDate'
    );
    LOBA_PR_CriarProposta.Request request = LOBA_PR_CriarPropostaTestHelp.request(
      'rever',
      LOBA_PR_CriarPropostaTestHelp.DEAL,
      LOBA_PR_CriarPropostaTestHelp.LINES
    );
    request.condicoes = 'Description: Entrega em duas fases; ExpirationDate: 31/12/2030';

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.save(
      reviewToken(request)
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Quote created = quoteOf(response.propostaId);
    Assert.areEqual('Entrega em duas fases', created.Description);
    Assert.areEqual(Date.newInstance(2030, 12, 31), created.ExpirationDate);
  }

  @IsTest
  static void shouldCreateTheQuoteInTheUsersName_WhenARepSaves() {
    // The administrator creates what a rep cannot (products, set up in the test setup); the rep reviews and saves.
    User rep = LOBA_PR_TestData.createRep();
    Opportunity deal = LOBA_PR_CriarPropostaTestHelp.deal(
      LOBA_PR_CriarPropostaTestHelp.DEAL
    );

    LOBA_PR_CriarProposta.Response review;
    LOBA_PR_CriarProposta.Response response;
    System.runAs(rep) {
      review = LOBA_PR_CriarPropostaTestHelp.review(
        String.valueOf(deal.Id),
        LOBA_PR_CriarPropostaTestHelp.LINES
      );
      Assert.isTrue(review.sucesso, '' + review.erro);
      response = LOBA_PR_CriarPropostaTestHelp.save(review.pedido);
    }

    Assert.isTrue(response.sucesso, '' + response.erro);
    Quote created = quoteOf(response.propostaId);
    Assert.areEqual(rep.Id, created.CreatedById);
    Assert.areEqual(2, linesOf(created.Id).size());
  }
}
