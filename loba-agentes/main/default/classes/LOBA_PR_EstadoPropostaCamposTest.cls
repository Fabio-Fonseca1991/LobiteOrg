/**
 * Tests of LOBA_PR_EstadoProposta, the review's fields: what the org says is missing, the fields of each step and the hint
 * at the refusal fields. Standard Quote fields stand in for a client's in an empty org: Description is the «what is
 * missing» field and the field filled when accepting, Tax the field filled when refusing. The rest of the review is in
 * LOBA_PR_EstadoPropostaTest.
 */
@IsTest
private class LOBA_PR_EstadoPropostaCamposTest {
  @TestSetup
  static void makeData() {
    LOBA_PR_EstadoPropostaTestHelp.setup();
  }

  private static Quote draft() {
    return LOBA_PR_EstadoPropostaTestHelp.quote(
      LOBA_PR_EstadoPropostaTestHelp.DEAL,
      'Proposta Estado',
      null
    );
  }

  private static Quote inStatus(String status) {
    return LOBA_PR_EstadoPropostaTestHelp.quote(
      LOBA_PR_EstadoPropostaTestHelp.DEAL,
      'Proposta Estado',
      LOBA_AC_Config.get(status)
    );
  }

  // ─── What the org says and the fields ────────────────────────────────

  @IsTest
  static void shouldShowWhatTheOrgSaysIsMissing_WhenPresenting() {
    // Quote.Description stands in for the client's «what is missing» text.
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_MISSING_FIELD,
      'Description'
    );
    Quote quote = draft();
    update new Quote(Id = quote.Id, Description = 'a morada de entrega');

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.review(
      String.valueOf(quote.Id),
      'apresentar'
    );

    Assert.isTrue(
      response.sucesso,
      'The product does not judge it: ' + response.erro
    );
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_EstadoProposta_PrevFalta,
          new List<String>{ 'a morada de entrega' }
        )
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldNotShowWhatIsMissing_WhenTheClientAnswers() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_MISSING_FIELD,
      'Description'
    );
    Quote quote = inStatus(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);
    update new Quote(Id = quote.Id, Description = 'a morada de entrega');

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.review(
      String.valueOf(quote.Id),
      'aceitar'
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isFalse(
      response.resumo.contains('a morada de entrega'),
      response.resumo
    );
  }

  @IsTest
  static void shouldReadTheFieldsOfTheStep_WhenAcceptingAndRefusing() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_FIELDS_AFTER_PRESENTING,
      'Description'
    );
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_REFUSAL_FIELDS, 'Tax');
    Quote quote = inStatus(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);
    LOBA_PR_EstadoProposta.Request accept = LOBA_PR_EstadoPropostaTestHelp.request(
      'rever',
      String.valueOf(quote.Id),
      'aceitar'
    );
    accept.campos = 'Description: Aprovado pelo banco';
    LOBA_PR_EstadoProposta.Request refuse = LOBA_PR_EstadoPropostaTestHelp.request(
      'rever',
      String.valueOf(quote.Id),
      'recusar'
    );
    refuse.campos = 'Tax: 1200';

    LOBA_PR_EstadoProposta.Response accepted = LOBA_PR_EstadoPropostaTestHelp.run(
      accept
    );
    LOBA_PR_EstadoProposta.Response refused = LOBA_PR_EstadoPropostaTestHelp.run(
      refuse
    );

    Assert.isTrue(accepted.sucesso, '' + accepted.erro);
    Assert.isTrue(
      accepted.resumo.contains('Aprovado pelo banco'),
      accepted.resumo
    );
    Map<String, Object> carried = (Map<String, Object>) LOBA_PR_Pedido.parse(
        accepted.pedido
      )
      .carga.get(LOBA_PR_EstadoProposta.KEY_FIELDS);
    Assert.areEqual('Aprovado pelo banco', carried.get('Description'));
    Assert.isTrue(refused.sucesso, '' + refused.erro);
    Assert.isFalse(
      refused.resumo.contains(
        String.format(
          System.Label.LOBA_PR_EstadoProposta_PrevCamposRecusa,
          new List<String>{ Schema.Quote.Tax.getDescribe().getLabel() }
        )
      ),
      'No hint when the fields came'
    );
  }

  @IsTest
  static void shouldRefuseAField_WhenTheOrgDoesNotListItForTheStep() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_FIELDS_AFTER_PRESENTING,
      'Description'
    );
    Quote quote = inStatus(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);
    LOBA_PR_EstadoProposta.Request request = LOBA_PR_EstadoPropostaTestHelp.request(
      'rever',
      String.valueOf(quote.Id),
      'aceitar'
    );
    request.campos = 'Tax: 10';

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.run(
      request
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual('', response.pedido);
    Assert.isNotNull(response.erro);
  }

  @IsTest
  static void shouldRefuseFields_WhenPresenting() {
    Quote quote = draft();
    LOBA_PR_EstadoProposta.Request request = LOBA_PR_EstadoPropostaTestHelp.request(
      'rever',
      String.valueOf(quote.Id),
      'apresentar'
    );
    request.campos = 'Description: algo';

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.run(
      request
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      System.Label.LOBA_PR_EstadoProposta_ApresentarSemCampos,
      response.erro
    );
  }

  @IsTest
  static void shouldNameTheRefusalFields_WhenRefusingWithoutAny() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_REFUSAL_FIELDS,
      'Description;Tax'
    );
    Quote quote = inStatus(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.review(
      String.valueOf(quote.Id),
      'recusar'
    );

    Assert.isTrue(
      response.sucesso,
      'The preview still stands: ' + response.erro
    );
    Assert.isNotNull(response.pedido);
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_EstadoProposta_PrevCamposRecusa,
          new List<String>{
            Schema.Quote.Description.getDescribe().getLabel() +
            ', ' +
            Schema.Quote.Tax.getDescribe().getLabel()
          }
        )
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldNotHintAtFields_WhenTheOrgListsNone() {
    Quote quote = inStatus(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.review(
      String.valueOf(quote.Id),
      'recusar'
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isFalse(
      response.resumo.contains(
        System.Label.LOBA_PR_EstadoProposta_PrevCamposRecusa.substringBefore(
          '{0}'
        )
      ),
      response.resumo
    );
  }
}
