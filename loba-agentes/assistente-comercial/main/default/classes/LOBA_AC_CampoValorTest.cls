/**
 * Tests for the deal's value field (LOBA_AC_CampoValor): the configured field when the schema accepts it, Amount
 * otherwise, and the two email queries that read it (LOBA_AC_EmailSelector). The configured field of these tests is
 * the standard TotalOpportunityQuantity, a number every org has, so they don't depend on a client's own field.
 */
@IsTest
private class LOBA_AC_CampoValorTest {
  private static final String CONFIGURED = 'TotalOpportunityQuantity';
  private static final String SMALL_DEAL = 'Suporte anual Teste';
  /** Names no query may use: unknown, not a number, a path, a list of fields, a piece of SOQL. */
  private static final List<String> INVALID = new List<String>{
    'Nao_Existe__c',
    'Name',
    'CloseDate',
    'Probability',
    'Account.AnnualRevenue',
    'Amount, Description',
    'Amount FROM Opportunity WHERE Name != \'\' LIMIT 1 --'
  };

  /**
   * Two open deals of one decision-maker: the factory's (Amount 18 400, no quantity) and a small one (Amount 500,
   * quantity 9 000), so the biggest deal depends on which field holds the value.
   */
  @TestSetup
  static void setup() {
    Opportunity big = LOBA_AC_TestData.createDealWithDecisionMaker();
    Opportunity small = LOBA_AC_TestData.newOpportunity(
      big.AccountId,
      SMALL_DEAL,
      LOBA_AC_Config.STAGE_QUALIFY,
      500,
      Date.today().addDays(40)
    );
    small.TotalOpportunityQuantity = 9000;
    insert small;
    insert (OpportunityContactRole) LOBA_AC_TestData.fillRequired(
      new OpportunityContactRole(
        OpportunityId = small.Id,
        ContactId = [SELECT Id FROM Contact LIMIT 1]
        .Id
      )
    );
  }

  private static void configure(String field) {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.VALUE_FIELD, field);
  }

  private static Id dealId(String name) {
    return [SELECT Id FROM Opportunity WHERE Name = :name LIMIT 1].Id;
  }

  private static Set<Id> contactIds() {
    return new Map<Id, Contact>([SELECT Id FROM Contact]).keySet();
  }

  @IsTest
  static void shouldNameTheConfiguredField_WhenItIsANumberOnTheOpportunity() {
    configure(CONFIGURED);
    Assert.isTrue(
      CONFIGURED.equals(LOBA_AC_CampoValor.name()),
      'The configured field: ' + LOBA_AC_CampoValor.name()
    );

    configure('  totalopportunityquantity ');
    Assert.isTrue(
      CONFIGURED.equals(LOBA_AC_CampoValor.name()),
      'As the schema spells it, not as typed: ' + LOBA_AC_CampoValor.name()
    );
  }

  @IsTest
  static void shouldFallBackToAmount_WhenNoFieldIsConfigured() {
    for (String blank : new List<String>{ null, '', '   ' }) {
      configure(blank);

      Assert.areEqual(
        LOBA_AC_CampoValor.FALLBACK,
        LOBA_AC_CampoValor.name(),
        'Blank: [' + blank + ']'
      );
      Assert.areEqual(
        'Amount DESC NULLS LAST',
        LOBA_AC_CampoValor.orderBy(null),
        'Amount once: [' + blank + ']'
      );
    }
  }

  @IsTest
  static void shouldFallBackToAmount_WhenTheConfiguredNameIsInvalid() {
    for (String invalid : INVALID) {
      configure(invalid);

      Assert.areEqual(
        LOBA_AC_CampoValor.FALLBACK,
        LOBA_AC_CampoValor.name(),
        invalid
      );
      Assert.areEqual(
        new List<String>{ 'Id', 'Amount' },
        LOBA_AC_CampoValor.selectFields(new List<String>{ 'Id' }),
        'Nothing of the configured text reaches the query: ' + invalid
      );
      Assert.areEqual(
        'Opportunity.Amount DESC NULLS LAST',
        LOBA_AC_CampoValor.orderBy('Opportunity'),
        invalid
      );
    }
  }

  @IsTest
  static void shouldSelectEachFieldOnce() {
    configure(CONFIGURED);
    Assert.areEqual(
      new List<String>{ 'Id', 'Name', 'Amount', CONFIGURED },
      LOBA_AC_CampoValor.selectFields(new List<String>{ 'Id', 'Name' }),
      'The given fields, Amount and the value field'
    );
    Assert.areEqual(
      new List<String>{ 'Id', 'amount', CONFIGURED },
      LOBA_AC_CampoValor.selectFields(
        new List<String>{ 'Id', 'amount', CONFIGURED }
      ),
      'No field twice, in any case'
    );
    Assert.areEqual(
      new List<String>{ 'Amount', CONFIGURED },
      LOBA_AC_CampoValor.selectFields(null),
      'No other fields'
    );

    configure('Amount');
    Assert.areEqual(
      new List<String>{ 'Id', 'Amount' },
      LOBA_AC_CampoValor.selectFields(new List<String>{ 'Id' }),
      'Amount once when it is the value field'
    );
  }

  @IsTest
  static void shouldOrderByTheValueFieldThenAmount() {
    configure(CONFIGURED);

    Assert.areEqual(
      'Opportunity.TotalOpportunityQuantity DESC NULLS LAST, Opportunity.Amount DESC NULLS LAST',
      LOBA_AC_CampoValor.orderBy('Opportunity'),
      'From a child of the deal'
    );
    Assert.areEqual(
      'TotalOpportunityQuantity DESC NULLS LAST, Amount DESC NULLS LAST',
      LOBA_AC_CampoValor.orderBy(''),
      'On the deal itself'
    );
  }

  @IsTest
  static void shouldPutTheBiggestDealFirst_ByTheConfiguredField() {
    Id small = dealId(SMALL_DEAL);
    configure(CONFIGURED);

    Test.startTest();
    List<OpportunityContactRole> roles = LOBA_AC_EmailSelector.selectOpenRoles(
      contactIds()
    );
    Test.stopTest();

    Assert.areEqual(2, roles.size(), 'A role on each open deal');
    Assert.areEqual(
      small,
      roles[0].OpportunityId,
      'A quantity of 9 000 comes before a deal without one'
    );
  }

  @IsTest
  static void shouldPutTheBiggestDealFirst_ByAmount_WhenTheFieldIsBlankOrInvalid() {
    Id big = dealId(LOBA_AC_TestData.DEAL);
    Set<Id> contacts = contactIds();
    List<String> unusable = new List<String>{ '' };
    unusable.addAll(INVALID);

    for (String field : unusable) {
      configure(field);

      List<OpportunityContactRole> roles = LOBA_AC_EmailSelector.selectOpenRoles(
        contacts
      );

      Assert.areEqual(2, roles.size(), 'The query still runs: ' + field);
      Assert.areEqual(
        big,
        roles[0].OpportunityId,
        '18 400 in Amount comes before 500: ' + field
      );
    }
  }

  @IsTest
  static void shouldReadTheDealsValue_FromTheConfiguredField() {
    Id big = dealId(LOBA_AC_TestData.DEAL);
    Id small = dealId(SMALL_DEAL);
    configure(CONFIGURED);

    Test.startTest();
    Map<Id, Opportunity> deals = LOBA_AC_EmailSelector.selectOpenDeals(
      new Set<Id>{ big, small }
    );
    Test.stopTest();

    Assert.areEqual(2, deals.size(), 'Both open deals');
    Assert.areEqual(
      9000,
      LOBA_AC_Config.value(deals.get(small))?.intValue(),
      'The configured field'
    );
    Assert.areEqual(
      18400,
      LOBA_AC_Config.value(deals.get(big))?.intValue(),
      'Amount, where the configured field is empty'
    );
  }

  @IsTest
  static void shouldReadAmount_WhenTheFieldIsBlankOrInvalid() {
    Id small = dealId(SMALL_DEAL);
    List<String> unusable = new List<String>{ '' };
    unusable.addAll(INVALID);

    for (String field : unusable) {
      configure(field);

      Map<Id, Opportunity> deals = LOBA_AC_EmailSelector.selectOpenDeals(
        new Set<Id>{ small }
      );

      Assert.areEqual(1, deals.size(), 'The query still runs: ' + field);
      Assert.areEqual(
        500,
        LOBA_AC_Config.value(deals.get(small))?.intValue(),
        'Amount: ' + field
      );
      Assert.isFalse(
        deals.get(small).getPopulatedFieldsAsMap().containsKey(CONFIGURED),
        'Only Amount was read: ' + field
      );
    }
  }
}
