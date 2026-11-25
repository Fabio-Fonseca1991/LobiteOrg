/**
 * Tests for LOBA_PR_Texto: with the switch off the text is unchanged; with it on, several lines become a list, the
 * closing request stands alone, blank lines go, a line that is already an item is not marked twice, and a single line
 * stays as it is. One test goes through an action, to see the switch reach a review.
 */
@IsTest
private class LOBA_PR_TextoTest {
  private static void switchOn() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.SUMMARY_AS_LIST, 'Sim');
  }

  @IsTest
  static void shouldLeaveTheTextAsItIs_WhenTheSwitchIsOff() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.SUMMARY_AS_LIST, '');

    Assert.areEqual('um\ndois', LOBA_PR_Texto.paraPainel('um\ndois', true));
  }

  @IsTest
  static void shouldMakeEachLineAnItem_WhenTheSwitchIsOn() {
    switchOn();

    Assert.areEqual(
      '- um\n- dois\n- tres',
      LOBA_PR_Texto.paraPainel('um\ndois\ntres', false)
    );
  }

  @IsTest
  static void shouldLeaveTheRequestAlone_WhenTheTextEndsInIt() {
    switchOn();

    Assert.areEqual(
      '- um\n- dois\n\nDiz OK.',
      LOBA_PR_Texto.paraPainel('um\ndois\nDiz OK.', true)
    );
  }

  @IsTest
  static void shouldDropBlankLinesAndKeepItems_WhenTheTextHasThem() {
    switchOn();

    Assert.areEqual(
      '- um\n- dois',
      LOBA_PR_Texto.paraPainel('um\n\n - dois \n', false)
    );
  }

  @IsTest
  static void shouldLeaveASingleLineAndABlankText_WhenThereIsNothingToList() {
    switchOn();

    Assert.areEqual('so uma', LOBA_PR_Texto.paraPainel('so uma', true));
    Assert.isNull(LOBA_PR_Texto.paraPainel(null, true));
    Assert.areEqual('', LOBA_PR_Texto.paraPainel('', false));
  }

  @IsTest
  static void shouldReachAReview_WhenTheSwitchIsOn() {
    switchOn();
    LOBA_PR_AtualizarNegocioTestHelp.setup();
    Opportunity deal = LOBA_PR_AtualizarNegocioTestHelp.deal(
      LOBA_PR_AtualizarNegocioTestHelp.DEAL
    );
    LOBA_PR_AtualizarNegocioRegras.Etapa next = LOBA_PR_AtualizarNegocioTestHelp.openStageOtherThan(
      deal.StageName
    );

    LOBA_PR_AtualizarNegocio.Response response = LOBA_PR_AtualizarNegocioTestHelp.review(
      LOBA_PR_AtualizarNegocioTestHelp.DEAL,
      next.rotulo,
      null
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(response.resumo.startsWith('- '), response.resumo);
    Assert.isTrue(
      response.resumo.endsWith(
        '\n\n' + System.Label.LOBA_PR_AtualizarNegocio_PrevOk
      ),
      response.resumo
    );
  }
}
