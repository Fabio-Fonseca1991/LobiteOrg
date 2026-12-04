/**
 * Tests of LOBA_PR_NegocioAlvo: finding the deal a write is about, and whether it may be written. Standard objects and
 * fields only; the org's words come from LOBA_AC_Config overrides. An org without record types cannot hold a deal of a
 * given type in a test, so the record-type rule is tested through the overload that takes the type's names.
 */
@IsTest
private class LOBA_PR_NegocioAlvoTest {
  @TestSetup
  static void makeData() {
    Account client = LOBA_PR_TestData.createAccount('Cliente Alvo Teste');
    LOBA_PR_TestData.createDeal(client.Id, 'Frota Atlantico Alvo');
    LOBA_PR_TestData.createClosedDeal(client.Id, 'Negocio Fechado Alvo', true);
  }

  @IsTest
  static void shouldFindTheDeal_WhenTheWordsAreItsName() {
    LOBA_PR_NegocioAlvo.Alvo alvo = LOBA_PR_NegocioAlvo.find(
      'frota atlântico',
      null
    );

    Assert.isNull(alvo.erro);
    Assert.areEqual('Frota Atlantico Alvo', alvo.negocio.Name);
  }

  @IsTest
  static void shouldFindTheDeal_WhenTheWordsAreTheAccountsName() {
    LOBA_PR_NegocioAlvo.Alvo alvo = LOBA_PR_NegocioAlvo.find(
      'Cliente Alvo',
      null
    );

    Assert.isNull(alvo.erro);
    Assert.areEqual('Frota Atlantico Alvo', alvo.negocio.Name);
  }

  @IsTest
  static void shouldReadTheDealsFacts_WhenFound() {
    Opportunity deal = dealNamed('Frota Atlantico Alvo');

    Opportunity found = LOBA_PR_NegocioAlvo.find(deal.Id, null).negocio;

    Assert.areEqual(deal.Id, found.Id);
    Assert.areEqual(deal.StageName, found.StageName);
    Assert.isFalse(found.IsClosed);
    Assert.areEqual(Test.getStandardPricebookId(), found.Pricebook2Id);
    // Pricebook2.Name is not asserted: a test cannot read the standard price book's row, only its Id.
    Assert.areEqual('Cliente Alvo Teste', found.Account.Name);
    Assert.areEqual(UserInfo.getUserId(), found.OwnerId);
    Assert.isNotNull(found.Owner.Name);
    Assert.isNotNull(found.SystemModstamp);
  }

  @IsTest
  static void shouldFindTheDeal_WhenTheTermIsItsId() {
    Opportunity deal = dealNamed('Frota Atlantico Alvo');

    LOBA_PR_NegocioAlvo.Alvo alvo = LOBA_PR_NegocioAlvo.find(
      'Opportunity ' + deal.Id,
      null
    );

    Assert.areEqual(deal.Id, alvo.negocio.Id);
  }

  @IsTest
  static void shouldFindAClosedDeal_WhenTheTermIsItsId() {
    Opportunity closed = dealNamed('Negocio Fechado Alvo');

    LOBA_PR_NegocioAlvo.Alvo alvo = LOBA_PR_NegocioAlvo.find(closed.Id, null);

    Assert.areEqual(closed.Id, alvo.negocio.Id);
    Assert.isTrue(alvo.negocio.IsClosed);
  }

  @IsTest
  static void shouldFindTheDeal_WhenThePageRecordIsTheDeal() {
    Opportunity deal = dealNamed('Frota Atlantico Alvo');

    LOBA_PR_NegocioAlvo.Alvo alvo = LOBA_PR_NegocioAlvo.find(null, deal.Id);

    Assert.areEqual(deal.Id, alvo.negocio.Id);
  }

  @IsTest
  static void shouldFindTheDealOfTheQuote_WhenThePageRecordIsAQuote() {
    Opportunity deal = dealNamed('Frota Atlantico Alvo');
    Quote proposal = LOBA_PR_TestData.createQuote(deal.Id, 'Proposta alvo');

    LOBA_PR_NegocioAlvo.Alvo alvo = LOBA_PR_NegocioAlvo.find('', proposal.Id);

    Assert.areEqual(deal.Id, alvo.negocio.Id);
  }

  @IsTest
  static void shouldFindTheDealOfTheQuote_WhenTheTermIsTheQuotesId() {
    Opportunity deal = dealNamed('Frota Atlantico Alvo');
    Quote proposal = LOBA_PR_TestData.createQuote(deal.Id, 'Proposta alvo');

    LOBA_PR_NegocioAlvo.Alvo alvo = LOBA_PR_NegocioAlvo.find(proposal.Id, null);

    Assert.areEqual(deal.Id, alvo.negocio.Id);
  }

  @IsTest
  static void shouldFindTheDealOfTheQuote_WhenTheTermIsTheQuoteNumber() {
    Opportunity deal = dealNamed('Frota Atlantico Alvo');
    Quote proposal = LOBA_PR_TestData.createQuote(deal.Id, 'Proposta alvo');
    String quoteNumber = [SELECT QuoteNumber FROM Quote WHERE Id = :proposal.Id]
    .QuoteNumber;

    LOBA_PR_NegocioAlvo.Alvo alvo = LOBA_PR_NegocioAlvo.find(
      'nº ' + quoteNumber,
      null
    );

    Assert.isNull(alvo.erro);
    Assert.areEqual(deal.Id, alvo.negocio.Id);
  }

  @IsTest
  static void shouldFindTheOnlyOpenDeal_WhenThePageRecordIsAnAccount() {
    Account client = [SELECT Id FROM Account WHERE Name = 'Cliente Alvo Teste'];

    LOBA_PR_NegocioAlvo.Alvo alvo = LOBA_PR_NegocioAlvo.find(null, client.Id);

    Assert.isNull(alvo.erro);
    Assert.areEqual('Frota Atlantico Alvo', alvo.negocio.Name);
  }

  @IsTest
  static void shouldGiveCandidates_WhenTheAccountHasSeveralOpenDeals() {
    Account client = [SELECT Id FROM Account WHERE Name = 'Cliente Alvo Teste'];
    LOBA_PR_TestData.createDeal(client.Id, 'Segundo Negocio Alvo');

    LOBA_PR_NegocioAlvo.Alvo alvo = LOBA_PR_NegocioAlvo.find(null, client.Id);

    Assert.isNull(alvo.negocio);
    Assert.areEqual(System.Label.LOBA_PR_NegocioAlvo_Varios, alvo.erro);
    Assert.areEqual(2, alvo.candidatos.split('\n').size());
    Assert.isTrue(alvo.candidatos.contains('Segundo Negocio Alvo'));
  }

  @IsTest
  static void shouldGiveCandidates_WhenTheWordsFitSeveralDeals() {
    Account client = [SELECT Id FROM Account WHERE Name = 'Cliente Alvo Teste'];
    LOBA_PR_TestData.createDeal(client.Id, 'Frota Atlantico Segunda');

    LOBA_PR_NegocioAlvo.Alvo alvo = LOBA_PR_NegocioAlvo.find(
      'Frota Atlantico',
      null
    );

    Assert.isNull(alvo.negocio);
    Assert.areEqual(System.Label.LOBA_PR_NegocioAlvo_Varios, alvo.erro);
    Assert.isTrue(alvo.candidatos.contains('Frota Atlantico Segunda'));
    Assert.isTrue(alvo.candidatos.contains('Frota Atlantico Alvo'));
  }

  @IsTest
  static void shouldSayNotFound_WhenNothingFits() {
    LOBA_PR_NegocioAlvo.Alvo alvo = LOBA_PR_NegocioAlvo.find(
      'zzz inexistente',
      null
    );

    Assert.isNull(alvo.negocio);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_NegocioAlvo_NaoEncontrado,
        new List<String>{ 'zzz inexistente' }
      ),
      alvo.erro
    );
    Assert.areEqual('', alvo.candidatos);
  }

  @IsTest
  static void shouldAskForTheDeal_WhenNothingIsGiven() {
    Assert.areEqual(
      System.Label.LOBA_PR_NegocioAlvo_Indicar,
      LOBA_PR_NegocioAlvo.find(null, null).erro
    );
    Assert.areEqual(
      System.Label.LOBA_PR_NegocioAlvo_Indicar,
      LOBA_PR_NegocioAlvo.find('  ', null).erro
    );
  }

  @IsTest
  static void shouldSayThePageLeadsToNoDeal_WhenTheAccountHasNoOpenDeal() {
    Account lonely = LOBA_PR_TestData.createAccount('Conta Sem Negocio');

    LOBA_PR_NegocioAlvo.Alvo alvo = LOBA_PR_NegocioAlvo.find(null, lonely.Id);

    Assert.isNull(alvo.negocio);
    Assert.areEqual(
      System.Label.LOBA_PR_NegocioAlvo_SemNegocioNaPagina,
      alvo.erro
    );
  }

  @IsTest
  static void shouldUseThePage_WhenTheWordsFindNothing() {
    Opportunity deal = dealNamed('Frota Atlantico Alvo');

    LOBA_PR_NegocioAlvo.Alvo alvo = LOBA_PR_NegocioAlvo.find(
      'zzz inexistente',
      deal.Id
    );

    Assert.areEqual(deal.Id, alvo.negocio.Id);
  }

  @IsTest
  static void shouldGiveNoReason_WhenTheDealIsOpen() {
    Assert.isNull(
      LOBA_PR_NegocioAlvo.closedReason(dealNamed('Frota Atlantico Alvo'))
    );
  }

  @IsTest
  static void shouldNameTheDealAndItsStage_WhenTheDealIsClosed() {
    Opportunity closed = LOBA_PR_NegocioAlvo.find(
        dealNamed('Negocio Fechado Alvo').Id,
        null
      )
      .negocio;

    String reason = LOBA_PR_NegocioAlvo.closedReason(closed);

    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Geral_NegocioFechado,
        new List<String>{
          'Negocio Fechado Alvo',
          LOBA_AC_PicklistLabels.labelOf(
            Opportunity.StageName,
            closed.StageName
          )
        }
      ),
      reason
    );
  }

  @IsTest
  static void shouldAllowQuotes_WhenNoRestrictionIsSet() {
    Assert.isNull(
      LOBA_PR_NegocioAlvo.quoteReason(dealNamed('Frota Atlantico Alvo'))
    );
    Assert.isFalse(
      LOBA_PR_NegocioAlvo.onlyStageBlocks(dealNamed('Frota Atlantico Alvo'))
    );
    Assert.isNull(
      LOBA_PR_NegocioAlvo.stageToPropose(dealNamed('Frota Atlantico Alvo'))
    );
  }

  @IsTest
  static void shouldAllowQuotes_WhenTheStageIsInTheList() {
    Opportunity deal = dealNamed('Frota Atlantico Alvo');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_STAGES,
      'Outra;' + deal.StageName
    );

    Assert.isNull(LOBA_PR_NegocioAlvo.quoteReason(deal));
  }

  @IsTest
  static void shouldNameTheAllowedStages_WhenTheStageIsNotInTheList() {
    Opportunity deal = dealNamed('Frota Atlantico Alvo');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_STAGES,
      'Etapa A;Etapa B'
    );

    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_NegocioAlvo_EtapaNaoAceita,
        new List<String>{
          String.format(
            System.Label.LOBA_PR_NegocioAlvo_Ou,
            new List<String>{ 'Etapa A', 'Etapa B' }
          ),
          deal.StageName
        }
      ),
      LOBA_PR_NegocioAlvo.quoteReason(deal)
    );
  }

  @IsTest
  static void shouldUseTheSingularSentence_WhenOnlyOneStageIsAllowed() {
    Opportunity deal = dealNamed('Frota Atlantico Alvo');
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_STAGES, 'Etapa A');

    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_NegocioAlvo_EtapaUnicaNaoAceita,
        new List<String>{ 'Etapa A', deal.StageName }
      ),
      LOBA_PR_NegocioAlvo.quoteReason(deal)
    );
  }

  @IsTest
  static void shouldJoinThreeStagesWithCommas_WhenSeveralAreAllowed() {
    Opportunity deal = dealNamed('Frota Atlantico Alvo');
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_STAGES, 'A;B;C');

    String reason = LOBA_PR_NegocioAlvo.quoteReason(deal);

    Assert.isTrue(reason.contains('A, B'));
    Assert.isTrue(
      reason.contains(
        String.format(
          System.Label.LOBA_PR_NegocioAlvo_Ou,
          new List<String>{ 'A, B', 'C' }
        )
      )
    );
  }

  @IsTest
  static void shouldSayTheStageIsTheOnlyObstacle_WhenTheStageIsWrongAndTheDealIsOpen() {
    Opportunity deal = dealNamed('Frota Atlantico Alvo');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_STAGES,
      'Etapa A;Etapa B'
    );

    Assert.isTrue(LOBA_PR_NegocioAlvo.onlyStageBlocks(deal));
    Assert.areEqual('Etapa A', LOBA_PR_NegocioAlvo.stageToPropose(deal));
  }

  @IsTest
  static void shouldNotOfferAStage_WhenTheDealIsClosed() {
    Opportunity closed = LOBA_PR_NegocioAlvo.find(
        dealNamed('Negocio Fechado Alvo').Id,
        null
      )
      .negocio;
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_STAGES, 'Etapa A');

    Assert.isNotNull(LOBA_PR_NegocioAlvo.quoteReason(closed));
    Assert.isFalse(LOBA_PR_NegocioAlvo.onlyStageBlocks(closed));
    Assert.isNull(LOBA_PR_NegocioAlvo.stageToPropose(closed));
  }

  @IsTest
  static void shouldAllowQuotes_WhenTheRecordTypeIsListedByNameOrDeveloperName() {
    Opportunity deal = dealNamed('Frota Atlantico Alvo');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_RECORD_TYPES,
      'Frota B2B'
    );
    Assert.isNull(
      LOBA_PR_NegocioAlvo.quoteReason(deal, 'Frota B2B', 'Frota_B2B')
    );

    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_RECORD_TYPES,
      'frota_b2b'
    );
    Assert.isNull(
      LOBA_PR_NegocioAlvo.quoteReason(deal, 'Frota B2B', 'Frota_B2B')
    );
  }

  @IsTest
  static void shouldNameTheAllowedTypes_WhenTheRecordTypeIsNotListed() {
    Opportunity deal = dealNamed('Frota Atlantico Alvo');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_RECORD_TYPES,
      'Frota B2B'
    );

    String reason = LOBA_PR_NegocioAlvo.quoteReason(
      deal,
      'Particulares',
      'B2C'
    );

    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_NegocioAlvo_TipoNaoAceita,
        new List<String>{ 'Frota B2B', 'Particulares' }
      ),
      reason
    );
    Assert.isFalse(
      LOBA_PR_NegocioAlvo.onlyStageBlocks(deal, 'Particulares', 'B2C')
    );
  }

  @IsTest
  static void shouldNotRestrictByType_WhenTheOrgHasNoRecordTypes() {
    Opportunity deal = dealNamed('Frota Atlantico Alvo');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_RECORD_TYPES,
      'Frota B2B'
    );

    Assert.isNull(LOBA_PR_NegocioAlvo.quoteReason(deal));
  }

  @IsTest
  static void shouldTellTheTypeFirst_WhenBothTheTypeAndTheStageAreWrong() {
    Opportunity deal = dealNamed('Frota Atlantico Alvo');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_RECORD_TYPES,
      'Frota B2B'
    );
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_STAGES, 'Etapa A');

    String reason = LOBA_PR_NegocioAlvo.quoteReason(
      deal,
      'Particulares',
      'B2C'
    );

    Assert.isTrue(reason.contains('Particulares'));
    Assert.isFalse(
      LOBA_PR_NegocioAlvo.onlyStageBlocks(deal, 'Particulares', 'B2C')
    );
  }

  @IsTest
  static void shouldGiveNoNote_WhenTheDealIsTheRunningUsers() {
    Assert.isNull(
      LOBA_PR_NegocioAlvo.ownerNote(dealNamed('Frota Atlantico Alvo'))
    );
  }

  @IsTest
  static void shouldNameTheOwner_WhenTheDealIsAnotherUsers() {
    Opportunity deal = dealNamed('Frota Atlantico Alvo');
    User rep = LOBA_PR_TestData.createRep();
    String note;
    System.runAs(rep) {
      note = LOBA_PR_NegocioAlvo.ownerNote(
        LOBA_PR_NegocioAlvo.find(deal.Id, null).negocio
      );
    }

    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_NegocioAlvo_DeOutro,
        new List<String>{ deal.Owner.Name }
      ),
      note
    );
  }

  @IsTest
  static void shouldFindTheDealAsAnotherUser_WhenTheyCanSeeIt() {
    Opportunity deal = dealNamed('Frota Atlantico Alvo');
    User rep = LOBA_PR_TestData.createRep();
    LOBA_PR_NegocioAlvo.Alvo alvo;
    System.runAs(rep) {
      alvo = LOBA_PR_NegocioAlvo.find('Frota Atlantico', null);
    }

    Assert.isNull(alvo.erro);
    Assert.areEqual(deal.Id, alvo.negocio.Id);
  }

  @IsTest
  static void shouldSayAnotherPerson_WhenTheOwnerHasNoName() {
    Opportunity deal = new Opportunity(
      OwnerId = LOBA_PR_TestData.createRep().Id
    );

    Assert.areEqual(
      System.Label.LOBA_PR_NegocioAlvo_DeOutroSemNome,
      LOBA_PR_NegocioAlvo.ownerNote(deal)
    );
  }

  private static Opportunity dealNamed(String name) {
    return [
      SELECT Id, Name, StageName, IsClosed, OwnerId, Owner.Name
      FROM Opportunity
      WHERE Name = :name
      LIMIT 1
    ];
  }
}
