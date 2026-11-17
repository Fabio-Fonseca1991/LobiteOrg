/**
 * Queries on the rep's calendar for the Agente Comercial's write actions (Passo 6, task 5): the events and tasks a
 * week plan created (tagged with LOBA_Plano_Semana__c), meetings that overlap a time, account addresses for visits,
 * the contacts of an account and the decision-maker of a deal. Everything runs in user mode: the agent sees and
 * changes only what the rep could.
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
