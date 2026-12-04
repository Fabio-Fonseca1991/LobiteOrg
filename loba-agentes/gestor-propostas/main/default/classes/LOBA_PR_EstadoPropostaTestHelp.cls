/**
 * Shared set-up and calls for the tests of LOBA_PR_EstadoProposta (LOBA_PR_EstadoPropostaTest for the review,
 * LOBA_PR_EstadoPropostaGravarTest for the save). Standard objects only: the standard price book, an account with an open
 * and a closed deal. Standard Quote fields stand in for a client's optional fields: Tax («needs approval» when not zero)
 * and Description («what is missing», and the field filled when accepting or refusing).
 */
@IsTest
public class LOBA_PR_EstadoPropostaTestHelp {
  public static final String DEAL = 'Negocio Estado Alfa';
  public static final String CLOSED_DEAL = 'Negocio Estado Fechado';
  /** The stage the tests offer after an acceptance. */
  public static final String NEGOTIATION = 'Negotiation/Review';

  /** Builds the records the tests share; called from each class's test setup. */
  public static void setup() {
    Account client = LOBA_PR_TestData.createAccount('Cliente Estado Teste');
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
      SELECT Id, Name, StageName, IsClosed, AccountId
      FROM Opportunity
      WHERE Name = :name
      LIMIT 1
    ];
  }

  /**
   * A stored proposal on a deal, in the given status (written as the administrator).
   * @param dealName The deal's name
   * @param name The proposal's name
   * @param status A Quote.Status API value; null keeps the org's default
   * @return The proposal as stored
   */
  public static Quote quote(String dealName, String name, String status) {
    Quote created = LOBA_PR_TestData.createQuote(deal(dealName).Id, name);
    if (status != null) {
      update new Quote(Id = created.Id, Status = status);
    }
    return stored(created.Id);
  }

  /**
   * A proposal as stored now.
   * @param quoteId The proposal
   * @return Its status, stamp and the stand-in fields
   */
  public static Quote stored(Id quoteId) {
    return [
      SELECT
        Id,
        Name,
        QuoteNumber,
        Status,
        OpportunityId,
        Tax,
        Description,
        SystemModstamp,
        CreatedById
      FROM Quote
      WHERE Id = :quoteId
    ];
  }

  /**
   * A request.
   * @param modo «rever» or «gravar»
   * @param proposta The proposal's number, name or Id
   * @param passo «apresentar», «aceitar» or «recusar»
   * @return The request
   */
  public static LOBA_PR_EstadoProposta.Request request(
    String modo,
    String proposta,
    String passo
  ) {
    LOBA_PR_EstadoProposta.Request request = new LOBA_PR_EstadoProposta.Request();
    request.modo = modo;
    request.proposta = proposta;
    request.passo = passo;
    return request;
  }

  /**
   * One request through the action.
   * @param request The request
   * @return Its response
   */
  public static LOBA_PR_EstadoProposta.Response run(
    LOBA_PR_EstadoProposta.Request request
  ) {
    return LOBA_PR_EstadoProposta.tratar(
        new List<LOBA_PR_EstadoProposta.Request>{ request }
      )
      .get(0);
  }

  /**
   * A review of the proposal for the step.
   * @param proposta The proposal's number, name or Id
   * @param passo The step
   * @return The response
   */
  public static LOBA_PR_EstadoProposta.Response review(
    String proposta,
    String passo
  ) {
    return run(request('rever', proposta, passo));
  }

  /**
   * A save with the token a review returned.
   * @param token The review's pedido
   * @return The response
   */
  public static LOBA_PR_EstadoProposta.Response save(String token) {
    LOBA_PR_EstadoProposta.Request request = request('gravar', null, null);
    request.pedido = token;
    return run(request);
  }

  /**
   * A review that must have given a token.
   * @param request The review request
   * @return The token
   */
  public static String token(LOBA_PR_EstadoProposta.Request request) {
    LOBA_PR_EstadoProposta.Response response = run(request);
    Assert.isTrue(response.sucesso, 'The review failed: ' + response.erro);
    Assert.isNotNull(response.pedido);
    return response.pedido;
  }

  /**
   * A review token for the proposal and the step.
   * @param quoteId The proposal
   * @param passo The step
   * @return The token
   */
  public static String token(Id quoteId, String passo) {
    return token(request('rever', String.valueOf(quoteId), passo));
  }

  /**
   * The label of a Quote.Status value.
   * @param status The API value
   * @return The org's label
   */
  public static String label(String status) {
    return LOBA_AC_PicklistLabels.labelOf(Quote.Status, status);
  }
}
