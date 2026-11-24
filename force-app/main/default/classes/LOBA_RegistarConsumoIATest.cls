@IsTest
private class LOBA_RegistarConsumoIATest {
  @TestSetup
  static void setup() {
    User user = new User(
      Alias = 'aicons',
      Email = 'ai-consumption@example.invalid',
      EmailEncodingKey = 'UTF-8',
      LastName = 'AI Consumption Test',
      LanguageLocaleKey = 'en_US',
      LocaleSidKey = 'en_GB',
      ProfileId = UserInfo.getProfileId(),
      TimeZoneSidKey = 'Europe/Lisbon',
      UserName = 'ai-consumption-' + System.now().getTime() + '@example.invalid'
    );
    insert user;
    PermissionSet permissionSet = [
      SELECT Id
      FROM PermissionSet
      WHERE Name = 'LOBA_AI_Consumption'
      LIMIT 1
    ];
    insert new PermissionSetAssignment(
      AssigneeId = user.Id,
      PermissionSetId = permissionSet.Id
    );
    System.runAs(user) {
      Account account = new Account(Name = 'AI Consumption Test Account');
      insert account;
      insert new Opportunity(
        Name = 'AI Consumption Opportunity',
        AccountId = account.Id,
        StageName = 'Prospecting',
        CloseDate = Date.today().addDays(30)
      );
    }
  }

  @IsTest
  static void recordsAndDeduplicatesResolvedTurn() {
    User user = [SELECT Id FROM User WHERE Alias = 'aicons' LIMIT 1];
    System.runAs(user) {
      Opportunity opportunity = [SELECT Id FROM Opportunity LIMIT 1];
      LOBA_RegistarConsumoIA.Request request = new LOBA_RegistarConsumoIA.Request();
      request.opportunityId = opportunity.Id;
      request.sessionKey = 'session-one';
      request.turnNumber = 1;
      request.observedActionCount = 2;
      request.userInput = 'Analisa esta oportunidade.';

      Test.startTest();
      List<LOBA_RegistarConsumoIA.Response> first = LOBA_RegistarConsumoIA.recordTurns(
        new List<LOBA_RegistarConsumoIA.Request>{ request }
      );
      List<LOBA_RegistarConsumoIA.Response> second = LOBA_RegistarConsumoIA.recordTurns(
        new List<LOBA_RegistarConsumoIA.Request>{ request }
      );
      Test.stopTest();

      System.assertEquals(true, first[0].recorded);
      System.assertEquals(true, second[0].recorded);
      List<LOBA_AI_Consumption__c> events = [
        SELECT
          LOBA_Opportunity__c,
          LOBA_Status__c,
          LOBA_Observed_Action_Count__c,
          LOBA_Tracking_Action_Count__c,
          LOBA_Estimated_Flex_Credits__c,
          LOBA_Internal_Central__c,
          LOBA_Input_Characters__c,
          LOBA_Evidence_Basis__c
        FROM LOBA_AI_Consumption__c
      ];
      System.assertEquals(
        1,
        events.size(),
        'The same session and turn must upsert, not add.'
      );
      System.assertEquals(opportunity.Id, events[0].LOBA_Opportunity__c);
      System.assertEquals('Calculated', events[0].LOBA_Status__c);
      System.assertEquals(2, events[0].LOBA_Observed_Action_Count__c);
      System.assertEquals(1, events[0].LOBA_Tracking_Action_Count__c);
      System.assertEquals(60, events[0].LOBA_Estimated_Flex_Credits__c);
      System.assert(events[0].LOBA_Internal_Central__c > 0);
      System.assertEquals(
        request.userInput.length(),
        events[0].LOBA_Input_Characters__c
      );
      System.assert(
        !events[0].LOBA_Evidence_Basis__c.contains(request.userInput),
        'Conversation text must not be stored.'
      );
    }
  }

  @IsTest
  static void retainsUnresolvedTurnAndGeneratesSessionKey() {
    User user = [SELECT Id FROM User WHERE Alias = 'aicons' LIMIT 1];
    System.runAs(user) {
      LOBA_RegistarConsumoIA.Request request = new LOBA_RegistarConsumoIA.Request();
      request.turnNumber = 1;
      request.observedActionCount = 0;
      request.userInput = 'Olá';

      Test.startTest();
      LOBA_RegistarConsumoIA.Response response = LOBA_RegistarConsumoIA.recordTurns(
        new List<LOBA_RegistarConsumoIA.Request>{ request }
      )[0];
      Test.stopTest();

      System.assertEquals(64, response.sessionKey.length());
      System.assertEquals('Unresolved', response.status);
      LOBA_AI_Consumption__c event = [
        SELECT
          LOBA_Opportunity__c,
          LOBA_Status__c,
          LOBA_Estimated_Flex_Credits__c
        FROM LOBA_AI_Consumption__c
        LIMIT 1
      ];
      System.assertEquals(null, event.LOBA_Opportunity__c);
      System.assertEquals('Unresolved', event.LOBA_Status__c);
      System.assertEquals(20, event.LOBA_Estimated_Flex_Credits__c);
    }
  }

  @IsTest
  static void stampsTheVersionOfTheAgentThatIsLive() {
    User user = [SELECT Id FROM User WHERE Alias = 'aicons' LIMIT 1];
    LOBA_RegistarConsumoIA.versionOverride = '31';
    System.runAs(user) {
      LOBA_RegistarConsumoIA.Request request = new LOBA_RegistarConsumoIA.Request();
      request.turnNumber = 1;
      request.observedActionCount = 0;

      Test.startTest();
      LOBA_RegistarConsumoIA.recordTurns(
        new List<LOBA_RegistarConsumoIA.Request>{ request }
      );
      Test.stopTest();

      System.assertEquals(
        '31',
        [SELECT LOBA_Agent_Version__c FROM LOBA_AI_Consumption__c LIMIT 1]
        .LOBA_Agent_Version__c,
        'The version comes from the agent, not from a constant in the class'
      );
    }
  }

  @IsTest
  static void stampsAVersionWhenTheRepCannotReadTheAgentSetup() {
    User user = [SELECT Id FROM User WHERE Alias = 'aicons' LIMIT 1];
    System.runAs(user) {
      LOBA_RegistarConsumoIA.Request request = new LOBA_RegistarConsumoIA.Request();
      request.turnNumber = 1;
      request.observedActionCount = 0;

      Test.startTest();
      LOBA_RegistarConsumoIA.Response response = LOBA_RegistarConsumoIA.recordTurns(
        new List<LOBA_RegistarConsumoIA.Request>{ request }
      )[0];
      Test.stopTest();

      System.assertEquals(
        true,
        response.recorded,
        'The lookup never blocks the record'
      );
      System.assert(
        String.isNotBlank(
          [SELECT LOBA_Agent_Version__c FROM LOBA_AI_Consumption__c LIMIT 1]
          .LOBA_Agent_Version__c
        ),
        'The active version, or «?» when the agent has none'
      );
    }
  }

  @IsTest
  static void controllerAggregatesCalculatedEvents() {
    User user = [SELECT Id FROM User WHERE Alias = 'aicons' LIMIT 1];
    System.runAs(user) {
      Opportunity opportunity = [SELECT Id FROM Opportunity LIMIT 1];
      insert new LOBA_AI_Consumption__c(
        LOBA_Event_Key__c = 'controller-event',
        LOBA_Session_Key__c = 'controller-session',
        LOBA_Turn__c = 1,
        LOBA_Opportunity__c = opportunity.Id,
        LOBA_User__c = UserInfo.getUserId(),
        LOBA_Agent_API_Name__c = 'LOBA_Quotation_Manager',
        LOBA_Occurred_At__c = System.now(),
        LOBA_Observed_Action_Count__c = 2,
        LOBA_Tracking_Action_Count__c = 1,
        LOBA_Internal_Lower__c = 10,
        LOBA_Internal_Central__c = 20,
        LOBA_Internal_Stress__c = 30,
        LOBA_Estimated_Total_Tokens__c = 20,
        LOBA_Estimated_Flex_Credits__c = 60,
        LOBA_Method_Version__c = 'test',
        LOBA_Status__c = 'Calculated'
      );

      Test.startTest();
      LOBA_AIConsumptionController.Summary summary = LOBA_AIConsumptionController.getSummary(
        opportunity.Id
      );
      Test.stopTest();

      System.assertEquals(1, summary.interactions);
      System.assertEquals(2, summary.observedActions);
      System.assertEquals(20, summary.estimatedTotalTokens);
      System.assertEquals(60, summary.estimatedFlexCredits);
      System.assertEquals(0.30, summary.estimatedActionCostEur);
    }
  }

  @IsTest
  static void scalesPdfScenarioByAssumedCalls() {
    System.assertEquals(10012, LOBA_RegistarConsumoIA.scale(350410, 35, 1));
  }
}
