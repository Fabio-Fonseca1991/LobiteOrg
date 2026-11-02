/**
 * Exercises the chosen policy through real DML: Presented editable (a line or discount change sends it back to Draft,
 * LOBA_QuoteHandler), Accepted/Denied commercial content frozen.
 */
@IsTest
private class LOBA_QuoteGuardTest {
  @TestSetup
  static void setup() {
    LOBA_TestDataPropostas.createCatalogue();
    Account site = LOBA_TestDataFactory.newEstablishment(
      'Proteção de versões',
      'Empreendimento turistico',
      'Hotel'
    );
    insert site;
    Opportunity deal = LOBA_TestDataFactory.newOpportunity(
      'Proteção de versões',
      site.Id,
      LOBA_TestDataFactory.RT_REPLACEMENT,
      'Proposta',
      Date.today().addDays(30)
    );
    deal.Pricebook2Id = Test.getStandardPricebookId();
    insert deal;
  }

  @IsTest
  static void shouldKeepPresentedEditable_AndSendItBackToDraftOnALineChange() {
    Quote quote = answered(null);
    update new Quote(
      Id = quote.Id,
      Name = 'Versão apresentada revista',
      Description = 'Correção comercial'
    );
    Assert.areEqual(
      'Presented',
      [SELECT Status FROM Quote WHERE Id = :quote.Id].Status,
      'A new name or description keeps it presented'
    );
    QuoteLineItem line = currentLine(quote.Id);
    update new QuoteLineItem(Id = line.Id, Quantity = 2);
    Assert.areEqual(
      2,
      currentLine(quote.Id).Quantity,
      'Presented stays editable'
    );
    Assert.areEqual(
      'Draft',
      [SELECT Status FROM Quote WHERE Id = :quote.Id].Status,
      'A line change is validated again (Fábio, 2026-11-02)'
    );
  }

  @IsTest
  static void shouldBlockHeaderChangesAndReopening_OnBothAnsweredStates() {
    for (String status : new List<String>{ 'Accepted', 'Denied' }) {
      Quote quote = answered(status);
      List<Quote> changes = new List<Quote>{
        new Quote(Id = quote.Id, Name = 'Conteúdo alterado'),
        new Quote(Id = quote.Id, Status = 'Draft'),
        new Quote(Id = quote.Id, Tax = 23),
        new Quote(
          Id = quote.Id,
          LOBA_Palavras_Cliente__c = 'Resposta reescrita'
        )
      };
      for (Quote change : changes) {
        Database.SaveResult result = Database.update(
          change,
          false,
          AccessLevel.SYSTEM_MODE
        );
        Assert.isFalse(
          result.isSuccess(),
          'Answered version cannot be rewritten: ' + status
        );
        Assert.areEqual(
          LOBA_QuoteGuard.ERROR_ANSWERED,
          result.getErrors()[0].getMessage()
        );
      }
    }
  }

  @IsTest
  static void shouldBlockLineUpdatesInsertsAndDeletes_ForTheRep() {
    User rep = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    Quote quote = answered('Accepted');
    QuoteLineItem line = currentLine(quote.Id);
    System.runAs(rep) {
      Database.SaveResult changed = Database.update(
        new QuoteLineItem(Id = line.Id, Quantity = 2),
        false,
        AccessLevel.USER_MODE
      );
      Assert.isFalse(changed.isSuccess(), 'No commercial change by the rep');
      Assert.areEqual(
        LOBA_QuoteGuard.ERROR_ANSWERED,
        changed.getErrors()[0].getMessage()
      );
      Database.SaveResult added = Database.insert(
        newLine(quote.Id),
        false,
        AccessLevel.USER_MODE
      );
      Assert.isFalse(added.isSuccess(), 'No new lines on an answered version');
      Database.DeleteResult removed = Database.delete(
        new QuoteLineItem(Id = line.Id),
        false,
        AccessLevel.USER_MODE
      );
      Assert.isFalse(
        removed.isSuccess(),
        'No removal of the answered contents'
      );
    }
    Assert.areEqual(
      1,
      [SELECT COUNT() FROM QuoteLineItem WHERE QuoteId = :quote.Id]
    );
  }

  @IsTest
  static void shouldAllowTechnicalUpdates_AndSeparateNewDraft() {
    Quote original = answered('Denied');
    update new Quote(
      Id = original.Id,
      LOBA_Data_Resposta__c = Date.today().addDays(-1)
    );
    Quote version = new Quote(
      Name = 'Nova versão',
      OpportunityId = original.OpportunityId,
      Pricebook2Id = Test.getStandardPricebookId(),
      Status = 'Draft'
    );
    insert version;
    insert newLine(version.Id);
    Assert.areEqual(
      'Denied',
      [SELECT Status FROM Quote WHERE Id = :original.Id].Status
    );
    Assert.areEqual(
      'Draft',
      [SELECT Status FROM Quote WHERE Id = :version.Id].Status
    );
    Assert.areEqual(
      1,
      [SELECT COUNT() FROM QuoteLineItem WHERE QuoteId = :original.Id]
    );
  }

  @IsTest
  static void shouldKeepAdministrativeDeletionAvailable() {
    Quote original = answered('Accepted');
    Database.DeleteResult result = Database.delete(
      original,
      false,
      AccessLevel.SYSTEM_MODE
    );
    Assert.isTrue(
      result.isSuccess(),
      'Administrative maintenance can delete the record'
    );
    Assert.areEqual(0, [SELECT COUNT() FROM Quote WHERE Id = :original.Id]);
  }

  @IsTest
  static void shouldKeepPartialDmlSafe_AcrossVersions() {
    Quote finalVersion = answered('Accepted');
    Quote editable = answered(null);
    List<QuoteLineItem> changes = new List<QuoteLineItem>{
      new QuoteLineItem(Id = currentLine(finalVersion.Id).Id, Quantity = 2),
      new QuoteLineItem(Id = currentLine(editable.Id).Id, Quantity = 2)
    };
    List<Database.SaveResult> results = Database.update(
      changes,
      false,
      AccessLevel.SYSTEM_MODE
    );
    Assert.isFalse(results[0].isSuccess());
    Assert.isTrue(results[1].isSuccess());
    Assert.areEqual(
      1,
      currentLine(finalVersion.Id).Quantity,
      'Protected version unchanged'
    );
    Assert.areEqual(
      2,
      currentLine(editable.Id).Quantity,
      'Presented version changed'
    );
  }

  private static Quote answered(String status) {
    Opportunity deal = [
      SELECT Id
      FROM Opportunity
      WHERE Name = 'Proteção de versões'
      LIMIT 1
    ];
    Quote quote = new Quote(
      Name = 'Versão original',
      OpportunityId = deal.Id,
      Pricebook2Id = Test.getStandardPricebookId(),
      Status = 'Draft'
    );
    insert quote;
    insert newLine(quote.Id);
    update new Quote(Id = quote.Id, LOBA_Validada__c = true);
    update new Quote(Id = quote.Id, Status = 'Presented');
    if (status != null) {
      Quote response = new Quote(Id = quote.Id, Status = status);
      if (status == 'Denied') {
        response.LOBA_Motivo_Recusa__c = 'Preco';
        response.LOBA_Palavras_Cliente__c = 'Não aceitou o preço.';
      }
      update response;
    }
    return quote;
  }

  private static QuoteLineItem newLine(Id quoteId) {
    PricebookEntry price = [
      SELECT Id, Product2Id, UnitPrice
      FROM PricebookEntry
      WHERE
        Product2.ProductCode = 'LOBA-CF-02'
        AND Pricebook2Id = :Test.getStandardPricebookId()
      LIMIT 1
    ];
    return new QuoteLineItem(
      QuoteId = quoteId,
      PricebookEntryId = price.Id,
      Product2Id = price.Product2Id,
      UnitPrice = price.UnitPrice,
      Quantity = 1
    );
  }

  private static QuoteLineItem currentLine(Id quoteId) {
    return [
      SELECT Id, Quantity
      FROM QuoteLineItem
      WHERE QuoteId = :quoteId
      LIMIT 1
    ];
  }
}
