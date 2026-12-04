/**
 * Tests of LOBA_PR_AtivosNegocioPesquisa: which line and which asset the user's words mean. The matching runs on hand-built
 * lines and options, the empty org having no asset on a deal line; the reading of the assets of a product runs on real Asset
 * records.
 */
@IsTest
private class LOBA_PR_AtivosNegocioPesquisaTest {
  @TestSetup
  static void makeData() {
    LOBA_PR_AtivosNegocioTestHelp.setup();
  }

  private static List<LOBA_PR_AtivosNegocioLeitura.Linha> lines() {
    List<LOBA_PR_AtivosNegocioLeitura.Linha> lines = new List<LOBA_PR_AtivosNegocioLeitura.Linha>();
    for (
      String product : new List<String>{
        'Sprinter 317 Furgão',
        'Sprinter 519 Furgão',
        'Vito Tourer'
      }
    ) {
      LOBA_PR_AtivosNegocioLeitura.Linha line = new LOBA_PR_AtivosNegocioLeitura.Linha();
      line.numero = lines.size() + 1;
      line.produto = product;
      line.quantidade = 1;
      lines.add(line);
    }
    return lines;
  }

  private static LOBA_PR_AtivosNegocioPesquisa.Opcao option(
    String name,
    String serial,
    String state
  ) {
    LOBA_PR_AtivosNegocioPesquisa.Opcao option = new LOBA_PR_AtivosNegocioPesquisa.Opcao();
    option.id = Id.valueOf('02i000000000001AAA');
    option.nome = name;
    option.serie = serial;
    option.estado = state;
    return option;
  }

  private static List<LOBA_PR_AtivosNegocioPesquisa.Opcao> options() {
    return new List<LOBA_PR_AtivosNegocioPesquisa.Opcao>{
      option('BC-54-QM', 'WDB9063', 'Livre'),
      option('BC-54-QN', 'WDB9064', 'Reservado'),
      option('Ação Verde', null, null)
    };
  }

  // ─── Lines ───────────────────────────────────────────────────────────

  @IsTest
  static void shouldPickTheLine_WhenGivenItsNumber() {
    for (
      String words : new List<String>{
        '2',
        'linha 2',
        'Linha nº 2',
        '#2',
        ' 2 '
      }
    ) {
      LOBA_PR_AtivosNegocioPesquisa.EscolhaLinha choice = LOBA_PR_AtivosNegocioPesquisa.linha(
        lines(),
        words
      );

      Assert.isNull(choice.erro, words);
      Assert.areEqual(2, choice.linha.numero, words);
    }
  }

  @IsTest
  static void shouldPickTheLine_WhenTheWordsFitExactlyOneProduct() {
    LOBA_PR_AtivosNegocioPesquisa.EscolhaLinha choice = LOBA_PR_AtivosNegocioPesquisa.linha(
      lines(),
      'FURGAO 519'
    );

    Assert.isNull(choice.erro);
    Assert.areEqual(2, choice.linha.numero);
  }

  @IsTest
  static void shouldPickTheOnlyLine_WhenNoWordsAreGiven() {
    List<LOBA_PR_AtivosNegocioLeitura.Linha> one = new List<LOBA_PR_AtivosNegocioLeitura.Linha>{
      lines()[2]
    };

    Assert.areEqual(
      'Vito Tourer',
      LOBA_PR_AtivosNegocioPesquisa.linha(one, null).linha.produto
    );
  }

  @IsTest
  static void shouldAskWhichLine_WhenNoWordsAreGivenAndThereAreSeveral() {
    LOBA_PR_AtivosNegocioPesquisa.EscolhaLinha choice = LOBA_PR_AtivosNegocioPesquisa.linha(
      lines(),
      ''
    );

    Assert.isNull(choice.linha);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_AtivosNegocio_LinhaPedir,
        new List<String>{ LOBA_PR_AtivosNegocioLeitura.textos(lines()) }
      ),
      choice.erro
    );
  }

  @IsTest
  static void shouldAskWhichLine_WhenTheWordsFitSeveral() {
    LOBA_PR_AtivosNegocioPesquisa.EscolhaLinha choice = LOBA_PR_AtivosNegocioPesquisa.linha(
      lines(),
      'sprinter'
    );

    Assert.isNull(choice.linha);
    Assert.isTrue(choice.erro.contains('Sprinter 317'), choice.erro);
    Assert.isTrue(choice.erro.contains('Sprinter 519'), choice.erro);
    Assert.isFalse(choice.erro.contains('Vito'), choice.erro);
  }

  @IsTest
  static void shouldListTheLines_WhenNoneFitsOrTheNumberIsOutOfRange() {
    for (String words : new List<String>{ 'atego', '9' }) {
      LOBA_PR_AtivosNegocioPesquisa.EscolhaLinha choice = LOBA_PR_AtivosNegocioPesquisa.linha(
        lines(),
        words
      );

      Assert.isNull(choice.linha, words);
      Assert.areEqual(
        String.format(
          System.Label.LOBA_PR_AtivosNegocio_LinhaNenhuma,
          new List<String>{
            words,
            LOBA_PR_AtivosNegocioLeitura.textos(lines())
          }
        ),
        choice.erro,
        words
      );
    }
  }

  @IsTest
  static void shouldReadANumberInTheProductsNameAsWords_WhenItIsOutOfRange() {
    LOBA_PR_AtivosNegocioPesquisa.EscolhaLinha choice = LOBA_PR_AtivosNegocioPesquisa.linha(
      lines(),
      '317'
    );

    Assert.isNull(choice.erro);
    Assert.areEqual(1, choice.linha.numero);
  }

  // ─── Assets ──────────────────────────────────────────────────────────

  @IsTest
  static void shouldPickTheAsset_WhenTheWordsAreItsWholeNameWithoutPunctuation() {
    LOBA_PR_AtivosNegocioPesquisa.EscolhaAtivo choice = LOBA_PR_AtivosNegocioPesquisa.ativo(
      options(),
      'bc 54 qm',
      'Sprinter'
    );

    Assert.isNull(choice.erro);
    Assert.areEqual('BC-54-QM', choice.ativo.nome);
  }

  @IsTest
  static void shouldPickTheAsset_WhenTheWordsAreItsSerialNumber() {
    Assert.areEqual(
      'BC-54-QN',
      LOBA_PR_AtivosNegocioPesquisa.ativo(options(), 'wdb9064', 'Sprinter')
        .ativo.nome
    );
  }

  @IsTest
  static void shouldPickTheAsset_WhenTheWordsLackAccents() {
    Assert.areEqual(
      'Ação Verde',
      LOBA_PR_AtivosNegocioPesquisa.ativo(options(), 'acao', 'Sprinter')
        .ativo.nome
    );
  }

  @IsTest
  static void shouldAskWhichAsset_WhenSeveralFit() {
    LOBA_PR_AtivosNegocioPesquisa.EscolhaAtivo choice = LOBA_PR_AtivosNegocioPesquisa.ativo(
      options(),
      'bc 54',
      'Sprinter'
    );

    Assert.isNull(choice.ativo);
    Assert.areEqual(2, choice.candidatos.size());
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_AtivosNegocio_AtivoVarios,
        new List<String>{
          'Sprinter',
          'bc 54',
          'BC-54-QM (Livre), BC-54-QN (Reservado)'
        }
      ),
      choice.erro
    );
  }

  @IsTest
  static void shouldListAtMostFiveOptions_WhenNoWordsAreGiven() {
    List<LOBA_PR_AtivosNegocioPesquisa.Opcao> many = new List<LOBA_PR_AtivosNegocioPesquisa.Opcao>();
    for (Integer i = 1; i <= 8; i++) {
      many.add(option('Ativo ' + i, null, null));
    }

    LOBA_PR_AtivosNegocioPesquisa.EscolhaAtivo choice = LOBA_PR_AtivosNegocioPesquisa.ativo(
      many,
      null,
      'Sprinter'
    );

    Assert.isNull(choice.ativo);
    Assert.areEqual(5, choice.candidatos.size());
    Assert.isTrue(choice.erro.contains('Ativo 5'), choice.erro);
    Assert.isFalse(choice.erro.contains('Ativo 6'), choice.erro);
  }

  @IsTest
  static void shouldSayNoneFits_WhenTheWordsMatchNoAsset() {
    LOBA_PR_AtivosNegocioPesquisa.EscolhaAtivo choice = LOBA_PR_AtivosNegocioPesquisa.ativo(
      options(),
      'zz-99',
      'Sprinter'
    );

    Assert.isNull(choice.ativo);
    Assert.isTrue(choice.candidatos.isEmpty());
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_AtivosNegocio_AtivoNenhum,
        new List<String>{ 'Sprinter', 'zz-99' }
      ),
      choice.erro
    );
  }

  @IsTest
  static void shouldSayThereAreNoAssets_WhenTheProductHasNone() {
    LOBA_PR_AtivosNegocioPesquisa.EscolhaAtivo choice = LOBA_PR_AtivosNegocioPesquisa.ativo(
      new List<LOBA_PR_AtivosNegocioPesquisa.Opcao>(),
      'bc',
      'Sprinter'
    );

    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_AtivosNegocio_AtivoSemOpcoes,
        new List<String>{ 'Sprinter' }
      ),
      choice.erro
    );
  }

  // ─── Reading the assets ──────────────────────────────────────────────

  @IsTest
  static void shouldReadTheAssetsOfTheProductWithTheirState() {
    Product2 product = [
      SELECT Id
      FROM Product2
      WHERE Name = :LOBA_PR_AtivosNegocioTestHelp.PRODUCT_A
    ];

    List<LOBA_PR_AtivosNegocioPesquisa.Opcao> found = LOBA_PR_AtivosNegocioPesquisa.ativosDoProduto(
      product.Id,
      LOBA_PR_AtivosNegocioTestHelp.config()
    );

    Assert.areEqual(2, found.size());
    Assert.areEqual('AB-12', found[0].nome);
    Assert.areEqual('SN-111', found[0].serie);
    Assert.areEqual('Reservado', found[0].estado);
    Assert.areEqual('AB-12 (Reservado)', found[0].texto());
    Assert.areEqual('CD-34', found[1].nome);
    Assert.isNull(found[1].estado);
  }

  @IsTest
  static void shouldReadAnAssetById_WhenItExists() {
    Asset asset = [SELECT Id FROM Asset WHERE Name = 'EF-56'];
    LOBA_PR_AtivosNegocioLeitura.Config config = LOBA_PR_AtivosNegocioTestHelp.config();
    config.estado = null;

    LOBA_PR_AtivosNegocioPesquisa.Opcao found = LOBA_PR_AtivosNegocioPesquisa.ativoPorId(
      asset.Id,
      config
    );

    Assert.areEqual('EF-56', found.nome);
    Assert.isNull(found.estado);
    Assert.isNull(
      LOBA_PR_AtivosNegocioPesquisa.ativoPorId(
        Id.valueOf('02i000000000001AAA'),
        config
      )
    );
  }
}
