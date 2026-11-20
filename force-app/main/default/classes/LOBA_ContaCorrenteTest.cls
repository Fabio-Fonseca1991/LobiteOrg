/**
 * Tests for LOBA_ContaCorrente: the client's credit state from the balance the «ERP» copies to the account (the
 * legal entity: the Conta-mãe when there is one), and the line the agents read. Accounts in memory, no DML.
 */
@IsTest
private class LOBA_ContaCorrenteTest {
  private static final Id PARENT_ID = '001000000000001AAA';

  @IsTest
  static void shouldBeAtencao_WithAnOverdueAmount() {
    LOBA_ContaCorrente.Estado state = stateOf(
      account('A Brasileira', 20000, 3200, 3200, 75)
    );

    Assert.areEqual(LOBA_ContaCorrente.ATENCAO, state.nivel, 'Overdue');
    Assert.areEqual(16800, state.disponivel, 'Limit minus the open balance');
    Assert.areEqual('A Brasileira', state.entidade, 'Its own balance');
    Assert.areEqual(
      'CONTA CORRENTE A Brasileira: 3 200 € vencidos há 75 dias (Atenção) · saldo 3 200 € · crédito disponível 16 800 € de 20 000 €',
      LOBA_ContaCorrente.linha(state)
    );
  }

  @IsTest
  static void shouldBeBloqueado_Above90DaysOrOverTheLimit() {
    Assert.areEqual(
      LOBA_ContaCorrente.BLOQUEADO,
      stateOf(account('Atrasado', 25000, 9800, 9800, 120)).nivel,
      'More than 90 days overdue'
    );
    LOBA_ContaCorrente.Estado over = stateOf(
      account('Acima do limite', 10000, 12500, 0, 0)
    );
    Assert.areEqual(
      LOBA_ContaCorrente.BLOQUEADO,
      over.nivel,
      'Open balance over the limit'
    );
    Assert.isTrue(
      LOBA_ContaCorrente.linha(over)
        .contains('limite de 10 000 € ultrapassado em 2 500 €'),
      LOBA_ContaCorrente.linha(over)
    );
  }

  @IsTest
  static void shouldBeOk_WithNothingOverdue() {
    LOBA_ContaCorrente.Estado state = stateOf(
      account('Em dia', 150000, 15300, 0, 0)
    );

    Assert.areEqual(LOBA_ContaCorrente.OK, state.nivel, 'Nothing overdue');
    Assert.areEqual(
      'CONTA CORRENTE Em dia: sem valores vencidos (OK) · saldo 15 300 € · crédito disponível 134 700 € de 150 000 €',
      LOBA_ContaCorrente.linha(state)
    );
  }

  @IsTest
  static void shouldReadTheParent_WhenTheEstablishmentHasOne() {
    Account child = account('Estabelecimento', 1000, 5000, 5000, 200);
    child.ParentId = PARENT_ID;
    child.Parent = account('Grupo', 150000, 15300, 0, 0);

    LOBA_ContaCorrente.Estado state = stateOf(child);

    Assert.areEqual(LOBA_ContaCorrente.OK, state.nivel, 'The group is fine');
    Assert.areEqual('Grupo', state.entidade, 'The legal entity');
    Assert.areEqual(134700, state.disponivel, 'The group credit');
  }

  @IsTest
  static void shouldSayNoData_WhenNeverSynced() {
    LOBA_ContaCorrente.Estado state = stateOf(new Account(Name = 'Novo'));

    Assert.isNull(state.nivel, 'No data is not OK');
    Assert.isTrue(state.permite(LOBA_ContaCorrente.OK), 'Rules as for OK');
    Assert.areEqual(
      'CONTA CORRENTE sem dados de conta corrente',
      LOBA_ContaCorrente.linha(state)
    );
    Assert.areEqual('', state.vencidoTexto(), 'Nothing to say');
  }

  @IsTest
  static void shouldAllowAConditionOnlyUpToItsCreditState() {
    LOBA_ContaCorrente.Estado atencao = stateOf(
      account('A Brasileira', 20000, 3200, 3200, 75)
    );

    Assert.isFalse(atencao.permite(LOBA_ContaCorrente.OK), '30/70 not alone');
    Assert.isTrue(atencao.permite(LOBA_ContaCorrente.ATENCAO), '50/50 alone');
    Assert.isTrue(atencao.permite(LOBA_ContaCorrente.BLOQUEADO), '100 % alone');
    Assert.areEqual('3 200 € vencidos há 75 dias', atencao.vencidoTexto());
  }

  private static LOBA_ContaCorrente.Estado stateOf(Account record) {
    return LOBA_ContaCorrente.of(record, LOBA_RegrasProposta.get());
  }

  private static Account account(
    String name,
    Decimal creditLimit,
    Decimal open,
    Decimal overdue,
    Integer daysOverdue
  ) {
    return new Account(
      Name = name,
      LOBA_Limite_Credito__c = creditLimit,
      LOBA_Saldo_Aberto__c = open,
      LOBA_Valor_Vencido__c = overdue,
      LOBA_Dias_Atraso_Max__c = daysOverdue,
      LOBA_Saldo_Atualizado_Em__c = Datetime.now()
    );
  }
}
