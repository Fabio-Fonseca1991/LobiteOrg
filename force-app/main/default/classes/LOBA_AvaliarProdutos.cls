/**
 * Agent action "LOBA Avaliar produtos" (Passo 6): the pros and cons of catalogue products, by rules
 * (LOBA_ProdutosRegras), for a deal when one is named. The agent finds the candidates with Salesforce's standard
 * Query Records action (which shows them as cards) and passes their codes here; the answer lists each product's
 * specs, pros and cons, best fit first. Never prices: they are the Quotation Manager's. Read-only.
 */
public with sharing class LOBA_AvaliarProdutos {
  public static final String ERROR_NO_PRODUCTS = 'Indica os produtos a avaliar (códigos ou nomes do catálogo).';
  public static final String ERROR_NOT_FOUND = 'Nenhum produto do catálogo corresponde a: ';
  public static final String ERROR_DEAL_NOT_FOUND = 'Oportunidade não encontrada ou sem acesso: ';
  public static final String ERROR_SEVERAL_DEALS = 'Há várias oportunidades com esse nome. Qual delas?';
  @TestVisible
  private static final Integer MAX_PRODUCTS = 5;

  /**
   * The products to evaluate and, optionally, the deal.
   */
  public class Request {
    @InvocableVariable(
      label='Produtos'
      description='Códigos (LOBA-CF-03) ou nomes dos produtos do catálogo, separados por ponto e vírgula (até 5)'
      required=true
    )
    public String produtos;
    @InvocableVariable(
      label='Oportunidade'
      description='Id ou nome da oportunidade, ou o nome da conta, para comparar com a cozinha; vazio para comparar só os produtos'
    )
    public String oportunidade;
  }

  /**
   * The evaluation, or why there is none.
   */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(
      label='Avaliação'
      description='Uma linha por produto, o mais indicado primeiro: especificações, prós e contras com os números (sem preços)'
    )
    public String avaliacao;
    @InvocableVariable(
      label='Candidatos'
      description='Uma oportunidade por linha quando o nome não é único'
    )
    public String candidatos;
  }

  /**
   * Evaluates the products of each request.
   * @param requests Products and deal
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA Avaliar produtos'
    description='Avalia produtos do catálogo LOBA por regras: especificações, prós e contras face à cozinha de uma oportunidade (refeições, energia, potência, prazo, tipo, gama, eficiência, garantia, ruído), o mais indicado primeiro. Nunca preços.'
    category='LOBA'
  )
  public static List<Response> avaliar(List<Request> requests) {
    List<Product2> catalogue;
    String error;
    try {
      catalogue = LOBA_ProdutoSelector.selectCatalogue();
    } catch (QueryException e) {
      error = 'Não foi possível ler o catálogo: ' + e.getMessage();
    }
    List<String> terms = new List<String>();
    for (Request request : requests) {
      if (String.isNotBlank(request.oportunidade)) {
        terms.add(request.oportunidade);
      }
    }
    Map<String, LOBA_Pesquisa.Matches> deals = terms.isEmpty()
      ? new Map<String, LOBA_Pesquisa.Matches>()
      : LOBA_Pesquisa.opportunities(terms);
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      responses.add(
        error != null
          ? failure(error)
          : respond(request, catalogue, deals.get(request.oportunidade))
      );
    }
    return responses;
  }

  private static Response respond(
    Request request,
    List<Product2> catalogue,
    LOBA_Pesquisa.Matches deal
  ) {
    if (String.isBlank(request.produtos)) {
      return failure(ERROR_NO_PRODUCTS);
    }
    List<Product2> products = match(request.produtos, catalogue);
    if (products.isEmpty()) {
      return failure(ERROR_NOT_FOUND + request.produtos.trim() + '.');
    }
    LOBA_ProdutosRegras.Facts facts;
    if (String.isNotBlank(request.oportunidade)) {
      if (deal == null || deal.ids.isEmpty()) {
        return failure(
          ERROR_DEAL_NOT_FOUND + request.oportunidade.trim() + '.'
        );
      }
      if (deal.ids.size() > 1) {
        Response several = failure(ERROR_SEVERAL_DEALS);
        several.candidatos = String.join(deal.labels, '\n');
        return several;
      }
      facts = factsOf(LOBA_ProdutoSelector.selectFitFacts(deal.ids[0]));
      if (facts == null) {
        return failure(
          ERROR_DEAL_NOT_FOUND + request.oportunidade.trim() + '.'
        );
      }
    }
    Date today = Date.today();
    List<LOBA_ProdutosRegras.Evaluation> evaluations = new List<LOBA_ProdutosRegras.Evaluation>();
    for (Product2 product : products) {
      evaluations.add(LOBA_ProdutosRegras.evaluate(product, facts, today));
    }
    evaluations.sort();
    Response response = new Response();
    response.sucesso = true;
    response.avaliacao = text(evaluations, facts);
    return response;
  }

  /** Products named by code or by name (whole name or words in it), in the order asked, without repeats. */
  private static List<Product2> match(String asked, List<Product2> catalogue) {
    List<Product2> found = new List<Product2>();
    Set<Id> seen = new Set<Id>();
    for (String term : asked.split('[;\\n]')) {
      String wanted = LOBA_Pesquisa.plain(term);
      if (wanted == '') {
        continue;
      }
      for (Product2 product : catalogue) {
        if (found.size() == MAX_PRODUCTS) {
          return found;
        }
        Boolean sameCode = LOBA_Pesquisa.plain(product.ProductCode) == wanted;
        Boolean inName = LOBA_Pesquisa.plain(product.Name).contains(wanted);
        if ((sameCode || inName) && !seen.contains(product.Id)) {
          found.add(product);
          seen.add(product.Id);
          if (sameCode) {
            break;
          }
        }
      }
    }
    return found;
  }

  private static LOBA_ProdutosRegras.Facts factsOf(Opportunity deal) {
    if (deal == null) {
      return null;
    }
    LOBA_ProdutosRegras.Facts facts = new LOBA_ProdutosRegras.Facts();
    facts.dealName = deal.Name;
    facts.energy = deal.LOBA_Energia__c;
    facts.availableKw = deal.LOBA_Potencia_Disponivel_kW__c;
    facts.mealsPerDay = deal.LOBA_Refeicoes_Dia_Previstas__c ??
      deal.Account?.LOBA_Refeicoes_Dia__c;
    facts.openingDate = deal.LOBA_Data_Abertura__c;
    facts.daysToHighSeason = deal.Account?.LOBA_Dias_Ate_Epoca__c?.intValue();
    facts.establishmentType = deal.Account?.LOBA_Tipo_Estabelecimento__c;
    facts.potential = deal.Account?.LOBA_Potencial__c;
    return facts;
  }

  private static String text(
    List<LOBA_ProdutosRegras.Evaluation> evaluations,
    LOBA_ProdutosRegras.Facts facts
  ) {
    List<String> lines = new List<String>{
      'AVALIAÇÃO ' +
      (facts == null
        ? 'dos produtos entre si (sem oportunidade: só eficiência, garantia e ruído)'
        : 'para ' + facts.dealName) +
      '; o mais indicado primeiro; sem preços (são do Quotation Manager)'
    };
    for (Integer i = 0; i < evaluations.size(); i++) {
      LOBA_ProdutosRegras.Evaluation evaluation = evaluations[i];
      lines.add(
        'PRODUTO ' +
          (i + 1) +
          ': ' +
          evaluation.product.Name +
          ' (' +
          evaluation.product.ProductCode +
          ') | ' +
          LOBA_ProdutosRegras.specs(evaluation.product) +
          ' | prós: ' +
          listOrNone(evaluation.pros) +
          ' | contras: ' +
          listOrNone(evaluation.cons)
      );
    }
    return String.join(lines, '\n');
  }

  private static String listOrNone(List<String> items) {
    return items.isEmpty() ? 'nenhum' : String.join(items, '; ');
  }

  private static Response failure(String message) {
    Response response = new Response();
    response.sucesso = false;
    response.erro = message;
    return response;
  }
}
