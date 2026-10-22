/**
 * Tests for LOBA_AjustesProdutos: the rep's changes to the proposed products, in his words.
 */
@IsTest
private class LOBA_AjustesProdutosTest {
  private static final List<LOBA_Necessidades.Requisito> NEEDS = LOBA_Necessidades.parse(
    '1. forno combinado 10 GN · 1 · RFP\n2. placa de indução · 1 · RFP\n3. forno de convecção · 1 · RFP'
  );

  @IsTest
  static void shouldReadEveryForm_WhenTheRepChangesSeveralThings() {
    LOBA_AjustesProdutos.Pedido asked = LOBA_AjustesProdutos.parse(
      'Sem o requisito 3; 2 placas, mais barata a 1 e porquê o 1',
      NEEDS
    );

    Assert.isTrue(asked.remover.contains(3), 'Removed');
    Assert.areEqual(2, asked.quantidades.get(2), '2 placas → the hob');
    Assert.isTrue(asked.maisBarato.contains(1), 'Cheaper');
    Assert.isTrue(asked.porque.contains(1), 'Why');
    Assert.isTrue(
      asked.naoPercebi.isEmpty(),
      String.join(asked.naoPercebi, '; ')
    );
  }

  @IsTest
  static void shouldAskBack_WhenAWordFitsTwoRequirements() {
    LOBA_AjustesProdutos.Pedido asked = LOBA_AjustesProdutos.parse(
      '2 fornos',
      NEEDS
    );

    Assert.isTrue(
      asked.quantidades.isEmpty(),
      'Two ovens in the needs: no guess'
    );
    Assert.areEqual('2 fornos', asked.naoPercebi[0], 'Given back as said');
  }

  @IsTest
  static void shouldReadQuantityByNumber_WhenWrittenWithAColon() {
    LOBA_AjustesProdutos.Pedido asked = LOBA_AjustesProdutos.parse(
      'linha 1: 3 unidades',
      NEEDS
    );

    Assert.areEqual(3, asked.quantidades.get(1), 'Quantity');
  }

  @IsTest
  static void shouldAskNothing_WhenBlank() {
    LOBA_AjustesProdutos.Pedido asked = LOBA_AjustesProdutos.parse('  ', NEEDS);

    Assert.isTrue(
      asked.remover.isEmpty() &&
        asked.quantidades.isEmpty() &&
        asked.naoPercebi.isEmpty(),
      'Nothing'
    );
  }
}
