@IsTest
private class LOBA_AccountAIConsumptionControllerTest {
  @TestSetup
  static void setup() {
    Account entity = LOBA_TestDataFactory.newEntity('Entity with consumption');
    Account otherEntity = LOBA_TestDataFactory.newEntity('Other entity');
    insert new List<Account>{ entity, otherEntity };

    Account establishmentA = LOBA_TestDataFactory.newEstablishment(
      'Establishment A',
      'Restauracao e bebidas',
      'Restaurante'
    );
    establishmentA.ParentId = entity.Id;
    Account establishmentB = LOBA_TestDataFactory.newEstablishment(
      'Establishment B',
      'Restauracao e bebidas',
      'Restaurante'
    );
    establishmentB.ParentId = entity.Id;
    Account establishmentOutside = LOBA_TestDataFactory.newEstablishment(
      'Establishment outside',
      'Restauracao e bebidas',
      'Restaurante'
    );
    establishmentOutside.ParentId = otherEntity.Id;
    insert new List<Account>{
      establishmentA,
      establishmentB,
      establishmentOutside
    };

    Opportunity opportunityA = new Opportunity(
      Name = 'Opportunity A',
      AccountId = establishmentA.Id,
      StageName = 'Prospecting',
      CloseDate = Date.today().addDays(30)
    );
    Opportunity opportunityWithoutEligibleConsumption = new Opportunity(
      Name = 'Opportunity without eligible consumption',
      AccountId = establishmentA.Id,
      StageName = 'Prospecting',
      CloseDate = Date.today().addDays(30)
    );
    Opportunity opportunityB = new Opportunity(
      Name = 'Opportunity B',
      AccountId = establishmentB.Id,
      StageName = 'Prospecting',
      CloseDate = Date.today().addDays(30)
    );
    Opportunity outsideOpportunity = new Opportunity(
      Name = 'Outside opportunity',
      AccountId = establishmentOutside.Id,
      StageName = 'Prospecting',
      CloseDate = Date.today().addDays(30)
    );
    Opportunity directEntityOpportunity = new Opportunity(
      Name = 'Direct entity opportunity',
      AccountId = entity.Id,
      StageName = 'Prospecting',
      CloseDate = Date.today().addDays(30)
    );
    insert new List<Opportunity>{
      opportunityA,
      opportunityWithoutEligibleConsumption,
      opportunityB,
      outsideOpportunity,
      directEntityOpportunity
    };

    Datetime baseTime = System.now().addHours(-5);
    insert new List<LOBA_AI_Consumption__c>{
      event(
        'a-calculated',
        opportunityA.Id,
        'Calculated',
        100,
        80,
        100,
        500,
        20,
        1,
        baseTime
      ),
      event(
        'a-corrected',
        opportunityA.Id,
        'Corrected',
        200,
        160,
        200,
        1000,
        40,
        2,
        baseTime.addHours(1)
      ),
      event(
        'a-unresolved',
        opportunityWithoutEligibleConsumption.Id,
        'Unresolved',
        900,
        800,
        900,
        1200,
        1000,
        9,
        baseTime.addHours(2)
      ),
      event(
        'b-calculated',
        opportunityB.Id,
        'Calculated',
        300,
        240,
        300,
        1500,
        80,
        3,
        baseTime.addHours(3)
      ),
      event(
        'outside',
        outsideOpportunity.Id,
        'Calculated',
        400,
        320,
        400,
        2000,
        100,
        4,
        baseTime.addHours(4)
      ),
      event(
        'direct-entity',
        directEntityOpportunity.Id,
        'Calculated',
        500,
        400,
        500,
        2500,
        120,
        5,
        baseTime.addHours(5)
      )
    };
  }

  @IsTest
  static void summarizesOnlyEligibleConsumptionForEstablishment() {
    Account establishment = [
      SELECT Id
      FROM Account
      WHERE Name = 'Establishment A'
      LIMIT 1
    ];

    Test.startTest();
    LOBA_AccountAIConsumptionController.Summary result = LOBA_AccountAIConsumptionController.getSummary(
      establishment.Id
    );
    Test.stopTest();

    System.assertEquals(false, result.isEntity);
    System.assertEquals(1, result.opportunities);
    System.assertEquals(2, result.interactions);
    System.assertEquals(3, result.observedActions);
    System.assertEquals(300, result.estimatedTotalTokens);
    System.assertEquals(240, result.internalLower);
    System.assertEquals(300, result.internalCentral);
    System.assertEquals(1500, result.internalStress);
    System.assertEquals(60, result.estimatedFlexCredits);
    System.assertEquals(0.30, result.estimatedActionCostEur);
    System.assertEquals(
      'Opportunity A',
      result.opportunitySummaries[0].opportunityName
    );
  }

  @IsTest
  static void summarizesChildEstablishmentsForEntity() {
    Account entity = [
      SELECT Id
      FROM Account
      WHERE Name = 'Entity with consumption'
      LIMIT 1
    ];

    Test.startTest();
    LOBA_AccountAIConsumptionController.Summary result = LOBA_AccountAIConsumptionController.getSummary(
      entity.Id
    );
    Test.stopTest();

    System.assertEquals(true, result.isEntity);
    System.assertEquals(2, result.opportunities);
    System.assertEquals(3, result.interactions);
    System.assertEquals(6, result.observedActions);
    System.assertEquals(600, result.estimatedTotalTokens);
    System.assertEquals(480, result.internalLower);
    System.assertEquals(600, result.internalCentral);
    System.assertEquals(3000, result.internalStress);
    System.assertEquals(140, result.estimatedFlexCredits);
    System.assertEquals(0.70, result.estimatedActionCostEur);
    System.assertEquals(
      'Opportunity B',
      result.opportunitySummaries[0].opportunityName,
      'The table must start with the highest estimated EUR consumption.'
    );
    System.assertEquals(
      'Establishment B',
      result.opportunitySummaries[0].establishmentName
    );
  }

  private static LOBA_AI_Consumption__c event(
    String key,
    Id opportunityId,
    String status,
    Decimal central,
    Decimal lower,
    Decimal total,
    Decimal stress,
    Decimal credits,
    Integer actions,
    Datetime occurredAt
  ) {
    return new LOBA_AI_Consumption__c(
      LOBA_Event_Key__c = key,
      LOBA_Session_Key__c = 'session-' + key,
      LOBA_Turn__c = 1,
      LOBA_Opportunity__c = opportunityId,
      LOBA_User__c = UserInfo.getUserId(),
      LOBA_Agent_API_Name__c = 'LOBA_Quotation_Manager',
      LOBA_Occurred_At__c = occurredAt,
      LOBA_Observed_Action_Count__c = actions,
      LOBA_Tracking_Action_Count__c = 1,
      LOBA_Internal_Lower__c = lower,
      LOBA_Internal_Central__c = central,
      LOBA_Internal_Stress__c = stress,
      LOBA_Estimated_Total_Tokens__c = total,
      LOBA_Estimated_Flex_Credits__c = credits,
      LOBA_Method_Version__c = 'account-summary-test',
      LOBA_Status__c = status
    );
  }
}
