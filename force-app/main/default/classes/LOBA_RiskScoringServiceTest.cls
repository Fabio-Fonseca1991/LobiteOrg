/**
 * Unit tests for the LOBA_RiskScoringService rules on in-memory contexts: how each signal weighs for a big
 * company (A), a medium business (B) and a small café (C). LOBA_RiskScoringBatchTest covers the database side.
 */
@IsTest
private class LOBA_RiskScoringServiceTest {
  private static final String SUBSTITUICAO = 'Substituição de equipamento';
  private static final String PROJETO = 'Projeto de cozinha';
  private static final String CONTRATO = 'Contrato';

  // ─── The slide example ───────────────────────────────────────────────

  @IsTest
  static void shouldScoreSlideExampleAlto60_WithBothReasons() {
    LOBA_OpportunityContext context = context(SUBSTITUICAO, 'Proposta', 'A');
    context.daysSinceLastActivity = 23;
    unopenEmails(context, 'Telefone');

    LOBA_RiskScoringService.Result result = score(context);

    Assert.areEqual(60, result.score, '35 (23 of 14 days) + 25 (emails)');
    Assert.areEqual(LOBA_RiskScoringService.LEVEL_HIGH, result.level, 'Alto');
    Assert.areEqual(
      'Sem atividade há 23 dias (limite 14)',
      result.reasons[0],
      'Heaviest reason first'
    );
    Assert.areEqual(
      'Os 2 últimos emails ao decisor não foram abertos (prefere Telefone)',
      result.reasons[1],
      'Says how the decision-maker prefers to be reached'
    );
    Assert.areEqual(
      new List<String>{
        LOBA_RiskRules.SIGNAL_NO_ACTIVITY,
        LOBA_RiskRules.SIGNAL_IGNORED_EMAILS
      },
      result.signals,
      'Fired signals, heaviest first'
    );
    Assert.areEqual(
      10000,
      result.alertMinimum.intValue(),
      'A alerts from 10 000 €'
    );
  }

  // ─── Segment differences ─────────────────────────────────────────────

  @IsTest
  static void shouldFlagSmallCafeSooner_ThanMediumBusiness() {
    LOBA_OpportunityContext cafe = context(SUBSTITUICAO, 'Proposta', 'C');
    cafe.daysSinceLastActivity = 7;
    LOBA_OpportunityContext medium = context(SUBSTITUICAO, 'Proposta', 'B');
    medium.daysSinceLastActivity = 7;

    Assert.areEqual(35, score(cafe).score, 'C: 7 days is the limit');
    Assert.areEqual(0, score(medium).score, 'B: 7 days is under 2/3 of 14');
  }

  @IsTest
  static void shouldGiveHalfWeight_FromTwoThirdsOfTheLimit() {
    LOBA_OpportunityContext atTwoThirds = context(PROJETO, 'Proposta', 'B');
    atTwoThirds.daysSinceLastActivity = 14;
    LOBA_OpportunityContext under = context(PROJETO, 'Proposta', 'B');
    under.daysSinceLastActivity = 13;

    LOBA_RiskScoringService.Result result = score(atTwoThirds);

    Assert.areEqual(18, result.score, 'Half of 35, rounded');
    Assert.areEqual(
      'Sem atividade há 14 dias, perto do limite de 21',
      result.reasons[0],
      'Says it is close to the limit'
    );
    Assert.areEqual(0, score(under).score, 'Under 2/3 of the limit');
  }

  @IsTest
  static void shouldWeighIgnoredEmailsLess_ForSmallBusiness() {
    LOBA_OpportunityContext cafe = context(SUBSTITUICAO, 'Proposta', 'C');
    unopenEmails(cafe, 'Email');
    LOBA_OpportunityContext hotel = context(SUBSTITUICAO, 'Proposta', 'A');
    unopenEmails(hotel, 'Email');

    Assert.areEqual(15, score(cafe).score, 'C: 15');
    Assert.areEqual(25, score(hotel).score, 'A: 25');
    Assert.areEqual(
      'Os 2 últimos emails ao decisor não foram abertos',
      score(hotel).reasons[0],
      'No channel note when the contact prefers email'
    );
  }

  @IsTest
  static void shouldWeighMissingDecisionMaker_BySegment() {
    Map<String, Integer> expected = new Map<String, Integer>{
      'A' => 20,
      'B' => 10,
      'C' => 5
    };
    for (String segment : expected.keySet()) {
      LOBA_OpportunityContext context = context(CONTRATO, 'Renovação', segment);
      context.decisionMaker = null;

      Assert.areEqual(
        expected.get(segment),
        score(context).score,
        'Sem decisor in segment ' + segment
      );
    }
  }

  // ─── Other signals ───────────────────────────────────────────────────

  @IsTest
  static void shouldCountStalledStage_OnlyWhenTheStageChanged() {
    LOBA_OpportunityContext changed = context(SUBSTITUICAO, 'Proposta', 'B');
    changed.daysInStage = 30;
    LOBA_OpportunityContext loaded = context(SUBSTITUICAO, 'Proposta', 'B');
    loaded.daysInStage = 30;
    loaded.stageSinceCreation = true;

    LOBA_RiskScoringService.Result result = score(changed);

    Assert.areEqual(20, result.score, 'Over 21 days in Proposta');
    Assert.areEqual(
      'Na fase Proposta há 30 dias (limite 21)',
      result.reasons[0],
      'Names the stage'
    );
    Assert.areEqual(0, score(loaded).score, 'No stage history: not counted');
  }

  @IsTest
  static void shouldFlagHighSeason_OnlyWhileTheProjectIsEarly() {
    LOBA_OpportunityContext early = context(PROJETO, 'Qualificação', 'B');
    early.daysToHighSeason = 75;
    LOBA_OpportunityContext later = context(PROJETO, 'Proposta', 'B');
    later.daysToHighSeason = 75;
    LOBA_OpportunityContext farAway = context(PROJETO, 'Qualificação', 'B');
    farAway.daysToHighSeason = 200;

    Assert.areEqual(
      15,
      score(early).score,
      'Season in 75 days, still qualifying'
    );
    Assert.areEqual(0, score(later).score, 'No rule for Proposta');
    Assert.areEqual(0, score(farAway).score, 'Over 120 days away');
  }

  @IsTest
  static void shouldReportDaysLate_WhenCloseDatePassed() {
    LOBA_OpportunityContext context = context(SUBSTITUICAO, 'Proposta', 'B');
    context.closeDatePassed = true;
    context.daysToClose = -5;

    LOBA_RiskScoringService.Result result = score(context);

    Assert.areEqual(20, result.score, 'Data ultrapassada');
    Assert.areEqual(
      'Data de fecho ultrapassada há 5 dias',
      result.reasons[0],
      'Days late'
    );
  }

  @IsTest
  static void shouldCountFromCreation_WhenThereWasNeverActivity() {
    LOBA_OpportunityContext context = context(
      SUBSTITUICAO,
      'Qualificação',
      'B'
    );
    context.daysSinceLastActivity = null;
    context.daysSinceCreated = 15;

    LOBA_RiskScoringService.Result result = score(context);

    Assert.areEqual(35, result.score, '15 days since creation, limit 14');
    Assert.isTrue(
      result.reasons[0].startsWith('Sem atividade desde a criação'),
      'Says there was never activity'
    );
  }

  @IsTest
  static void shouldCountFromCreation_WhenNeverActiveButStageChanged() {
    LOBA_OpportunityContext context = context(SUBSTITUICAO, 'Proposta', 'B');
    context.daysSinceLastActivity = null;
    context.daysSinceCreated = 20;
    context.daysInStage = 2;

    LOBA_RiskScoringService.Result result = score(context);

    Assert.areEqual(
      35,
      result.score,
      'A stage change is not an activity: 20 days since creation, limit 14'
    );
  }

  // ─── Edge cases ──────────────────────────────────────────────────────

  @IsTest
  static void shouldUseSegmentB_AndSayItIsIncomplete_WhenNoPotential() {
    LOBA_OpportunityContext context = context(SUBSTITUICAO, 'Proposta', null);
    context.decisionMaker = null;

    LOBA_RiskScoringService.Result result = score(context);

    Assert.areEqual('B', result.segment, 'Default segment');
    Assert.areEqual(10, result.score, 'Sem decisor in B');
    Assert.isTrue(
      result.reasons[result.reasons.size() - 1]
        .startsWith('Conta sem Potencial'),
      'Asks to complete the account'
    );
  }

  @IsTest
  static void shouldCapScoreAt100() {
    LOBA_OpportunityContext context = context(
      SUBSTITUICAO,
      'Qualificação',
      'A'
    );
    context.daysSinceLastActivity = 40;
    context.daysInStage = 40;
    context.closeDatePassed = true;
    context.daysToClose = -10;
    context.decisionMaker = null;

    LOBA_RiskScoringService.Result result = score(context);

    Assert.areEqual(95, result.score, '35 + 20 + 20 + 20');
    context.daysToHighSeason = 30;
    Assert.areEqual(
      95,
      score(context).score,
      'No high-season rule for A Substituição in the test rules'
    );
    unopenEmails(context, 'Email');
    Assert.areEqual(100, score(context).score, '120 capped at 100');
  }

  @IsTest
  static void shouldNotScore_WhenClosed() {
    LOBA_OpportunityContext context = context(SUBSTITUICAO, 'Ganha', 'B');
    context.isClosed = true;
    context.daysSinceLastActivity = 60;

    LOBA_RiskScoringService.Result result = score(context);

    Assert.isNull(result.score, 'No score');
    Assert.isNull(result.level, 'No level');
    Assert.isNull(result.reasonsText(), 'No reasons');
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  /** A quiet, healthy opportunity: recent activity, a decision-maker, nothing late. */
  private static LOBA_OpportunityContext context(
    String recordTypeLabel,
    String stage,
    String potential
  ) {
    LOBA_OpportunityContext context = new LOBA_OpportunityContext();
    context.recordTypeLabel = recordTypeLabel;
    context.stage = stage;
    context.accountPotential = potential;
    context.daysSinceLastActivity = 1;
    context.daysInStage = 1;
    context.daysToClose = 30;
    context.decisionMaker = new LOBA_OpportunityContext.Person();
    return context;
  }

  private static void unopenEmails(
    LOBA_OpportunityContext context,
    String channel
  ) {
    if (context.decisionMaker != null) {
      context.decisionMaker.preferredChannel = channel;
    }
    context.lastEmailDates = new List<Date>{
      Date.today().addDays(-5),
      Date.today().addDays(-10)
    };
    context.unopenedEmails = 2;
    context.lastEmailsUnopened = true;
  }

  private static LOBA_RiskScoringService.Result score(
    LOBA_OpportunityContext context
  ) {
    return LOBA_RiskScoringService.score(
      context,
      new LOBA_RiskRules(LOBA_RiskTestData.riskRules())
    );
  }
}
