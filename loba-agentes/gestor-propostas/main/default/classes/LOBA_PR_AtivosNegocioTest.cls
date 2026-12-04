/**
 * Tests of LOBA_PR_AtivosNegocio in an org that keeps no asset on its deal lines: the three «not configured» answers, and the
 * action's own path (see and review; the save refusals are in LOBA_PR_AtivosNegocioGravarTest) with settings built by hand, where the line's product stands in for its
 * asset. The swap itself, on a real lookup to Asset, is tested in LOBA_Fixture_AtivosTest (scratch org, fixtures deployed).
 */
@IsTest
private class LOBA_PR_AtivosNegocioTest {
  @TestSetup
  static void makeData() {
    LOBA_PR_AtivosNegocioTestHelp.setup();
  }

  private static LOBA_PR_AtivosNegocio.Response review(
    String line,
    String asset
  ) {
    return LOBA_PR_AtivosNegocioTestHelp.run(
      LOBA_PR_AtivosNegocioTestHelp.request(
        'rever',
        LOBA_PR_AtivosNegocioTestHelp.DEAL,
        line,
        asset
      ),
      LOBA_PR_AtivosNegocioTestHelp.config()
    );
  }

  // ─── An org without assets on its lines ──────────────────────────────

  @IsTest
  static void shouldSayTheOrgKeepsNoAssets_WhenSeeing() {
    LOBA_PR_AtivosNegocio.Response response = LOBA_PR_AtivosNegocioTestHelp.invoke(
      LOBA_PR_AtivosNegocioTestHelp.request(
        'ver',
        LOBA_PR_AtivosNegocioTestHelp.DEAL,
        null,
        null
      )
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      System.Label.LOBA_PR_AtivosNegocio_SemAtivos,
      response.erro
    );
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldSayTheOrgKeepsNoAssets_WhenReviewing() {
    LOBA_PR_AtivosNegocio.Response response = LOBA_PR_AtivosNegocioTestHelp.invoke(
      LOBA_PR_AtivosNegocioTestHelp.request(
        'rever',
        LOBA_PR_AtivosNegocioTestHelp.DEAL,
        '1',
        'AB-12'
      )
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      System.Label.LOBA_PR_AtivosNegocio_SemAtivos,
      response.erro
    );
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldSayTheOrgKeepsNoAssets_WhenSaving() {
    LOBA_PR_AtivosNegocio.Request request = LOBA_PR_AtivosNegocioTestHelp.request(
      'gravar',
      null,
      null,
      null
    );
    request.pedido = 'qualquer coisa';

    LOBA_PR_AtivosNegocio.Response response = LOBA_PR_AtivosNegocioTestHelp.invoke(
      request
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      System.Label.LOBA_PR_AtivosNegocio_SemAtivos,
      response.erro
    );
  }

  @IsTest
  static void shouldSayTheOrgKeepsNoAssets_WhenTheSettingNamesAFieldThatIsNotALookupToAsset() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.LINE_ASSET_FIELD, 'Product2Id');

    Assert.isNull(LOBA_PR_AtivosNegocioLeitura.carregar());
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.LINE_ASSET_FIELD,
      'Campo_Que_Nao_Existe__c'
    );
    Assert.isNull(LOBA_PR_AtivosNegocioLeitura.carregar());
  }

  @IsTest
  static void shouldRefuse_WhenTheModeIsUnknown() {
    LOBA_PR_AtivosNegocio.Response response = LOBA_PR_AtivosNegocioTestHelp.invoke(
      LOBA_PR_AtivosNegocioTestHelp.request('apagar', null, null, null)
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      System.Label.LOBA_PR_AtivosNegocio_ModoInvalido,
      response.erro
    );
  }

  @IsTest
  static void shouldRefuseTheSecondRequest_WhenTwoComeInOneCall() {
    List<LOBA_PR_AtivosNegocio.Response> responses = LOBA_PR_AtivosNegocio.ativos(
      new List<LOBA_PR_AtivosNegocio.Request>{
        LOBA_PR_AtivosNegocioTestHelp.request('ver', null, null, null),
        LOBA_PR_AtivosNegocioTestHelp.request('ver', null, null, null)
      }
    );

    Assert.areEqual(System.Label.LOBA_PR_Geral_UmaDeCadaVez, responses[1].erro);
  }

  // ─── See ─────────────────────────────────────────────────────────────

  @IsTest
  static void shouldShowEachLineWithItsAssetAndTheCount_WhenSeeing() {
    LOBA_PR_AtivosNegocio.Response response = LOBA_PR_AtivosNegocioTestHelp.run(
      LOBA_PR_AtivosNegocioTestHelp.request(
        null,
        LOBA_PR_AtivosNegocioTestHelp.DEAL,
        null,
        null
      ),
      LOBA_PR_AtivosNegocioTestHelp.config()
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(
      response.resumo.startsWith(
        String.format(
          System.Label.LOBA_PR_AtivosNegocio_Negocio,
          new List<String>{
            LOBA_PR_AtivosNegocioTestHelp.DEAL,
            'Cliente Ativos Teste'
          }
        )
      ),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains(
        '1. ' +
          LOBA_PR_AtivosNegocioTestHelp.PRODUCT_A +
          ' × 2: ' +
          LOBA_PR_AtivosNegocioTestHelp.PRODUCT_A +
          ' (Em stock; Product Code: PA-1)'
      ),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains(
        '2. ' +
          LOBA_PR_AtivosNegocioTestHelp.PRODUCT_B +
          ' × 1: ' +
          LOBA_PR_AtivosNegocioTestHelp.PRODUCT_B
      ),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_AtivosNegocio_VerContagem,
          new List<String>{ '1 Em stock, 1 com ativo' }
        )
      ),
      response.resumo
    );
    // The line's «asset» is its product here, which is no asset: no card for it.
    Assert.areEqual(0, response.registos.size());
  }

  @IsTest
  static void shouldSeeAClosedDeal_WhenGivenItsId() {
    Opportunity deal = LOBA_PR_AtivosNegocioTestHelp.deal(
      LOBA_PR_AtivosNegocioTestHelp.DEAL
    );
    update new Opportunity(
      Id = deal.Id,
      StageName = LOBA_AC_Config.get(LOBA_AC_Config.STAGE_WON)
    );

    LOBA_PR_AtivosNegocio.Response response = LOBA_PR_AtivosNegocioTestHelp.run(
      LOBA_PR_AtivosNegocioTestHelp.request(
        'ver',
        String.valueOf(deal.Id),
        null,
        null
      ),
      LOBA_PR_AtivosNegocioTestHelp.config()
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(
      response.resumo.contains(LOBA_PR_AtivosNegocioTestHelp.PRODUCT_A)
    );
  }

  @IsTest
  static void shouldSayTheDealHasNoLines_WhenItHasNone() {
    Account client = [SELECT Id FROM Account LIMIT 1];
    Opportunity empty = LOBA_PR_TestData.createDeal(
      client.Id,
      'Negocio Ativos Vazio'
    );

    LOBA_PR_AtivosNegocio.Response response = LOBA_PR_AtivosNegocioTestHelp.run(
      LOBA_PR_AtivosNegocioTestHelp.request('ver', empty.Name, null, null),
      LOBA_PR_AtivosNegocioTestHelp.config()
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_AtivosNegocio_SemLinhas,
          new List<String>{ empty.Name }
        )
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldListCandidates_WhenTheDealsNameFitsSeveral() {
    Account client = [SELECT Id FROM Account LIMIT 1];
    LOBA_PR_TestData.createDeal(client.Id, 'Gemeo Um Ativos');
    LOBA_PR_TestData.createDeal(client.Id, 'Gemeo Dois Ativos');

    LOBA_PR_AtivosNegocio.Response response = LOBA_PR_AtivosNegocioTestHelp.run(
      LOBA_PR_AtivosNegocioTestHelp.request('ver', 'Gemeo', null, null),
      LOBA_PR_AtivosNegocioTestHelp.config()
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(System.Label.LOBA_PR_NegocioAlvo_Varios, response.erro);
    Assert.isTrue(response.candidatos.contains('Gemeo Um Ativos'));
  }

  // ─── Review ──────────────────────────────────────────────────────────

  @IsTest
  static void shouldShowTheSwapAndWriteNothing_WhenTheLineAndTheAssetAreClear() {
    LOBA_PR_AtivosNegocio.Response response = review('1', 'ab 12');

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isNotNull(response.pedido);
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_AtivosNegocio_PrevLinha,
          new List<String>{ '1', LOBA_PR_AtivosNegocioTestHelp.PRODUCT_A, '2' }
        )
      ),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_AtivosNegocio_PrevNovo,
          new List<String>{ 'AB-12 (Reservado)' }
        )
      ),
      response.resumo
    );
    Assert.isTrue(response.resumo.contains('Product Code: PA-1'));
    Assert.isTrue(
      response.resumo.endsWith(System.Label.LOBA_PR_AtivosNegocio_PrevOk)
    );
    Assert.areEqual(1, response.registos.size());
    Assert.areEqual(
      2,
      [
        SELECT COUNT()
        FROM OpportunityLineItem
        WHERE Opportunity.Name = :LOBA_PR_AtivosNegocioTestHelp.DEAL
      ]
    );
  }

  @IsTest
  static void shouldAskWhichLine_WhenTheDealHasSeveralAndNoneWasNamed() {
    LOBA_PR_AtivosNegocio.Response response = review(null, 'AB-12');

    Assert.isFalse(response.sucesso);
    Assert.isTrue(
      response.erro.startsWith(
        System.Label.LOBA_PR_AtivosNegocio_LinhaPedir.substringBefore('{0}')
      ),
      response.erro
    );
    Assert.isTrue(
      response.erro.contains(LOBA_PR_AtivosNegocioTestHelp.PRODUCT_B)
    );
    Assert.isNull(response.pedido);
  }

  @IsTest
  static void shouldAskWhichAsset_WhenSeveralFit() {
    LOBA_PR_AtivosNegocio.Response response = review('1', 'sn');

    Assert.isFalse(response.sucesso);
    Assert.isTrue(response.erro.contains('AB-12'), response.erro);
    Assert.isTrue(response.erro.contains('CD-34'), response.erro);
    Assert.areEqual('AB-12 (Reservado)\nCD-34', response.candidatos);
    Assert.areEqual(2, response.registos.size());
    Assert.isNull(response.pedido);
  }

  @IsTest
  static void shouldRefuse_WhenTheAssetIsOfAnotherProduct() {
    LOBA_PR_AtivosNegocio.Response response = review('1', 'EF-56');

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_AtivosNegocio_AtivoNenhum,
        new List<String>{ LOBA_PR_AtivosNegocioTestHelp.PRODUCT_A, 'EF-56' }
      ),
      response.erro
    );
    Assert.isNull(response.pedido);
  }

  @IsTest
  static void shouldRefuse_WhenTheDealIsClosed() {
    Opportunity deal = LOBA_PR_AtivosNegocioTestHelp.deal(
      LOBA_PR_AtivosNegocioTestHelp.DEAL
    );
    update new Opportunity(
      Id = deal.Id,
      StageName = LOBA_AC_Config.get(LOBA_AC_Config.STAGE_LOST)
    );

    LOBA_PR_AtivosNegocio.Response response = LOBA_PR_AtivosNegocioTestHelp.run(
      LOBA_PR_AtivosNegocioTestHelp.request(
        'rever',
        String.valueOf(deal.Id),
        '1',
        'AB-12'
      ),
      LOBA_PR_AtivosNegocioTestHelp.config()
    );

    Assert.isFalse(response.sucesso);
    Assert.isTrue(
      response.erro.startsWith(
        System.Label.LOBA_PR_Geral_NegocioFechado.substringBefore('{0}')
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldRefuse_WhenTheUserCannotChangeTheLookup() {
    LOBA_PR_AtivosNegocioLeitura.Config config = LOBA_PR_AtivosNegocioTestHelp.config();
    config.editavel = false;

    LOBA_PR_AtivosNegocio.Response response = LOBA_PR_AtivosNegocioTestHelp.run(
      LOBA_PR_AtivosNegocioTestHelp.request(
        'rever',
        LOBA_PR_AtivosNegocioTestHelp.DEAL,
        '1',
        'AB-12'
      ),
      config
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      System.Label.LOBA_PR_AtivosNegocio_NaoPodesMudar,
      response.erro
    );
  }

  @IsTest
  static void shouldRefuse_WhenTheDealIsNotFound() {
    LOBA_PR_AtivosNegocio.Response response = LOBA_PR_AtivosNegocioTestHelp.run(
      LOBA_PR_AtivosNegocioTestHelp.request(
        'rever',
        'Negocio que nao existe',
        '1',
        'AB-12'
      ),
      LOBA_PR_AtivosNegocioTestHelp.config()
    );

    Assert.isFalse(response.sucesso);
    Assert.isNull(response.pedido);
  }

  @IsTest
  static void shouldTellWhoseTheDealIs_WhenARepReviewsAnotherUsersDeal() {
    Opportunity deal = LOBA_PR_AtivosNegocioTestHelp.deal(
      LOBA_PR_AtivosNegocioTestHelp.DEAL
    );
    User rep = LOBA_PR_TestData.createRep();
    LOBA_PR_AtivosNegocioLeitura.Config config = LOBA_PR_AtivosNegocioTestHelp.config();

    LOBA_PR_AtivosNegocio.Response response;
    System.runAs(rep) {
      response = LOBA_PR_AtivosNegocioTestHelp.run(
        LOBA_PR_AtivosNegocioTestHelp.request(
          'rever',
          String.valueOf(deal.Id),
          '1',
          'AB-12'
        ),
        config
      );
    }

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(
      response.resumo.contains(
        System.Label.LOBA_PR_NegocioAlvo_DeOutro.substringBefore('{0}')
      ),
      response.resumo
    );
  }
}
