/**
 * Tests for LOBA_PR_ProdutosRegras: the pros and cons of a catalogue product against a deal's kitchen. Pure rules: the
 * products and facts are built in memory, on a fixed day.
 * Clone of LOBA_ProdutosRegrasTest (Quotation Manager v28), 2026-11-18.
 */
@IsTest
private class LOBA_PR_ProdutosRegrasTest {
  private static final Date TODAY = Date.newInstance(2026, 10, 20);

  // ─── (a) meals per day ───────────────────────────────────────────────

  @IsTest
  static void shouldBePro_WhenMealsFitTheRange() {
    LOBA_PR_ProdutosRegras.Evaluation result = evaluate(oven(), kitchen(300));

    Assert.isTrue(
      result.pros.contains(
        'serve 150 a 400 refeições/dia; a cozinha prevê 300'
      ),
      String.valueOf(result.pros)
    );
  }

  @IsTest
  static void shouldBeCon_WhenKitchenNeedsMoreMealsThanTheMaximum() {
    LOBA_PR_ProdutosRegras.Evaluation result = evaluate(oven(), kitchen(600));

    Assert.isTrue(
      result.cons.contains(
        'fica curto: serve até 400 refeições/dia e a cozinha prevê 600'
      ),
      String.valueOf(result.cons)
    );
  }

  @IsTest
  static void shouldBeCon_WhenKitchenNeedsFewerMealsThanTheMinimum() {
    LOBA_PR_ProdutosRegras.Evaluation result = evaluate(oven(), kitchen(80));

    Assert.isTrue(
      result.cons.contains(
        'sobredimensionado: pensado a partir de 150 refeições/dia e a cozinha prevê 80'
      ),
      String.valueOf(result.cons)
    );
  }

  // ─── (b) energy, (c) power ───────────────────────────────────────────

  @IsTest
  static void shouldBeCon_WhenGasProductMeetsElectricKitchen() {
    Product2 product = oven();
    product.LOBA_Energia__c = 'Gas';
    LOBA_PR_ProdutosRegras.Facts facts = kitchen(300);
    facts.energy = 'Eletrica';

    LOBA_PR_ProdutosRegras.Evaluation result = evaluate(product, facts);

    Assert.isTrue(
      result.cons.contains('precisa de gás e a cozinha é elétrica'),
      String.valueOf(result.cons)
    );
  }

  @IsTest
  static void shouldIgnoreKitchenEnergy_ForEquipmentThatIsNotCooking() {
    Product2 dishwasher = oven();
    dishwasher.Family = 'Lavagem';
    LOBA_PR_ProdutosRegras.Facts gasKitchen = kitchen(300);
    gasKitchen.energy = 'Gas';

    LOBA_PR_ProdutosRegras.Evaluation result = evaluate(dishwasher, gasKitchen);

    for (String con : result.cons) {
      Assert.isFalse(con.contains('a cozinha é'), 'No energy con: ' + con);
    }
  }

  @IsTest
  static void shouldBePro_WhenKitchenHasBothEnergies() {
    LOBA_PR_ProdutosRegras.Facts facts = kitchen(300);
    facts.energy = 'Mista';

    LOBA_PR_ProdutosRegras.Evaluation result = evaluate(oven(), facts);

    Assert.isTrue(
      result.pros.contains('elétrico; a cozinha tem gás e eletricidade'),
      String.valueOf(result.pros)
    );
  }

  @IsTest
  static void shouldCompareKw_WithPowerAvailable() {
    LOBA_PR_ProdutosRegras.Facts facts = kitchen(300);
    facts.availableKw = 40;
    Product2 strong = oven();
    strong.LOBA_Potencia_kW__c = 45;

    Assert.isTrue(
      evaluate(oven(), facts)
        .pros.contains('pede 18,9 kW, dentro dos 40 kW disponíveis'),
      'Within'
    );
    Assert.isTrue(
      evaluate(strong, facts)
        .cons.contains('pede 45 kW e só há 40 kW disponíveis'),
      'Above'
    );
  }

  // ─── (d) delivery ────────────────────────────────────────────────────

  @IsTest
  static void shouldCompareDelivery_WithOpening() {
    LOBA_PR_ProdutosRegras.Facts facts = kitchen(300);
    facts.openingDate = TODAY.addDays(20);
    Product2 slow = oven();
    slow.LOBA_Prazo_Entrega_Dias__c = 45;
    Product2 quick = oven();
    quick.LOBA_Prazo_Entrega_Dias__c = 10;

    Assert.isTrue(
      evaluate(quick, facts)
        .pros.contains('entrega em 10 dias, antes da abertura a 09/11/2026'),
      String.valueOf(evaluate(quick, facts).pros)
    );
    Assert.isTrue(
      evaluate(slow, facts)
        .cons.contains(
          'entrega em 45 dias, a 04/12/2026, depois da abertura a 09/11/2026'
        ),
      String.valueOf(evaluate(slow, facts).cons)
    );
  }

  @IsTest
  static void shouldUseHighSeason_WhenNoOpening() {
    LOBA_PR_ProdutosRegras.Facts facts = kitchen(300);
    facts.daysToHighSeason = 60;

    LOBA_PR_ProdutosRegras.Evaluation result = evaluate(oven(), facts);

    Assert.isTrue(
      result.pros.contains(
        'entrega em 30 dias, antes da época alta, a 19/12/2026'
      ),
      String.valueOf(result.pros)
    );
  }

  // ─── (e) type, (f) range ─────────────────────────────────────────────

  @IsTest
  static void shouldCheckEstablishmentTypeAndRange() {
    LOBA_PR_ProdutosRegras.Facts cafe = kitchen(300);
    cafe.establishmentType = 'Cafe';
    cafe.potential = 'C';

    LOBA_PR_ProdutosRegras.Evaluation result = evaluate(oven(), cafe);

    Assert.isTrue(
      result.cons.contains('não é dos indicados para Café'),
      String.valueOf(result.cons)
    );
    Assert.isTrue(
      result.cons.contains('gama Premium fora do Potencial C'),
      String.valueOf(result.cons)
    );
    Assert.isTrue(
      evaluate(oven(), kitchen(300))
        .pros.contains('gama Premium, à medida do Potencial A'),
      'Range within the Potencial'
    );
  }

  // ─── (g) efficiency, (h) warranty, (i) noise ─────────────────────────

  @IsTest
  static void shouldSayNothing_ForMiddleEfficiencyWarrantyAndNoise() {
    Product2 middle = oven();
    middle.LOBA_Eficiencia_Energetica__c = 'Media';
    middle.LOBA_Garantia_Anos__c = 2;
    middle.LOBA_Ruido_dB__c = 58;

    LOBA_PR_ProdutosRegras.Evaluation result = evaluate(middle, null);

    Assert.isTrue(result.pros.isEmpty(), String.valueOf(result.pros));
    Assert.isTrue(result.cons.isEmpty(), String.valueOf(result.cons));
  }

  @IsTest
  static void shouldFlagLowEfficiencyShortWarrantyAndNoiseInFrontOfClients() {
    Product2 weak = oven();
    weak.LOBA_Eficiencia_Energetica__c = 'Baixa';
    weak.LOBA_Garantia_Anos__c = 1;
    weak.LOBA_Ruido_dB__c = 72;
    LOBA_PR_ProdutosRegras.Facts bar = kitchen(300);
    bar.establishmentType = 'Bar';

    LOBA_PR_ProdutosRegras.Evaluation result = evaluate(weak, bar);

    Assert.isTrue(
      result.cons.contains('eficiência energética baixa'),
      'Efficiency'
    );
    Assert.isTrue(result.cons.contains('garantia de só 1 ano'), 'Warranty');
    Assert.isTrue(
      result.cons.contains('ruidoso (72 dB) numa sala com clientes'),
      String.valueOf(result.cons)
    );
  }

  @IsTest
  static void shouldUseOnlyProductRules_WithoutDeal() {
    LOBA_PR_ProdutosRegras.Evaluation result = evaluate(oven(), null);

    Assert.areEqual(
      new List<String>{
        'eficiência energética alta',
        'garantia de 3 anos',
        'silencioso (45 dB)'
      },
      result.pros,
      'Only efficiency, warranty and noise'
    );
    Assert.isTrue(result.cons.isEmpty(), String.valueOf(result.cons));
  }

  // ─── Order and text ──────────────────────────────────────────────────

  @IsTest
  static void shouldSortFewestConsFirst_ThenMostPros() {
    Product2 good = oven();
    good.ProductCode = 'LOBA-T-02';
    Product2 weak = oven();
    weak.ProductCode = 'LOBA-T-01';
    weak.LOBA_Garantia_Anos__c = 1;
    List<LOBA_PR_ProdutosRegras.Evaluation> evaluations = new List<LOBA_PR_ProdutosRegras.Evaluation>{
      evaluate(weak, null),
      evaluate(good, null)
    };

    evaluations.sort();

    Assert.areEqual(
      'LOBA-T-02',
      evaluations[0].product.ProductCode,
      'No cons first'
    );
  }

  @IsTest
  static void shouldWriteSpecs_WithoutPrice() {
    String specs = LOBA_PR_ProdutosRegras.specs(oven());

    Assert.areEqual(
      'Confeção · Premium · 10 tabuleiros GN 1/1 · elétrica · 18,9 kW · 150 a 400 refeições/dia · 0,8 m² · ' +
      'entrega em 30 dias · eficiência alta · garantia 3 anos · 45 dB · indicado para Hotel, Restaurante',
      specs,
      'Specs line'
    );
    Assert.isFalse(specs.contains('€'), 'No price');
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static LOBA_PR_ProdutosRegras.Evaluation evaluate(
    Product2 product,
    LOBA_PR_ProdutosRegras.Facts facts
  ) {
    return LOBA_PR_ProdutosRegras.evaluate(product, facts, TODAY);
  }

  private static Product2 oven() {
    return new Product2(
      Name = 'Forno de teste',
      ProductCode = 'LOBA-T-01',
      Family = 'Confecao',
      LOBA_Gama__c = 'Premium',
      LOBA_Capacidade__c = '10 tabuleiros GN 1/1',
      LOBA_Energia__c = 'Eletrica',
      LOBA_Potencia_kW__c = 18.9,
      LOBA_Refeicoes_Dia_Min__c = 150,
      LOBA_Refeicoes_Dia_Max__c = 400,
      LOBA_Area_Ocupada_m2__c = 0.8,
      LOBA_Prazo_Entrega_Dias__c = 30,
      LOBA_Eficiencia_Energetica__c = 'Alta',
      LOBA_Garantia_Anos__c = 3,
      LOBA_Ruido_dB__c = 45,
      LOBA_Tipos_Plausiveis__c = 'Hotel;Restaurante'
    );
  }

  /** An electric restaurant kitchen of Potencial A with no opening date. */
  private static LOBA_PR_ProdutosRegras.Facts kitchen(Integer meals) {
    LOBA_PR_ProdutosRegras.Facts facts = new LOBA_PR_ProdutosRegras.Facts();
    facts.dealName = 'Restaurante Teste · Projeto de cozinha';
    facts.energy = 'Eletrica';
    facts.mealsPerDay = meals;
    facts.establishmentType = 'Restaurante';
    facts.potential = 'A';
    return facts;
  }
}
