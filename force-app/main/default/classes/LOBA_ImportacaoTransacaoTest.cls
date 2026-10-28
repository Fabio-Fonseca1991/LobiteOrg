/** TestSetup and the test method provide separate contexts for the transient import authorization. */
@IsTest
private class LOBA_ImportacaoTransacaoTest {
  @TestSetup
  static void setup() {
    LOBA_TestDataPropostas.createCatalogue();
    Account site = LOBA_TestDataFactory.newEstablishment(
      'Importação concluída',
      'Empreendimento turistico',
      'Hotel'
    );
    insert site;
    Opportunity deal = LOBA_TestDataFactory.newOpportunity(
      'Importação concluída',
      site.Id,
      LOBA_TestDataFactory.RT_REPLACEMENT,
      'Proposta',
      Date.today().addDays(30)
    );
    deal.Pricebook2Id = Test.getStandardPricebookId();
    insert deal;
    User loader = LOBA_TestDataFactory.historicalLoader();
    PricebookEntry oven = [
      SELECT Id, Product2Id, UnitPrice
      FROM PricebookEntry
      WHERE Product2.ProductCode = 'LOBA-CF-02'
      WITH SYSTEM_MODE
    ];
    System.runAs(loader) {
      List<Quote> history = new List<Quote>{
        new Quote(
          Name = 'Histórico aceite',
          OpportunityId = deal.Id,
          Pricebook2Id = Test.getStandardPricebookId(),
          Status = 'Accepted'
        ),
        new Quote(
          Name = 'Histórico recusado',
          OpportunityId = deal.Id,
          Pricebook2Id = Test.getStandardPricebookId(),
          Status = 'Denied',
          LOBA_Motivo_Recusa__c = 'Preco',
          LOBA_Palavras_Cliente__c = 'Recusa histórica.'
        )
      };
      Database.insert(history, AccessLevel.SYSTEM_MODE);
      List<QuoteLineItem> lines = new List<QuoteLineItem>();
      for (Quote quote : history) {
        lines.add(line(quote.Id, oven));
      }
      Database.insert(lines, AccessLevel.SYSTEM_MODE);
    }
  }

  @IsTest
  static void shouldRejectNewLines_WhenTheCreatingTransactionHasEnded() {
    List<Quote> history = [
      SELECT Id, CreatedById
      FROM Quote
      WHERE Opportunity.Name = 'Importação concluída'
      WITH SYSTEM_MODE
    ];
    Assert.areEqual(2, history.size(), 'Both imported answered states exist');
    User loader = [
      SELECT Id
      FROM User
      WHERE Id = :history[0].CreatedById
      WITH SYSTEM_MODE
    ];
    PricebookEntry oven = [
      SELECT Id, Product2Id, UnitPrice
      FROM PricebookEntry
      WHERE Product2.ProductCode = 'LOBA-CF-02'
      WITH SYSTEM_MODE
    ];
    List<QuoteLineItem> additions = new List<QuoteLineItem>();
    for (Quote quote : history) {
      Assert.areEqual(
        loader.Id,
        quote.CreatedById,
        'The original authorized importer is retained'
      );
      additions.add(line(quote.Id, oven));
    }
    System.runAs(loader) {
      Assert.isTrue(
        FeatureManagement.checkPermission('LOBA_Importar_Historico'),
        'Retaining the import permission must not reopen an answered composition'
      );
      Test.startTest();
      List<Database.SaveResult> results = Database.insert(
        additions,
        false,
        AccessLevel.SYSTEM_MODE
      );
      Test.stopTest();
      for (Database.SaveResult result : results) {
        Assert.isFalse(
          result.isSuccess(),
          'The initial-composition authorization has expired'
        );
        Assert.areEqual(
          LOBA_QuoteGuard.ERROR_ANSWERED,
          result.getErrors()[0].getMessage()
        );
      }
    }
    Assert.areEqual(
      2,
      [SELECT COUNT() FROM QuoteLineItem],
      'Only the original historical composition remains'
    );
  }

  private static QuoteLineItem line(Id quoteId, PricebookEntry entry) {
    return new QuoteLineItem(
      QuoteId = quoteId,
      PricebookEntryId = entry.Id,
      Product2Id = entry.Product2Id,
      Quantity = 1,
      UnitPrice = entry.UnitPrice
    );
  }
}
