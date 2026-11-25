/**
 * Tests of LOBA_PR_AlterarPropostaPalavras: the user's words about the lines a proposal already has, matched to the lines
 * by product name and code without accents and in any order; a word that fits several lines or none, and a value that
 * cannot be read, are questions. In-memory lines and proposal: nothing is read from the org.
 */
@IsTest
private class LOBA_PR_AlterarPropostaPalavrasTest {
  private static final Id LINE_ONE = '0QL000000000001AAA';
  private static final Id LINE_TWO = '0QL000000000002AAA';
  private static final Id LINE_THREE = '0QL000000000003AAA';

  private static QuoteLineItem line(
    Id id,
    String name,
    String code,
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
            'Name' => name,
            'ProductCode' => code
          }
        }
      ),
      QuoteLineItem.class
    );
  }

  private static List<QuoteLineItem> lines() {
    return new List<QuoteLineItem>{
      line(LINE_ONE, 'Mercedes Sprinter 317', 'S317', 3, null),
      line(LINE_TWO, 'Mercedes Sprinter 317 Longo', 'S317L', 2, 5),
      line(LINE_THREE, 'Camião Vito Ação', null, 1, null)
    };
  }

  private static Quote quote() {
    return LOBA_PR_TestData.quote(
      LOBA_PR_TestData.QUOTE_ONE,
      '00000017',
      'Draft',
      0,
      Datetime.now(),
      null,
      LOBA_PR_TestData.DEAL_ONE,
      'Negócio',
      false,
      null,
      'Cliente'
    );
  }

  private static LOBA_PR_AlterarPropostaLeitura.Mudanca read(
    String tirar,
    String quantidades,
    String descontos
  ) {
    return LOBA_PR_AlterarPropostaPalavras.ler(
      quote(),
      lines(),
      tirar,
      quantidades,
      descontos
    );
  }

  @IsTest
  static void shouldMatchWithoutAccentsAndInAnyOrder_WhenTheWordsFitOneLine() {
    LOBA_PR_AlterarPropostaLeitura.Mudanca change = read(
      'acao CAMIAO; vito',
      null,
      null
    );

    Assert.isNull(change.erro);
    Assert.areEqual(new Set<Id>{ LINE_THREE }, change.sai);
  }

  @IsTest
  static void shouldMatchTheCode_WhenTheWordsAreACode() {
    LOBA_PR_AlterarPropostaLeitura.Mudanca change = read(
      null,
      's317l: 7',
      null
    );

    Assert.isNull(change.erro);
    Assert.areEqual(7, change.quantidade.get(LINE_TWO));
    Assert.areEqual(1, change.quantidade.size());
  }

  @IsTest
  static void shouldPreferTheExactName_WhenOneNameContainsAnother() {
    LOBA_PR_AlterarPropostaLeitura.Mudanca change = read(
      'Mercedes Sprinter 317',
      null,
      null
    );

    Assert.isNull(change.erro);
    Assert.areEqual(new Set<Id>{ LINE_ONE }, change.sai);
  }

  @IsTest
  static void shouldAskWhichLine_WhenSeveralLinesFit() {
    LOBA_PR_AlterarPropostaLeitura.Mudanca change = read(
      'Sprinter',
      null,
      null
    );

    Assert.isTrue(change.sai.isEmpty());
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_AlterarProposta_LinhaVarias,
        new List<String>{
          'Sprinter',
          '2',
          '00000017',
          '1. Mercedes Sprinter 317; 2. Mercedes Sprinter 317 Longo'
        }
      ),
      change.erro
    );
  }

  @IsTest
  static void shouldAskAgain_WhenNoLineFits() {
    LOBA_PR_AlterarPropostaLeitura.Mudanca change = read(
      null,
      null,
      'Atego: 5'
    );

    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_AlterarProposta_LinhaNenhuma,
        new List<String>{ '00000017', 'Atego' }
      ),
      change.erro
    );
  }

  @IsTest
  static void shouldMatchNothing_WhenTheWordsHaveNoLetters() {
    LOBA_PR_AlterarPropostaLeitura.Mudanca change = read('...', null, null);

    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_AlterarProposta_LinhaNenhuma,
        new List<String>{ '00000017', '...' }
      ),
      change.erro
    );
  }

  @IsTest
  static void shouldChangeNothing_WhenTheWordsAreBlank() {
    LOBA_PR_AlterarPropostaLeitura.Mudanca change = read(' ; ', '', null);

    Assert.isNull(change.erro);
    Assert.isFalse(change.temMudanca());
  }

  @IsTest
  static void shouldRefuseAQuantityThatIsNotAWholeNumberOfOneOrMore() {
    for (
      String bad : new List<String>{
        'Vito: 0',
        'Vito: -2',
        'Vito: 2,5',
        'Vito: muitos',
        'Vito: 99999999',
        'Vito',
        ': 3'
      }
    ) {
      LOBA_PR_AlterarPropostaLeitura.Mudanca change = read(null, bad, null);

      Assert.areEqual(
        String.format(
          System.Label.LOBA_PR_AlterarProposta_QuantidadeInvalida,
          new List<String>{ bad }
        ),
        change.erro,
        bad
      );
      Assert.isTrue(change.quantidade.isEmpty(), bad);
    }
  }

  @IsTest
  static void shouldReadAPercentWithACommaOrASign_WhenALineDiscountIsAsked() {
    LOBA_PR_AlterarPropostaLeitura.Mudanca change = read(
      null,
      null,
      'Vito: 2,5 %; S317: 0'
    );

    Assert.isNull(change.erro);
    Assert.areEqual(2.5, change.desconto.get(LINE_THREE));
    Assert.isTrue(change.desconto.containsKey(LINE_ONE));
    Assert.isNull(change.desconto.get(LINE_ONE), 'Zero takes the discount off');
  }

  @IsTest
  static void shouldRefuseALineDiscountThatIsNotAPercent() {
    for (
      String bad : new List<String>{
        'Vito: 101',
        'Vito: -1',
        'Vito: x',
        'Vito',
        ': 5'
      }
    ) {
      LOBA_PR_AlterarPropostaLeitura.Mudanca change = read(null, null, bad);

      Assert.areEqual(
        String.format(
          System.Label.LOBA_PR_AlterarProposta_DescontoLinhaInvalido,
          new List<String>{ bad }
        ),
        change.erro,
        bad
      );
    }
  }

  @IsTest
  static void shouldAskAboutALineThatLeavesAndChanges_WhenBothAreAsked() {
    LOBA_PR_AlterarPropostaLeitura.Mudanca change = read(
      'Vito',
      'Vito: 4',
      'Vito: 3'
    );

    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_AlterarProposta_TiraEMuda,
        new List<String>{ 'Camião Vito Ação' }
      ),
      change.erro
    );
    Assert.isTrue(change.quantidade.isEmpty());
    Assert.isTrue(change.desconto.isEmpty());
  }

  @IsTest
  static void shouldShowEveryQuestionAtOnce_WhenSeveralWordsAreWrong() {
    LOBA_PR_AlterarPropostaLeitura.Mudanca change = read(
      'Atego',
      'Sprinter: 5; Vito: abc',
      null
    );

    Assert.isTrue(change.erro.contains('Atego'), change.erro);
    Assert.isTrue(change.erro.contains('Sprinter'), change.erro);
    Assert.isTrue(change.erro.contains('Vito: abc'), change.erro);
  }
}
