/**
 * Tests for LOBA_RiskRules: which LOBA_Regra_Risco__mdt record applies to an opportunity.
 */
@IsTest
private class LOBA_RiskRulesTest {
  private static final String SUBSTITUICAO = 'Substituição de equipamento';

  @IsTest
  static void shouldPickSegmentRule_WhenSegmentMatches() {
    LOBA_RiskRules rules = defaultRules();

    LOBA_Regra_Risco__mdt small = rules.find(
      LOBA_RiskRules.SIGNAL_NO_ACTIVITY,
      new LOBA_RiskRules.Target(SUBSTITUICAO, null, 'C', 'Proposta')
    );
    LOBA_Regra_Risco__mdt medium = rules.find(
      LOBA_RiskRules.SIGNAL_NO_ACTIVITY,
      new LOBA_RiskRules.Target(SUBSTITUICAO, null, 'B', 'Proposta')
    );

    Assert.areEqual(
      7,
      small.LOBA_Limiar__c.intValue(),
      'A small café goes quiet sooner'
    );
    Assert.areEqual(
      14,
      medium.LOBA_Limiar__c.intValue(),
      'B uses the record type rule'
    );
  }

  @IsTest
  static void shouldPreferStageOverSegment_WhenBothMatch() {
    LOBA_RiskRules rules = new LOBA_RiskRules(
      (List<LOBA_Regra_Risco__mdt>) JSON.deserialize(
        JSON.serialize(
          new List<Map<String, Object>>{
            LOBA_TestDataFactory.riskRule(
              'Fase parada',
              SUBSTITUICAO,
              'A',
              null,
              32,
              20
            ),
            LOBA_TestDataFactory.riskRule(
              'Fase parada',
              SUBSTITUICAO,
              null,
              'Qualificação',
              14,
              20
            )
          }
        ),
        List<LOBA_Regra_Risco__mdt>.class
      )
    );

    LOBA_Regra_Risco__mdt rule = rules.find(
      LOBA_RiskRules.SIGNAL_STALLED_STAGE,
      new LOBA_RiskRules.Target(SUBSTITUICAO, null, 'A', 'Qualificação')
    );

    Assert.areEqual(
      14,
      rule.LOBA_Limiar__c.intValue(),
      'Stage is the most specific'
    );
  }

  @IsTest
  static void shouldMatchRecordTypeByDeveloperName_WhenRuleUsesIt() {
    LOBA_RiskRules rules = new LOBA_RiskRules(
      (List<LOBA_Regra_Risco__mdt>) JSON.deserialize(
        JSON.serialize(
          new List<Map<String, Object>>{
            LOBA_TestDataFactory.riskRule(
              'Sem atividade',
              LOBA_TestDataFactory.RT_CONTRACT,
              null,
              null,
              21,
              35
            )
          }
        ),
        List<LOBA_Regra_Risco__mdt>.class
      )
    );

    LOBA_Regra_Risco__mdt rule = rules.find(
      LOBA_RiskRules.SIGNAL_NO_ACTIVITY,
      new LOBA_RiskRules.Target(
        'Contrato',
        LOBA_TestDataFactory.RT_CONTRACT,
        'B',
        'Renovação'
      )
    );

    Assert.isNotNull(rule, 'Record type can be the label or the API name');
  }

  @IsTest
  static void shouldReturnNull_WhenNoRuleCoversTheStage() {
    LOBA_Regra_Risco__mdt rule = defaultRules()
      .find(
        LOBA_RiskRules.SIGNAL_HIGH_SEASON,
        new LOBA_RiskRules.Target('Projeto de cozinha', null, 'B', 'Proposta')
      );

    Assert.isNull(rule, 'High season only applies to the early stages');
  }

  @IsTest
  static void shouldReadSettingsPerSegment_WithDefault() {
    LOBA_RiskRules rules = defaultRules();

    Assert.areEqual(
      10000,
      rules.setting(LOBA_RiskRules.SETTING_ALERT_MINIMUM, 'A', null).intValue(),
      'A alerts from 10 000 €'
    );
    Assert.areEqual(
      5000,
      rules.setting(LOBA_RiskRules.SETTING_ALERT_MINIMUM, 'B', null).intValue(),
      'B uses the rule without segment'
    );
    Assert.areEqual(
      99,
      rules.setting('Sem regra', 'B', 99).intValue(),
      'Missing setting falls back to the default'
    );
  }

  @IsTest
  static void shouldIgnoreInactiveRules_WhenLoading() {
    Map<String, Object> inactive = LOBA_TestDataFactory.riskRule(
      'Sem decisor',
      null,
      null,
      null,
      0,
      10
    );
    inactive.put('LOBA_Ativo__c', false);
    LOBA_RiskRules.recordsOverride = (List<LOBA_Regra_Risco__mdt>) JSON.deserialize(
      JSON.serialize(new List<Map<String, Object>>{ inactive }),
      List<LOBA_Regra_Risco__mdt>.class
    );

    LOBA_RiskRules rules = LOBA_RiskRules.load();

    Assert.isNull(
      rules.find(
        LOBA_RiskRules.SIGNAL_NO_DECISION_MAKER,
        new LOBA_RiskRules.Target(null, null, 'B', null)
      ),
      'Inactive rules are off'
    );
  }

  @IsTest
  static void shouldLoadOrgRules_WhenNoOverride() {
    LOBA_RiskRules rules = LOBA_RiskRules.load();

    Assert.isNotNull(rules, 'Loads the deployed custom metadata');
  }

  private static LOBA_RiskRules defaultRules() {
    return new LOBA_RiskRules(LOBA_TestDataFactory.riskRules());
  }
}
