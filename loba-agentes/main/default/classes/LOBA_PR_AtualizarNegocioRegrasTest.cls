/**
 * Tests of LOBA_PR_AtualizarNegocioRegras: the stage the words mean, the stage roles, the fields in the user's words
 * (deal fields and loss fields) and what the org says about the deal. Standard objects only; the org's own stages are read
 * from its picklist at run time.
 */
@IsTest
private class LOBA_PR_AtualizarNegocioRegrasTest {
  private static LOBA_PR_AtualizarNegocioRegras.Etapa first() {
    return LOBA_PR_AtualizarNegocioRegras.etapas()[0];
  }

  @IsTest
  static void shouldListTheActiveStagesWithValueAndLabel() {
    List<LOBA_PR_AtualizarNegocioRegras.Etapa> stages = LOBA_PR_AtualizarNegocioRegras.etapas();

    Assert.isFalse(stages.isEmpty());
    Assert.isNotNull(stages[0].valor);
    Assert.isNotNull(stages[0].rotulo);
  }

  @IsTest
  static void shouldChooseTheStage_WhenTheWordsAreItsLabelWhole() {
    LOBA_PR_AtualizarNegocioRegras.Etapa stage = first();

    LOBA_PR_AtualizarNegocioRegras.Escolha choice = LOBA_PR_AtualizarNegocioRegras.escolher(
      '  ' + stage.rotulo.toUpperCase() + ' '
    );

    Assert.isNull(choice.erro);
    Assert.areEqual(stage.valor, choice.etapa.valor);
  }

  @IsTest
  static void shouldChooseTheStage_WhenTheWordsAreAUniquePartOfIt() {
    LOBA_PR_AtualizarNegocioRegras.Etapa stage = first();
    String part = stage.rotulo.left(stage.rotulo.length() - 1);
    Integer fitting = 0;
    for (
      LOBA_PR_AtualizarNegocioRegras.Etapa other : LOBA_PR_AtualizarNegocioRegras.etapas()
    ) {
      fitting += other.rotulo.containsIgnoreCase(part) ? 1 : 0;
    }
    if (fitting != 1 || part.length() < 3) {
      return;
    }

    LOBA_PR_AtualizarNegocioRegras.Escolha choice = LOBA_PR_AtualizarNegocioRegras.escolher(
      part
    );

    Assert.isNull(choice.erro);
    Assert.areEqual(stage.valor, choice.etapa.valor);
  }

  @IsTest
  static void shouldNotChooseAnything_WhenTheWordsAreTooShortToBeAPart() {
    LOBA_PR_AtualizarNegocioRegras.Escolha choice = LOBA_PR_AtualizarNegocioRegras.escolher(
      'a'
    );

    Assert.isNull(choice.etapa);
    Assert.isNotNull(choice.erro);
  }

  @IsTest
  static void shouldKnowTheStageRoles_WhenTheConfigNamesThem() {
    LOBA_PR_AtualizarNegocioRegras.Etapa stage = first();
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.STAGE_WON, stage.valor);
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.STAGE_LOST,
      stage.rotulo.toUpperCase()
    );

    Assert.isTrue(LOBA_PR_AtualizarNegocioRegras.ehGanha(stage));
    Assert.isTrue(LOBA_PR_AtualizarNegocioRegras.ehPerdida(stage));
    Assert.isFalse(LOBA_PR_AtualizarNegocioRegras.ehGanha(null));
    Assert.isFalse(LOBA_PR_AtualizarNegocioRegras.ehPerdida(null));
  }

  @IsTest
  static void shouldKnowNoRole_WhenTheConfigIsBlank() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.STAGE_WON, '');

    Assert.isFalse(LOBA_PR_AtualizarNegocioRegras.ehGanha(first()));
  }

  @IsTest
  static void shouldReadDealFieldsThenLossFields_WhenTheStageIsTheLostOne() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.DEAL_WRITE_FIELDS, 'NextStep');
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.LOSS_FIELDS, 'Description');

    LOBA_PR_CamposEscrita.Result lost = LOBA_PR_AtualizarNegocioRegras.lerCampos(
      'Next Step: nenhum; Description: caro demais',
      true
    );
    LOBA_PR_CamposEscrita.Result open = LOBA_PR_AtualizarNegocioRegras.lerCampos(
      'Next Step: nenhum; Description: caro demais',
      false
    );

    Assert.isTrue(lost.ok(), lost.errorText());
    Assert.areEqual(2, lost.values.size());
    Assert.areEqual('caro demais', lost.values.get('Description'));
    Assert.isFalse(open.ok());
    Assert.areEqual(1, open.values.size());
  }

  @IsTest
  static void shouldKeepTheLastValue_WhenAFieldIsRepeated() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.DEAL_WRITE_FIELDS, 'NextStep');

    LOBA_PR_CamposEscrita.Result result = LOBA_PR_AtualizarNegocioRegras.lerCampos(
      'Next Step: um; Next Step: dois',
      false
    );

    Assert.isTrue(result.ok(), result.errorText());
    Assert.areEqual(1, result.values.size());
    Assert.areEqual('dois', result.values.get('NextStep'));
    Assert.areEqual(1, result.lines.size());
    Assert.areEqual('Next Step: dois', result.lines[0]);
  }

  @IsTest
  static void shouldReadNothing_WhenTheTextIsBlank() {
    LOBA_PR_CamposEscrita.Result result = LOBA_PR_AtualizarNegocioRegras.lerCampos(
      '  ',
      true
    );

    Assert.isTrue(result.ok());
    Assert.isTrue(result.values.isEmpty());
  }

  @IsTest
  static void shouldListTheLossFieldsThatDidNotCome_WhenTheOrgListsThem() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.LOSS_FIELDS,
      'Description;CampoQueNaoExiste__c;NextStep'
    );
    LOBA_PR_CamposEscrita.Result given = new LOBA_PR_CamposEscrita.Result();
    given.values.put('NextStep', 'x');

    List<String> missing = LOBA_PR_AtualizarNegocioRegras.perdaEmFalta(given);

    Assert.areEqual(
      new List<String>{ Opportunity.Description.getDescribe().getLabel() },
      missing
    );
  }

  @IsTest
  static void shouldListNoLossField_WhenTheOrgListsNone() {
    Assert.isTrue(
      LOBA_PR_AtualizarNegocioRegras.perdaEmFalta(
          new LOBA_PR_CamposEscrita.Result()
        )
        .isEmpty()
    );
  }

  @IsTest
  static void shouldReadTheDealWithItsExtras_WhenTheOrgListsThem() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.EXTRA_FIELDS_OPPORTUNITY,
      'NextStep;CampoQueNaoExiste__c'
    );
    Account client = LOBA_PR_TestData.createAccount('Cliente Regras Atualizar');
    Opportunity deal = LOBA_PR_TestData.createDeal(client.Id, 'Negocio Regras');
    update new Opportunity(Id = deal.Id, NextStep = 'Enviar planta');

    Opportunity read = LOBA_PR_AtualizarNegocioRegras.lerComExtras(deal.Id);

    Assert.areEqual(deal.Id, read.Id);
    Assert.areEqual(
      new List<String>{ 'Next Step: Enviar planta' },
      LOBA_PR_AtualizarNegocioRegras.linhasDaOrganizacao(read)
    );
  }

  @IsTest
  static void shouldReadNothing_WhenTheDealIsNotThere() {
    Assert.isNull(
      LOBA_PR_AtualizarNegocioRegras.lerComExtras(
        Id.valueOf('006000000000001AAA')
      )
    );
    Assert.isTrue(
      LOBA_PR_AtualizarNegocioRegras.linhasDaOrganizacao(null).isEmpty()
    );
  }
}
