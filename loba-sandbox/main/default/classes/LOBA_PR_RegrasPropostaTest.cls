/**
 * Tests for LOBA_PR_RegrasProposta: the Quotation Manager's limits come from LOBA_Regra_Proposta__mdt.Padrao.
 * Clone of LOBA_RegrasPropostaTest (Quotation Manager v28), 2026-11-18.
 */
@IsTest
private class LOBA_PR_RegrasPropostaTest {
  @IsTest
  static void shouldReadTheDesignLimits_FromPadrao() {
    LOBA_PR_RegrasProposta.Limites limits = LOBA_PR_RegrasProposta.get();

    Assert.areEqual(40000, limits.limiteAprovacao, 'Approval above 40 000 €');
    Assert.areEqual(
      5,
      limits.descontoSemAprovacao,
      'Rep gives up to 5 % alone'
    );
    Assert.areEqual(10, limits.descontoNovoClienteMax, 'New client up to 10 %');
    Assert.areEqual(
      10000,
      limits.minimoPrimeiraCompra,
      'First purchase above 10 000 €'
    );
    Assert.areEqual(3, limits.anosFidelizacao, 'Loyalty after 3 years');
    Assert.areEqual(24, limits.mesesAtividade, 'A won deal in 24 months');
    Assert.areEqual(5, limits.descontoFidelizacao, 'Loyalty 5 %');
    Assert.areEqual(2, limits.anosContratoMin, 'Contracts of 2 years or more');
    Assert.areEqual(5, limits.descontoContrato, 'Contract 5 %');
    Assert.areEqual(30, limits.validadeDias, 'Valid 30 days');
    Assert.areEqual(90, limits.avisoKwPct, 'Power warning at 90 %');
  }
}
