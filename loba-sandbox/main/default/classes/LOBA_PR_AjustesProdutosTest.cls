/**
 * Tests for LOBA_PR_AjustesProdutos: the rep's changes to the proposed products, in his words.
 * Clone of LOBA_AjustesProdutosTest (Quotation Manager v28), 2026-11-18.
 */
@IsTest
private class LOBA_PR_AjustesProdutosTest {
  private static final List<LOBA_PR_Necessidades.Requisito> NEEDS = LOBA_PR_Necessidades.parse(
    '1. forno combinado 10 GN · 1 · RFP\n2. placa de indução · 1 · RFP\n3. forno de convecção · 1 · RFP'
  );

  @IsTest
  static void shouldReadEveryForm_WhenTheRepChangesSeveralThings() {
    LOBA_PR_AjustesProdutos.Pedido asked = LOBA_PR_AjustesProdutos.parse(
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
    LOBA_PR_AjustesProdutos.Pedido asked = LOBA_PR_AjustesProdutos.parse(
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
  static void shouldTakeItOut_WhenTheQuantityIsZero_AndGiveBackHugeNumbers() {
    LOBA_PR_AjustesProdutos.Pedido asked = LOBA_PR_AjustesProdutos.parse(
      'requisito 2 com 0, requisito 1 com 99999999999',
      NEEDS
    );

    Assert.isTrue(asked.remover.contains(2), '«com 0» takes it out');
    Assert.isFalse(asked.quantidades.containsKey(2), 'No 0 € line');
    Assert.areEqual(
      new List<String>{ 'requisito 1 com 99999999999' },
      asked.naoPercebi,
      'Given back as said'
    );
  }

  @IsTest
  static void shouldReadQuantityByNumber_WhenWrittenWithAColon() {
    LOBA_PR_AjustesProdutos.Pedido asked = LOBA_PR_AjustesProdutos.parse(
      'linha 1: 3 unidades',
      NEEDS
    );

    Assert.areEqual(3, asked.quantidades.get(1), 'Quantity');
  }

  @IsTest
  static void shouldAskNothing_WhenBlank() {
    LOBA_PR_AjustesProdutos.Pedido asked = LOBA_PR_AjustesProdutos.parse(
      '  ',
      NEEDS
    );

    Assert.isTrue(
      asked.remover.isEmpty() &&
        asked.quantidades.isEmpty() &&
        asked.naoPercebi.isEmpty(),
      'Nothing'
    );
  }
}
