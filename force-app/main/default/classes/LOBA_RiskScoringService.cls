/**
 * Scores the risk of open opportunities by rules (roadmap Fase 2), adapted to the type and size of the
 * business: the same signals and levels for everyone, but each signal's limit and weight comes from
 * LOBA_Regra_Risco__mdt for the account's segment (Potencial A, B or C), record type and stage.
 *
 * Signals: no activity (full weight from the limit, half from 2/3 of it), the last 2 emails to the
 * decision-maker unopened, close date passed, no Decisor role, too long in the stage (only when the stage
 * really changed, since loaded deals have no stage history) and high season coming while a project or
 * replacement is still early. Score capped at 100; Alto from 60, Médio from 30 (configurable).
 *
 * Facts come from LOBA_OpportunityContextService, so the agents and the engine read the same numbers.
 * An account without Potencial is scored as segment B and the reasons say the account is incomplete.
 *
 * @example
 * Map<Id, LOBA_RiskScoringService.Result> results = LOBA_RiskScoringService.score(opportunityIds);
 * Integer saved = LOBA_RiskScoringService.scoreAndSave(opportunityIds);
 */
public with sharing class LOBA_RiskScoringService {
  // ─── Constants ───────────────────────────────────────────────────────
  /** LOBA_Risco_Nivel__c API values. */
  public static final String LEVEL_HIGH = 'Alto';
  public static final String LEVEL_MEDIUM = 'Medio';
  public static final String LEVEL_LOW = 'Baixo';

  @TestVisible
  private static final String DEFAULT_SEGMENT = 'B';
  private static final Set<String> SEGMENTS = new Set<String>{ 'A', 'B', 'C' };
  private static final Decimal MAX_SCORE = 100;
  private static final Decimal DEFAULT_LEVEL_HIGH = 60;
  private static final Decimal DEFAULT_LEVEL_MEDIUM = 30;
  private static final String CHANNEL_EMAIL = 'Email';
  private static final String REASON_SEPARATOR = '\n';

  // ─── Result ──────────────────────────────────────────────────────────

  /**
   * Risk of one opportunity.
   */
  public class Result {
    /** Opportunity Id. */
    public Id opportunityId { get; set; }
    /** Score 0 to 100; null for closed opportunities. */
    public Integer score { get; set; }
    /** LOBA_Risco_Nivel__c API value (Alto, Medio, Baixo); null for closed opportunities. */
    public String level { get; set; }
    /** Segment the rules were picked for (A, B or C). */
    public String segment { get; set; }
    /** Reasons in pt-PT, heaviest first. */
    public List<String> reasons { get; set; }
    /** Signals that fired (LOBA_RiskRules.SIGNAL_* values), heaviest first. */
    public List<String> signals { get; set; }
    /** Minimum amount for the daily alert in this segment (Valor mínimo alerta); null when not set. */
    public Decimal alertMinimum { get; set; }

    /**
     * Creates an empty result.
     */
    public Result() {
      this.reasons = new List<String>();
      this.signals = new List<String>();
    }

    /**
     * Reasons as the text stored in LOBA_Risco_Motivos__c, one per line.
     * @return The text, or null when there are no reasons
     */
    public String reasonsText() {
      return reasons.isEmpty() ? null : String.join(reasons, REASON_SEPARATOR);
    }
  }

  /** One signal that fired, with its points and reason. */
  private class Signal implements Comparable {
    public String name;
    public Decimal points;
    public String reason;

    /**
     * Creates a signal.
     * @param rule Rule it comes from (its LOBA_Sinal__c names the signal)
     * @param points Points it adds to the score
     * @param reason Reason in pt-PT
     */
    public Signal(LOBA_Regra_Risco__mdt rule, Decimal points, String reason) {
      this.name = rule.LOBA_Sinal__c;
      this.points = points;
      this.reason = reason;
    }

    /**
     * Heaviest signal first.
     * @param other Another Signal
     * @return Negative when this signal weighs more
     */
    public Integer compareTo(Object other) {
      Decimal otherPoints = ((Signal) other).points;
      return points == otherPoints ? 0 : (points > otherPoints ? -1 : 1);
    }
  }

  // ─── Public API ──────────────────────────────────────────────────────

  /**
   * Scores opportunities without saving anything. Closed opportunities get a result with no score.
   * @param opportunityIds Opportunity Ids
   * @return Result by opportunity Id, for the opportunities the user can see
   */
  public static Map<Id, Result> score(Set<Id> opportunityIds) {
    Map<Id, Result> results = new Map<Id, Result>();
    LOBA_RiskRules rules = LOBA_RiskRules.load();
    for (
      LOBA_OpportunityContext context : LOBA_OpportunityContextService.getContexts(
          opportunityIds
        )
        .values()
    ) {
      results.put(context.opportunityId, score(context, rules));
    }
    return results;
  }

  /**
   * Scores opportunities and writes score, level and reasons on them; clears them on closed ones.
   * Only changed records are updated, and one failing record doesn't stop the others.
   * @param opportunityIds Opportunity Ids
   * @return Number of opportunities updated
   */
  public static Integer scoreAndSave(Set<Id> opportunityIds) {
    Map<Id, Result> results = score(opportunityIds);
    if (results.isEmpty()) {
      return 0;
    }
    List<Opportunity> changed = new List<Opportunity>();
    for (Opportunity current : [
      SELECT Id, LOBA_Risco_Score__c, LOBA_Risco_Nivel__c, LOBA_Risco_Motivos__c
      FROM Opportunity
      WHERE Id IN :results.keySet()
      WITH USER_MODE
    ]) {
      Result result = results.get(current.Id);
      Opportunity record = new Opportunity(
        Id = current.Id,
        LOBA_Risco_Score__c = result.score,
        LOBA_Risco_Nivel__c = result.level,
        LOBA_Risco_Motivos__c = result.reasonsText()
      );
      if (
        current.LOBA_Risco_Score__c != record.LOBA_Risco_Score__c ||
        current.LOBA_Risco_Nivel__c != record.LOBA_Risco_Nivel__c ||
        current.LOBA_Risco_Motivos__c != record.LOBA_Risco_Motivos__c
      ) {
        changed.add(record);
      }
    }
    List<Database.SaveResult> saveResults = Database.update(
      changed,
      false,
      AccessLevel.USER_MODE
    );
    // A deal a rule blocks would keep yesterday's risk without a trace (and never alert): log it for the admin.
    LOBA_FalhasTecnicas.verificarResultados(
      LOBA_FalhasTecnicas.RISCO,
      changed,
      saveResults
    );
    Integer saved = 0;
    for (Database.SaveResult saveResult : saveResults) {
      saved += saveResult.isSuccess() ? 1 : 0;
    }
    return saved;
  }

  // ─── Scoring ─────────────────────────────────────────────────────────

  /**
   * Scores one opportunity from a context already built, e.g. by a caller that also needs the context.
   * @param context Opportunity context
   * @param rules Active rules (LOBA_RiskRules.load())
   * @return The result
   */
  public static Result score(
    LOBA_OpportunityContext context,
    LOBA_RiskRules rules
  ) {
    Result result = new Result();
    result.opportunityId = context.opportunityId;
    Boolean incomplete = !SEGMENTS.contains(context.accountPotential);
    result.segment = incomplete ? DEFAULT_SEGMENT : context.accountPotential;
    result.alertMinimum = rules.setting(
      LOBA_RiskRules.SETTING_ALERT_MINIMUM,
      result.segment,
      null
    );
    if (context.isClosed == true) {
      return result;
    }
    LOBA_RiskRules.Target target = new LOBA_RiskRules.Target(
      context.recordTypeLabel,
      context.recordTypeName,
      result.segment,
      context.stage
    );
    List<Signal> signals = new List<Signal>();
    addNoActivity(
      signals,
      context,
      rules.find(LOBA_RiskRules.SIGNAL_NO_ACTIVITY, target)
    );
    addIgnoredEmails(
      signals,
      context,
      rules.find(LOBA_RiskRules.SIGNAL_IGNORED_EMAILS, target)
    );
    addCloseDatePassed(
      signals,
      context,
      rules.find(LOBA_RiskRules.SIGNAL_CLOSE_DATE_PASSED, target)
    );
    addStalledStage(
      signals,
      context,
      rules.find(LOBA_RiskRules.SIGNAL_STALLED_STAGE, target)
    );
    addNoDecisionMaker(
      signals,
      context,
      rules.find(LOBA_RiskRules.SIGNAL_NO_DECISION_MAKER, target)
    );
    addHighSeason(
      signals,
      context,
      rules.find(LOBA_RiskRules.SIGNAL_HIGH_SEASON, target)
    );
    signals.sort();
    Decimal total = 0;
    for (Signal signal : signals) {
      total += signal.points;
      result.reasons.add(signal.reason);
      result.signals.add(signal.name);
    }
    if (incomplete) {
      result.reasons.add(
        'Conta sem Potencial: avaliada como segmento B. Completa a conta.'
      );
    }
    result.score = Math.min(total, MAX_SCORE)
      .round(System.RoundingMode.HALF_UP)
      .intValue();
    result.level = levelOf(result.score, result.segment, rules);
    return result;
  }

  private static String levelOf(
    Integer score,
    String segment,
    LOBA_RiskRules rules
  ) {
    if (
      score >=
      rules.setting(
        LOBA_RiskRules.SETTING_LEVEL_HIGH,
        segment,
        DEFAULT_LEVEL_HIGH
      )
    ) {
      return LEVEL_HIGH;
    }
    if (
      score >=
      rules.setting(
        LOBA_RiskRules.SETTING_LEVEL_MEDIUM,
        segment,
        DEFAULT_LEVEL_MEDIUM
      )
    ) {
      return LEVEL_MEDIUM;
    }
    return LEVEL_LOW;
  }

  // ─── Signals ─────────────────────────────────────────────────────────

  /** Days without activity; with no activity at all, days since the opportunity was created. */
  private static void addNoActivity(
    List<Signal> signals,
    LOBA_OpportunityContext context,
    LOBA_Regra_Risco__mdt rule
  ) {
    Boolean neverActive = context.daysSinceLastActivity == null;
    Integer days = neverActive
      ? context.daysSinceCreated
      : context.daysSinceLastActivity;
    if (!isUsable(rule) || days == null) {
      return;
    }
    Decimal limitDays = rule.LOBA_Limiar__c;
    String what = neverActive
      ? 'Sem atividade desde a criação, há '
      : 'Sem atividade há ';
    if (days >= limitDays) {
      signals.add(
        new Signal(
          rule,
          rule.LOBA_Peso__c,
          what + days + ' dias (limite ' + limitDays.intValue() + ')'
        )
      );
    } else if (days * 3 >= limitDays * 2) {
      // Half the weight from 2/3 of the limit (14 of 21 days in the roadmap example).
      signals.add(
        new Signal(
          rule,
          rule.LOBA_Peso__c / 2,
          what + days + ' dias, perto do limite de ' + limitDays.intValue()
        )
      );
    }
  }

  private static void addIgnoredEmails(
    List<Signal> signals,
    LOBA_OpportunityContext context,
    LOBA_Regra_Risco__mdt rule
  ) {
    if (!isUsable(rule) || context.lastEmailsUnopened != true) {
      return;
    }
    String reason =
      'Os ' +
      context.lastEmailDates.size() +
      ' últimos emails ao decisor não foram abertos';
    String channel = context.decisionMaker?.preferredChannel;
    if (String.isNotBlank(channel) && channel != CHANNEL_EMAIL) {
      reason += ' (prefere ' + channel + ')';
    }
    signals.add(new Signal(rule, rule.LOBA_Peso__c, reason));
  }

  private static void addCloseDatePassed(
    List<Signal> signals,
    LOBA_OpportunityContext context,
    LOBA_Regra_Risco__mdt rule
  ) {
    if (!isUsable(rule) || context.closeDatePassed != true) {
      return;
    }
    Integer daysLate = context.daysToClose == null ? 0 : -context.daysToClose;
    signals.add(
      new Signal(
        rule,
        rule.LOBA_Peso__c,
        'Data de fecho ultrapassada há ' + daysLate + ' dias'
      )
    );
  }

  /** Only when the stage really changed: loaded deals count from creation, which overstates it. */
  private static void addStalledStage(
    List<Signal> signals,
    LOBA_OpportunityContext context,
    LOBA_Regra_Risco__mdt rule
  ) {
    if (
      !isUsable(rule) ||
      context.stageSinceCreation == true ||
      context.daysInStage == null ||
      context.daysInStage <= rule.LOBA_Limiar__c
    ) {
      return;
    }
    signals.add(
      new Signal(
        rule,
        rule.LOBA_Peso__c,
        'Na fase ' +
          context.stage +
          ' há ' +
          context.daysInStage +
          ' dias (limite ' +
          rule.LOBA_Limiar__c.intValue() +
          ')'
      )
    );
  }

  private static void addNoDecisionMaker(
    List<Signal> signals,
    LOBA_OpportunityContext context,
    LOBA_Regra_Risco__mdt rule
  ) {
    if (!isUsable(rule) || context.decisionMaker != null) {
      return;
    }
    signals.add(
      new Signal(
        rule,
        rule.LOBA_Peso__c,
        'Sem decisor identificado na oportunidade'
      )
    );
  }

  /** Rules exist only for the early stages, so a rule match already means "still early". */
  private static void addHighSeason(
    List<Signal> signals,
    LOBA_OpportunityContext context,
    LOBA_Regra_Risco__mdt rule
  ) {
    if (
      !isUsable(rule) ||
      context.daysToHighSeason == null ||
      context.daysToHighSeason > rule.LOBA_Limiar__c
    ) {
      return;
    }
    signals.add(
      new Signal(
        rule,
        rule.LOBA_Peso__c,
        'A época alta começa daqui a ' +
          context.daysToHighSeason +
          ' dias e a oportunidade ainda está em ' +
          context.stage
      )
    );
  }

  private static Boolean isUsable(LOBA_Regra_Risco__mdt rule) {
    return rule != null &&
      rule.LOBA_Limiar__c != null &&
      rule.LOBA_Peso__c != null &&
      rule.LOBA_Peso__c > 0;
  }
}
