public with sharing class LOBA_AIConsumptionController {
  private static final Decimal PUBLIC_EUR_PER_FLEX_CREDIT = 0.005;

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
    public Datetime lastUpdated;
    @AuraEnabled
    public List<LOBA_AI_Consumption__c> events;
  }

  @AuraEnabled(cacheable=true)
  public static Summary getSummary(Id opportunityId) {
    if (opportunityId == null) {
      throw new AuraHandledException('Opportunity Id is required.');
    }
    List<LOBA_AI_Consumption__c> queriedEvents = [
      SELECT
        Id,
        Name,
        LOBA_Occurred_At__c,
        LOBA_Quote__c,
        LOBA_Quote__r.QuoteNumber,
        LOBA_Status__c,
        LOBA_Method_Version__c,
        LOBA_Observed_Action_Count__c,
        LOBA_Internal_Lower__c,
        LOBA_Internal_Central__c,
        LOBA_Internal_Stress__c,
        LOBA_Estimated_Total_Tokens__c,
        LOBA_Estimated_Flex_Credits__c,
        LOBA_Input_Characters__c,
        LOBA_Input_UTF8_Bytes__c,
        CreatedBy.Name
      FROM LOBA_AI_Consumption__c
      WHERE
        LOBA_Opportunity__c = :opportunityId
        AND LOBA_Status__c IN ('Calculated', 'Corrected')
      WITH SYSTEM_MODE
      ORDER BY LOBA_Occurred_At__c DESC
      LIMIT 200
    ];
    SObjectAccessDecision accessDecision = Security.stripInaccessible(
      AccessType.READABLE,
      queriedEvents,
      true
    );
    List<LOBA_AI_Consumption__c> events = (List<LOBA_AI_Consumption__c>) accessDecision.getRecords();
    Summary result = new Summary();
    result.estimatedTotalTokens = 0;
    result.internalLower = 0;
    result.internalCentral = 0;
    result.internalStress = 0;
    result.estimatedFlexCredits = 0;
    result.interactions = events.size();
    result.observedActions = 0;
    result.events = events;
    for (LOBA_AI_Consumption__c event : events) {
      result.estimatedTotalTokens += nvl(event.LOBA_Estimated_Total_Tokens__c);
      result.internalLower += nvl(event.LOBA_Internal_Lower__c);
      result.internalCentral += nvl(event.LOBA_Internal_Central__c);
      result.internalStress += nvl(event.LOBA_Internal_Stress__c);
      result.estimatedFlexCredits += nvl(event.LOBA_Estimated_Flex_Credits__c);
      result.observedActions += nvl(event.LOBA_Observed_Action_Count__c)
        .intValue();
      if (
        result.lastUpdated == null ||
        event.LOBA_Occurred_At__c > result.lastUpdated
      ) {
        result.lastUpdated = event.LOBA_Occurred_At__c;
      }
    }
    result.estimatedActionCostEur = (result.estimatedFlexCredits *
      PUBLIC_EUR_PER_FLEX_CREDIT)
      .setScale(2, RoundingMode.HALF_UP);
    return result;
  }

  private static Decimal nvl(Decimal value) {
    return value == null ? 0 : value;
  }
}
