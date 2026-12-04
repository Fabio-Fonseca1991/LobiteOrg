/**
 * Tests of LOBA_PR_AtualizarNegocio, the save («gravar»): it reads only the token, re-checks the deal, updates it once as
 * the user and leaves nothing written when the org refuses. The review is tested in LOBA_PR_AtualizarNegocioTest.
 */
@IsTest
private class LOBA_PR_AtualizarNegocioGravarTest {
  @TestSetup
  static void makeData() {
    LOBA_PR_AtualizarNegocioTestHelp.setup();
  }

  private static Opportunity alfa() {
    return LOBA_PR_AtualizarNegocioTestHelp.deal(
      LOBA_PR_AtualizarNegocioTestHelp.DEAL
    );
  }

  private static LOBA_PR_AtualizarNegocioRegras.Etapa target() {
    return LOBA_PR_AtualizarNegocioTestHelp.openStageOtherThan(
      alfa().StageName
    );
  }

  private static String reviewToken(String stage, String fields) {
    return LOBA_PR_AtualizarNegocioTestHelp.token(
      LOBA_PR_AtualizarNegocioTestHelp.DEAL,
      stage,
      fields
    );
  }

  @IsTest
  static void shouldMoveTheStageAndWriteTheFields_WhenTheTokenIsValid() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.DEAL_WRITE_FIELDS, 'NextStep');
    LOBA_PR_AtualizarNegocioRegras.Etapa next = target();
    String token = reviewToken(next.rotulo, 'Next Step: ligar na segunda');

    LOBA_PR_AtualizarNegocio.Response response = LOBA_PR_AtualizarNegocioTestHelp.save(
      token
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Opportunity after = alfa();
    Assert.areEqual(next.valor, after.StageName);
    Assert.areEqual('ligar na segunda', after.NextStep);
    Assert.areEqual(after.Id, response.oportunidadeId);
    Assert.areEqual(after.Name, response.oportunidadeNome);
    Assert.areEqual(next.rotulo, response.etapa);
    Assert.areEqual(1, response.registos.size());
    Assert.areEqual(after.Id, response.registos[0].Id);
    Assert.areEqual(next.valor, response.registos[0].StageName);
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldSayWhatWasWrittenAndWhatTheOrgDid_WhenSaved() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.DEAL_WRITE_FIELDS, 'NextStep');
    Opportunity before = alfa();
    LOBA_PR_AtualizarNegocioRegras.Etapa next = target();
    String token = reviewToken(next.rotulo, 'Next Step: ligar na segunda');

    LOBA_PR_AtualizarNegocio.Response response = LOBA_PR_AtualizarNegocioTestHelp.save(
      token
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(
      response.resumo.startsWith(
        String.format(
          System.Label.LOBA_PR_AtualizarNegocio_Gravado,
          new List<String>{ before.Name }
        )
      ),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_AtualizarNegocio_GravadoCampos,
          new List<String>{ 'Next Step: ligar na segunda' }
        )
      ),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_Resultado_EtapaPassou,
          new List<String>{
            LOBA_AC_PicklistLabels.labelOf(
              Opportunity.StageName,
              before.StageName
            ),
            next.rotulo
          }
        )
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldWriteOnlyTheFields_WhenNoStageWasAsked() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.DEAL_WRITE_FIELDS, 'NextStep');
    Opportunity before = alfa();

    LOBA_PR_AtualizarNegocio.Response response = LOBA_PR_AtualizarNegocioTestHelp.save(
      reviewToken(null, 'Next Step: enviar planta')
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Opportunity after = alfa();
    Assert.areEqual(before.StageName, after.StageName);
    Assert.areEqual('enviar planta', after.NextStep);
  }

  @IsTest
  static void shouldCloseTheDealAndNotChangeItAgain_WhenTheStageIsTheWonOne() {
    String won = LOBA_AC_Config.get(LOBA_AC_Config.STAGE_WON);
    String token = reviewToken(won, null);

    LOBA_PR_AtualizarNegocio.Response response = LOBA_PR_AtualizarNegocioTestHelp.save(
      token
    );
    LOBA_PR_AtualizarNegocio.Response again = LOBA_PR_AtualizarNegocioTestHelp.save(
      token
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(alfa().IsClosed);
    Assert.isFalse(again.sucesso);
    Assert.isTrue(
      again.erro.startsWith(
        System.Label.LOBA_PR_Geral_NegocioFechado.substringBefore('{0}')
      ),
      again.erro
    );
  }

  @IsTest
  static void shouldNotSave_WhenThereIsNoToken() {
    LOBA_PR_AtualizarNegocio.Response response = LOBA_PR_AtualizarNegocioTestHelp.save(
      null
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_NONE, response.erro);
  }

  @IsTest
  static void shouldNotSave_WhenTheTokenIsForAnotherKindOfRequest() {
    Opportunity deal = alfa();
    String other = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.CRIAR,
      deal.Id,
      deal.SystemModstamp,
      new Map<String, Object>()
    );

    LOBA_PR_AtualizarNegocio.Response response = LOBA_PR_AtualizarNegocioTestHelp.save(
      other
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_OTHER_KIND, response.erro);
  }

  @IsTest
  static void shouldNotSave_WhenTheTokenWasPreviewedByAnotherUser() {
    String token = reviewToken(target().rotulo, null);
    User rep = LOBA_PR_TestData.createRep();

    LOBA_PR_AtualizarNegocio.Response response;
    System.runAs(rep) {
      response = LOBA_PR_AtualizarNegocioTestHelp.save(token);
    }

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_OTHER_USER, response.erro);
  }

  @IsTest
  static void shouldNotSave_WhenTheDealChangedSinceTheReview() {
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(
      reviewToken(target().rotulo, null)
    );
    String stale = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.NEGOCIO,
      parts.registo,
      parts.visto.addMinutes(-5),
      parts.carga
    );
    String before = alfa().StageName;

    LOBA_PR_AtualizarNegocio.Response response = LOBA_PR_AtualizarNegocioTestHelp.save(
      stale
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_CHANGED, response.erro);
    Assert.areEqual(before, alfa().StageName);
  }

  @IsTest
  static void shouldSayTheDealIsClosed_WhenItWasClosedSinceTheReview() {
    String token = reviewToken(target().rotulo, null);
    update new Opportunity(
      Id = alfa().Id,
      StageName = LOBA_AC_Config.get(LOBA_AC_Config.STAGE_LOST)
    );

    LOBA_PR_AtualizarNegocio.Response response = LOBA_PR_AtualizarNegocioTestHelp.save(
      token
    );

    Assert.isFalse(response.sucesso);
    Assert.isTrue(
      response.erro.contains(LOBA_PR_AtualizarNegocioTestHelp.DEAL),
      response.erro
    );
    Assert.areNotEqual(LOBA_PR_Pedido.ERROR_CHANGED, response.erro);
  }

  @IsTest
  static void shouldAnswerWithTheOrgsMessageAndLeaveNothing_WhenTheOrgRefusesTheSave() {
    Opportunity deal = alfa();
    String refused = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.NEGOCIO,
      deal.Id,
      deal.SystemModstamp,
      new Map<String, Object>{
        LOBA_PR_AtualizarNegocio.KEY_STAGE => target().valor,
        LOBA_PR_AtualizarNegocio.KEY_FIELDS => new Map<String, Object>{
          'NextStep' => 'x'.repeat(300)
        }
      }
    );

    LOBA_PR_AtualizarNegocio.Response response = LOBA_PR_AtualizarNegocioTestHelp.save(
      refused
    );

    Assert.isFalse(response.sucesso);
    Assert.isFalse(String.isBlank(response.erro));
    Assert.isNull(response.registos);
    Opportunity after = alfa();
    Assert.areEqual(deal.StageName, after.StageName);
    Assert.isNull(after.NextStep);
  }

  @IsTest
  static void shouldSaveAsTheRep_WhenARepSavesHisReview() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.DEAL_WRITE_FIELDS, 'NextStep');
    User rep = LOBA_PR_TestData.createRep();
    Opportunity deal = alfa();
    LOBA_PR_AtualizarNegocioRegras.Etapa next = target();

    LOBA_PR_AtualizarNegocio.Response review;
    LOBA_PR_AtualizarNegocio.Response response;
    System.runAs(rep) {
      review = LOBA_PR_AtualizarNegocioTestHelp.review(
        String.valueOf(deal.Id),
        next.rotulo,
        'Next Step: visita marcada'
      );
      Assert.isTrue(review.sucesso, '' + review.erro);
      response = LOBA_PR_AtualizarNegocioTestHelp.save(review.pedido);
    }

    Assert.isTrue(response.sucesso, '' + response.erro);
    Opportunity after = alfa();
    Assert.areEqual(next.valor, after.StageName);
    Assert.areEqual('visita marcada', after.NextStep);
    Assert.areEqual(deal.OwnerId, after.OwnerId);
  }
}
