/**
 * Shared set-up and calls for the tests of LOBA_PR_AtualizarNegocio (LOBA_PR_AtualizarNegocioTest for the review,
 * LOBA_PR_AtualizarNegocioGravarTest for the save). Standard objects and the org's own stages only: an account with an
 * open deal and a closed one, the stages read from the org's picklist at run time.
 */
@IsTest
public class LOBA_PR_AtualizarNegocioTestHelp {
  public static final String DEAL = 'Negocio Atualizar Alfa';
  public static final String CLOSED_DEAL = 'Negocio Atualizar Fechado';

  /** Builds the records the tests share; called from each class's test setup. */
  public static void setup() {
    Account client = LOBA_PR_TestData.createAccount('Cliente Atualizar Teste');
    LOBA_PR_TestData.createDeal(client.Id, DEAL);
    LOBA_PR_TestData.createClosedDeal(client.Id, CLOSED_DEAL, true);
  }

  /**
   * A deal by name, as a query reads it now.
   * @param name The deal's name
   * @return The deal
   */
  public static Opportunity deal(String name) {
    return [
      SELECT
        Id,
        Name,
        StageName,
        IsClosed,
        NextStep,
        Description,
        OwnerId,
        Owner.Name,
        SystemModstamp
      FROM Opportunity
      WHERE Name = :name
      LIMIT 1
    ];
  }

  /**
   * An open stage other than the one given, as the org's stage list gives it.
   * @param current The stage to avoid (API value)
   * @return The stage
   */
  public static LOBA_PR_AtualizarNegocioRegras.Etapa openStageOtherThan(
    String current
  ) {
    for (OpportunityStage stage : [
      SELECT ApiName, MasterLabel
      FROM OpportunityStage
      WHERE IsActive = TRUE AND IsClosed = FALSE
      ORDER BY SortOrder
    ]) {
      if (stage.ApiName != current) {
        LOBA_PR_AtualizarNegocioRegras.Etapa found = new LOBA_PR_AtualizarNegocioRegras.Etapa();
        found.valor = stage.ApiName;
        found.rotulo = stage.MasterLabel;
        return found;
      }
    }
    return null;
  }

  /**
   * A request.
   * @param modo «rever» or «gravar»
   * @param oportunidade The deal's name or Id
   * @param etapa The stage in words
   * @param campos The fields in words
   * @return The request
   */
  public static LOBA_PR_AtualizarNegocio.Request request(
    String modo,
    String oportunidade,
    String etapa,
    String campos
  ) {
    LOBA_PR_AtualizarNegocio.Request request = new LOBA_PR_AtualizarNegocio.Request();
    request.modo = modo;
    request.oportunidade = oportunidade;
    request.etapa = etapa;
    request.campos = campos;
    return request;
  }

  /**
   * One request through the action.
   * @param request The request
   * @return Its response
   */
  public static LOBA_PR_AtualizarNegocio.Response run(
    LOBA_PR_AtualizarNegocio.Request request
  ) {
    return LOBA_PR_AtualizarNegocio.atualizar(
        new List<LOBA_PR_AtualizarNegocio.Request>{ request }
      )
      .get(0);
  }

  /**
   * A review of the deal.
   * @param oportunidade The deal's name or Id
   * @param etapa The stage in words; may be null
   * @param campos The fields in words; may be null
   * @return The response
   */
  public static LOBA_PR_AtualizarNegocio.Response review(
    String oportunidade,
    String etapa,
    String campos
  ) {
    return run(request('rever', oportunidade, etapa, campos));
  }

  /**
   * A save with the token a review returned.
   * @param token The review's pedido
   * @return The response
   */
  public static LOBA_PR_AtualizarNegocio.Response save(String token) {
    LOBA_PR_AtualizarNegocio.Request request = request(
      'gravar',
      null,
      null,
      null
    );
    request.pedido = token;
    return run(request);
  }

  /**
   * A review that must have given a token.
   * @param oportunidade The deal's name or Id
   * @param etapa The stage in words; may be null
   * @param campos The fields in words; may be null
   * @return The token
   */
  public static String token(String oportunidade, String etapa, String campos) {
    LOBA_PR_AtualizarNegocio.Response response = review(
      oportunidade,
      etapa,
      campos
    );
    Assert.isTrue(response.sucesso, 'The review failed: ' + response.erro);
    Assert.isNotNull(response.pedido);
    return response.pedido;
  }
}
