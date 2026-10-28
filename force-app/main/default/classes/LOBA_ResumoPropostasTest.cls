/** Regression tests for privileged, observable derived summaries, exercised through the sales user's writes. */
@IsTest
private class LOBA_ResumoPropostasTest {
  @TestSetup
  static void setup() {
    LOBA_TestDataPropostas.createRuralProject(
      LOBA_TestDataPropostas.createCatalogue()
    );
  }

  @IsTest
  static void shouldRecomputeBothSummariesWhenTheRepDeniesAQuote() {
    User rep = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    Opportunity deal = rural();
    PricebookEntry entry = [
      SELECT Id, UnitPrice
      FROM PricebookEntry
      WHERE Product2.ProductCode = 'LOBA-CF-06'
      WITH SYSTEM_MODE
    ];
    Quote quote;

    System.runAs(rep) {
      Assert.isFalse(
        Opportunity.LOBA_Resumo_Recusas__c.getDescribe().isUpdateable(),
        'The rep must not gain edit access to derived fields'
      );
      Assert.isFalse(
        Account.LOBA_Propostas_Recusadas__c.getDescribe().isUpdateable(),
        'Account derivatives remain protected'
      );
      quote = new Quote(
        Name = 'Recusa pelo comercial',
        OpportunityId = deal.Id,
        Pricebook2Id = Test.getStandardPricebookId(),
        Status = 'Draft'
      );
      insert as user quote;
      insert as user new QuoteLineItem(
        QuoteId = quote.Id,
        PricebookEntryId = entry.Id,
        Quantity = 1,
        UnitPrice = entry.UnitPrice
      );
      update as user new Quote(Id = quote.Id, LOBA_Validada__c = true);
      update as user new Quote(Id = quote.Id, Status = 'Presented');
      update as user new Quote(
        Id = quote.Id,
        Status = 'Denied',
        LOBA_Motivo_Recusa__c = 'Preco',
        LOBA_Palavras_Cliente__c = 'Valor acima do orçamento.'
      );
    }

    Opportunity after = rural();
    Account account = [
      SELECT
        LOBA_Propostas_Recusadas__c,
        LOBA_Valor_Recusado__c,
        LOBA_Resumo_Recusas__c
      FROM Account
      WHERE Id = :deal.AccountId
      WITH SYSTEM_MODE
    ];
    Assert.isTrue(
      after.LOBA_Resumo_Recusas__c.contains('Valor acima do orçamento.'),
      'The summary was written despite the rep having read-only FLS'
    );
    Assert.areEqual(
      4,
      account.LOBA_Propostas_Recusadas__c,
      'All quotes of the account contribute'
    );
    Assert.isTrue(
      account.LOBA_Valor_Recusado__c >= entry.UnitPrice,
      'Account amount includes the newly denied quote'
    );
    Assert.isTrue(
      account.LOBA_Resumo_Recusas__c.contains('Valor acima do orçamento.'),
      'Account summary is also refreshed'
    );
    Assert.areEqual(
      0,
      [SELECT COUNT() FROM LOBA_Falha_Tecnica__c WITH SYSTEM_MODE],
      'Successful writes need no diagnostic'
    );
  }

  @IsTest
  static void shouldLogOneFailedDealWhileSavingTheOther() {
    Opportunity deal = rural();
    Opportunity removed = LOBA_TestDataFactory.newOpportunity(
      'Derivado eliminado',
      deal.AccountId,
      LOBA_TestDataFactory.RT_PROJECT,
      'Levantamento técnico',
      Date.today().addDays(60)
    );
    insert as system removed;
    delete as system removed;

    Boolean successful = LOBA_ResumoPropostas.refresh(
      new Set<Id>{ deal.Id, removed.Id }
    );

    Assert.isFalse(successful, 'The caller can detect the partial failure');
    List<LOBA_Falha_Tecnica__c> failures = [
      SELECT LOBA_Operacao__c, LOBA_Registo_Id__c, LOBA_Codigo__c
      FROM LOBA_Falha_Tecnica__c
      WITH SYSTEM_MODE
    ];
    Assert.areEqual(1, failures.size(), 'Only the failed record is logged');
    Assert.areEqual(
      String.valueOf(removed.Id),
      failures[0].LOBA_Registo_Id__c,
      'The original failed target is retained'
    );
    Assert.areEqual(
      LOBA_FalhasTecnicas.PROPOSTAS_OPORTUNIDADE,
      failures[0].LOBA_Operacao__c,
      'Recovery knows the derived operation'
    );
    Assert.isNotNull(
      failures[0].LOBA_Codigo__c,
      'Sanitized platform code is persisted'
    );
    Assert.isNull(
      rural().LOBA_Resumo_Recusas__c,
      'The valid deal was successfully recomputed'
    );
  }

  @IsTest
  static void shouldClearAccountSummaryWhenItHasNoQuotes() {
    Account account = LOBA_TestDataFactory.newEntity('Conta sem propostas');
    account.LOBA_Propostas_Recusadas__c = 9;
    account.LOBA_Valor_Recusado__c = 100;
    account.LOBA_Resumo_Recusas__c = 'Resumo desatualizado';
    insert as system account;

    Assert.isTrue(
      LOBA_ResumoPropostas.refreshAccounts(new Set<Id>{ account.Id }),
      'Recovery also supports accounts without current deals'
    );

    account = [
      SELECT
        LOBA_Propostas_Recusadas__c,
        LOBA_Valor_Recusado__c,
        LOBA_Resumo_Recusas__c
      FROM Account
      WHERE Id = :account.Id
      WITH SYSTEM_MODE
    ];
    Assert.areEqual(
      0,
      account.LOBA_Propostas_Recusadas__c,
      'Old count cleared'
    );
    Assert.areEqual(0, account.LOBA_Valor_Recusado__c, 'Old value cleared');
    Assert.isNull(account.LOBA_Resumo_Recusas__c, 'Old text cleared');
  }

  private static Opportunity rural() {
    return [
      SELECT Id, AccountId, LOBA_Resumo_Recusas__c
      FROM Opportunity
      WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
      WITH SYSTEM_MODE
    ];
  }
}
