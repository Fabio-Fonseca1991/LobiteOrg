/** Historical creation is explicit; the permission never bypasses later edits. */
@IsTest
private class LOBA_ImportarHistoricoTest {
  private static final String CREATE_ERROR = 'Cria a proposta em Rascunho.';
  private static final List<String> HISTORICAL = new List<String>{
    'Presented',
    'Accepted',
    'Denied',
    'In Review',
    'Approved'
  };

  @TestSetup
  static void setup() {
    LOBA_TestDataPropostas.createCatalogue();
    Account site = LOBA_TestDataFactory.newEstablishment(
      'Histórico autorizado',
      'Empreendimento turistico',
      'Hotel'
    );
    insert site;
    Opportunity deal = LOBA_TestDataFactory.newOpportunity(
      'Histórico autorizado',
      site.Id,
      LOBA_TestDataFactory.RT_REPLACEMENT,
      'Proposta',
      Date.today().addDays(30)
    );
    deal.Pricebook2Id = Test.getStandardPricebookId();
    insert deal;
  }

  @IsTest
  static void shouldRequireDraft_ForMinimumAccessCommercialUser() {
    User rep = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    List<Quote> historical = quotes(HISTORICAL);
    Quote normal = quotes(new List<String>{ 'Draft' })[0];
    System.runAs(rep) {
      Assert.isFalse(
        FeatureManagement.checkPermission('LOBA_Importar_Historico'),
        'The commercial actor has no import permission'
      );
      Test.startTest();
      List<Database.SaveResult> results = Database.insert(
        historical,
        false,
        AccessLevel.USER_MODE
      );
      Database.insert(normal, AccessLevel.USER_MODE);
      Test.stopTest();
      for (Database.SaveResult result : results) {
        assertRejected(result, CREATE_ERROR);
      }
    }
    Assert.areEqual(
      'Draft',
      [SELECT Status FROM Quote WHERE Id = :normal.Id].Status,
      'Normal creation remains available'
    );
    Assert.areEqual(
      1,
      [SELECT COUNT() FROM Quote],
      'No advanced-state insertion escaped'
    );
  }

  @IsTest
  static void shouldRequireExplicitPermission_EvenForAnAdministrator() {
    User admin = LOBA_TestDataFactory.createUser('System Administrator', null);
    List<Quote> historical = quotes(HISTORICAL);
    System.runAs(admin) {
      Assert.isFalse(
        FeatureManagement.checkPermission('LOBA_Importar_Historico'),
        'Administrator profile is not an import exception'
      );
      for (
        Database.SaveResult result : Database.insert(
          historical,
          false,
          AccessLevel.SYSTEM_MODE
        )
      ) {
        assertRejected(result, CREATE_ERROR);
      }
    }
    Assert.areEqual(
      0,
      [SELECT COUNT() FROM Quote],
      'No implicit administrator bypass'
    );
  }

  @IsTest
  static void shouldExposeThePermission_InTheRealPackagedLoaderPermissionSet() {
    Id permissionId = [
      SELECT Id
      FROM CustomPermission
      WHERE DeveloperName = 'LOBA_Importar_Historico'
      WITH SYSTEM_MODE
    ]
    .Id;
    Id loaderSetId = [
      SELECT Id
      FROM PermissionSet
      WHERE Name = 'LOBA_Carga_Dados'
      WITH SYSTEM_MODE
    ]
    .Id;
    Integer grants = [
      SELECT COUNT()
      FROM SetupEntityAccess
      WHERE ParentId = :loaderSetId AND SetupEntityId = :permissionId
      WITH SYSTEM_MODE
    ];
    Assert.areEqual(
      1,
      grants,
      'The real packaged LOBA_Carga_Dados must grant LOBA_Importar_Historico; isolated fixture grants do not prove that configuration.'
    );
  }

  @IsTest
  static void shouldPreserveHistoricalStatesAndInitialLines_ForAuthorisedLoader() {
    User loader = LOBA_TestDataFactory.historicalLoader();
    List<Quote> historical = historicalQuotes(HISTORICAL);
    PricebookEntry oven = oven();
    System.runAs(loader) {
      Assert.isTrue(
        FeatureManagement.checkPermission('LOBA_Importar_Historico'),
        'The explicit loader permission applies'
      );
      Test.startTest();
      Database.insert(historical, AccessLevel.SYSTEM_MODE);
      Map<Id, Quote> inserted = new Map<Id, Quote>(
        [SELECT Id, Status FROM Quote WHERE Id IN :historical WITH SYSTEM_MODE]
      );
      for (Quote expected : historical) {
        Assert.areEqual(
          expected.Status,
          inserted.get(expected.Id).Status,
          'The permission allows historical creation in each recorded state'
        );
      }
      List<QuoteLineItem> lines = new List<QuoteLineItem>();
      for (Quote quote : historical) {
        lines.add(line(quote.Id, oven));
      }
      Database.insert(lines, AccessLevel.SYSTEM_MODE);
      Test.stopTest();
    }
    Map<Id, Quote> saved = new Map<Id, Quote>(
      [
        SELECT Id, Status, LOBA_Data_Resposta__c
        FROM Quote
        WHERE Id IN :historical
      ]
    );
    for (Quote expected : historical) {
      Assert.areEqual(
        expected.Status == 'Approved' ? 'Draft' : expected.Status,
        saved.get(expected.Id).Status,
        'Line insertion follows the normal approval reset policy, including imported Approved quotes'
      );
      if (expected.Status == 'Accepted' || expected.Status == 'Denied') {
        Assert.areEqual(
          Date.today().addDays(-60),
          saved.get(expected.Id).LOBA_Data_Resposta__c,
          'Import preserves the historical response date'
        );
      }
    }
    Assert.areEqual(
      5,
      [SELECT COUNT() FROM QuoteLineItem],
      'Initial historical composition loaded'
    );
  }

  @IsTest
  static void shouldKeepUpdateLifecycleRules_ForAuthorisedLoader() {
    User loader = LOBA_TestDataFactory.historicalLoader();
    Quote draft = quotes(new List<String>{ 'Draft' })[0];
    draft.LOBA_Validada__c = false;
    System.runAs(loader) {
      Database.insert(draft, AccessLevel.SYSTEM_MODE);
      for (
        String status : new List<String>{
          'Presented',
          'In Review',
          'Approved',
          'Accepted'
        }
      ) {
        Database.SaveResult rejected = Database.update(
          new Quote(Id = draft.Id, Status = status),
          false,
          AccessLevel.SYSTEM_MODE
        );
        Assert.isFalse(
          rejected.isSuccess(),
          'The import permission does not bypass update rules'
        );
        Assert.areEqual(
          StatusCode.FIELD_CUSTOM_VALIDATION_EXCEPTION,
          rejected.getErrors()[0].getStatusCode(),
          'Reject through the lifecycle validation, independently of rule execution order'
        );
      }
    }
    Assert.areEqual(
      'Draft',
      [SELECT Status FROM Quote WHERE Id = :draft.Id].Status,
      'Import permission is only a creation exception'
    );
  }

  @IsTest
  static void shouldFreezeImportedAnswers_AfterTheirInitialComposition() {
    User loader = LOBA_TestDataFactory.historicalLoader();
    List<Quote> historical = historicalQuotes(
      new List<String>{ 'Accepted', 'Denied' }
    );
    PricebookEntry oven = oven();
    System.runAs(loader) {
      Database.insert(historical, AccessLevel.SYSTEM_MODE);
      List<QuoteLineItem> lines = new List<QuoteLineItem>();
      for (Quote quote : historical) {
        lines.add(line(quote.Id, oven));
      }
      Database.insert(lines, AccessLevel.SYSTEM_MODE);
      for (Integer i = 0; i < historical.size(); i++) {
        assertRejected(
          Database.update(
            new Quote(Id = historical[i].Id, Name = 'Reescrita'),
            false,
            AccessLevel.SYSTEM_MODE
          ),
          LOBA_QuoteGuard.ERROR_ANSWERED
        );
        assertRejected(
          Database.update(
            new QuoteLineItem(Id = lines[i].Id, Quantity = 2),
            false,
            AccessLevel.SYSTEM_MODE
          ),
          LOBA_QuoteGuard.ERROR_ANSWERED
        );
        Database.DeleteResult removed = Database.delete(
          lines[i],
          false,
          AccessLevel.SYSTEM_MODE
        );
        Assert.isFalse(
          removed.isSuccess(),
          'Import does not permit deleting answered content'
        );
        Assert.areEqual(
          LOBA_QuoteGuard.ERROR_ANSWERED,
          removed.getErrors()[0].getMessage()
        );
      }
    }
    Assert.areEqual(
      2,
      [SELECT COUNT() FROM QuoteLineItem],
      'Answered composition stays intact'
    );
  }

  private static List<Quote> quotes(List<String> statuses) {
    Id dealId = [SELECT Id FROM Opportunity WHERE Name = 'Histórico autorizado']
    .Id;
    List<Quote> rows = new List<Quote>();
    for (String status : statuses) {
      rows.add(
        new Quote(
          Name = 'Histórico ' + status,
          OpportunityId = dealId,
          Pricebook2Id = Test.getStandardPricebookId(),
          Status = status
        )
      );
    }
    return rows;
  }

  private static List<Quote> historicalQuotes(List<String> statuses) {
    List<Quote> rows = quotes(statuses);
    for (Quote row : rows) {
      row.LOBA_Validada__c = true;
      if (row.Status == 'Accepted' || row.Status == 'Denied') {
        row.LOBA_Data_Resposta__c = Date.today().addDays(-60);
      }
      if (row.Status == 'Denied') {
        row.LOBA_Motivo_Recusa__c = 'Preco';
        row.LOBA_Palavras_Cliente__c = 'Preço recusado no histórico.';
      }
    }
    return rows;
  }

  private static PricebookEntry oven() {
    return [
      SELECT Id, Product2Id, UnitPrice
      FROM PricebookEntry
      WHERE Product2.ProductCode = 'LOBA-CF-02'
    ];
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

  private static void assertRejected(
    Database.SaveResult result,
    String message
  ) {
    Assert.isFalse(
      result.isSuccess(),
      'The invalid lifecycle operation must fail'
    );
    Assert.isTrue(
      result.getErrors()[0].getMessage().contains(message),
      result.getErrors()[0].getMessage()
    );
  }
}
