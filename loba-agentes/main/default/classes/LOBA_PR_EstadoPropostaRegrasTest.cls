/**
 * Tests of LOBA_PR_EstadoPropostaRegras: the step the user's word means, the status each step writes and the labels of the
 * fields a step may fill. The refusals are tested through the action, in LOBA_PR_EstadoPropostaTest.
 */
@IsTest
private class LOBA_PR_EstadoPropostaRegrasTest {
  @IsTest
  static void shouldReadTheStepWhateverTheCaseAndAccents() {
    Assert.areEqual(
      LOBA_PR_EstadoPropostaRegras.PRESENT,
      LOBA_PR_EstadoPropostaRegras.passoDe(' Apresentar ').codigo
    );
    Assert.areEqual(
      LOBA_PR_EstadoPropostaRegras.PRESENT,
      LOBA_PR_EstadoPropostaRegras.passoDe('apresentada').codigo
    );
    Assert.areEqual(
      LOBA_PR_EstadoPropostaRegras.ACCEPT,
      LOBA_PR_EstadoPropostaRegras.passoDe('ACEITE').codigo
    );
    Assert.areEqual(
      LOBA_PR_EstadoPropostaRegras.ACCEPT,
      LOBA_PR_EstadoPropostaRegras.passoDe('aceitar').codigo
    );
    Assert.areEqual(
      LOBA_PR_EstadoPropostaRegras.REFUSE,
      LOBA_PR_EstadoPropostaRegras.passoDe('recusada').codigo
    );
    Assert.areEqual(
      LOBA_PR_EstadoPropostaRegras.REFUSE,
      LOBA_PR_EstadoPropostaRegras.passoDe('Recusar').codigo
    );
  }

  @IsTest
  static void shouldGiveNoStep_WhenTheWordIsNoneOfThem() {
    Assert.isNull(LOBA_PR_EstadoPropostaRegras.passoDe('cancelar'));
    Assert.isNull(LOBA_PR_EstadoPropostaRegras.passoDe(null));
    Assert.isNull(LOBA_PR_EstadoPropostaRegras.passoDe(''));
  }

  @IsTest
  static void shouldTakeTheStatusAndTheFieldsKeyFromTheOrgsRoles() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_STATUS_ACCEPTED,
      'Aceite X'
    );

    LOBA_PR_EstadoPropostaRegras.Passo present = LOBA_PR_EstadoPropostaRegras.passoDe(
      'apresentar'
    );
    LOBA_PR_EstadoPropostaRegras.Passo accept = LOBA_PR_EstadoPropostaRegras.passoDe(
      'aceitar'
    );
    LOBA_PR_EstadoPropostaRegras.Passo refuse = LOBA_PR_EstadoPropostaRegras.passoDe(
      'recusar'
    );

    Assert.areEqual(
      LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_PRESENTED),
      present.estadoAlvo
    );
    Assert.isNull(present.chaveCampos, 'Presenting fills no fields');
    Assert.areEqual('Aceite X', accept.estadoAlvo);
    Assert.areEqual(
      LOBA_AC_Config.QUOTE_FIELDS_AFTER_PRESENTING,
      accept.chaveCampos
    );
    Assert.areEqual(
      LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_DENIED),
      refuse.estadoAlvo
    );
    Assert.areEqual(LOBA_AC_Config.QUOTE_REFUSAL_FIELDS, refuse.chaveCampos);
  }

  @IsTest
  static void shouldListTheLabelsOfTheFieldsTheUserCanUpdate() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_REFUSAL_FIELDS,
      'Description;CampoQueNaoExiste__c;QuoteNumber;Tax'
    );

    List<String> labels = LOBA_PR_EstadoPropostaRegras.rotulosDosCampos(
      LOBA_AC_Config.QUOTE_REFUSAL_FIELDS
    );

    Assert.areEqual(
      new List<String>{
        Schema.Quote.Description.getDescribe().getLabel(),
        Schema.Quote.Tax.getDescribe().getLabel()
      },
      labels,
      'A field that does not exist or cannot be updated is left out'
    );
    Assert.isTrue(
      LOBA_PR_EstadoPropostaRegras.rotulosDosCampos(null).isEmpty()
    );
    Assert.isTrue(
      LOBA_PR_EstadoPropostaRegras.rotulosDosCampos(
          LOBA_AC_Config.QUOTE_FIELDS_AFTER_PRESENTING
        )
        .isEmpty()
    );
  }
}
