/**
 * Tests for the agent action "LOBA Definir pagamento": the preview reads the rep's words and writes nothing, the
 * save takes exactly what the preview returned, the rules' refusals and questions come back in pt-PT, and answered
 * quotes are refused. On the rural hotel project (40 rooms: Potencial B; no balance data); an oven is 17 800 €.
 */
@IsTest
private class LOBA_DefinirPagamentoTest {
  @TestSetup
  static void setup() {
    LOBA_TestDataPropostas.createRuralProject(
      LOBA_TestDataPropostas.createCatalogue()
    );
  }

  @IsTest
  static void shouldPreviewThreeInstalments_AndWriteNothing() {
    Quote q = newQuote(1);

    LOBA_DefinirPagamento.Response preview = run(
      q.QuoteNumber,
      'o cliente quer pagar em 3 prestações',
      '',
      'rever',
      ''
    );

    Assert.isTrue(preview.sucesso, 'Erro: ' + preview.erro);
    Assert.isTrue(
      preview.resumo.startsWith(
        'Vou registar na proposta nº ' +
          q.QuoteNumber +
          ':\nCondição: 3 prestações 40/30/30 · a 30 dias da data da fatura'
      ),
      preview.resumo
    );
    Assert.isTrue(
      preview.resumo.contains('1.ª 40 % na adjudicação: 8 757,60 €'),
      '40 % of 17 800 € with IVA: ' + preview.resumo
    );
    Assert.areEqual(
      q.Id + '|P40_30_30|30',
      preview.pedido,
      'What the save takes: this quote, the condition, the term'
    );
    Assert.isNull(read(q.Id).LOBA_Condicao_Pagamento__c, 'Nothing written');
  }

  @IsTest
  static void shouldSaveWhatThePreviewRead_AsTheRep() {
    User rep = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    Quote q;
    LOBA_DefinirPagamento.Response saved;
    System.runAs(rep) {
      q = newQuote(1);
      String request = run(q.QuoteNumber, '50/50', '', 'rever', '').pedido;
      saved = run(q.QuoteNumber, '', '', '', request);
    }

    Assert.isTrue(saved.sucesso, 'Erro: ' + saved.erro);
    Assert.areEqual('P50_50', read(q.Id).LOBA_Condicao_Pagamento__c, 'Saved');
    Assert.isTrue(
      saved.resumo.startsWith(
        'Registei na proposta nº ' + q.QuoteNumber + ':\nCondição: 50/50 · '
      ),
      saved.resumo
    );
  }

  @IsTest
  static void shouldRefuseToSave_WithoutThePreview() {
    Quote q = newQuote(1);

    LOBA_DefinirPagamento.Response direct = run(
      q.QuoteNumber,
      '50/50',
      '',
      '',
      ''
    );

    Assert.areEqual(LOBA_DefinirPagamento.ERROR_PREVIEW_FIRST, direct.erro);
    Assert.isNull(read(q.Id).LOBA_Condicao_Pagamento__c, 'Nothing written');
  }

  @IsTest
  static void shouldRefuseToSaveOnAnotherQuote_WhatWasPreviewedForOne() {
    Quote shown = newQuote(1);
    Quote other = newQuote(2);
    String request = run(shown.QuoteNumber, '50/50', '', 'rever', '').pedido;

    LOBA_DefinirPagamento.Response saved = run(
      other.QuoteNumber,
      '',
      '',
      '',
      request
    );

    Assert.areEqual(LOBA_DefinirPagamento.ERROR_OTHER_QUOTE, saved.erro);
    Assert.isNull(read(other.Id).LOBA_Condicao_Pagamento__c, 'Nothing written');
  }

  @IsTest
  static void shouldSayItNeedsTheManager_For60Days() {
    Quote q = newQuote(1);

    LOBA_DefinirPagamento.Response preview = run(
      q.QuoteNumber,
      '',
      'a 60 dias',
      'rever',
      ''
    );

    Assert.isTrue(preview.sucesso, 'Erro: ' + preview.erro);
    Assert.isTrue(
      preview.resumo.contains(
        'Precisa de aprovação do gestor: pagamento a 60 dias.'
      ),
      preview.resumo
    );
    Assert.areEqual(
      q.Id + '||60',
      preview.pedido,
      'Only the term: the default stays'
    );
    Assert.isTrue(
      preview.resumo.contains('Condição: 30/70 (por omissão) · a 60 dias'),
      preview.resumo
    );
  }

  @IsTest
  static void shouldAskWhich_WhenTheWordsFitNoneOrTwo() {
    update new Account(
      Id = [
        SELECT Id
        FROM Account
        WHERE Name = :LOBA_TestDataPropostas.ACCOUNT_RURAL
      ]
      .Id,
      LOBA_Num_Quartos__c = 10
    );
    Quote q = newQuote(1);

    Assert.areEqual(
      'Não percebi a condição de pagamento. Para esta proposta pode ser: 30/70, 50/50, 100 % na adjudicação, 3 prestações 40/30/30.',
      run(q.QuoteNumber, 'quer pagar em prestações', '', 'rever', '').erro,
      'Potencial C: no monthly in the list'
    );
    Assert.areEqual(
      'Diz-me qual: Mensal 6x ou Mensal 12x.',
      run(q.QuoteNumber, '6x ou 12x', '', 'rever', '').erro
    );
    Assert.areEqual(
      'Mensal 6x só para clientes de Potencial A ou B.',
      run(q.QuoteNumber, 'em 6 meses', '', 'rever', '').erro
    );
    Assert.areEqual(
      LOBA_DefinirPagamento.ERROR_TERM,
      run(q.QuoteNumber, '', 'a 45 dias', 'rever', '').erro
    );
    Assert.areEqual(
      LOBA_DefinirPagamento.ERROR_NOTHING,
      run(q.QuoteNumber, '', '', 'rever', '').erro
    );
  }

  @IsTest
  static void shouldReadTheTerm_WhenItComesInTheConditionsPlace() {
    Quote q = newQuote(1);

    LOBA_DefinirPagamento.Response onlyTerm = run(
      q.QuoteNumber,
      'o cliente pede pagamento a 60 dias',
      '',
      'rever',
      ''
    );
    Assert.isTrue(onlyTerm.sucesso, 'Erro: ' + onlyTerm.erro);
    Assert.areEqual(
      q.Id + '||60',
      onlyTerm.pedido,
      'The term; the condition stays'
    );
    Assert.areEqual(
      q.Id + '|P50_50|60',
      run(q.QuoteNumber, '50/50 a 60 dias', '', 'rever', '').pedido,
      'Both said together'
    );
    Assert.areEqual(
      LOBA_DefinirPagamento.ERROR_TERM,
      run(q.QuoteNumber, 'pagamento a 45 dias', '', 'rever', '').erro,
      'Not a term we have'
    );
  }

  @IsTest
  static void shouldRefuse_OnAnAcceptedQuote() {
    Quote q = newQuote(1);
    update new Quote(Id = q.Id, LOBA_Validada__c = true);
    update new Quote(Id = q.Id, Status = 'Presented');
    update new Quote(Id = q.Id, Status = 'Accepted');

    Assert.areEqual(
      LOBA_DefinirPagamento.ERROR_FIXED,
      run(q.QuoteNumber, '50/50', '', 'rever', '').erro
    );
  }

  @IsTest
  static void shouldSendAPresentedQuoteBackToDraft() {
    Quote q = newQuote(1);
    update new Quote(Id = q.Id, LOBA_Validada__c = true);
    update new Quote(Id = q.Id, Status = 'Presented');

    LOBA_DefinirPagamento.Response preview = run(
      q.QuoteNumber,
      '50/50',
      '',
      'rever',
      ''
    );
    LOBA_DefinirPagamento.Response saved = run(
      q.QuoteNumber,
      '',
      '',
      '',
      preview.pedido
    );

    Assert.isTrue(
      preview.resumo.endsWith(LOBA_DefinirPagamento.WILL_GO_BACK),
      preview.resumo
    );
    Assert.isTrue(saved.sucesso, 'Erro: ' + saved.erro);
    Assert.areEqual('Draft', read(q.Id).Status, 'Back to draft');
    Assert.isTrue(
      saved.resumo.endsWith(LOBA_DefinirPagamento.WENT_BACK),
      saved.resumo
    );
  }

  @IsTest
  static void shouldAnswerEachRequest_WhenCalledInBulk() {
    Quote first = newQuote(1);
    Quote second = newQuote(2);
    List<LOBA_DefinirPagamento.Request> requests = new List<LOBA_DefinirPagamento.Request>{
      request(first.QuoteNumber, '50/50', '', 'rever', ''),
      request(second.QuoteNumber, 'a pronto', '', 'rever', ''),
      request('00000000', '50/50', '', 'rever', '')
    };

    List<LOBA_DefinirPagamento.Response> responses = LOBA_DefinirPagamento.definir(
      requests
    );

    Assert.areEqual(first.Id + '|P50_50|30', responses[0].pedido, 'The first');
    Assert.areEqual(second.Id + '|P100|30', responses[1].pedido, 'The second');
    Assert.isFalse(responses[2].sucesso, 'No such quote');
    Assert.isNotNull(responses[2].erro, 'With the reason');
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static LOBA_DefinirPagamento.Response run(
    String quote,
    String condition,
    String term,
    String mode,
    String prepared
  ) {
    return LOBA_DefinirPagamento.definir(
      new List<LOBA_DefinirPagamento.Request>{
        request(quote, condition, term, mode, prepared)
      }
    )[0];
  }

  private static LOBA_DefinirPagamento.Request request(
    String quote,
    String condition,
    String term,
    String mode,
    String prepared
  ) {
    LOBA_DefinirPagamento.Request r = new LOBA_DefinirPagamento.Request();
    r.proposta = quote;
    r.condicao = condition;
    r.prazo = term;
    r.modo = mode;
    r.pedido = prepared;
    return r;
  }

  private static Quote newQuote(Integer ovens) {
    Opportunity deal = [
      SELECT Id
      FROM Opportunity
      WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
    ];
    Quote q = new Quote(
      Name = 'Teste pagamento ' + ovens,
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
    return [SELECT Id, QuoteNumber FROM Quote WHERE Id = :q.Id];
  }

  private static Quote read(Id quoteId) {
    return [
      SELECT Status, LOBA_Condicao_Pagamento__c, LOBA_Prazo_Pagamento_Dias__c
      FROM Quote
      WHERE Id = :quoteId
    ];
  }
}
