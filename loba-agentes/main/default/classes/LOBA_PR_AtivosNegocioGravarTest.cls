/**
 * Tests of LOBA_PR_AtivosNegocio, the save («gravar») and its refusals, with settings built by hand (the line's product
 * stands in for its asset, which the platform does not let a save change: a refusal without a fixture). The swap itself, on
 * a real lookup to Asset, is tested in LOBA_Fixture_AtivosTest (scratch org, fixtures deployed).
 */
@IsTest
private class LOBA_PR_AtivosNegocioGravarTest {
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

  // ─── Save, refusals ──────────────────────────────────────────────────

  private static LOBA_PR_AtivosNegocio.Response save(String token) {
    LOBA_PR_AtivosNegocio.Request request = LOBA_PR_AtivosNegocioTestHelp.request(
      'gravar',
      null,
      null,
      null
    );
    request.pedido = token;
    return LOBA_PR_AtivosNegocioTestHelp.run(
      request,
      LOBA_PR_AtivosNegocioTestHelp.config()
    );
  }

  @IsTest
  static void shouldNotSave_WhenThereIsNoToken() {
    Assert.areEqual(LOBA_PR_Pedido.ERROR_NONE, save(null).erro);
  }

  @IsTest
  static void shouldNotSave_WhenTheTokenIsForAnotherKindOfRequest() {
    Opportunity deal = LOBA_PR_AtivosNegocioTestHelp.deal(
      LOBA_PR_AtivosNegocioTestHelp.DEAL
    );
    String other = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.NEGOCIO,
      deal.Id,
      deal.SystemModstamp,
      new Map<String, Object>()
    );

    Assert.areEqual(LOBA_PR_Pedido.ERROR_OTHER_KIND, save(other).erro);
  }

  @IsTest
  static void shouldNotSave_WhenTheTokenWasPreviewedByAnotherUser() {
    String token = review('1', 'AB-12').pedido;
    User rep = LOBA_PR_TestData.createRep();

    LOBA_PR_AtivosNegocio.Response response;
    System.runAs(rep) {
      response = save(token);
    }

    Assert.areEqual(LOBA_PR_Pedido.ERROR_OTHER_USER, response.erro);
  }

  @IsTest
  static void shouldNotSave_WhenTheDealChangedSinceTheReview() {
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(
      review('1', 'AB-12').pedido
    );
    String stale = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.VIATURA,
      parts.registo,
      parts.visto.addMinutes(-5),
      null,
      parts.carga,
      parts.visto2
    );

    Assert.areEqual(LOBA_PR_Pedido.ERROR_CHANGED, save(stale).erro);
  }

  @IsTest
  static void shouldNotSave_WhenTheLineHoldsAnotherAssetThanThePreviewSaw() {
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(
      review('1', 'AB-12').pedido
    );
    String other = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.VIATURA,
      parts.registo,
      parts.visto,
      null,
      parts.carga,
      String.valueOf(parts.carga.get(LOBA_PR_AtivosNegocio.KEY_LINE)) +
        '|' +
        parts.carga.get(LOBA_PR_AtivosNegocio.KEY_ASSET)
    );

    Assert.areEqual(
      System.Label.LOBA_PR_AtivosNegocio_LinhaMudou,
      save(other).erro
    );
  }

  @IsTest
  static void shouldSayTheDealIsClosed_WhenItWasClosedSinceTheReview() {
    String token = review('1', 'AB-12').pedido;
    update new Opportunity(
      Id = LOBA_PR_AtivosNegocioTestHelp.deal(
          LOBA_PR_AtivosNegocioTestHelp.DEAL
        )
        .Id,
      StageName = LOBA_AC_Config.get(LOBA_AC_Config.STAGE_LOST)
    );

    LOBA_PR_AtivosNegocio.Response response = save(token);

    Assert.isFalse(response.sucesso);
    Assert.isTrue(
      response.erro.contains(LOBA_PR_AtivosNegocioTestHelp.DEAL),
      response.erro
    );
    Assert.areNotEqual(LOBA_PR_Pedido.ERROR_CHANGED, response.erro);
  }

  @IsTest
  static void shouldAnswerWithTheOrgsMessageAndLeaveTheLineAsItWas_WhenTheOrgRefusesTheSave() {
    // Here the lookup is the line's product, which the platform does not let a save change: a refusal without a fixture.
    LOBA_PR_AtivosNegocio.Response response = save(review('1', 'AB-12').pedido);

    Assert.isFalse(response.sucesso);
    Assert.isFalse(String.isBlank(response.erro));
    Assert.isNull(response.registos);
    Assert.areEqual(
      1,
      [
        SELECT COUNT()
        FROM OpportunityLineItem
        WHERE
          Opportunity.Name = :LOBA_PR_AtivosNegocioTestHelp.DEAL
          AND Product2.Name = :LOBA_PR_AtivosNegocioTestHelp.PRODUCT_A
      ]
    );
  }
}
