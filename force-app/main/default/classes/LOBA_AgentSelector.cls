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
    'LOBA_Apoio_Financeiro__c, LOBA_Prazo_Apoio__c, LOBA_Ultima_Encomenda__c';
  private static final String ESTABLISHMENT = 'LOBA_Estabelecimento';
  private static final Set<String> RECORD_TYPES = new Set<String>{
    'LOBA_Projeto_Cozinha',
    'LOBA_Substituicao_Equipamento',
    'LOBA_Contrato'
  };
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
    for (Event meeting : [
      SELECT AccountId, ActivityDate
      FROM Event
      WHERE AccountId IN :accountIds AND ActivityDate <= :upTo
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
