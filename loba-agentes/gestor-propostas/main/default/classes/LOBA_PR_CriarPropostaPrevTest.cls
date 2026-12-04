/**
 * Tests of LOBA_PR_CriarProposta, the review («rever»), what it shows: it writes nothing, the preview (deal, owner note,
 * lines, conditions, discount, the other live proposals, the closing line) and the token. The refusals are tested in
 * LOBA_PR_CriarPropostaTest and the save in LOBA_PR_CriarPropostaGravarTest. Standard objects only; the org's words come
 * from LOBA_AC_Config overrides and the expected sentences from the Custom Labels. Quote.Tax stands in for a client's
 * proposal-level discount field in an empty org.
 */
@IsTest
private class LOBA_PR_CriarPropostaPrevTest {
  @TestSetup
  static void makeData() {
    LOBA_PR_CriarPropostaTestHelp.setup();
  }

  @IsTest
  static void shouldWriteNothing_WhenReviewing() {
    Integer quotes = [SELECT COUNT() FROM Quote];
    Integer lines = [SELECT COUNT() FROM QuoteLineItem];

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.review(
      LOBA_PR_CriarPropostaTestHelp.DEAL,
      LOBA_PR_CriarPropostaTestHelp.LINES
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.areEqual(quotes, [SELECT COUNT() FROM Quote]);
    Assert.areEqual(lines, [SELECT COUNT() FROM QuoteLineItem]);
  }

  @IsTest
  static void shouldShowDealLinesTotalConditionsAndClosingLine_WhenReviewing() {
    Opportunity deal = LOBA_PR_CriarPropostaTestHelp.deal(
      LOBA_PR_CriarPropostaTestHelp.DEAL
    );
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_CONDITION_FIELDS,
      'Description;ExpirationDate'
    );
    String conditions = 'Description: Entrega em duas fases; ExpirationDate: 31/12/2030';
    LOBA_PR_CriarProposta.Request request = LOBA_PR_CriarPropostaTestHelp.request(
      'rever',
      LOBA_PR_CriarPropostaTestHelp.DEAL,
      LOBA_PR_CriarPropostaTestHelp.LINES
    );
    request.condicoes = conditions;

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.run(
      request
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    String expectedLines = LOBA_PR_LinhasPedido.texto(
      LOBA_PR_LinhasPedido.match(
        LOBA_PR_LinhasPedido.parse(LOBA_PR_CriarPropostaTestHelp.LINES),
        deal.Pricebook2Id
      )
    );
    Assert.isTrue(response.resumo.contains(expectedLines), response.resumo);
    for (
      String line : LOBA_PR_CamposEscrita.parse(
          'Quote',
          LOBA_AC_Config.QUOTE_CONDITION_FIELDS,
          conditions,
          true
        )
        .lines
    ) {
      Assert.isTrue(response.resumo.contains(line), response.resumo);
    }
    Assert.isTrue(
      response.resumo.startsWith(
        String.format(
          System.Label.LOBA_PR_CriarProposta_PrevNegocio,
          new List<String>{ deal.Name, 'Cliente Criar Teste' }
        )
      ),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.endsWith(System.Label.LOBA_PR_CriarProposta_PrevOk),
      response.resumo
    );
    Assert.isFalse(
      response.resumo.contains(
        System.Label.LOBA_PR_CriarProposta_PrevEmTeuNome
      ),
      'The deal is the user\'s own: no note'
    );
    Assert.areEqual(deal.Id, response.oportunidadeId);
    Assert.areEqual(deal.Name, response.oportunidadeNome);
  }

  @IsTest
  static void shouldGiveTheTokenItsParts_WhenReviewing() {
    Opportunity deal = LOBA_PR_CriarPropostaTestHelp.deal(
      LOBA_PR_CriarPropostaTestHelp.DEAL
    );

    String token = LOBA_PR_CriarPropostaTestHelp.token(
      LOBA_PR_CriarPropostaTestHelp.request(
        'rever',
        LOBA_PR_CriarPropostaTestHelp.DEAL,
        LOBA_PR_CriarPropostaTestHelp.LINES
      )
    );

    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(token);
    Assert.isTrue(parts.ok(), '' + parts.erro);
    Assert.areEqual(LOBA_PR_Pedido.CRIAR, parts.acao);
    Assert.areEqual(deal.Id, parts.registo);
    Assert.areEqual(deal.SystemModstamp.getTime(), parts.visto.getTime());
    Assert.areEqual(UserInfo.getUserId(), parts.utilizador);
    Assert.isNotNull(parts.carga.get(LOBA_PR_CriarProposta.KEY_LINES));
  }

  @IsTest
  static void shouldFindTheDeal_WhenOnlyThePageRecordIsGiven() {
    Opportunity deal = LOBA_PR_CriarPropostaTestHelp.deal(
      LOBA_PR_CriarPropostaTestHelp.DEAL
    );
    LOBA_PR_CriarProposta.Request request = LOBA_PR_CriarPropostaTestHelp.request(
      'rever',
      null,
      LOBA_PR_CriarPropostaTestHelp.LINES
    );
    request.registoAberto = String.valueOf(deal.Id);

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.run(
      request
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.areEqual(deal.Id, response.oportunidadeId);
  }

  @IsTest
  static void shouldListTheOtherLiveProposalsAndTheWarning_WhenReviewing() {
    Opportunity deal = LOBA_PR_CriarPropostaTestHelp.deal(
      LOBA_PR_CriarPropostaTestHelp.DEAL
    );
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.NEW_QUOTE_WARNING,
      'Aviso da organizacao: a anterior passa a recusada.'
    );
    Quote alive = LOBA_PR_TestData.createQuote(deal.Id, 'Viva');
    Quote accepted = LOBA_PR_TestData.createQuote(deal.Id, 'Aceite');
    accepted.Status = LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_ACCEPTED);
    update accepted;
    Quote liveRow = [
      SELECT QuoteNumber, Status, TotalPrice
      FROM Quote
      WHERE Id = :alive.Id
    ];
    String acceptedNumber = [
      SELECT QuoteNumber
      FROM Quote
      WHERE Id = :accepted.Id
    ]
    .QuoteNumber;

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.review(
      LOBA_PR_CriarPropostaTestHelp.DEAL,
      LOBA_PR_CriarPropostaTestHelp.LINES
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    String sentence = String.format(
      System.Label.LOBA_PR_CriarProposta_PrevOutra,
      new List<String>{
        liveRow.QuoteNumber,
        LOBA_AC_PicklistLabels.labelOf(Quote.Status, liveRow.Status),
        LOBA_PR_LinhasPedido.money(liveRow.TotalPrice ?? 0)
      }
    );
    Assert.isTrue(response.resumo.contains(sentence), response.resumo);
    Assert.isFalse(response.resumo.contains(acceptedNumber + ' '));
    Assert.isTrue(
      response.resumo.contains(
        'Aviso da organizacao: a anterior passa a recusada.'
      )
    );
    Assert.isTrue(
      response.resumo.indexOf(sentence) <
      response.resumo.indexOf('Aviso da organizacao'),
      'The warning follows the proposals'
    );
  }

  @IsTest
  static void shouldShowTheDiscountOnTheLines_WhenTheOrgHasNoDiscountField() {
    LOBA_PR_CriarProposta.Request request = LOBA_PR_CriarPropostaTestHelp.request(
      'rever',
      LOBA_PR_CriarPropostaTestHelp.DEAL,
      '1 Produto Criar A; 1 Produto Criar B @ 10 %'
    );
    request.desconto = '4 %';

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.run(
      request
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_CriarProposta_PrevDescontoLinhas,
          new List<String>{ '4' }
        )
      ),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_LinhasPedido_Desconto,
          new List<String>{ '4' }
        )
      ),
      'The line without its own discount shows 4: ' + response.resumo
    );
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_LinhasPedido_Desconto,
          new List<String>{ '10' }
        )
      ),
      'The line with its own discount keeps 10: ' + response.resumo
    );
  }

  @IsTest
  static void shouldShowTheDiscountOfTheProposal_WhenTheOrgHasADiscountField() {
    // Quote.Tax stands in for a client's proposal-level discount field.
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_DISCOUNT_FIELD, 'Tax');
    LOBA_PR_CriarProposta.Request request = LOBA_PR_CriarPropostaTestHelp.request(
      'rever',
      LOBA_PR_CriarPropostaTestHelp.DEAL,
      LOBA_PR_CriarPropostaTestHelp.LINES
    );
    request.desconto = '4,5';

    LOBA_PR_CriarProposta.Response response = LOBA_PR_CriarPropostaTestHelp.run(
      request
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_CriarProposta_PrevDescontoCampo,
          new List<String>{ '4,5' }
        )
      ),
      response.resumo
    );
    Assert.isFalse(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_CriarProposta_PrevDescontoLinhas,
          new List<String>{ '4,5' }
        )
      ),
      'With a discount field the lines carry no discount'
    );
  }

  @IsTest
  static void shouldTellWhoOwnsTheDeal_WhenItIsAnotherUsers() {
    Opportunity deal = LOBA_PR_CriarPropostaTestHelp.deal(
      LOBA_PR_CriarPropostaTestHelp.DEAL
    );
    User rep = LOBA_PR_TestData.createRep();

    LOBA_PR_CriarProposta.Response response;
    System.runAs(rep) {
      response = LOBA_PR_CriarPropostaTestHelp.review(
        String.valueOf(deal.Id),
        LOBA_PR_CriarPropostaTestHelp.LINES
      );
    }

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_NegocioAlvo_DeOutro,
          new List<String>{ deal.Owner.Name }
        )
      ),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains(
        System.Label.LOBA_PR_CriarProposta_PrevEmTeuNome
      ),
      response.resumo
    );
    Assert.areEqual(rep.Id, LOBA_PR_Pedido.parse(response.pedido).utilizador);
  }
}
