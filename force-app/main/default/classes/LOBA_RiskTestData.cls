/**
 * Test data for the risk engine: LOBA_Regra_Risco__mdt records in memory, so the tests don't depend on
 * what an admin tuned in the org.
 */
@IsTest
public class LOBA_RiskTestData {
  /**
   * In-memory copy of the LOBA_Regra_Risco__mdt records the risk tests rely on, so they don't depend on
   * what an admin tuned in the org. Custom metadata can't be inserted, so the records are deserialized.
   * @return Active rules: the signals for the three record types and segments, plus levels and alert minimum
   */
  public static List<LOBA_Regra_Risco__mdt> riskRules() {
    String s = 'Substituição de equipamento';
    String p = 'Projeto de cozinha';
    String c = 'Contrato';
    List<Map<String, Object>> rules = new List<Map<String, Object>>{
      riskRule('Sem atividade', s, null, null, 14, 35),
      riskRule('Sem atividade', s, 'C', null, 7, 35),
      riskRule('Sem atividade', p, null, null, 21, 35),
      riskRule('Sem atividade', p, 'C', null, 14, 35),
      riskRule('Sem atividade', c, null, null, 21, 35),
      riskRule('Sem atividade', c, 'C', null, 14, 35),
      riskRule('Emails ignorados', null, null, null, 2, 25),
      riskRule('Emails ignorados', null, 'C', null, 2, 15),
      riskRule('Sem decisor', null, null, null, 0, 10),
      riskRule('Sem decisor', null, 'A', null, 0, 20),
      riskRule('Sem decisor', null, 'C', null, 0, 5),
      riskRule('Data ultrapassada', null, null, null, 0, 20),
      riskRule('Fase parada', s, null, null, 21, 20),
      riskRule('Fase parada', s, null, 'Qualificação', 14, 20),
      riskRule('Fase parada', s, 'A', null, 32, 20),
      riskRule('Época alta a chegar', p, null, 'Qualificação', 120, 15),
      riskRule('Nível Alto', null, null, null, 60, 0),
      riskRule('Nível Médio', null, null, null, 30, 0),
      riskRule('Valor mínimo alerta', null, null, null, 5000, 0),
      riskRule('Valor mínimo alerta', null, 'A', null, 10000, 0),
      riskRule('Valor mínimo alerta', null, 'C', null, 1500, 0),
      riskRule('Alerta email (minutos)', null, null, null, 360, 0),
      riskRule('Alerta escalar (minutos)', null, null, null, 1440, 0),
      riskRule('Alerta repetir (dias)', null, null, null, 7, 0),
      riskRule('Próximo passo (dias)', null, null, null, 7, 0)
    };
    return (List<LOBA_Regra_Risco__mdt>) JSON.deserialize(
      JSON.serialize(rules),
      List<LOBA_Regra_Risco__mdt>.class
    );
  }

  /**
   * One rule as the map riskRules() deserializes.
   * @param signal LOBA_Sinal__c
   * @param recordType LOBA_Record_Type__c, or null for all
   * @param segment LOBA_Segmento__c, or null for all
   * @param stage LOBA_Fase__c, or null for all
   * @param threshold LOBA_Limiar__c
   * @param weight LOBA_Peso__c
   * @return The rule's fields, active
   */
  public static Map<String, Object> riskRule(
    String signal,
    String recordType,
    String segment,
    String stage,
    Decimal threshold,
    Decimal weight
  ) {
    return new Map<String, Object>{
      'attributes' => new Map<String, Object>{
        'type' => 'LOBA_Regra_Risco__mdt'
      },
      'LOBA_Sinal__c' => signal,
      'LOBA_Record_Type__c' => recordType,
      'LOBA_Segmento__c' => segment,
      'LOBA_Fase__c' => stage,
      'LOBA_Limiar__c' => threshold,
      'LOBA_Peso__c' => weight,
      'LOBA_Ativo__c' => true
    };
  }
}
