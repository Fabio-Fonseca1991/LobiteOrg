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
