/**
 * Tests of LOBA_PR_AtivosNegocioLeitura: how the settings are read, the lines of a deal with the asset on each, and the
 * sentences that show them. The empty org keeps no asset on a deal line, so the reading runs on settings built by hand (the
 * line's product stands in for its asset); the sentences are also tested on hand-built lines.
 */
@IsTest
private class LOBA_PR_AtivosNegocioLeituraTest {
  @TestSetup
  static void makeData() {
    LOBA_PR_AtivosNegocioTestHelp.setup();
  }

  private static LOBA_PR_AtivosNegocioLeitura.Linha line(
    Integer position,
    String product,
    Decimal quantity,
    String asset,
    String state
  ) {
    LOBA_PR_AtivosNegocioLeitura.Linha line = new LOBA_PR_AtivosNegocioLeitura.Linha();
    line.numero = position;
    line.produto = product;
    line.quantidade = quantity;
    if (asset != null) {
      line.ativoId = Id.valueOf('02i000000000001AAA');
      line.ativoNome = asset;
      line.estado = state;
    }
    return line;
  }

  @IsTest
  static void shouldReadNoSettings_WhenNoSettingIsGiven() {
    Assert.isNull(LOBA_PR_AtivosNegocioLeitura.carregar());
  }

  @IsTest
  static void shouldReadNoSettings_WhenTheFieldIsNotALookupToAsset() {
    for (
      String name : new List<String>{ 'Quantity', 'Product2Id', 'NaoExiste__c' }
    ) {
      LOBA_AC_Config.overrides.put(LOBA_AC_Config.LINE_ASSET_FIELD, name);

      Assert.isNull(LOBA_PR_AtivosNegocioLeitura.carregar(), name);
    }
  }

  @IsTest
  static void shouldReadTheLinesInOrderWithTheirAssets_WhenTheSettingsAreGiven() {
    Opportunity deal = LOBA_PR_AtivosNegocioTestHelp.deal(
      LOBA_PR_AtivosNegocioTestHelp.DEAL
    );

    List<LOBA_PR_AtivosNegocioLeitura.Linha> lines = LOBA_PR_AtivosNegocioLeitura.ler(
      deal.Id,
      LOBA_PR_AtivosNegocioTestHelp.config()
    );

    Assert.areEqual(2, lines.size());
    Assert.areEqual(1, lines[0].numero);
    Assert.areEqual(LOBA_PR_AtivosNegocioTestHelp.PRODUCT_A, lines[0].produto);
    Assert.areEqual(2, lines[0].quantidade);
    Assert.areEqual(
      LOBA_PR_AtivosNegocioTestHelp.PRODUCT_A,
      lines[0].ativoNome
    );
    Assert.areEqual('Em stock', lines[0].estado);
    Assert.areEqual(new List<String>{ 'Product Code: PA-1' }, lines[0].extras);
    Assert.areEqual(2, lines[1].numero);
    Assert.areEqual(LOBA_PR_AtivosNegocioTestHelp.PRODUCT_B, lines[1].produto);
    Assert.isNull(lines[1].estado);
  }

  @IsTest
  static void shouldDescribeAnAsset_WithItsStateAndItsFields() {
    Assert.areEqual(
      'AB-12',
      LOBA_PR_AtivosNegocioLeitura.descrever('AB-12', null, null)
    );
    Assert.areEqual(
      'AB-12 (Reservado)',
      LOBA_PR_AtivosNegocioLeitura.descrever(
        'AB-12',
        'Reservado',
        new List<String>()
      )
    );
    Assert.areEqual(
      'AB-12 (Reservado; Cor: Preto)',
      LOBA_PR_AtivosNegocioLeitura.descrever(
        'AB-12',
        'Reservado',
        new List<String>{ 'Cor: Preto' }
      )
    );
    Assert.areEqual(
      'AB-12 (Cor: Preto)',
      LOBA_PR_AtivosNegocioLeitura.descrever(
        'AB-12',
        ' ',
        new List<String>{ 'Cor: Preto' }
      )
    );
  }

  @IsTest
  static void shouldWriteALineWithItsProductQuantityAndAsset() {
    Assert.areEqual(
      '1. Sprinter × 2: AB-12 (Reservado)',
      LOBA_PR_AtivosNegocioLeitura.texto(
        line(1, 'Sprinter', 2, 'AB-12', 'Reservado')
      )
    );
    Assert.areEqual(
      '2. Vito × 1,5: ' + System.Label.LOBA_PR_AtivosNegocio_SemAtivo,
      LOBA_PR_AtivosNegocioLeitura.texto(line(2, 'Vito', 1.5, null, null))
    );
  }

  @IsTest
  static void shouldWriteTheLinesOneToALine() {
    Assert.areEqual(
      '1. Sprinter × 2: AB-12\n2. Vito × 1: ' +
      System.Label.LOBA_PR_AtivosNegocio_SemAtivo,
      LOBA_PR_AtivosNegocioLeitura.textos(
        new List<LOBA_PR_AtivosNegocioLeitura.Linha>{
          line(1, 'Sprinter', 2, 'AB-12', null),
          line(2, 'Vito', 1, null, null)
        }
      )
    );
  }

  @IsTest
  static void shouldCountByState_TheBiggestGroupFirstAndTheLinesWithoutAssetLast() {
    LOBA_PR_AtivosNegocioLeitura.Config config = LOBA_PR_AtivosNegocioTestHelp.config();
    List<LOBA_PR_AtivosNegocioLeitura.Linha> lines = new List<LOBA_PR_AtivosNegocioLeitura.Linha>{
      line(1, 'A', 1, 'X1', 'Vendido'),
      line(2, 'A', 1, 'X2', 'Reservado'),
      line(3, 'A', 1, 'X3', 'Reservado'),
      line(4, 'A', 1, null, null),
      line(5, 'A', 1, null, null),
      line(6, 'A', 1, null, null),
      line(7, 'A', 1, 'X4', null)
    };

    String count = LOBA_PR_AtivosNegocioLeitura.contagem(lines, config);

    Assert.areEqual('2 Reservado, 1 Vendido, 1 com ativo, 3 sem ativo', count);
  }

  @IsTest
  static void shouldCountLinesWithAndWithoutAnAsset_WhenTheOrgKeepsNoState() {
    LOBA_PR_AtivosNegocioLeitura.Config config = LOBA_PR_AtivosNegocioTestHelp.config();
    config.estado = null;

    String count = LOBA_PR_AtivosNegocioLeitura.contagem(
      new List<LOBA_PR_AtivosNegocioLeitura.Linha>{
        line(1, 'A', 1, 'X1', null),
        line(2, 'A', 1, 'X2', null),
        line(3, 'A', 1, null, null)
      },
      config
    );

    Assert.areEqual('2 com ativo, 1 sem ativo', count);
  }

  @IsTest
  static void shouldCountNothing_WhenThereAreNoLines() {
    Assert.areEqual(
      '',
      LOBA_PR_AtivosNegocioLeitura.contagem(
        new List<LOBA_PR_AtivosNegocioLeitura.Linha>(),
        LOBA_PR_AtivosNegocioTestHelp.config()
      )
    );
  }

  @IsTest
  static void shouldSayNoOrders_WhenTheDealHasNone() {
    Opportunity deal = LOBA_PR_AtivosNegocioTestHelp.deal(
      LOBA_PR_AtivosNegocioTestHelp.DEAL
    );

    Assert.isNull(LOBA_PR_AtivosNegocioLeitura.encomendas(deal.Id));
  }

  @IsTest
  static void shouldListTheOrdersOfAPicture_WithTheirStates() {
    LOBA_PR_Resultado.Foto picture = new LOBA_PR_Resultado.Foto();
    picture.encomendasVisiveis = true;
    LOBA_PR_Resultado.EncomendaFoto withState = new LOBA_PR_Resultado.EncomendaFoto();
    withState.numero = '00000100';
    withState.estado = 'Draft';
    LOBA_PR_Resultado.EncomendaFoto withoutState = new LOBA_PR_Resultado.EncomendaFoto();
    withoutState.numero = '00000101';
    picture.encomendas = new List<LOBA_PR_Resultado.EncomendaFoto>{
      withState,
      withoutState
    };

    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_AtivosNegocio_VerEncomendas,
        new List<String>{
          'nº 00000100 (' +
          LOBA_PR_ResultadoFoto.orderStateLabel('Draft') +
          '), nº 00000101'
        }
      ),
      LOBA_PR_AtivosNegocioLeitura.encomendas(picture)
    );
  }

  @IsTest
  static void shouldSayNoOrders_WhenThePictureCouldNotReadThem() {
    LOBA_PR_Resultado.Foto picture = new LOBA_PR_Resultado.Foto();
    LOBA_PR_Resultado.EncomendaFoto order = new LOBA_PR_Resultado.EncomendaFoto();
    order.numero = '00000100';
    picture.encomendas = new List<LOBA_PR_Resultado.EncomendaFoto>{ order };

    Assert.isNull(LOBA_PR_AtivosNegocioLeitura.encomendas(picture));
  }
}
