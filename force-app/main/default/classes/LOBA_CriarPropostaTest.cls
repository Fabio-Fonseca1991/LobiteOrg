/**
 * Tests for "LOBA Preparar proposta" (read) and "LOBA Criar proposta" (confirmation 3).
 */
@IsTest
private class LOBA_CriarPropostaTest {
  @TestSetup
  static void setup() {
    Map<String, PricebookEntry> entries = LOBA_TestDataPropostas.createCatalogue();
    Opportunity rural = LOBA_TestDataPropostas.createRuralProject(entries);
    rural.LOBA_Necessidades_Validadas__c =
      '1. forno combinado elétrico 10 GN · 1 · RFP\n2. placa de indução 4 zonas · 1 · RFP\n' +
      '3. abatedor de temperatura · 1 · RFP\n4. máquina de lavar louça de capota · 1 · RFP\n' +
      '5. contrato de assistência 24 h 2 visitas · 1 · RFP\n6. extração de fumos hotte 3 m · 1 · RFP\nPRAZO 31/01/2027';
    update rural;
    LOBA_ProporProdutos.Request propose = new LOBA_ProporProdutos.Request();
    propose.oportunidade = rural.Id;
    LOBA_GravarProdutos.Request save = new LOBA_GravarProdutos.Request();
    save.oportunidade = rural.Id;
    save.linhasJson = LOBA_ProporProdutos.propor(
        new List<LOBA_ProporProdutos.Request>{ propose }
      )[0]
      .linhasJson;
    LOBA_GravarProdutos.gravar(new List<LOBA_GravarProdutos.Request>{ save });

    Opportunity replacement = LOBA_TestDataPropostas.createClientReplacement(
      entries
    );
    insert new List<OpportunityLineItem>{
      item(
        replacement.Id,
        entries.get('LOBA-CF-02'),
        2,
        'Requisito 1 · comercial'
      ),
      item(
        replacement.Id,
        entries.get('LOBA-LV-03'),
        1,
        'Requisito 2 · comercial'
      ),
      item(
        replacement.Id,
        entries.get('LOBA-FR-04'),
        1,
        'Requisito 3 · comercial'
      ),
      item(
        replacement.Id,
        entries.get('LOBA-AT-04'),
        4,
        'Linha derivada · regra'
      )
    };
  }

  @IsTest
  static void shouldCreateASyncedDraftWithTheRepsPercent_WhenNewClient() {
    LOBA_CriarProposta.Response response = create(
      LOBA_TestDataPropostas.OPP_RURAL,
      '8'
    );

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Quote created = quote(response.quoteId);
    Assert.areEqual('Draft', created.Status, 'Draft');
    Assert.areEqual('Primeira compra', created.LOBA_Desconto_Regra__c, 'Rule');
    Assert.areEqual(8, created.LOBA_Desconto_Comercial__c, 'His %');
    Assert.isTrue(created.LOBA_Precisa_Aprovacao__c, '8 % is above 5 %');
    Assert.isTrue(
      String.isNotBlank(created.LOBA_Riscos__c) &&
      created.LOBA_Riscos__c.contains('sem produto no catálogo'),
      created.LOBA_Riscos__c
    );
    for (QuoteLineItem line : created.QuoteLineItems) {
      Assert.areEqual(
        line.Product2.LOBA_Classe_Linha__c == 'Equipamento' ? 8 : null,
        line.Discount,
        line.Product2.Name
      );
    }
    Opportunity deal = [
      SELECT SyncedQuoteId, Amount
      FROM Opportunity
      WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
    ];
    Assert.areEqual(created.Id, deal.SyncedQuoteId, 'Synced');
    Assert.areEqual(
      created.TotalPrice,
      deal.Amount,
      'Amount follows the quote'
    );
    Assert.isTrue(
      response.resumo.contains('Precisa de aprovação'),
      response.resumo
    );
  }

  @IsTest
  static void shouldGiveLoyaltyAndTheKitAndReplaceVersion1_WhenClientReplaces() {
    LOBA_CriarProposta.Response response = create(
      LOBA_TestDataPropostas.OPP_CLIENTE,
      null
    );

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Quote created = quote(response.quoteId);
    Assert.areEqual('Fidelização', created.LOBA_Desconto_Regra__c, 'Loyalty');
    Assert.areEqual(5, created.LOBA_Desconto_Pct__c, '5 %');
    Assert.isTrue(
      created.TotalPrice > 40000,
      'Above the limit: ' + created.TotalPrice
    );
    Assert.isTrue(created.LOBA_Precisa_Aprovacao__c, 'Above 40 000 €');
    QuoteLineItem gift;
    for (QuoteLineItem line : created.QuoteLineItems) {
      if (line.LOBA_Oferta__c) {
        gift = line;
      }
    }
    Assert.areEqual('LOBA-CS-03', gift.Product2.ProductCode, 'Oven kit');
    Assert.areEqual(2, gift.Quantity, 'One per Premium oven');
    Assert.areEqual(100, gift.Discount, 'Free');
    Quote first = [
      SELECT LOBA_Substituida__c
      FROM Quote
      WHERE OpportunityId = :created.OpportunityId AND Id != :created.Id
    ];
    Assert.isTrue(first.LOBA_Substituida__c, 'Version 1 replaced');
  }

  @IsTest
  static void shouldAskForThePercentAndWriteNothing_WhenNewClientAndNoneGiven() {
    LOBA_PrepararProposta.Response prepared = prepare(
      LOBA_TestDataPropostas.OPP_RURAL,
      null
    );
    LOBA_CriarProposta.Response created = create(
      LOBA_TestDataPropostas.OPP_RURAL,
      null
    );

    Assert.isTrue(prepared.sucesso, 'Erro: ' + prepared.erro);
    Assert.isTrue(prepared.precisaPercentagem, 'Ask');
    Assert.isTrue(
      prepared.resumo.contains('podes dar até 10 %'),
      prepared.resumo
    );
    Assert.isFalse(created.sucesso, 'Nothing written without the %');
    Assert.isTrue(created.precisaPercentagem, 'Ask');
    Assert.areEqual(
      0,
      [
        SELECT COUNT()
        FROM Quote
        WHERE Opportunity.Name = :LOBA_TestDataPropostas.OPP_RURAL
      ],
      'No quote'
    );
  }

  @IsTest
  static void shouldPrepareTheSummary_WithTotalsAndRates() {
    LOBA_PrepararProposta.Response prepared = prepare(
      LOBA_TestDataPropostas.OPP_RURAL,
      'oito'
    );

    Assert.isTrue(prepared.precisaAprovacao, '8 % > 5 %');
    Assert.areEqual('8', prepared.percentagem, 'The % as read');
    Assert.areEqual(
      '',
      prepare(LOBA_TestDataPropostas.OPP_RURAL, '').percentagem,
      'Not said yet'
    );
    Assert.isTrue(
      prepared.resumo.contains('TOTAL 38 350 € a preços de tabela'),
      prepared.resumo
    );
    Assert.isTrue(
      prepared.resumo.contains('Este cliente: 0 aceites, 3 recusadas'),
      prepared.resumo
    );
  }

  @IsTest
  static void shouldShowThePaymentPlanAndTheBalance_InTheSummary() {
    String summary = prepare(LOBA_TestDataPropostas.OPP_RURAL, 'oito').resumo;

    Assert.isTrue(
      summary.contains(
        '\nPAGAMENTO Condição: 30/70 (por omissão) · a 30 dias da data da fatura'
      ),
      summary
    );
    Assert.isTrue(summary.contains(' | 1.ª 30 % na adjudicação: '), summary);
    Assert.isTrue(
      summary.contains('\nCONTA CORRENTE sem dados de conta corrente\n'),
      summary
    );
  }

  @IsTest
  static void shouldPropose50_50_WhenTheClientIsInAtencao() {
    update new Account(
      Id = [
        SELECT Id
        FROM Account
        WHERE Name = :LOBA_TestDataPropostas.ACCOUNT_RURAL
      ]
      .Id,
      LOBA_Limite_Credito__c = 100000,
      LOBA_Saldo_Aberto__c = 3200,
      LOBA_Valor_Vencido__c = 3200,
      LOBA_Dias_Atraso_Max__c = 75,
      LOBA_Saldo_Atualizado_Em__c = Datetime.now()
    );

    String summary = prepare(LOBA_TestDataPropostas.OPP_RURAL, 'oito').resumo;

    Assert.isTrue(
      summary.contains(
        'PAGAMENTO Condição: 50/50 (por omissão, porque o cliente está em Atenção: 3 200 € vencidos há 75 dias)'
      ),
      summary
    );
    Assert.isTrue(
      summary.contains(
        'CONTA CORRENTE ' +
          LOBA_TestDataPropostas.ACCOUNT_RURAL +
          ': 3 200 € vencidos há 75 dias (Atenção)'
      ),
      summary
    );
  }

  @IsTest
  static void shouldRefuse_WhenTheDealIsClosed() {
    Opportunity rural = [
      SELECT Id
      FROM Opportunity
      WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
    ];
    update new Opportunity(
      Id = rural.Id,
      StageName = 'Perdida',
      LOBA_Motivo_Perda__c = 'Projeto adiado'
    );

    LOBA_PrepararProposta.Response prepared = prepare(rural.Id, '8');
    LOBA_CriarProposta.Response created = create(rural.Id, '8');

    Assert.areEqual(LOBA_PropostaResumo.ERROR_CLOSED, prepared.erro, 'Prepare');
    Assert.areEqual(LOBA_PropostaResumo.ERROR_CLOSED, created.erro, 'Create');
    Assert.areEqual(
      0,
      [SELECT COUNT() FROM Quote WHERE OpportunityId = :rural.Id],
      'No quote on a closed deal'
    );
  }

  @IsTest
  static void shouldRefuseAGift_UnlessAConsumableAt100Percent() {
    Opportunity rural = [
      SELECT Id
      FROM Opportunity
      WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
    ];
    Map<String, PricebookEntry> byCode = new Map<String, PricebookEntry>();
    for (PricebookEntry e : [
      SELECT Id, Product2Id, UnitPrice, Product2.ProductCode
      FROM PricebookEntry
      WHERE Pricebook2Id = :Test.getStandardPricebookId()
    ]) {
      byCode.put(e.Product2.ProductCode, e);
    }
    Quote q = new Quote(
      Name = 'Teste oferta',
      OpportunityId = rural.Id,
      Pricebook2Id = Test.getStandardPricebookId(),
      Status = 'Draft'
    );
    insert q;

    Database.SaveResult oven = Database.insert(
      gift(q.Id, byCode.get('LOBA-CF-02'), 100),
      false
    );
    Database.SaveResult cheaper = Database.insert(
      gift(q.Id, byCode.get('LOBA-CS-03'), 50),
      false
    );
    Database.SaveResult kit = Database.insert(
      gift(q.Id, byCode.get('LOBA-CS-03'), 100),
      false
    );

    Assert.isFalse(oven.isSuccess(), 'An oven is no gift: no approval bypass');
    Assert.areEqual(
      'Só um consumível a 100 % pode ser oferta.',
      oven.getErrors()[0].getMessage(),
      'Message'
    );
    Assert.isFalse(cheaper.isSuccess(), 'A gift is free');
    Assert.isFalse(
      kit.isSuccess(),
      'A free consumable alone does not make this project eligible for a gift'
    );
    Assert.isTrue(
      kit.getErrors()[0].getMessage().contains('substituição'),
      'The complete business eligibility is checked on manual writes'
    );
  }

  @IsTest
  static void shouldRefuse_WhenTheDealHasNoLinesOrTheWordsAreNotAPercent() {
    Opportunity rural = [
      SELECT Id
      FROM Opportunity
      WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
    ];
    LOBA_CriarProposta.Response badPercent = create(rural.Id, '12');
    delete [SELECT Id FROM OpportunityLineItem WHERE OpportunityId = :rural.Id];

    LOBA_CriarProposta.Response noLines = create(rural.Id, '8');

    Assert.areEqual(LOBA_PercentagemComercial.error(), badPercent.erro, '12 %');
    Assert.areEqual(
      LOBA_PropostaResumo.ERROR_NO_LINES,
      noLines.erro,
      'No lines'
    );
  }

  @IsTest
  static void shouldCreateAsRep_WhenMinimumAccessUserWithPermissionSet() {
    User rep = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    LOBA_CriarProposta.Response response;

    System.runAs(rep) {
      response = create(LOBA_TestDataPropostas.OPP_RURAL, '8');
    }

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
  }

  private static OpportunityLineItem item(
    Id dealId,
    PricebookEntry entry,
    Integer quantity,
    String description
  ) {
    return new OpportunityLineItem(
      OpportunityId = dealId,
      PricebookEntryId = entry.Id,
      Quantity = quantity,
      UnitPrice = entry.UnitPrice,
      Description = description
    );
  }

  private static Quote quote(Id quoteId) {
    return [
      SELECT
        Id,
        OpportunityId,
        Status,
        TotalPrice,
        LOBA_Desconto_Regra__c,
        LOBA_Desconto_Pct__c,
        LOBA_Desconto_Comercial__c,
        LOBA_Precisa_Aprovacao__c,
        LOBA_Riscos__c,
        LOBA_Duvidas__c,
        (
          SELECT
            Discount,
            Quantity,
            LOBA_Oferta__c,
            Product2.ProductCode,
            Product2.Name,
            Product2.LOBA_Classe_Linha__c
          FROM QuoteLineItems
        )
      FROM Quote
      WHERE Id = :quoteId
    ];
  }

  private static QuoteLineItem gift(
    Id quoteId,
    PricebookEntry entry,
    Decimal discount
  ) {
    return new QuoteLineItem(
      QuoteId = quoteId,
      PricebookEntryId = entry.Id,
      Product2Id = entry.Product2Id,
      Quantity = 1,
      UnitPrice = entry.UnitPrice,
      Discount = discount,
      LOBA_Oferta__c = true
    );
  }

  @IsTest
  static void shouldSayItIsANewVersion_WhenTheCurrentQuoteWasPresented() {
    LOBA_PrepararProposta.Response prepared = prepare(
      LOBA_TestDataPropostas.OPP_CLIENTE,
      null
    );

    Assert.isTrue(prepared.sucesso, 'Erro: ' + prepared.erro);
    Assert.isTrue(
      prepared.resumo.startsWith('NOVA VERSÃO a proposta nº '),
      prepared.resumo
    );
    Assert.isTrue(
      prepared.resumo.contains(
        ' (' + LOBA_PropostaContexto.ESTADO.get('Presented') + ', '
      ),
      prepared.resumo
    );
  }

  @IsTest
  static void shouldShowTheSummaryButNotCreate_WhileAQuoteIsInApproval() {
    Opportunity deal = [
      SELECT Id
      FROM Opportunity
      WHERE Name = :LOBA_TestDataPropostas.OPP_CLIENTE
    ];
    LOBA_TestDataFactory.insertHistoricalQuotes(
      new List<Quote>{
        new Quote(
          Name = 'Em aprovação',
          OpportunityId = deal.Id,
          Pricebook2Id = Test.getStandardPricebookId(),
          Status = 'In Review'
        )
      }
    );

    LOBA_PrepararProposta.Response prepared = prepare(
      LOBA_TestDataPropostas.OPP_CLIENTE,
      null
    );
    LOBA_CriarProposta.Response created = create(
      LOBA_TestDataPropostas.OPP_CLIENTE,
      null
    );

    Assert.isTrue(prepared.sucesso, 'A summary to read: ' + prepared.erro);
    Assert.isTrue(
      prepared.resumo.startsWith('EM APROVAÇÃO a proposta nº '),
      prepared.resumo
    );
    Assert.areEqual(
      LOBA_PropostaResumo.ERROR_IN_REVIEW,
      created.erro,
      'No new version while one waits for the manager'
    );
  }

  @IsTest
  static void shouldReplaceVersion1_WhenTheRepCreatesTheNextOne() {
    User rep = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    LOBA_CriarProposta.Response response;

    System.runAs(rep) {
      response = create(LOBA_TestDataPropostas.OPP_CLIENTE, null);
    }

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Quote created = quote(response.quoteId);
    Quote first = [
      SELECT LOBA_Substituida__c
      FROM Quote
      WHERE OpportunityId = :created.OpportunityId AND Id != :created.Id
    ];
    Assert.isTrue(
      first.LOBA_Substituida__c,
      'Marked replaced, though the rep can\'t edit the field'
    );
  }

  private static LOBA_CriarProposta.Response create(
    String deal,
    String percent
  ) {
    LOBA_CriarProposta.Request request = new LOBA_CriarProposta.Request();
    request.oportunidade = deal;
    request.percentagem = percent;
    return LOBA_CriarProposta.criar(
      new List<LOBA_CriarProposta.Request>{ request }
    )[0];
  }

  private static LOBA_PrepararProposta.Response prepare(
    String deal,
    String percent
  ) {
    LOBA_PrepararProposta.Request request = new LOBA_PrepararProposta.Request();
    request.oportunidade = deal;
    request.percentagem = percent;
    return LOBA_PrepararProposta.preparar(
      new List<LOBA_PrepararProposta.Request>{ request }
    )[0];
  }
}
