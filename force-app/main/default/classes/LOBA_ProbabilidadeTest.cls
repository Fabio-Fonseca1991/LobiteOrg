/**
 * Tests for the probability of success (LOBA_Probabilidade) on in-memory contexts, with the LOBA stage
 * probabilities fixed in the test.
 */
@IsTest
private class LOBA_ProbabilidadeTest {
  private static final Map<String, Decimal> STAGES = new Map<String, Decimal>{
    'Qualificação' => 10,
    'Levantamento técnico' => 25,
    'Proposta' => 50,
    'Renovação' => 60,
    'Negociação' => 75
  };

  @IsTest
  static void shouldUseStageProbability_WhenFewerThanFiveSimilarClosed() {
    LOBA_OpportunityContext context = context('Proposta', 'C');
    context.similarDeals = similar(4, 1);

    LOBA_Probabilidade.Result result = estimate(context, null);

    Assert.areEqual(50, result.percent, 'Stage only');
    Assert.areEqual(
      'Base 50 %: fase Proposta (menos de 5 semelhantes fechadas)',
      result.factors[0],
      'Base explained'
    );
  }

  @IsTest
  static void shouldAverageWithSimilarWinRate_WhenFiveOrMoreClosed() {
    LOBA_OpportunityContext context = context('Proposta', 'C');
    context.similarDeals = similar(5, 1);

    LOBA_Probabilidade.Result result = estimate(context, null);

    Assert.areEqual(35, result.percent, '(50 + 20) / 2');
    Assert.areEqual(
      'Base 35 %: fase Proposta 50 % e semelhantes 20 % (1 de 5 ganhas)',
      result.factors[0],
      'Base explained'
    );
  }

  @IsTest
  static void shouldAddPoints_ByPotential() {
    Assert.areEqual(
      60,
      estimate(context('Proposta', 'A'), null).percent,
      'A +10'
    );
    Assert.areEqual(
      55,
      estimate(context('Proposta', 'B'), null).percent,
      'B +5'
    );
    Assert.areEqual(
      50,
      estimate(context('Proposta', 'C'), null).percent,
      'C +0'
    );
  }

  @IsTest
  static void shouldAddPoints_WhenBoughtInTheLastYear() {
    LOBA_OpportunityContext context = context('Proposta', 'C');
    addPurchase(context, false);

    LOBA_Probabilidade.Result result = estimate(context, null);

    Assert.areEqual(60, result.percent, '+10');
    Assert.isTrue(
      result.factors.contains('+10 comprou nos últimos 12 meses'),
      String.join(result.factors, ' | ')
    );
  }

  @IsTest
  static void shouldAddMorePoints_WhenBoughtTheSameFamily() {
    LOBA_OpportunityContext context = context('Proposta', 'C');
    context.equipmentFamily = 'Confeção';
    addPurchase(context, true);

    LOBA_Probabilidade.Result result = estimate(context, null);

    Assert.areEqual(65, result.percent, '+10 +5');
    Assert.isTrue(
      result.factors.contains('+5 comprou a mesma família (Confeção)'),
      String.join(result.factors, ' | ')
    );
  }

  @IsTest
  static void shouldAddPoints_WhenOpeningIsOutsideHighSeason() {
    LOBA_OpportunityContext context = context('Levantamento técnico', 'C');
    context.highSeasonMonths = 'Maio;Junho;Julho;Agosto;Setembro';
    context.openingDate = Date.newInstance(2027, 3, 1);

    LOBA_Probabilidade.Result result = estimate(context, null);

    Assert.areEqual(30, result.percent, '25 +5');
    Assert.isTrue(
      result.factors.contains('+5 abertura a 01/03/2027, fora da época alta'),
      String.join(result.factors, ' | ')
    );
  }

  @IsTest
  static void shouldNotAddSeasonPoints_WhenOpeningInHighSeasonOrOpenAllYear() {
    LOBA_OpportunityContext inSeason = context('Levantamento técnico', 'C');
    inSeason.highSeasonMonths = 'Maio;Junho;Julho;Agosto;Setembro';
    inSeason.openingDate = Date.newInstance(2027, 7, 1);
    LOBA_OpportunityContext allYear = context('Levantamento técnico', 'C');
    allYear.openingDate = Date.newInstance(2027, 3, 1);

    Assert.areEqual(25, estimate(inSeason, null).percent, 'Opens in July');
    Assert.areEqual(25, estimate(allYear, null).percent, 'No high season');
  }

  @IsTest
  static void shouldSubtractPoints_ByRiskLevel() {
    LOBA_RiskScoringService.Result high = risk(
      LOBA_RiskScoringService.LEVEL_HIGH,
      new List<String>{ 'Sem atividade há 30 dias (limite 14)' }
    );
    LOBA_RiskScoringService.Result medium = risk(
      LOBA_RiskScoringService.LEVEL_MEDIUM,
      new List<String>{ 'Sem decisor identificado na oportunidade' }
    );

    LOBA_Probabilidade.Result highResult = estimate(
      context('Proposta', 'C'),
      high
    );

    Assert.areEqual(35, highResult.percent, '-15');
    Assert.areEqual(
      '-15 risco Alto: Sem atividade há 30 dias (limite 14)',
      highResult.factors[highResult.factors.size() - 1],
      'Risk with its reason'
    );
    Assert.areEqual(
      45,
      estimate(context('Proposta', 'C'), medium).percent,
      '-5'
    );
  }

  @IsTest
  static void shouldStayBetween5And95() {
    LOBA_OpportunityContext best = context('Negociação', 'A');
    best.equipmentFamily = 'Confeção';
    addPurchase(best, true);
    LOBA_OpportunityContext worst = context('Qualificação', 'C');

    Assert.areEqual(95, estimate(best, null).percent, '75 + 25 capped');
    Assert.areEqual(
      5,
      estimate(
          worst,
          risk(LOBA_RiskScoringService.LEVEL_HIGH, new List<String>())
        )
        .percent,
      '10 - 15 floored'
    );
  }

  @IsTest
  static void shouldGiveGrandeReal45_WithItsFactors() {
    LOBA_OpportunityContext context = context('Proposta', 'A');
    context.similarDeals = similar(5, 1);
    context.equipmentFamily = 'Confeção';
    addPurchase(context, true);
    LOBA_RiskScoringService.Result high = risk(
      LOBA_RiskScoringService.LEVEL_HIGH,
      new List<String>{
        'Sem atividade há 23 dias (limite 14)',
        'Os 2 últimos emails ao decisor não foram abertos (prefere Telefone)'
      }
    );

    LOBA_Probabilidade.Result result = estimate(context, high);

    Assert.areEqual(45, result.percent, 'The value shown to Fábio');
    Assert.areEqual(
      new List<String>{
        'Base 35 %: fase Proposta 50 % e semelhantes 20 % (1 de 5 ganhas)',
        '+10 Potencial A',
        '+10 comprou nos últimos 12 meses',
        '+5 comprou a mesma família (Confeção)',
        '-15 risco Alto: Sem atividade há 23 dias (limite 14); Os 2 últimos emails ao decisor não foram abertos (prefere Telefone)'
      },
      result.factors,
      'Every factor with its sign'
    );
    Assert.isTrue(
      result.text()
        .startsWith('PROBABILIDADE 45 % (estimativa por regras): Base 35 %'),
      result.text()
    );
  }

  @IsTest
  static void shouldNotEstimate_WhenClosed() {
    LOBA_OpportunityContext context = context('Ganha', 'A');
    context.isClosed = true;

    LOBA_Probabilidade.Result result = estimate(context, null);

    Assert.isNull(result.percent, 'No estimate for a closed deal');
    Assert.areEqual(
      'PROBABILIDADE — oportunidade fechada',
      result.text(),
      'Says why'
    );
  }

  @IsTest
  static void shouldReadStageProbabilities_FromTheOrg() {
    Assert.areEqual(
      50,
      LOBA_Probabilidade.stageProbabilities().get('Proposta'),
      'Proposta is 50 % in the LOBA sales process'
    );
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static LOBA_OpportunityContext context(
    String stage,
    String potential
  ) {
    LOBA_OpportunityContext context = new LOBA_OpportunityContext();
    context.stage = stage;
    context.accountPotential = potential;
    return context;
  }

  private static LOBA_OpportunityContext.SimilarDeals similar(
    Integer closed,
    Integer won
  ) {
    LOBA_OpportunityContext.SimilarDeals deals = new LOBA_OpportunityContext.SimilarDeals();
    deals.closedCount = closed;
    deals.wonCount = won;
    return deals;
  }

  private static void addPurchase(
    LOBA_OpportunityContext context,
    Boolean sameFamily
  ) {
    LOBA_OpportunityContext.Purchase purchase = new LOBA_OpportunityContext.Purchase();
    purchase.sameFamily = sameFamily;
    context.purchases.add(purchase);
    context.purchaseCount = context.purchases.size();
  }

  private static LOBA_RiskScoringService.Result risk(
    String level,
    List<String> reasons
  ) {
    LOBA_RiskScoringService.Result result = new LOBA_RiskScoringService.Result();
    result.level = level;
    result.reasons.addAll(reasons);
    return result;
  }

  private static LOBA_Probabilidade.Result estimate(
    LOBA_OpportunityContext context,
    LOBA_RiskScoringService.Result risk
  ) {
    return LOBA_Probabilidade.estimate(context, risk, STAGES);
  }
}
