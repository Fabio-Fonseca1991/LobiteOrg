/**
 * Tests for LOBA_RegrasProposta: the Quotation Manager's limits come from LOBA_Regra_Proposta__mdt.Padrao.
 */
@IsTest
private class LOBA_RegrasPropostaTest {
  @IsTest
  static void shouldReadTheDesignLimits_FromPadrao() {
    LOBA_RegrasProposta.Limites limits = LOBA_RegrasProposta.get();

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

  @IsTest
  static void shouldReadThePaymentAndCreditLimits() {
    LOBA_RegrasProposta.Limites limits = LOBA_RegrasProposta.get();

    Assert.areEqual('P30_70', limits.pagamentoPadrao, 'Standard: 30/70');
    Assert.areEqual('P100', limits.pagamentoPequeno, 'Small quotes: 100 %');
    Assert.areEqual(
      5000,
      limits.pagamentoLimitePequeno,
      'Small is under 5 000 €'
    );
    Assert.areEqual(60, limits.prazoDiasAprovacao, 'Manager from 60 days');
    Assert.areEqual(30, limits.creditoDiasAtencao, 'Atenção above 30 days');
    Assert.areEqual(90, limits.creditoDiasBloqueio, 'Bloqueado above 90 days');
  }
}
