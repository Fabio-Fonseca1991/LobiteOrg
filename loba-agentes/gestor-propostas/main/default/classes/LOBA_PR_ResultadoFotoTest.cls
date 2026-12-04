/**
 * Tests of LOBA_PR_ResultadoFoto (LOBA_PR_Resultado.fotografar): what a picture of a deal reads, how many queries it
 * costs, and what it does with settings that name something the org does not have. The Asset lookup on a deal line and
 * the Order link to a deal do not exist in an empty org, so the readers of those rows are tested on rows built by hand,
 * with a standard relationship (Product2) standing for the asset.
 */
@IsTest
private class LOBA_PR_ResultadoFotoTest {
  @TestSetup
  static void makeData() {
    Account client = LOBA_PR_TestData.createAccount('Cliente Foto');
    LOBA_PR_TestData.createDeal(client.Id, 'Negocio Foto');
    LOBA_PR_TestData.createProduct('Produto Foto Um', 100);
    LOBA_PR_TestData.createProduct('Produto Foto Dois', 50);
  }

  @IsTest
  static void shouldReadTheDeal_WhenItIsVisible() {
    Opportunity deal = deal();
    deal.Amount = 1234;
    update deal;

    LOBA_PR_Resultado.Foto foto = LOBA_PR_Resultado.fotografar(deal.Id);

    Assert.areEqual(deal.Id, foto.negocioId);
    Assert.isTrue(foto.negocioVisivel);
    Assert.areEqual(deal.StageName, foto.etapa);
    Assert.areEqual(1234, foto.valor);
    Assert.areEqual(deal.CloseDate, foto.fecho);
    Assert.isFalse(foto.fechado);
    Assert.isNotNull(foto.negocioCarimbo);
  }

  @IsTest
  static void shouldReadTheValueFieldTheOrgNames_WhenItIsConfigured() {
    // The standard field TotalOpportunityQuantity stands for the org's own value field.
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.VALUE_FIELD,
      'TotalOpportunityQuantity'
    );
    Opportunity deal = deal();
    deal.Amount = 10;
    deal.TotalOpportunityQuantity = 77;
    update deal;

    LOBA_PR_Resultado.Foto foto = LOBA_PR_Resultado.fotografar(deal.Id);

    Assert.areEqual(77, foto.valor);
  }

  @IsTest
  static void shouldReadTheQuotes_WhenTheDealHasSome() {
    Opportunity deal = deal();
    Quote proposal = LOBA_PR_TestData.createQuoteWithLines(
      deal.Id,
      'Proposta Foto',
      new List<PricebookEntry>{
        entry('Produto Foto Um'),
        entry('Produto Foto Dois')
      },
      new List<Decimal>{ 2, 1 }
    );
    Quote saved = [
      SELECT QuoteNumber, SystemModstamp
      FROM Quote
      WHERE Id = :proposal.Id
    ];

    LOBA_PR_Resultado.Foto foto = LOBA_PR_Resultado.fotografar(deal.Id);

    Assert.isTrue(foto.propostasVisiveis);
    Assert.areEqual(1, foto.propostas.size());
    LOBA_PR_Resultado.PropostaFoto row = foto.propostas[0];
    Assert.areEqual(proposal.Id, row.id);
    Assert.areEqual(saved.QuoteNumber, row.numero);
    Assert.areEqual('Proposta Foto', row.nome);
    Assert.areEqual('Draft', row.estado);
    Assert.areEqual(250, row.total);
    Assert.areEqual(Date.today().addDays(30), row.validade);
    Assert.areEqual(2, row.linhas);
    Assert.areEqual(saved.SystemModstamp, row.carimbo);
    Assert.isFalse(row.precisaAprovacao);
    Assert.isNull(row.falta);
  }

  @IsTest
  static void shouldReadTheLines_WhenTheDealHasSome() {
    Opportunity deal = deal();
    PricebookEntry one = entry('Produto Foto Um');
    insert new List<OpportunityLineItem>{
      new OpportunityLineItem(
        OpportunityId = deal.Id,
        PricebookEntryId = one.Id,
        Quantity = 2,
        UnitPrice = 100
      ),
      new OpportunityLineItem(
        OpportunityId = deal.Id,
        PricebookEntryId = one.Id,
        Quantity = 3,
        UnitPrice = 100
      ),
      new OpportunityLineItem(
        OpportunityId = deal.Id,
        PricebookEntryId = entry('Produto Foto Dois').Id,
        Quantity = 1,
        UnitPrice = 50
      )
    };

    LOBA_PR_Resultado.Foto foto = LOBA_PR_Resultado.fotografar(deal.Id);

    Assert.isTrue(foto.linhasVisiveis);
    Assert.areEqual(3, foto.linhasNumero);
    Assert.areEqual(5, foto.quantidades.get(one.Product2Id));
    Assert.areEqual(
      1,
      foto.quantidades.get(entry('Produto Foto Dois').Product2Id)
    );
  }

  @IsTest
  static void shouldReadTheOptionalQuoteFields_WhenTheyAreConfiguredAndExist() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD,
      'IsSyncing'
    );
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_MISSING_FIELD,
      'Description'
    );
    Opportunity deal = deal();
    Quote proposal = LOBA_PR_TestData.createQuote(deal.Id, 'Proposta Campos');
    proposal.Description = 'falta o NIF';
    update proposal;
    update new Pricebook2(Id = Test.getStandardPricebookId(), IsActive = true);
    deal.SyncedQuoteId = proposal.Id;
    update deal;

    LOBA_PR_Resultado.PropostaFoto row = LOBA_PR_Resultado.fotografar(deal.Id)
      .propostas[0];

    Assert.isTrue(row.precisaAprovacao);
    Assert.areEqual('falta o NIF', row.falta);
  }

  @IsTest
  static void shouldReadNothingMissing_WhenTheTextIsBlankOrAPlaceholder() {
    Assert.isNull(LOBA_PR_ResultadoFoto.missingText(null));
    Assert.isNull(LOBA_PR_ResultadoFoto.missingText('  '));
    Assert.isNull(LOBA_PR_ResultadoFoto.missingText('—'));
    Assert.isNull(LOBA_PR_ResultadoFoto.missingText(' - . '));
    Assert.areEqual(
      'Modalidade da proposta.',
      LOBA_PR_ResultadoFoto.missingText(' Modalidade da proposta. ')
    );
    Assert.areEqual('3', LOBA_PR_ResultadoFoto.missingText(3));
  }

  @IsTest
  static void shouldReadTheTextFieldAsApproval_WhenTheFieldIsNotACheckbox() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD,
      'Description'
    );
    Opportunity deal = deal();
    Quote proposal = LOBA_PR_TestData.createQuote(deal.Id, 'Proposta Texto');
    proposal.Description = 'Sim';
    update proposal;

    Assert.isTrue(
      LOBA_PR_Resultado.fotografar(deal.Id).propostas[0].precisaAprovacao
    );

    proposal.Description = 'Não';
    update proposal;
    Assert.isFalse(
      LOBA_PR_Resultado.fotografar(deal.Id).propostas[0].precisaAprovacao
    );
  }

  @IsTest
  static void shouldIgnoreTheOptionalFields_WhenTheyDoNotExist() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD,
      'Nao_Existe__c'
    );
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_MISSING_FIELD,
      'Nem_Este__c'
    );
    Opportunity deal = deal();
    LOBA_PR_TestData.createQuote(deal.Id, 'Proposta Sem Campos');

    LOBA_PR_Resultado.Foto foto = LOBA_PR_Resultado.fotografar(deal.Id);

    Assert.isTrue(foto.propostasVisiveis);
    Assert.isFalse(foto.propostas[0].precisaAprovacao);
    Assert.isNull(foto.propostas[0].falta);
  }

  @IsTest
  static void shouldNotReadAssets_WhenTheSettingsAreBlankOrNameWrongFields() {
    Assert.isFalse(LOBA_PR_Resultado.fotografar(deal().Id).ativosLidos);

    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.LINE_ASSET_FIELD,
      'Nao_Existe__c'
    );
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.ASSET_STATE_FIELD, 'Status');
    Assert.isFalse(LOBA_PR_Resultado.fotografar(deal().Id).ativosLidos);

    // A field that exists but is not a lookup to Asset.
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.LINE_ASSET_FIELD,
      'Description'
    );
    Assert.isFalse(LOBA_PR_Resultado.fotografar(deal().Id).ativosLidos);

    // A lookup, but to another object.
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.LINE_ASSET_FIELD, 'Product2Id');
    Assert.isFalse(LOBA_PR_Resultado.fotografar(deal().Id).ativosLidos);
  }

  @IsTest
  static void shouldSkipTheOrders_WhenTheOrgHasNoLinkFromOrderToDeal() {
    LOBA_PR_Resultado.Foto foto = LOBA_PR_Resultado.fotografar(deal().Id);

    Assert.isFalse(foto.encomendasVisiveis);
    Assert.isTrue(foto.encomendas.isEmpty());
  }

  @IsTest
  static void shouldCostAtMostFourQueries_WhenTakingAPicture() {
    Opportunity deal = deal();
    LOBA_PR_TestData.createQuote(deal.Id, 'Proposta Custo');
    Integer before = Limits.getQueries();

    LOBA_PR_Resultado.fotografar(deal.Id);

    Assert.isTrue(
      Limits.getQueries() - before <= 4,
      'queries: ' + (Limits.getQueries() - before)
    );
  }

  @IsTest
  static void shouldGiveAnEmptyPicture_WhenThereIsNoDeal() {
    LOBA_PR_Resultado.Foto foto = LOBA_PR_Resultado.fotografar(null);

    Assert.isNull(foto.negocioId);
    Assert.isFalse(foto.negocioVisivel);
    Assert.isFalse(foto.propostasVisiveis);
    Assert.isFalse(foto.linhasVisiveis);
  }

  @IsTest
  static void shouldGiveANotVisiblePicture_WhenTheDealIsGone() {
    Opportunity deal = deal();
    Id dealId = deal.Id;
    delete deal;

    LOBA_PR_Resultado.Foto foto = LOBA_PR_Resultado.fotografar(dealId);

    Assert.isFalse(foto.negocioVisivel);
    Assert.isTrue(foto.propostas.isEmpty());
  }

  @IsTest
  static void shouldTakeTheAssetOfEachLine_WhenTheRowsCarryTheLookup() {
    Opportunity deal = deal();
    PricebookEntry one = entry('Produto Foto Um');
    insert new List<OpportunityLineItem>{
      new OpportunityLineItem(
        OpportunityId = deal.Id,
        PricebookEntryId = one.Id,
        Quantity = 1,
        UnitPrice = 100
      )
    };
    List<OpportunityLineItem> lines = [
      SELECT Id, Product2Id, Product2.Name, Product2.Family
      FROM OpportunityLineItem
      WHERE OpportunityId = :deal.Id
    ];

    List<LOBA_PR_Resultado.AtivoLinha> assets = LOBA_PR_ResultadoFoto.assetsOf(
      lines,
      'Product2Id',
      'Product2',
      'Family'
    );

    Assert.areEqual(1, assets.size());
    Assert.areEqual(lines[0].Id, assets[0].linhaId);
    Assert.areEqual(one.Product2Id, assets[0].ativoId);
    Assert.areEqual('Produto Foto Um', assets[0].ativoNome);
    Assert.isNull(assets[0].estado);
  }

  @IsTest
  static void shouldKeepALineWithoutAsset_WhenTheLookupIsEmpty() {
    Opportunity deal = deal();
    insert new OpportunityLineItem(
      OpportunityId = deal.Id,
      PricebookEntryId = entry('Produto Foto Um').Id,
      Quantity = 1,
      UnitPrice = 100
    );
    List<OpportunityLineItem> lines = [
      SELECT Id, Description
      FROM OpportunityLineItem
      WHERE OpportunityId = :deal.Id
    ];

    List<LOBA_PR_Resultado.AtivoLinha> assets = LOBA_PR_ResultadoFoto.assetsOf(
      lines,
      'Description',
      null,
      null
    );

    Assert.areEqual(1, assets.size());
    Assert.isNull(assets[0].ativoId);
  }

  @IsTest
  static void shouldReadTheOrdersNumbersAndStates_WhenRowsAreGiven() {
    String payload =
      '[{"attributes":{"type":"Order"},"Id":"801000000000001AAA","OrderNumber":"00000100","Status":"Draft"},' +
      '{"attributes":{"type":"Order"},"Id":"801000000000002AAA","OrderNumber":"00000101"}]';
    List<SObject> rows = (List<SObject>) JSON.deserialize(
      payload,
      List<SObject>.class
    );

    List<LOBA_PR_Resultado.EncomendaFoto> orders = LOBA_PR_ResultadoFoto.ordersOf(
      rows
    );

    Assert.areEqual(2, orders.size());
    Assert.areEqual('00000100', orders[0].numero);
    Assert.areEqual('Draft', orders[0].estado);
    Assert.isNull(orders[1].estado);
  }

  @IsTest
  static void shouldBuildTheLineQuery_WhenAnAssetLookupIsGiven() {
    String soql = LOBA_PR_ResultadoFoto.lineQuery(
      'Ativo__c',
      'Ativo__r',
      'Estado__c'
    );

    Assert.isTrue(soql.contains('Ativo__c'));
    Assert.isTrue(soql.contains('Ativo__r.Name'));
    Assert.isTrue(soql.contains('Ativo__r.Estado__c'));
    Assert.isTrue(soql.contains('FROM OpportunityLineItem'));
    Assert.isFalse(
      LOBA_PR_ResultadoFoto.lineQuery(null, null, null).contains('__')
    );
  }

  @IsTest
  static void shouldAcceptALookupToTheTargetObject_WhenItExistsAndIsReadable() {
    // Product2Id stands for the org's lookup to an Asset, Product2 for the Asset object.
    Schema.DescribeFieldResult lookup = LOBA_PR_ResultadoFoto.usableLookup(
      ' Product2Id ',
      Product2.SObjectType
    );

    Assert.areEqual('Product2Id', lookup.getName());
    Assert.areEqual('Product2', lookup.getRelationshipName());
    Assert.isNull(
      LOBA_PR_ResultadoFoto.usableLookup('Product2Id', Account.SObjectType)
    );
    Assert.isNull(LOBA_PR_ResultadoFoto.usableLookup('', Product2.SObjectType));
  }

  @IsTest
  static void shouldAcceptAStateFieldOfTheObject_WhenItExistsAndIsReadable() {
    Assert.areEqual(
      'Family',
      LOBA_PR_ResultadoFoto.usableState('family', Schema.SObjectType.Product2)
    );
    Assert.isNull(
      LOBA_PR_ResultadoFoto.usableState(
        'Nao_Existe__c',
        Schema.SObjectType.Product2
      )
    );
    Assert.isNull(
      LOBA_PR_ResultadoFoto.usableState(null, Schema.SObjectType.Product2)
    );
  }

  @IsTest
  static void shouldPutLinesAndAssetsOnThePicture_WhenTheLookupIsGiven() {
    Opportunity deal = deal();
    PricebookEntry one = entry('Produto Foto Um');
    insert new List<OpportunityLineItem>{
      new OpportunityLineItem(
        OpportunityId = deal.Id,
        PricebookEntryId = one.Id,
        Quantity = 2,
        UnitPrice = 100
      ),
      new OpportunityLineItem(
        OpportunityId = deal.Id,
        PricebookEntryId = one.Id,
        Quantity = 1,
        UnitPrice = 100
      )
    };
    Id dealId = deal.Id;
    List<SObject> lines = Database.queryWithBinds(
      LOBA_PR_ResultadoFoto.lineQuery('Product2Id', 'Product2', 'Family'),
      new Map<String, Object>{ 'dealId' => dealId },
      AccessLevel.USER_MODE
    );
    LOBA_PR_Resultado.Foto foto = new LOBA_PR_Resultado.Foto();

    LOBA_PR_ResultadoFoto.applyLines(
      foto,
      lines,
      'Product2Id',
      'Product2',
      'Family'
    );

    Assert.isTrue(foto.linhasVisiveis);
    Assert.areEqual(2, foto.linhasNumero);
    Assert.areEqual(3, foto.quantidades.get(one.Product2Id));
    Assert.isTrue(foto.ativosLidos);
    Assert.areEqual('Family', foto.estadoCampo);
    Assert.areEqual(2, foto.ativos.size());
    Assert.areEqual('Produto Foto Um', foto.ativos[0].ativoNome);
  }

  @IsTest
  static void shouldNotReadAssets_WhenNoLookupIsGivenToApplyLines() {
    LOBA_PR_Resultado.Foto foto = new LOBA_PR_Resultado.Foto();

    LOBA_PR_ResultadoFoto.applyLines(
      foto,
      new List<SObject>(),
      null,
      null,
      null
    );

    Assert.isTrue(foto.linhasVisiveis);
    Assert.isFalse(foto.ativosLidos);
  }

  @IsTest
  static void shouldReadAYesFromABoxANumberOrAText_WhenTheFieldStandsForApproval() {
    Assert.isTrue(LOBA_PR_ResultadoFoto.isYes(true));
    Assert.isFalse(LOBA_PR_ResultadoFoto.isYes(false));
    Assert.isTrue(LOBA_PR_ResultadoFoto.isYes(2.5));
    Assert.isFalse(LOBA_PR_ResultadoFoto.isYes(0));
    Assert.isTrue(LOBA_PR_ResultadoFoto.isYes('Sim'));
    Assert.isFalse(LOBA_PR_ResultadoFoto.isYes('Não'));
    Assert.isFalse(LOBA_PR_ResultadoFoto.isYes('  '));
    Assert.isFalse(LOBA_PR_ResultadoFoto.isYes(null));
  }

  @IsTest
  static void shouldGiveTheOrderStatusLabel_WhenTheOrgHasOrders() {
    Assert.areEqual('Draft', LOBA_PR_ResultadoFoto.orderStateLabel('Draft'));
    Assert.areEqual(
      'Valor Sem Lista',
      LOBA_PR_ResultadoFoto.orderStateLabel('Valor Sem Lista')
    );
  }

  private static Opportunity deal() {
    return [
      SELECT Id, StageName, CloseDate, Amount, TotalOpportunityQuantity
      FROM Opportunity
      WHERE Name = 'Negocio Foto'
    ];
  }

  private static PricebookEntry entry(String productName) {
    return [
      SELECT Id, UnitPrice, Product2Id
      FROM PricebookEntry
      WHERE
        Product2.Name = :productName
        AND Pricebook2Id = :Test.getStandardPricebookId()
    ];
  }
}
