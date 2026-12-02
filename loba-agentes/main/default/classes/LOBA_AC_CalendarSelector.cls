/**
 * Queries on the rep's calendar and clients for the Assistente Comercial's write actions ("LOBA AC Criar tarefa",
 * "LOBA AC Reagendar"): meetings that overlap a time, account addresses for meetings, the contacts of an account, the
 * people with a role on a deal and its decision-maker (the contact role of LOBA_AC_Config). Everything runs in user
 * mode: the agent sees and changes only what the rep could.
 */
public inherited sharing class LOBA_AC_CalendarSelector {
  private static final Integer MAX_ROWS = 2000;
  private static final String DECISION_MAKER = LOBA_AC_Config.get(
    LOBA_AC_Config.DECISION_MAKER_ROLE
  );

  private LOBA_AC_CalendarSelector() {
    // Static methods only.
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
   * Accounts with their name, billing address and parent account.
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
   * The decision-maker of each deal (the contact role of LOBA_AC_Config.DECISION_MAKER_ROLE, primary first).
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
   * the parent account, not on the client's own.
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
   * The user's open tasks that «LOBA AC Apagar tarefa ou reunião» may offer: not done, not the tasks Salesforce creates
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
    return (List<Task>) Database.queryWithBinds(
      'SELECT ' +
        deletableTaskFields() +
        ' FROM Task WHERE OwnerId = :ownerId AND IsClosed = FALSE' +
        ' AND (ActivityDate = NULL OR (ActivityDate >= :firstDay AND ActivityDate <= :lastDay))' +
        ' AND TaskSubtype NOT IN (\'Email\', \'ListEmail\')' +
        ' AND Id NOT IN (SELECT ActivityId FROM EmailMessage)' +
        ' ORDER BY ActivityDate NULLS LAST, CreatedDate LIMIT :MAX_ROWS',
      new Map<String, Object>{
        'ownerId' => ownerId,
        'firstDay' => firstDay,
        'lastDay' => lastDay,
        'MAX_ROWS' => MAX_ROWS
      },
      AccessLevel.USER_MODE
    );
  }

  /**
   * The user's own meetings not yet ended and starting before a day, not an invitee's copy.
   * @param ownerId The rep
   * @param now Now: meetings that have ended are left out
   * @param today Today in the organisation's zone: an all-day meeting of today has not ended (it is stored at
   * midnight GMT of its day)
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
      rows = Database.queryWithBinds(
        'SELECT ' +
          deletableTaskFields() +
          ' FROM Task WHERE Id = :recordId LIMIT 1',
        new Map<String, Object>{ 'recordId' => recordId },
        AccessLevel.USER_MODE
      );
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
   * The Event fields the delete needs. IsRecurrence2 exists only in orgs with Lightning recurrence, so the query is
   * dynamic and asks for it only when the org has it.
   */
  private static String deletableEventFields() {
    String fields =
      'Id, Subject, OwnerId, StartDateTime, EndDateTime, IsAllDayEvent, IsChild, IsGroupEvent, ' +
      'IsRecurrence, RecurrenceActivityId, WhatId, What.Name, WhoId, Who.Name, LOBA_Plano_Semana__c, SystemModstamp' +
      accountName();
    return Schema.SObjectType.Event.fields.getMap().containsKey('IsRecurrence2')
      ? fields + ', IsRecurrence2'
      : fields;
  }

  /** The Task fields the delete and the search need. */
  private static String deletableTaskFields() {
    return 'Id, Subject, OwnerId, ActivityDate, IsClosed, TaskSubtype, IsReminderSet, ReminderDateTime, ' +
      'IsRecurrence, RecurrenceActivityId, WhatId, What.Name, WhoId, Who.Name, LOBA_Plano_Semana__c, SystemModstamp' +
      accountName();
  }

  /**
   * The account the platform fills from the deal or the contact, so the rep's words can also be compared with its name.
   * Asked for only when the user can read accounts: a user-mode query fails whole on one field the user cannot read.
   */
  private static String accountName() {
    return Schema.SObjectType.Account.isAccessible() ? ', Account.Name' : '';
  }

  /**
   * A one-line address for the calendar: "Rua …, 1000-001 Lisboa".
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
