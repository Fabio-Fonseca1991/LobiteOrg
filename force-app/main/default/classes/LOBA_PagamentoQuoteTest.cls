/**
 * Tests for LOBA_PagamentoQuote through the Quote and QuoteLineItem triggers: the plan and the approval checkbox a
 * quote writes for itself, following its total, its condition and the client's credit; a change after approval or
 * presentation sends it back to Draft; answered quotes are left alone. On the rural hotel project (40 rooms:
 * Potencial B; no balance data).
 */
@IsTest
private class LOBA_PagamentoQuoteTest {
  @TestSetup
  static void setup() {
    LOBA_TestDataPropostas.createRuralProject(
      LOBA_TestDataPropostas.createCatalogue()
    );
  }

  @IsTest
  static void shouldWriteTheDefaultPlan_WhenAQuoteGetsItsLines() {
    Quote q = read(newQuote(1));

    Assert.isTrue(q.TotalPrice >= 5000, 'An oven costs more than 5 000 €');
    Assert.isNull(q.LOBA_Condicao_Pagamento__c, 'Nobody chose');
    Assert.isTrue(
      q.LOBA_Plano_Pagamento__c.startsWith('Condição: 30/70 (por omissão) · '),
      q.LOBA_Plano_Pagamento__c
    );
    Assert.isTrue(
      q.LOBA_Plano_Pagamento__c.contains(
        '1.ª 30 % na adjudicação: ' + thirtyPercentWithVat(q.TotalPrice)
      ),
      q.LOBA_Plano_Pagamento__c
    );
    Assert.isFalse(q.LOBA_Pagamento_Exige_Aprovacao__c, 'A default: the rep');
  }

  @IsTest
  static void shouldFollowTheTotal_WhenALineChanges() {
    Id quoteId = newQuote(1);
    Decimal before = read(quoteId).TotalPrice;

    QuoteLineItem line = [
      SELECT Id
      FROM QuoteLineItem
      WHERE QuoteId = :quoteId
    ];
    line.Quantity = 2;
    update line;

    Quote q = read(quoteId);
    Assert.areEqual(before * 2, q.TotalPrice, 'Two ovens');
    Assert.isTrue(
      q.LOBA_Plano_Pagamento__c.contains(
        '1.ª 30 % na adjudicação: ' + thirtyPercentWithVat(q.TotalPrice)
      ),
      q.LOBA_Plano_Pagamento__c
    );
  }

  @IsTest
  static void shouldFlagApproval_For12x() {
    rooms(120);
    Id quoteId = newQuote(2);
    Assert.isTrue(read(quoteId).TotalPrice >= 10000, 'Two ovens: 10 000 €+');

    update new Quote(Id = quoteId, LOBA_Condicao_Pagamento__c = 'Mensal_12');

    Quote q = read(quoteId);
    Assert.isTrue(q.LOBA_Pagamento_Exige_Aprovacao__c, 'Mensal 12x: manager');
    Assert.isTrue(q.LOBA_Precisa_Aprovacao__c, 'The approval formula sees it');
    Assert.isTrue(
      q.LOBA_Plano_Pagamento__c.endsWith(
        'Precisa de aprovação do gestor: Mensal 12x exige aprovação.'
      ),
      q.LOBA_Plano_Pagamento__c
    );
  }

  @IsTest
  static void shouldStayInDraft_WhenTheValidatedQuoteNeedsTheManagerForItsPayment() {
    Id quoteId = newQuote(1);

    update new Quote(Id = quoteId, LOBA_Prazo_Pagamento_Dias__c = 60);
    update new Quote(Id = quoteId, LOBA_Validada__c = true);

    Quote q = read(quoteId);
    Assert.isTrue(q.LOBA_Pagamento_Exige_Aprovacao__c, 'Sixty days: manager');
    Assert.areEqual('Draft', q.Status, 'Not Approved by the validation alone');
  }

  @IsTest
  static void shouldRefuseMonthly_ForPotencialC() {
    rooms(10);
    Id quoteId = newQuote(2);

    try {
      update new Quote(Id = quoteId, LOBA_Condicao_Pagamento__c = 'Mensal_6');
      Assert.fail('Monthly is for Potencial A or B');
    } catch (DmlException e) {
      Assert.areEqual(
        'Mensal 6x só para clientes de Potencial A ou B.',
        e.getDmlMessage(0)
      );
    }
  }

  @IsTest
  static void shouldUseTheClientsCredit_ForTheDefault() {
    update new Account(
      Id = hotel().Id,
      LOBA_Limite_Credito__c = 100000,
      LOBA_Saldo_Aberto__c = 3200,
      LOBA_Valor_Vencido__c = 3200,
      LOBA_Dias_Atraso_Max__c = 75,
      LOBA_Saldo_Atualizado_Em__c = Datetime.now()
    );

    Quote q = read(newQuote(1));

    Assert.isTrue(
      q.LOBA_Plano_Pagamento__c.startsWith(
        'Condição: 50/50 (por omissão, porque o cliente está em Atenção: 3 200 € vencidos há 75 dias) · '
      ),
      q.LOBA_Plano_Pagamento__c
    );
  }

  @IsTest
  static void shouldSendAPresentedQuoteBackToDraft_WhenTheConditionChanges() {
    Id quoteId = newQuote(1);
    update new Quote(Id = quoteId, LOBA_Validada__c = true);
    update new Quote(Id = quoteId, Status = 'Presented');
    Assert.areEqual('Presented', read(quoteId).Status, 'Presented first');

    update new Quote(Id = quoteId, LOBA_Condicao_Pagamento__c = 'P50_50');

    Quote q = read(quoteId);
    Assert.areEqual('Draft', q.Status, 'What was presented changed');
    Assert.isFalse(q.LOBA_Validada__c, 'To validate again');
    Assert.isTrue(
      q.LOBA_Plano_Pagamento__c.startsWith('Condição: 50/50 · '),
      q.LOBA_Plano_Pagamento__c
    );
  }

  @IsTest
  static void shouldLeaveFrozenAndWaitingQuotesAlone() {
    Id quoteId = newQuote(1);
    update new Quote(Id = quoteId, LOBA_Validada__c = true);
    update new Quote(Id = quoteId, Status = 'Presented');
    update new Quote(Id = quoteId, Status = 'Accepted');
    String accepted = read(quoteId).LOBA_Plano_Pagamento__c;
    // The client's credit gets worse after the answer: the accepted plan stays what the client accepted.
    update new Account(
      Id = hotel().Id,
      LOBA_Limite_Credito__c = 1000,
      LOBA_Saldo_Aberto__c = 9800,
      LOBA_Valor_Vencido__c = 9800,
      LOBA_Dias_Atraso_Max__c = 120,
      LOBA_Saldo_Atualizado_Em__c = Datetime.now()
    );

    LOBA_PagamentoQuote.refresh(new Set<Id>{ quoteId });

    Assert.areEqual(accepted, read(quoteId).LOBA_Plano_Pagamento__c);
    Assert.isTrue(LOBA_PagamentoQuote.isFixed('Accepted'), 'Answered');
    Assert.isTrue(LOBA_PagamentoQuote.isFixed('Denied'), 'Answered');
    Assert.isTrue(LOBA_PagamentoQuote.isFixed('In Review'), 'With the manager');
    Assert.isFalse(LOBA_PagamentoQuote.isFixed('Draft'), 'Still being made');
  }

  // ─── Final review (2026-11-20) ───────────────────────────────────────

  @IsTest
  static void shouldKeepTheApprovedPlan_WhenTheCreditGetsWorseLater() {
    Id quoteId = newQuote(1);
    update new Quote(Id = quoteId, LOBA_Validada__c = true);
    Quote approved = read(quoteId);
    Assert.areEqual('Approved', approved.Status, 'Under the limits');
    Assert.areEqual('P30_70', approved.LOBA_Condicao_Aplicada__c, 'The default it was checked with');
    update new Account(
      Id = hotel().Id,
      LOBA_Limite_Credito__c = 1000,
      LOBA_Saldo_Aberto__c = 9800,
      LOBA_Valor_Vencido__c = 9800,
      LOBA_Dias_Atraso_Max__c = 120,
      LOBA_Saldo_Atualizado_Em__c = Datetime.now()
    );

    Quote stored = (Quote) Database.query(
      'SELECT ' +
        String.join(LOBA_PagamentoQuote.FIELDS, ', ') +
        ' FROM Quote WHERE Id = :quoteId'
    );
    LOBA_PropostaPdfController pdf = new LOBA_PropostaPdfController(quoteId);

    Assert.areEqual(
      'P30_70',
      LOBA_PagamentoQuote.of(stored).condicao,
      'What was approved, not what today\'s credit would give'
    );
    Assert.areEqual('30/70', pdf.condicaoPagamento, 'The PDF prints the same');
    Assert.areEqual(2, pdf.plano.size(), 'Two instalments, as approved');
  }

  @IsTest
  static void shouldRefuseTheValidation_WhileTheConditionNoLongerFits() {
    rooms(120);
    Id quoteId = newQuote(1);
    update new Quote(Id = quoteId, LOBA_Condicao_Pagamento__c = 'Mensal_6');
    // The total falls under the minimum of the monthly conditions.
    QuoteLineItem line = [SELECT Id FROM QuoteLineItem WHERE QuoteId = :quoteId];
    line.UnitPrice = 5000;
    update line;
    String refused = 'Mensal 6x só a partir de 10 000 €. Escolhe outra condição de pagamento.';

    Quote q = read(quoteId);
    Assert.areEqual(refused, q.LOBA_Plano_Pagamento__c, 'Said on the quote');
    Assert.isNull(q.LOBA_Condicao_Aplicada__c, 'No condition applies');
    try {
      update new Quote(Id = quoteId, LOBA_Validada__c = true);
      Assert.fail('The manager cannot approve what the rules refuse');
    } catch (DmlException e) {
      Assert.areEqual(refused, e.getDmlMessage(0));
    }
  }

  @IsTest
  static void shouldReadTheContaMaesBalance_ThroughTheTrigger() {
    Account payer = LOBA_TestDataFactory.newEntity('Grupo Pagador');
    payer.LOBA_Limite_Credito__c = 100000;
    payer.LOBA_Saldo_Aberto__c = 3200;
    payer.LOBA_Valor_Vencido__c = 3200;
    payer.LOBA_Dias_Atraso_Max__c = 75;
    payer.LOBA_Saldo_Atualizado_Em__c = Datetime.now();
    insert payer;
    // The establishment's own balance says Bloqueado: it is ignored, the group pays.
    update new Account(
      Id = hotel().Id,
      ParentId = payer.Id,
      LOBA_Limite_Credito__c = 1000,
      LOBA_Saldo_Aberto__c = 9800,
      LOBA_Valor_Vencido__c = 9800,
      LOBA_Dias_Atraso_Max__c = 120,
      LOBA_Saldo_Atualizado_Em__c = Datetime.now()
    );

    Quote q = read(newQuote(1));

    Assert.isTrue(
      q.LOBA_Plano_Pagamento__c.startsWith(
        'Condição: 50/50 (por omissão, porque o cliente está em Atenção: 3 200 € vencidos há 75 dias) · '
      ),
      q.LOBA_Plano_Pagamento__c
    );
  }

  @IsTest
  static void shouldLeaveADeniedQuoteAlone_ThroughRealUpdates() {
    Id quoteId = newQuote(1);
    update new Quote(Id = quoteId, LOBA_Validada__c = true);
    update new Quote(Id = quoteId, Status = 'Presented');
    update new Quote(
      Id = quoteId,
      Status = 'Denied',
      LOBA_Motivo_Recusa__c = 'Projeto adiado',
      LOBA_Palavras_Cliente__c = 'Fica para o ano'
    );
    String denied = read(quoteId).LOBA_Plano_Pagamento__c;
    update new Account(
      Id = hotel().Id,
      LOBA_Limite_Credito__c = 1000,
      LOBA_Saldo_Aberto__c = 9800,
      LOBA_Valor_Vencido__c = 9800,
      LOBA_Dias_Atraso_Max__c = 120,
      LOBA_Saldo_Atualizado_Em__c = Datetime.now()
    );

    update new Quote(Id = quoteId);
    LOBA_PagamentoQuote.refresh(new Set<Id>{ quoteId });

    Assert.areEqual(denied, read(quoteId).LOBA_Plano_Pagamento__c);
  }

  @IsTest
  static void shouldGiveThePlanOfAStoredQuote() {
    Id quoteId = newQuote(1);
    update new Quote(Id = quoteId, LOBA_Condicao_Pagamento__c = 'P40_30_30');
    Quote stored = (Quote) Database.query(
      'SELECT ' +
        String.join(LOBA_PagamentoQuote.FIELDS, ', ') +
        ' FROM Quote WHERE Id = :quoteId'
    );

    LOBA_PagamentoRegras.Plano plan = LOBA_PagamentoQuote.of(stored);

    Assert.areEqual('P40_30_30', plan.condicao, 'The chosen condition');
    Assert.areEqual(3, plan.parcelas.size(), 'Three instalments');
    Assert.areEqual(
      read(quoteId).LOBA_Plano_Pagamento__c,
      plan.texto(),
      'The same plan the quote stores'
    );
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static String thirtyPercentWithVat(Decimal total) {
    Decimal withVat = (total * 1.23).setScale(2, System.RoundingMode.HALF_UP);
    return LOBA_PropostaPdfController.euros(
      (withVat * 0.3).setScale(2, System.RoundingMode.HALF_UP)
    );
  }

  private static Account hotel() {
    return [
      SELECT Id
      FROM Account
      WHERE Name = :LOBA_TestDataPropostas.ACCOUNT_RURAL
    ];
  }

  /** 120 rooms: Potencial A; 40: B; 10: C. */
  private static void rooms(Integer count) {
    update new Account(Id = hotel().Id, LOBA_Num_Quartos__c = count);
  }

  private static Id newQuote(Integer ovens) {
    Opportunity deal = [
      SELECT Id
      FROM Opportunity
      WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
    ];
    Quote q = new Quote(
      Name = 'Teste pagamento',
      OpportunityId = deal.Id,
      Pricebook2Id = Test.getStandardPricebookId(),
      Status = 'Draft'
    );
    insert q;
    PricebookEntry oven = [
      SELECT Id, Product2Id, UnitPrice
      FROM PricebookEntry
      WHERE Product2.ProductCode = 'LOBA-CF-02'
    ];
    insert new QuoteLineItem(
      QuoteId = q.Id,
      PricebookEntryId = oven.Id,
      Product2Id = oven.Product2Id,
      Quantity = ovens,
      UnitPrice = oven.UnitPrice
    );
    return q.Id;
  }

  private static Quote read(Id quoteId) {
    return [
      SELECT
        Status,
        TotalPrice,
        LOBA_Validada__c,
        LOBA_Condicao_Pagamento__c,
        LOBA_Condicao_Aplicada__c,
        LOBA_Prazo_Pagamento_Dias__c,
        LOBA_Plano_Pagamento__c,
        LOBA_Pagamento_Exige_Aprovacao__c,
        LOBA_Precisa_Aprovacao__c
      FROM Quote
      WHERE Id = :quoteId
    ];
  }
}
