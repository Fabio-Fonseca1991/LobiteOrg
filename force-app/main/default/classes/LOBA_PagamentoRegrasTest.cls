/**
 * Tests for LOBA_PagamentoRegras, on the six conditions of LOBA_Condicao_Pagamento__mdt and the limits of
 * LOBA_Regra_Proposta__mdt.Padrao: instalments with IVA, defaults, when the manager approves, refusals and the
 * rep's words. No DML.
 */
@IsTest
private class LOBA_PagamentoRegrasTest {
  private static final String HEAD_SUFFIX = ' (valores com IVA a 23 %)';

  // ─── Instalments ─────────────────────────────────────────────────────

  @IsTest
  static void shouldSplit40_30_30_WithVat() {
    LOBA_PagamentoRegras.Plano plan = LOBA_PagamentoRegras.plan(
      'P40_30_30',
      30,
      15000,
      'A',
      null
    );

    Assert.areEqual(
      'Condição: 3 prestações 40/30/30 · a 30 dias da data da fatura' +
        HEAD_SUFFIX +
        '\n1.ª 40 % na adjudicação: 7 380,00 €' +
        '\n2.ª 30 % na entrega: 5 535,00 €' +
        '\n3.ª 30 % após a instalação e o arranque: 5 535,00 €',
      plan.texto()
    );
    Assert.isFalse(plan.exigeAprovacao(), 'The rep alone');
    Assert.isFalse(plan.porOmissao, 'Chosen');
  }

  @IsTest
  static void shouldAddUpToTheTotal_WhenPercentagesDoNotDivide() {
    LOBA_PagamentoRegras.Plano fixed = LOBA_PagamentoRegras.plan(
      'P40_30_30',
      30,
      10000.01,
      'A',
      null
    );
    Assert.areEqual(12300.01, sum(fixed), '10 000,01 € with IVA');
    Assert.areEqual(4920.00, fixed.parcelas[0].valor, '40 %');
    Assert.areEqual(3690.01, fixed.parcelas[2].valor, 'The last takes the cent');

    LOBA_PagamentoRegras.Plano monthly = LOBA_PagamentoRegras.plan(
      'Mensal_6',
      30,
      10001,
      'A',
      null
    );
    Assert.areEqual(6, monthly.parcelas.size(), 'Six instalments');
    Assert.areEqual(12301.23, sum(monthly), '10 001 € with IVA');
    Assert.areEqual(2050.21, monthly.parcelas[0].valor, 'A sixth, rounded');
    Assert.areEqual(2050.18, monthly.parcelas[5].valor, 'The last: the rest');
    Assert.isTrue(
      monthly.texto()
        .endsWith(
          '6 mensalidades de 2 050,21 €, a primeira na adjudicação e as outras de 30 em 30 dias (a última de 2 050,18 €)'
        ),
      monthly.texto()
    );
  }

  @IsTest
  static void shouldWriteMonthlyInOneLine_AtProntoPagamento() {
    Assert.areEqual(
      'Condição: Mensal 6x · a pronto pagamento' +
        HEAD_SUFFIX +
        '\n6 mensalidades de 2 050,00 €, a primeira na adjudicação e as outras de 30 em 30 dias',
      LOBA_PagamentoRegras.plan('Mensal_6', 0, 10000, 'A', null).texto()
    );
  }

  @IsTest
  static void shouldShowPercentagesOnly_WhenTheTotalIsZero() {
    Assert.areEqual(
      'Condição: 30/70 · a 30 dias da data da fatura' +
        '\n1.ª 30 % na adjudicação' +
        '\n2.ª 70 % após a instalação e o arranque',
      LOBA_PagamentoRegras.plan('P30_70', 30, 0, 'A', null).texto()
    );
  }

  // ─── Defaults ────────────────────────────────────────────────────────

  @IsTest
  static void shouldDefaultTo100_Under5000() {
    LOBA_PagamentoRegras.Plano plan = LOBA_PagamentoRegras.plan(
      null,
      null,
      4999,
      'B',
      null
    );

    Assert.areEqual('P100', plan.condicao, 'A small quote');
    Assert.isTrue(plan.porOmissao, 'Nobody chose');
    Assert.areEqual(30, plan.prazoDias, 'Thirty days when none is said');
    Assert.isFalse(plan.exigeAprovacao(), 'A default never needs the manager');
    Assert.isTrue(
      plan.texto().startsWith('Condição: 100 % na adjudicação (por omissão) · '),
      plan.texto()
    );
  }

  @IsTest
  static void shouldDefaultTo30_70_From5000() {
    Assert.areEqual(
      'P30_70',
      LOBA_PagamentoRegras.plan(null, null, 5000, 'C', null).condicao
    );
  }

  @IsTest
  static void shouldDefaultTo50_50_WhenTheClientIsInAtencao() {
    LOBA_PagamentoRegras.Plano plan = LOBA_PagamentoRegras.plan(
      '',
      null,
      12050,
      'A',
      atencao()
    );

    Assert.areEqual('P50_50', plan.condicao, 'At most 50/50 alone');
    Assert.isFalse(plan.exigeAprovacao(), 'A default never needs the manager');
    Assert.isTrue(
      plan.texto()
        .startsWith(
          'Condição: 50/50 (por omissão, porque o cliente está em Atenção: 3 200 € vencidos há 75 dias) · '
        ),
      plan.texto()
    );
  }

  @IsTest
  static void shouldDefaultTo100_WhenBloqueadoOrOverTheAvailableCredit() {
    LOBA_PagamentoRegras.Plano blocked = LOBA_PagamentoRegras.plan(
      null,
      null,
      8000,
      'A',
      bloqueado()
    );
    Assert.areEqual('P100', blocked.condicao, 'Bloqueado');
    Assert.isTrue(
      blocked.texto()
        .contains('porque o cliente tem o crédito Bloqueado: 9 800 € vencidos há 120 dias'),
      blocked.texto()
    );

    LOBA_PagamentoRegras.Plano over = LOBA_PagamentoRegras.plan(
      null,
      null,
      12050,
      'A',
      credit(10000, 3200, 0, 0)
    );
    Assert.areEqual('P100', over.condicao, 'Over the available credit');
    Assert.isTrue(
      over.texto()
        .contains(
          'porque a proposta de 12 050 € passa o crédito disponível de 6 800 €'
        ),
      over.texto()
    );
  }

  // ─── When the manager approves ───────────────────────────────────────

  @IsTest
  static void shouldNeedTheManager_For12x() {
    LOBA_PagamentoRegras.Plano plan = LOBA_PagamentoRegras.plan(
      'Mensal_12',
      30,
      20000,
      'A',
      null
    );

    Assert.areEqual(
      new List<String>{ 'Mensal 12x exige aprovação' },
      plan.motivosAprovacao
    );
    Assert.isTrue(
      plan.texto()
        .endsWith(
          '\nPrecisa de aprovação do gestor: Mensal 12x exige aprovação.'
        ),
      plan.texto()
    );
  }

  @IsTest
  static void shouldNeedTheManager_For60Days() {
    Assert.areEqual(
      new List<String>{ 'pagamento a 60 dias' },
      LOBA_PagamentoRegras.plan('P30_70', 60, 20000, 'A', null)
        .motivosAprovacao
    );
  }

  @IsTest
  static void shouldNeedTheManager_WhenTheCreditDoesNotAllowTheCondition() {
    Assert.areEqual(
      new List<String>{
        'cliente em Atenção (3 200 € vencidos há 75 dias): sozinho, só 50/50 ou 100 % na adjudicação'
      },
      LOBA_PagamentoRegras.plan('P30_70', 30, 12050, 'A', atencao())
        .motivosAprovacao
    );
    Assert.isFalse(
      LOBA_PagamentoRegras.plan('P50_50', 30, 12050, 'A', atencao())
        .exigeAprovacao(),
      '50/50 is fine in Atenção'
    );
    Assert.areEqual(
      new List<String>{
        'cliente com crédito Bloqueado (9 800 € vencidos há 120 dias): sozinho, só 100 % na adjudicação'
      },
      LOBA_PagamentoRegras.plan('P50_50', 30, 8000, 'A', bloqueado())
        .motivosAprovacao
    );
    Assert.areEqual(
      new List<String>{
        'proposta de 12 050 € acima do crédito disponível de 6 800 €: sozinho, só 100 % na adjudicação'
      },
      LOBA_PagamentoRegras.plan(
          'P30_70',
          30,
          12050,
          'A',
          credit(10000, 3200, 0, 0)
        )
        .motivosAprovacao
    );
  }

  // ─── Refusals ────────────────────────────────────────────────────────

  @IsTest
  static void shouldRefuseMonthly_ForPotencialC_AndUnder10000() {
    Assert.areEqual(
      'Mensal 6x só para clientes de Potencial A ou B.',
      LOBA_PagamentoRegras.plan('Mensal_6', 30, 20000, 'C', null).erro
    );
    Assert.areEqual(
      'Mensal 6x só a partir de 10 000 €.',
      LOBA_PagamentoRegras.plan('Mensal_6', 30, 9999, 'A', null).erro
    );
    Assert.areEqual(
      'Não conheço a condição "Outra".',
      LOBA_PagamentoRegras.plan('Outra', 30, 9999, 'A', null).erro
    );
  }

  @IsTest
  static void shouldListOnlyWhatTheClientMayHave() {
    Assert.areEqual(
      new List<String>{
        '30/70',
        '50/50',
        '100 % na adjudicação',
        '3 prestações 40/30/30'
      },
      LOBA_PagamentoRegras.possiveis(20000, 'C', null),
      'No monthly for Potencial C'
    );
    Assert.areEqual(
      6,
      LOBA_PagamentoRegras.possiveis(20000, 'A', null).size(),
      'All six for Potencial A from 10 000 €'
    );
  }

  // ─── The rep's words ─────────────────────────────────────────────────

  @IsTest
  static void shouldReadTheRepsWords() {
    Assert.areEqual(
      'P40_30_30',
      LOBA_PagamentoRegras.ler('o cliente quer pagar em 3 prestações')
    );
    Assert.areEqual('P100', LOBA_PagamentoRegras.ler('a pronto'));
    Assert.areEqual('Mensal_12', LOBA_PagamentoRegras.ler('em 12 meses'));
    Assert.areEqual('P50_50', LOBA_PagamentoRegras.ler('50/50'));
    Assert.areEqual('Mensal_6', LOBA_PagamentoRegras.ler('Mensal_6'));
    Assert.areEqual('P30_70', LOBA_PagamentoRegras.ler('30/70, como sempre.'));
    Assert.areEqual(
      'P100',
      LOBA_PagamentoRegras.ler('100% na adjudicação'),
      'The percent sign with no space before it'
    );
    Assert.isNull(LOBA_PagamentoRegras.ler('a prazo'), 'Not a condition');
  }

  @IsTest
  static void shouldAskWhich_WhenTheWordsFitTwoOrNone() {
    Assert.isNull(LOBA_PagamentoRegras.ler('quer pagar em prestações'));
    Assert.isNull(LOBA_PagamentoRegras.ler(''));
    try {
      LOBA_PagamentoRegras.ler('6x ou 12x');
      Assert.fail('Two conditions fit');
    } catch (LOBA_PagamentoRegras.AmbiguaException e) {
      Assert.areEqual('Mensal 6x ou Mensal 12x', e.getMessage());
    }
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static Decimal sum(LOBA_PagamentoRegras.Plano plan) {
    Decimal total = 0;
    for (LOBA_PagamentoRegras.Parcela part : plan.parcelas) {
      total += part.valor;
    }
    return total;
  }

  private static LOBA_ContaCorrente.Estado atencao() {
    return credit(20000, 3200, 3200, 75);
  }

  private static LOBA_ContaCorrente.Estado bloqueado() {
    return credit(25000, 9800, 9800, 120);
  }

  private static LOBA_ContaCorrente.Estado credit(
    Decimal creditLimit,
    Decimal open,
    Decimal overdue,
    Integer daysOverdue
  ) {
    return LOBA_ContaCorrente.of(
      new Account(
        Name = 'Cliente',
        LOBA_Limite_Credito__c = creditLimit,
        LOBA_Saldo_Aberto__c = open,
        LOBA_Valor_Vencido__c = overdue,
        LOBA_Dias_Atraso_Max__c = daysOverdue,
        LOBA_Saldo_Atualizado_Em__c = Datetime.now()
      ),
      LOBA_RegrasProposta.get()
    );
  }
}
