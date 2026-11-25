/**
 * Tests of LOBA_PR_EstadoProposta, the review («rever»): it writes nothing, repeats the refusals and returns the preview
 * and the token. The save is tested in LOBA_PR_EstadoPropostaGravarTest. Standard Quote fields stand in for a client's
 * optional fields in an empty org: Tax is the «needs approval» field (yes when not zero) and Description both the «what
 * is missing» field and the field filled when accepting or refusing.
 */
@IsTest
private class LOBA_PR_EstadoPropostaTest {
  @TestSetup
  static void makeData() {
    LOBA_PR_EstadoPropostaTestHelp.setup();
  }

  private static Quote draft() {
    return LOBA_PR_EstadoPropostaTestHelp.quote(
      LOBA_PR_EstadoPropostaTestHelp.DEAL,
      'Proposta Estado',
      null
    );
  }

  private static Quote inStatus(String status) {
    return LOBA_PR_EstadoPropostaTestHelp.quote(
      LOBA_PR_EstadoPropostaTestHelp.DEAL,
      'Proposta Estado',
      LOBA_AC_Config.get(status)
    );
  }

  // ─── What a review is ────────────────────────────────────────────────

  @IsTest
  static void shouldWriteNothing_WhenReviewingEachStep() {
    Quote presented = inStatus(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);
    Quote before = LOBA_PR_EstadoPropostaTestHelp.stored(presented.Id);

    for (String step : new List<String>{ 'apresentar', 'aceitar', 'recusar' }) {
      LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.review(
        String.valueOf(presented.Id),
        step
      );
      Assert.isNotNull(response, step);
    }

    Quote after = LOBA_PR_EstadoPropostaTestHelp.stored(presented.Id);
    Assert.areEqual(before.Status, after.Status);
    Assert.areEqual(before.SystemModstamp, after.SystemModstamp);
  }

  @IsTest
  static void shouldPreviewPresenting_WhenTheProposalIsADraft() {
    Quote quote = draft();

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.review(
      String.valueOf(quote.Id),
      'apresentar'
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isNotNull(response.pedido);
    Assert.areEqual(String.valueOf(quote.Id), response.propostaId);
    Assert.areEqual(quote.QuoteNumber, response.propostaNumero);
    Assert.areEqual(
      LOBA_PR_EstadoPropostaTestHelp.DEAL,
      response.oportunidadeNome
    );
    Assert.areEqual(
      LOBA_PR_EstadoPropostaTestHelp.label(quote.Status),
      response.estado
    );
    Assert.areEqual(1, response.registos.size());
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_EstadoProposta_PrevPassa,
          new List<String>{
            LOBA_PR_EstadoPropostaTestHelp.label(quote.Status),
            LOBA_PR_EstadoPropostaTestHelp.label(
              LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_PRESENTED)
            )
          }
        )
      ),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.endsWith(
        System.Label.LOBA_PR_EstadoProposta_PrevOkApresentar
      ),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains(LOBA_PR_EstadoPropostaTestHelp.DEAL),
      response.resumo
    );
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(response.pedido);
    Assert.isTrue(parts.ok());
    Assert.areEqual(LOBA_PR_Pedido.ESTADO, parts.acao);
    Assert.areEqual(quote.Id, parts.registo);
    Assert.areEqual(quote.SystemModstamp, parts.visto);
    Assert.areEqual(
      'apresentar',
      parts.carga.get(LOBA_PR_EstadoProposta.KEY_STEP)
    );
  }

  @IsTest
  static void shouldPreviewTheClientsAnswer_WhenTheProposalWasPresented() {
    Quote quote = inStatus(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);

    LOBA_PR_EstadoProposta.Response accept = LOBA_PR_EstadoPropostaTestHelp.review(
      String.valueOf(quote.Id),
      'aceitar'
    );
    LOBA_PR_EstadoProposta.Response refuse = LOBA_PR_EstadoPropostaTestHelp.review(
      String.valueOf(quote.Id),
      'Recusada'
    );

    Assert.isTrue(accept.sucesso, '' + accept.erro);
    Assert.isTrue(
      accept.resumo.endsWith(System.Label.LOBA_PR_EstadoProposta_PrevOkAceitar),
      accept.resumo
    );
    Assert.isTrue(
      accept.resumo.contains(
        LOBA_PR_EstadoPropostaTestHelp.label(
          LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_ACCEPTED)
        )
      ),
      accept.resumo
    );
    Assert.isTrue(refuse.sucesso, '' + refuse.erro);
    Assert.isTrue(
      refuse.resumo.endsWith(System.Label.LOBA_PR_EstadoProposta_PrevOkRecusar),
      refuse.resumo
    );
  }

  @IsTest
  static void shouldFindTheProposalByItsNumber_WhenTheUserSaysIt() {
    Quote quote = draft();

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.review(
      'nº ' + quote.QuoteNumber,
      'apresentar'
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.areEqual(String.valueOf(quote.Id), response.propostaId);
  }

  @IsTest
  static void shouldUseTheOpenRecord_WhenNoProposalIsSaid() {
    Quote quote = draft();
    LOBA_PR_EstadoProposta.Request request = LOBA_PR_EstadoPropostaTestHelp.request(
      'rever',
      null,
      'apresentar'
    );
    request.registoAberto = String.valueOf(quote.Id);

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.run(
      request
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.areEqual(String.valueOf(quote.Id), response.propostaId);
  }

  // ─── The request itself ──────────────────────────────────────────────

  @IsTest
  static void shouldGiveCandidates_WhenTheWordsFitSeveralDeals() {
    Account client = [SELECT Id FROM Account LIMIT 1];
    for (
      String name : new List<String>{ 'Negocio Cand Um', 'Negocio Cand Dois' }
    ) {
      LOBA_PR_TestData.createQuote(
        LOBA_PR_TestData.createDeal(client.Id, name).Id,
        'Proposta ' + name
      );
    }

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.review(
      'Negocio Cand',
      'apresentar'
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual('', response.pedido);
    Assert.areEqual(LOBA_PR_PropostaLeitura.ERROR_SEVERAL, response.erro);
    Assert.isTrue(
      response.candidatos.contains('Negocio Cand Um'),
      response.candidatos
    );
    Assert.isTrue(
      response.candidatos.contains('Negocio Cand Dois'),
      response.candidatos
    );
  }

  @IsTest
  static void shouldSayTheProposalWasNotFound_WhenNothingFits() {
    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.review(
      'Zzz Nao Existe',
      'apresentar'
    );

    Assert.isFalse(response.sucesso);
    Assert.isNotNull(response.erro);
    Assert.isNull(response.propostaId);
  }

  @IsTest
  static void shouldRefuse_WhenTheModeOrTheStepIsUnknown() {
    Quote quote = draft();

    LOBA_PR_EstadoProposta.Response mode = LOBA_PR_EstadoPropostaTestHelp.run(
      LOBA_PR_EstadoPropostaTestHelp.request(
        'ver',
        String.valueOf(quote.Id),
        'apresentar'
      )
    );
    LOBA_PR_EstadoProposta.Response step = LOBA_PR_EstadoPropostaTestHelp.review(
      String.valueOf(quote.Id),
      'cancelar'
    );

    Assert.areEqual(
      System.Label.LOBA_PR_EstadoProposta_ModoInvalido,
      mode.erro
    );
    Assert.areEqual(
      System.Label.LOBA_PR_EstadoProposta_PassoInvalido,
      step.erro
    );
  }

  @IsTest
  static void shouldRefuse_WhenTheOrgHasNoStatusForTheStep() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_STATUS_PRESENTED, '');
    Quote quote = draft();

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.review(
      String.valueOf(quote.Id),
      'apresentar'
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_EstadoProposta_SemEstadoConfigurado,
        new List<String>{ 'apresentar' }
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldRefuseTheSecondRequest_WhenTwoComeInOneCall() {
    Quote quote = draft();
    LOBA_PR_EstadoProposta.Request one = LOBA_PR_EstadoPropostaTestHelp.request(
      'rever',
      String.valueOf(quote.Id),
      'apresentar'
    );

    List<LOBA_PR_EstadoProposta.Response> responses = LOBA_PR_EstadoProposta.tratar(
      new List<LOBA_PR_EstadoProposta.Request>{ one, one }
    );

    Assert.areEqual(2, responses.size());
    Assert.isTrue(responses[0].sucesso, '' + responses[0].erro);
    Assert.isFalse(responses[1].sucesso);
    Assert.areEqual(System.Label.LOBA_PR_Geral_UmaDeCadaVez, responses[1].erro);
  }
}
