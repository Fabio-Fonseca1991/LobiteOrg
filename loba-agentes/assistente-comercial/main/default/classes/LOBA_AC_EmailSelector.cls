/**
 * Queries behind the Agente Comercial's emails to answer. Client emails are standard Enhanced Email
 * records (EmailMessage, Incoming), as Einstein Activity Capture and the Outlook and Gmail integrations save them;
 * Salesforce links each one to a Task. Every query runs in user mode, so the agent only sees what the rep may see;
 * empty input gives empty results. The two queries that read a deal's value are dynamic: the value field is the org's
 * own (LOBA_Config_Org__mdt Campo_Valor, checked against the schema by LOBA_AC_CampoValor), and every value is a bind.
 */
public inherited sharing class LOBA_AC_EmailSelector {
  /** Most rows a query reads (tests lower it to prove which rows stay). */
  @TestVisible
  private static Integer maxRows = 200;
  /** New (0) or Read (1): received and not marked Replied (2). */
  private static final Set<String> NOT_REPLIED = new Set<String>{ '0', '1' };
  private static final Set<String> TO_USER = new Set<String>{
    'ToAddress',
    'CcAddress'
  };
  private static final String FROM_ADDRESS = 'FromAddress';
  /** What weighs on an email besides the deal's value (Amount and the org's value field, LOBA_AC_CampoValor). */
  private static final List<String> DEAL_FIELDS = new List<String>{
    'Id',
    'Name',
    'StageName',
    'CloseDate',
    'Account.Type',
    'SyncedQuote.ExpirationDate'
  };

  /**
   * Client emails sent to a user since a moment and not marked Replied, newest first, each with its sender. At most
   * maxRows: in a busy mailbox the oldest beyond them are left out, never the newest (the caller ranks what comes).
   * @param userId The rep
   * @param since Oldest message date to include
   * @return EmailMessages with subject, text, sender, date, related record and the FromAddress relation
   */
  public static List<EmailMessage> selectNotReplied(Id userId, Datetime since) {
    if (userId == null || since == null) {
      return new List<EmailMessage>();
    }
    return [
      SELECT
        Id,
        Subject,
        TextBody,
        HtmlBody,
        FromName,
        FromAddress,
        MessageDate,
        Status,
        RelatedToId,
        (
          SELECT RelationId
          FROM EmailMessageRelations
          WHERE RelationType = :FROM_ADDRESS
          LIMIT 1
        )
      FROM EmailMessage
      WHERE
        Incoming = TRUE
        AND Status IN :NOT_REPLIED
        AND MessageDate >= :since
        AND Id IN (
          SELECT EmailMessageId
          FROM EmailMessageRelation
          WHERE RelationId = :userId AND RelationType IN :TO_USER
        )
      WITH USER_MODE
      ORDER BY MessageDate DESC
      LIMIT :maxRows
    ];
  }

  /**
   * How many client emails a user received since a moment, answered or not (the week status counts the answered ones
   * as these minus those still to answer).
   * @param userId The rep
   * @param since Oldest message date to count
   * @return The number of emails
   */
  public static Integer countClientEmailsSince(Id userId, Datetime since) {
    if (userId == null || since == null) {
      return 0;
    }
    return [
      SELECT COUNT()
      FROM EmailMessage
      WHERE
        Incoming = TRUE
        AND MessageDate >= :since
        AND Id IN (
          SELECT EmailMessageId
          FROM EmailMessageRelation
          WHERE RelationId = :userId AND RelationType IN :TO_USER
        )
      WITH USER_MODE
    ];
  }

  /**
   * When the rep last reached each contact since a moment: an email to him, a completed task (a call, an email
   * logged as a task; the tasks of received emails don't count) or a meeting that has started.
   * @param contactIds Contacts
   * @param since Oldest moment to look at
   * @param now Now (meetings after it haven't happened)
   * @return Latest moment by contact Id, only for contacts reached
   */
  public static Map<Id, Datetime> selectLastReached(
    Set<Id> contactIds,
    Datetime since,
    Datetime now
  ) {
    Map<Id, Datetime> lastByContact = new Map<Id, Datetime>();
    if (contactIds == null || contactIds.isEmpty() || since == null) {
      return lastByContact;
    }
    for (EmailMessageRelation sent : [
      SELECT RelationId, EmailMessage.MessageDate
      FROM EmailMessageRelation
      WHERE
        RelationId IN :contactIds
        AND RelationType IN :TO_USER
        AND EmailMessage.Incoming = FALSE
        AND EmailMessage.MessageDate >= :since
      WITH USER_MODE
      LIMIT :maxRows
    ]) {
      keepLatest(lastByContact, sent.RelationId, sent.EmailMessage.MessageDate);
    }
    for (Task done : [
      SELECT WhoId, ActivityDate, CreatedDate
      FROM Task
      WHERE
        WhoId IN :contactIds
        AND IsClosed = TRUE
        AND ActivityDate >= :LOBA_AC_DataHora.localDay(since)
        AND Id NOT IN (
          SELECT ActivityId
          FROM EmailMessage
          WHERE Incoming = TRUE
        )
      WITH USER_MODE
      LIMIT :maxRows
    ]) {
      keepLatest(lastByContact, done.WhoId, momentOf(done));
    }
    // A meeting the rep said didn't happen (Não realizada, Reagendada) didn't reach the client.
    for (Event meeting : [
      SELECT WhoId, StartDateTime
      FROM Event
      WHERE
        WhoId IN :contactIds
        AND StartDateTime >= :since
        AND StartDateTime <= :now
        AND (LOBA_Resultado__c = NULL
        OR LOBA_Resultado__c = 'Realizada')
      WITH USER_MODE
      LIMIT :maxRows
    ]) {
      keepLatest(lastByContact, meeting.WhoId, meeting.StartDateTime);
    }
    return lastByContact;
  }

  /**
   * Contacts with what the agent says about them.
   * @param contactIds Contacts
   * @return Contacts with name, title, preferred channel and account
   */
  public static Map<Id, Contact> selectContacts(Set<Id> contactIds) {
    if (contactIds == null || contactIds.isEmpty()) {
      return new Map<Id, Contact>();
    }
    return new Map<Id, Contact>(
      [
        SELECT Id, Name, Title, LOBA_Canal_Preferido__c, AccountId
        FROM Contact
        WHERE Id IN :contactIds
        WITH USER_MODE
      ]
    );
  }

  /**
   * The contacts' roles on open opportunities, biggest deal first.
   * @param contactIds Contacts
   * @return Contact roles with the opportunity Id and the role
   */
  public static List<OpportunityContactRole> selectOpenRoles(
    Set<Id> contactIds
  ) {
    if (contactIds == null || contactIds.isEmpty()) {
      return new List<OpportunityContactRole>();
    }
    return Database.queryWithBinds(
      'SELECT ContactId, OpportunityId, Role FROM OpportunityContactRole' +
        ' WHERE ContactId IN :contactIds AND Opportunity.IsClosed = FALSE ORDER BY ' +
        LOBA_AC_CampoValor.orderBy('Opportunity') +
        ' LIMIT :maxRows',
      new Map<String, Object>{
        'contactIds' => contactIds,
        'maxRows' => maxRows
      },
      AccessLevel.USER_MODE
    );
  }

  /**
   * Open opportunities with the facts that weigh on an email.
   * @param opportunityIds Opportunities
   * @return Open opportunities by Id with name, stage, value, close date, account type and proposal validity
   */
  public static Map<Id, Opportunity> selectOpenDeals(Set<Id> opportunityIds) {
    if (opportunityIds == null || opportunityIds.isEmpty()) {
      return new Map<Id, Opportunity>();
    }
    return new Map<Id, Opportunity>(
      (List<Opportunity>) Database.queryWithBinds(
        'SELECT ' +
          String.join(LOBA_AC_CampoValor.selectFields(DEAL_FIELDS), ', ') +
          ' FROM Opportunity WHERE Id IN :opportunityIds AND IsClosed = FALSE',
        new Map<String, Object>{ 'opportunityIds' => opportunityIds },
        AccessLevel.USER_MODE
      )
    );
  }

  /**
   * A task's moment: when it was logged if that was on its day, else the end of its local day (logged later).
   */
  private static Datetime momentOf(Task done) {
    if (
      done.CreatedDate != null &&
      LOBA_AC_DataHora.localDay(done.CreatedDate) == done.ActivityDate
    ) {
      return done.CreatedDate;
    }
    return LOBA_AC_DataHora.inZone(
      done.ActivityDate,
      Time.newInstance(23, 59, 0, 0)
    );
  }

  private static void keepLatest(
    Map<Id, Datetime> lastByContact,
    Id contactId,
    Datetime candidate
  ) {
    if (contactId == null || candidate == null) {
      return;
    }
    Datetime current = lastByContact.get(contactId);
    if (current == null || candidate > current) {
      lastByContact.put(contactId, candidate);
    }
  }
}
