/**
 * Tests for the texts of "LOBA Decidir aprovação": a line of the list with and without every optional part, the day, the
 * review that asks for the yes, and the reason a decision was refused by the platform.
 */
@IsTest
private class LOBA_PR_DecidirTextoTest {
  private static Quote inMemory() {
    return LOBA_PR_TestData.quote(
      LOBA_PR_TestData.QUOTE_ONE,
      '00000017',
      'Draft',
      36000,
      Datetime.now(),
      null,
      LOBA_PR_TestData.DEAL_ONE,
      'Frota Norte',
      false,
      null,
      'Cliente Norte'
    );
  }

  @IsTest
  static void shouldWriteEveryPartOfTheLine_WhenTheItemKnowsThem() {
    LOBA_PR_AprovacaoPlataforma.Item item = LOBA_PR_AprovacaoDuplo.item(
      LOBA_PR_TestData.QUOTE_ONE,
      'Eu',
      true,
      'Rita Comercial',
      'Direção Comercial'
    );

    String line = LOBA_PR_DecidirTexto.lineOf(item, inMemory());

    Assert.isTrue(line.startsWith('Proposta nº 00000017, Frota Norte'), line);
    Assert.isTrue(line.contains('Cliente Norte'), line);
    Assert.isTrue(line.contains('36 000 €'), line);
    Assert.isTrue(line.contains('Rita Comercial'), line);
    Assert.isTrue(line.contains('Direção Comercial'), line);
  }

  @IsTest
  static void shouldLeaveOutWhatIsNotKnown_WhenTheItemHasNoSenderAndNoStep() {
    LOBA_PR_AprovacaoPlataforma.Item item = LOBA_PR_AprovacaoDuplo.item(
      LOBA_PR_TestData.QUOTE_ONE,
      'Eu',
      true,
      null,
      null
    );

    String line = LOBA_PR_DecidirTexto.lineOf(item, inMemory());

    Assert.isFalse(line.contains(' · '), line);
  }

  @IsTest
  static void shouldSayThereIsNoDate_WhenTheMomentIsNull() {
    Assert.areEqual(
      System.Label.LOBA_PR_Resultado_SemData,
      LOBA_PR_DecidirTexto.dayOf(null)
    );
    Assert.areEqual(
      LOBA_AC_OpportunityContextFormatter.formatDate(
        LOBA_AC_DataHora.lisbonDay(Datetime.now())
      ),
      LOBA_PR_DecidirTexto.dayOf(Datetime.now())
    );
  }

  @IsTest
  static void shouldAskForTheYes_WhenReviewingAnApprovalAndARejection() {
    Opportunity deal = LOBA_PR_TestData.createDeal(
      LOBA_PR_TestData.createAccount('Cliente Norte').Id,
      'Frota Norte'
    );
    Quote stored = [
      SELECT Id, QuoteNumber
      FROM Quote
      WHERE Id = :LOBA_PR_TestData.createQuote(deal.Id, 'Proposta').Id
    ];
    LOBA_PR_AprovacaoPlataforma.Item item = LOBA_PR_AprovacaoDuplo.item(
      stored.Id,
      'Eu',
      true,
      'Rita Comercial',
      null
    );

    String approve = LOBA_PR_DecidirTexto.reviewText(
      stored,
      item,
      LOBA_PR_DecidirAprovacao.DECISION_APPROVE,
      null
    );
    String reject = LOBA_PR_DecidirTexto.reviewText(
      stored,
      item,
      LOBA_PR_DecidirAprovacao.DECISION_REJECT,
      'caro de mais'
    );

    Assert.isTrue(
      approve.endsWith(
        String.format(
          System.Label.LOBA_PR_Decidir_PedeOkAprovar,
          new List<String>{ stored.QuoteNumber }
        )
      ),
      approve
    );
    Assert.isTrue(approve.contains(System.Label.LOBA_PR_Decidir_PassoSemNome));
    Assert.isTrue(
      reject.endsWith(
        String.format(
          System.Label.LOBA_PR_Decidir_PedeOkRejeitar,
          new List<String>{ stored.QuoteNumber }
        )
      ),
      reject
    );
    Assert.isTrue(reject.contains('caro de mais'), reject);
  }

  @IsTest
  static void shouldExplainARefusedDecision_ByTheStatusCode() {
    Quote target = inMemory();
    List<String> quoteNumber = new List<String>{ '00000017' };

    Assert.areEqual(
      String.format(System.Label.LOBA_PR_Decidir_SemAcesso, quoteNumber),
      LOBA_PR_DecidirTexto.refusalOfPlatform(
        target,
        LOBA_PR_AprovacaoDuplo.recusa(
          'INSUFFICIENT_ACCESS_ON_CROSS_REFERENCE_ENTITY',
          'x'
        )
      )
    );
    Assert.areEqual(
      String.format(System.Label.LOBA_PR_Decidir_JaDecidida, quoteNumber),
      LOBA_PR_DecidirTexto.refusalOfPlatform(
        target,
        LOBA_PR_AprovacaoDuplo.recusa('INVALID_CROSS_REFERENCE_KEY', 'x')
      )
    );
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Decidir_NaoGravada,
        new List<String>{ '00000017', LOBA_PR_Erros.ROW_LOCK }
      ),
      LOBA_PR_DecidirTexto.refusalOfPlatform(
        target,
        LOBA_PR_AprovacaoDuplo.recusa('UNABLE_TO_LOCK_ROW', 'x')
      )
    );
  }

  @IsTest
  static void shouldSayThereIsNoValue_WhenTheProposalHasNoTotal() {
    Quote withoutTotal = LOBA_PR_TestData.quote(
      LOBA_PR_TestData.QUOTE_ONE,
      '00000017',
      'Draft',
      null,
      Datetime.now(),
      null,
      LOBA_PR_TestData.DEAL_ONE,
      'Frota Norte',
      false,
      null,
      'Cliente Norte'
    );
    LOBA_PR_AprovacaoPlataforma.Item item = LOBA_PR_AprovacaoDuplo.item(
      LOBA_PR_TestData.QUOTE_ONE,
      'Eu',
      true,
      null,
      null
    );

    Assert.isTrue(
      LOBA_PR_DecidirTexto.lineOf(item, withoutTotal)
        .contains(System.Label.LOBA_PR_Resultado_SemValor)
    );
  }
}
