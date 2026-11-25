/**
 * Tests of LOBA_PR_AlterarProposta, the review («rever»), with the rehearsal: when the org allows it and the change only
 * updates records that exist, the total and the org's own fields shown are the org's real ones and nothing is saved;
 * otherwise the total is an estimate and says so; and an update the org refuses ends the review with its message. What the
 * review shows otherwise is tested in LOBA_PR_AlterarPropostaPrevTest. Standard objects only.
 */
@IsTest
private class LOBA_PR_AlterarPropostaEnsaioTest {
  private static final String NORTE = LOBA_PR_AlterarPropostaTestHelp.NORTE;

  @TestSetup
  static void makeData() {
    LOBA_PR_AlterarPropostaTestHelp.setup();
  }

  private static LOBA_PR_AlterarProposta.Response review(
    LOBA_PR_AlterarProposta.Request request
  ) {
    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.run(
      request
    );
    Assert.isTrue(response.sucesso, '' + response.erro);
    return response;
  }

  @IsTest
  static void shouldShowTheRealTotalAndSaveNothing_WhenTheRehearsalIsOnAndOnlyLinesChange() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.REHEARSAL, 'sim');
    Quote before = LOBA_PR_AlterarPropostaTestHelp.quote();

    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.reviewQuantities(
      NORTE + ': 5'
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_AlterarProposta_PrevTotalReal,
          new List<String>{ LOBA_PR_LinhasPedido.money(1041) }
        )
      ),
      response.resumo
    );
    Quote after = LOBA_PR_AlterarPropostaTestHelp.quote();
    Assert.areEqual(before.TotalPrice, after.TotalPrice);
    Assert.areEqual(
      3,
      LOBA_PR_AlterarPropostaTestHelp.lines(after.Id).get(NORTE).Quantity
    );
  }

  @IsTest
  static void shouldShowTheRealTotal_WhenTheRehearsalIsOnAndOnlyTheProposalChanges() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.REHEARSAL, 'sim');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_CONDITION_FIELDS,
      'Description'
    );
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.condicoes = 'Description: Entrega em duas fases';

    LOBA_PR_AlterarProposta.Response response = review(request);

    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_AlterarProposta_PrevTotalReal,
          new List<String>{
            LOBA_PR_LinhasPedido.money(LOBA_PR_AlterarPropostaTestHelp.TOTAL)
          }
        )
      ),
      response.resumo
    );
    Assert.isNull(LOBA_PR_AlterarPropostaTestHelp.quote().Description);
  }

  @IsTest
  static void shouldShowWhatTheOrgSays_WhenARehearsalReadsItsFields() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.REHEARSAL, 'sim');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD,
      'IsSyncing'
    );
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_MISSING_FIELD,
      'Description'
    );
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.EXTRA_FIELDS_QUOTE, 'Name');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_CONDITION_FIELDS,
      'Description'
    );
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.condicoes = 'Description: Falta o contacto';

    LOBA_PR_AlterarProposta.Response response = review(request);

    String quoteNumber = LOBA_PR_AlterarPropostaTestHelp.quote().QuoteNumber;
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_Resultado_Falta,
          new List<String>{ quoteNumber, 'Falta o contacto' }
        )
      ),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains(
        Schema.Quote.Name.getDescribe().getLabel() +
          ': ' +
          LOBA_PR_AlterarPropostaTestHelp.QUOTE_NAME
      ),
      response.resumo
    );
    Assert.isFalse(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_Resultado_PrecisaAprovacao,
          new List<String>{ quoteNumber }
        )
      ),
      'IsSyncing is false: no need of approval'
    );
  }

  @IsTest
  static void shouldCallTheTotalAnEstimate_WhenARehearsalIsOnButALineIsAdded() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.REHEARSAL, 'sim');
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.acrescentar = '2 Gama';

    LOBA_PR_AlterarProposta.Response response = review(request);

    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_AlterarProposta_PrevTotalEstimado,
          new List<String>{ LOBA_PR_LinhasPedido.money(961) }
        )
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldCallTheTotalAnEstimate_WhenARehearsalIsOnButALineLeaves() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.REHEARSAL, 'sim');
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.tirar = 'Beta';

    LOBA_PR_AlterarProposta.Response response = review(request);

    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_AlterarProposta_PrevTotalEstimado,
          new List<String>{ LOBA_PR_LinhasPedido.money(801) }
        )
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldCallTheTotalAnEstimate_WhenARehearsalIsOnButLinesAndProposalChange() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.REHEARSAL, 'sim');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_CONDITION_FIELDS,
      'Description'
    );
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.quantidades = NORTE + ': 5';
    request.condicoes = 'Description: Duas fases';

    LOBA_PR_AlterarProposta.Response response = review(request);

    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_AlterarProposta_PrevTotalEstimado,
          new List<String>{ LOBA_PR_LinhasPedido.money(1041) }
        )
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldEndWithTheOrgsMessage_WhenARehearsalIsRefused() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.REHEARSAL, 'sim');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_CONDITION_FIELDS,
      'Email'
    );
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.condicoes = 'Email: isto-nao-e-um-email';

    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.run(
      request
    );

    Assert.isFalse(response.sucesso);
    Assert.isNotNull(response.erro);
    Assert.areEqual('', response.pedido);
    Assert.isNull(LOBA_PR_AlterarPropostaTestHelp.quote().Description);
  }

  @IsTest
  static void shouldShowTheRealTotal_WhenARehearsalIsOnAndALineGetsADiscount() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.REHEARSAL, 'sim');
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.descontosLinhas = 'Norte: 10 %';

    LOBA_PR_AlterarProposta.Response response = review(request);

    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_AlterarProposta_PrevTotalReal,
          new List<String>{ LOBA_PR_LinhasPedido.money(811) }
        )
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldSayThatApprovalIsNeeded_WhenTheOrgsFieldSaysYesAfterTheRehearsal() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.REHEARSAL, 'sim');
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_DISCOUNT_FIELD, 'Tax');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD,
      'Tax'
    );
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.desconto = '5';

    LOBA_PR_AlterarProposta.Response response = review(request);

    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_Resultado_PrecisaAprovacao,
          new List<String>{
            LOBA_PR_AlterarPropostaTestHelp.quote().QuoteNumber
          }
        )
      ),
      response.resumo
    );
    Assert.areEqual(null, LOBA_PR_AlterarPropostaTestHelp.quote().Tax);
  }

  @IsTest
  static void shouldReadTextAndYesNoWords_WhenTheNeedsApprovalFieldIsAText() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.REHEARSAL, 'sim');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_CONDITION_FIELDS,
      'Description'
    );
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD,
      'Description'
    );
    String needs = String.format(
      System.Label.LOBA_PR_Resultado_PrecisaAprovacao,
      new List<String>{ LOBA_PR_AlterarPropostaTestHelp.quote().QuoteNumber }
    );
    LOBA_PR_AlterarProposta.Request yes = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    yes.condicoes = 'Description: sim';
    LOBA_PR_AlterarProposta.Request no = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    no.condicoes = 'Description: não';

    Assert.isTrue(review(yes).resumo.contains(needs));
    Assert.isFalse(review(no).resumo.contains(needs));
  }
}
