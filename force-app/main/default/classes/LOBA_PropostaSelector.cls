/**
 * The queries of the Quotation Manager (Passo 7), all in user mode: the agent runs as the rep, so he only reads what
 * he may see.
 */
public inherited sharing class LOBA_PropostaSelector {
  private static final String LOBA_PRICE_BOOK = 'LOBA Tabela 2026';
  private static final String CALL = 'Call';
  private static final String COMPLETED = 'Completed';

  /**
   * The deal with its kitchen, account, needs and product lines.
   * @param opportunityId Deal
   * @return The deal, or null when the rep can't see it
   */
  public static Opportunity selectDeal(Id opportunityId) {
    List<Opportunity> deals = [
      SELECT
        Id,
        Name,
        StageName,
        Amount,
        CloseDate,
        IsClosed,
        Pricebook2Id,
        SyncedQuoteId,
        HasOpportunityLineItem,
        RecordTypeId,
        RecordType.DeveloperName,
        RecordType.Name,
        AccountId,
        Account.Name,
        Account.Type,
        Account.LOBA_Tipo_Estabelecimento__c,
        Account.LOBA_Regiao__c,
        Account.LOBA_Potencial__c,
        Account.LOBA_Categoria__c,
        Account.BillingStreet,
        Account.BillingCity,
        Account.BillingPostalCode,
        Account.BillingCountry,
        Account.LOBA_Refeicoes_Dia__c,
        Account.LOBA_Dias_Ate_Epoca__c,
        Account.ParentId,
        Account.LOBA_Limite_Credito__c,
        Account.LOBA_Saldo_Aberto__c,
        Account.LOBA_Valor_Vencido__c,
        Account.LOBA_Dias_Atraso_Max__c,
        Account.LOBA_Saldo_Atualizado_Em__c,
        Account.Parent.Name,
        Account.Parent.LOBA_Limite_Credito__c,
        Account.Parent.LOBA_Saldo_Aberto__c,
        Account.Parent.LOBA_Valor_Vencido__c,
        Account.Parent.LOBA_Dias_Atraso_Max__c,
        Account.Parent.LOBA_Saldo_Atualizado_Em__c,
        SyncedQuote.Status,
        LOBA_RFP_Texto__c,
        LOBA_Energia__c,
        LOBA_Potencia_Disponivel_kW__c,
        LOBA_Area_Cozinha_m2__c,
        LOBA_Refeicoes_Dia_Previstas__c,
        LOBA_Data_Abertura__c,
        LOBA_Orcamento_Indicado__c,
        LOBA_Concorrente__c,
        LOBA_Familia_Substituir__c,
        LOBA_Equipamento_Substituir__c,
        LOBA_Tipo_Contrato__c,
        LOBA_Duracao_Contrato_Anos__c,
        LOBA_Necessidades_Validadas__c,
        LOBA_Necessidades_Validadas_Em__c,
        LOBA_Etapa_Proposta__c,
        (
          SELECT
            Id,
            Product2Id,
            Product2.ProductCode,
            Product2.Name,
            Product2.LOBA_Classe_Linha__c,
            PricebookEntryId,
            Quantity,
            UnitPrice,
            ListPrice,
            Discount,
            TotalPrice,
            Description
          FROM OpportunityLineItems
          ORDER BY SortOrder, CreatedDate
        )
      FROM Opportunity
      WHERE Id = :opportunityId
      WITH USER_MODE
    ];
    return deals.isEmpty() ? null : deals[0];
  }

  /**
   * The deal's past meetings, latest first.
   * @param opportunityId Deal
   * @param now Now
   * @param max How many
   * @return Events with subject, date and notes
   */
  public static List<Event> selectMeetings(
    Id opportunityId,
    Datetime now,
    Integer max
  ) {
    // Only meetings that took place: not the ones the rep said didn't happen (Não realizada, Reagendada).
    return [
      SELECT Id, Subject, ActivityDateTime, ActivityDate, Description, Who.Name
      FROM Event
      WHERE
        WhatId = :opportunityId
        AND ActivityDateTime < :now
        AND (LOBA_Resultado__c = NULL
        OR LOBA_Resultado__c = 'Realizada')
      WITH USER_MODE
      ORDER BY ActivityDateTime DESC
      LIMIT :max
    ];
  }

  /**
   * The deal's completed calls, latest first.
   * @param opportunityId Deal
   * @param max How many
   * @return Tasks with subject, date and notes
   */
  public static List<Task> selectCalls(Id opportunityId, Integer max) {
    return [
      SELECT Id, Subject, ActivityDate, Description, Who.Name
      FROM Task
      WHERE
        WhatId = :opportunityId
        AND TaskSubtype = :CALL
        AND Status = :COMPLETED
      WITH USER_MODE
      ORDER BY ActivityDate DESC, CreatedDate DESC
      LIMIT :max
    ];
  }

  /**
   * Every quote of the account's deals, latest first, with its products.
   * @param accountId Establishment
   * @param max How many
   * @return Quotes
   */
  public static List<Quote> selectAccountQuotes(Id accountId, Integer max) {
    return [
      SELECT
        Id,
        QuoteNumber,
        Name,
        Status,
        TotalPrice,
        CreatedDate,
        OpportunityId,
        Opportunity.Name,
        Opportunity.LOBA_Motivo_Perda__c,
        LOBA_Data_Resposta__c,
        LOBA_Motivo_Recusa__c,
        LOBA_Palavras_Cliente__c,
        LOBA_Substituida__c,
        LOBA_Validada__c,
        LOBA_Precisa_Aprovacao__c,
        LOBA_Plano_Pagamento__c,
        LOBA_Condicao_Pagamento__c,
        LOBA_Prazo_Pagamento_Dias__c,
        (
          SELECT Product2.ProductCode, Product2.Name, Quantity
          FROM QuoteLineItems
          ORDER BY SortOrder, CreatedDate
        )
      FROM Quote
      WHERE Opportunity.AccountId = :accountId
      WITH USER_MODE
      ORDER BY CreatedDate DESC
      LIMIT :max
    ];
  }

  /**
   * The deal's decision-maker (role Decisor), the primary first.
   * @param opportunityId Deal
   * @return The contact role with the contact's email, or null
   */
  public static OpportunityContactRole selectDecisionMaker(Id opportunityId) {
    List<OpportunityContactRole> roles = [
      SELECT ContactId, Contact.Email
      FROM OpportunityContactRole
      WHERE OpportunityId = :opportunityId AND Role = 'Decisor'
      WITH USER_MODE
      ORDER BY IsPrimary DESC
      LIMIT 1
    ];
    return roles.isEmpty() ? null : roles[0];
  }

  /**
   * The first and last close date of the establishment's won deals, with no date window.
   * @param accountId Establishment (never its group)
   * @return [first, last], both null when it never won a deal
   */
  public static List<Date> selectWonRange(Id accountId) {
    AggregateResult won = [
      SELECT MIN(CloseDate) firstWon, MAX(CloseDate) lastWon
      FROM Opportunity
      WHERE AccountId = :accountId AND IsWon = TRUE
      WITH USER_MODE
    ];
    return new List<Date>{
      (Date) won.get('firstWon'),
      (Date) won.get('lastWon')
    };
  }

  /**
   * The active entries of a price book with the catalogue fields the rules read; the LOBA price book when the deal
   * has none.
   * @param pricebookId The deal's price book, or null
   * @return Entries, by product code
   */
  public static List<PricebookEntry> selectCatalogue(Id pricebookId) {
    Id bookId = pricebookId;
    if (bookId == null) {
      List<Pricebook2> loba = [
        SELECT Id
        FROM Pricebook2
        WHERE Name = :LOBA_PRICE_BOOK AND IsActive = TRUE
        WITH USER_MODE
        LIMIT 1
      ];
      if (loba.isEmpty()) {
        return new List<PricebookEntry>();
      }
      bookId = loba[0].Id;
    }
    return [
      SELECT
        Id,
        UnitPrice,
        Pricebook2Id,
        Product2Id,
        Product2.Id,
        Product2.Name,
        Product2.ProductCode,
        Product2.Family,
        Product2.LOBA_Gama__c,
        Product2.LOBA_Capacidade__c,
        Product2.LOBA_Energia__c,
        Product2.LOBA_Potencia_kW__c,
        Product2.LOBA_Refeicoes_Dia_Min__c,
        Product2.LOBA_Refeicoes_Dia_Max__c,
        Product2.LOBA_Area_Ocupada_m2__c,
        Product2.LOBA_Prazo_Entrega_Dias__c,
        Product2.LOBA_Eficiencia_Energetica__c,
        Product2.LOBA_Garantia_Anos__c,
        Product2.LOBA_Ruido_dB__c,
        Product2.LOBA_Tipos_Plausiveis__c,
        Product2.LOBA_Classe_Linha__c,
        Product2.LOBA_Quimico_Oferta__c
      FROM PricebookEntry
      WHERE
        Pricebook2Id = :bookId
        AND IsActive = TRUE
        AND Product2.IsActive = TRUE
      WITH USER_MODE
      ORDER BY Product2.ProductCode
    ];
  }
}
