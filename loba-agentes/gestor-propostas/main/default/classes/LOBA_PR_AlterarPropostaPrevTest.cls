/**
 * Tests of LOBA_PR_AlterarProposta, the review («rever»), what it shows: one line per kind of change, the lines as they
 * will be, the total (the org's real one after a rehearsal, otherwise an estimate), the discount rules and the warning, the
 * closing ask and the token. The stops are tested in LOBA_PR_AlterarPropostaTest and the save in
 * LOBA_PR_AlterarPropostaGravarTest. Standard objects only; Quote.Tax stands in for a client's proposal-level discount
 * field in an empty org.
 */
@IsTest
private class LOBA_PR_AlterarPropostaPrevTest {
  private static final String NORTE = LOBA_PR_AlterarPropostaTestHelp.NORTE;
  private static final String SUL = LOBA_PR_AlterarPropostaTestHelp.SUL;
  private static final String BETA = LOBA_PR_AlterarPropostaTestHelp.BETA;
  private static final String GAMA = LOBA_PR_AlterarPropostaTestHelp.GAMA;

  @TestSetup
  static void makeData() {
    LOBA_PR_AlterarPropostaTestHelp.setup();
  }

  private static String muda(String name, String before, String after) {
    return String.format(
      System.Label.LOBA_PR_AlterarProposta_Muda,
      new List<String>{ name, before, after }
    );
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
  static void shouldShowEachKindOfChangeAndTheLinesAsTheyWillBe_WhenReviewing() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_CONDITION_FIELDS,
      'Description;ExpirationDate'
    );
    Quote quote = LOBA_PR_AlterarPropostaTestHelp.quote();
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.tirar = 'Beta';
    request.quantidades = 'Norte: 5';
    request.descontosLinhas = 'Sul: 10 %';
    request.acrescentar = '2 Gama';
    request.condicoes = 'Description: Entrega em duas fases; ExpirationDate: 31/12/2030';

    LOBA_PR_AlterarProposta.Response response = review(request);

    String text = response.resumo;
    Assert.isTrue(
      text.startsWith(
        String.format(
          System.Label.LOBA_PR_AlterarProposta_PrevProposta,
          new List<String>{
            quote.QuoteNumber,
            LOBA_AC_PicklistLabels.labelOf(Schema.Quote.Status, quote.Status),
            LOBA_PR_AlterarPropostaTestHelp.DEAL,
            'Cliente Alterar Teste'
          }
        )
      ),
      text
    );
    Assert.isTrue(
      text.contains(
        String.format(
          System.Label.LOBA_PR_AlterarProposta_Sai,
          new List<String>{ BETA }
        )
      ),
      text
    );
    Assert.isTrue(text.contains(muda(NORTE, '3', '5')), text);
    Assert.isTrue(
      text.contains(
        String.format(
          System.Label.LOBA_PR_AlterarProposta_MudaDescontoLinha,
          new List<String>{
            SUL,
            System.Label.LOBA_PR_AlterarProposta_SemDesconto,
            '10 %'
          }
        )
      ),
      text
    );
    Assert.isTrue(
      text.contains(
        String.format(
          System.Label.LOBA_PR_AlterarProposta_Entra,
          new List<String>{
            '2 × ' +
            GAMA +
            ' · ' +
            LOBA_PR_LinhasPedido.money(60) +
            ' · ' +
            LOBA_PR_LinhasPedido.money(120)
          }
        )
      ),
      text
    );
    Assert.isTrue(
      text.contains(
        muda(
          Schema.Quote.Description.getDescribe().getLabel(),
          System.Label.LOBA_PR_AlterarProposta_SemValor,
          'Entrega em duas fases'
        )
      ),
      text
    );
    Assert.isTrue(
      text.contains(
        muda(
          Schema.Quote.ExpirationDate.getDescribe().getLabel(),
          LOBA_AC_OpportunityContextFormatter.formatDate(quote.ExpirationDate),
          '31/12/2030'
        )
      ),
      text
    );
    Assert.isTrue(
      text.contains(System.Label.LOBA_PR_AlterarProposta_PrevFicaCom),
      text
    );
    Assert.isTrue(
      text.contains(
        '5 × ' +
          NORTE +
          ' · ' +
          LOBA_PR_LinhasPedido.money(100) +
          ' · ' +
          LOBA_PR_LinhasPedido.money(500)
      ),
      text
    );
    Assert.isTrue(
      text.contains(
        '2 × ' +
          SUL +
          ' · ' +
          LOBA_PR_LinhasPedido.money(250.5) +
          ' · ' +
          LOBA_PR_LinhasPedido.money(450.9) +
          ' · ' +
          String.format(
            System.Label.LOBA_PR_LinhasPedido_Desconto,
            new List<String>{ '10' }
          )
      ),
      text
    );
    Assert.isTrue(
      text.endsWith(
        String.format(
          System.Label.LOBA_PR_AlterarProposta_PrevOk,
          new List<String>{ quote.QuoteNumber }
        )
      ),
      text
    );
  }

  @IsTest
  static void shouldCallTheTotalAnEstimate_WhenTheRehearsalIsOff() {
    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.reviewQuantities(
      NORTE + ': 5'
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_AlterarProposta_PrevTotalEstimado,
          new List<String>{ LOBA_PR_LinhasPedido.money(1041) }
        )
      ),
      response.resumo
    );
    Assert.isFalse(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_AlterarProposta_PrevTotalReal,
          new List<String>{ LOBA_PR_LinhasPedido.money(1041) }
        )
      )
    );
  }

  @IsTest
  static void shouldGiveTheTokenItsParts_WhenReviewing() {
    Quote quote = LOBA_PR_AlterarPropostaTestHelp.quote();
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.quantidades = NORTE + ': 5';
    request.tirar = 'Beta';

    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(
      LOBA_PR_AlterarPropostaTestHelp.token(request)
    );

    Assert.isTrue(parts.ok(), '' + parts.erro);
    Assert.areEqual(LOBA_PR_Pedido.ALTERAR, parts.acao);
    Assert.areEqual(quote.Id, parts.registo);
    Assert.areEqual(quote.SystemModstamp.getTime(), parts.visto.getTime());
    Assert.areEqual(UserInfo.getUserId(), parts.utilizador);
    Assert.areEqual(
      1,
      ((List<Object>) parts.carga.get(LOBA_PR_AlterarPropostaGravar.KEY_DELETE))
        .size()
    );
    Assert.areEqual(
      1,
      ((List<Object>) parts.carga.get(LOBA_PR_AlterarPropostaGravar.KEY_UPDATE))
        .size()
    );
  }

  @IsTest
  static void shouldWarnAboutLineDiscounts_WhenTheOrgHasADiscountFieldAndALineHasItsOwn() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_DISCOUNT_FIELD, 'Tax');
    Quote quote = LOBA_PR_AlterarPropostaTestHelp.quote();
    QuoteLineItem own = LOBA_PR_AlterarPropostaTestHelp.lines(quote.Id)
      .get(NORTE);
    LOBA_PR_AlterarPropostaTestHelp.setDiscount(own.Id, 3);
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.desconto = '5';

    LOBA_PR_AlterarProposta.Response response = review(request);

    Assert.isTrue(
      response.resumo.contains(
        System.Label.LOBA_PR_AlterarProposta_PrevAvisoDescontos
      ),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_AlterarProposta_MudaDescontoCampo,
          new List<String>{
            System.Label.LOBA_PR_AlterarProposta_SemDesconto,
            '5 %'
          }
        )
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldNotWarn_WhenNoLineHasADiscountOfItsOwn() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_DISCOUNT_FIELD, 'Tax');
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.desconto = '5';

    LOBA_PR_AlterarProposta.Response response = review(request);

    Assert.isFalse(
      response.resumo.contains(
        System.Label.LOBA_PR_AlterarProposta_PrevAvisoDescontos
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldNotWarn_WhenTheLinesCarryTheDiscount() {
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.desconto = '5';

    LOBA_PR_AlterarProposta.Response response = review(request);

    Assert.isFalse(
      response.resumo.contains(
        System.Label.LOBA_PR_AlterarProposta_PrevAvisoDescontos
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldGiveTheDiscountToEveryLineWithoutOneOfItsOwnInTheRequest_WhenTheOrgHasNoDiscountField() {
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.desconto = '10';
    request.descontosLinhas = 'Norte: 3 %';
    request.acrescentar = '1 Gama';

    LOBA_PR_AlterarProposta.Response response = review(request);

    String text = response.resumo;
    Assert.isTrue(
      text.contains(
        String.format(
          System.Label.LOBA_PR_AlterarProposta_MudaDescontoLinha,
          new List<String>{
            NORTE,
            System.Label.LOBA_PR_AlterarProposta_SemDesconto,
            '3 %'
          }
        )
      ),
      text
    );
    for (String name : new List<String>{ SUL, BETA }) {
      Assert.isTrue(
        text.contains(
          String.format(
            System.Label.LOBA_PR_AlterarProposta_MudaDescontoLinha,
            new List<String>{
              name,
              System.Label.LOBA_PR_AlterarProposta_SemDesconto,
              '10 %'
            }
          )
        ),
        text
      );
    }
    Assert.isTrue(
      text.contains(
        '1 × ' +
          GAMA +
          ' · ' +
          LOBA_PR_LinhasPedido.money(60) +
          ' · ' +
          LOBA_PR_LinhasPedido.money(54) +
          ' · ' +
          String.format(
            System.Label.LOBA_PR_LinhasPedido_Desconto,
            new List<String>{ '10' }
          )
      ),
      text
    );
  }

  @IsTest
  static void shouldTakeTheDiscountOff_WhenTheDiscountAskedIsZero() {
    Quote quote = LOBA_PR_AlterarPropostaTestHelp.quote();
    QuoteLineItem discounted = LOBA_PR_AlterarPropostaTestHelp.lines(quote.Id)
      .get(NORTE);
    LOBA_PR_AlterarPropostaTestHelp.setDiscount(discounted.Id, 5);
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.desconto = '0';

    LOBA_PR_AlterarProposta.Response response = review(request);

    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_PR_AlterarProposta_MudaDescontoLinha,
          new List<String>{
            NORTE,
            '5 %',
            System.Label.LOBA_PR_AlterarProposta_SemDesconto
          }
        )
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldSayWhichProposalWasChosen_WhenTheDealHasSeveral() {
    LOBA_PR_TestData.createQuote(
      LOBA_PR_AlterarPropostaTestHelp.quote().OpportunityId,
      'Proposta Alterar Segunda'
    );
    LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
      'rever'
    );
    request.proposta = LOBA_PR_AlterarPropostaTestHelp.DEAL;
    request.acrescentar = '1 Gama';

    LOBA_PR_AlterarProposta.Response response = review(request);

    Assert.isTrue(
      response.resumo.contains(LOBA_PR_PropostaLeitura.RULE_LATEST),
      response.resumo
    );
  }

  @IsTest
  static void shouldSayThatTheProposalIsSomebodyElses_WhenAnotherRepAsks() {
    User rep = LOBA_PR_TestData.createRep();

    LOBA_PR_AlterarProposta.Response response;
    System.runAs(rep) {
      LOBA_PR_AlterarProposta.Request request = LOBA_PR_AlterarPropostaTestHelp.request(
        'rever'
      );
      request.quantidades = NORTE + ': 5';
      response = LOBA_PR_AlterarPropostaTestHelp.run(request);
    }

    Assert.isTrue(response.sucesso, '' + response.erro);
    // The owner's name shows when the rep may read users, and «somebody else» when he may not.
    String ownerName = LOBA_PR_AlterarPropostaTestHelp.quote().Owner.Name;
    Boolean named = response.resumo.contains(
      String.format(
        System.Label.LOBA_PR_AlterarProposta_PrevDeOutro,
        new List<String>{ ownerName }
      )
    );
    Boolean unnamed = response.resumo.contains(
      System.Label.LOBA_PR_AlterarProposta_PrevDeOutroSemNome
    );
    Assert.isTrue(named || unnamed, response.resumo);
  }

  @IsTest
  static void shouldNotSayWhoseTheProposalIs_WhenItIsTheUsersOwn() {
    LOBA_PR_AlterarProposta.Response response = LOBA_PR_AlterarPropostaTestHelp.reviewQuantities(
      NORTE + ': 5'
    );

    Assert.isFalse(
      response.resumo.contains(
        System.Label.LOBA_PR_AlterarProposta_PrevDeOutroSemNome
      ),
      response.resumo
    );
  }
}
