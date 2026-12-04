/**
 * Tests for the deal and account search (LOBA_AC_Pesquisa) on LOBA's model: by Id, by name without case or accents,
 * by words in any order, also beyond the first rows by name, candidates, the deals of the account open on the page,
 * and the value a deal's label shows (the field the org configures, else Amount). The rep's words are only ever bind
 * values.
 */
@IsTest
private class LOBA_AC_PesquisaTest {
  private static final String CAFE = 'Café Central Teste AC';
  private static final String GROUP_NAME = 'Grupo Hoteleiro Teste AC';
  private static final String PORTAL = 'Portal de clientes Teste';
  private static final String CRM = 'Implementação CRM Teste';
  /** A standard number every org has, standing in for a client's own value field. */
  private static final String CONFIGURED = 'TotalOpportunityQuantity';

  /**
   * A café with the deal "Portal" (Amount 18 400, quantity 7 777) and a hotel group with the deal "CRM" (5 000).
   */
  @TestSetup
  static void setup() {
    Account cafe = LOBA_AC_TestData.newAccount(CAFE);
    Account hotelGroup = LOBA_AC_TestData.newAccount(GROUP_NAME);
    insert new List<Account>{ cafe, hotelGroup };
    Opportunity portal = LOBA_AC_TestData.newOpportunity(
      cafe.Id,
      PORTAL,
      LOBA_AC_Config.STAGE_PROPOSAL,
      18400,
      Date.today().addDays(20)
    );
    portal.TotalOpportunityQuantity = 7777;
    Opportunity crm = LOBA_AC_TestData.newOpportunity(
      hotelGroup.Id,
      CRM,
      LOBA_AC_Config.STAGE_QUALIFY,
      5000,
      Date.today().addDays(40)
    );
    insert new List<Opportunity>{ portal, crm };
  }

  private static LOBA_AC_Pesquisa.Matches opportunities(String term) {
    return LOBA_AC_Pesquisa.opportunities(new List<String>{ term }).get(term);
  }

  private static Id opportunityId(String name) {
    return [SELECT Id FROM Opportunity WHERE Name = :name LIMIT 1].Id;
  }

  private static Id accountId(String name) {
    return [SELECT Id FROM Account WHERE Name = :name LIMIT 1].Id;
  }

  private static void configure(String field) {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.VALUE_FIELD, field);
  }

  @IsTest
  static void shouldFindOneDeal_WhenNameMatches() {
    LOBA_AC_TestData.useAmount();

    Test.startTest();
    LOBA_AC_Pesquisa.Matches matches = opportunities('portal de clientes');
    Test.stopTest();

    Assert.areEqual(1, matches.ids.size(), 'Found: ' + matches.labels);
    Assert.areEqual(opportunityId(PORTAL), matches.ids[0], 'The portal deal');
    Assert.areEqual(
      PORTAL +
        ' (' +
        CAFE +
        ' · ' +
        LOBA_AC_Config.get(LOBA_AC_Config.STAGE_PROPOSAL) +
        ' · ' +
        LOBA_AC_OpportunityContextFormatter.formatMoney(18400) +
        ')',
      matches.labels[0],
      'Account, stage and value'
    );
  }

  @IsTest
  static void shouldFindDeal_WhenGivenItsId() {
    Id portalId = opportunityId(PORTAL);

    Assert.areEqual(
      new List<Id>{ portalId },
      opportunities(portalId).ids,
      'By Id'
    );
    // The model may copy the page line «Opportunity <Id>» instead of the bare Id.
    Assert.areEqual(
      new List<Id>{ portalId },
      opportunities('Opportunity ' + portalId).ids,
      'By the Id in the text'
    );
  }

  @IsTest
  static void shouldFindAClosedDeal_OnlyByItsId() {
    Opportunity closedDeal = [
      SELECT Id
      FROM Opportunity
      WHERE Name = :CRM
      LIMIT 1
    ];
    String closedStage = [
      SELECT ApiName
      FROM OpportunityStage
      WHERE IsActive = TRUE AND IsClosed = TRUE AND IsWon = FALSE
      LIMIT 1
    ]
    .ApiName;
    closedDeal.StageName = closedStage;
    update closedDeal;

    Assert.isTrue(opportunities(CRM).ids.isEmpty(), 'A name finds open deals');
    Assert.areEqual(
      new List<Id>{ closedDeal.Id },
      opportunities(closedDeal.Id).ids,
      'An Id also finds a closed one'
    );
  }

  @IsTest
  static void shouldFindNoDeal_WhenGivenAnAccountId() {
    // Criar tarefa looks for a deal first, then an account: an account's Id must stay the account.
    Assert.isTrue(
      opportunities(String.valueOf(accountId(CAFE))).ids.isEmpty(),
      'An account Id is not a deal here'
    );
  }

  @IsTest
  static void shouldFindDeal_ByAccountNameWithoutAccents() {
    LOBA_AC_Pesquisa.Matches matches = opportunities('cafe central');

    Assert.areEqual(
      new List<Id>{ opportunityId(PORTAL) },
      matches.ids,
      'The open deal on the café: ' + matches.labels
    );
  }

  @IsTest
  static void shouldFindDeal_ByItsWordsInAnyOrder() {
    LOBA_AC_Pesquisa.Matches matches = opportunities('clientes do Café');

    Assert.areEqual(
      new List<Id>{ opportunityId(PORTAL) },
      matches.ids,
      'Deal and account words: ' + matches.labels
    );
  }

  @IsTest
  static void shouldFindEachTermsDeals_WhenSeveralTermsAreSearched() {
    Map<String, LOBA_AC_Pesquisa.Matches> matches = LOBA_AC_Pesquisa.opportunities(
      new List<String>{ 'Portal', 'crm teste', '  ', 'Inexistente' }
    );

    Assert.areEqual(
      new List<Id>{ opportunityId(PORTAL) },
      matches.get('Portal').ids,
      'First term'
    );
    Assert.areEqual(
      new List<Id>{ opportunityId(CRM) },
      matches.get('crm teste').ids,
      'Second term'
    );
    Assert.isTrue(matches.get('  ').ids.isEmpty(), 'Blank');
    Assert.isTrue(matches.get('Inexistente').ids.isEmpty(), 'No match');
  }

  @IsTest
  static void shouldListCandidates_WhenSeveralDealsMatch() {
    LOBA_AC_Pesquisa.Matches matches = opportunities('Teste');

    Assert.areEqual(2, matches.ids.size(), 'Both, for the rep to pick');
    Assert.areEqual(2, matches.labels.size(), 'One label each');
    Assert.isTrue(matches.labels[0].contains(' · '), matches.labels[0]);
  }

  @IsTest
  static void shouldTreatTheRepsWordsAsText_WhenTheyLookLikeSoql() {
    for (
      String term : new List<String>{
        '\' OR Name != \'',
        '%',
        'Teste\' OR IsClosed = TRUE --',
        ':maxRows'
      }
    ) {
      Assert.isTrue(
        opportunities(term).ids.isEmpty(),
        'No deal has these words in its name: ' + term
      );
    }
  }

  @IsTest
  static void shouldFindThePageDeals_WhenGivenAnAccountOrAName() {
    LOBA_AC_TestData.useAmount();
    Id groupId = accountId(GROUP_NAME);
    Account hotel = LOBA_AC_TestData.newAccount('Hotel do Grupo Teste AC');
    hotel.ParentId = groupId;
    Account noDeals = LOBA_AC_TestData.newAccount('Conta Sem Negócios AC');
    insert new List<Account>{ hotel, noDeals };
    Opportunity hotelDeal = LOBA_AC_TestData.newOpportunity(
      hotel.Id,
      'Service Cloud Teste',
      LOBA_AC_Config.STAGE_QUALIFY,
      9000,
      Date.today().addDays(10)
    );
    insert hotelDeal;
    String groupTerm = 'Account ' + groupId;
    String emptyTerm = String.valueOf(noDeals.Id);

    Test.startTest();
    Map<String, LOBA_AC_Pesquisa.Matches> matches = LOBA_AC_Pesquisa.opportunitiesOrPage(
      new List<String>{ groupTerm, emptyTerm, PORTAL }
    );
    Test.stopTest();

    Assert.areEqual(
      new List<Id>{ hotelDeal.Id, opportunityId(CRM) },
      matches.get(groupTerm).ids,
      'A parent account means its own open deals and its child accounts\', by close date'
    );
    Assert.isTrue(
      matches.get(groupTerm)
        .labels[0]
        .endsWith(LOBA_AC_OpportunityContextFormatter.formatMoney(9000) + ')'),
      matches.get(groupTerm).labels[0]
    );
    Assert.isTrue(
      matches.get(emptyTerm).ids.isEmpty(),
      'No open deal on the account'
    );
    Assert.areEqual(
      new List<Id>{ opportunityId(PORTAL) },
      matches.get(PORTAL).ids,
      'A name is searched as before'
    );
  }

  @IsTest
  static void shouldReadTheRecordId_OnlyWhenTheTextHasOne() {
    Id cafeId = accountId(CAFE);

    Assert.areEqual(
      cafeId,
      LOBA_AC_Pesquisa.recordId('Account ' + cafeId),
      'The Id after the object name'
    );
    Assert.isNull(
      LOBA_AC_Pesquisa.recordId('Restaurante Internacionales'),
      'A 15-letter word of a name is not an Id'
    );
    Assert.isNull(LOBA_AC_Pesquisa.recordId(null), 'Nothing');
  }

  @IsTest
  static void shouldFindAccounts_ByIdNameAndWords() {
    Id cafeId = accountId(CAFE);
    String idTerm = 'Account ' + cafeId;

    Map<String, LOBA_AC_Pesquisa.Matches> matches = LOBA_AC_Pesquisa.accounts(
      new List<String>{ idTerm, 'cafe central', 'Teste Hoteleiro', 'Teste AC' }
    );

    Assert.areEqual(new List<Id>{ cafeId }, matches.get(idTerm).ids, 'By Id');
    Assert.areEqual(
      new List<Id>{ cafeId },
      matches.get('cafe central').ids,
      'Without accents'
    );
    Assert.areEqual(
      new List<Id>{ accountId(GROUP_NAME) },
      matches.get('Teste Hoteleiro').ids,
      'Words in another order'
    );
    Assert.areEqual(
      2,
      matches.get('Teste AC').ids.size(),
      'Both accounts, for the rep to pick'
    );
  }

  // ─── Beyond the first rows by name ───────────────────────────────────
  // SOQL's LIKE ignores case but not accents. With room for two rows per query, the two setup deals and accounts come
  // first by name: a search that compared only the first rows without accents would miss the record named here.

  private static Opportunity galeDeal() {
    Opportunity gale = LOBA_AC_TestData.newOpportunity(
      accountId(CAFE),
      'Vila Galé Teste',
      LOBA_AC_Config.STAGE_QUALIFY,
      7000,
      Date.today().addDays(30)
    );
    insert gale;
    return gale;
  }

  @IsTest
  static void shouldFindADealWithoutItsAccents_BeyondTheFirstRowsByName() {
    Opportunity gale = galeDeal();
    LOBA_AC_Pesquisa.maxRows = 2;

    Test.startTest();
    LOBA_AC_Pesquisa.Matches matches = opportunities('vila gale');
    Test.stopTest();

    Assert.areEqual(
      new List<Id>{ gale.Id },
      matches.ids,
      'Galé found as gale: ' + matches.labels
    );
  }

  @IsTest
  static void shouldFindADealByItsWordsInAnyOrder_BeyondTheFirstRowsByName() {
    Opportunity gale = galeDeal();
    LOBA_AC_Pesquisa.maxRows = 2;

    Test.startTest();
    LOBA_AC_Pesquisa.Matches matches = opportunities('teste da vila');
    Test.stopTest();

    Assert.areEqual(
      new List<Id>{ gale.Id },
      matches.ids,
      'Its words in another order: ' + matches.labels
    );
  }

  @IsTest
  static void shouldFindAnAccountWithoutItsAccents_BeyondTheFirstRowsByName() {
    Account optica = LOBA_AC_TestData.newAccount('Óptica Gonçalves Teste AC');
    insert optica;
    LOBA_AC_Pesquisa.maxRows = 2;

    Test.startTest();
    Map<String, LOBA_AC_Pesquisa.Matches> matches = LOBA_AC_Pesquisa.accounts(
      new List<String>{ 'optica goncalves', 'goncalves optica' }
    );
    Test.stopTest();

    Assert.areEqual(
      new List<Id>{ optica.Id },
      matches.get('optica goncalves').ids,
      'Ó and ç found as o and c: ' + matches.get('optica goncalves').labels
    );
    Assert.areEqual(
      new List<Id>{ optica.Id },
      matches.get('goncalves optica').ids,
      'Its words in another order: ' + matches.get('goncalves optica').labels
    );
  }

  // ─── The value in a deal's label ─────────────────────────────────────

  @IsTest
  static void shouldShowTheConfiguredValueField_InTheLabel() {
    configure(CONFIGURED);

    Test.startTest();
    LOBA_AC_Pesquisa.Matches byName = opportunities(PORTAL);
    Test.stopTest();
    String cafeTerm = String.valueOf(accountId(CAFE));
    LOBA_AC_Pesquisa.Matches byPage = LOBA_AC_Pesquisa.opportunitiesOrPage(
        new List<String>{ cafeTerm }
      )
      .get(cafeTerm);

    String value = LOBA_AC_OpportunityContextFormatter.formatMoney(7777) + ')';
    Assert.areEqual(1, byName.ids.size(), 'Found: ' + byName.labels);
    Assert.isTrue(byName.labels[0].endsWith(value), byName.labels[0]);
    Assert.areEqual(1, byPage.ids.size(), 'Found: ' + byPage.labels);
    Assert.isTrue(byPage.labels[0].endsWith(value), byPage.labels[0]);
  }

  @IsTest
  static void shouldShowAmount_WhenNoValueFieldIsConfigured() {
    configure('');

    LOBA_AC_Pesquisa.Matches matches = opportunities(PORTAL);

    Assert.areEqual(1, matches.ids.size(), 'Found: ' + matches.labels);
    Assert.isTrue(
      matches.labels[0]
        .endsWith(LOBA_AC_OpportunityContextFormatter.formatMoney(18400) + ')'),
      matches.labels[0]
    );
  }

  @IsTest
  static void shouldStillFindTheDealAndShowAmount_WhenTheConfiguredFieldIsInvalid() {
    String amount =
      LOBA_AC_OpportunityContextFormatter.formatMoney(18400) + ')';
    String cafeTerm = String.valueOf(accountId(CAFE));

    for (
      String invalid : new List<String>{
        'Nao_Existe__c',
        'Name',
        'Account.AnnualRevenue',
        'Amount FROM Opportunity WHERE Name != \'\' LIMIT 1 --'
      }
    ) {
      configure(invalid);

      LOBA_AC_Pesquisa.Matches byName = opportunities(PORTAL);
      LOBA_AC_Pesquisa.Matches byPage = LOBA_AC_Pesquisa.opportunitiesOrPage(
          new List<String>{ cafeTerm }
        )
        .get(cafeTerm);

      Assert.areEqual(
        1,
        byName.ids.size(),
        'The search still runs: ' + invalid
      );
      Assert.isTrue(byName.labels[0].endsWith(amount), byName.labels[0]);
      Assert.areEqual(1, byPage.ids.size(), 'So does the page: ' + invalid);
      Assert.isTrue(byPage.labels[0].endsWith(amount), byPage.labels[0]);
    }
  }
}
