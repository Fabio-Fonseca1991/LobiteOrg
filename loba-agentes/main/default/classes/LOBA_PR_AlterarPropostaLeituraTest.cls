/**
 * Tests of LOBA_PR_AlterarPropostaLeitura: the refusals of a proposal that may not change, the closing of a change (the
 * discount given to the lines, what changes nothing dropped), the lines as they will be, and the reads in user mode.
 * In-memory records for the rules; stored ones for the reads.
 */
@IsTest
private class LOBA_PR_AlterarPropostaLeituraTest {
  private static final Id LINE_ONE = '0QL000000000001AAA';
  private static final Id LINE_TWO = '0QL000000000002AAA';

  @TestSetup
  static void makeData() {
    LOBA_PR_AlterarPropostaTestHelp.setup();
  }

  private static QuoteLineItem line(
    Id id,
    String name,
    Decimal quantity,
    Decimal discount
  ) {
    return (QuoteLineItem) JSON.deserialize(
      JSON.serialize(
        new Map<String, Object>{
          'attributes' => new Map<String, Object>{ 'type' => 'QuoteLineItem' },
          'Id' => id,
          'Quantity' => quantity,
          'UnitPrice' => 100,
          'Discount' => discount,
          'Product2' => new Map<String, Object>{
            'attributes' => new Map<String, Object>{ 'type' => 'Product2' },
            'Name' => name
          }
        }
      ),
      QuoteLineItem.class
    );
  }

  private static Quote quote(String status, Boolean dealClosed) {
    return LOBA_PR_TestData.quote(
      LOBA_PR_TestData.QUOTE_ONE,
      '00000017',
      status,
      0,
      Datetime.now(),
      null,
      LOBA_PR_TestData.DEAL_ONE,
      'Negócio',
      dealClosed,
      null,
      'Cliente'
    );
  }

  private static LOBA_PR_AlterarPropostaLeitura.Mudanca change() {
    LOBA_PR_AlterarPropostaLeitura.Mudanca change = new LOBA_PR_AlterarPropostaLeitura.Mudanca();
    change.proposta = quote('Draft', false);
    change.atuais = new List<QuoteLineItem>{
      line(LINE_ONE, 'Um', 3, null),
      line(LINE_TWO, 'Dois', 2, 5)
    };
    return change;
  }

  private static LOBA_PR_LinhasPedido.Linha newLine(
    String name,
    Decimal price,
    Integer quantity,
    Decimal discount
  ) {
    LOBA_PR_LinhasPedido.Linha added = new LOBA_PR_LinhasPedido.Linha();
    added.entrada = (PricebookEntry) JSON.deserialize(
      JSON.serialize(
        new Map<String, Object>{
          'attributes' => new Map<String, Object>{ 'type' => 'PricebookEntry' },
          'UnitPrice' => price,
          'Product2' => new Map<String, Object>{
            'attributes' => new Map<String, Object>{ 'type' => 'Product2' },
            'Name' => name
          }
        }
      ),
      PricebookEntry.class
    );
    added.quantidade = quantity;
    added.desconto = discount;
    return added;
  }

  @IsTest
  static void shouldAllowAProposalInAnEditableStatus() {
    Assert.isNull(LOBA_PR_AlterarPropostaLeitura.recusa(quote('Draft', false)));
    Assert.isNull(
      LOBA_PR_AlterarPropostaLeitura.recusa(quote('Rejected', false))
    );
  }

  @IsTest
  static void shouldRefuse_WhenTheStatusIsNotEditable() {
    String refused = LOBA_PR_AlterarPropostaLeitura.recusa(
      quote('Presented', false)
    );

    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_AlterarProposta_NaoMuda,
        new List<String>{
          '00000017',
          LOBA_AC_PicklistLabels.labelOf(Schema.Quote.Status, 'Presented')
        }
      ),
      refused
    );
  }

  @IsTest
  static void shouldRefuseAClosedDealFirst_EvenWhenTheStatusIsEditable() {
    Quote closed = quote('Draft', true);

    Assert.areEqual(
      LOBA_PR_NegocioAlvo.closedReason(closed.Opportunity),
      LOBA_PR_AlterarPropostaLeitura.recusa(closed)
    );
  }

  @IsTest
  static void shouldGiveTheDiscountToEveryLineWithoutOneOfItsOwn_WhenTheOrgHasNoDiscountField() {
    LOBA_PR_AlterarPropostaLeitura.Mudanca change = change();
    change.desconto.put(LINE_TWO, 7);
    LOBA_PR_LinhasPedido.Linha plain = newLine('Tres', 60, 1, null);
    LOBA_PR_LinhasPedido.Linha own = newLine('Quatro', 10, 1, 2);
    change.novas = new List<LOBA_PR_LinhasPedido.Linha>{ plain, own };
    change.descontoGeral = 10;

    LOBA_PR_AlterarPropostaLeitura.fechar(change);

    Assert.areEqual(10, change.desconto.get(LINE_ONE));
    Assert.areEqual(
      7,
      change.desconto.get(LINE_TWO),
      'Its own in this request'
    );
    Assert.areEqual(10, plain.desconto);
    Assert.areEqual(2, own.desconto);
  }

  @IsTest
  static void shouldTakeTheDiscountOffEveryLine_WhenTheDiscountAskedIsZero() {
    LOBA_PR_AlterarPropostaLeitura.Mudanca change = change();
    change.descontoGeral = 0;

    LOBA_PR_AlterarPropostaLeitura.fechar(change);

    Assert.isFalse(
      change.desconto.containsKey(LINE_ONE),
      'It has none: nothing changes'
    );
    Assert.isTrue(change.desconto.containsKey(LINE_TWO));
    Assert.isNull(change.desconto.get(LINE_TWO));
  }

  @IsTest
  static void shouldLeaveTheLinesAlone_WhenTheOrgHasADiscountField() {
    LOBA_PR_AlterarPropostaLeitura.Mudanca change = change();
    change.descontoGeral = 10;
    change.campoDesconto = 'Tax';

    LOBA_PR_AlterarPropostaLeitura.fechar(change);

    Assert.isTrue(change.desconto.isEmpty());
  }

  @IsTest
  static void shouldDropWhatChangesNothing_WhenTheValuesAreAlreadyThose() {
    LOBA_PR_AlterarPropostaLeitura.Mudanca change = change();
    change.quantidade.put(LINE_ONE, 3);
    change.quantidade.put(LINE_TWO, 4);
    change.desconto.put(LINE_ONE, null);
    change.desconto.put(LINE_TWO, 5);

    LOBA_PR_AlterarPropostaLeitura.fechar(change);

    Assert.isFalse(change.quantidade.containsKey(LINE_ONE));
    Assert.areEqual(4, change.quantidade.get(LINE_TWO));
    Assert.isTrue(change.desconto.isEmpty());
    Assert.isTrue(change.temMudanca());
  }

  @IsTest
  static void shouldDropACondition_WhenTheProposalAlreadyHasThatValue() {
    LOBA_PR_AlterarPropostaLeitura.Mudanca change = change();
    change.proposta.Description = 'Entrega em duas fases';
    change.condicoes.values.put('Description', 'Entrega em duas fases');
    change.condicoes.order.add('Description');
    change.condicoes.values.put('ExpirationDate', Date.newInstance(2030, 1, 1));
    change.condicoes.order.add('ExpirationDate');

    LOBA_PR_AlterarPropostaLeitura.fechar(change);

    Assert.areEqual(
      new List<String>{ 'ExpirationDate' },
      change.condicoes.order
    );
    Assert.isFalse(change.condicoes.values.containsKey('Description'));
    Assert.isTrue(change.temMudanca());
  }

  @IsTest
  static void shouldDropTheProposalDiscount_WhenTheFieldAlreadyHasIt() {
    LOBA_PR_AlterarPropostaLeitura.Mudanca change = change();
    change.proposta.Tax = 5;
    change.campoDesconto = 'Tax';
    change.descontoGeral = 5;

    LOBA_PR_AlterarPropostaLeitura.fechar(change);

    Assert.isNull(change.descontoGeral);
    Assert.isFalse(change.temMudanca());
  }

  @IsTest
  static void shouldGiveTheLinesAsTheyWillBe_WhenFinished() {
    LOBA_PR_AlterarPropostaLeitura.Mudanca change = change();
    change.sai.add(LINE_ONE);
    change.quantidade.put(LINE_TWO, 4);
    change.desconto.put(LINE_TWO, 10);
    change.novas = new List<LOBA_PR_LinhasPedido.Linha>{
      newLine('Tres', 60, 2, null)
    };

    List<LOBA_PR_AlterarPropostaLeitura.LinhaFinal> lines = LOBA_PR_AlterarPropostaLeitura.finais(
      change
    );

    Assert.areEqual(2, lines.size());
    Assert.areEqual('Dois', lines[0].nome);
    Assert.areEqual(LINE_TWO, lines[0].linhaId);
    Assert.areEqual(4, lines[0].quantidade);
    Assert.areEqual(360, lines[0].total());
    Assert.areEqual('Tres', lines[1].nome);
    Assert.isNull(lines[1].linhaId);
    Assert.areEqual(120, lines[1].total());
  }

  @IsTest
  static void shouldReadFieldsAsNumbers() {
    Quote quote = quote('Draft', false);
    quote.Tax = 7.5;

    Assert.areEqual(7.5, LOBA_PR_AlterarPropostaLeitura.current(quote, 'Tax'));
    Assert.isNull(
      LOBA_PR_AlterarPropostaLeitura.current(quote, 'ShippingHandling')
    );
  }

  @IsTest
  static void shouldSayWhichFieldsMayBeFilledOnAnExistingProposal() {
    Assert.areEqual(
      'Description',
      LOBA_PR_AlterarPropostaLeitura.campoAtualizavel(' description ')
    );
    Assert.isNull(
      LOBA_PR_AlterarPropostaLeitura.campoAtualizavel('QuoteNumber')
    );
    Assert.isNull(
      LOBA_PR_AlterarPropostaLeitura.campoAtualizavel('Nao_Existe__c')
    );
    Assert.isNull(LOBA_PR_AlterarPropostaLeitura.campoAtualizavel(null));
    Assert.isNull(LOBA_PR_AlterarPropostaLeitura.campoAtualizavel('  '));
  }

  @IsTest
  static void shouldReadTheProposalWithItsDealAndTheFieldsAsked() {
    Quote stored = LOBA_PR_AlterarPropostaTestHelp.quote();

    Quote read = LOBA_PR_AlterarPropostaLeitura.quote(
      stored.Id,
      new List<String>{ 'Description', 'description', 'Tax' }
    );

    Assert.areEqual(stored.QuoteNumber, read.QuoteNumber);
    Assert.areEqual(
      LOBA_PR_AlterarPropostaTestHelp.DEAL,
      read.Opportunity.Name
    );
    Assert.isNotNull(read.Pricebook2Id);
    Assert.isNull(LOBA_PR_AlterarPropostaLeitura.quote(null, null));
    Assert.isNull(
      LOBA_PR_AlterarPropostaLeitura.quote(
        LOBA_PR_TestData.QUOTE_TWO,
        new List<String>()
      )
    );
  }

  @IsTest
  static void shouldReadTheLinesInTheirOrder() {
    List<QuoteLineItem> lines = LOBA_PR_AlterarPropostaLeitura.linhas(
      LOBA_PR_AlterarPropostaTestHelp.quote().Id
    );

    Assert.areEqual(3, lines.size());
    Assert.areEqual(
      LOBA_PR_AlterarPropostaTestHelp.NORTE,
      lines[0].Product2.Name
    );
    Assert.areEqual(
      LOBA_PR_AlterarPropostaTestHelp.BETA,
      lines[2].Product2.Name
    );
  }
}
