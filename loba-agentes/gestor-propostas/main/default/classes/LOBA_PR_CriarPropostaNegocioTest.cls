/**
 * Tests of LOBA_PR_CriarPropostaNegocio and of LOBA_PR_CriarProposta when the user names no products: the proposal takes
 * the deal's own products (price, quantity, discount, description), the review says so and shows the total after the
 * discounts, an inactive entry is named and left out, and the save writes exactly what the review showed. Standard
 * objects only; expected sentences come from the Custom Labels.
 */
@IsTest
private class LOBA_PR_CriarPropostaNegocioTest {
  @TestSetup
  static void makeData() {
    LOBA_PR_CriarPropostaTestHelp.setup();
  }

  private static Id dealId() {
    return LOBA_PR_CriarPropostaTestHelp.deal(LOBA_PR_CriarPropostaTestHelp.DEAL)
      .Id;
  }

  private static Boolean hasDiscountField() {
    Schema.SObjectField field = Schema.SObjectType.OpportunityLineItem.fields.getMap()
      .get('Discount');
    return field != null &&
      field.getDescribe().isAccessible() &&
      field.getDescribe().isCreateable();
  }

  private static OpportunityLineItem addLine(
    String product,
    Decimal quantity,
    Decimal price,
    Decimal discount,
    String description,
    Integer sortOrder
  ) {
    OpportunityLineItem item = new OpportunityLineItem(
      OpportunityId = dealId(),
      PricebookEntryId = LOBA_PR_CriarPropostaTestHelp.entry(product).Id,
      Quantity = quantity,
      UnitPrice = price,
      Description = description,
      SortOrder = sortOrder
    );
    if (discount != null && hasDiscountField()) {
      item.put('Discount', discount);
    }
    insert item;
    if (discount != null) {
      // Where the user cannot read Discount (or the org has none) the discount comes from the line's total.
      LOBA_PR_CriarPropostaNegocio.totalOverride.put(
        item.Id,
        (quantity * price * (1 - discount / 100)).setScale(2)
      );
    }
    return item;
  }

  /** B first (sort order 1) at 2 × 200 € less 10 % (list price 250,50 €); A second at 3 × 100 €. The deal's total is 660 €. */
  private static void twoLines() {
    addLine(LOBA_PR_CriarPropostaTestHelp.PRODUCT_A, 3, 100, null, null, 2);
    addLine(LOBA_PR_CriarPropostaTestHelp.PRODUCT_B, 2, 200, 10, 'Nota B', 1);
  }

  private static LOBA_PR_CriarProposta.Response review(String linhas) {
    return LOBA_PR_CriarPropostaTestHelp.review(
      LOBA_PR_CriarPropostaTestHelp.DEAL,
      linhas
    );
  }

  private static List<QuoteLineItem> savedLines(String token) {
    LOBA_PR_CriarProposta.Response saved = LOBA_PR_CriarPropostaTestHelp.save(
      token
    );
    Assert.isTrue(saved.sucesso, '' + saved.erro);
    return [
      SELECT
        Quantity,
        UnitPrice,
        Discount,
        Description,
        PricebookEntryId,
        OpportunityLineItemId,
        Product2.Name
      FROM QuoteLineItem
      WHERE QuoteId = :saved.propostaId
      ORDER BY Product2.Name
    ];
  }

  @IsTest
  static void shouldDeriveTheDiscountFromTheTotal_WhenTheClientsThreeLinesAreRead() {
    Assert.areEqual(
      1.5,
      LOBA_PR_CriarPropostaNegocio.derivedDiscount(1, 530, 522.05)
    );
    Assert.areEqual(
      3,
      LOBA_PR_CriarPropostaNegocio.derivedDiscount(24, 100, 2328)
    );
    Assert.areEqual(
      2,
      LOBA_PR_CriarPropostaNegocio.derivedDiscount(2, 2500, 4900)
    );
    Decimal total =
      LOBA_PR_CriarPropostaNegocio.lineTotal(1, 530, 1.5) +
      LOBA_PR_CriarPropostaNegocio.lineTotal(24, 100, 3) +
      LOBA_PR_CriarPropostaNegocio.lineTotal(2, 2500, 2);
    Assert.areEqual(7750.05, total);
  }

  @IsTest
  static void shouldGiveNoDiscount_WhenThereIsNoneToDerive() {
    Assert.isNull(LOBA_PR_CriarPropostaNegocio.derivedDiscount(2, 100, 200));
    Assert.isNull(LOBA_PR_CriarPropostaNegocio.derivedDiscount(0, 100, 0));
    Assert.isNull(LOBA_PR_CriarPropostaNegocio.derivedDiscount(2, 0, 0));
    Assert.isNull(LOBA_PR_CriarPropostaNegocio.derivedDiscount(2, 100, null));
  }

  @IsTest
  static void shouldReviewFromTheDealsLines_WhenNoProductsAreNamed() {
    twoLines();
    Opportunity deal = [
      SELECT Amount
      FROM Opportunity
      WHERE Id = :dealId()
    ];

    LOBA_PR_CriarProposta.Response response = review(null);

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(response.pedido != '');
    String text = response.resumo;
    Assert.isTrue(text.contains(System.Label.LOBA_PR_CriarProposta_NegocioIntro));
    Assert.isTrue(
      text.indexOf(LOBA_PR_CriarPropostaTestHelp.PRODUCT_B) <
      text.indexOf(LOBA_PR_CriarPropostaTestHelp.PRODUCT_A),
      'the deal\'s order (sort order) is kept: ' + text
    );
    Assert.isTrue(text.contains('2 × ' + LOBA_PR_CriarPropostaTestHelp.PRODUCT_B));
    Assert.isTrue(text.contains('3 × ' + LOBA_PR_CriarPropostaTestHelp.PRODUCT_A));
    Assert.isTrue(text.contains(LOBA_PR_LinhasPedido.money(200)), text);
    Assert.isTrue(
      text.contains(
        String.format(
          System.Label.LOBA_PR_CriarProposta_NegocioTabela,
          new List<String>{ LOBA_PR_LinhasPedido.money(250.5) }
        )
      ),
      'a price that is not the list price shows both: ' + text
    );
    Assert.isTrue(
      text.contains(
        String.format(
          System.Label.LOBA_PR_LinhasPedido_Desconto,
          new List<String>{ '10' }
        )
      )
    );
    Assert.isTrue(
      text.contains(
        String.format(
          System.Label.LOBA_PR_CriarProposta_NegocioTotal,
          new List<String>{ LOBA_PR_LinhasPedido.money(660) }
        )
      ),
      text
    );
    if (hasDiscountField()) {
      Assert.areEqual(660, deal.Amount, 'the total is the product total of the deal');
    }
    Assert.isFalse(
      text.contains(
        System.Label.LOBA_PR_LinhasPedido_Total.substringBefore('{0}')
      )
    );
  }

  @IsTest
  static void shouldCreateTheQuoteWithTheDealsLines_WhenTheReviewIsSaved() {
    twoLines();
    Map<String, OpportunityLineItem> byProduct = new Map<String, OpportunityLineItem>();
    for (OpportunityLineItem item : [
      SELECT Id, Product2.Name
      FROM OpportunityLineItem
      WHERE OpportunityId = :dealId()
    ]) {
      byProduct.put(item.Product2.Name, item);
    }
    Boolean canLink = Schema.SObjectType.QuoteLineItem.fields.OpportunityLineItemId.isCreateable();

    List<QuoteLineItem> lines = savedLines(review(null).pedido);

    Assert.areEqual(2, lines.size());
    QuoteLineItem a = lines[0];
    QuoteLineItem b = lines[1];
    Assert.areEqual(LOBA_PR_CriarPropostaTestHelp.PRODUCT_A, a.Product2.Name);
    Assert.areEqual(3, a.Quantity);
    Assert.areEqual(100, a.UnitPrice);
    Assert.isNull(a.Discount);
    Assert.isNull(a.Description);
    Assert.areEqual(
      LOBA_PR_CriarPropostaTestHelp.entry(LOBA_PR_CriarPropostaTestHelp.PRODUCT_A).Id,
      a.PricebookEntryId
    );
    Assert.areEqual(2, b.Quantity);
    Assert.areEqual(200, b.UnitPrice, 'the deal line\'s price, not the list price');
    Assert.areEqual(10, b.Discount);
    Assert.areEqual('Nota B', b.Description);
    Assert.areEqual(
      LOBA_PR_CriarPropostaTestHelp.entry(LOBA_PR_CriarPropostaTestHelp.PRODUCT_B).Id,
      b.PricebookEntryId
    );
    if (canLink) {
      Assert.areEqual(
        byProduct.get(LOBA_PR_CriarPropostaTestHelp.PRODUCT_A).Id,
        a.OpportunityLineItemId
      );
      Assert.areEqual(
        byProduct.get(LOBA_PR_CriarPropostaTestHelp.PRODUCT_B).Id,
        b.OpportunityLineItemId
      );
    } else {
      Assert.isNull(a.OpportunityLineItemId);
    }
  }

  @IsTest
  static void shouldGiveTheSameQuoteTotalAsTheDeal_WhenTheLinesCarryDiscounts() {
    twoLines();

    LOBA_PR_CriarProposta.Response saved = LOBA_PR_CriarPropostaTestHelp.save(
      review(null).pedido
    );

    Assert.isTrue(saved.sucesso, '' + saved.erro);
    Quote created = [
      SELECT TotalPrice
      FROM Quote
      WHERE Id = :saved.propostaId
    ];
    Assert.areEqual(660, created.TotalPrice);
    if (hasDiscountField()) {
      Assert.areEqual(
        [SELECT Amount FROM Opportunity WHERE Id = :dealId()].Amount,
        created.TotalPrice
      );
    }
  }

  @IsTest
  static void shouldReadTheDiscountField_WhenTheOrgHasOneAndTheUserCanRead() {
    if (!hasDiscountField()) {
      return; // The scratch org has no Discount on deal lines: the derived path is what the other tests run.
    }
    twoLines();
    LOBA_PR_CriarPropostaNegocio.totalOverride.clear();

    LOBA_PR_CriarProposta.Response response = review(null);
    List<QuoteLineItem> lines = savedLines(response.pedido);

    Assert.isNull(lines[0].Discount);
    Assert.areEqual(10, lines[1].Discount);
  }

  @IsTest
  static void shouldKeepTheExactQuantity_WhenTheDealLineHasADecimalOne() {
    addLine(LOBA_PR_CriarPropostaTestHelp.PRODUCT_A, 2.5, 100, null, null, 1);

    List<QuoteLineItem> lines = savedLines(review(null).pedido);

    Assert.areEqual(1, lines.size());
    Assert.areEqual(2.5, lines[0].Quantity);
    Assert.areEqual(100, lines[0].UnitPrice);
  }

  @IsTest
  static void shouldNameAndSkipTheLine_WhenItsEntryIsInactive() {
    twoLines();
    PricebookEntry inactive = LOBA_PR_CriarPropostaTestHelp.entry(
      LOBA_PR_CriarPropostaTestHelp.PRODUCT_B
    );
    update new PricebookEntry(Id = inactive.Id, IsActive = false);

    LOBA_PR_CriarProposta.Response response = review(null);

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_CriarProposta_NegocioIgnoradas,
          new List<String>{ LOBA_PR_CriarPropostaTestHelp.PRODUCT_B }
        )
      ),
      response.resumo
    );
    Assert.isFalse(
      response.resumo.contains('2 × ' + LOBA_PR_CriarPropostaTestHelp.PRODUCT_B)
    );
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_CriarProposta_NegocioTotal,
          new List<String>{ LOBA_PR_LinhasPedido.money(300) }
        )
      ),
      response.resumo
    );
    List<QuoteLineItem> lines = savedLines(response.pedido);
    Assert.areEqual(1, lines.size());
    Assert.areEqual(LOBA_PR_CriarPropostaTestHelp.PRODUCT_A, lines[0].Product2.Name);
  }

  @IsTest
  static void shouldRefuseWithoutAToken_WhenNoDealLineCanGo() {
    twoLines();
    List<PricebookEntry> entries = new List<PricebookEntry>();
    for (PricebookEntry entry : [
      SELECT Id
      FROM PricebookEntry
      WHERE Product2.Name LIKE 'Produto Criar%'
    ]) {
      entries.add(new PricebookEntry(Id = entry.Id, IsActive = false));
    }
    update entries;

    LOBA_PR_CriarProposta.Response response = review(null);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_CriarProposta_NegocioNenhuma,
        new List<String>{
          LOBA_PR_CriarPropostaTestHelp.PRODUCT_B +
          '; ' +
          LOBA_PR_CriarPropostaTestHelp.PRODUCT_A
        }
      ),
      response.erro
    );
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldRefuseWithoutAToken_WhenTheDealHasMoreLinesThanTheLimit() {
    Id deal = dealId();
    Id entryId = LOBA_PR_CriarPropostaTestHelp.entry(
        LOBA_PR_CriarPropostaTestHelp.PRODUCT_A
      )
      .Id;
    List<OpportunityLineItem> items = new List<OpportunityLineItem>();
    for (Integer i = 0; i <= LOBA_PR_CriarPropostaNegocio.MAX_LINES; i++) {
      items.add(
        new OpportunityLineItem(
          OpportunityId = deal,
          PricebookEntryId = entryId,
          Quantity = 1,
          UnitPrice = 100
        )
      );
    }
    insert items;

    LOBA_PR_CriarProposta.Response response = review(null);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_CriarProposta_NegocioMuitas,
        new List<String>{
          String.valueOf(LOBA_PR_CriarPropostaNegocio.MAX_LINES)
        }
      ),
      response.erro
    );
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldNotSave_WhenTheDealWasChangedSinceTheReviewOfItsLines() {
    twoLines();
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(review(null).pedido);
    String stale = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.CRIAR,
      parts.registo,
      parts.visto.addMinutes(-5),
      parts.carga
    );

    LOBA_PR_CriarProposta.Response saved = LOBA_PR_CriarPropostaTestHelp.save(
      stale
    );

    Assert.isFalse(saved.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_CHANGED, saved.erro);
    Assert.areEqual(0, [SELECT COUNT() FROM Quote]);
  }

  @IsTest
  static void shouldStillAskForTheProducts_WhenTheDealHasNone() {
    LOBA_PR_CriarProposta.Response response = review('');

    Assert.isFalse(response.sucesso);
    Assert.areEqual(System.Label.LOBA_PR_CriarProposta_SemLinhas, response.erro);
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldUseOnlyTheNamedProducts_WhenTheDealHasProductsAndLinesAreGiven() {
    twoLines();

    LOBA_PR_CriarProposta.Response response = review('1 Produto Criar A');

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isFalse(
      response.resumo.contains(System.Label.LOBA_PR_CriarProposta_NegocioIntro)
    );
    Assert.isFalse(response.resumo.contains(LOBA_PR_CriarPropostaTestHelp.PRODUCT_B));
    List<QuoteLineItem> lines = savedLines(response.pedido);
    Assert.areEqual(1, lines.size());
    Assert.areEqual(100, lines[0].UnitPrice, 'the list price, as before');
    Assert.areEqual(1, lines[0].Quantity);
    Assert.isNull(lines[0].OpportunityLineItemId);
  }

  @IsTest
  static void shouldApplyTheProposalDiscountToTheLinesWithNone_WhenNoProductsAreNamed() {
    twoLines();
    LOBA_PR_CriarProposta.Request request = LOBA_PR_CriarPropostaTestHelp.request(
      'rever',
      LOBA_PR_CriarPropostaTestHelp.DEAL,
      null
    );
    request.desconto = '4';

    List<QuoteLineItem> lines = savedLines(
      LOBA_PR_CriarPropostaTestHelp.token(request)
    );

    Assert.areEqual(4, lines[0].Discount, 'the line without a discount of its own');
    Assert.areEqual(10, lines[1].Discount, 'the line keeps its own');
  }
}
