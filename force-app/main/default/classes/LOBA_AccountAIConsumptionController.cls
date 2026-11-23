public with sharing class LOBA_AccountAIConsumptionController {
  private static final Decimal PUBLIC_EUR_PER_FLEX_CREDIT = 0.005;
  private static final String ENTITY_RECORD_TYPE = 'LOBA_Entidade';
  private static final String ESTABLISHMENT_RECORD_TYPE = 'LOBA_Estabelecimento';

  public class Summary {
    @AuraEnabled
    public Decimal estimatedTotalTokens;
    @AuraEnabled
    public Decimal internalLower;
    @AuraEnabled
    public Decimal internalCentral;
    @AuraEnabled
    public Decimal internalStress;
    @AuraEnabled
    public Decimal estimatedFlexCredits;
    @AuraEnabled
    public Decimal estimatedActionCostEur;
    @AuraEnabled
    public Integer interactions;
    @AuraEnabled
    public Integer observedActions;
    @AuraEnabled
    public Integer opportunities;
    @AuraEnabled
    public Datetime lastUpdated;
    @AuraEnabled
    public Boolean isEntity;
    @AuraEnabled
    public List<OpportunitySummary> opportunitySummaries;
  }

  public class OpportunitySummary {
    @AuraEnabled
    public Id opportunityId;
    @AuraEnabled
    public String opportunityName;
    @AuraEnabled
    public Id establishmentId;
    @AuraEnabled
    public String establishmentName;
    @AuraEnabled
    public Decimal estimatedTotalTokens;
    @AuraEnabled
    public Decimal estimatedFlexCredits;
    @AuraEnabled
    public Decimal estimatedActionCostEur;
    @AuraEnabled
    public Integer interactions;
    @AuraEnabled
    public Integer observedActions;
    @AuraEnabled
    public Datetime lastUpdated;
  }

  @AuraEnabled(cacheable=true)
  public static Summary getSummary(Id accountId) {
    if (accountId == null) {
      throw new AuraHandledException('Account Id is required.');
    }

    List<Account> accounts = [
      SELECT Id, RecordType.DeveloperName
      FROM Account
      WHERE Id = :accountId
      WITH USER_MODE
      LIMIT 1
    ];
    if (accounts.isEmpty()) {
      throw new AuraHandledException('The Account is unavailable.');
    }

    String recordTypeName = accounts[0].RecordType.DeveloperName;
    Boolean isEntity = recordTypeName == ENTITY_RECORD_TYPE;
    if (!isEntity && recordTypeName != ESTABLISHMENT_RECORD_TYPE) {
      throw new AuraHandledException(
        'AI Consumption is available only for Entidade and Estabelecimento Accounts.'
      );
    }

    AggregateResult totals;
    List<AggregateResult> rows;
    if (isEntity) {
      totals = entityTotals(accountId);
      rows = entityOpportunityTotals(accountId);
    } else {
      totals = establishmentTotals(accountId);
      rows = establishmentOpportunityTotals(accountId);
    }

    Summary result = new Summary();
    result.isEntity = isEntity;
    result.estimatedTotalTokens = decimalValue(totals, 'estimatedTotalTokens');
    result.internalLower = decimalValue(totals, 'internalLower');
    result.internalCentral = decimalValue(totals, 'internalCentral');
    result.internalStress = decimalValue(totals, 'internalStress');
    result.estimatedFlexCredits = decimalValue(totals, 'estimatedFlexCredits');
    result.estimatedActionCostEur = euroValue(result.estimatedFlexCredits);
    result.interactions = integerValue(totals, 'interactions');
    result.observedActions = integerValue(totals, 'observedActions');
    result.lastUpdated = (Datetime) totals.get('lastUpdated');
    result.opportunitySummaries = new List<OpportunitySummary>();

    for (AggregateResult row : rows) {
      OpportunitySummary item = new OpportunitySummary();
      item.opportunityId = (Id) row.get('opportunityId');
      item.opportunityName = (String) row.get('opportunityName');
      item.establishmentId = (Id) row.get('establishmentId');
      item.establishmentName = (String) row.get('establishmentName');
      item.estimatedTotalTokens = decimalValue(row, 'estimatedTotalTokens');
      item.estimatedFlexCredits = decimalValue(row, 'estimatedFlexCredits');
      item.estimatedActionCostEur = euroValue(item.estimatedFlexCredits);
      item.interactions = integerValue(row, 'interactions');
      item.observedActions = integerValue(row, 'observedActions');
      item.lastUpdated = (Datetime) row.get('lastUpdated');
      result.opportunitySummaries.add(item);
    }
    result.opportunities = result.opportunitySummaries.size();
    return result;
  }

  private static AggregateResult establishmentTotals(Id accountId) {
    return [
      SELECT
        COUNT(Id) interactions,
        SUM(LOBA_Observed_Action_Count__c) observedActions,
        SUM(LOBA_Estimated_Total_Tokens__c) estimatedTotalTokens,
        SUM(LOBA_Internal_Lower__c) internalLower,
        SUM(LOBA_Internal_Central__c) internalCentral,
        SUM(LOBA_Internal_Stress__c) internalStress,
        SUM(LOBA_Estimated_Flex_Credits__c) estimatedFlexCredits,
        MAX(LOBA_Occurred_At__c) lastUpdated
      FROM LOBA_AI_Consumption__c
      WHERE
        LOBA_Opportunity__r.AccountId = :accountId
        AND LOBA_Status__c IN ('Calculated', 'Corrected')
      WITH USER_MODE
    ];
  }

  private static List<AggregateResult> establishmentOpportunityTotals(
    Id accountId
  ) {
    return [
      SELECT
        LOBA_Opportunity__c opportunityId,
        LOBA_Opportunity__r.Name opportunityName,
        LOBA_Opportunity__r.AccountId establishmentId,
        LOBA_Opportunity__r.Account.Name establishmentName,
        COUNT(Id) interactions,
        SUM(LOBA_Observed_Action_Count__c) observedActions,
        SUM(LOBA_Estimated_Total_Tokens__c) estimatedTotalTokens,
        SUM(LOBA_Estimated_Flex_Credits__c) estimatedFlexCredits,
        MAX(LOBA_Occurred_At__c) lastUpdated
      FROM LOBA_AI_Consumption__c
      WHERE
        LOBA_Opportunity__r.AccountId = :accountId
        AND LOBA_Status__c IN ('Calculated', 'Corrected')
      WITH USER_MODE
      GROUP BY
        LOBA_Opportunity__c,
        LOBA_Opportunity__r.Name,
        LOBA_Opportunity__r.AccountId,
        LOBA_Opportunity__r.Account.Name
      ORDER BY
        SUM(LOBA_Estimated_Flex_Credits__c) DESC,
        LOBA_Opportunity__r.Name ASC
    ];
  }

  private static AggregateResult entityTotals(Id accountId) {
    return [
      SELECT
        COUNT(Id) interactions,
        SUM(LOBA_Observed_Action_Count__c) observedActions,
        SUM(LOBA_Estimated_Total_Tokens__c) estimatedTotalTokens,
        SUM(LOBA_Internal_Lower__c) internalLower,
        SUM(LOBA_Internal_Central__c) internalCentral,
        SUM(LOBA_Internal_Stress__c) internalStress,
        SUM(LOBA_Estimated_Flex_Credits__c) estimatedFlexCredits,
        MAX(LOBA_Occurred_At__c) lastUpdated
      FROM LOBA_AI_Consumption__c
      WHERE
        LOBA_Opportunity__r.Account.ParentId = :accountId
        AND LOBA_Status__c IN ('Calculated', 'Corrected')
      WITH USER_MODE
    ];
  }

  private static List<AggregateResult> entityOpportunityTotals(Id accountId) {
    return [
      SELECT
        LOBA_Opportunity__c opportunityId,
        LOBA_Opportunity__r.Name opportunityName,
        LOBA_Opportunity__r.AccountId establishmentId,
        LOBA_Opportunity__r.Account.Name establishmentName,
        COUNT(Id) interactions,
        SUM(LOBA_Observed_Action_Count__c) observedActions,
        SUM(LOBA_Estimated_Total_Tokens__c) estimatedTotalTokens,
        SUM(LOBA_Estimated_Flex_Credits__c) estimatedFlexCredits,
        MAX(LOBA_Occurred_At__c) lastUpdated
      FROM LOBA_AI_Consumption__c
      WHERE
        LOBA_Opportunity__r.Account.ParentId = :accountId
        AND LOBA_Status__c IN ('Calculated', 'Corrected')
      WITH USER_MODE
      GROUP BY
        LOBA_Opportunity__c,
        LOBA_Opportunity__r.Name,
        LOBA_Opportunity__r.AccountId,
        LOBA_Opportunity__r.Account.Name
      ORDER BY
        SUM(LOBA_Estimated_Flex_Credits__c) DESC,
        LOBA_Opportunity__r.Name ASC
    ];
  }

  private static Decimal decimalValue(AggregateResult row, String alias) {
    Object value = row.get(alias);
    return value == null ? 0 : (Decimal) value;
  }

  private static Integer integerValue(AggregateResult row, String alias) {
    Object value = row.get(alias);
    return value == null ? 0 : Integer.valueOf(String.valueOf(value));
  }

  private static Decimal euroValue(Decimal credits) {
    return (credits * PUBLIC_EUR_PER_FLEX_CREDIT)
      .setScale(2, RoundingMode.HALF_UP);
  }
}
