/**
 * Tests for adding to a proposal that already has products (LOBA_PR_AcrescentarProdutos, through "LOBA Propor produtos"
 * and "LOBA Gravar produtos"): «acrescenta o contrato de assistência Premium» after the quote was presented.
 * Clone of LOBA_AcrescentarProdutosTest (Quotation Manager v28), 2026-11-18.
 */
@IsTest
private class LOBA_PR_AcrescentarProdutosTest {
  private static final String PREMIUM = 'contrato de assistência Premium anual';
  private static final String SAVED_NEEDS =
    '1. forno combinado elétrico 10 GN · 1 · RFP\n2. abatedor de temperatura · 2 · RFP\n' +
    '3. máquina de lavar louça de capota · 1 · RFP\nPRAZO 31/01/2027';

  /** The rural project with a presented, synced quote whose lines have no Description, as the loaded history. */
  @TestSetup
  static void setup() {
    Map<String, PricebookEntry> catalogue = LOBA_PR_TestDataPropostas.createCatalogue();
    Opportunity deal = LOBA_PR_TestDataPropostas.createRuralProject(catalogue);
    Quote sent = new Quote(
      Name = 'Apresentada',
      OpportunityId = deal.Id,
      Pricebook2Id = Test.getStandardPricebookId(),
      Status = 'Draft'
    );
    insert sent;
    insert new List<QuoteLineItem>{
      quoteLine(sent.Id, catalogue.get('LOBA-CF-02'), 1),
      quoteLine(sent.Id, catalogue.get('LOBA-FR-04'), 2),
      quoteLine(sent.Id, catalogue.get('LOBA-AT-04'), 3)
    };
    update new Quote(Id = sent.Id, LOBA_Validada__c = true);
    update new Quote(Id = sent.Id, Status = 'Presented');
    update new Opportunity(Id = deal.Id, SyncedQuoteId = sent.Id);
  }

  @IsTest
  static void shouldKeepTheClientsLines_AndProposeOnlyTheAddedContract() {
    LOBA_PR_ProporProdutos.Response response = propose(
      PREMIUM,
      null,
      null,
      null
    );

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    String text = response.proposta;
    Assert.isTrue(
      text.contains(
        '- Forno combinado 10 GN 1/1 elétrico · 1 (proposta atual) · 17 800 €'
      ),
      text
    );
    Assert.isTrue(
      text.contains('- Abatedor de temperatura 5 GN · 2 (proposta atual)'),
      text
    );
    Assert.isTrue(
      text.contains('- (1) ' + PREMIUM + ' → Contrato de assistência Premium'),
      text
    );
    Assert.isTrue(
      text.contains('Instalação e arranque, por equipamento · 3'),
      text
    );
    Assert.areEqual(
      PREMIUM + ' · ? · comercial',
      response.acrescentados,
      'For the next call and the save'
    );
    Map<String, Map<String, Object>> rows = rowsByCode(response.linhasJson);
    Assert.areEqual(4, rows.size(), 'Oven, chiller, contract, installation');
    Assert.areEqual(
      2,
      rows.get('LOBA-FR-04').get('quantidade'),
      'As the client saw it'
    );
    Assert.isTrue(
      rows.get('LOBA-CF-02').containsKey('descricao'),
      'A current line keeps its own Description'
    );
    Assert.areEqual(
      1,
      rows.get('LOBA-AT-03').get('requisito'),
      'The new requirement'
    );
    Assert.areEqual(
      3,
      rows.get('LOBA-AT-04').get('quantidade'),
      'A service adds no installation'
    );
  }

  @IsTest
  static void shouldSaveTheAddedNeedWithTheLines_AndLeaveTheClientsQuoteAlone() {
    LOBA_PR_ProporProdutos.Response proposed = propose(
      PREMIUM,
      null,
      null,
      null
    );

    LOBA_PR_GravarProdutos.Response saved = save(
      proposed.linhasJson,
      proposed.acrescentados
    );

    Assert.isTrue(saved.sucesso, 'Erro: ' + saved.erro);
    Assert.isTrue(
      saved.resumo.contains('1 necessidade acrescentada'),
      saved.resumo
    );
    Opportunity deal = deal();
    Assert.areEqual(
      '1. ' + PREMIUM + ' · ? · comercial',
      deal.LOBA_Necessidades_Validadas__c,
      'The need joins the saved ones'
    );
    Assert.isNull(deal.SyncedQuoteId, 'The next version will be synced');
    Assert.areEqual(
      '3 · Produtos adicionados',
      deal.LOBA_Etapa_Proposta__c,
      'Step'
    );
    Map<String, OpportunityLineItem> byCode = new Map<String, OpportunityLineItem>();
    for (OpportunityLineItem item : deal.OpportunityLineItems) {
      byCode.put(item.Product2.ProductCode, item);
    }
    Assert.areEqual(4, byCode.size(), 'Lines');
    Assert.isNull(
      byCode.get('LOBA-CF-02').Description,
      'Saved again as it was'
    );
    Assert.areEqual(
      'Requisito 1 · regra',
      byCode.get('LOBA-AT-03').Description,
      'The added line: no quantity said, so the rule gives it'
    );
    Assert.areEqual(
      3,
      [SELECT COUNT() FROM QuoteLineItem WHERE Quote.Name = 'Apresentada'],
      'The quote the client has keeps its lines'
    );
  }

  @IsTest
  static void shouldNumberAfterTheSavedNeeds_AndKeepATakenOutRequirementOut() {
    useSavedNeeds();

    LOBA_PR_ProporProdutos.Response proposed = propose(
      'fritadeira · 1 · reunião',
      null,
      null,
      null
    );

    Assert.isTrue(proposed.sucesso, 'Erro: ' + proposed.erro);
    String text = proposed.proposta;
    Assert.isTrue(
      text.contains(
        '- (1) forno combinado elétrico 10 GN → Forno combinado 10 GN 1/1 elétrico · 1 (proposta atual)'
      ),
      text
    );
    Assert.isTrue(text.contains('- (4) fritadeira → Fritadeira'), text);
    Assert.isFalse(
      text.contains('(3) máquina de lavar'),
      'Taken out before: ' + text
    );
    Assert.isTrue(
      text.contains('Instalação e arranque, por equipamento · 4'),
      'One more piece of equipment: ' + text
    );
    LOBA_PR_GravarProdutos.Response saved = save(
      proposed.linhasJson,
      proposed.acrescentados
    );
    Assert.isTrue(saved.sucesso, 'Erro: ' + saved.erro);
    Assert.areEqual(
      SAVED_NEEDS.replace('\nPRAZO', '\n4. fritadeira · 1 · reunião\nPRAZO'),
      deal().LOBA_Necessidades_Validadas__c,
      'After the saved needs, the deadline last'
    );
  }

  @IsTest
  static void shouldApplyTheRepsChanges_ToKeptAndAddedLines() {
    useSavedNeeds();

    LOBA_PR_ProporProdutos.Response proposed = propose(
      'fritadeira · 1 · reunião',
      null,
      'requisito 2 com 1, tira o 4, mais barato 1, porque 1',
      null
    );

    Assert.isTrue(proposed.sucesso, 'Erro: ' + proposed.erro);
    String text = proposed.proposta;
    Assert.isTrue(
      text.contains('Abatedor de temperatura 5 GN · 1 (comercial)'),
      text
    );
    Assert.isFalse(text.contains('Fritadeira'), 'Taken out: ' + text);
    Assert.isTrue(text.contains('  mais barato: '), text);
    Assert.isTrue(
      text.contains(
        'PORQUÊ (1) Forno combinado 10 GN 1/1 elétrico: já está na proposta atual'
      ),
      text
    );
    Map<String, Map<String, Object>> rows = rowsByCode(proposed.linhasJson);
    Assert.areEqual(
      1,
      rows.get('LOBA-FR-04').get('quantidade'),
      'His quantity'
    );
    Assert.areEqual(
      'Requisito 2 · comercial',
      rows.get('LOBA-FR-04').get('descricao'),
      'His change shows in the line'
    );
    Assert.areEqual(
      'tira o 4; requisito 2 com 1; mais barato 1',
      proposed.ajustes,
      'For the next call'
    );
  }

  @IsTest
  static void shouldReuseTheSavedRequirement_WhenTheRepAddsItAgain() {
    useSavedNeeds();

    LOBA_PR_ProporProdutos.Response proposed = propose(
      'Máquina de lavar louça de capota',
      null,
      null,
      null
    );

    Assert.isTrue(proposed.sucesso, 'Erro: ' + proposed.erro);
    Assert.isTrue(
      proposed.proposta.contains(
        '- (3) máquina de lavar louça de capota → Máquina de lavar louça de capota'
      ),
      'Taken out before, wanted again: ' + proposed.proposta
    );
    Assert.isFalse(
      proposed.proposta.contains('(4)'),
      'No second requirement: ' + proposed.proposta
    );
    LOBA_PR_GravarProdutos.Response saved = save(
      proposed.linhasJson,
      proposed.acrescentados
    );
    Assert.isTrue(saved.sucesso, 'Erro: ' + saved.erro);
    Assert.isFalse(saved.resumo.contains('acrescentada'), saved.resumo);
    Assert.areEqual(
      SAVED_NEEDS,
      deal().LOBA_Necessidades_Validadas__c,
      'The needs stay as they were'
    );
  }

  @IsTest
  static void shouldBringBackWhatTheRepTookOut_WhenHeAddsItAgain() {
    useSavedNeeds();
    LOBA_PR_ProporProdutos.Request request = new LOBA_PR_ProporProdutos.Request();
    request.oportunidade = LOBA_PR_TestDataPropostas.OPP_RURAL;
    request.acrescentar = 'fritadeira';
    request.acrescentados = 'fritadeira · ? · comercial';
    request.anteriores = 'tira o 4';
    request.manter = true;

    LOBA_PR_ProporProdutos.Response response = LOBA_PR_ProporProdutos.propor(
      new List<LOBA_PR_ProporProdutos.Request>{ request }
    )[0];

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.isTrue(
      response.proposta.contains('- (4) fritadeira → Fritadeira'),
      'Back: ' + response.proposta
    );
    Assert.isFalse(
      response.ajustes.contains('tira o 4'),
      'The old removal no longer goes with the next call: ' + response.ajustes
    );
  }

  @IsTest
  static void shouldCountAnItemSaidTwice_Once() {
    LOBA_PR_AcrescentarProdutos.Itens items = LOBA_PR_AcrescentarProdutos.itens(
      new List<LOBA_PR_Necessidades.Requisito>(),
      'fritadeira · 1 · reunião',
      'Fritadeira'
    );

    Assert.areEqual(1, items.novas.size(), 'One new requirement');
    Assert.areEqual(1, items.ditas.size(), 'Passed on once');
    Assert.areEqual(1, items.novas[0].quantidade, 'The first one said wins');
  }

  @IsTest
  static void shouldAddAgain_InTheSameProposal() {
    LOBA_PR_ProporProdutos.Response response = propose(
      'fritadeira',
      PREMIUM + ' · ? · comercial',
      null,
      null
    );

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.isTrue(
      response.proposta.contains('- (1) ' + PREMIUM),
      response.proposta
    );
    Assert.isTrue(
      response.proposta.contains('- (2) fritadeira →'),
      response.proposta
    );
    Assert.areEqual(
      PREMIUM + ' · ? · comercial\nfritadeira · ? · comercial',
      response.acrescentados,
      'Both, in order'
    );
  }

  @IsTest
  static void shouldKeepTheCurrentLines_AfterAddingWithoutANewItem() {
    LOBA_PR_ProporProdutos.Response response = propose(null, null, null, true);

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Map<String, Map<String, Object>> rows = rowsByCode(response.linhasJson);
    Assert.areEqual(3, rows.size(), 'Oven, chiller, installation');
    Assert.areEqual('', response.acrescentados, 'Nothing added');
  }

  @IsTest
  static void shouldRefuse_WhenACurrentLineLeftThePriceBook() {
    update new Product2(
      Id = [SELECT Id FROM Product2 WHERE ProductCode = 'LOBA-FR-04']
      .Id,
      IsActive = false
    );

    LOBA_PR_ProporProdutos.Response response = propose(
      PREMIUM,
      null,
      null,
      null
    );

    Assert.isFalse(
      response.sucesso,
      'Refused: nothing the client saw is dropped'
    );
    Assert.isTrue(
      response.erro.startsWith(
        LOBA_PR_AcrescentarProdutos.ERROR_NOT_IN_PRICE_BOOK
      ) && response.erro.contains('Abatedor de temperatura 5 GN'),
      response.erro
    );
  }

  @IsTest
  static void shouldSayWhatIsPossible_WhenTheDealHasLinesButNoNeeds() {
    LOBA_PR_ProporProdutos.Response response = propose(
      null,
      null,
      'tira o 1',
      null
    );

    Assert.isFalse(response.sucesso, 'No needs to propose from');
    Assert.areEqual(
      LOBA_PR_ProporProdutos.ERROR_NO_NEEDS_LINES,
      response.erro,
      'Says that adding works'
    );
  }

  @IsTest
  static void shouldReadAnItem_WithoutQuantityOrSource() {
    List<LOBA_PR_Necessidades.Requisito> added = LOBA_PR_AcrescentarProdutos.novas(
      '- abatedor',
      '2. fritadeira · 2',
      3
    );

    Assert.areEqual(2, added.size(), 'Two items');
    Assert.areEqual(4, added[0].numero, 'After the saved needs');
    Assert.isNull(added[0].quantidade, 'Unknown quantity');
    Assert.areEqual('comercial', added[0].fonte, 'The rep said it');
    Assert.areEqual(5, added[1].numero, 'Renumbered');
    Assert.areEqual(2, added[1].quantidade, 'His quantity');
    try {
      LOBA_PR_AcrescentarProdutos.novas(null, 'abatedor · muitos · RFP', 0);
      Assert.fail('A quantity that is not a number');
    } catch (LOBA_PR_Necessidades.FormatoException e) {
      Assert.isTrue(e.getMessage().contains('quantidade'), e.getMessage());
    }
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  /** Saved needs 1–3 and lines for 1 and 2 only (3 was taken out before), with their Descriptions. */
  private static void useSavedNeeds() {
    Opportunity deal = deal();
    update new Opportunity(
      Id = deal.Id,
      SyncedQuoteId = null,
      LOBA_Necessidades_Validadas__c = SAVED_NEEDS,
      LOBA_Necessidades_Validadas_Em__c = Datetime.now()
    );
    delete [SELECT Id FROM OpportunityLineItem WHERE OpportunityId = :deal.Id];
    Map<String, PricebookEntry> byCode = new Map<String, PricebookEntry>();
    for (PricebookEntry entry : [
      SELECT Id, UnitPrice, Product2.ProductCode
      FROM PricebookEntry
      WHERE Pricebook2Id = :Test.getStandardPricebookId()
    ]) {
      byCode.put(entry.Product2.ProductCode, entry);
    }
    insert new List<OpportunityLineItem>{
      dealLine(deal.Id, byCode.get('LOBA-CF-02'), 1, 'Requisito 1 · RFP'),
      dealLine(deal.Id, byCode.get('LOBA-FR-04'), 2, 'Requisito 2 · RFP'),
      dealLine(deal.Id, byCode.get('LOBA-AT-04'), 3, 'Linha derivada · regra')
    };
  }

  private static LOBA_PR_ProporProdutos.Response propose(
    String add,
    String earlier,
    String adjustments,
    Boolean keep
  ) {
    LOBA_PR_ProporProdutos.Request request = new LOBA_PR_ProporProdutos.Request();
    request.oportunidade = LOBA_PR_TestDataPropostas.OPP_RURAL;
    request.acrescentar = add;
    request.acrescentados = earlier;
    request.ajustes = adjustments;
    request.manter = keep;
    return LOBA_PR_ProporProdutos.propor(
      new List<LOBA_PR_ProporProdutos.Request>{ request }
    )[0];
  }

  private static LOBA_PR_GravarProdutos.Response save(
    String lines,
    String added
  ) {
    LOBA_PR_GravarProdutos.Request request = new LOBA_PR_GravarProdutos.Request();
    request.oportunidade = LOBA_PR_TestDataPropostas.OPP_RURAL;
    request.linhasJson = lines;
    request.acrescentar = added;
    return LOBA_PR_GravarProdutos.gravar(
      new List<LOBA_PR_GravarProdutos.Request>{ request }
    )[0];
  }

  private static Map<String, Map<String, Object>> rowsByCode(String json) {
    Map<String, Map<String, Object>> rows = new Map<String, Map<String, Object>>();
    for (Object raw : (List<Object>) System.JSON.deserializeUntyped(json)) {
      Map<String, Object> row = (Map<String, Object>) raw;
      rows.put((String) row.get('codigo'), row);
    }
    return rows;
  }

  private static Opportunity deal() {
    return [
      SELECT
        Id,
        SyncedQuoteId,
        LOBA_Necessidades_Validadas__c,
        LOBA_Etapa_Proposta__c,
        (
          SELECT Product2.ProductCode, Quantity, Description
          FROM OpportunityLineItems
        )
      FROM Opportunity
      WHERE Name = :LOBA_PR_TestDataPropostas.OPP_RURAL
    ];
  }

  private static QuoteLineItem quoteLine(
    Id quoteId,
    PricebookEntry entry,
    Integer quantity
  ) {
    return new QuoteLineItem(
      QuoteId = quoteId,
      PricebookEntryId = entry.Id,
      Product2Id = entry.Product2Id,
      Quantity = quantity,
      UnitPrice = entry.UnitPrice
    );
  }

  private static OpportunityLineItem dealLine(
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
}
