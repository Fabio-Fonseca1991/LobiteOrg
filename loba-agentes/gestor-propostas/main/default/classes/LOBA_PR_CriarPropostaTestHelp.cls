/**
 * Shared set-up and calls for the tests of LOBA_PR_CriarProposta (LOBA_PR_CriarPropostaTest for the review,
 * LOBA_PR_CriarPropostaGravarTest for the save). Standard objects only: the standard price book, two products and an
 * account with three deals (open, open and closed).
 */
@IsTest
public class LOBA_PR_CriarPropostaTestHelp {
  public static final String DEAL = 'Negocio Criar Alfa';
  public static final String CLOSED_DEAL = 'Negocio Criar Fechado';
  public static final String PRODUCT_A = 'Produto Criar A';
  public static final String PRODUCT_B = 'Produto Criar B';
  public static final String LINES = '3 Produto Criar A; 2 Produto Criar B';

  /** Builds the records the tests share; called from each class's test setup. */
  public static void setup() {
    Account client = LOBA_PR_TestData.createAccount('Cliente Criar Teste');
    LOBA_PR_TestData.createDeal(client.Id, DEAL);
    LOBA_PR_TestData.createClosedDeal(client.Id, CLOSED_DEAL, true);
    LOBA_PR_TestData.createProduct(PRODUCT_A, 100);
    LOBA_PR_TestData.createProduct(PRODUCT_B, 250.5);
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
        Pricebook2Id,
        AccountId,
        OwnerId,
        Owner.Name,
        SystemModstamp
      FROM Opportunity
      WHERE Name = :name
      LIMIT 1
    ];
  }

  /**
   * A product's standard price book entry.
   * @param name The product's name
   * @return The entry
   */
  public static PricebookEntry entry(String name) {
    return [
      SELECT Id, IsActive, UnitPrice, Product2.Name
      FROM PricebookEntry
      WHERE
        Product2.Name = :name
        AND Pricebook2Id = :Test.getStandardPricebookId()
      LIMIT 1
    ];
  }

  /**
   * A request.
   * @param modo «rever» or «gravar»
   * @param oportunidade The deal's name or Id
   * @param linhas The lines in words
   * @return The request
   */
  public static LOBA_PR_CriarProposta.Request request(
    String modo,
    String oportunidade,
    String linhas
  ) {
    LOBA_PR_CriarProposta.Request request = new LOBA_PR_CriarProposta.Request();
    request.modo = modo;
    request.oportunidade = oportunidade;
    request.linhas = linhas;
    return request;
  }

  /**
   * One request through the action.
   * @param request The request
   * @return Its response
   */
  public static LOBA_PR_CriarProposta.Response run(
    LOBA_PR_CriarProposta.Request request
  ) {
    return LOBA_PR_CriarProposta.criar(
        new List<LOBA_PR_CriarProposta.Request>{ request }
      )
      .get(0);
  }

  /**
   * A review of the deal with the lines.
   * @param oportunidade The deal's name or Id
   * @param linhas The lines in words
   * @return The response
   */
  public static LOBA_PR_CriarProposta.Response review(
    String oportunidade,
    String linhas
  ) {
    return run(request('rever', oportunidade, linhas));
  }

  /**
   * A save with the token a review returned.
   * @param token The review's pedido
   * @return The response
   */
  public static LOBA_PR_CriarProposta.Response save(String token) {
    LOBA_PR_CriarProposta.Request request = request('gravar', null, null);
    request.pedido = token;
    return run(request);
  }

  /**
   * A review that must have given a token.
   * @param request The review request
   * @return The token
   */
  public static String token(LOBA_PR_CriarProposta.Request request) {
    LOBA_PR_CriarProposta.Response response = run(request);
    Assert.isTrue(response.sucesso, 'The review failed: ' + response.erro);
    Assert.isNotNull(response.pedido);
    return response.pedido;
  }
}
