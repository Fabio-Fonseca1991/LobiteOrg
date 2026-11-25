/**
 * Tests for "LOBA Catálogo de produtos": the deal found by name, by the record open on the page and from a quote, the
 * candidates, the missing price book, the words filter, the cut at the limit, the stock, the second request, and a rep.
 * The stock field is Product2.StockKeepingUnit (a standard text field that holds the number).
 */
@IsTest
private class LOBA_PR_CatalogoTest {
  private static final String STOCK_FIELD = 'StockKeepingUnit';

  private static PricebookEntry product(
    String name,
    Decimal price,
    String code
  ) {
    PricebookEntry made = LOBA_PR_TestData.createProduct(name, price);
    update new Product2(Id = made.Product2Id, ProductCode = code);
    return made;
  }

  private static Opportunity deal(String name) {
    return LOBA_PR_TestData.createDeal(
      LOBA_PR_TestData.createAccount('Cliente ' + name).Id,
      name
    );
  }

  /** The standard price book's name; a test cannot query it by Id, only through a deal's relationship (create a deal first). */
  private static String standardBook() {
    Opportunity first = [SELECT Pricebook2.Name FROM Opportunity LIMIT 1];
    return first.Pricebook2.Name;
  }

  private static LOBA_PR_Catalogo.Response ask(
    String deal,
    String page,
    String words,
    Integer howMany
  ) {
    LOBA_PR_Catalogo.Request request = new LOBA_PR_Catalogo.Request();
    request.oportunidade = deal;
    request.registoAberto = page;
    request.procura = words;
    request.limite = howMany;
    return LOBA_PR_Catalogo.listar(
      new List<LOBA_PR_Catalogo.Request>{ request }
    )[0];
  }

  @IsTest
  static void shouldListTheDealsProductsByNameWithPrices() {
    product('Mercedes Vito', 38000, 'VIT');
    product('Extra de manutenção', 12.5, null);
    Opportunity target = deal('Frota Norte');

    LOBA_PR_Catalogo.Response response = ask('Frota Norte', null, null, null);

    Assert.isTrue(response.sucesso, 'ok: ' + response.erro);
    Assert.areEqual(target.Id, response.oportunidadeId);
    Assert.areEqual('Frota Norte', response.oportunidadeNome);
    Assert.areEqual(2, response.total);
    List<String> lines = response.texto.split('\n');
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Catalogo_Titulo,
        new List<String>{ 'Frota Norte', standardBook() }
      ),
      lines[0]
    );
    Assert.areEqual('Extra de manutenção · 12,50 €', lines[1]);
    Assert.areEqual('Mercedes Vito · VIT · 38 000 €', lines[2]);
    Assert.areEqual(3, lines.size());
  }

  @IsTest
  static void shouldFindTheDealFromTheRecordOpenOnThePage() {
    product('Mercedes Vito', 38000, 'VIT');
    Opportunity target = deal('Frota Norte');

    LOBA_PR_Catalogo.Response response = ask(null, target.Id, null, null);

    Assert.isTrue(response.sucesso, 'ok: ' + response.erro);
    Assert.areEqual(target.Id, response.oportunidadeId);
    Assert.areEqual(1, response.total);
  }

  @IsTest
  static void shouldFindTheDealFromAQuoteId() {
    product('Mercedes Vito', 38000, 'VIT');
    Opportunity target = deal('Frota Norte');
    Quote proposal = LOBA_PR_TestData.createQuote(target.Id, 'Proposta 1');

    LOBA_PR_Catalogo.Response response = ask(null, proposal.Id, null, null);

    Assert.isTrue(response.sucesso, 'ok: ' + response.erro);
    Assert.areEqual(target.Id, response.oportunidadeId);
  }

  @IsTest
  static void shouldFallBackToThePageWhenTheNameFindsNothing() {
    product('Mercedes Vito', 38000, 'VIT');
    Opportunity target = deal('Frota Norte');

    LOBA_PR_Catalogo.Response response = ask(
      'Nada disto',
      target.Id,
      null,
      null
    );

    Assert.isTrue(response.sucesso, 'ok: ' + response.erro);
    Assert.areEqual(target.Id, response.oportunidadeId);
  }

  @IsTest
  static void shouldGiveCandidatesAndNoListForSeveralDeals() {
    product('Mercedes Vito', 38000, 'VIT');
    Account client = LOBA_PR_TestData.createAccount('Cliente Frota');
    LOBA_PR_TestData.createDeal(client.Id, 'Frota Norte');
    LOBA_PR_TestData.createDeal(client.Id, 'Frota Sul');

    LOBA_PR_Catalogo.Response response = ask('Frota', null, null, null);

    Assert.isFalse(response.sucesso);
    Assert.isNull(response.texto);
    Assert.areEqual(
      System.Label.LOBA_PR_Catalogo_VariosNegocios,
      response.erro
    );
    Assert.areEqual(2, response.candidatos.split('\n').size());
    Assert.isTrue(
      response.candidatos.contains('Frota Norte'),
      response.candidatos
    );
    Assert.isTrue(
      response.candidatos.contains('Frota Sul'),
      response.candidatos
    );
  }

  @IsTest
  static void shouldSayWhenThereIsNoDealOrNoWords() {
    deal('Frota Norte');

    LOBA_PR_Catalogo.Response missing = ask('Inexistente', null, null, null);
    LOBA_PR_Catalogo.Response nothing = ask(' ', null, null, null);

    Assert.isFalse(missing.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Catalogo_SemNegocio,
        new List<String>{ 'Inexistente' }
      ),
      missing.erro
    );
    Assert.isFalse(nothing.sucesso);
    Assert.areEqual(System.Label.LOBA_PR_Catalogo_PedeNegocio, nothing.erro);
  }

  @IsTest
  static void shouldSayWhenTheDealHasNoPriceBook() {
    Opportunity target = deal('Frota Norte');
    update new Opportunity(Id = target.Id, Pricebook2Id = null);

    LOBA_PR_Catalogo.Response response = ask('Frota Norte', null, null, null);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Catalogo_SemListaDePrecos,
        new List<String>{ 'Frota Norte' }
      ),
      response.erro
    );
    Assert.areEqual(target.Id, response.oportunidadeId);
  }

  @IsTest
  static void shouldFilterByWordsWithoutAccentsAndSayWhenNothingMatches() {
    product('Câmara Frigorífica', 4200, 'CF1');
    product('Forno combinado', 9000, 'FC1');
    deal('Frota Norte');

    LOBA_PR_Catalogo.Response found = ask('Frota Norte', null, 'CAMARA', null);
    LOBA_PR_Catalogo.Response none = ask('Frota Norte', null, 'Ferrari', null);

    Assert.areEqual(1, found.total);
    Assert.isTrue(
      found.texto.contains('Câmara Frigorífica · CF1 · 4 200 €'),
      found.texto
    );
    Assert.isFalse(found.texto.contains('Forno'), found.texto);
    Assert.isTrue(none.sucesso);
    Assert.areEqual(0, none.total);
    Assert.isTrue(
      none.texto.contains(
        String.format(
          System.Label.LOBA_PR_Catalogo_SemProdutosCom,
          new List<String>{ standardBook(), 'Ferrari' }
        )
      ),
      none.texto
    );
  }

  @IsTest
  static void shouldSayWhenThePriceBookHasNoProducts() {
    Opportunity target = deal('Frota Norte');
    Pricebook2 empty = new Pricebook2(Name = 'Vazia', IsActive = true);
    insert empty;
    update new Opportunity(Id = target.Id, Pricebook2Id = empty.Id);

    LOBA_PR_Catalogo.Response response = ask('Frota Norte', null, null, null);

    Assert.isTrue(response.sucesso);
    Assert.areEqual(0, response.total);
    Assert.isTrue(
      response.texto.contains(
        String.format(
          System.Label.LOBA_PR_Catalogo_SemProdutos,
          new List<String>{ 'Vazia' }
        )
      ),
      response.texto
    );
  }

  @IsTest
  static void shouldCutAtTheLimitAndSayHowManyAreLeft() {
    for (Integer i = 1; i <= 4; i++) {
      product('Produto ' + i, 100 * i, 'P' + i);
    }
    deal('Frota Norte');

    LOBA_PR_Catalogo.Response response = ask('Frota Norte', null, null, 2);

    Assert.areEqual(4, response.total);
    List<String> lines = response.texto.split('\n');
    Assert.areEqual(4, lines.size(), response.texto);
    Assert.isTrue(lines[1].startsWith('Produto 1'), lines[1]);
    Assert.isTrue(lines[2].startsWith('Produto 2'), lines[2]);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Catalogo_EMais,
        new List<String>{ '2' }
      ),
      lines[3]
    );
  }

  @IsTest
  static void shouldKeepTheLimitBetweenOneAndFiftyWithTwentyAsDefault() {
    Assert.areEqual(20, LOBA_PR_Catalogo.effectiveLimit(null));
    Assert.areEqual(20, LOBA_PR_Catalogo.effectiveLimit(0));
    Assert.areEqual(20, LOBA_PR_Catalogo.effectiveLimit(-3));
    Assert.areEqual(7, LOBA_PR_Catalogo.effectiveLimit(7));
    Assert.areEqual(50, LOBA_PR_Catalogo.effectiveLimit(50));
    Assert.areEqual(50, LOBA_PR_Catalogo.effectiveLimit(500));
  }

  @IsTest
  static void shouldShowTheUnitsInStockWhenTheOrgKeepsThem() {
    PricebookEntry vito = product('Mercedes Vito', 38000, 'VIT');
    update new Product2(Id = vito.Product2Id, StockKeepingUnit = '5');
    product('Mercedes Sprinter', 45000, 'SPR');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.PRODUCT_STOCK_FIELD,
      STOCK_FIELD
    );
    deal('Frota Norte');

    List<String> lines = ask('Frota Norte', null, null, null).texto.split('\n');

    Assert.areEqual(
      'Mercedes Sprinter · SPR · 45 000 €',
      lines[1],
      'no number, no stock text'
    );
    Assert.areEqual(
      'Mercedes Vito · VIT · 38 000 € · ' +
      String.format(
        System.Label.LOBA_PR_Catalogo_EmStock,
        new List<String>{ '5' }
      ),
      lines[2]
    );
  }

  @IsTest
  static void shouldRefuseASecondRequestInTheSameCall() {
    product('Mercedes Vito', 38000, 'VIT');
    deal('Frota Norte');
    LOBA_PR_Catalogo.Request one = new LOBA_PR_Catalogo.Request();
    one.oportunidade = 'Frota Norte';

    List<LOBA_PR_Catalogo.Response> responses = LOBA_PR_Catalogo.listar(
      new List<LOBA_PR_Catalogo.Request>{ one, one }
    );

    Assert.areEqual(2, responses.size());
    Assert.isTrue(responses[0].sucesso, 'ok: ' + responses[0].erro);
    Assert.isFalse(responses[1].sucesso);
    Assert.areEqual(System.Label.LOBA_PR_Geral_UmaDeCadaVez, responses[1].erro);
  }

  @IsTest
  static void shouldListAsARep() {
    product('Mercedes Vito', 38000, 'VIT');
    deal('Frota Norte');
    User rep = LOBA_PR_TestData.createRep();

    System.runAs(rep) {
      LOBA_PR_Catalogo.Response response = ask('Frota Norte', null, null, null);

      Assert.isTrue(response.sucesso, 'ok: ' + response.erro);
      Assert.areEqual(1, response.total);
      Assert.isTrue(
        response.texto.contains('Mercedes Vito · VIT · 38 000 €'),
        response.texto
      );
    }
  }
}
