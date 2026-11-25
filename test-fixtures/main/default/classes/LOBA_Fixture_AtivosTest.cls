/**
 * Tests of LOBA_PR_AtivosNegocio on real records, in a scratch org that has the fixture fields: the deal line's lookup to an
 * asset (OpportunityLineItem.LOBA_Fixture_Ativo__c) and the asset's state (Asset.LOBA_Fixture_Estado__c), named through the
 * config overrides as a client's org would name its own. Never packaged. Needs the permission set LOBA_Fixture_Ativos
 * assigned to the running user (sf org assign permset --name LOBA_Fixture_Ativos).
 */
@IsTest
private class LOBA_Fixture_AtivosTest {
  private static final String DEAL = 'Negocio Fixture Ativos';
  private static final String PRODUCT_A = 'Produto Fixture A';
  private static final String PRODUCT_B = 'Produto Fixture B';
  private static final String LOOKUP = 'LOBA_Fixture_Ativo__c';
  private static final String STATE = 'LOBA_Fixture_Estado__c';

  @TestSetup
  static void makeData() {
    Account client = LOBA_PR_TestData.createAccount('Cliente Fixture Ativos');
    Opportunity deal = LOBA_PR_TestData.createDeal(client.Id, DEAL);
    PricebookEntry entryA = LOBA_PR_TestData.createProduct(PRODUCT_A, 100);
    PricebookEntry entryB = LOBA_PR_TestData.createProduct(PRODUCT_B, 250);
    List<Asset> assets = new List<Asset>{
      asset('AB-12', 'SN-111', client.Id, entryA.Product2Id, 'reservado'),
      asset('CD-34', 'SN-222', client.Id, entryA.Product2Id, 'livre'),
      asset('GH-78', 'SN-444', client.Id, entryA.Product2Id, 'vendido'),
      asset('EF-56', 'SN-333', client.Id, entryB.Product2Id, 'livre')
    };
    insert assets;
    OpportunityLineItem first = line(deal.Id, entryA.Id, 2, 100);
    first.put(LOOKUP, assets[0].Id);
    insert new List<OpportunityLineItem>{
      first,
      line(deal.Id, entryB.Id, 1, 250)
    };
  }

  private static Asset asset(
    String name,
    String serial,
    Id accountId,
    Id productId,
    String stateValue
  ) {
    Asset asset = new Asset(
      Name = name,
      SerialNumber = serial,
      AccountId = accountId,
      Product2Id = productId
    );
    asset.put(STATE, stateValue);
    return asset;
  }

  private static OpportunityLineItem line(
    Id dealId,
    Id entryId,
    Decimal quantity,
    Decimal price
  ) {
    return new OpportunityLineItem(
      OpportunityId = dealId,
      PricebookEntryId = entryId,
      Quantity = quantity,
      UnitPrice = price
    );
  }

  private static void configure() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.LINE_ASSET_FIELD, LOOKUP);
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.ASSET_STATE_FIELD, STATE);
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.ASSET_EXTRA_FIELDS,
      'SerialNumber'
    );
  }

  private static LOBA_PR_AtivosNegocio.Response call(
    String mode,
    String line,
    String asset,
    String token
  ) {
    LOBA_PR_AtivosNegocio.Request request = new LOBA_PR_AtivosNegocio.Request();
    request.modo = mode;
    request.oportunidade = mode == 'gravar' ? null : DEAL;
    request.linha = line;
    request.ativo = asset;
    request.pedido = token;
    return LOBA_PR_AtivosNegocio.ativos(
        new List<LOBA_PR_AtivosNegocio.Request>{ request }
      )
      .get(0);
  }

  private static String reviewToken(String line, String asset) {
    LOBA_PR_AtivosNegocio.Response review = call('rever', line, asset, null);
    Assert.isTrue(review.sucesso, '' + review.erro);
    Assert.isNotNull(review.pedido);
    return review.pedido;
  }

  /** The asset on each line of the deal, by the line's product: «AB-12», or null for a line without one. */
  private static Map<String, String> assetsByProduct() {
    Map<String, String> held = new Map<String, String>();
    for (
      OpportunityLineItem line : Database.query(
        'SELECT Product2.Name, ' +
          LOOKUP +
          ', LOBA_Fixture_Ativo__r.Name FROM OpportunityLineItem WHERE Opportunity.Name = :DEAL'
      )
    ) {
      held.put(
        line.Product2.Name,
        line.get(LOOKUP) == null
          ? null
          : (String) line.getSObject('LOBA_Fixture_Ativo__r').get('Name')
      );
    }
    return held;
  }

  @IsTest
  static void shouldShowEachLineWithItsAssetItsStateAndItsFields_WhenSeeing() {
    configure();

    LOBA_PR_AtivosNegocio.Response response = call('ver', null, null, null);

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(
      response.resumo.contains(
        '1. ' + PRODUCT_A + ' × 2: AB-12 (Reservado; Serial Number: SN-111)'
      ),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains(
        '2. ' +
          PRODUCT_B +
          ' × 1: ' +
          System.Label.LOBA_PR_AtivosNegocio_SemAtivo
      ),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_AtivosNegocio_VerContagem,
          new List<String>{ '1 Reservado, 1 sem ativo' }
        )
      ),
      response.resumo
    );
    Assert.areEqual(1, response.registos.size());
    Assert.areEqual('AB-12', response.registos[0].Name);
  }

  @IsTest
  static void shouldSwapTheAssetAndSayWhatTheOrgDid_WhenTheReviewIsSaved() {
    configure();
    LOBA_PR_AtivosNegocio.Response review = call('rever', '1', 'cd 34', null);

    Assert.isTrue(review.sucesso, '' + review.erro);
    Assert.isTrue(
      review.resumo.contains(
        String.format(
          System.Label.LOBA_PR_AtivosNegocio_PrevAgora,
          new List<String>{ 'AB-12 (Reservado; Serial Number: SN-111)' }
        )
      ),
      review.resumo
    );
    Assert.isTrue(
      review.resumo.contains(
        String.format(
          System.Label.LOBA_PR_AtivosNegocio_PrevNovo,
          new List<String>{ 'CD-34 (Livre)' }
        )
      ),
      review.resumo
    );
    Assert.areEqual(
      'AB-12',
      assetsByProduct().get(PRODUCT_A),
      'The review writes nothing'
    );

    LOBA_PR_AtivosNegocio.Response response = call(
      'gravar',
      null,
      null,
      review.pedido
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.areEqual('CD-34', assetsByProduct().get(PRODUCT_A));
    Assert.isTrue(
      response.resumo.startsWith(
        String.format(
          System.Label.LOBA_PR_AtivosNegocio_Gravado,
          new List<String>{
            '1',
            PRODUCT_A,
            'CD-34 (Livre; Serial Number: SN-222)'
          }
        )
      ),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_Resultado_Ativos,
          new List<String>{ '1 Livre, 1 sem ativo' }
        )
      ),
      response.resumo
    );
    Assert.areEqual('CD-34', response.registos[0].Name);
    Assert.areEqual('', response.pedido);
    LOBA_PR_AtivosNegocio.Response again = call('ver', null, null, null);
    Assert.isTrue(
      again.resumo.contains('1. ' + PRODUCT_A + ' × 2: CD-34 (Livre'),
      again.resumo
    );
  }

  @IsTest
  static void shouldGiveAnAssetToALineWithout_WhenTheReviewIsSaved() {
    configure();
    LOBA_PR_AtivosNegocio.Response review = call(
      'rever',
      PRODUCT_B,
      'EF-56',
      null
    );

    Assert.isTrue(review.sucesso, '' + review.erro);
    Assert.isTrue(
      review.resumo.contains(
        System.Label.LOBA_PR_AtivosNegocio_PrevAgoraNenhum
      ),
      review.resumo
    );

    LOBA_PR_AtivosNegocio.Response response = call(
      'gravar',
      null,
      null,
      review.pedido
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.areEqual('EF-56', assetsByProduct().get(PRODUCT_B));
  }

  @IsTest
  static void shouldNotSaveTheFirstReview_WhenAnotherSwapWasSavedAfterIt() {
    configure();
    String stale = reviewToken('1', 'CD-34');
    String newer = reviewToken('1', 'GH-78');
    Assert.isTrue(call('gravar', null, null, newer).sucesso);

    LOBA_PR_AtivosNegocio.Response response = call('gravar', null, null, stale);

    Assert.isFalse(response.sucesso);
    Assert.isTrue(
      response.erro == LOBA_PR_Pedido.ERROR_CHANGED ||
        response.erro == System.Label.LOBA_PR_AtivosNegocio_LinhaMudou,
      response.erro
    );
    Assert.areEqual('GH-78', assetsByProduct().get(PRODUCT_A));
  }

  @IsTest
  static void shouldNotFindTheAsset_WhenItIsOfAnotherProduct() {
    configure();

    LOBA_PR_AtivosNegocio.Response response = call('rever', '1', 'EF-56', null);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_AtivosNegocio_AtivoNenhum,
        new List<String>{ PRODUCT_A, 'EF-56' }
      ),
      response.erro
    );
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldAskWhichAsset_WhenNoneWasNamed() {
    configure();

    LOBA_PR_AtivosNegocio.Response response = call('rever', '1', null, null);

    Assert.isFalse(response.sucesso);
    Assert.isTrue(response.erro.contains('CD-34 (Livre)'), response.erro);
    Assert.isTrue(response.erro.contains('GH-78 (Vendido)'), response.erro);
    Assert.areEqual(3, response.registos.size());
  }

  @IsTest
  static void shouldSayTheLineAlreadyHoldsTheAsset_WhenItIsTheSame() {
    configure();

    LOBA_PR_AtivosNegocio.Response response = call('rever', '1', 'AB-12', null);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_AtivosNegocio_MesmoAtivo,
        new List<String>{ '1', 'AB-12 (Reservado)' }
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldNotChangeAnything_WhenTheDealWasClosedSinceTheReview() {
    configure();
    String token = reviewToken('1', 'CD-34');
    update new Opportunity(
      Id = [SELECT Id FROM Opportunity WHERE Name = :DEAL]
      .Id,
      StageName = LOBA_AC_Config.get(LOBA_AC_Config.STAGE_WON)
    );

    LOBA_PR_AtivosNegocio.Response response = call('gravar', null, null, token);

    Assert.isFalse(response.sucesso);
    Assert.isTrue(response.erro.contains(DEAL), response.erro);
    Assert.areEqual('AB-12', assetsByProduct().get(PRODUCT_A));
  }

  @IsTest
  static void shouldShowButNotSwap_WhenTheDealIsClosed() {
    configure();
    Id dealId = [SELECT Id FROM Opportunity WHERE Name = :DEAL].Id;
    update new Opportunity(
      Id = dealId,
      StageName = LOBA_AC_Config.get(LOBA_AC_Config.STAGE_WON)
    );
    LOBA_PR_AtivosNegocio.Request request = new LOBA_PR_AtivosNegocio.Request();
    request.modo = 'ver';
    request.oportunidade = String.valueOf(dealId);

    LOBA_PR_AtivosNegocio.Response seen = LOBA_PR_AtivosNegocio.ativos(
        new List<LOBA_PR_AtivosNegocio.Request>{ request }
      )
      .get(0);
    request.modo = 'rever';
    request.linha = '1';
    request.ativo = 'CD-34';
    LOBA_PR_AtivosNegocio.Response reviewed = LOBA_PR_AtivosNegocio.ativos(
        new List<LOBA_PR_AtivosNegocio.Request>{ request }
      )
      .get(0);

    Assert.isTrue(seen.sucesso, '' + seen.erro);
    Assert.isTrue(seen.resumo.contains('AB-12'));
    Assert.isFalse(reviewed.sucesso);
    Assert.isTrue(
      reviewed.erro.startsWith(
        System.Label.LOBA_PR_Geral_NegocioFechado.substringBefore('{0}')
      ),
      reviewed.erro
    );
  }

  @IsTest
  static void shouldSwapAsTheRep_WhenTheRepHasTheFieldPermissions() {
    configure();
    User rep = LOBA_PR_TestData.createRep();
    insert new PermissionSetAssignment(
      AssigneeId = rep.Id,
      PermissionSetId = [
        SELECT Id
        FROM PermissionSet
        WHERE Name = 'LOBA_Fixture_Ativos'
      ]
      .Id
    );

    LOBA_PR_AtivosNegocio.Response response;
    System.runAs(rep) {
      LOBA_PR_AtivosNegocio.Response review = call('rever', '1', 'CD-34', null);
      Assert.isTrue(review.sucesso, '' + review.erro);
      Assert.isTrue(
        review.resumo.contains(
          System.Label.LOBA_PR_NegocioAlvo_DeOutro.substringBefore('{0}')
        ),
        review.resumo
      );
      response = call('gravar', null, null, review.pedido);
    }

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.areEqual('CD-34', assetsByProduct().get(PRODUCT_A));
  }

  @IsTest
  static void shouldSayTheOrgKeepsNoAssets_WhenTheUserCannotReadTheLookup() {
    configure();
    User rep = LOBA_PR_TestData.createRep();

    LOBA_PR_AtivosNegocio.Response response;
    System.runAs(rep) {
      response = call('ver', null, null, null);
    }

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      System.Label.LOBA_PR_AtivosNegocio_SemAtivos,
      response.erro
    );
  }
}
