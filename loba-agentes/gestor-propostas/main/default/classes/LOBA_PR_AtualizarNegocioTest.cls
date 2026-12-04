/**
 * Tests of LOBA_PR_AtualizarNegocio, the review («rever»): what it refuses, what it shows and that it writes nothing. The
 * save is tested in LOBA_PR_AtualizarNegocioGravarTest and the stage and field rules in LOBA_PR_AtualizarNegocioRegrasTest.
 * Standard objects only; the org's words come from LOBA_AC_Config overrides and the expected sentences from the Custom
 * Labels.
 */
@IsTest
private class LOBA_PR_AtualizarNegocioTest {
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

  private static LOBA_PR_AtualizarNegocio.Response review(
    String stage,
    String fields
  ) {
    return LOBA_PR_AtualizarNegocioTestHelp.review(
      LOBA_PR_AtualizarNegocioTestHelp.DEAL,
      stage,
      fields
    );
  }

  @IsTest
  static void shouldShowTheStageChangeAndWriteNothing_WhenTheStageIsNamedByItsLabel() {
    Opportunity before = alfa();
    LOBA_PR_AtualizarNegocioRegras.Etapa next = target();

    LOBA_PR_AtualizarNegocio.Response response = review(next.rotulo, null);

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isNotNull(response.pedido);
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_AtualizarNegocio_PrevEtapa,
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
    Assert.isTrue(
      response.resumo.startsWith(
        String.format(
          System.Label.LOBA_PR_AtualizarNegocio_PrevNegocio,
          new List<String>{ before.Name, 'Cliente Atualizar Teste' }
        )
      ),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.endsWith(System.Label.LOBA_PR_AtualizarNegocio_PrevOk)
    );
    Assert.areEqual(before.Id, response.oportunidadeId);
    Assert.areEqual(before.Name, response.oportunidadeNome);
    Assert.areEqual(next.rotulo, response.etapa);
    Assert.areEqual(1, response.registos.size());
    Assert.areEqual(before.Id, response.registos[0].Id);
    Opportunity after = alfa();
    Assert.areEqual(before.StageName, after.StageName);
    Assert.areEqual(before.SystemModstamp, after.SystemModstamp);
  }

  @IsTest
  static void shouldFindTheStage_WhenNamedByItsValueInOtherCase() {
    LOBA_PR_AtualizarNegocioRegras.Etapa next = target();

    LOBA_PR_AtualizarNegocio.Response response = review(
      next.valor.toUpperCase(),
      null
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.areEqual(next.rotulo, response.etapa);
  }

  @IsTest
  static void shouldListTheStages_WhenSeveralFit() {
    List<String> closed = new List<String>();
    for (OpportunityStage stage : [
      SELECT MasterLabel
      FROM OpportunityStage
      WHERE IsActive = TRUE AND IsClosed = TRUE
      ORDER BY SortOrder
    ]) {
      closed.add(stage.MasterLabel);
    }
    if (closed.size() < 2) {
      return;
    }
    String word = closed[0].split(' ')[0];
    Integer fitting = 0;
    for (
      LOBA_PR_AtualizarNegocioRegras.Etapa stage : LOBA_PR_AtualizarNegocioRegras.etapas()
    ) {
      fitting += stage.rotulo.containsIgnoreCase(word) ? 1 : 0;
    }
    if (fitting < 2) {
      return;
    }

    LOBA_PR_AtualizarNegocio.Response response = review(word, null);

    Assert.isFalse(response.sucesso);
    Assert.isTrue(
      response.erro.startsWith(
        '«' +
          word +
          '» ' +
          System.Label.LOBA_PR_AtualizarNegocio_EtapaVarias.substringAfter('» ')
            .substringBefore('{1}')
      ),
      response.erro
    );
    Assert.isTrue(response.erro.contains(closed[0]), response.erro);
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldSayWhichStagesExist_WhenNoneFits() {
    LOBA_PR_AtualizarNegocio.Response response = review(
      'Etapa Que Nao Existe',
      null
    );

    Assert.isFalse(response.sucesso);
    Assert.isTrue(
      response.erro.startsWith(
        String.format(
            System.Label.LOBA_PR_AtualizarNegocio_EtapaNaoExiste,
            new List<String>{ 'Etapa Que Nao Existe', '{1}' }
          )
          .substringBefore('{1}')
      ),
      response.erro
    );
    Assert.isTrue(response.erro.contains(target().rotulo), response.erro);
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldRefuse_WhenTheDealIsAlreadyInTheStageAndNoFieldChanges() {
    Opportunity deal = alfa();
    String label = LOBA_AC_PicklistLabels.labelOf(
      Opportunity.StageName,
      deal.StageName
    );

    LOBA_PR_AtualizarNegocio.Response response = review(label, null);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_AtualizarNegocio_MesmaEtapa,
        new List<String>{ deal.Name, label }
      ),
      response.erro
    );
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldChangeOnlyTheFields_WhenTheStageIsTheOneTheDealIsIn() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.DEAL_WRITE_FIELDS, 'NextStep');
    Opportunity deal = alfa();

    LOBA_PR_AtualizarNegocio.Response response = review(
      deal.StageName,
      'Next Step: ligar na segunda'
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isFalse(
      response.resumo.contains(
        System.Label.LOBA_PR_AtualizarNegocio_PrevEtapa.substringBefore('{0}')
      ),
      response.resumo
    );
    Assert.isTrue(response.resumo.contains('Next Step: ligar na segunda'));
  }

  @IsTest
  static void shouldRefuse_WhenTheDealIsClosed() {
    Opportunity closed = LOBA_PR_AtualizarNegocioTestHelp.deal(
      LOBA_PR_AtualizarNegocioTestHelp.CLOSED_DEAL
    );

    LOBA_PR_AtualizarNegocio.Response response = LOBA_PR_AtualizarNegocioTestHelp.review(
      String.valueOf(closed.Id),
      target().rotulo,
      null
    );

    Assert.isFalse(response.sucesso);
    Assert.isTrue(
      response.erro.startsWith(
        System.Label.LOBA_PR_Geral_NegocioFechado.substringBefore('{0}')
      ),
      response.erro
    );
    Assert.isTrue(response.erro.contains(closed.Name), response.erro);
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldRefuse_WhenNothingIsAsked() {
    LOBA_PR_AtualizarNegocio.Response response = review(null, null);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      System.Label.LOBA_PR_AtualizarNegocio_SemPedido,
      response.erro
    );
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldRefuse_WhenTheModeIsUnknown() {
    LOBA_PR_AtualizarNegocio.Response response = LOBA_PR_AtualizarNegocioTestHelp.run(
      LOBA_PR_AtualizarNegocioTestHelp.request(
        'apagar',
        LOBA_PR_AtualizarNegocioTestHelp.DEAL,
        null,
        null
      )
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      System.Label.LOBA_PR_AtualizarNegocio_ModoInvalido,
      response.erro
    );
  }

  @IsTest
  static void shouldReadTheFields_WhenTheOrgAllowsThem() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.DEAL_WRITE_FIELDS,
      'NextStep;Description'
    );

    LOBA_PR_AtualizarNegocio.Response response = review(
      null,
      'Next Step: ligar na segunda; Description: cliente quer visita'
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(response.resumo.contains('Next Step: ligar na segunda'));
    Assert.isTrue(response.resumo.contains('Description: cliente quer visita'));
    Assert.isNull(alfa().NextStep);
  }

  @IsTest
  static void shouldRefuse_WhenAFieldIsNotOneTheOrgAllows() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.DEAL_WRITE_FIELDS, 'NextStep');

    LOBA_PR_AtualizarNegocio.Response response = review(null, 'Amount: 5000');

    Assert.isFalse(response.sucesso);
    Assert.isTrue(response.erro.contains('Amount'), response.erro);
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldShowTheOrgsOwnStatements_WhenTheOrgListsExtraFields() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.EXTRA_FIELDS_OPPORTUNITY,
      'Description'
    );
    update new Opportunity(Id = alfa().Id, Description = 'Falta a planta');

    LOBA_PR_AtualizarNegocio.Response response = review(target().rotulo, null);

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(
      response.resumo.contains(
        System.Label.LOBA_PR_AtualizarNegocio_PrevOrganizacao
      ),
      response.resumo
    );
    Assert.isTrue(response.resumo.contains('Description: Falta a planta'));
  }

  @IsTest
  static void shouldNameTheLossFields_WhenTheStageIsTheLostOneAndTheyDidNotCome() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.LOSS_FIELDS, 'Description');
    String lost = LOBA_AC_Config.get(LOBA_AC_Config.STAGE_LOST);

    LOBA_PR_AtualizarNegocio.Response response = review(lost, null);

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_AtualizarNegocio_PrevPerda,
          new List<String>{ Opportunity.Description.getDescribe().getLabel() }
        )
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldTakeTheLossFieldsAndStopAsking_WhenTheyCameWithTheLostStage() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.DEAL_WRITE_FIELDS, 'NextStep');
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.LOSS_FIELDS, 'Description');
    String lost = LOBA_AC_Config.get(LOBA_AC_Config.STAGE_LOST);

    LOBA_PR_AtualizarNegocio.Response response = review(
      lost,
      'Description: escolheram a concorrência; Next Step: nenhum'
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(
      response.resumo.contains('Description: escolheram a concorrência')
    );
    Assert.isFalse(
      response.resumo.contains(
        System.Label.LOBA_PR_AtualizarNegocio_PrevPerda.substringBefore('{0}')
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldRefuseTheLossFields_WhenTheStageIsNotTheLostOne() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.LOSS_FIELDS, 'Description');

    LOBA_PR_AtualizarNegocio.Response response = review(
      target().rotulo,
      'Description: não devia entrar'
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldSayTheDealWillBeClosed_WhenTheStageIsTheWonOrTheLostOne() {
    for (
      String key : new List<String>{
        LOBA_AC_Config.STAGE_WON,
        LOBA_AC_Config.STAGE_LOST
      }
    ) {
      String closing = LOBA_AC_Config.get(key);

      LOBA_PR_AtualizarNegocio.Response response = review(closing, null);

      Assert.isTrue(response.sucesso, '' + response.erro);
      Assert.isTrue(
        response.resumo.contains(
          System.Label.LOBA_PR_AtualizarNegocio_PrevFecha.substringAfter(
            '({1}) '
          )
        ),
        response.resumo
      );
    }
  }

  @IsTest
  static void shouldTakeTheStageRolesFromTheConfig_WhenTheOrgNamesThemElsewhere() {
    LOBA_PR_AtualizarNegocioRegras.Etapa open = target();
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.STAGE_WON, open.valor);

    LOBA_PR_AtualizarNegocio.Response response = review(open.rotulo, null);

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(
      response.resumo.contains(
        System.Label.LOBA_PR_AtualizarNegocio_PrevFecha.substringAfter('({1}) ')
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldNotSayTheDealWillBeClosed_WhenTheStageIsAnOpenOne() {
    LOBA_PR_AtualizarNegocio.Response response = review(target().rotulo, null);

    Assert.isFalse(
      response.resumo.contains(
        System.Label.LOBA_PR_AtualizarNegocio_PrevFecha.substringAfter('({1}) ')
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldListCandidates_WhenTheDealsNameFitsSeveral() {
    Account client = [SELECT Id FROM Account LIMIT 1];
    LOBA_PR_TestData.createDeal(client.Id, 'Gemeo Um Atualizar');
    LOBA_PR_TestData.createDeal(client.Id, 'Gemeo Dois Atualizar');

    LOBA_PR_AtualizarNegocio.Response response = LOBA_PR_AtualizarNegocioTestHelp.review(
      'Gemeo',
      target().rotulo,
      null
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(System.Label.LOBA_PR_NegocioAlvo_Varios, response.erro);
    Assert.isTrue(response.candidatos.contains('Gemeo Um Atualizar'));
    Assert.isTrue(response.candidatos.contains('Gemeo Dois Atualizar'));
    Assert.areEqual('', response.pedido);
  }

  @IsTest
  static void shouldRefuse_WhenTheDealIsNotFound() {
    LOBA_PR_AtualizarNegocio.Response response = LOBA_PR_AtualizarNegocioTestHelp.review(
      'Negocio que nao existe',
      target().rotulo,
      null
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_NegocioAlvo_NaoEncontrado,
        new List<String>{ 'Negocio que nao existe' }
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldRefuseTheSecondRequest_WhenTwoComeInOneCall() {
    List<LOBA_PR_AtualizarNegocio.Response> responses = LOBA_PR_AtualizarNegocio.atualizar(
      new List<LOBA_PR_AtualizarNegocio.Request>{
        LOBA_PR_AtualizarNegocioTestHelp.request(
          'rever',
          LOBA_PR_AtualizarNegocioTestHelp.DEAL,
          target().rotulo,
          null
        ),
        LOBA_PR_AtualizarNegocioTestHelp.request(
          'rever',
          LOBA_PR_AtualizarNegocioTestHelp.DEAL,
          target().rotulo,
          null
        )
      }
    );

    Assert.isTrue(responses[0].sucesso);
    Assert.isFalse(responses[1].sucesso);
    Assert.areEqual(System.Label.LOBA_PR_Geral_UmaDeCadaVez, responses[1].erro);
  }

  @IsTest
  static void shouldTellWhoseTheDealIs_WhenARepReviewsAnotherUsersDeal() {
    Opportunity deal = alfa();
    User rep = LOBA_PR_TestData.createRep();
    LOBA_PR_AtualizarNegocioRegras.Etapa next = target();

    LOBA_PR_AtualizarNegocio.Response response;
    System.runAs(rep) {
      response = LOBA_PR_AtualizarNegocioTestHelp.review(
        String.valueOf(deal.Id),
        next.rotulo,
        null
      );
    }

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_NegocioAlvo_DeOutro,
          new List<String>{ deal.Owner.Name }
        )
      ),
      response.resumo
    );
  }
}
