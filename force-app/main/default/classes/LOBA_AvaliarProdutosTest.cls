/**
 * Tests for the agent action "LOBA Avaliar produtos". On the showcases, the setup adds two catalogue products: an
 * electric oven that fits the Role-play kitchen (electric, 200 meals a day, a restaurant, opening in 166 days) and a
 * gas oven that doesn't (gas, a hotel product, delivered after the opening, 1-year warranty, loud); a restaurant
 * dishwasher and a consumable, for the suggestions made from the deal alone.
 */
@IsTest
private class LOBA_AvaliarProdutosTest {
  private static final String FITS = 'LOBA-T-01';
  private static final String MISFITS = 'LOBA-T-02';
  private static final String DISHWASHER = 'LOBA-T-03';
  private static final String CONSUMABLE = 'LOBA-T-04';

  @TestSetup
  static void setup() {
    LOBA_TestDataFactory.createShowcases();
    insert new List<Product2>{
      new Product2(
        Name = 'Forno de teste elétrico',
        ProductCode = FITS,
        Family = 'Confecao',
        IsActive = true,
        LOBA_Gama__c = 'Essencial',
        LOBA_Energia__c = 'Eletrica',
        LOBA_Potencia_kW__c = 10,
        LOBA_Refeicoes_Dia_Min__c = 50,
        LOBA_Refeicoes_Dia_Max__c = 300,
        LOBA_Prazo_Entrega_Dias__c = 10,
        LOBA_Eficiencia_Energetica__c = 'Alta',
        LOBA_Garantia_Anos__c = 3,
        LOBA_Ruido_dB__c = 45,
        LOBA_Tipos_Plausiveis__c = 'Restaurante'
      ),
      new Product2(
        Name = 'Forno de teste a gás',
        ProductCode = MISFITS,
        Family = 'Confecao',
        IsActive = true,
        LOBA_Gama__c = 'Premium',
        LOBA_Energia__c = 'Gas',
        LOBA_Refeicoes_Dia_Min__c = 150,
        LOBA_Refeicoes_Dia_Max__c = 400,
        LOBA_Prazo_Entrega_Dias__c = 400,
        LOBA_Eficiencia_Energetica__c = 'Media',
        LOBA_Garantia_Anos__c = 1,
        LOBA_Ruido_dB__c = 70,
        LOBA_Tipos_Plausiveis__c = 'Hotel'
      ),
      new Product2(
        Name = 'Máquina de lavar de teste',
        ProductCode = DISHWASHER,
        Family = 'Lavagem',
        IsActive = true,
        LOBA_Gama__c = 'Essencial',
        LOBA_Energia__c = 'Eletrica',
        LOBA_Refeicoes_Dia_Min__c = 20,
        LOBA_Refeicoes_Dia_Max__c = 250,
        LOBA_Prazo_Entrega_Dias__c = 7,
        LOBA_Tipos_Plausiveis__c = 'Restaurante'
      ),
      new Product2(
        Name = 'Detergente de teste',
        ProductCode = CONSUMABLE,
        Family = 'Consumiveis',
        IsActive = true,
        LOBA_Energia__c = 'Nao aplicavel',
        LOBA_Tipos_Plausiveis__c = 'Restaurante;Hotel'
      )
    };
  }

  // ─── Finding products by family or by the words of their name ────────

  @IsTest
  static void shouldFindAFamily_ByItsName() {
    LOBA_AvaliarProdutos.Response response = evaluate('Lavagem', null);

    Assert.isTrue(response.sucesso, 'Found: ' + response.erro);
    Assert.isTrue(
      response.avaliacao.contains('(' + DISHWASHER + ')'),
      response.avaliacao
    );
    Assert.areEqual(
      1,
      response.registos.size(),
      'Only that family: ' + response.avaliacao
    );
  }

  @IsTest
  static void shouldFindProducts_ByPluralWordsOfTheirName() {
    LOBA_AvaliarProdutos.Response response = evaluate('fornos de teste', null);

    Assert.isTrue(response.sucesso, 'Found: ' + response.erro);
    Assert.areEqual(
      2,
      response.registos.size(),
      'Both ovens: ' + response.avaliacao
    );
  }

  @IsTest
  static void shouldTellProductsApart_ByTheirNumbers() {
    insert new List<Product2>{
      new Product2(
        Name = 'Forno combinado 6 GN 1/1',
        ProductCode = 'LOBA-T-06',
        Family = 'Confecao',
        IsActive = true
      ),
      new Product2(
        Name = 'Forno combinado 10 GN 1/1',
        ProductCode = 'LOBA-T-10',
        Family = 'Confecao',
        IsActive = true
      )
    };

    LOBA_AvaliarProdutos.Response response = evaluate(
      'forno combinado 6 GN',
      null
    );

    Assert.areEqual(
      1,
      response.registos.size(),
      'Only the 6 GN: ' + response.avaliacao
    );
    Assert.areEqual('LOBA-T-06', response.registos[0].ProductCode, 'The 6 GN');
  }

  @IsTest
  static void shouldFindAProduct_WhenItsNameHasPunctuationAfterTheWord() {
    insert new List<Product2>{
      new Product2(
        Name = 'Máquina de lavar louça de capota 50 × 50',
        ProductCode = 'LOBA-T-CP',
        Family = 'Lavagem',
        IsActive = true
      ),
      new Product2(
        Name = 'Máquina de lavar louça de túnel, 1 200 pratos/h',
        ProductCode = 'LOBA-T-TN',
        Family = 'Lavagem',
        IsActive = true
      )
    };

    LOBA_AvaliarProdutos.Response response = evaluate(
      'máquina de lavar de capota;máquina de lavar de túnel',
      null
    );

    Assert.isTrue(response.sucesso, 'Found: ' + response.erro);
    Assert.areEqual(
      2,
      response.registos.size(),
      'Both machines, the comma after «túnel» is not part of the word: ' +
      response.avaliacao
    );
  }

  // ─── Suggestions: no products named, only the deal ───────────────────

  @IsTest
  static void shouldSuggestFittingEquipmentOfEachFamily_ForAKitchenProject() {
    Test.startTest();
    LOBA_AvaliarProdutos.Response response = evaluate(
      null,
      LOBA_TestDataFactory.OPP_ROLEPLAY
    );
    Test.stopTest();

    Assert.isTrue(response.sucesso, 'Suggested: ' + response.erro);
    Assert.isTrue(
      response.avaliacao.contains('(' + FITS + ')'),
      response.avaliacao
    );
    Assert.isTrue(
      response.avaliacao.contains('(' + DISHWASHER + ')'),
      'Another family too: ' + response.avaliacao
    );
    Assert.isFalse(
      response.avaliacao.contains(MISFITS),
      'Not a restaurant product: ' + response.avaliacao
    );
    Assert.isFalse(
      response.avaliacao.contains(CONSUMABLE),
      'Equipment only: ' + response.avaliacao
    );
    Assert.areEqual(2, response.registos.size(), 'A card per product');
  }

  @IsTest
  static void shouldSuggestOnlyTheFamilyToReplace_ForAReplacementDeal() {
    LOBA_AvaliarProdutos.Response response = evaluate(
      '',
      LOBA_TestDataFactory.OPP_COMERCIAL
    );

    Assert.isTrue(response.sucesso, 'Suggested: ' + response.erro);
    List<String> lines = response.avaliacao.split('\n');
    Assert.areEqual(
      2,
      lines.size(),
      'Only the hotel cooking product: ' + response.avaliacao
    );
    Assert.isTrue(lines[1].contains('(' + MISFITS + ')'), lines[1]);
  }

  @IsTest
  static void shouldPutBestFitFirst_WhenComparedWithADeal() {
    Test.startTest();
    LOBA_AvaliarProdutos.Response response = evaluate(
      MISFITS + '; ' + FITS,
      LOBA_TestDataFactory.OPP_ROLEPLAY
    );
    Test.stopTest();

    Assert.isTrue(response.sucesso, 'Evaluated: ' + response.erro);
    List<String> lines = response.avaliacao.split('\n');
    Assert.areEqual(3, lines.size(), response.avaliacao);
    Assert.isTrue(
      lines[0]
        .startsWith('AVALIAÇÃO para ' + LOBA_TestDataFactory.OPP_ROLEPLAY),
      lines[0]
    );
    Assert.isTrue(
      lines[1].startsWith('PRODUTO 1: Forno de teste elétrico (' + FITS + ')'),
      lines[1]
    );
    Assert.isTrue(
      lines[1]
        .contains(
          'prós: serve 50 a 300 refeições/dia; a cozinha prevê 200; elétrico, como a energia da cozinha (elétrica)'
        ),
      lines[1]
    );
    Assert.isTrue(lines[1].endsWith('| contras: nenhum'), lines[1]);
    Assert.isTrue(
      lines[2].startsWith('PRODUTO 2: Forno de teste a gás (' + MISFITS + ')'),
      lines[2]
    );
    Assert.isTrue(
      lines[2].contains('precisa de gás e a cozinha é elétrica'),
      lines[2]
    );
    Assert.isTrue(
      lines[2].contains('não é dos indicados para Restaurante'),
      lines[2]
    );
    Assert.isTrue(lines[2].contains('garantia de só 1 ano'), lines[2]);
    Assert.isFalse(response.avaliacao.contains('€'), 'Never prices');
  }

  @IsTest
  static void shouldCompareOnlyProducts_WithoutDeal() {
    LOBA_AvaliarProdutos.Response response = evaluate(
      FITS + ';' + MISFITS,
      null
    );

    Assert.isTrue(response.sucesso, 'Evaluated: ' + response.erro);
    Assert.isTrue(
      response.avaliacao.startsWith('AVALIAÇÃO dos produtos entre si'),
      response.avaliacao
    );
    Assert.isFalse(
      response.avaliacao.contains('refeições/dia; a cozinha'),
      'No kitchen rules'
    );
  }

  @IsTest
  static void shouldFindProducts_ByWordsOfTheirName() {
    LOBA_AvaliarProdutos.Response response = evaluate(
      'forno de teste a gas',
      null
    );

    Assert.isTrue(response.sucesso, 'Evaluated: ' + response.erro);
    Assert.areEqual(
      2,
      response.avaliacao.split('\n').size(),
      'Only the gas oven: ' + response.avaliacao
    );
  }

  @IsTest
  static void shouldAskForProducts_WhenBlank() {
    LOBA_AvaliarProdutos.Response response = evaluate(' ', null);

    Assert.isFalse(response.sucesso, 'Nothing to evaluate');
    Assert.areEqual(
      LOBA_AvaliarProdutos.ERROR_NO_PRODUCTS,
      response.erro,
      'Asks for products'
    );
  }

  @IsTest
  static void shouldSayNotFound_WhenNoProductMatches() {
    LOBA_AvaliarProdutos.Response response = evaluate('LOBA-XX-99', null);

    Assert.isFalse(response.sucesso, 'Not found');
    Assert.isTrue(
      response.erro.startsWith(LOBA_AvaliarProdutos.ERROR_NOT_FOUND),
      response.erro
    );
  }

  @IsTest
  static void shouldSayDealNotFound_WhenNameMatchesNothing() {
    LOBA_AvaliarProdutos.Response response = evaluate(
      FITS,
      'Oportunidade Inexistente'
    );

    Assert.isFalse(response.sucesso, 'Deal not found');
    Assert.isTrue(
      response.erro.startsWith(LOBA_AvaliarProdutos.ERROR_DEAL_NOT_FOUND),
      response.erro
    );
  }

  @IsTest
  static void shouldGrantTheAction_ThroughThePermissionSet() {
    Id actionClassId = [
      SELECT Id
      FROM ApexClass
      WHERE Name = 'LOBA_AvaliarProdutos'
      LIMIT 1
    ]
    .Id;
    Integer access = [
      SELECT COUNT()
      FROM SetupEntityAccess
      WHERE
        Parent.Name = 'LOBA_Agentes_Vendas'
        AND SetupEntityId = :actionClassId
    ];

    Assert.areEqual(1, access, 'Reps can run the action');
  }

  private static LOBA_AvaliarProdutos.Response evaluate(
    String products,
    String deal
  ) {
    LOBA_AvaliarProdutos.Request request = new LOBA_AvaliarProdutos.Request();
    request.produtos = products;
    request.oportunidade = deal;
    return LOBA_AvaliarProdutos.avaliar(
      new List<LOBA_AvaliarProdutos.Request>{ request }
    )[0];
  }
}
