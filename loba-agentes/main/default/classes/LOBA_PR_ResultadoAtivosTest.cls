/**
 * Tests of LOBA_PR_Resultado.relatar on pictures built by hand: the assets on the deal's lines counted by state and the
 * deal's orders. An Asset lookup on the deal line and the Order link to a deal do not exist in an empty org, so these
 * paths cannot be driven by records; the pictures carry what a reader would have found there. The standard Asset.Status
 * stands for the org's state field.
 */
@IsTest
private class LOBA_PR_ResultadoAtivosTest {
  @IsTest
  static void shouldCountAssetsByState_WhenTheyChanged() {
    LOBA_PR_Resultado.Foto antes = withAssets(new List<String>{ null });
    LOBA_PR_Resultado.Foto depois = withAssets(
      new List<String>{
        'Installed',
        'Installed',
        'Installed',
        'Purchased',
        'Purchased'
      }
    );

    List<String> report = LOBA_PR_Resultado.relatar(antes, depois, null);

    Assert.areEqual(1, report.size(), String.join(report, ' | '));
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Resultado_Ativos,
        new List<String>{
          String.format(
            System.Label.LOBA_PR_Resultado_ContagemEstado,
            new List<String>{ '3', 'Installed' }
          ) +
          ', ' +
          String.format(
            System.Label.LOBA_PR_Resultado_ContagemEstado,
            new List<String>{ '2', 'Purchased' }
          )
        }
      ),
      report[0]
    );
  }

  @IsTest
  static void shouldSayWhatLinesHaveNoState_WhenAnAssetHasNone() {
    LOBA_PR_Resultado.Foto antes = withAssets(new List<String>());
    LOBA_PR_Resultado.Foto depois = withAssets(
      new List<String>{ 'Installed', null }
    );

    List<String> report = LOBA_PR_Resultado.relatar(antes, depois, null);

    Assert.isTrue(
      report[0]
        .contains(
          String.format(
            System.Label.LOBA_PR_Resultado_SemEstado,
            new List<String>{ '1' }
          )
        )
    );
    Assert.isTrue(report[0].contains('1 Installed'));
  }

  @IsTest
  static void shouldNotReportAssets_WhenTheSameAssetsHaveTheSameStates() {
    LOBA_PR_Resultado.Foto antes = withAssets(
      new List<String>{ 'Installed', 'Purchased' }
    );
    LOBA_PR_Resultado.Foto depois = withAssets(
      new List<String>{ 'Installed', 'Purchased' }
    );
    depois.ativos[0].linhaId = '00k000000000099AAA';

    Assert.isTrue(LOBA_PR_Resultado.relatar(antes, depois, null).isEmpty());
  }

  @IsTest
  static void shouldNotReportAssets_WhenTheOrgDoesNotKeepThem() {
    LOBA_PR_Resultado.Foto antes = withAssets(new List<String>{ 'Installed' });
    LOBA_PR_Resultado.Foto depois = withAssets(new List<String>{ 'Purchased' });
    depois.ativosLidos = false;

    Assert.isTrue(LOBA_PR_Resultado.relatar(antes, depois, null).isEmpty());
  }

  @IsTest
  static void shouldCountWithAndWithoutAsset_WhenThereIsNoStateField() {
    LOBA_PR_Resultado.Foto antes = withAssets(new List<String>{ null });
    antes.estadoCampo = null;
    antes.ativos[0].ativoId = null;
    LOBA_PR_Resultado.Foto depois = withAssets(new List<String>{ 'x', 'y' });
    depois.estadoCampo = null;
    depois.ativos.add(new LOBA_PR_Resultado.AtivoLinha());

    List<String> report = LOBA_PR_Resultado.relatar(antes, depois, null);

    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Resultado_Ativos,
        new List<String>{
          String.format(
            System.Label.LOBA_PR_Resultado_ComAtivo,
            new List<String>{ '2' }
          ) +
          ', ' +
          String.format(
            System.Label.LOBA_PR_Resultado_SemAtivo,
            new List<String>{ '1' }
          )
        }
      ),
      report[0]
    );
  }

  @IsTest
  static void shouldReportANewOrder_WhenOneAppeared() {
    LOBA_PR_Resultado.Foto antes = visible();
    LOBA_PR_Resultado.Foto depois = visible();
    depois.encomendas.add(order('00000100', 'Draft'));
    depois.encomendas.add(order('00000101', null));

    List<String> report = LOBA_PR_Resultado.relatar(antes, depois, null);

    Assert.areEqual(2, report.size());
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Resultado_Encomenda,
        new List<String>{ '00000100', 'Draft' }
      ),
      report[0]
    );
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Resultado_EncomendaSemEstado,
        new List<String>{ '00000101' }
      ),
      report[1]
    );
  }

  @IsTest
  static void shouldNotReportAnOrderAgain_WhenItWasThereBefore() {
    LOBA_PR_Resultado.Foto antes = visible();
    antes.encomendas.add(order('00000100', 'Draft'));
    LOBA_PR_Resultado.Foto depois = visible();
    depois.encomendas.add(order('00000100', 'Draft'));

    Assert.isTrue(LOBA_PR_Resultado.relatar(antes, depois, null).isEmpty());
  }

  /** A picture where every part could be read, with nothing in it. */
  private static LOBA_PR_Resultado.Foto visible() {
    LOBA_PR_Resultado.Foto foto = new LOBA_PR_Resultado.Foto();
    foto.negocioVisivel = true;
    foto.propostasVisiveis = true;
    foto.linhasVisiveis = true;
    foto.encomendasVisiveis = true;
    return foto;
  }

  private static LOBA_PR_Resultado.EncomendaFoto order(
    String orderNumber,
    String state
  ) {
    LOBA_PR_Resultado.EncomendaFoto row = new LOBA_PR_Resultado.EncomendaFoto();
    row.numero = orderNumber;
    row.estado = state;
    return row;
  }

  /** A picture whose lines carry an asset each, in the given states (null: an asset without state). */
  private static LOBA_PR_Resultado.Foto withAssets(List<String> states) {
    LOBA_PR_Resultado.Foto foto = visible();
    foto.ativosLidos = true;
    foto.estadoCampo = 'Status';
    Integer n = 0;
    for (String state : states) {
      LOBA_PR_Resultado.AtivoLinha row = new LOBA_PR_Resultado.AtivoLinha();
      n++;
      row.linhaId =
        '00k00000000000' +
        String.valueOf(n).leftPad(1, '0') +
        'AAA';
      row.ativoId =
        '02i00000000000' +
        String.valueOf(n).leftPad(1, '0') +
        'AAA';
      row.ativoNome = 'Ativo ' + n;
      row.estado = state;
      foto.ativos.add(row);
    }
    return foto;
  }
}
