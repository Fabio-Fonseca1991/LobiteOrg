/**
 * Tests for LOBA_PR_CorresponderProdutos: a requirement in the RFP's or the rep's words to one catalogue product.
 * Clone of LOBA_CorresponderProdutosTest (Quotation Manager v28), 2026-11-18.
 */
@IsTest
private class LOBA_PR_CorresponderProdutosTest {
  @TestSetup
  static void setup() {
    LOBA_PR_TestDataPropostas.createCatalogue();
  }

  @IsTest
  static void shouldMatchFiveAndMissTheHood_WhenRuralNeeds() {
    List<PricebookEntry> catalogue = catalogue();
    LOBA_PR_ProdutosRegras.Facts kitchen = kitchen('Eletrica', 220);
    List<String> expected = new List<String>{
      'LOBA-CF-02',
      'LOBA-CF-06',
      'LOBA-FR-04',
      'LOBA-LV-03',
      'LOBA-AT-02',
      null
    };
    List<LOBA_PR_Necessidades.Requisito> needs = LOBA_PR_Necessidades.parse(
      '1. forno combinado elétrico 10 GN · 1 · RFP\n2. placa de indução 4 zonas · 1 · RFP\n' +
        '3. abatedor de temperatura · 1 · RFP\n4. máquina de lavar louça de capota · 1 · RFP\n' +
        '5. contrato de assistência 24 h 2 visitas · 1 · RFP\n6. extração de fumos hotte 3 m · 1 · RFP'
    );

    for (Integer i = 0; i < needs.size(); i++) {
      LOBA_PR_CorresponderProdutos.Resultado found = LOBA_PR_CorresponderProdutos.match(
        needs[i],
        catalogue,
        kitchen,
        Date.today()
      );
      Assert.areEqual(expected[i], found.produto?.ProductCode, needs[i].funcao);
    }
    LOBA_PR_CorresponderProdutos.Resultado hood = LOBA_PR_CorresponderProdutos.match(
      needs[5],
      catalogue,
      kitchen,
      Date.today()
    );
    Assert.areEqual('sem produto no catálogo', hood.motivo, 'Why');
  }

  @IsTest
  static void shouldMatchTheRfpWording_WhenItAddsWordsNoProductHas() {
    List<PricebookEntry> catalogue = catalogue();
    LOBA_PR_ProdutosRegras.Facts kitchen = kitchen('Eletrica', 220);
    // As the published agent wrote the Vila Galé needs (2026-10-26): the blast chiller was «sem produto».
    Map<String, String> expected = new Map<String, String>{
      'abatedor de temperatura, com registo HACCP' => 'LOBA-FR-04',
      'placa de indução de 4 zonas para a linha quente' => 'LOBA-CF-06',
      'contrato de assistência técnica (24h, 2 visitas/ano)' => 'LOBA-AT-02',
      'sistema de extração e tratamento de fumos (hotte 3 m, filtros e motor, instalação)' => null
    };

    for (String function : expected.keySet()) {
      Assert.areEqual(
        expected.get(function),
        LOBA_PR_CorresponderProdutos.match(
            need(function),
            catalogue,
            kitchen,
            Date.today()
          )
          .produto
          ?.ProductCode,
        function
      );
    }
  }

  @IsTest
  static void shouldIgnoreTheTipoFilter_WhenRequirementIsExplicit() {
    Product2 oven = [SELECT Id FROM Product2 WHERE ProductCode = 'LOBA-CF-02'];
    oven.LOBA_Tipos_Plausiveis__c = 'Hotel;Pousada;Restaurante';
    update oven;
    LOBA_PR_ProdutosRegras.Facts kitchen = kitchen('Eletrica', 220);
    kitchen.establishmentType = 'Hotel rural';

    LOBA_PR_CorresponderProdutos.Resultado found = LOBA_PR_CorresponderProdutos.match(
      need('forno combinado elétrico 10 GN'),
      catalogue(),
      kitchen,
      Date.today()
    );

    Assert.areEqual(
      'LOBA-CF-02',
      found.produto.ProductCode,
      'The RFP asks for it'
    );
  }

  @IsTest
  static void shouldPreferElectric_WhenKitchenIsElectricAndEnergyNotSaid() {
    LOBA_PR_CorresponderProdutos.Resultado found = LOBA_PR_CorresponderProdutos.match(
      need('forno combinado 10 GN'),
      catalogue(),
      kitchen('Eletrica', 220),
      Date.today()
    );

    Assert.areEqual('LOBA-CF-02', found.produto.ProductCode, 'Electric first');
    Assert.areEqual(
      'LOBA-CF-03',
      found.alternativas[0].ProductCode,
      'Gas as the alternative'
    );
  }

  @IsTest
  static void shouldKeepTheRepsGasChoice_WhenHeAsksForGas() {
    LOBA_PR_CorresponderProdutos.Resultado found = LOBA_PR_CorresponderProdutos.match(
      need('forno combinado 10 GN a gás'),
      catalogue(),
      kitchen('Eletrica', 220),
      Date.today()
    );

    Assert.areEqual(
      'LOBA-CF-03',
      found.produto.ProductCode,
      'His choice stays'
    );
  }

  @IsTest
  static void shouldOfferNoCheaper_WhenTheSmallerOvenFallsShort() {
    PricebookEntry big = entry('LOBA-CF-02');

    LOBA_PR_CorresponderProdutos.Alternativa cheaper = LOBA_PR_CorresponderProdutos.alternativa(
      big,
      catalogue(),
      kitchen('Eletrica', 220)
    );

    Assert.isNull(cheaper.produto, 'The 6 GN oven serves up to 150 meals');
  }

  @IsTest
  static void shouldOfferCheaperWithDifferencesInNumbers_WhenItServesTheMeals() {
    LOBA_PR_CorresponderProdutos.Alternativa cheaper = LOBA_PR_CorresponderProdutos.alternativa(
      entry('LOBA-CF-02'),
      catalogue(),
      kitchen('Eletrica', 100)
    );

    Assert.areEqual(
      'LOBA-CF-01',
      cheaper.produto.ProductCode,
      'Cheaper, same function and energy'
    );
    Assert.isTrue(cheaper.diferencas.contains('−5 900 €'), cheaper.diferencas);
    Assert.isTrue(
      cheaper.diferencas.contains('até 150 vs 400 refeições/dia'),
      cheaper.diferencas
    );
    Assert.isFalse(
      cheaper.diferencas.containsIgnoreCase('idêntic'),
      cheaper.diferencas
    );
  }

  private static List<PricebookEntry> catalogue() {
    return LOBA_PR_PropostaSelector.selectCatalogue(
      Test.getStandardPricebookId()
    );
  }

  private static PricebookEntry entry(String code) {
    for (PricebookEntry e : catalogue()) {
      if (e.Product2.ProductCode == code) {
        return e;
      }
    }
    return null;
  }

  private static LOBA_PR_Necessidades.Requisito need(String function) {
    return LOBA_PR_Necessidades.parse('1. ' + function + ' · 1 · RFP')[0];
  }

  private static LOBA_PR_ProdutosRegras.Facts kitchen(
    String energy,
    Integer meals
  ) {
    LOBA_PR_ProdutosRegras.Facts facts = new LOBA_PR_ProdutosRegras.Facts();
    facts.dealName = 'Teste';
    facts.energy = energy;
    facts.mealsPerDay = meals;
    facts.availableKw = 60;
    return facts;
  }
}
