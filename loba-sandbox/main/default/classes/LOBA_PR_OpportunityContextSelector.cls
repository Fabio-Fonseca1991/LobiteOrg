/**
 * All SOQL for LOBA_PR_OpportunityContextService. One query per object whatever the number of opportunities,
 * so the service is bulk-safe (the Fase 2 batch builds a context for every open opportunity).
 * Every query runs in user mode: records and fields the running user may not see are never returned.
 * Clone of LOBA_OpportunityContextSelector (Quotation Manager v28), 2026-11-18.
 */
public inherited sharing class LOBA_PR_OpportunityContextSelector {
  /** Upper bound for the similar-deals query; the service reads at most this many closed opportunities. */
  @TestVisible
  private static final Integer MAX_CLOSED_ROWS = 10000;

  /**
   * Opportunities with the fields of the three LOBA record types and their account's profile.
   * @param opportunityIds Opportunity Ids
   * @return The opportunities the running user can see
   */
  public static List<Opportunity> selectOpportunities(Set<Id> opportunityIds) {
    if (opportunityIds == null || opportunityIds.isEmpty()) {
      return new List<Opportunity>();
    }
    return [
      SELECT
        Id,
        Name,
        StageName,
        IsClosed,
        IsWon,
        Amount,
        CloseDate,
        CreatedDate,
        LastStageChangeDate,
        RecordTypeId,
        RecordType.DeveloperName,
        RecordType.Name,
        AccountId,
        LOBA_Orcamento_Indicado__c,
        LOBA_Concorrente__c,
        LOBA_Equipamento_Substituir__c,
        LOBA_Familia_Substituir__c,
        LOBA_Data_Abertura__c,
        LOBA_Energia__c,
        LOBA_Refeicoes_Dia_Previstas__c,
        LOBA_Tipo_Servico__c,
        LOBA_Potencia_Disponivel_kW__c,
        LOBA_Area_Cozinha_m2__c,
        LOBA_Tipo_Contrato__c,
        LOBA_Fim_Contrato_Atual__c,
        Account.Name,
        Account.Type,
        Account.LOBA_Perfil__c,
        Account.LOBA_Potencial__c,
        Account.LOBA_Tipo_Estabelecimento__c,
        Account.LOBA_Categoria__c,
        Account.LOBA_Fornecedor_Atual__c,
        Account.LOBA_Ultima_Encomenda__c,
        Account.LOBA_Meses_Epoca_Alta__c
      FROM Opportunity
      WHERE Id IN :opportunityIds
      WITH USER_MODE
    ];
  }

  /**
   * Contact roles with the given role, primary first, then oldest first.
   * @param opportunityIds Opportunity Ids
   * @param role Role API value, e.g. Decisor
   * @return Contact roles with the contact's name, title and preferred channel
   */
  public static List<OpportunityContactRole> selectContactRoles(
    Set<Id> opportunityIds,
    String role
  ) {
    if (opportunityIds == null || opportunityIds.isEmpty()) {
      return new List<OpportunityContactRole>();
    }
    return [
      SELECT
        OpportunityId,
        ContactId,
        IsPrimary,
        Contact.Name,
        Contact.Title,
        Contact.LOBA_Canal_Preferido__c
      FROM OpportunityContactRole
      WHERE OpportunityId IN :opportunityIds AND Role = :role
      WITH USER_MODE
      ORDER BY OpportunityId, IsPrimary DESC, CreatedDate ASC
    ];
  }

  /**
   * Completed tasks (calls, emails…) on the opportunities up to a date, newest first. The tasks Salesforce adds for
   * received client emails are left out: they are the client's, not the rep's activity.
   * @param opportunityIds Opportunity Ids
   * @param upTo Last activity date to include (today)
   * @return Tasks with their date, subtype, contact and email-opened flag
   */
  public static List<Task> selectCompletedTasks(
    Set<Id> opportunityIds,
    Date upTo
  ) {
    if (opportunityIds == null || opportunityIds.isEmpty()) {
      return new List<Task>();
    }
    return [
      SELECT Id, WhatId, WhoId, ActivityDate, TaskSubtype, LOBA_Email_Aberto__c
      FROM Task
      WHERE
        WhatId IN :opportunityIds
        AND IsClosed = TRUE
        AND ActivityDate <= :upTo
        AND Id NOT IN (
          SELECT ActivityId
          FROM EmailMessage
          WHERE Incoming = TRUE
        )
      WITH USER_MODE
      ORDER BY ActivityDate DESC, CreatedDate DESC
    ];
  }

  /**
   * Meetings on the opportunities up to a date, newest first, without the ones the rep said didn't happen
   * (Resultado «Não realizada» or «Reagendada»): those are no contact with the client.
   * @param opportunityIds Opportunity Ids
   * @param upTo Last meeting date to include (today)
   * @return Events with their date
   */
  public static List<Event> selectPastEvents(
    Set<Id> opportunityIds,
    Date upTo
  ) {
    if (opportunityIds == null || opportunityIds.isEmpty()) {
      return new List<Event>();
    }
    return [
      SELECT Id, WhatId, ActivityDate
      FROM Event
      WHERE
        WhatId IN :opportunityIds
        AND ActivityDate <= :upTo
        AND (LOBA_Resultado__c = NULL
        OR LOBA_Resultado__c = 'Realizada')
      WITH USER_MODE
      ORDER BY ActivityDate DESC
    ];
  }

  /**
   * Proposals (Quotes) of the opportunities: per opportunity the synced one first, then newest first.
   * @param opportunityIds Opportunity Ids
   * @return Quotes with number, status, dates, total and sync flag
   */
  public static List<Quote> selectQuotes(Set<Id> opportunityIds) {
    if (opportunityIds == null || opportunityIds.isEmpty()) {
      return new List<Quote>();
    }
    return [
      SELECT
        Id,
        OpportunityId,
        QuoteNumber,
        Status,
        CreatedDate,
        ExpirationDate,
        GrandTotal,
        IsSyncing,
        LOBA_Substituida__c
      FROM Quote
      WHERE OpportunityId IN :opportunityIds
      WITH USER_MODE
      ORDER BY OpportunityId, IsSyncing DESC, CreatedDate DESC
    ];
  }

  /**
   * Won opportunities on the accounts within a period, newest first, with their product families.
   * @param accountIds Account Ids
   * @param excludedIds Opportunities to leave out (the ones the context is built for)
   * @param fromDate First close date to include
   * @param toDate Last close date to include
   * @return Won opportunities with their line items' Product2.Family
   */
  public static List<Opportunity> selectWonOpportunities(
    Set<Id> accountIds,
    Set<Id> excludedIds,
    Date fromDate,
    Date toDate
  ) {
    if (accountIds == null || accountIds.isEmpty()) {
      return new List<Opportunity>();
    }
    return [
      SELECT
        Id,
        AccountId,
        CloseDate,
        Amount,
        RecordType.Name,
        (SELECT Product2.Family FROM OpportunityLineItems)
      FROM Opportunity
      WHERE
        AccountId IN :accountIds
        AND IsWon = TRUE
        AND CloseDate >= :fromDate
        AND CloseDate <= :toDate
        AND Id NOT IN :excludedIds
      WITH USER_MODE
      ORDER BY CloseDate DESC
    ];
  }

  /**
   * Closed opportunities of the record types within a period, with what makes them similar.
   * @param recordTypeIds Opportunity record type Ids
   * @param excludedIds Opportunities to leave out (the ones the context is built for)
   * @param fromDate First close date to include
   * @param toDate Last close date to include
   * @return Closed opportunities with outcome, dates, loss reason and the account's tipo and categoria
   */
  public static List<Opportunity> selectClosedOpportunities(
    Set<Id> recordTypeIds,
    Set<Id> excludedIds,
    Date fromDate,
    Date toDate
  ) {
    if (recordTypeIds == null || recordTypeIds.isEmpty()) {
      return new List<Opportunity>();
    }
    return [
      SELECT
        Id,
        RecordTypeId,
        IsWon,
        CreatedDate,
        CloseDate,
        LOBA_Motivo_Perda__c,
        Account.LOBA_Tipo_Estabelecimento__c,
        Account.LOBA_Categoria__c
      FROM Opportunity
      WHERE
        IsClosed = TRUE
        AND RecordTypeId IN :recordTypeIds
        AND CloseDate >= :fromDate
        AND CloseDate <= :toDate
        AND Id NOT IN :excludedIds
      WITH USER_MODE
      LIMIT :MAX_CLOSED_ROWS
    ];
  }
}
