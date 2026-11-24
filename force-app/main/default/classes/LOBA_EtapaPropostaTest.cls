/**
 * LOBA_EtapaProposta: the eight proposal steps as neutral codes, derived from facts and never from a label, and the
 * label the rep reads for each (Lobite's pt-PT text by default, the client's when configured).
 */
@IsTest
private class LOBA_EtapaPropostaTest {
  @IsTest
  static void shouldKeepTheStepsInTheirOrder() {
    Assert.areEqual(
      new List<String>{ '1', '2', '3', '4', '5', '6', '7', '8A', '8R' },
      LOBA_EtapaProposta.codes()
    );
  }

  @IsTest
  static void shouldGiveLobitesTextWithoutConfiguration() {
    Assert.areEqual(
      '1 · Necessidades por validar',
      LOBA_EtapaProposta.label(LOBA_EtapaProposta.NEEDS_TO_VALIDATE)
    );
    Assert.areEqual(
      '2 · Necessidades validadas',
      LOBA_EtapaProposta.label(LOBA_EtapaProposta.NEEDS_VALIDATED)
    );
    Assert.areEqual(
      '3 · Produtos adicionados',
      LOBA_EtapaProposta.label(LOBA_EtapaProposta.PRODUCTS_ADDED)
    );
    Assert.areEqual(
      '4 · Proposta criada',
      LOBA_EtapaProposta.label(LOBA_EtapaProposta.QUOTE_CREATED)
    );
    Assert.areEqual(
      '5 · Em aprovação',
      LOBA_EtapaProposta.label(LOBA_EtapaProposta.IN_APPROVAL)
    );
    Assert.areEqual(
      '6 · Aprovada',
      LOBA_EtapaProposta.label(LOBA_EtapaProposta.APPROVED)
    );
    Assert.areEqual(
      '7 · Apresentada',
      LOBA_EtapaProposta.label(LOBA_EtapaProposta.PRESENTED)
    );
    Assert.areEqual(
      '8 · Aceite',
      LOBA_EtapaProposta.label(LOBA_EtapaProposta.ACCEPTED)
    );
    Assert.areEqual(
      '8 · Recusada',
      LOBA_EtapaProposta.label(LOBA_EtapaProposta.REFUSED)
    );
  }

  @IsTest
  static void shouldGiveTheCodeItself_WhenItIsNotOneOfTheNine() {
    Assert.areEqual('9', LOBA_EtapaProposta.label('9'));
    Assert.isNull(LOBA_EtapaProposta.label(null));
  }

  @IsTest
  static void shouldReadTheClientsText_WhenConfigured() {
    LOBA_Config.setText('Passo_Proposta_1', 'Passo A · Por validar');
    LOBA_Config.setText(
      LOBA_EtapaProposta.keyOf(LOBA_EtapaProposta.REFUSED),
      'Perdida'
    );

    Assert.areEqual(
      'Passo A · Por validar',
      LOBA_EtapaProposta.label(LOBA_EtapaProposta.NEEDS_TO_VALIDATE)
    );
    Assert.areEqual(
      'Perdida',
      LOBA_EtapaProposta.label(LOBA_EtapaProposta.REFUSED)
    );
    Assert.areEqual(
      '8 · Aceite',
      LOBA_EtapaProposta.label(LOBA_EtapaProposta.ACCEPTED),
      'A step without a record keeps its default'
    );
  }

  @IsTest
  static void shouldNameEachKeyAfterItsCode() {
    Assert.areEqual('Passo_Proposta_1', LOBA_EtapaProposta.keyOf('1'));
    Assert.areEqual('Passo_Proposta_8A', LOBA_EtapaProposta.keyOf('8A'));
    Assert.areEqual('Passo_Proposta_8R', LOBA_EtapaProposta.keyOf('8R'));
  }

  @IsTest
  static void shouldStartAtStepOne_WhenTheDealHasNothingYet() {
    Assert.areEqual('1', LOBA_EtapaProposta.codeOf(false, null, false, false));
  }

  @IsTest
  static void shouldGoToStepTwo_WhenTheNeedsAreValidated() {
    Assert.areEqual('2', LOBA_EtapaProposta.codeOf(false, null, false, true));
  }

  @IsTest
  static void shouldGoToStepThree_WhenTheDealHasLines() {
    Assert.areEqual('3', LOBA_EtapaProposta.codeOf(false, null, true, false));
    Assert.areEqual(
      '3',
      LOBA_EtapaProposta.codeOf(false, null, true, true),
      'Lines weigh more than validated needs'
    );
  }

  @IsTest
  static void shouldFollowTheSyncedQuotesStatus_WhenThereIsOne() {
    Assert.areEqual(
      '4',
      LOBA_EtapaProposta.codeOf(true, LOBA_QuoteStatus.DRAFT, true, true)
    );
    Assert.areEqual(
      '5',
      LOBA_EtapaProposta.codeOf(true, LOBA_QuoteStatus.IN_REVIEW, true, true)
    );
    Assert.areEqual(
      '6',
      LOBA_EtapaProposta.codeOf(true, LOBA_QuoteStatus.APPROVED, true, true)
    );
    Assert.areEqual(
      '7',
      LOBA_EtapaProposta.codeOf(true, LOBA_QuoteStatus.PRESENTED, true, true)
    );
    Assert.areEqual(
      '8A',
      LOBA_EtapaProposta.codeOf(true, LOBA_QuoteStatus.ACCEPTED, true, true)
    );
    Assert.areEqual(
      '8R',
      LOBA_EtapaProposta.codeOf(true, LOBA_QuoteStatus.DENIED, true, true)
    );
  }

  @IsTest
  static void shouldGiveStepFour_WhenTheSyncedQuoteHasAnUnknownOrHiddenStatus() {
    Assert.areEqual('4', LOBA_EtapaProposta.codeOf(true, null, false, false));
    Assert.areEqual(
      '4',
      LOBA_EtapaProposta.codeOf(true, 'Needs Review', false, false)
    );
  }

  @IsTest
  static void shouldGiveTheStepOfAQuoteStatus() {
    Assert.areEqual(
      '7',
      LOBA_EtapaProposta.codeOfQuoteStatus(LOBA_QuoteStatus.PRESENTED)
    );
    Assert.areEqual(
      '8A',
      LOBA_EtapaProposta.codeOfQuoteStatus(LOBA_QuoteStatus.ACCEPTED)
    );
    Assert.areEqual(
      '8R',
      LOBA_EtapaProposta.codeOfQuoteStatus(LOBA_QuoteStatus.DENIED)
    );
    Assert.areEqual(
      '4',
      LOBA_EtapaProposta.codeOfQuoteStatus(LOBA_QuoteStatus.DRAFT)
    );
  }

  @IsTest
  static void shouldNeverDeriveTheCodeFromALabel() {
    // The client renames every status word and every step text, even to each other's words: the code follows the
    // facts only.
    for (String status : LOBA_QuoteStatus.path()) {
      LOBA_Config.setText(LOBA_QuoteStatus.keyOf(status), '8 · Aceite');
    }
    for (String code : LOBA_EtapaProposta.codes()) {
      LOBA_Config.setText(LOBA_EtapaProposta.keyOf(code), 'Aprovada');
    }

    Assert.areEqual(
      '5',
      LOBA_EtapaProposta.codeOf(true, LOBA_QuoteStatus.IN_REVIEW, true, true)
    );
    Assert.areEqual(
      '8R',
      LOBA_EtapaProposta.codeOf(true, LOBA_QuoteStatus.DENIED, true, true)
    );
    Assert.areEqual('2', LOBA_EtapaProposta.codeOf(false, null, false, true));
  }
}
