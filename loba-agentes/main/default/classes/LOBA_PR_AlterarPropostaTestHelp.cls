/**
 * Shared set-up and calls for the tests of LOBA_PR_AlterarProposta (LOBA_PR_AlterarPropostaTest for the refusals and
 * questions of the review, LOBA_PR_AlterarPropostaPrevTest for what the review shows, LOBA_PR_AlterarPropostaGravarTest for
 * the save). Standard objects only: the standard price book, four products, an account with an open deal that has a
 * proposal of three lines and a closed deal that has a proposal of one line.
 */
@IsTest
public class LOBA_PR_AlterarPropostaTestHelp {
  public static final String DEAL = 'Negocio Alterar Alfa';
  public static final String CLOSED_DEAL = 'Negocio Alterar Fechado';
  public static final String QUOTE_NAME = 'Proposta Alterar Alfa';
  public static final String CLOSED_QUOTE_NAME = 'Proposta Alterar Fechada';
  /** In the proposal: 3 at 100. */
  public static final String NORTE = 'Camião Alfa Norte';
  /** In the proposal: 2 at 250,50. */
  public static final String SUL = 'Camião Alfa Sul';
  /** In the proposal: 1 at 40. */
  public static final String BETA = 'Carrinha Beta';
  /** In the price book, not in the proposal: 60. */
  public static final String GAMA = 'Furgão Gama';
  /** The total of the proposal as set up: 3 × 100 + 2 × 250,50 + 40. */
  public static final Decimal TOTAL = 841;

  /** Builds the records the tests share; called from each class's test setup. */
  public static void setup() {
    Account client = LOBA_PR_TestData.createAccount('Cliente Alterar Teste');
    Opportunity open = LOBA_PR_TestData.createDeal(client.Id, DEAL);
    Opportunity closed = LOBA_PR_TestData.createClosedDeal(
      client.Id,
      CLOSED_DEAL,
      true
    );
    PricebookEntry norte = LOBA_PR_TestData.createProduct(NORTE, 100);
    PricebookEntry sul = LOBA_PR_TestData.createProduct(SUL, 250.5);
    PricebookEntry beta = LOBA_PR_TestData.createProduct(BETA, 40);
    LOBA_PR_TestData.createProduct(GAMA, 60);
    LOBA_PR_TestData.createQuoteWithLines(
      open.Id,
      QUOTE_NAME,
      new List<PricebookEntry>{ norte, sul, beta },
      new List<Decimal>{ 3, 2, 1 }
    );
    LOBA_PR_TestData.createQuoteWithLines(
      closed.Id,
      CLOSED_QUOTE_NAME,
      new List<PricebookEntry>{ norte },
      new List<Decimal>{ 1 }
    );
  }

  /**
   * A proposal by name, as a query reads it now.
   * @param name The proposal's name
   * @return The proposal
   */
  public static Quote quote(String name) {
    return [
      SELECT
        Id,
        Name,
        QuoteNumber,
        Status,
        OpportunityId,
        Description,
        ExpirationDate,
        Tax,
        TotalPrice,
        SystemModstamp,
        OwnerId,
        Owner.Name
      FROM Quote
      WHERE Name = :name
      LIMIT 1
    ];
  }

  /**
   * The open deal's proposal, as a query reads it now.
   * @return The proposal
   */
  public static Quote quote() {
    return quote(QUOTE_NAME);
  }

  /**
   * A proposal's lines by product name.
   * @param quoteId The proposal
   * @return The lines, each with Quantity, UnitPrice and Discount
   */
  public static Map<String, QuoteLineItem> lines(Id quoteId) {
    Map<String, QuoteLineItem> byName = new Map<String, QuoteLineItem>();
    for (QuoteLineItem line : [
      SELECT Id, Quantity, UnitPrice, Discount, Product2.Name
      FROM QuoteLineItem
      WHERE QuoteId = :quoteId
    ]) {
      byName.put(line.Product2.Name, line);
    }
    return byName;
  }

  /**
   * A request about the open deal's proposal.
   * @param modo «rever» or «gravar»
   * @return The request, with the proposal's Id
   */
  public static LOBA_PR_AlterarProposta.Request request(String modo) {
    LOBA_PR_AlterarProposta.Request request = new LOBA_PR_AlterarProposta.Request();
    request.modo = modo;
    request.proposta = String.valueOf(quote().Id);
    return request;
  }

  /**
   * One request through the action.
   * @param request The request
   * @return Its response
   */
  public static LOBA_PR_AlterarProposta.Response run(
    LOBA_PR_AlterarProposta.Request request
  ) {
    return LOBA_PR_AlterarProposta.alterar(
        new List<LOBA_PR_AlterarProposta.Request>{ request }
      )
      .get(0);
  }

  /**
   * A review of the open deal's proposal that asks for the quantity of a line.
   * @param words What the user said, as «product: quantity»
   * @return The response
   */
  public static LOBA_PR_AlterarProposta.Response reviewQuantities(
    String words
  ) {
    LOBA_PR_AlterarProposta.Request request = request('rever');
    request.quantidades = words;
    return run(request);
  }

  /**
   * A save with the token a review returned.
   * @param token The review's pedido
   * @return The response
   */
  public static LOBA_PR_AlterarProposta.Response save(String token) {
    LOBA_PR_AlterarProposta.Request request = request('gravar');
    request.pedido = token;
    return run(request);
  }

  /**
   * A review that must have given a token.
   * @param request The review request
   * @return The token
   */
  public static String token(LOBA_PR_AlterarProposta.Request request) {
    LOBA_PR_AlterarProposta.Response response = run(request);
    Assert.isTrue(response.sucesso, 'The review failed: ' + response.erro);
    Assert.isNotNull(response.pedido);
    return response.pedido;
  }

  /**
   * Gives a line a discount of its own, straight in the org (the fields the platform keeps are left alone).
   * @param lineId The line
   * @param percent The discount in percent
   */
  public static void setDiscount(Id lineId, Decimal percent) {
    update new QuoteLineItem(Id = lineId, Discount = percent);
  }

  /**
   * A token for the open deal's proposal built by hand (a save reads only the token).
   * @param payload What the save will write
   * @return The token, as the running user and with the proposal's stamp now
   */
  public static String tokenOf(Map<String, Object> payload) {
    Quote quote = quote();
    return LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.ALTERAR,
      quote.Id,
      quote.SystemModstamp,
      payload
    );
  }
}
