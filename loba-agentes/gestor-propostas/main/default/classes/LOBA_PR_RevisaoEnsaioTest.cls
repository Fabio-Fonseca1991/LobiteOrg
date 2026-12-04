/**
 * Tests for the rehearsal in the reviews of LOBA_PR_EstadoProposta and LOBA_PR_AtualizarNegocio: with the switch
 * LOBA_AC_Config.REHEARSAL on, a review tries the save inside a savepoint and rolls it back, so a change the org would
 * refuse ends the review with the org's message and no token; a change the org takes is reviewed as before, and
 * nothing is written either way. The refusals are forced with standard fields only (an Email that is not one, a
 * Probability above 100).
 */
@IsTest
private class LOBA_PR_RevisaoEnsaioTest {
  @TestSetup
  static void makeData() {
    LOBA_PR_EstadoPropostaTestHelp.setup();
    LOBA_PR_AtualizarNegocioTestHelp.setup();
  }

  private static Quote presented() {
    return LOBA_PR_EstadoPropostaTestHelp.quote(
      LOBA_PR_EstadoPropostaTestHelp.DEAL,
      'Proposta Ensaio',
      LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_PRESENTED)
    );
  }

  private static LOBA_PR_EstadoProposta.Response accept(
    Quote proposal,
    String fields
  ) {
    LOBA_PR_EstadoProposta.Request request = LOBA_PR_EstadoPropostaTestHelp.request(
      'rever',
      String.valueOf(proposal.Id),
      'aceitar'
    );
    request.campos = fields;
    return LOBA_PR_EstadoPropostaTestHelp.run(request);
  }

  // ─── The proposal's status ───────────────────────────────────────────

  @IsTest
  static void shouldEndTheStatusReviewWithTheOrgsMessage_WhenTheRehearsalIsRefused() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.REHEARSAL, 'sim');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_FIELDS_AFTER_PRESENTING,
      'Email'
    );
    Quote proposal = presented();
    Quote before = LOBA_PR_EstadoPropostaTestHelp.stored(proposal.Id);

    LOBA_PR_EstadoProposta.Response response = accept(
      proposal,
      'Email: isto-nao-e-um-email'
    );

    Assert.isFalse(response.sucesso);
    String start = String.format(
        System.Label.LOBA_PR_EstadoProposta_EnsaioRecusado,
        new List<String>{
          before.QuoteNumber,
          LOBA_AC_PicklistLabels.labelOf(
            Quote.Status,
            LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_ACCEPTED)
          ),
          ''
        }
      )
      .trim();
    Assert.isTrue(response.erro.startsWith(start), response.erro);
    Assert.isTrue(response.erro.length() > start.length(), response.erro);
    Assert.areEqual('', response.pedido);
    Quote after = LOBA_PR_EstadoPropostaTestHelp.stored(proposal.Id);
    Assert.areEqual(before.Status, after.Status);
    Assert.areEqual(before.SystemModstamp, after.SystemModstamp);
  }

  @IsTest
  static void shouldReviewTheStatusAndWriteNothing_WhenTheRehearsalIsOnAndTheOrgTakesIt() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.REHEARSAL, 'sim');
    Quote proposal = presented();
    Quote before = LOBA_PR_EstadoPropostaTestHelp.stored(proposal.Id);

    LOBA_PR_EstadoProposta.Response response = accept(proposal, null);

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(String.isNotBlank(response.pedido));
    Quote after = LOBA_PR_EstadoPropostaTestHelp.stored(proposal.Id);
    Assert.areEqual(before.Status, after.Status);
    Assert.areEqual(before.SystemModstamp, after.SystemModstamp);
  }

  @IsTest
  static void shouldGiveTheStatusTokenAnyway_WhenTheRehearsalIsOff() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.REHEARSAL, 'não');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_FIELDS_AFTER_PRESENTING,
      'Email'
    );

    LOBA_PR_EstadoProposta.Response response = accept(
      presented(),
      'Email: isto-nao-e-um-email'
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(String.isNotBlank(response.pedido));
  }

  // ─── The deal ────────────────────────────────────────────────────────

  @IsTest
  static void shouldEndTheDealReviewWithTheOrgsMessage_WhenTheRehearsalIsRefused() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.REHEARSAL, 'sim');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.DEAL_WRITE_FIELDS,
      'Probability'
    );
    Opportunity before = LOBA_PR_AtualizarNegocioTestHelp.deal(
      LOBA_PR_AtualizarNegocioTestHelp.DEAL
    );

    LOBA_PR_AtualizarNegocio.Response response = LOBA_PR_AtualizarNegocioTestHelp.review(
      LOBA_PR_AtualizarNegocioTestHelp.DEAL,
      null,
      'Probability: 150 %'
    );

    Assert.isFalse(response.sucesso);
    String start = String.format(
        System.Label.LOBA_PR_AtualizarNegocio_EnsaioRecusado,
        new List<String>{ before.Name, '' }
      )
      .trim();
    Assert.isTrue(response.erro.startsWith(start), response.erro);
    Assert.isTrue(response.erro.length() > start.length(), response.erro);
    Assert.areEqual('', response.pedido);
    Opportunity after = LOBA_PR_AtualizarNegocioTestHelp.deal(
      LOBA_PR_AtualizarNegocioTestHelp.DEAL
    );
    Assert.areEqual(before.SystemModstamp, after.SystemModstamp);
  }

  @IsTest
  static void shouldReviewTheDealAndWriteNothing_WhenTheRehearsalIsOnAndTheOrgTakesIt() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.REHEARSAL, 'sim');
    Opportunity before = LOBA_PR_AtualizarNegocioTestHelp.deal(
      LOBA_PR_AtualizarNegocioTestHelp.DEAL
    );
    LOBA_PR_AtualizarNegocioRegras.Etapa next = LOBA_PR_AtualizarNegocioTestHelp.openStageOtherThan(
      before.StageName
    );

    LOBA_PR_AtualizarNegocio.Response response = LOBA_PR_AtualizarNegocioTestHelp.review(
      LOBA_PR_AtualizarNegocioTestHelp.DEAL,
      next.rotulo,
      null
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(String.isNotBlank(response.pedido));
    Opportunity after = LOBA_PR_AtualizarNegocioTestHelp.deal(
      LOBA_PR_AtualizarNegocioTestHelp.DEAL
    );
    Assert.areEqual(before.StageName, after.StageName);
    Assert.areEqual(before.SystemModstamp, after.SystemModstamp);
  }
}
