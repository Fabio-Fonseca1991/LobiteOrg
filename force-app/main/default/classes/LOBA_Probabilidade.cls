/**
 * Probability of success of an open opportunity (Passo 6, the "análise preditiva" of the Agente Comercial):
 * a transparent estimate by rules, not a trained model, always shown with its factors.
 *
 * Base: the stage's default probability, averaged with the win rate of similar closed deals when there are
 * at least 5. Factors: Potencial A +10, B +5; a purchase in the last 12 months +10, +5 more when it was the
 * same equipment family; a project opening outside the account's high season +5; risk Alto -15, Médio -5.
 * Kept between 5 % and 95 %. Checked against published B2B benchmarks in docs/passo6.
 *
 * @example
 * LOBA_Probabilidade.Result result = LOBA_Probabilidade.estimate(context, risk, LOBA_Probabilidade.stageProbabilities());
 */
public with sharing class LOBA_Probabilidade {
  public static final Integer MIN_PERCENT = 5;
  public static final Integer MAX_PERCENT = 95;

  @TestVisible
  private static final Integer MIN_SIMILAR_CLOSED = 5;
  private static final Map<String, Integer> POTENTIAL_POINTS = new Map<String, Integer>{
    'A' => 10,
    'B' => 5
  };
  private static final Integer RECENT_PURCHASE_POINTS = 10;
  private static final Integer SAME_FAMILY_POINTS = 5;
  private static final Integer LOW_SEASON_POINTS = 5;
  private static final Map<String, Integer> RISK_POINTS = new Map<String, Integer>{
    'Alto' => -15,
    'Medio' => -5
  };
  private static final Integer MAX_RISK_REASONS = 2;

  private static Map<String, Decimal> stageProbabilityCache;

  /**
   * An estimate and its factors.
   */
  public class Result {
    /** 5 to 95; null for a closed opportunity. */
    public Integer percent { get; set; }
    /** The base first, then each factor with its sign, e.g. "+10 Potencial A". */
    public List<String> factors { get; set; }

    /**
     * Creates an empty result.
     */
    public Result() {
      this.factors = new List<String>();
    }

    /**
     * The estimate as one line for the agent.
     * @return E.g. "PROBABILIDADE 45 % (estimativa por regras): Base 35 %: …; +10 Potencial A"
     */
    public String text() {
      if (percent == null) {
        return 'PROBABILIDADE — oportunidade fechada';
      }
      return 'PROBABILIDADE ' +
        percent +
        ' % (estimativa por regras): ' +
        String.join(factors, '; ');
    }
  }

  private LOBA_Probabilidade() {
    // Static methods only.
  }

  /**
   * Default probability of each active Opportunity stage, by API name and label. Stage configuration, not
   * record data, so it is read in system mode: a rep may not have access to OpportunityStage.
   * @return Probability (0-100) by stage
   */
  public static Map<String, Decimal> stageProbabilities() {
    if (stageProbabilityCache == null) {
      stageProbabilityCache = new Map<String, Decimal>();
      for (OpportunityStage stage : [
        SELECT ApiName, MasterLabel, DefaultProbability
        FROM OpportunityStage
        WHERE IsActive = TRUE
        WITH SYSTEM_MODE
      ]) {
        stageProbabilityCache.put(stage.ApiName, stage.DefaultProbability);
        stageProbabilityCache.put(stage.MasterLabel, stage.DefaultProbability);
      }
    }
    return stageProbabilityCache;
  }

  /**
   * Estimates the probability of success of one opportunity.
   * @param context Its context (LOBA_OpportunityContextService)
   * @param risk Its risk (LOBA_RiskScoringService), or null when not scored
   * @param stageProbability Default probability by stage (stageProbabilities())
   * @return The estimate with its factors
   */
  public static Result estimate(
    LOBA_OpportunityContext context,
    LOBA_RiskScoringService.Result risk,
    Map<String, Decimal> stageProbability
  ) {
    Result result = new Result();
    if (context.isClosed == true) {
      return result;
    }
    Decimal total = base(context, stageProbability, result.factors);
    total += add(
      result.factors,
      POTENTIAL_POINTS.get(context.accountPotential),
      'Potencial ' + context.accountPotential
    );
    if (context.purchaseCount > 0) {
      total += add(
        result.factors,
        RECENT_PURCHASE_POINTS,
        'comprou nos últimos 12 meses'
      );
      if (boughtSameFamily(context)) {
        total += add(
          result.factors,
          SAME_FAMILY_POINTS,
          'comprou a mesma família' +
          (String.isBlank(context.equipmentFamily)
            ? ''
            : ' (' + context.equipmentFamily + ')')
        );
      }
    }
    if (
      context.openingDate != null &&
      String.isNotBlank(context.highSeasonMonths) &&
      !LOBA_HighSeason.isInSeason(context.highSeasonMonths, context.openingDate)
    ) {
      total += add(
        result.factors,
        LOW_SEASON_POINTS,
        'abertura a ' +
          LOBA_OpportunityContextFormatter.formatDate(context.openingDate) +
          ', fora da época alta'
      );
    }
    if (risk != null && RISK_POINTS.containsKey(risk.level)) {
      total += add(result.factors, RISK_POINTS.get(risk.level), riskText(risk));
    }
    Integer rounded = total.setScale(0, System.RoundingMode.HALF_UP).intValue();
    result.percent = Math.max(MIN_PERCENT, Math.min(MAX_PERCENT, rounded));
    return result;
  }

  /** The stage's probability, averaged with the similar deals' win rate when there are enough of them. */
  private static Decimal base(
    LOBA_OpportunityContext context,
    Map<String, Decimal> stageProbability,
    List<String> factors
  ) {
    Decimal stagePercent = stageProbability?.get(context.stage) ?? 0;
    LOBA_OpportunityContext.SimilarDeals similar = context.similarDeals;
    if (similar == null || similar.closedCount < MIN_SIMILAR_CLOSED) {
      factors.add(
        'Base ' +
          whole(stagePercent) +
          ' %: fase ' +
          context.stage +
          ' (menos de ' +
          MIN_SIMILAR_CLOSED +
          ' semelhantes fechadas)'
      );
      return stagePercent;
    }
    Decimal winPercent = similar.wonCount * 100.0 / similar.closedCount;
    Decimal blended = (stagePercent + winPercent) / 2;
    factors.add(
      'Base ' +
        whole(blended) +
        ' %: fase ' +
        context.stage +
        ' ' +
        whole(stagePercent) +
        ' % e semelhantes ' +
        whole(winPercent) +
        ' % (' +
        similar.wonCount +
        ' de ' +
        similar.closedCount +
        ' ganhas)'
    );
    return blended;
  }

  private static Integer add(
    List<String> factors,
    Integer points,
    String what
  ) {
    if (points == null || points == 0) {
      return 0;
    }
    factors.add((points > 0 ? '+' : '') + points + ' ' + what);
    return points;
  }

  private static Boolean boughtSameFamily(LOBA_OpportunityContext context) {
    for (LOBA_OpportunityContext.Purchase purchase : context.purchases) {
      if (purchase.sameFamily == true) {
        return true;
      }
    }
    return false;
  }

  private static String riskText(LOBA_RiskScoringService.Result risk) {
    String text =
      'risco ' +
      LOBA_PicklistLabels.labelOf(Opportunity.LOBA_Risco_Nivel__c, risk.level);
    List<String> reasons = new List<String>();
    for (String reason : risk.reasons) {
      if (reasons.size() < MAX_RISK_REASONS) {
        reasons.add(reason);
      }
    }
    return reasons.isEmpty() ? text : text + ': ' + String.join(reasons, '; ');
  }

  private static Integer whole(Decimal value) {
    return value.setScale(0, System.RoundingMode.HALF_UP).intValue();
  }
}
