/**
 * Queries on the rep's calendar for the Agente Comercial's write actions (Passo 6, task 5): the events and tasks a
 * week plan created (tagged with LOBA_Plano_Semana__c), meetings that overlap a time, account addresses for visits,
 * the contacts of an account and the decision-maker of a deal. Everything runs in user mode: the agent sees and
 * changes only what the rep could.
 */
public inherited sharing class LOBA_CalendarSelector {
  private static final Integer MAX_ROWS = 2000;
  private static String DECISION_MAKER {
    get {
      return LOBA_Config.decisionMakerRole();
    }
  }

  private LOBA_CalendarSelector() {
    // Static methods only.
  }

  /**
   * Events a user owns that the week plans created.
   * @param ownerId User Id
   * @param weeks Plan weeks (LOBA_Plano_Semana__c, e.g. 2026-W43)
   * @return Events with Subject, WhatId, ActivityDate, StartDateTime, the week, and when each was created and last
   *   changed
   */
  public static List<Event> selectPlanEvents(Id ownerId, Set<String> weeks) {
    return [
      SELECT
        Id,
        Subject,
        WhatId,
        ActivityDate,
        StartDateTime,
        LOBA_Plano_Semana__c,
        CreatedDate,
        LastModifiedDate
      FROM Event
      WHERE OwnerId = :ownerId AND LOBA_Plano_Semana__c IN :weeks
      WITH USER_MODE
      ORDER BY StartDateTime
      LIMIT :MAX_ROWS
    ];
  }

  /**
   * Tasks a user owns that the week plans created.
   * @param ownerId User Id
   * @param weeks Plan weeks
   * @return Tasks with Subject, WhatId, ActivityDate, IsClosed, the week, and when each was created and last changed
   */
  public static List<Task> selectPlanTasks(Id ownerId, Set<String> weeks) {
    return [
      SELECT
        Id,
        Subject,
        WhatId,
        ActivityDate,
        IsClosed,
        LOBA_Plano_Semana__c,
        CreatedDate,
        LastModifiedDate
      FROM Task
      WHERE OwnerId = :ownerId AND LOBA_Plano_Semana__c IN :weeks
      WITH USER_MODE
      ORDER BY ActivityDate
      LIMIT :MAX_ROWS
    ];
  }

  /**
   * The latest plan week that still has a future event or an open task of the user.
   * @param ownerId User Id
   * @param now Now
   * @return The week (e.g. 2026-W43); null when no plan has anything left
   */
  public static String selectLatestOpenPlanWeek(Id ownerId, Datetime now) {
    String latest = null;
    for (Event planned : [
      SELECT LOBA_Plano_Semana__c
      FROM Event
      WHERE
        OwnerId = :ownerId
        AND LOBA_Plano_Semana__c != NULL
        AND StartDateTime >= :now
      WITH USER_MODE
      ORDER BY LOBA_Plano_Semana__c DESC
      LIMIT 1
    ]) {
      latest = planned.LOBA_Plano_Semana__c;
    }
    for (Task planned : [
      SELECT LOBA_Plano_Semana__c
      FROM Task
      WHERE
        OwnerId = :ownerId
        AND LOBA_Plano_Semana__c != NULL
        AND IsClosed = FALSE
      WITH USER_MODE
      ORDER BY LOBA_Plano_Semana__c DESC
      LIMIT 1
    ]) {
      if (latest == null || planned.LOBA_Plano_Semana__c > latest) {
        latest = planned.LOBA_Plano_Semana__c;
      }
    }
    return latest;
  }

  /**
   * A user's events between two instants (for clashes with new meetings).
   * @param ownerId User Id
   * @param starts Start of the period
   * @param ends End of the period
   * @return Events with Subject and times, by start
   */
  public static List<Event> selectOverlapping(
    Id ownerId,
    Datetime starts,
    Datetime ends
  ) {
    return [
      SELECT Id, Subject, StartDateTime, EndDateTime, IsAllDayEvent
      FROM Event
      WHERE
        OwnerId = :ownerId
        AND StartDateTime < :ends
        AND EndDateTime > :starts
      WITH USER_MODE
      ORDER BY StartDateTime
      LIMIT :MAX_ROWS
    ];
  }

  /**
   * Accounts with their name, billing address and Conta-mãe.
   * @param accountIds Account Ids
   * @return Accounts by Id
   */
  public static Map<Id, Account> selectAddresses(Set<Id> accountIds) {
    return new Map<Id, Account>(
      [
        SELECT Id, Name, BillingStreet, BillingPostalCode, BillingCity, ParentId
        FROM Account
        WHERE Id IN :accountIds
        WITH USER_MODE
      ]
    );
  }

  /**
   * Opportunities with their account.
   * @param opportunityIds Opportunity Ids
   * @return Opportunities by Id (only those the user can see)
   */
  public static Map<Id, Opportunity> selectOpportunities(
    Set<Id> opportunityIds
  ) {
    return new Map<Id, Opportunity>(
      [
        SELECT Id, Name, AccountId, Account.Name
        FROM Opportunity
        WHERE Id IN :opportunityIds
        WITH USER_MODE
      ]
    );
  }

  /**
   * The contacts of some accounts.
   * @param accountIds Account Ids
   * @return Contacts with AccountId, Name and preferred channel, by name
   */
  public static List<Contact> selectContacts(Set<Id> accountIds) {
    return [
      SELECT Id, AccountId, Name, LOBA_Canal_Preferido__c
      FROM Contact
      WHERE AccountId IN :accountIds
      WITH USER_MODE
      ORDER BY Name
      LIMIT :MAX_ROWS
    ];
  }

  /**
   * The decision-maker of each deal (contact role Decisor, primary first).
   * @param opportunityIds Opportunity Ids
   * @return Contact by opportunity Id, only for deals that have one
   */
  public static Map<Id, Contact> selectDecisionMakers(Set<Id> opportunityIds) {
    Map<Id, Contact> byOpportunity = new Map<Id, Contact>();
    for (OpportunityContactRole role : [
      SELECT
        OpportunityId,
        ContactId,
        Contact.Name,
        Contact.LOBA_Canal_Preferido__c
      FROM OpportunityContactRole
      WHERE OpportunityId IN :opportunityIds AND Role = :DECISION_MAKER
      WITH USER_MODE
      ORDER BY IsPrimary DESC, CreatedDate
    ]) {
      if (!byOpportunity.containsKey(role.OpportunityId)) {
        byOpportunity.put(role.OpportunityId, role.Contact);
      }
    }
    return byOpportunity;
  }

  /**
   * Everyone with a role on each deal (any role, primary first), wherever their account is: a group's buyer sits on
   * the Entidade, not on the establishment.
   * @param opportunityIds Opportunity Ids
   * @return Contacts by opportunity Id, only for deals that have one
   */
  public static Map<Id, List<Contact>> selectDealContacts(
    Set<Id> opportunityIds
  ) {
    Map<Id, List<Contact>> byOpportunity = new Map<Id, List<Contact>>();
    for (OpportunityContactRole role : [
      SELECT
        OpportunityId,
        ContactId,
        Contact.Name,
        Contact.AccountId,
        Contact.LOBA_Canal_Preferido__c
      FROM OpportunityContactRole
      WHERE OpportunityId IN :opportunityIds
      WITH USER_MODE
      ORDER BY IsPrimary DESC, CreatedDate
      LIMIT :MAX_ROWS
    ]) {
      if (role.Contact == null) {
        continue;
      }
      if (!byOpportunity.containsKey(role.OpportunityId)) {
        byOpportunity.put(role.OpportunityId, new List<Contact>());
      }
      byOpportunity.get(role.OpportunityId).add(role.Contact);
    }
    return byOpportunity;
  }

  /**
   * The user's open tasks that «LOBA Apagar tarefa ou reunião» may offer: not done, not the tasks Salesforce creates
   * for emails, due within a window around today or with no due date. Recurring and protected ones are still returned:
   * the action explains why it refuses them.
   * @param ownerId The rep
   * @param firstDay Earliest due date
   * @param lastDay Latest due date
   * @return Tasks with what the refusals and the summary need, by due date (no date last)
   */
  public static List<Task> selectDeletableTasks(
    Id ownerId,
    Date firstDay,
    Date lastDay
  ) {
    return [
      SELECT
        Id,
        Subject,
        OwnerId,
        ActivityDate,
        IsClosed,
        TaskSubtype,
        IsReminderSet,
        ReminderDateTime,
        IsRecurrence,
        RecurrenceActivityId,
        WhatId,
        What.Name,
        WhoId,
        Who.Name,
        LOBA_Plano_Semana__c,
        SystemModstamp
      FROM Task
      WHERE
        OwnerId = :ownerId
        AND IsClosed = FALSE
        AND (ActivityDate = NULL
        OR (ActivityDate >= :firstDay
        AND ActivityDate <= :lastDay))
        AND TaskSubtype NOT IN ('Email', 'ListEmail')
        AND Id NOT IN (SELECT ActivityId FROM EmailMessage)
      WITH USER_MODE
      ORDER BY ActivityDate NULLS LAST, CreatedDate
      LIMIT :MAX_ROWS
    ];
  }

  /**
   * The user's own meetings not yet ended and starting before a day, not an invitee's copy.
   * @param ownerId The rep
   * @param now Now: meetings that have ended are left out
   * @param today Today in the company's zone: an all-day meeting of today has not ended (it is stored at midnight GMT
   * of its day)
   * @param until Latest start (excluded)
   * @return Events with what the refusals and the summary need, by start
   */
  public static List<Event> selectDeletableEvents(
    Id ownerId,
    Datetime now,
    Date today,
    Datetime until
  ) {
    return (List<Event>) Database.queryWithBinds(
      'SELECT ' +
        deletableEventFields() +
        ' FROM Event WHERE OwnerId = :ownerId AND IsChild = FALSE' +
        ' AND (EndDateTime > :now OR (IsAllDayEvent = TRUE AND EndDateTime >= :dayStart))' +
        ' AND StartDateTime < :until' +
        ' ORDER BY StartDateTime LIMIT :MAX_ROWS',
      new Map<String, Object>{
        'ownerId' => ownerId,
        'now' => now,
        'dayStart' => Datetime.newInstanceGmt(
          today,
          Time.newInstance(0, 0, 0, 0)
        ),
        'until' => until,
        'MAX_ROWS' => MAX_ROWS
      },
      AccessLevel.USER_MODE
    );
  }

  /**
   * One task or one meeting, read again by Id with every field the refusals need.
   * @param recordId A Task or Event Id
   * @return The record; null when it is gone, not visible or neither a task nor a meeting
   */
  public static SObject selectActivity(Id recordId) {
    if (recordId == null) {
      return null;
    }
    Schema.SObjectType type = recordId.getSobjectType();
    List<SObject> rows;
    if (type == Schema.Task.SObjectType) {
      rows = [
        SELECT
          Id,
          Subject,
          OwnerId,
          ActivityDate,
          IsClosed,
          TaskSubtype,
          IsReminderSet,
          ReminderDateTime,
          IsRecurrence,
          RecurrenceActivityId,
          WhatId,
          What.Name,
          WhoId,
          Who.Name,
          LOBA_Plano_Semana__c,
          SystemModstamp
        FROM Task
        WHERE Id = :recordId
        WITH USER_MODE
        LIMIT 1
      ];
    } else if (type == Schema.Event.SObjectType) {
      rows = Database.queryWithBinds(
        'SELECT ' +
          deletableEventFields() +
          ' FROM Event WHERE Id = :recordId LIMIT 1',
        new Map<String, Object>{ 'recordId' => recordId },
        AccessLevel.USER_MODE
      );
    } else {
      return null;
    }
    return rows.isEmpty() ? null : rows[0];
  }

  /**
   * Whether an email is saved on a task (what Salesforce does for a logged email).
   * @param taskId A task Id
   * @return True when an EmailMessage points at it
   */
  public static Boolean hasEmail(Id taskId) {
    if (taskId == null) {
      return false;
    }
    return ![
        SELECT Id
        FROM EmailMessage
        WHERE ActivityId = :taskId
        WITH USER_MODE
        LIMIT 1
      ]
      .isEmpty();
  }

  /**
   * The Event fields the delete needs, and the week status's Resultado that numbers the candidates. IsRecurrence2
   * exists only in orgs with Lightning recurrence, so the query is dynamic and asks for it only when the org has it.
   */
  private static String deletableEventFields() {
    String fields =
      'Id, Subject, OwnerId, StartDateTime, EndDateTime, IsAllDayEvent, IsChild, IsGroupEvent, ' +
      'IsRecurrence, RecurrenceActivityId, WhatId, What.Name, WhoId, Who.Name, LOBA_Plano_Semana__c, ' +
      'LOBA_Resultado__c, SystemModstamp';
    return Schema.SObjectType.Event.fields.getMap().containsKey('IsRecurrence2')
      ? fields + ', IsRecurrence2'
      : fields;
  }

  /**
   * A one-line address for the calendar: "Rua …, 8200-001 Albufeira".
   * @param record Account with billing address fields
   * @return The address; null when it has none
   */
  public static String addressOf(Account record) {
    if (record == null) {
      return null;
    }
    List<String> parts = new List<String>();
    if (String.isNotBlank(record.BillingStreet)) {
      parts.add(record.BillingStreet.normalizeSpace());
    }
    String town = ((record.BillingPostalCode ?? '') +
      ' ' +
      (record.BillingCity ?? ''))
      .normalizeSpace();
    if (String.isNotBlank(town)) {
      parts.add(town);
    }
    return parts.isEmpty() ? null : String.join(parts, ', ').left(255);
  }
}
