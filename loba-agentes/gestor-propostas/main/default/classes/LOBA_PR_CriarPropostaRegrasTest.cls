/**
 * Tests of LOBA_PR_CriarPropostaRegras: the percentage read from the user's words, the discount field of the org and what
 * stands in the way of a proposal on a deal. Standard objects only; the org's words come from LOBA_AC_Config overrides.
 */
@IsTest
private class LOBA_PR_CriarPropostaRegrasTest {
  @TestSetup
  static void makeData() {
    LOBA_PR_CriarPropostaTestHelp.setup();
  }

  @IsTest
  static void shouldReadThePercentage_WhenItIsWrittenInPortugueseWays() {
    Assert.areEqual(4, LOBA_PR_CriarPropostaRegras.lerDesconto('4'));
    Assert.areEqual(4, LOBA_PR_CriarPropostaRegras.lerDesconto(' 4 % '));
    Assert.areEqual(4.5, LOBA_PR_CriarPropostaRegras.lerDesconto('4,5'));
    Assert.areEqual(100, LOBA_PR_CriarPropostaRegras.lerDesconto('100'));
  }

  @IsTest
  static void shouldGiveNoDiscount_WhenBlankOrZero() {
    Assert.isNull(LOBA_PR_CriarPropostaRegras.lerDesconto(null));
    Assert.isNull(LOBA_PR_CriarPropostaRegras.lerDesconto('  '));
    Assert.isNull(LOBA_PR_CriarPropostaRegras.lerDesconto('0 %'));
  }

  @IsTest
  static void shouldRefuseThePercentage_WhenItIsNotFromZeroToAHundred() {
    for (String bad : new List<String>{ '-1', '100,5', 'abc', '4 por cento' }) {
      try {
        LOBA_PR_CriarPropostaRegras.lerDesconto(bad);
        Assert.fail('Expected a refusal for ' + bad);
      } catch (IllegalArgumentException e) {
        Assert.areEqual(bad, e.getMessage());
      }
    }
  }

  @IsTest
  static void shouldNameTheDiscountField_WhenTheOrgConfiguresOne() {
    Assert.areEqual('', LOBA_PR_CriarPropostaRegras.campoDescontoConfigurado());

    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_DISCOUNT_FIELD, ' Tax ');

    Assert.areEqual(
      'Tax',
      LOBA_PR_CriarPropostaRegras.campoDescontoConfigurado()
    );
  }

  @IsTest
  static void shouldAcceptOnlyAFieldTheUserCanFill_WhenCheckingTheDiscountField() {
    Assert.areEqual('Tax', LOBA_PR_CriarPropostaRegras.campoUtilizavel('tax'));
    Assert.isNull(
      LOBA_PR_CriarPropostaRegras.campoUtilizavel('Campo_Inexistente__c')
    );
    Assert.isNull(
      LOBA_PR_CriarPropostaRegras.campoUtilizavel('QuoteNumber'),
      'A field nobody can create is no discount field'
    );
  }

  @IsTest
  static void shouldHaveNoRefusalAndNoLiveProposals_WhenTheDealIsFree() {
    Opportunity deal = LOBA_PR_CriarPropostaTestHelp.deal(
      LOBA_PR_CriarPropostaTestHelp.DEAL
    );

    LOBA_PR_CriarPropostaRegras.Verificacao check = LOBA_PR_CriarPropostaRegras.verificar(
      deal
    );

    Assert.isNull(check.erro);
    Assert.isNull(check.etapaSugerida);
    Assert.isTrue(check.vivas.isEmpty());
  }

  @IsTest
  static void shouldListOnlyTheLiveProposals_WhenTheDealHasAcceptedAndDeniedOnes() {
    Opportunity deal = LOBA_PR_CriarPropostaTestHelp.deal(
      LOBA_PR_CriarPropostaTestHelp.DEAL
    );
    Quote live = LOBA_PR_TestData.createQuote(deal.Id, 'Viva');
    Quote accepted = LOBA_PR_TestData.createQuote(deal.Id, 'Aceite');
    accepted.Status = LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_ACCEPTED);
    Quote denied = LOBA_PR_TestData.createQuote(deal.Id, 'Recusada');
    denied.Status = LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_DENIED);
    update new List<Quote>{ accepted, denied };

    LOBA_PR_CriarPropostaRegras.Verificacao check = LOBA_PR_CriarPropostaRegras.verificar(
      deal
    );

    Assert.isNull(check.erro);
    Assert.areEqual(1, check.vivas.size());
    Assert.areEqual(live.Id, check.vivas[0].Id);
  }

  @IsTest
  static void shouldRefuse_WhenTheDealIsClosed() {
    Opportunity closed = LOBA_PR_CriarPropostaTestHelp.deal(
      LOBA_PR_CriarPropostaTestHelp.CLOSED_DEAL
    );

    LOBA_PR_CriarPropostaRegras.Verificacao check = LOBA_PR_CriarPropostaRegras.verificar(
      closed
    );

    Assert.areEqual(LOBA_PR_NegocioAlvo.closedReason(closed), check.erro);
    Assert.isNull(check.etapaSugerida);
  }
}
