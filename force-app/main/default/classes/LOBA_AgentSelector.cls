/**
 * Queries behind the Agente Comercial's account and pipeline actions (Passo 6): accounts with the fields the
 * summary and the signals read, the rep's open deals and establishments, last interactions and recent purchases.
 * Every query runs in user mode, so the agent only sees what the rep may see; empty input gives empty results.
 */
public inherited sharing class LOBA_AgentSelector {
  private static final String ACCOUNT_FIELDS =
    'Id, Name, OwnerId, RecordType.DeveloperName, Type, BillingCity, ParentId, Parent.Name, Parent.LOBA_Gestao__c, ' +
    'Parent.LOBA_Num_Unidades__c, Parent.LOBA_Compras_Centralizadas__c, Parent.LOBA_Apoio_Financeiro__c, ' +
    'Parent.LOBA_Prazo_Apoio__c, LOBA_Tipo_Estabelecimento__c, LOBA_Categoria__c, LOBA_Classificacao__c, ' +
    'LOBA_Num_Quartos__c, LOBA_Lugares__c, LOBA_Refeicoes_Dia__c, LOBA_Potencial__c, LOBA_Perfil__c, ' +
    'LOBA_Regiao__c, LOBA_Zona__c, LOBA_CAE__c, LOBA_Gestao__c, LOBA_Num_Unidades__c, ' +
    'LOBA_Compras_Centralizadas__c, LOBA_Sazonalidade__c, LOBA_Meses_Epoca_Alta__c, LOBA_Meses_Fechado__c, ' +
    'LOBA_Fornecedor_Atual__c, LOBA_Fim_Contrato_Assistencia__c, LOBA_Ano_Ultima_Remodelacao__c, ' +
    'LOBA_Apoio_Financeiro__c, LOBA_Prazo_Apoio__c, LOBA_Ultima_Encomenda__c, ' +
    // Conta corrente (LOBA_ContaCorrente.FIELDS): the account's own balance and its Conta-mãe's.
    'LOBA_Limite_Credito__c, LOBA_Saldo_Aberto__c, LOBA_Valor_Vencido__c, LOBA_Dias_Atraso_Max__c, ' +
    'LOBA_Saldo_Atualizado_Em__c, Parent.LOBA_Limite_Credito__c, Parent.LOBA_Saldo_Aberto__c, ' +
    'Parent.LOBA_Valor_Vencido__c, Parent.LOBA_Dias_Atraso_Max__c, Parent.LOBA_Saldo_Atualizado_Em__c';
  private static String ESTABLISHMENT {
    get {
      return LOBA_Config.siteRecordType();
    }
  }
  private static Set<String> RECORD_TYPES {
    get {
      return LOBA_Config.opportunityRecordTypes();
    }
  }
  private static final Integer MAX_ROWS = 2000;

  private LOBA_AgentSelector() {
    // Static methods only.
  }

  /**
   * Accounts by Id.
   * @param accountIds Account Ids
   * @return Accounts with the summary and signal fields
   */
  public static List<Account> selectAccounts(Set<Id> accountIds) {
    if (accountIds == null || accountIds.isEmpty()) {
      return new List<Account>();
    }
    return Database.queryWithBinds(
      'SELECT ' +
        ACCOUNT_FIELDS +
        ' FROM Account WHERE Id IN :accountIds ORDER BY Name',
      new Map<String, Object>{ 'accountIds' => accountIds },
      AccessLevel.USER_MODE
    );
  }

  /**
   * Establishments of the entities (Conta-mãe).
   * @param parentIds Entity Ids
   * @return Child accounts with the summary and signal fields, by name
   */
  public static List<Account> selectChildAccounts(Set<Id> parentIds) {
    if (parentIds == null || parentIds.isEmpty()) {
      return new List<Account>();
    }
    return Database.queryWithBinds(
      'SELECT ' +
        ACCOUNT_FIELDS +
        ' FROM Account WHERE ParentId IN :parentIds ORDER BY Name',
      new Map<String, Object>{ 'parentIds' => parentIds },
      AccessLevel.USER_MODE
    );
  }

  /**
   * Establishments a user owns.
   * @param ownerId User Id
   * @return Establishments with the summary and signal fields, by name
   */
  public static List<Account> selectOwnedEstablishments(Id ownerId) {
    return Database.queryWithBinds(
      'SELECT ' +
        ACCOUNT_FIELDS +
        ' FROM Account WHERE OwnerId = :ownerId AND RecordType.DeveloperName = :recordType ORDER BY Name LIMIT :maxRows',
      new Map<String, Object>{
        'ownerId' => ownerId,
        'recordType' => ESTABLISHMENT,
        'maxRows' => MAX_ROWS
      },
      AccessLevel.USER_MODE
    );
  }

  /**
   * Open LOBA opportunities of the accounts.
   * @param accountIds Account Ids
   * @return Opportunities with Id and AccountId
   */
  public static List<Opportunity> selectOpenOpportunities(Set<Id> accountIds) {
    if (accountIds == null || accountIds.isEmpty()) {
      return new List<Opportunity>();
    }
    return [
      SELECT Id, AccountId
      FROM Opportunity
      WHERE
        AccountId IN :accountIds
        AND IsClosed = FALSE
        AND RecordType.DeveloperName IN :RECORD_TYPES
      WITH USER_MODE
      ORDER BY CloseDate
    ];
  }

  /**
   * Open LOBA opportunities a user owns, optionally closing by a date.
   * @param ownerId User Id
   * @param closeUntil Last close date to include (overdue ones included); null for all
   * @return Opportunity Ids
   */
  public static Set<Id> selectOwnedOpenOpportunityIds(
    Id ownerId,
    Date closeUntil
  ) {
    Date until = closeUntil ?? Date.newInstance(4000, 12, 31);
    return new Map<Id, Opportunity>(
        [
          SELECT Id
          FROM Opportunity
          WHERE
            OwnerId = :ownerId
            AND IsClosed = FALSE
            AND RecordType.DeveloperName IN :RECORD_TYPES
            AND CloseDate <= :until
          WITH USER_MODE
          LIMIT :MAX_ROWS
        ]
      )
      .keySet();
  }

  /**
   * Open LOBA opportunities with their owner, closing on or before a date: one owner's, or every one the user can
   * see when ownerId is null (the team view of a user with View All Data).
   * @param ownerId User Id, or null for all the user can see
   * @param closeUntil Last close date included; null for no limit
   * @return Opportunities with OwnerId and Owner.Name, by Id
   */
  public static Map<Id, Opportunity> selectOpenOpportunitiesWithOwner(
    Id ownerId,
    Date closeUntil
  ) {
    Date until = closeUntil ?? Date.newInstance(4000, 12, 31);
    String ownerFilter = ownerId == null ? '' : ' AND OwnerId = :ownerId';
    return new Map<Id, Opportunity>(
      (List<Opportunity>) Database.queryWithBinds(
        'SELECT Id, OwnerId, Owner.Name FROM Opportunity' +
          ' WHERE IsClosed = FALSE AND RecordType.DeveloperName IN :recordTypes AND CloseDate <= :until' +
          ownerFilter +
          ' LIMIT :maxRows',
        new Map<String, Object>{
          'recordTypes' => RECORD_TYPES,
          'until' => until,
          'ownerId' => ownerId,
          'maxRows' => MAX_ROWS
        },
        AccessLevel.USER_MODE
      )
    );
  }

  /**
   * Last completed task or past meeting per account (on the account or on its opportunities).
   * @param accountIds Account Ids
   * @param upTo Last day to count (today)
   * @return Date by account Id, only for accounts with an interaction
   */
  public static Map<Id, Date> selectLastInteractionDates(
    Set<Id> accountIds,
    Date upTo
  ) {
    Map<Id, Date> lastByAccount = new Map<Id, Date>();
    if (accountIds == null || accountIds.isEmpty()) {
      return lastByAccount;
    }
    for (Task done : [
      SELECT AccountId, ActivityDate
      FROM Task
      WHERE
        AccountId IN :accountIds
        AND IsClosed = TRUE
        AND ActivityDate <= :upTo
      WITH USER_MODE
      ORDER BY ActivityDate DESC
      LIMIT :MAX_ROWS
    ]) {
      keepLatest(lastByAccount, done.AccountId, done.ActivityDate);
    }
    // A meeting the rep said didn't happen (Não realizada, Reagendada) is no contact.
    for (Event meeting : [
      SELECT AccountId, ActivityDate
      FROM Event
      WHERE
        AccountId IN :accountIds
        AND ActivityDate <= :upTo
        AND (LOBA_Resultado__c = NULL
        OR LOBA_Resultado__c = 'Realizada')
      WITH USER_MODE
      ORDER BY ActivityDate DESC
      LIMIT :MAX_ROWS
    ]) {
      keepLatest(lastByAccount, meeting.AccountId, meeting.ActivityDate);
    }
    return lastByAccount;
  }

  /**
   * Won opportunities of the accounts since a date, newest first, with their product families.
   * @param accountIds Account Ids
   * @param fromDate First close date to include
   * @return Won opportunities with Amount, CloseDate and line item families
   */
  public static List<Opportunity> selectWonSince(
    Set<Id> accountIds,
    Date fromDate
  ) {
    if (accountIds == null || accountIds.isEmpty()) {
      return new List<Opportunity>();
    }
    return [
      SELECT
        Id,
        AccountId,
        Amount,
        CloseDate,
        (SELECT Product2.Family FROM OpportunityLineItems)
      FROM Opportunity
      WHERE AccountId IN :accountIds AND IsWon = TRUE AND CloseDate >= :fromDate
      WITH USER_MODE
      ORDER BY CloseDate DESC
    ];
  }

  /**
   * Accounts for the week plan, with their geocode: the establishments a user owns plus other accounts by Id
   * (the accounts of his deals).
   * @param ownerId User Id
   * @param accountIds Other account Ids
   * @return Accounts with the summary and signal fields and BillingLatitude/BillingLongitude, by name
   */
  public static List<Account> selectPlanAccounts(
    Id ownerId,
    Set<Id> accountIds
  ) {
    return Database.queryWithBinds(
      'SELECT ' +
        ACCOUNT_FIELDS +
        ', BillingLatitude, BillingLongitude FROM Account' +
        ' WHERE (OwnerId = :ownerId AND RecordType.DeveloperName = :recordType) OR Id IN :accountIds' +
        ' ORDER BY Name LIMIT :maxRows',
      new Map<String, Object>{
        'ownerId' => ownerId,
        'recordType' => ESTABLISHMENT,
        'accountIds' => accountIds ?? new Set<Id>(),
        'maxRows' => MAX_ROWS
      },
      AccessLevel.USER_MODE
    );
  }

  /**
   * The most recent risk alert of each deal.
   * @param opportunityIds Opportunity Ids
   * @return Alert by opportunity Id, only for deals that have one
   */
  public static Map<Id, LOBA_Alerta__c> selectLatestAlerts(
    Set<Id> opportunityIds
  ) {
    Map<Id, LOBA_Alerta__c> latest = new Map<Id, LOBA_Alerta__c>();
    if (opportunityIds == null || opportunityIds.isEmpty()) {
      return latest;
    }
    for (LOBA_Alerta__c alert : [
      SELECT
        LOBA_Oportunidade__c,
        CreatedDate,
        LOBA_Estado__c,
        LOBA_Email_Enviado_Em__c,
        LOBA_Escalado_Em__c,
        LOBA_Tratado_Em__c,
        LOBA_Como_Tratado__c
      FROM LOBA_Alerta__c
      WHERE LOBA_Oportunidade__c IN :opportunityIds
      WITH USER_MODE
      ORDER BY CreatedDate DESC
    ]) {
      if (!latest.containsKey(alert.LOBA_Oportunidade__c)) {
        latest.put(alert.LOBA_Oportunidade__c, alert);
      }
    }
    return latest;
  }

  /**
   * What the pitch reads beyond the deal's context: the validated needs, the account's deadlines (season, closed
   * months, assistance contract, financial support, also the group's), its kitchen age and warehouse distance, and
   * the doubts recorded on each proposal.
   * @param opportunityIds Opportunity Ids
   * @return Opportunities by Id, with their Quotes (Id and LOBA_Duvidas__c)
   */
  public static Map<Id, Opportunity> selectPitchFacts(Set<Id> opportunityIds) {
    if (opportunityIds == null || opportunityIds.isEmpty()) {
      return new Map<Id, Opportunity>();
    }
    return new Map<Id, Opportunity>(
      [
        SELECT
          Id,
          LOBA_Necessidades_Validadas__c,
          Account.LOBA_Meses_Epoca_Alta__c,
          Account.LOBA_Meses_Fechado__c,
          Account.LOBA_Fornecedor_Atual__c,
          Account.LOBA_Fim_Contrato_Assistencia__c,
          Account.LOBA_Ano_Ultima_Remodelacao__c,
          Account.LOBA_Apoio_Financeiro__c,
          Account.LOBA_Prazo_Apoio__c,
          Account.LOBA_Distancia_Armazem_km__c,
          Account.Parent.LOBA_Apoio_Financeiro__c,
          Account.Parent.LOBA_Prazo_Apoio__c,
          (SELECT Id, LOBA_Duvidas__c FROM Quotes)
        FROM Opportunity
        WHERE Id IN :opportunityIds
        WITH USER_MODE
      ]
    );
  }

  /**
   * A user's events between two dates (all-day ones included).
   * @param ownerId User Id
   * @param fromDate First day
   * @param toDate Last day
   * @return Events with their times and what they relate to, by start
   */
  public static List<Event> selectEvents(
    Id ownerId,
    Date fromDate,
    Date toDate
  ) {
    return [
      SELECT
        Id,
        WhatId,
        AccountId,
        ActivityDate,
        StartDateTime,
        EndDateTime,
        IsAllDayEvent
      FROM Event
      WHERE
        OwnerId = :ownerId
        AND ActivityDate >= :fromDate
        AND ActivityDate <= :toDate
      WITH USER_MODE
      ORDER BY StartDateTime
      LIMIT :MAX_ROWS
    ];
  }

  /**
   * A user's open tasks on some records, due between two dates (not the tasks of received client emails).
   * @param ownerId User Id
   * @param whatIds Related record Ids (opportunities)
   * @param fromDate First due date
   * @param toDate Last due date
   * @return Tasks with WhatId and due date
   */
  public static List<Task> selectOpenTasks(
    Id ownerId,
    Set<Id> whatIds,
    Date fromDate,
    Date toDate
  ) {
    if (whatIds == null || whatIds.isEmpty()) {
      return new List<Task>();
    }
    return [
      SELECT Id, WhatId, ActivityDate
      FROM Task
      WHERE
        OwnerId = :ownerId
        AND IsClosed = FALSE
        AND WhatId IN :whatIds
        AND ActivityDate >= :fromDate
        AND ActivityDate <= :toDate
        AND Id NOT IN (
          SELECT ActivityId
          FROM EmailMessage
          WHERE Incoming = TRUE
        )
      WITH USER_MODE
      LIMIT :MAX_ROWS
    ];
  }

  private static void keepLatest(
    Map<Id, Date> lastByAccount,
    Id accountId,
    Date candidate
  ) {
    if (accountId == null || candidate == null) {
      return;
    }
    Date current = lastByAccount.get(accountId);
    if (current == null || candidate > current) {
      lastByAccount.put(accountId, candidate);
    }
  }
}
