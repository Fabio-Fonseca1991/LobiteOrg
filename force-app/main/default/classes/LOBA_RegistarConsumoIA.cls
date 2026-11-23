/**
 * Deterministic end-of-turn instrumentation for the Quotation Manager.
 * Stores no conversation text. Token and credit values are estimates, never billing measurements.
 */
public with sharing class LOBA_RegistarConsumoIA {
  private static final String AGENT_NAME = 'LOBA_Quotation_Manager';
  private static final String METHOD = 'LOBITE-QM-v2.0-call-scaled-1.0';
  private static final Decimal FLEX_PER_ACTION = 20;
  private static final Decimal LOWER_PATH_TOKENS = 284340;
  private static final Decimal CENTRAL_PATH_TOKENS = 350410;
  private static final Decimal STRESS_PATH_TOKENS = 1701515;
  private static final Decimal LOWER_CENTRAL_PATH_CALLS = 35;
  private static final Decimal STRESS_PATH_CALLS = 51;

  public class Request {
    @InvocableVariable(label='Opportunity Id')
    public String opportunityId;
    @InvocableVariable(label='Quote Id')
    public String quoteId;
    @InvocableVariable(label='Session correlation key')
    public String sessionKey;
    @InvocableVariable(label='Turn number' required=true)
    public Decimal turnNumber;
    @InvocableVariable(label='Observed business action count' required=true)
    public Decimal observedActionCount;
    @InvocableVariable(label='Latest user input')
    public String userInput;
  }

  public class Response {
    @InvocableVariable(label='Session correlation key')
    public String sessionKey;
    @InvocableVariable(label='Recorded')
    public Boolean recorded;
    @InvocableVariable(label='Status')
    public String status;
  }

  @InvocableMethod(
    label='LOBA Record AI Consumption'
    description='Records a versioned Quotation Manager consumption estimate without storing conversation text.'
    category='LOBA'
  )
  public static List<Response> recordTurns(List<Request> requests) {
    List<Response> responses = new List<Response>();
    if (requests == null) {
      return responses;
    }
    for (Request request : requests) {
      responses.add(recordOne(request));
    }
    return responses;
  }

  private static Response recordOne(Request request) {
    Response response = new Response();
    response.sessionKey = request == null || String.isBlank(request.sessionKey)
      ? newSessionKey()
      : request.sessionKey.left(64);
    response.recorded = false;
    response.status = 'Failed';
    if (request == null || request.turnNumber == null) {
      return response;
    }

    try {
      Id opportunityId = validId(
        request.opportunityId,
        Opportunity.SObjectType
      );
      Id quoteId = validId(request.quoteId, Quote.SObjectType);
      if (quoteId != null) {
        List<Quote> quotes = [
          SELECT Id, OpportunityId
          FROM Quote
          WHERE Id = :quoteId
          WITH USER_MODE
          LIMIT 1
        ];
        if (!quotes.isEmpty()) {
          opportunityId = quotes[0].OpportunityId;
        }
      }

      Integer businessActions = request.observedActionCount == null
        ? 0
        : Math.max(0, request.observedActionCount.intValue());
      Integer trackerActions = 1;
      Decimal lowerCalls = businessActions + 1;
      Decimal centralCalls = businessActions + 1;
      Decimal stressCalls = businessActions + 2;
      Long inputCharacters = request.userInput == null
        ? 0
        : request.userInput.length();
      Long inputBytes = request.userInput == null
        ? 0
        : Blob.valueOf(request.userInput).size();

      LOBA_AI_Consumption__c event = new LOBA_AI_Consumption__c(
        LOBA_Event_Key__c = eventKey(response.sessionKey, request.turnNumber),
        LOBA_Session_Key__c = response.sessionKey,
        LOBA_Turn__c = request.turnNumber,
        LOBA_Opportunity__c = opportunityId,
        LOBA_Quote__c = quoteId,
        LOBA_User__c = UserInfo.getUserId(),
        LOBA_Agent_API_Name__c = AGENT_NAME,
        LOBA_Agent_Version__c = agentVersion(),
        LOBA_Occurred_At__c = System.now(),
        LOBA_Input_Characters__c = inputCharacters,
        LOBA_Input_UTF8_Bytes__c = inputBytes,
        LOBA_Observed_Action_Count__c = businessActions,
        LOBA_Tracking_Action_Count__c = trackerActions,
        LOBA_Internal_Lower__c = scale(
          LOWER_PATH_TOKENS,
          LOWER_CENTRAL_PATH_CALLS,
          lowerCalls
        ),
        LOBA_Internal_Central__c = scale(
          CENTRAL_PATH_TOKENS,
          LOWER_CENTRAL_PATH_CALLS,
          centralCalls
        ),
        LOBA_Internal_Stress__c = scale(
          STRESS_PATH_TOKENS,
          STRESS_PATH_CALLS,
          stressCalls
        ),
        LOBA_Estimated_Flex_Credits__c = (businessActions + trackerActions) *
          FLEX_PER_ACTION,
        LOBA_Method_Version__c = METHOD,
        LOBA_Status__c = opportunityId == null ? 'Unresolved' : 'Calculated',
        LOBA_Evidence_Basis__c = basis(businessActions)
      );
      event.LOBA_Estimated_Total_Tokens__c = event.LOBA_Internal_Central__c;

      List<Database.UpsertResult> results = Database.upsert(
        new List<LOBA_AI_Consumption__c>{ event },
        LOBA_AI_Consumption__c.Fields.LOBA_Event_Key__c,
        false,
        AccessLevel.USER_MODE
      );
      Database.UpsertResult result = results[0];
      response.recorded = result.isSuccess();
      response.status = result.isSuccess() ? event.LOBA_Status__c : 'Failed';
    } catch (Exception ignored) {
      // Consumption tracking must never change the commercial transaction outcome.
      response.status = 'Failed';
    }
    return response;
  }

  /** Replaces the lookup of the agent's live version in tests. */
  @TestVisible
  private static String versionOverride;
  private static String liveVersion;

  /**
   * The version of the agent that is live: its active BotVersion. Until 2026-11-23 this was the constant '29', so every
   * later version would have been recorded as 29. Read in system mode: it is the agent's own setup record, a rep cannot
   * read it, and only its number is kept. A draft preview is recorded as the live version. «?» when none is active.
   */
  private static String agentVersion() {
    if (versionOverride != null) {
      return versionOverride;
    }
    if (liveVersion == null) {
      liveVersion = '?';
      try {
        List<BotVersion> active = [
          SELECT VersionNumber
          FROM BotVersion
          WHERE BotDefinition.DeveloperName = :AGENT_NAME AND Status = 'Active'
          WITH SYSTEM_MODE
          ORDER BY VersionNumber DESC
          LIMIT 1
        ];
        if (!active.isEmpty()) {
          liveVersion = String.valueOf(active[0].VersionNumber);
        }
      } catch (Exception ignored) {
        // Consumption tracking must never change the commercial transaction outcome.
      }
    }
    return liveVersion;
  }

  @TestVisible
  private static Decimal scale(
    Decimal pathTokens,
    Decimal pathCalls,
    Decimal eventCalls
  ) {
    return (pathTokens *
      eventCalls /
      pathCalls)
      .setScale(0, RoundingMode.HALF_UP);
  }

  private static String basis(Integer businessActions) {
    return 'Observed: input character/UTF-8 byte counts and ' +
      businessActions +
      ' business action execution(s). Estimated: one deterministic tracking action, Flex Credits at 20/action, ' +
      'and PDF v2.0 internal-token scenarios scaled by assumed calls. Unavailable: final response tokens, actual model tokens and billed credits.';
  }

  private static Id validId(String value, Schema.SObjectType expectedType) {
    if (String.isBlank(value)) {
      return null;
    }
    try {
      Id candidate = (Id) value;
      return candidate.getSObjectType() == expectedType ? candidate : null;
    } catch (Exception ignored) {
      return null;
    }
  }

  private static String newSessionKey() {
    Blob seed = Blob.valueOf(
      UserInfo.getUserId() +
        '|' +
        System.now().getTime() +
        '|' +
        Crypto.getRandomLong()
    );
    return EncodingUtil.convertToHex(Crypto.generateDigest('SHA-256', seed))
      .toLowerCase();
  }

  private static String eventKey(String sessionKey, Decimal turnNumber) {
    Blob seed = Blob.valueOf(
      AGENT_NAME + '|' + sessionKey + '|' + String.valueOf(turnNumber)
    );
    return EncodingUtil.convertToHex(Crypto.generateDigest('SHA-256', seed))
      .toLowerCase();
  }
}
