/**
 * Tests for what the lines say and carry: the preview text (with and without stock), the payload through the token, the
 * unsaved quote lines and the money and quantity formats. The stock field is Product2.StockKeepingUnit (a standard text
 * field that holds the number: an empty org has no numeric one).
 */
@IsTest
private class LOBA_PR_LinhasPedidoSaidaTest {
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

  // ─── text ────────────────────────────────────────────────────────────

  @IsTest
  static void shouldWriteOneLinePerResolvedLineWithTheTotal() {
    entry('Mercedes Sprinter 317', 45000, 'SPR317');
    entry('Extra de manutenção', 12.5, 'MAN');

    String text = LOBA_PR_LinhasPedido.texto(
      LOBA_PR_LinhasPedido.match(
        LOBA_PR_LinhasPedido.parse('3 Sprinter @ 5 %; 2 Extra de manutenção'),
        Test.getStandardPricebookId()
      )
    );

    List<String> lines = text.split('\n');
    Assert.areEqual(
      '3 × Mercedes Sprinter 317 · 45 000 € · 135 000 € · ' +
      String.format(
        System.Label.LOBA_PR_LinhasPedido_Desconto,
        new List<String>{ '5' }
      ),
      lines[0]
    );
    Assert.areEqual('2 × Extra de manutenção · 12,50 € · 25 €', lines[1]);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_LinhasPedido_Total,
        new List<String>{ '135 025 €' }
      ),
      lines[2]
    );
  }

  @IsTest
  static void shouldSayWhetherTheLineIsInStockOrToOrder() {
    PricebookEntry sprinter = entry('Mercedes Sprinter 317', 45000, 'SPR317');
    PricebookEntry vito = entry('Mercedes Vito', 38000, 'VIT');
    setStock(sprinter.Product2Id, 5);
    setStock(vito.Product2Id, 3);
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.PRODUCT_STOCK_FIELD,
      STOCK_FIELD
    );

    String text = LOBA_PR_LinhasPedido.texto(
      LOBA_PR_LinhasPedido.match(
        LOBA_PR_LinhasPedido.parse('2 Sprinter; 5 Vito'),
        Test.getStandardPricebookId()
      )
    );

    Assert.isTrue(
      text.contains(
        '90 000 € · ' +
        String.format(
          System.Label.LOBA_PR_LinhasPedido_EmStock,
          new List<String>{ '5' }
        )
      ),
      text
    );
    Assert.isTrue(
      text.contains(
        String.format(
          System.Label.LOBA_PR_LinhasPedido_AEncomendar,
          new List<String>{ '2', '3' }
        )
      ),
      text
    );
  }

  @IsTest
  static void shouldAskWhichOneForCandidatesAndSayWhenNothingMatches() {
    for (Integer i = 1; i <= 3; i++) {
      entry('Vito ' + i, 30000, 'V' + i);
    }

    List<LOBA_PR_LinhasPedido.Linha> lines = LOBA_PR_LinhasPedido.match(
      LOBA_PR_LinhasPedido.parse('Vito; Ferrari'),
      Test.getStandardPricebookId()
    );
    String text = LOBA_PR_LinhasPedido.texto(lines);

    Assert.isTrue(text.contains(lines[0].erro), text);
    Assert.isTrue(text.contains(lines[1].erro), text);
    Assert.isFalse(
      text.contains(
        String.format(
          System.Label.LOBA_PR_LinhasPedido_Total,
          new List<String>{ '0 €' }
        )
      ),
      'no total without a resolved line'
    );
  }

  // ─── payload ─────────────────────────────────────────────────────────

  @IsTest
  static void shouldRoundTripThroughAJsonPayload() {
    PricebookEntry sprinter = entry('Mercedes Sprinter 317', 45000, 'SPR317');
    PricebookEntry vito = entry('Mercedes Vito', 38000, 'VIT');
    List<LOBA_PR_LinhasPedido.Linha> lines = LOBA_PR_LinhasPedido.match(
      LOBA_PR_LinhasPedido.parse('3 Sprinter @ 5 %; Vito'),
      Test.getStandardPricebookId()
    );

    List<Object> payload = (List<Object>) JSON.deserializeUntyped(
      JSON.serialize(LOBA_PR_LinhasPedido.toPayload(lines))
    );
    LOBA_PR_LinhasPedido.Leitura back = LOBA_PR_LinhasPedido.fromPayload(
      payload,
      Test.getStandardPricebookId()
    );

    Assert.isNull(back.erro);
    Assert.areEqual(2, back.linhas.size());
    Assert.areEqual(sprinter.Id, back.linhas[0].entrada.Id);
    Assert.areEqual(3, back.linhas[0].quantidade);
    Assert.areEqual(5, back.linhas[0].desconto);
    Assert.areEqual(vito.Id, back.linhas[1].entrada.Id);
    Assert.areEqual(1, back.linhas[1].quantidade);
    Assert.isNull(back.linhas[1].desconto);
  }

  @IsTest
  static void shouldRefuseAnEntryMadeInactiveInBetween() {
    PricebookEntry sprinter = entry('Mercedes Sprinter 317', 45000, 'SPR317');
    List<Object> payload = LOBA_PR_LinhasPedido.toPayload(
      new List<LOBA_PR_LinhasPedido.Linha>{
        lineOf('Sprinter', Test.getStandardPricebookId())
      }
    );
    update new PricebookEntry(Id = sprinter.Id, IsActive = false);

    LOBA_PR_LinhasPedido.Leitura back = LOBA_PR_LinhasPedido.fromPayload(
      payload,
      Test.getStandardPricebookId()
    );

    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_LinhasPedido_EntradaInativa,
        new List<String>{ 'Mercedes Sprinter 317' }
      ),
      back.erro
    );
    Assert.isTrue(back.linhas.isEmpty());
  }

  @IsTest
  static void shouldRefuseAnEntryOfAnotherPriceBook() {
    entry('Mercedes Sprinter 317', 45000, 'SPR317');
    List<Object> payload = LOBA_PR_LinhasPedido.toPayload(
      new List<LOBA_PR_LinhasPedido.Linha>{
        lineOf('Sprinter', Test.getStandardPricebookId())
      }
    );
    Pricebook2 custom = new Pricebook2(Name = 'Frota', IsActive = true);
    insert custom;

    LOBA_PR_LinhasPedido.Leitura back = LOBA_PR_LinhasPedido.fromPayload(
      payload,
      custom.Id
    );

    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_LinhasPedido_EntradaForaDaLista,
        new List<String>{ 'Mercedes Sprinter 317' }
      ),
      back.erro
    );
  }

  @IsTest
  static void shouldRefuseAnEntryThatNoLongerExistsOrABrokenPayload() {
    PricebookEntry sprinter = entry('Mercedes Sprinter 317', 45000, 'SPR317');
    List<Object> payload = LOBA_PR_LinhasPedido.toPayload(
      new List<LOBA_PR_LinhasPedido.Linha>{
        lineOf('Sprinter', Test.getStandardPricebookId())
      }
    );
    update new PricebookEntry(Id = sprinter.Id, IsActive = false);
    delete new PricebookEntry(Id = sprinter.Id);

    Assert.areEqual(
      System.Label.LOBA_PR_LinhasPedido_EntradaDesconhecida,
      LOBA_PR_LinhasPedido.fromPayload(payload, Test.getStandardPricebookId())
        .erro
    );
    Assert.areEqual(
      System.Label.LOBA_PR_LinhasPedido_EntradaDesconhecida,
      LOBA_PR_LinhasPedido.fromPayload(
          new List<Object>{ 'lixo' },
          Test.getStandardPricebookId()
        )
        .erro
    );
  }

  // ─── quote lines ─────────────────────────────────────────────────────

  @IsTest
  static void shouldBuildUnsavedQuoteLinesAtTheEntryPrice() {
    PricebookEntry sprinter = entry('Mercedes Sprinter 317', 45000, 'SPR317');
    PricebookEntry vito = entry('Mercedes Vito', 38000, 'VIT');
    List<LOBA_PR_LinhasPedido.Linha> lines = LOBA_PR_LinhasPedido.match(
      LOBA_PR_LinhasPedido.parse('3 Sprinter @ 5 %; Vito; Ferrari'),
      Test.getStandardPricebookId()
    );
    Id quoteId = '0Q0000000000001AAA';

    List<QuoteLineItem> built = LOBA_PR_LinhasPedido.toQuoteLines(
      lines,
      quoteId
    );

    Assert.areEqual(2, built.size(), 'only the resolved lines');
    Assert.areEqual(quoteId, built[0].QuoteId);
    Assert.areEqual(sprinter.Id, built[0].PricebookEntryId);
    Assert.areEqual(3, built[0].Quantity);
    Assert.areEqual(45000, built[0].UnitPrice);
    Assert.areEqual(5, built[0].Discount);
    Assert.areEqual(vito.Id, built[1].PricebookEntryId);
    Assert.isNull(built[1].Discount);
    Assert.isNull(built[0].Id, 'nothing was inserted');
  }

  @IsTest
  static void shouldFormatMoneyAndQuantities() {
    Assert.areEqual('45 000 €', LOBA_PR_LinhasPedido.money(45000));
    Assert.areEqual('12,50 €', LOBA_PR_LinhasPedido.money(12.5));
    Assert.isNull(LOBA_PR_LinhasPedido.money(null));
    Assert.areEqual('3', LOBA_PR_LinhasPedido.qty(3.0));
    Assert.areEqual('7,5', LOBA_PR_LinhasPedido.qty(7.5));
  }
}
