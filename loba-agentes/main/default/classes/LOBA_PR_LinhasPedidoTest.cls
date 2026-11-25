/**
 * Tests for the lines a user asked for: the reading of the words and the match against the deal's price book (with and
 * without a stock field). The text, the payload and the quote lines are in LOBA_PR_LinhasPedidoSaidaTest.
 * The stock field is Product2.StockKeepingUnit (a standard text field that holds the number: an empty org has no numeric one).
 */
@IsTest
private class LOBA_PR_LinhasPedidoTest {
  private static PricebookEntry entry(String name, Decimal price, String code) {
    PricebookEntry made = LOBA_PR_TestData.createProduct(name, price);
    update new Product2(Id = made.Product2Id, ProductCode = code);
    return made;
  }

  /** The Product2 field used as «stock» in the tests: an empty org has no numeric standard field, so a text one holds the number. */
  private static final String STOCK_FIELD = 'StockKeepingUnit';

  private static void setStock(Id productId, Integer units) {
    update new Product2(
      Id = productId,
      StockKeepingUnit = String.valueOf(units)
    );
  }

  private static LOBA_PR_LinhasPedido.Linha lineOf(
    String text,
    Id pricebookId
  ) {
    return LOBA_PR_LinhasPedido.match(
      LOBA_PR_LinhasPedido.parse(text),
      pricebookId
    )[0];
  }

  // ─── parse ───────────────────────────────────────────────────────────

  @IsTest
  static void shouldReadEveryFormOfAQuantity() {
    List<LOBA_PR_LinhasPedido.Item> items = LOBA_PR_LinhasPedido.parse(
      '3 Sprinter 317; Sprinter 317 x3\n3x Sprinter 317; 3 × Sprinter; Sprinter 317; Sprinter 317 x 4'
    );

    Assert.areEqual(6, items.size());
    List<Integer> quantities = new List<Integer>{ 3, 3, 3, 3, 1, 4 };
    List<String> words = new List<String>{
      'Sprinter 317',
      'Sprinter 317',
      'Sprinter 317',
      'Sprinter',
      'Sprinter 317',
      'Sprinter 317'
    };
    for (Integer i = 0; i < items.size(); i++) {
      Assert.isTrue(items[i].ok(), 'ok: ' + items[i].erro);
      Assert.areEqual(quantities[i], items[i].quantidade, 'item ' + i);
      Assert.areEqual(words[i], items[i].palavras, 'item ' + i);
      Assert.isNull(items[i].desconto);
    }
  }

  @IsTest
  static void shouldReadALineDiscount() {
    List<LOBA_PR_LinhasPedido.Item> items = LOBA_PR_LinhasPedido.parse(
      '3 Sprinter 317 @ 5 %; 2 Vito (7,5 %); Vito @5%'
    );

    Assert.areEqual(3, items.size());
    Assert.areEqual(5, items[0].desconto);
    Assert.areEqual('Sprinter 317', items[0].palavras);
    Assert.areEqual(7.5, items[1].desconto);
    Assert.areEqual(2, items[1].quantidade);
    Assert.areEqual('Vito', items[1].palavras);
    Assert.areEqual(5, items[2].desconto);
    Assert.areEqual(1, items[2].quantidade);
  }

  @IsTest
  static void shouldKeepAProductNameThatStartsOrEndsLikeAQuantity() {
    List<LOBA_PR_LinhasPedido.Item> items = LOBA_PR_LinhasPedido.parse(
      '3 xerox; Climatix 3'
    );

    Assert.areEqual(3, items[0].quantidade);
    Assert.areEqual('xerox', items[0].palavras);
    Assert.areEqual(1, items[1].quantidade);
    Assert.areEqual('Climatix 3', items[1].palavras);
  }

  @IsTest
  static void shouldRefuseABadQuantityNamingTheItem() {
    List<LOBA_PR_LinhasPedido.Item> items = LOBA_PR_LinhasPedido.parse(
      '0 Sprinter; 2,5 Sprinter; -1 Sprinter'
    );

    Assert.areEqual(3, items.size());
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_LinhasPedido_QuantidadeInvalida,
        new List<String>{ '0 Sprinter' }
      ),
      items[0].erro
    );
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_LinhasPedido_QuantidadeInvalida,
        new List<String>{ '2,5 Sprinter' }
      ),
      items[1].erro
    );
    Assert.isNotNull(items[2].erro);
  }

  @IsTest
  static void shouldRefuseAnItemWithoutProduct() {
    List<LOBA_PR_LinhasPedido.Item> items = LOBA_PR_LinhasPedido.parse(
      '3; 3 ×; @ 5 %'
    );

    Assert.areEqual(3, items.size());
    for (LOBA_PR_LinhasPedido.Item item : items) {
      Assert.areEqual(
        String.format(
          System.Label.LOBA_PR_LinhasPedido_SemProduto,
          new List<String>{ item.texto }
        ),
        item.erro
      );
    }
  }

  @IsTest
  static void shouldRefuseADiscountOutOfRange() {
    List<LOBA_PR_LinhasPedido.Item> items = LOBA_PR_LinhasPedido.parse(
      '2 Vito @ 150 %'
    );

    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_LinhasPedido_DescontoInvalido,
        new List<String>{ '2 Vito @ 150 %' }
      ),
      items[0].erro
    );
  }

  @IsTest
  static void shouldReturnNothingForAnEmptyText() {
    Assert.isTrue(LOBA_PR_LinhasPedido.parse(null).isEmpty());
    Assert.isTrue(LOBA_PR_LinhasPedido.parse('').isEmpty());
    Assert.isTrue(LOBA_PR_LinhasPedido.parse(' ; \n ;').isEmpty());
  }

  // ─── match ───────────────────────────────────────────────────────────

  @IsTest
  static void shouldResolveTheOnlyEntryThatMatches() {
    PricebookEntry sprinter = entry('Mercedes Sprinter 317', 45000, 'SPR317');
    entry('Mercedes Vito Tourer', 38000, 'VIT1');

    LOBA_PR_LinhasPedido.Linha line = lineOf(
      '3 sprinter 317 @ 5 %',
      Test.getStandardPricebookId()
    );

    Assert.isTrue(line.resolvida(), 'resolved: ' + line.erro);
    Assert.areEqual(sprinter.Id, line.entrada.Id);
    Assert.areEqual(3, line.quantidade);
    Assert.areEqual(5, line.desconto);
    Assert.areEqual(45000, line.entrada.UnitPrice);
    Assert.isNull(line.stock, 'the org keeps no stock');
    Assert.isNull(line.erro);
  }

  @IsTest
  static void shouldMatchWithoutAccentsOrCaseAndInAnyOrder() {
    PricebookEntry cold = entry('Câmara Frigorífica 3 Portas', 4200, 'CF3');
    entry('Forno combinado', 9000, 'FC1');

    LOBA_PR_LinhasPedido.Linha line = lineOf(
      'PORTAS camara FRIGORIFICA',
      Test.getStandardPricebookId()
    );

    Assert.isTrue(line.resolvida(), 'resolved: ' + line.erro);
    Assert.areEqual(cold.Id, line.entrada.Id);
  }

  @IsTest
  static void shouldMatchByProductCodeAndFamily() {
    PricebookEntry sprinter = entry('Mercedes Sprinter 317', 45000, 'SPR317');
    List<Schema.PicklistEntry> families = Product2.Family.getDescribe()
      .getPicklistValues();
    if (!families.isEmpty()) {
      update new Product2(
        Id = sprinter.Product2Id,
        Family = families[0].getValue()
      );
      Assert.isTrue(
        lineOf(families[0].getValue(), Test.getStandardPricebookId())
          .resolvida()
      );
    }

    Assert.areEqual(
      sprinter.Id,
      lineOf('spr317', Test.getStandardPricebookId()).entrada.Id
    );
  }

  @IsTest
  static void shouldPreferAnExactCodeOverWordMatches() {
    PricebookEntry exact = entry('Furgão alto', 40000, 'SPR317');
    entry('Furgão alto longo', 43000, 'SPR3170');

    LOBA_PR_LinhasPedido.Linha line = lineOf(
      'spr317',
      Test.getStandardPricebookId()
    );

    Assert.isTrue(line.resolvida(), 'resolved: ' + line.erro);
    Assert.areEqual(exact.Id, line.entrada.Id);
  }

  @IsTest
  static void shouldPreferAnExactNameWhenOthersContainIt() {
    PricebookEntry exact = entry('Vito', 30000, 'V0');
    entry('Vito Tourer', 38000, 'V1');

    LOBA_PR_LinhasPedido.Linha line = lineOf(
      'vito',
      Test.getStandardPricebookId()
    );

    Assert.areEqual(exact.Id, line.entrada.Id);
  }

  @IsTest
  static void shouldPreferTheNameThatHoldsTheWordsAsAPhrase() {
    PricebookEntry wanted = entry('Marca Classe C 220 d', 56000, 'K3');
    entry('Marca Classe E 220 d', 68000, 'K5');

    LOBA_PR_LinhasPedido.Linha line = lineOf(
      '4 Classe C 220 d',
      Test.getStandardPricebookId()
    );

    Assert.areEqual(wanted.Id, line.entrada?.Id, '' + line.erro);
  }

  @IsTest
  static void shouldStillListCandidates_WhenThePhraseIsInSeveralNames() {
    entry('Marca Classe C 220 d', 56000, 'K3');
    entry('Marca Classe C 220 d Station', 58000, 'K4');

    LOBA_PR_LinhasPedido.Linha line = lineOf(
      'Classe C 220',
      Test.getStandardPricebookId()
    );

    Assert.isFalse(line.resolvida());
    Assert.areEqual(2, line.correspondencias);
  }

  @IsTest
  static void shouldListFiveNumberedCandidatesWhenSeveralMatch() {
    for (Integer i = 1; i <= 6; i++) {
      entry('Mercedes Vito ' + i, 30000 + i, 'V' + i);
    }

    LOBA_PR_LinhasPedido.Linha line = lineOf(
      '2 Vito',
      Test.getStandardPricebookId()
    );

    Assert.isFalse(line.resolvida());
    Assert.isNull(line.entrada);
    Assert.areEqual(5, line.candidatos.size());
    Assert.areEqual(6, line.correspondencias);
    Assert.isTrue(line.erro.contains('6'), line.erro);
    Assert.isTrue(line.erro.contains('1. Mercedes Vito 1'), line.erro);
    Assert.isTrue(line.erro.contains('5. Mercedes Vito 5'), line.erro);
    Assert.isFalse(line.erro.contains('6. '), line.erro);
  }

  @IsTest
  static void shouldSayWhenNoProductMatches() {
    entry('Mercedes Sprinter 317', 45000, 'SPR317');

    LOBA_PR_LinhasPedido.Linha line = lineOf(
      'Ferrari',
      Test.getStandardPricebookId()
    );

    Assert.isFalse(line.resolvida());
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_LinhasPedido_NaoEncontrado,
        new List<String>{ 'Ferrari' }
      ),
      line.erro
    );
  }

  @IsTest
  static void shouldKeepTheItemErrorAndNotMatchIt() {
    LOBA_PR_LinhasPedido.Linha line = lineOf(
      '0 Sprinter',
      Test.getStandardPricebookId()
    );

    Assert.isFalse(line.resolvida());
    Assert.areEqual(line.item.erro, line.erro);
  }

  @IsTest
  static void shouldLeaveOutAnInactiveEntry() {
    PricebookEntry sprinter = entry('Mercedes Sprinter 317', 45000, 'SPR317');
    update new PricebookEntry(Id = sprinter.Id, IsActive = false);

    LOBA_PR_LinhasPedido.Linha line = lineOf(
      'Sprinter',
      Test.getStandardPricebookId()
    );

    Assert.isFalse(line.resolvida());
    Assert.areEqual(0, line.correspondencias);
  }

  @IsTest
  static void shouldLeaveOutAProductOutsideThePriceBook() {
    PricebookEntry inStandardOnly = entry('Forno combinado', 9000, 'FC1');
    PricebookEntry both = entry('Câmara frigorífica', 4200, 'CF1');
    Pricebook2 custom = new Pricebook2(Name = 'Frota', IsActive = true);
    insert custom;
    insert new PricebookEntry(
      Pricebook2Id = custom.Id,
      Product2Id = both.Product2Id,
      UnitPrice = 4000,
      IsActive = true
    );

    Assert.isFalse(lineOf('Forno', custom.Id).resolvida());
    LOBA_PR_LinhasPedido.Linha line = lineOf('Câmara', custom.Id);
    Assert.isTrue(line.resolvida(), 'resolved: ' + line.erro);
    Assert.areEqual(4000, line.entrada.UnitPrice, 'the deal book price');
    Assert.areNotEqual(inStandardOnly.Id, line.entrada.Id);
  }

  @IsTest
  static void shouldCarryTheUnitsInStockWhenTheOrgKeepsThem() {
    PricebookEntry sprinter = entry('Mercedes Sprinter 317', 45000, 'SPR317');
    setStock(sprinter.Product2Id, 5);
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.PRODUCT_STOCK_FIELD,
      STOCK_FIELD
    );

    LOBA_PR_LinhasPedido.Linha line = lineOf(
      '3 Sprinter',
      Test.getStandardPricebookId()
    );

    Assert.areEqual(5, line.stock);
    Assert.areEqual(
      5,
      LOBA_PR_LinhasPedido.ler(Test.getStandardPricebookId())
        .stock(line.entrada)
    );
  }

  @IsTest
  static void shouldIgnoreAStockFieldThatCannotBeUsed() {
    entry('Mercedes Sprinter 317', 45000, 'SPR317');
    for (
      String bad : new List<String>{
        'Campo_Que_Nao_Existe__c',
        'Name',
        'Product2.Name'
      }
    ) {
      LOBA_AC_Config.overrides.put(LOBA_AC_Config.PRODUCT_STOCK_FIELD, bad);

      LOBA_PR_LinhasPedido.Linha line = lineOf(
        'Sprinter',
        Test.getStandardPricebookId()
      );

      Assert.isTrue(line.resolvida(), bad);
      Assert.isNull(line.stock, bad);
    }
  }

  @IsTest
  static void shouldMatchAsARep() {
    entry('Mercedes Sprinter 317', 45000, 'SPR317');
    User rep = LOBA_PR_TestData.createRep();

    System.runAs(rep) {
      LOBA_PR_LinhasPedido.Linha line = lineOf(
        'Sprinter',
        Test.getStandardPricebookId()
      );

      Assert.isTrue(line.resolvida(), 'resolved: ' + line.erro);
    }
  }

  @IsTest
  static void shouldCarryTheLinesThroughTheDelegates() {
    PricebookEntry sprinter = entry('Mercedes Sprinter 317', 45000, 'SPR317');
    List<LOBA_PR_LinhasPedido.Linha> lines = LOBA_PR_LinhasPedido.match(
      LOBA_PR_LinhasPedido.parse('2 Sprinter @ 10 %'),
      Test.getStandardPricebookId()
    );

    LOBA_PR_LinhasPedido.Leitura back = LOBA_PR_LinhasPedido.fromPayload(
      LOBA_PR_LinhasPedido.toPayload(lines),
      Test.getStandardPricebookId()
    );

    Assert.isNull(back.erro);
    Assert.areEqual(sprinter.Id, back.linhas[0].entrada.Id);
    Assert.areEqual(
      LOBA_PR_LinhasPedido.texto(lines),
      LOBA_PR_LinhasPedido.texto(back.linhas)
    );
    Assert.areEqual(
      1,
      LOBA_PR_LinhasPedido.toQuoteLines(back.linhas, '0Q0000000000001AAA')
        .size()
    );
    Assert.areEqual('90 000 €', LOBA_PR_LinhasPedido.money(90000));
    Assert.areEqual('2', LOBA_PR_LinhasPedido.qty(2));
    Assert.areEqual(
      1,
      LOBA_PR_LinhasPedido.lerPorId(new List<Id>{ sprinter.Id }).lista.size()
    );
  }
}
