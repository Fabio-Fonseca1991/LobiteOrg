/**
 * The active rules of LOBA_Regra_Risco__mdt (roadmap Fase 2.1), read without a query.
 *
 * A rule applies to an opportunity when every criterion it fills matches: record type (its name, e.g.
 * "Projeto de cozinha"), segment (the account's Potencial A, B or C) and stage. A blank criterion means
 * "all". When several rules apply, the most specific wins: a stage match counts more than a segment match,
 * and a segment match more than a record type match. So "Sem atividade · Substituição · C" (7 days) beats
 * "Sem atividade · Substituição" (14 days) for a small café.
 *
 * Besides the signals, the same records hold the level limits (Nível Alto, Nível Médio) and the minimum
 * amount for the daily alert (Valor mínimo alerta), in LOBA_Limiar__c.
 *
 * @example
 * LOBA_RiskRules rules = LOBA_RiskRules.load();
 * LOBA_RiskRules.Target target = new LOBA_RiskRules.Target('Contrato', 'LOBA_Contrato', 'C', 'Renovação');
 * LOBA_Regra_Risco__mdt rule = rules.find(LOBA_RiskRules.SIGNAL_NO_ACTIVITY, target);
 */
public with sharing class LOBA_RiskRules {
  // ─── Signals and settings (LOBA_Sinal__c values) ─────────────────────
  public static final String SIGNAL_NO_ACTIVITY = 'Sem atividade';
  public static final String SIGNAL_IGNORED_EMAILS = 'Emails ignorados';
  public static final String SIGNAL_STALLED_STAGE = 'Fase parada';
  public static final String SIGNAL_CLOSE_DATE_PASSED = 'Data ultrapassada';
  public static final String SIGNAL_NO_DECISION_MAKER = 'Sem decisor';
  public static final String SIGNAL_HIGH_SEASON = 'Época alta a chegar';
  public static final String SETTING_LEVEL_HIGH = 'Nível Alto';
  public static final String SETTING_LEVEL_MEDIUM = 'Nível Médio';
  public static final String SETTING_ALERT_MINIMUM = 'Valor mínimo alerta';
  public static final String SETTING_ALERT_EMAIL_MINUTES = 'Alerta email (minutos)';
  public static final String SETTING_ALERT_ESCALATE_MINUTES = 'Alerta escalar (minutos)';
  public static final String SETTING_ALERT_REPEAT_DAYS = 'Alerta repetir (dias)';
  public static final String SETTING_NEXT_STEP_DAYS = 'Próximo passo (dias)';

  private static final Integer SPECIFICITY_RECORD_TYPE = 1;
  private static final Integer SPECIFICITY_SEGMENT = 2;
  private static final Integer SPECIFICITY_STAGE = 4;

  /** Replaces the custom metadata records in tests, which can't insert them. */
  @TestVisible
  private static List<LOBA_Regra_Risco__mdt> recordsOverride;

  private final List<LOBA_Regra_Risco__mdt> rules;

  /**
   * What a rule is matched against: one opportunity's record type, segment and stage.
   */
  public class Target {
    /** Record type name, e.g. "Projeto de cozinha". */
    public String recordTypeLabel { get; set; }
    /** Record type developer name, e.g. LOBA_Projeto_Cozinha. */
    public String recordTypeName { get; set; }
    /** Potencial of the account: A, B or C. */
    public String segment { get; set; }
    /** Stage, e.g. "Qualificação". */
    public String stage { get; set; }

    /**
     * Creates the target of one opportunity.
     * @param recordTypeLabel Record type name
     * @param recordTypeName Record type developer name
     * @param segment A, B or C
     * @param stage Stage
     */
    public Target(
      String recordTypeLabel,
      String recordTypeName,
      String segment,
      String stage
    ) {
      this.recordTypeLabel = recordTypeLabel;
      this.recordTypeName = recordTypeName;
      this.segment = segment;
      this.stage = stage;
    }
  }

  /**
   * Loads the active rules (LOBA_Ativo__c).
   * @return The rules
   */
  public static LOBA_RiskRules load() {
    List<LOBA_Regra_Risco__mdt> source = recordsOverride ??
      LOBA_Regra_Risco__mdt.getAll().values();
    List<LOBA_Regra_Risco__mdt> active = new List<LOBA_Regra_Risco__mdt>();
    for (LOBA_Regra_Risco__mdt rule : source) {
      if (rule.LOBA_Ativo__c == true) {
        active.add(rule);
      }
    }
    return new LOBA_RiskRules(active);
  }

  @TestVisible
  private LOBA_RiskRules(List<LOBA_Regra_Risco__mdt> rules) {
    this.rules = rules ?? new List<LOBA_Regra_Risco__mdt>();
  }

  /**
   * The most specific active rule of a signal that applies to the target.
   * @param signal LOBA_Sinal__c value, e.g. SIGNAL_NO_ACTIVITY
   * @param target The opportunity's record type, segment and stage
   * @return The rule, or null when none applies (the signal is then off for this opportunity)
   */
  public LOBA_Regra_Risco__mdt find(String signal, Target target) {
    LOBA_Regra_Risco__mdt best;
    Integer bestSpecificity = -1;
    for (LOBA_Regra_Risco__mdt rule : rules) {
      if (!sameText(rule.LOBA_Sinal__c, signal)) {
        continue;
      }
      Integer specificity = specificity(rule, target);
      if (specificity > bestSpecificity) {
        best = rule;
        bestSpecificity = specificity;
      }
    }
    return best;
  }

  /**
   * A setting's value (LOBA_Limiar__c) for a segment, e.g. the minimum score of Nível Alto.
   * @param setting SETTING_LEVEL_HIGH, SETTING_LEVEL_MEDIUM or SETTING_ALERT_MINIMUM
   * @param segment A, B or C
   * @param defaultValue Value when no rule holds the setting
   * @return The value
   */
  public Decimal setting(String setting, String segment, Decimal defaultValue) {
    LOBA_Regra_Risco__mdt rule = find(
      setting,
      new Target(null, null, segment, null)
    );
    return rule?.LOBA_Limiar__c ?? defaultValue;
  }

  /** Specificity of a rule for the target, or -1 when one of its criteria doesn't match. */
  private static Integer specificity(
    LOBA_Regra_Risco__mdt rule,
    Target target
  ) {
    Integer specificity = 0;
    if (String.isNotBlank(rule.LOBA_Record_Type__c)) {
      if (
        !sameText(rule.LOBA_Record_Type__c, target.recordTypeLabel) &&
        !sameText(rule.LOBA_Record_Type__c, target.recordTypeName)
      ) {
        return -1;
      }
      specificity += SPECIFICITY_RECORD_TYPE;
    }
    if (String.isNotBlank(rule.LOBA_Segmento__c)) {
      if (!sameText(rule.LOBA_Segmento__c, target.segment)) {
        return -1;
      }
      specificity += SPECIFICITY_SEGMENT;
    }
    if (String.isNotBlank(rule.LOBA_Fase__c)) {
      if (!sameText(rule.LOBA_Fase__c, target.stage)) {
        return -1;
      }
      specificity += SPECIFICITY_STAGE;
    }
    return specificity;
  }

  private static Boolean sameText(String left, String right) {
    return left != null &&
      right != null &&
      left.trim().equalsIgnoreCase(right.trim());
  }
}
