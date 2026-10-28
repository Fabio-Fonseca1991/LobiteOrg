/** Manual offers must obey the same eligibility/quantity rule as the agent. */
@IsTest
private class LOBA_OfertaValidatorTest {
  private static Map<String, PricebookEntry> catalogue;

  @TestSetup
  static void setup() {
    LOBA_TestDataPropostas.createCatalogue();
    Account client = LOBA_TestDataFactory.newEstablishment(
      'Cliente das ofertas',
      'Empreendimento turistico',
      'Hotel'
    );
    Account prospect = LOBA_TestDataFactory.newEstablishment(
      'Prospect das ofertas',
      'Empreendimento turistico',
      'Hotel'
    );
    insert new List<Account>{ client, prospect };
    List<Opportunity> deals = new List<Opportunity>{
      LOBA_TestDataFactory.newOpportunity(
        'Compra ganha',
        client.Id,
        LOBA_TestDataFactory.RT_REPLACEMENT,
        'Ganha',
        Date.today().addDays(-100)
      ),
      LOBA_TestDataFactory.newOpportunity(
        'Substituição cliente',
        client.Id,
        LOBA_TestDataFactory.RT_REPLACEMENT,
        'Proposta',
        Date.today().addDays(30)
      ),
      LOBA_TestDataFactory.newOpportunity(
        'Projeto cliente',
        client.Id,
        LOBA_TestDataFactory.RT_PROJECT,
        'Proposta',
        Date.today().addDays(30)
      ),
      LOBA_TestDataFactory.newOpportunity(
        'Substituição prospect',
        prospect.Id,
        LOBA_TestDataFactory.RT_REPLACEMENT,
        'Proposta',
        Date.today().addDays(30)
      )
    };
    for (Opportunity deal : deals) {
      deal.Pricebook2Id = Test.getStandardPricebookId();
    }
    insert deals;
  }

  @IsTest
  static void shouldAllowManualGift_WhenMinimumAccessRepMeetsAllConditions() {
    User rep = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    Quote quote = draft('Substituição cliente');
    List<QuoteLineItem> lines = new List<QuoteLineItem>{
      line(quote.Id, 'LOBA-CF-02', 2, false),
      line(quote.Id, 'LOBA-CS-03', 2, true)
    };
    System.runAs(rep) {
      Test.startTest();
      Database.insert(lines, AccessLevel.USER_MODE);
      Test.stopTest();
    }
    Assert.areEqual(
      2,
      [SELECT COUNT() FROM QuoteLineItem WHERE QuoteId = :quote.Id],
      'The rep can save equipment and its gift together'
    );
    Assert.areEqual(
      2,
      [
        SELECT Quantity
        FROM QuoteLineItem
        WHERE QuoteId = :quote.Id AND LOBA_Oferta__c = TRUE
      ]
      .Quantity,
      'Exactly one chemical per Premium unit'
    );
  }

  @IsTest
  static void shouldAddTwoHundredPaidLinesWithoutQueriesForUnchangedGiftEligibility() {
    Quote quote = draft('Substituição cliente');
    List<QuoteLineItem> lines = new List<QuoteLineItem>();
    for (Integer i = 0; i < 200; i++) {
      lines.add(line(quote.Id, 'LOBA-CF-02', 1, false));
    }
    Test.startTest();
    insert lines;
    Integer queries = Limits.getQueries();
    LOBA_OfertaValidator.afterLines(
      lines,
      null,
      System.TriggerOperation.AFTER_INSERT
    );
    Integer giftQueries = Limits.getQueries() - queries;
    Test.stopTest();

    Assert.areEqual(
      200,
      [SELECT COUNT() FROM QuoteLineItem WHERE QuoteId = :quote.Id],
      'Every ordinary paid line was saved'
    );
    Assert.isTrue(
      queries <= 10,
      'Two hundred paid lines must fit a bounded budget including lifecycle and parent roll-up triggers: ' +
      queries
    );
    Assert.areEqual(
      0,
      giftQueries,
      'Rechecking the paid-only insertion does not query gift/history state'
    );
    Assert.areEqual(
      0,
      [
        SELECT COUNT()
        FROM QuoteLineItem
        WHERE QuoteId = :quote.Id AND LOBA_Oferta__c = TRUE
      ],
      'The optimized path cannot introduce a gift'
    );
  }

  @IsTest
  static void shouldAllowAddingPaidSupportWithoutWeakeningGiftRemovalChecks() {
    Quote quote = draft('Substituição cliente');
    List<QuoteLineItem> original = validPair(quote.Id, 1);
    insert original;
    QuoteLineItem extra = line(quote.Id, 'LOBA-CF-02', 1, false);
    insert extra;
    update new QuoteLineItem(Id = original[1].Id, Quantity = 2);

    assertRejected(
      Database.update(new QuoteLineItem(Id = extra.Id, Quantity = 0.5), false),
      'A quantidade oferecida excede'
    );
    Assert.isFalse(
      Database.delete(extra, false).isSuccess(),
      'Support deletion is still validated after an optimized insertion'
    );
    Assert.areEqual(
      2,
      [SELECT Quantity FROM QuoteLineItem WHERE Id = :original[1].Id].Quantity,
      'Gift quantities remain backed by the full paid support'
    );
  }

  @IsTest
  static void shouldRejectGift_WhenBuyerOrOpportunityIsIneligible() {
    for (
      String dealName : new List<String>{
        'Projeto cliente',
        'Substituição prospect'
      }
    ) {
      Quote quote = draft(dealName);
      insert line(quote.Id, 'LOBA-CF-02', 1, false);
      assertRejected(
        Database.insert(line(quote.Id, 'LOBA-CS-03', 1, true), false),
        'A oferta exige uma substituição'
      );
      Assert.areEqual(
        0,
        [
          SELECT COUNT()
          FROM QuoteLineItem
          WHERE QuoteId = :quote.Id AND LOBA_Oferta__c = TRUE
        ],
        'No ineligible gift'
      );
    }
  }

  @IsTest
  static void shouldRejectWrongChemicalOrEquipment_WhenMarkedAsGift() {
    Quote quote = draft('Substituição cliente');
    insert line(quote.Id, 'LOBA-CF-02', 1, false);
    assertRejected(
      Database.insert(line(quote.Id, 'LOBA-CS-05', 1, true), false),
      'A quantidade oferecida excede'
    );
    Database.SaveResult equipmentGift = Database.insert(
      line(quote.Id, 'LOBA-CF-02', 1, true),
      false
    );
    Assert.isFalse(equipmentGift.isSuccess(), 'Equipment cannot be a gift');
  }

  @IsTest
  static void shouldRejectGift_WhenNoEligiblePremiumEquipmentExists() {
    Quote quote = draft('Substituição cliente');
    assertRejected(
      Database.insert(line(quote.Id, 'LOBA-CS-03', 1, true), false),
      'A quantidade oferecida excede'
    );
    insert new List<QuoteLineItem>{
      line(quote.Id, 'LOBA-CF-06', 3, false),
      line(quote.Id, 'LOBA-AT-03', 3, false)
    };
    assertRejected(
      Database.insert(line(quote.Id, 'LOBA-CS-03', 1, true), false),
      'A quantidade oferecida excede'
    );
  }

  @IsTest
  static void shouldAggregateSupportAndDuplicateGifts_ByChemicalAndQuote() {
    Quote quote = draft('Substituição cliente');
    insert new List<QuoteLineItem>{
      line(quote.Id, 'LOBA-CF-02', 1, false),
      line(quote.Id, 'LOBA-CF-03', 2, false),
      line(quote.Id, 'LOBA-CS-03', 1, true),
      line(quote.Id, 'LOBA-CS-03', 2, true)
    };
    assertRejected(
      Database.insert(line(quote.Id, 'LOBA-CS-03', 1, true), false),
      'A quantidade oferecida excede'
    );
    Assert.areEqual(
      2,
      [
        SELECT COUNT()
        FROM QuoteLineItem
        WHERE QuoteId = :quote.Id AND LOBA_Oferta__c = TRUE
      ],
      'No extra gift escaped'
    );
    Quote other = draft('Substituição cliente');
    assertRejected(
      Database.insert(line(other.Id, 'LOBA-CS-03', 1, true), false),
      'A quantidade oferecida excede'
    );
  }

  @IsTest
  static void shouldRejectFlagUpdate_WhenAnExistingLineIsIneligible() {
    Quote quote = draft('Substituição cliente');
    QuoteLineItem chemical = line(quote.Id, 'LOBA-CS-03', 1, false);
    chemical.Discount = 100;
    insert chemical;
    assertRejected(
      Database.update(
        new QuoteLineItem(Id = chemical.Id, LOBA_Oferta__c = true),
        false
      ),
      'A quantidade oferecida excede'
    );
    Assert.isFalse(
      [
        SELECT LOBA_Oferta__c
        FROM QuoteLineItem
        WHERE Id = :chemical.Id
      ]
      .LOBA_Oferta__c,
      'The flag update was rolled back'
    );
  }

  @IsTest
  static void shouldRequireFullDiscount_WhenGiftIsCreatedOrChanged() {
    Quote quote = draft('Substituição cliente');
    List<QuoteLineItem> lines = validPair(quote.Id, 1);
    insert lines;
    Database.SaveResult changed = Database.update(
      new QuoteLineItem(Id = lines[1].Id, Discount = 90),
      false
    );
    Assert.isFalse(changed.isSuccess(), 'A gift cannot become a 90% discount');
    Assert.areEqual(
      100,
      [
        SELECT Discount
        FROM QuoteLineItem
        WHERE Id = :lines[1].Id
      ]
      .Discount,
      'Discount remains 100%'
    );
  }

  @IsTest
  static void shouldRejectRemovalOrReductionOfSupportingEquipment() {
    Quote quote = draft('Substituição cliente');
    List<QuoteLineItem> lines = validPair(quote.Id, 2);
    insert lines;
    Database.DeleteResult removed = Database.delete(lines[0], false);
    Assert.isFalse(
      removed.isSuccess(),
      'Cannot leave a gift without its equipment'
    );
    Assert.isTrue(
      removed.getErrors()[0]
        .getMessage()
        .contains('A quantidade oferecida excede'),
      removed.getErrors()[0].getMessage()
    );
    assertRejected(
      Database.update(new QuoteLineItem(Id = lines[0].Id, Quantity = 1), false),
      'A quantidade oferecida excede'
    );
    Assert.areEqual(
      2,
      [
        SELECT Quantity
        FROM QuoteLineItem
        WHERE Id = :lines[0].Id
      ]
      .Quantity,
      'The supporting quantity is unchanged'
    );
  }

  @IsTest
  static void shouldAllowMatchingReductionAndDeletion_InTheSameStatement() {
    Quote quote = draft('Substituição cliente');
    List<QuoteLineItem> lines = validPair(quote.Id, 2);
    insert lines;
    update new List<QuoteLineItem>{
      new QuoteLineItem(Id = lines[0].Id, Quantity = 1),
      new QuoteLineItem(Id = lines[1].Id, Quantity = 1)
    };
    Assert.areEqual(
      1,
      [
        SELECT Quantity
        FROM QuoteLineItem
        WHERE Id = :lines[1].Id
      ]
      .Quantity,
      'The resulting state is eligible'
    );
    delete lines;
    Assert.areEqual(
      0,
      [SELECT COUNT() FROM QuoteLineItem WHERE QuoteId = :quote.Id],
      'Equipment and gift can be removed together'
    );
  }

  @IsTest
  static void shouldAllowGiftRemovalAndParentDeletion() {
    Quote first = draft('Substituição cliente');
    List<QuoteLineItem> lines = validPair(first.Id, 1);
    insert lines;
    delete lines[1];
    delete lines[0];
    Quote second = draft('Substituição cliente');
    insert validPair(second.Id, 1);
    delete second;
    Assert.areEqual(
      0,
      [SELECT COUNT() FROM QuoteLineItem WHERE QuoteId = :second.Id],
      'Deleting the parent does not orphan a gift'
    );
  }

  @IsTest
  static void shouldRejectUndelete_WhenSupportWasRemoved() {
    Quote quote = draft('Substituição cliente');
    List<QuoteLineItem> lines = validPair(quote.Id, 1);
    insert lines;
    delete lines[1];
    delete lines[0];
    Database.UndeleteResult restored = Database.undelete(lines[1], false);
    Assert.isFalse(
      restored.isSuccess(),
      'Undelete must not bypass gift eligibility'
    );
    Assert.isTrue(
      restored.getErrors()[0]
        .getMessage()
        .contains('A quantidade oferecida excede'),
      restored.getErrors()[0].getMessage()
    );
  }

  @IsTest
  static void shouldRejectOpportunityReparentingOrTypeChange_WhenGiftsBecomeInvalid() {
    Quote quote = draft('Substituição cliente');
    insert validPair(quote.Id, 1);
    Id prospect = [
      SELECT AccountId
      FROM Opportunity
      WHERE Name = 'Substituição prospect'
    ]
    .AccountId;
    assertRejected(
      Database.update(
        new Opportunity(Id = quote.OpportunityId, AccountId = prospect),
        false
      ),
      'A oferta exige uma substituição'
    );
    Id projectType = [
      SELECT RecordTypeId
      FROM Opportunity
      WHERE Name = 'Projeto cliente'
    ]
    .RecordTypeId;
    assertRejected(
      Database.update(
        new Opportunity(
          Id = quote.OpportunityId,
          RecordTypeId = projectType,
          LOBA_Data_Abertura__c = Date.today().addDays(120),
          LOBA_Energia__c = 'Eletrica',
          LOBA_Refeicoes_Dia_Previstas__c = 200
        ),
        false
      ),
      'A oferta exige uma substituição'
    );
  }

  @IsTest
  static void shouldAllowUnrelatedOpportunityEdit_WhenGiftsAreValid() {
    Quote quote = draft('Substituição cliente');
    insert validPair(quote.Id, 1);
    update new Opportunity(
      Id = quote.OpportunityId,
      Description = 'Nota comercial'
    );
    Assert.areEqual(
      1,
      [
        SELECT COUNT()
        FROM QuoteLineItem
        WHERE QuoteId = :quote.Id AND LOBA_Oferta__c = TRUE
      ],
      'No unrelated lifecycle barrier'
    );
  }

  @IsTest
  static void shouldValidateTwoHundredLines_AndIsolatePartialFailuresByQuote() {
    Opportunity deal = [
      SELECT Id
      FROM Opportunity
      WHERE Name = 'Substituição cliente'
    ];
    List<Quote> quotes = new List<Quote>();
    for (Integer i = 0; i < 100; i++) {
      quotes.add(
        new Quote(
          Name = 'Oferta em massa ' + i,
          OpportunityId = deal.Id,
          Pricebook2Id = Test.getStandardPricebookId(),
          Status = 'Draft'
        )
      );
    }
    insert quotes;
    List<QuoteLineItem> lines = new List<QuoteLineItem>();
    for (Quote quote : quotes) {
      lines.addAll(validPair(quote.Id, 1));
    }
    lines[199].Quantity = 2;
    Test.startTest();
    List<Database.SaveResult> saved = Database.insert(lines, false);
    Test.stopTest();
    Integer successes = 0;
    for (Database.SaveResult result : saved) {
      successes += result.isSuccess() ? 1 : 0;
    }
    Assert.areEqual(198, successes, 'Only the invalid quote pair is rejected');
    Assert.areEqual(
      99,
      [SELECT COUNT() FROM QuoteLineItem WHERE LOBA_Oferta__c = TRUE],
      'Every saved gift has supporting equipment'
    );
  }

  private static Quote draft(String dealName) {
    Opportunity deal = [SELECT Id FROM Opportunity WHERE Name = :dealName];
    Quote quote = new Quote(
      Name = 'Proposta ofertas',
      OpportunityId = deal.Id,
      Pricebook2Id = Test.getStandardPricebookId(),
      Status = 'Draft'
    );
    insert quote;
    return quote;
  }

  private static List<QuoteLineItem> validPair(Id quoteId, Decimal units) {
    return new List<QuoteLineItem>{
      line(quoteId, 'LOBA-CF-02', units, false),
      line(quoteId, 'LOBA-CS-03', units, true)
    };
  }

  private static QuoteLineItem line(
    Id quoteId,
    String code,
    Decimal units,
    Boolean gift
  ) {
    if (catalogue == null) {
      catalogue = new Map<String, PricebookEntry>();
      for (PricebookEntry entry : [
        SELECT Id, Product2Id, Product2.ProductCode, UnitPrice
        FROM PricebookEntry
        WHERE Pricebook2Id = :Test.getStandardPricebookId()
      ]) {
        catalogue.put(entry.Product2.ProductCode, entry);
      }
    }
    PricebookEntry entry = catalogue.get(code);
    return new QuoteLineItem(
      QuoteId = quoteId,
      PricebookEntryId = entry.Id,
      Product2Id = entry.Product2Id,
      Quantity = units,
      UnitPrice = entry.UnitPrice,
      Discount = gift ? 100 : 0,
      LOBA_Oferta__c = gift
    );
  }

  private static void assertRejected(
    Database.SaveResult saved,
    String expected
  ) {
    Assert.isFalse(saved.isSuccess(), 'Ineligible change must be rejected');
    Assert.isTrue(
      saved.getErrors()[0].getMessage().contains(expected),
      saved.getErrors()[0].getMessage()
    );
  }
}
