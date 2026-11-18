/**
 * Tests for "LOBA Propor produtos" (read), "LOBA Gravar produtos" (confirmation 2), the rep's adjustments
 * (LOBA_PR_AjustesProdutos) and the denied history line (LOBA_PR_HistoricoPropostas).
 * Clone of LOBA_ProporProdutosTest (Quotation Manager v28), 2026-11-18.
 * Added to the clone: shouldGrantTheAction_ThroughThePermissionSet, against LOBA_Assistente_Propostas (it stands for
 * the LOBA_Agentes_Vendas check that LOBA_PR_AvaliarProdutosTest could not keep).
 */
@IsTest
private class LOBA_PR_ProporProdutosTest {
  private static final String NEEDS =
    '1. forno combinado elétrico 10 GN · 1 · RFP\n2. placa de indução 4 zonas · 1 · RFP\n' +
    '3. abatedor de temperatura · 1 · RFP\n4. máquina de lavar louça de capota · 1 · RFP\n' +
    '5. contrato de assistência 24 h 2 visitas · 1 · RFP\n6. extração de fumos hotte 3 m · 1 · RFP\n' +
    'PRAZO 31/01/2027';

  @TestSetup
  static void setup() {
    Opportunity rural = LOBA_PR_TestDataPropostas.createRuralProject(
      LOBA_PR_TestDataPropostas.createCatalogue()
    );
    rural.LOBA_Necessidades_Validadas__c = NEEDS;
    rural.LOBA_Necessidades_Validadas_Em__c = Datetime.now();
    update rural;
  }

  @IsTest
  static void shouldProposeLinesTotalsAndTheMissingHood_WhenNeedsSaved() {
    LOBA_PR_ProporProdutos.Response response = propose(null);

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    String text = response.proposta;
    Assert.isTrue(
      text.contains(
        '(1) forno combinado elétrico 10 GN → Forno combinado 10 GN 1/1 elétrico · 1 (RFP) · 17 800 €'
      ),
      text
    );
    Assert.isTrue(
      text.contains(
        '(6) extração de fumos hotte 3 m → sem produto no catálogo'
      ),
      text
    );
    Assert.isTrue(
      text.contains('Instalação e arranque, por equipamento · 4 · 1 000 €'),
      text
    );
    Assert.isTrue(
      text.contains('TOTAL 38 350 € a preços de tabela, sem IVA'),
      text
    );
    Assert.isTrue(text.contains('43,3 kW de 60 kW disponíveis'), text);
    Assert.isTrue(
      text.contains(
        'HISTÓRICO 3 propostas recusadas: 2 por projeto adiado, 1 por eficiência energética (com Forno combinado 6 GN 1/1 elétrico)'
      ),
      text
    );
    List<Object> lines = (List<Object>) JSON.deserializeUntyped(
      response.linhasJson
    );
    Assert.areEqual(6, lines.size(), 'Five products and the installation');
    Assert.areEqual(6, response.registos.size(), 'Cards');
  }

  @IsTest
  static void shouldApplyTheRepsWords_WhenAdjusting() {
    LOBA_PR_ProporProdutos.Response response = propose(
      'tira o 5, requisito 2 com 2 e mais barato 1, isto não'
    );

    String text = response.proposta;
    Assert.isFalse(text.contains('(5) '), 'Contract removed: ' + text);
    Assert.isTrue(
      text.contains(
        '(2) placa de indução 4 zonas → Placa de indução 4 zonas · 2 (comercial)'
      ),
      text
    );
    Assert.isTrue(
      text.contains('mais barato: nenhum'),
      'No cheaper oven for 220 meals: ' + text
    );
    Assert.isTrue(text.contains('NÃO PERCEBI isto não'), text);
    Assert.isTrue(
      text.contains('Instalação e arranque, por equipamento · 5 · 1 250 €'),
      'Two hobs: ' + text
    );
  }

  @IsTest
  static void shouldKeepEarlierChanges_WhenAdjustingAgain() {
    LOBA_PR_ProporProdutos.Response first = propose(
      'tira o 5 e requisito 2 com 2'
    );

    Assert.areEqual(
      'tira o 5; requisito 2 com 2',
      first.ajustes,
      'Changes as read back'
    );

    LOBA_PR_ProporProdutos.Response again = propose('porque 1', first.ajustes);

    Assert.isFalse(
      again.proposta.contains('(5) '),
      'Still removed: ' + again.proposta
    );
    Assert.isTrue(
      again.proposta.contains(
        '(2) placa de indução 4 zonas → Placa de indução 4 zonas · 2 (comercial)'
      ),
      again.proposta
    );
    Assert.isTrue(again.proposta.contains('PORQUÊ (1)'), again.proposta);
    Assert.areEqual(first.ajustes, again.ajustes, 'The why is asked once');
  }

  @IsTest
  static void shouldExplainALine_WhenAskedWhy() {
    LOBA_PR_ProporProdutos.Response response = propose('porque 1');

    Assert.isTrue(response.proposta.contains('PORQUÊ (1)'), response.proposta);
    Assert.isTrue(
      response.proposta.contains('o RFP pede «forno combinado elétrico 10 GN»'),
      response.proposta
    );
    Assert.isTrue(response.proposta.contains('Prós:'), response.proposta);
  }

  @IsTest
  static void shouldRefuse_WhenNeedsNotSaved() {
    Opportunity rural = [
      SELECT Id
      FROM Opportunity
      WHERE Name = :LOBA_PR_TestDataPropostas.OPP_RURAL
    ];
    rural.LOBA_Necessidades_Validadas__c = null;
    update rural;

    LOBA_PR_ProporProdutos.Response response = propose(null);

    Assert.isFalse(response.sucesso, 'No needs');
    Assert.areEqual(
      LOBA_PR_ProporProdutos.ERROR_NO_NEEDS,
      response.erro,
      'Message'
    );
  }

  @IsTest
  static void shouldReplaceTheLinesAtListPrice_WhenSaving() {
    LOBA_PR_ProporProdutos.Response proposed = propose(null);

    LOBA_PR_GravarProdutos.Response saved = save(proposed.linhasJson);

    Assert.isTrue(saved.sucesso, 'Erro: ' + saved.erro);
    Opportunity deal = [
      SELECT
        Amount,
        LOBA_Etapa_Proposta__c,
        (
          SELECT UnitPrice, ListPrice, Quantity, Description
          FROM OpportunityLineItems
        )
      FROM Opportunity
      WHERE Name = :LOBA_PR_TestDataPropostas.OPP_RURAL
    ];
    Assert.areEqual(6, deal.OpportunityLineItems.size(), 'Lines');
    Assert.areEqual(38350, deal.Amount, 'Amount follows the lines');
    Assert.areEqual(
      '3 · Produtos adicionados',
      deal.LOBA_Etapa_Proposta__c,
      'Step'
    );
    for (OpportunityLineItem line : deal.OpportunityLineItems) {
      Assert.areEqual(line.ListPrice, line.UnitPrice, 'List price');
    }
    save(proposed.linhasJson);
    Assert.areEqual(
      6,
      [
        SELECT COUNT()
        FROM OpportunityLineItem
        WHERE Opportunity.Name = :LOBA_PR_TestDataPropostas.OPP_RURAL
      ],
      'Replaced, not added'
    );
  }

  @IsTest
  static void shouldLeaveASentQuoteAlone_WhenSavingNewProducts() {
    Opportunity deal = [
      SELECT Id
      FROM Opportunity
      WHERE Name = :LOBA_PR_TestDataPropostas.OPP_RURAL
    ];
    PricebookEntry oven = [
      SELECT Id, Product2Id, UnitPrice
      FROM PricebookEntry
      WHERE Product2.ProductCode = 'LOBA-CF-02'
    ];
    Quote sent = new Quote(
      Name = 'Apresentada',
      OpportunityId = deal.Id,
      Pricebook2Id = Test.getStandardPricebookId(),
      Status = 'Draft'
    );
    insert sent;
    insert new QuoteLineItem(
      QuoteId = sent.Id,
      PricebookEntryId = oven.Id,
      Product2Id = oven.Product2Id,
      Quantity = 1,
      UnitPrice = oven.UnitPrice
    );
    update new Quote(Id = sent.Id, LOBA_Validada__c = true);
    update new Quote(Id = sent.Id, Status = 'Presented');
    update new Opportunity(Id = deal.Id, SyncedQuoteId = sent.Id);

    LOBA_PR_GravarProdutos.Response saved = save(propose(null).linhasJson);

    Assert.isTrue(saved.sucesso, 'Erro: ' + saved.erro);
    Assert.areEqual(
      1,
      [SELECT COUNT() FROM QuoteLineItem WHERE QuoteId = :sent.Id],
      'The quote the client has keeps its line'
    );
    Assert.isNull(
      [SELECT SyncedQuoteId FROM Opportunity WHERE Id = :deal.Id].SyncedQuoteId,
      'No longer synced: the next version will be'
    );
    Assert.areEqual(
      6,
      [SELECT COUNT() FROM OpportunityLineItem WHERE OpportunityId = :deal.Id],
      'The deal has the new lines'
    );
  }

  @IsTest
  static void shouldGiveTheRulesMessage_WhenTheDealCantBeSaved() {
    LOBA_PR_ProporProdutos.Response proposed = propose(null);
    Assert.isTrue(save(proposed.linhasJson).sucesso, 'First save');
    Account hotel = [
      SELECT Id
      FROM Account
      WHERE Name = :LOBA_PR_TestDataPropostas.ACCOUNT_RURAL
    ];
    update new Account(Id = hotel.Id, LOBA_Tipo_Estabelecimento__c = null);

    LOBA_PR_GravarProdutos.Response saved = save(proposed.linhasJson);

    Assert.isFalse(saved.sucesso, 'Refused by an Opportunity rule');
    Assert.areEqual(
      'Preencha o tipo de estabelecimento da conta antes de criar a oportunidade.',
      saved.erro,
      'The rule\'s own text, not the generic agent error'
    );
    Assert.areEqual(
      6,
      [
        SELECT COUNT()
        FROM OpportunityLineItem
        WHERE Opportunity.Name = :LOBA_PR_TestDataPropostas.OPP_RURAL
      ],
      'The saved lines stay: nothing half-done'
    );
  }

  @IsTest
  static void shouldRefuseAnUnknownCode_WhenSaving() {
    LOBA_PR_GravarProdutos.Response saved = save(
      '[{"requisito":1,"codigo":"LOBA-XX-99","quantidade":1,"fonte":"RFP"}]'
    );

    Assert.isFalse(saved.sucesso, 'Unknown');
    Assert.isTrue(saved.erro.contains('LOBA-XX-99'), saved.erro);
    Assert.areEqual(
      0,
      [
        SELECT COUNT()
        FROM OpportunityLineItem
        WHERE Opportunity.Name = :LOBA_PR_TestDataPropostas.OPP_RURAL
      ],
      'Nothing written'
    );
  }

  @IsTest
  static void shouldRefuseBadLines_WhenSaving() {
    Assert.areEqual(
      LOBA_PR_GravarProdutos.ERROR_FORMAT,
      save('isto não é JSON').erro,
      'Not JSON'
    );
    Assert.areEqual(
      LOBA_PR_GravarProdutos.ERROR_FORMAT,
      save('[]').erro,
      'No lines'
    );
    Assert.isTrue(
      save(
          '[{"requisito":1,"codigo":"LOBA-CF-02","quantidade":0,"fonte":"RFP"}]'
        )
        .erro.startsWith('Quantidade inválida'),
      'Zero'
    );
  }

  @IsTest
  static void shouldRefuseToSave_WhenTheDealCantBeFoundOrIsClosed() {
    LOBA_PR_GravarProdutos.Request missing = new LOBA_PR_GravarProdutos.Request();
    missing.oportunidade = 'Nada parecido';
    missing.linhasJson = '[]';
    LOBA_PR_GravarProdutos.Request closed = new LOBA_PR_GravarProdutos.Request();
    closed.oportunidade = [
      SELECT Id
      FROM Opportunity
      WHERE Name = 'Perdida projeto 1'
    ]
    .Id;
    closed.linhasJson = '[]';

    // One request per call, as the agent sends them (LOBA_PR_UmaDeCadaVez).
    List<LOBA_PR_GravarProdutos.Response> responses = new List<LOBA_PR_GravarProdutos.Response>{
      LOBA_PR_GravarProdutos.gravar(
        new List<LOBA_PR_GravarProdutos.Request>{ missing }
      )[0],
      LOBA_PR_GravarProdutos.gravar(
        new List<LOBA_PR_GravarProdutos.Request>{ closed }
      )[0]
    };

    Assert.isTrue(
      responses[0].erro.startsWith('Oportunidade não encontrada'),
      responses[0].erro
    );
    Assert.isTrue(
      responses[1].erro.startsWith('A oportunidade está fechada'),
      responses[1].erro
    );
  }

  @IsTest
  static void shouldRefuseToSave_WhenTheSyncedQuoteIsInApproval() {
    Opportunity rural = [
      SELECT Id
      FROM Opportunity
      WHERE Name = :LOBA_PR_TestDataPropostas.OPP_RURAL
    ];
    Quote inReview = new Quote(
      Name = 'Em aprovação',
      OpportunityId = rural.Id,
      Pricebook2Id = Test.getStandardPricebookId(),
      Status = 'In Review'
    );
    LOBA_PR_TestDataFactory.insertHistoricalQuotes(new List<Quote>{ inReview });
    rural.SyncedQuoteId = inReview.Id;
    update rural;

    LOBA_PR_GravarProdutos.Response saved = save(propose(null).linhasJson);

    Assert.areEqual(LOBA_PR_GravarProdutos.ERROR_LOCKED, saved.erro, 'Locked');
  }

  @IsTest
  static void shouldSaveAsRep_WhenMinimumAccessUserWithPermissionSet() {
    User rep = LOBA_PR_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    LOBA_PR_GravarProdutos.Response saved;

    System.runAs(rep) {
      saved = save(propose(null).linhasJson);
    }

    Assert.isTrue(saved.sucesso, 'Erro: ' + saved.erro);
  }

  @IsTest
  static void shouldSayNoHistory_WhenNothingDenied() {
    Assert.isNull(
      LOBA_PR_HistoricoPropostas.resumo(new List<Quote>()),
      'No line'
    );
  }

  @IsTest
  static void shouldGrantTheAction_ThroughThePermissionSet() {
    Id actionClassId = [
      SELECT Id
      FROM ApexClass
      WHERE Name = 'LOBA_PR_ProporProdutos'
      LIMIT 1
    ]
    .Id;
    Integer access = [
      SELECT COUNT()
      FROM SetupEntityAccess
      WHERE
        Parent.Name = 'LOBA_Assistente_Propostas'
        AND SetupEntityId = :actionClassId
    ];

    Assert.areEqual(1, access, 'Reps can run the action');
  }

  private static LOBA_PR_ProporProdutos.Response propose(String adjustments) {
    return propose(adjustments, null);
  }

  private static LOBA_PR_ProporProdutos.Response propose(
    String adjustments,
    String previous
  ) {
    LOBA_PR_ProporProdutos.Request request = new LOBA_PR_ProporProdutos.Request();
    request.oportunidade = LOBA_PR_TestDataPropostas.OPP_RURAL;
    request.ajustes = adjustments;
    request.anteriores = previous;
    return LOBA_PR_ProporProdutos.propor(
      new List<LOBA_PR_ProporProdutos.Request>{ request }
    )[0];
  }

  private static LOBA_PR_GravarProdutos.Response save(String lines) {
    LOBA_PR_GravarProdutos.Request request = new LOBA_PR_GravarProdutos.Request();
    request.oportunidade = LOBA_PR_TestDataPropostas.OPP_RURAL;
    request.linhasJson = lines;
    return LOBA_PR_GravarProdutos.gravar(
      new List<LOBA_PR_GravarProdutos.Request>{ request }
    )[0];
  }
}
