/**
 * Tests for the deal and account search (LOBA_Pesquisa) on the showcase records.
 */
@IsTest
private class LOBA_PesquisaTest {
  @TestSetup
  static void setup() {
    LOBA_TestDataFactory.createShowcases();
  }

  @IsTest
  static void shouldFindOneDeal_WhenNameMatches() {
    LOBA_Pesquisa.Matches matches = opportunities(
      LOBA_TestDataFactory.OPP_COMERCIAL
    );

    Assert.areEqual(1, matches.ids.size(), 'One deal');
    Assert.areEqual(
      opportunityId(LOBA_TestDataFactory.OPP_COMERCIAL),
      matches.ids[0],
      'Comercial'
    );
  }

  @IsTest
  static void shouldFindDeal_WhenGivenItsId() {
    Id comercialId = opportunityId(LOBA_TestDataFactory.OPP_COMERCIAL);

    Assert.areEqual(comercialId, opportunities(comercialId).ids[0], 'By Id');
  }

  @IsTest
  static void shouldFindDeal_ByAccountNameWithoutAccents() {
    LOBA_Pesquisa.Matches matches = opportunities('cafe teste');

    Assert.areEqual(1, matches.ids.size(), 'One open deal on Café Teste');
    Assert.areEqual(
      opportunityId(LOBA_TestDataFactory.OPP_CONTROLO),
      matches.ids[0],
      'Controlo'
    );
  }

  @IsTest
  static void shouldFindEveryDealWithoutAccents_WhenSeveralTermsAreSearched() {
    Account cafe = [
      SELECT Id
      FROM Account
      WHERE Name = :LOBA_TestDataFactory.ACCOUNT_CAFE
    ];
    insert LOBA_TestDataFactory.newOpportunity(
      'Segunda oportunidade',
      cafe.Id,
      LOBA_TestDataFactory.RT_REPLACEMENT,
      'Qualificação',
      Date.today().addDays(30)
    );

    Map<String, LOBA_Pesquisa.Matches> matches = LOBA_Pesquisa.opportunities(
      new List<String>{ LOBA_TestDataFactory.OPP_CONTROLO, 'cafe teste' }
    );

    Assert.areEqual(
      2,
      matches.get('cafe teste').ids.size(),
      'Both deals on Café Teste, although another term already found one of them'
    );
  }

  @IsTest
  static void shouldFindDeal_ByItsWordsInAnyOrder() {
    LOBA_Pesquisa.Matches matches = opportunities('comercial do Hotel');

    Assert.areEqual(1, matches.ids.size(), 'Deal and account words');
    Assert.isTrue(
      matches.labels[0].startsWith(LOBA_TestDataFactory.OPP_COMERCIAL),
      matches.labels[0]
    );
  }

  @IsTest
  static void shouldFindAccount_ByItsWordsInAnyOrder() {
    LOBA_Pesquisa.Matches matches = LOBA_Pesquisa.accounts(
        new List<String>{ 'Semelhante Restaurante' }
      )
      .get('Semelhante Restaurante');

    Assert.areEqual(1, matches.ids.size(), 'Words in another order');
    Assert.isTrue(
      matches.labels[0].startsWith('Restaurante Semelhante Teste'),
      matches.labels[0]
    );
  }

  @IsTest
  static void shouldListCandidates_WhenSeveralDealsMatch() {
    LOBA_Pesquisa.Matches matches = opportunities('Teste');

    Assert.areEqual(LOBA_Pesquisa.MAX_CANDIDATES, matches.ids.size(), 'Capped');
    Assert.areEqual(
      matches.ids.size(),
      matches.labels.size(),
      'One label each'
    );
    Assert.isTrue(matches.labels[0].contains(' · '), matches.labels[0]);
  }

  @IsTest
  static void shouldAskWhichOne_WhenTwoDealsHaveExactlyTheSameName() {
    Account cafe = [
      SELECT Id
      FROM Account
      WHERE Name = :LOBA_TestDataFactory.ACCOUNT_CAFE
    ];
    Account hotel = [SELECT Id FROM Account WHERE Name = 'Hotel Teste'];
    List<Opportunity> twins = new List<Opportunity>();
    for (Id accountId : new List<Id>{ cafe.Id, hotel.Id }) {
      twins.add(
        LOBA_TestDataFactory.newOpportunity(
          'Contrato de assistência 2027',
          accountId,
          LOBA_TestDataFactory.RT_REPLACEMENT,
          'Qualificação',
          Date.today().addDays(30)
        )
      );
    }
    insert twins;

    LOBA_Pesquisa.Matches matches = opportunities(
      'Contrato de assistência 2027'
    );

    Assert.areEqual(2, matches.ids.size(), 'Both, for the rep to pick');
    Assert.areEqual(
      new Set<Id>{ twins[0].Id, twins[1].Id },
      new Set<Id>(matches.ids),
      'The two deals of that name'
    );
  }

  @IsTest
  static void shouldFindAnotherRepsDeal_WithoutAccents() {
    // A manager who owns no deal types the name without accents: «cafe teste» for Café Teste.
    User rep = LOBA_TestDataFactory.createUser('Standard User', null);
    update new Opportunity(
      Id = [
        SELECT Id
        FROM Opportunity
        WHERE Name = :LOBA_TestDataFactory.OPP_CONTROLO
      ]
      .Id,
      OwnerId = rep.Id
    );

    LOBA_Pesquisa.Matches matches = opportunities('cafe teste');

    Assert.areEqual(1, matches.ids.size(), 'Found: ' + matches.labels);
  }

  @IsTest
  static void shouldFindNothing_WhenNoDealMatches() {
    Assert.isTrue(opportunities('Inexistente').ids.isEmpty(), 'No match');
    Assert.isTrue(opportunities('  ').ids.isEmpty(), 'Blank');
  }

  @IsTest
  static void shouldFindNothing_WhenUserCannotReadOpportunities() {
    User outsider = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      null
    );
    LOBA_Pesquisa.Matches matches;

    System.runAs(outsider) {
      matches = opportunities(LOBA_TestDataFactory.OPP_COMERCIAL);
    }

    Assert.isTrue(matches.ids.isEmpty(), 'No access, no match');
  }

  @IsTest
  static void shouldFindOneAccount_WhenNameIsExact() {
    LOBA_Pesquisa.Matches matches = LOBA_Pesquisa.accounts(
        new List<String>{ 'Hotel Teste' }
      )
      .get('Hotel Teste');

    Assert.areEqual(1, matches.ids.size(), 'Exact name wins');
  }

  @IsTest
  static void shouldListAccounts_WhenSeveralMatch() {
    LOBA_Pesquisa.Matches matches = LOBA_Pesquisa.accounts(
        new List<String>{ 'restaurante' }
      )
      .get('restaurante');

    Assert.areEqual(2, matches.ids.size(), 'Two restaurants');
  }

  private static LOBA_Pesquisa.Matches opportunities(String term) {
    return LOBA_Pesquisa.opportunities(new List<String>{ term }).get(term);
  }

  private static Id opportunityId(String name) {
    return [SELECT Id FROM Opportunity WHERE Name = :name LIMIT 1].Id;
  }
}
