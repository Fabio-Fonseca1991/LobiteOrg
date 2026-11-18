/**
 * Tests for the deal and account search (LOBA_PR_Pesquisa) on the showcase records.
 * Clone of LOBA_PesquisaTest (Quotation Manager v28), 2026-11-18.
 */
@IsTest
private class LOBA_PR_PesquisaTest {
  @TestSetup
  static void setup() {
    LOBA_PR_TestDataFactory.createShowcases();
  }

  @IsTest
  static void shouldFindOneDeal_WhenNameMatches() {
    LOBA_PR_Pesquisa.Matches matches = opportunities(
      LOBA_PR_TestDataFactory.OPP_COMERCIAL
    );

    Assert.areEqual(1, matches.ids.size(), 'One deal');
    Assert.areEqual(
      opportunityId(LOBA_PR_TestDataFactory.OPP_COMERCIAL),
      matches.ids[0],
      'Comercial'
    );
  }

  @IsTest
  static void shouldFindDeal_WhenGivenItsId() {
    Id comercialId = opportunityId(LOBA_PR_TestDataFactory.OPP_COMERCIAL);

    Assert.areEqual(comercialId, opportunities(comercialId).ids[0], 'By Id');
  }

  @IsTest
  static void shouldFindDeal_WhenTheIdComesAfterTheObjectName() {
    // The model may copy the page line «Opportunity <Id>» instead of the bare Id.
    Id comercialId = opportunityId(LOBA_PR_TestDataFactory.OPP_COMERCIAL);

    LOBA_PR_Pesquisa.Matches matches = opportunities(
      'Opportunity ' + comercialId
    );

    Assert.areEqual(1, matches.ids.size(), 'Found: ' + matches.labels);
    Assert.areEqual(comercialId, matches.ids[0], 'By the Id in the text');
  }

  @IsTest
  static void shouldFindAccount_WhenTheIdComesAfterTheObjectName() {
    Account hotel = [SELECT Id FROM Account WHERE Name = 'Hotel Teste'];
    String term = 'Account ' + hotel.Id;

    LOBA_PR_Pesquisa.Matches matches = LOBA_PR_Pesquisa.accounts(
        new List<String>{ term }
      )
      .get(term);

    Assert.areEqual(1, matches.ids.size(), 'Found: ' + matches.labels);
    Assert.areEqual(hotel.Id, matches.ids[0], 'By the Id in the text');
  }

  @IsTest
  static void shouldFindNoDeal_WhenGivenAnAccountId() {
    // Criar tarefa looks for a deal first, then an account: an account's Id must stay the account.
    Account hotel = [SELECT Id FROM Account WHERE Name = 'Hotel Teste'];

    Assert.isTrue(
      opportunities(String.valueOf(hotel.Id)).ids.isEmpty(),
      'An account Id is not a deal here'
    );
  }

  @IsTest
  static void shouldReadTheRecordId_OnlyWhenTheTextHasOne() {
    Quote proposal = [SELECT Id FROM Quote LIMIT 1];

    Assert.areEqual(
      proposal.Id,
      LOBA_PR_Pesquisa.recordId('Quote ' + proposal.Id),
      'The Id after the object name'
    );
    Assert.isNull(
      LOBA_PR_Pesquisa.recordId('Restaurante Internacionales'),
      'A 15-letter word of a name is not an Id'
    );
    Assert.isNull(LOBA_PR_Pesquisa.recordId(null), 'Nothing');
  }

  @IsTest
  static void shouldFindThePageDeals_WhenGivenQuoteAccountOrName() {
    Quote proposal = [
      SELECT Id, OpportunityId
      FROM Quote
      WHERE Opportunity.Name = :LOBA_PR_TestDataFactory.OPP_COMERCIAL
      LIMIT 1
    ];
    Account entity = [SELECT Id FROM Account WHERE Name = 'Entidade Teste'];
    Account emptyHotel = LOBA_PR_TestDataFactory.newEstablishment(
      'Hotel Sem Oportunidades',
      'Empreendimento turistico',
      'Hotel rural'
    );
    insert emptyHotel;
    String quoteTerm = 'Quote ' + proposal.Id;
    String entityTerm = String.valueOf(entity.Id);
    String emptyTerm = String.valueOf(emptyHotel.Id);
    String nameTerm = LOBA_PR_TestDataFactory.OPP_CONTROLO;

    Map<String, LOBA_PR_Pesquisa.Matches> matches = LOBA_PR_Pesquisa.opportunitiesOrPage(
      new List<String>{ quoteTerm, entityTerm, emptyTerm, nameTerm }
    );

    Assert.areEqual(
      new List<Id>{ proposal.OpportunityId },
      matches.get(quoteTerm).ids,
      'A quote means its deal'
    );
    Assert.areEqual(
      new List<Id>{ opportunityId(LOBA_PR_TestDataFactory.OPP_VAZIA) },
      matches.get(entityTerm).ids,
      'An account means its open deals'
    );
    Assert.isTrue(
      matches.get(entityTerm)
        .labels[0]
        .startsWith(LOBA_PR_TestDataFactory.OPP_VAZIA),
      matches.get(entityTerm).labels[0]
    );
    Assert.isTrue(
      matches.get(emptyTerm).ids.isEmpty(),
      'No open deal on the account'
    );
    Assert.areEqual(
      new List<Id>{ opportunityId(LOBA_PR_TestDataFactory.OPP_CONTROLO) },
      matches.get(nameTerm).ids,
      'A name is searched as before'
    );
  }

  @IsTest
  static void shouldFindAnEntitysDeals_ThroughItsEstablishments() {
    Account entity = [SELECT Id FROM Account WHERE Name = 'Entidade Teste'];
    Account hotel = LOBA_PR_TestDataFactory.newEstablishment(
      'Hotel do Grupo Teste',
      'Empreendimento turistico',
      'Hotel rural'
    );
    hotel.ParentId = entity.Id;
    insert hotel;
    Opportunity deal = LOBA_PR_TestDataFactory.newOpportunity(
      'Teste Grupo Hotel',
      hotel.Id,
      LOBA_PR_TestDataFactory.RT_PROJECT,
      'Qualificação',
      Date.today().addDays(60)
    );
    insert deal;
    String term = String.valueOf(entity.Id);

    LOBA_PR_Pesquisa.Matches matches = LOBA_PR_Pesquisa.opportunitiesOrPage(
        new List<String>{ term }
      )
      .get(term);

    Assert.areEqual(
      new Set<Id>{ deal.Id, opportunityId(LOBA_PR_TestDataFactory.OPP_VAZIA) },
      new Set<Id>(matches.ids),
      'The entity\'s own deal and its establishment\'s, for the rep to pick'
    );
  }

  @IsTest
  static void shouldFindDeal_ByAccountNameWithoutAccents() {
    LOBA_PR_Pesquisa.Matches matches = opportunities('cafe teste');

    Assert.areEqual(1, matches.ids.size(), 'One open deal on Café Teste');
    Assert.areEqual(
      opportunityId(LOBA_PR_TestDataFactory.OPP_CONTROLO),
      matches.ids[0],
      'Controlo'
    );
  }

  @IsTest
  static void shouldFindEveryDealWithoutAccents_WhenSeveralTermsAreSearched() {
    Account cafe = [
      SELECT Id
      FROM Account
      WHERE Name = :LOBA_PR_TestDataFactory.ACCOUNT_CAFE
    ];
    insert LOBA_PR_TestDataFactory.newOpportunity(
      'Segunda oportunidade',
      cafe.Id,
      LOBA_PR_TestDataFactory.RT_REPLACEMENT,
      'Qualificação',
      Date.today().addDays(30)
    );

    Map<String, LOBA_PR_Pesquisa.Matches> matches = LOBA_PR_Pesquisa.opportunities(
      new List<String>{ LOBA_PR_TestDataFactory.OPP_CONTROLO, 'cafe teste' }
    );

    Assert.areEqual(
      2,
      matches.get('cafe teste').ids.size(),
      'Both deals on Café Teste, although another term already found one of them'
    );
  }

  @IsTest
  static void shouldFindDeal_ByItsWordsInAnyOrder() {
    LOBA_PR_Pesquisa.Matches matches = opportunities('comercial do Hotel');

    Assert.areEqual(1, matches.ids.size(), 'Deal and account words');
    Assert.isTrue(
      matches.labels[0].startsWith(LOBA_PR_TestDataFactory.OPP_COMERCIAL),
      matches.labels[0]
    );
  }

  @IsTest
  static void shouldFindAccount_ByItsWordsInAnyOrder() {
    LOBA_PR_Pesquisa.Matches matches = LOBA_PR_Pesquisa.accounts(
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
    LOBA_PR_Pesquisa.Matches matches = opportunities('Teste');

    Assert.areEqual(
      LOBA_PR_Pesquisa.MAX_CANDIDATES,
      matches.ids.size(),
      'Capped'
    );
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
      WHERE Name = :LOBA_PR_TestDataFactory.ACCOUNT_CAFE
    ];
    Account hotel = [SELECT Id FROM Account WHERE Name = 'Hotel Teste'];
    List<Opportunity> twins = new List<Opportunity>();
    for (Id accountId : new List<Id>{ cafe.Id, hotel.Id }) {
      twins.add(
        LOBA_PR_TestDataFactory.newOpportunity(
          'Contrato de assistência 2027',
          accountId,
          LOBA_PR_TestDataFactory.RT_REPLACEMENT,
          'Qualificação',
          Date.today().addDays(30)
        )
      );
    }
    insert twins;

    LOBA_PR_Pesquisa.Matches matches = opportunities(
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
    User rep = LOBA_PR_TestDataFactory.createUser('Standard User', null);
    update new Opportunity(
      Id = [
        SELECT Id
        FROM Opportunity
        WHERE Name = :LOBA_PR_TestDataFactory.OPP_CONTROLO
      ]
      .Id,
      OwnerId = rep.Id
    );

    LOBA_PR_Pesquisa.Matches matches = opportunities('cafe teste');

    Assert.areEqual(1, matches.ids.size(), 'Found: ' + matches.labels);
  }

  @IsTest
  static void shouldFindNothing_WhenNoDealMatches() {
    Assert.isTrue(opportunities('Inexistente').ids.isEmpty(), 'No match');
    Assert.isTrue(opportunities('  ').ids.isEmpty(), 'Blank');
  }

  @IsTest
  static void shouldFindNothing_WhenUserCannotReadOpportunities() {
    User outsider = LOBA_PR_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      null
    );
    LOBA_PR_Pesquisa.Matches matches;

    System.runAs(outsider) {
      matches = opportunities(LOBA_PR_TestDataFactory.OPP_COMERCIAL);
    }

    Assert.isTrue(matches.ids.isEmpty(), 'No access, no match');
  }

  @IsTest
  static void shouldFindOneAccount_WhenNameIsExact() {
    LOBA_PR_Pesquisa.Matches matches = LOBA_PR_Pesquisa.accounts(
        new List<String>{ 'Hotel Teste' }
      )
      .get('Hotel Teste');

    Assert.areEqual(1, matches.ids.size(), 'Exact name wins');
  }

  @IsTest
  static void shouldListAccounts_WhenSeveralMatch() {
    LOBA_PR_Pesquisa.Matches matches = LOBA_PR_Pesquisa.accounts(
        new List<String>{ 'restaurante' }
      )
      .get('restaurante');

    Assert.areEqual(2, matches.ids.size(), 'Two restaurants');
  }

  private static LOBA_PR_Pesquisa.Matches opportunities(String term) {
    return LOBA_PR_Pesquisa.opportunities(new List<String>{ term }).get(term);
  }

  private static Id opportunityId(String name) {
    return [SELECT Id FROM Opportunity WHERE Name = :name LIMIT 1].Id;
  }
}
