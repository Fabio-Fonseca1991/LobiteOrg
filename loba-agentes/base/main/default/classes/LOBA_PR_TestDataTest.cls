/**
 * Tests for the stored-record helpers of LOBA_PR_TestData: product with a price book entry, open and closed deals, a
 * stored proposal with lines, and the second user the write classes use for access tests.
 */
@IsTest
private class LOBA_PR_TestDataTest {
  @IsTest
  static void shouldCreateAProductWithAnActiveStandardPriceBookEntry() {
    PricebookEntry entry = LOBA_PR_TestData.createProduct('Produto A', 125.5);

    PricebookEntry stored = [
      SELECT Product2Id, Product2.Name, Pricebook2Id, UnitPrice, IsActive
      FROM PricebookEntry
      WHERE Id = :entry.Id
    ];
    Assert.areEqual('Produto A', stored.Product2.Name, 'The product');
    Assert.areEqual(125.5, stored.UnitPrice, 'The price');
    Assert.areEqual(
      Test.getStandardPricebookId(),
      stored.Pricebook2Id,
      'Standard price book'
    );
    Assert.isTrue(stored.IsActive, 'Active');
    Assert.areEqual(stored.Product2Id, entry.Product2Id, 'Returned with ids');
    Assert.areEqual(125.5, entry.UnitPrice, 'Returned with the price');
  }

  @IsTest
  static void shouldCreateAnOpenDealOnTheStandardPriceBook() {
    Account client = LOBA_PR_TestData.createAccount('Cliente Dados');

    Opportunity deal = LOBA_PR_TestData.createDeal(client.Id, 'Negócio aberto');

    Opportunity stored = [
      SELECT Name, AccountId, Pricebook2Id, IsClosed
      FROM Opportunity
      WHERE Id = :deal.Id
    ];
    Assert.areEqual('Negócio aberto', stored.Name, 'Name');
    Assert.areEqual(client.Id, stored.AccountId, 'Account');
    Assert.areEqual(
      Test.getStandardPricebookId(),
      stored.Pricebook2Id,
      'Standard price book'
    );
    Assert.isFalse(stored.IsClosed, 'Open');
  }

  @IsTest
  static void shouldCreateADealInTheStageGiven() {
    Account client = LOBA_PR_TestData.createAccount('Cliente Dados');
    String stage = [
      SELECT MasterLabel
      FROM OpportunityStage
      WHERE IsActive = TRUE AND IsClosed = FALSE
      ORDER BY SortOrder DESC
      LIMIT 1
    ]
    .MasterLabel;

    Opportunity deal = LOBA_PR_TestData.createDeal(
      client.Id,
      'Negócio na fase',
      stage
    );

    Assert.areEqual(
      stage,
      [SELECT StageName FROM Opportunity WHERE Id = :deal.Id].StageName,
      'The stage asked for'
    );
  }

  @IsTest
  static void shouldCreateClosedDeals_WonAndLost() {
    Account client = LOBA_PR_TestData.createAccount('Cliente Dados');

    Opportunity won = LOBA_PR_TestData.createClosedDeal(
      client.Id,
      'Ganho',
      true
    );
    Opportunity lost = LOBA_PR_TestData.createClosedDeal(
      client.Id,
      'Perdido',
      false
    );

    Map<Id, Opportunity> stored = new Map<Id, Opportunity>(
      [
        SELECT StageName, IsClosed, IsWon, Pricebook2Id
        FROM Opportunity
        WHERE Id IN :new Set<Id>{ won.Id, lost.Id }
      ]
    );
    Assert.isTrue(stored.get(won.Id).IsClosed, 'Won is closed');
    Assert.isTrue(stored.get(won.Id).IsWon, 'Won is won');
    Assert.isTrue(stored.get(lost.Id).IsClosed, 'Lost is closed');
    Assert.isFalse(stored.get(lost.Id).IsWon, 'Lost is not won');
    Assert.areEqual(
      LOBA_AC_Config.get(LOBA_AC_Config.STAGE_LOST),
      stored.get(lost.Id).StageName,
      'The configured lost stage'
    );
    Assert.areEqual(
      Test.getStandardPricebookId(),
      stored.get(won.Id).Pricebook2Id,
      'Standard price book'
    );
  }

  @IsTest
  static void shouldCreateAStoredProposalWithLinesFromEntriesAndQuantities() {
    Account client = LOBA_PR_TestData.createAccount('Cliente Dados');
    Opportunity deal = LOBA_PR_TestData.createDeal(client.Id, 'Negócio');
    PricebookEntry first = LOBA_PR_TestData.createProduct('Produto A', 100);
    PricebookEntry second = LOBA_PR_TestData.createProduct('Produto B', 40);

    Quote proposal = LOBA_PR_TestData.createQuoteWithLines(
      deal.Id,
      'Proposta com linhas',
      new List<PricebookEntry>{ first, second },
      new List<Decimal>{ 2, 3 }
    );

    Quote stored = [
      SELECT Name, OpportunityId, Pricebook2Id, TotalPrice
      FROM Quote
      WHERE Id = :proposal.Id
    ];
    Assert.areEqual(deal.Id, stored.OpportunityId, 'On the deal');
    Assert.areEqual(320, stored.TotalPrice, '2 x 100 + 3 x 40');
    List<QuoteLineItem> lines = [
      SELECT Product2Id, Quantity, UnitPrice
      FROM QuoteLineItem
      WHERE QuoteId = :proposal.Id
      ORDER BY UnitPrice DESC
    ];
    Assert.areEqual(2, lines.size(), 'Two lines');
    Assert.areEqual(first.Product2Id, lines[0].Product2Id, 'First product');
    Assert.areEqual(2, lines[0].Quantity, 'First quantity');
    Assert.areEqual(3, lines[1].Quantity, 'Second quantity');
  }

  @IsTest
  static void shouldRefuseLines_WhenEntriesAndQuantitiesDoNotMatch() {
    Account client = LOBA_PR_TestData.createAccount('Cliente Dados');
    Opportunity deal = LOBA_PR_TestData.createDeal(client.Id, 'Negócio');
    PricebookEntry entry = LOBA_PR_TestData.createProduct('Produto A', 100);

    try {
      LOBA_PR_TestData.createQuoteWithLines(
        deal.Id,
        'Proposta',
        new List<PricebookEntry>{ entry },
        new List<Decimal>{ 1, 2 }
      );
      Assert.fail('Expected an IllegalArgumentException');
    } catch (IllegalArgumentException expected) {
      Assert.isTrue(
        expected.getMessage().containsIgnoreCase('quantidades'),
        expected.getMessage()
      );
    }
  }

  @IsTest
  static void shouldCreateARepWhoWorksWithDealsAndQuotes_AsTheUser() {
    PricebookEntry entry = LOBA_PR_TestData.createProduct('Produto A', 100);
    User rep = LOBA_PR_TestData.createRep();

    Test.startTest();
    System.runAs(rep) {
      Account client = LOBA_PR_TestData.createAccount('Cliente do comercial');
      Opportunity deal = LOBA_PR_TestData.createDeal(client.Id, 'Negócio dele');
      Quote proposal = (Quote) LOBA_AC_TestData.fillRequired(
        new Quote(
          Name = 'Proposta dele',
          OpportunityId = deal.Id,
          Pricebook2Id = Test.getStandardPricebookId()
        )
      );
      insert as user proposal;
      QuoteLineItem line = (QuoteLineItem) LOBA_AC_TestData.fillRequired(
        new QuoteLineItem(
          QuoteId = proposal.Id,
          PricebookEntryId = entry.Id,
          Quantity = 2,
          UnitPrice = 100
        )
      );
      insert as user line;
      proposal.Name = 'Proposta dele, v2';
      update as user proposal;

      Assert.areEqual(
        1,
        [SELECT Id FROM Quote WITH USER_MODE].size(),
        'He reads his proposal'
      );
    }
    Test.stopTest();
    Assert.areEqual(
      2,
      [SELECT Quantity FROM QuoteLineItem].Quantity,
      'The line is stored'
    );
  }

  @IsTest
  static void shouldGiveARepWhoCannotEditWhatIsCalculatedOrNotOnHisProfile() {
    User rep = LOBA_PR_TestData.createRep();
    // The package's field and custom permission reach a profile only through the install: none from a source deploy
    // or the base's own build (where these asserts prove "no"), every profile from an install for all users. The rep
    // has no permission set, so his access is exactly his profile's.
    Boolean profileEdits = LOBA_AC_TestPerfis.profileEdits(
      rep.ProfileId,
      'Contact.LOBA_Canal_Preferido__c'
    );
    Boolean profileGrantsTeam = LOBA_AC_TestPerfis.profileGrants(
      rep.ProfileId,
      LOBA_AC_Equipa.TEAM_PERMISSION
    );

    System.runAs(rep) {
      Assert.isFalse(
        Quote.GrandTotal.getDescribe().isUpdateable(),
        'A calculated total is never editable'
      );
      Assert.isFalse(
        Product2.SObjectType.getDescribe().isCreateable(),
        'A rep does not create products'
      );
      Assert.areEqual(
        profileEdits,
        Contact.LOBA_Canal_Preferido__c.getDescribe().isUpdateable(),
        'A package field is editable only through the package permission set or his profile'
      );
      Assert.areEqual(
        profileGrantsTeam,
        FeatureManagement.checkPermission(LOBA_AC_Equipa.TEAM_PERMISSION),
        'A team viewer only through the permission set or his profile'
      );
    }
  }
}
