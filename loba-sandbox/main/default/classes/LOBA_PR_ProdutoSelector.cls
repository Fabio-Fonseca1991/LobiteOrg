/**
 * Queries behind the Agente Comercial's product evaluation (Passo 6): the LOBA catalogue with its specs (never its
 * prices) and the facts of a deal the specs are compared with. User mode, so the agent reads what the rep may read.
 * Clone of LOBA_ProdutoSelector (Quotation Manager v28), 2026-11-18.
 */
public inherited sharing class LOBA_PR_ProdutoSelector {
  private static final String CATALOGUE_CODES = 'LOBA-%';

  /**
   * The active LOBA products with their specs (no price fields or price books).
   * @return Products ordered by code
   */
  public static List<Product2> selectCatalogue() {
    return [
      SELECT
        Id,
        Name,
        ProductCode,
        Family,
        LOBA_Gama__c,
        LOBA_Capacidade__c,
        LOBA_Energia__c,
        LOBA_Potencia_kW__c,
        LOBA_Refeicoes_Dia_Min__c,
        LOBA_Refeicoes_Dia_Max__c,
        LOBA_Area_Ocupada_m2__c,
        LOBA_Prazo_Entrega_Dias__c,
        LOBA_Eficiencia_Energetica__c,
        LOBA_Garantia_Anos__c,
        LOBA_Ruido_dB__c,
        LOBA_Tipos_Plausiveis__c
      FROM Product2
      WHERE ProductCode LIKE :CATALOGUE_CODES AND IsActive = TRUE
      WITH USER_MODE
      ORDER BY ProductCode
    ];
  }

  /**
   * A deal's facts that weigh on a product: the kitchen (energy, power, meals, area, opening, family to replace) and
   * the account (type, Potencial, meals per day, days to high season).
   * @param opportunityId The deal
   * @return The deal with those fields; null when the rep can't see it
   */
  public static Opportunity selectFitFacts(Id opportunityId) {
    if (opportunityId == null) {
      return null;
    }
    List<Opportunity> deals = [
      SELECT
        Id,
        Name,
        LOBA_Energia__c,
        LOBA_Potencia_Disponivel_kW__c,
        LOBA_Refeicoes_Dia_Previstas__c,
        LOBA_Area_Cozinha_m2__c,
        LOBA_Data_Abertura__c,
        LOBA_Familia_Substituir__c,
        Account.Name,
        Account.LOBA_Tipo_Estabelecimento__c,
        Account.LOBA_Potencial__c,
        Account.LOBA_Refeicoes_Dia__c,
        Account.LOBA_Dias_Ate_Epoca__c
      FROM Opportunity
      WHERE Id = :opportunityId
      WITH USER_MODE
      LIMIT 1
    ];
    return deals.isEmpty() ? null : deals[0];
  }
}
