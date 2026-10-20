/**
 * Agent action "LOBA Avaliar produtos" (Passo 6): the pros and cons of catalogue products, by rules
 * (LOBA_ProdutosRegras), for a deal when one is named. Named products (found by the agent with Salesforce's standard
 * Query Records action) are evaluated as asked; with only a deal, the action suggests the catalogue equipment that suits
 * it (the family to replace, or up to 2 per family for a project; only products for the establishment's type). The
 * answer lists each product's specs, pros and cons, best fit first, and returns the products as records for their
 * cards. Never prices: they are the Quotation Manager's. Read-only.
 */
public with sharing class LOBA_AvaliarProdutos {
  public static final String ERROR_NO_PRODUCTS = 'Indica os produtos a avaliar (códigos ou nomes do catálogo) ou a oportunidade.';
  public static final String ERROR_NO_SUGGESTIONS = 'Nenhum equipamento do catálogo indicado para esta oportunidade: ';
  public static final String ERROR_NOT_FOUND = 'Nenhum produto do catálogo corresponde a: ';
  public static final String ERROR_DEAL_NOT_FOUND = 'Oportunidade não encontrada ou sem acesso: ';
  public static final String ERROR_SEVERAL_DEALS = 'Há várias oportunidades com esse nome. Qual delas?';
  @TestVisible
  private static final Integer MAX_PRODUCTS = 5;
  @TestVisible
  private static final Integer MAX_SUGGESTIONS = 8;
  private static final Integer PER_FAMILY = 2;
  /** Families that aren't equipment: never suggested on their own. */
  private static final Set<String> NOT_EQUIPMENT = new Set<String>{
    'Consumiveis',
    'Assistencia tecnica'
  };

  /**
   * The products to evaluate and, optionally, the deal.
   */
  public class Request {
    @InvocableVariable(
      label='Produtos'
      description='Códigos (LOBA-CF-03) ou nomes dos produtos do catálogo, separados por ponto e vírgula (até 5); vazio para sugerir o equipamento indicado para a oportunidade'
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
    @InvocableVariable(
      label='Produtos'
      description='Os produtos avaliados, que o painel mostra como cartões para os abrir'
    )
    public List<Product2> registos;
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
    Boolean named = String.isNotBlank(request.produtos);
    if (!named && String.isBlank(request.oportunidade)) {
      return failure(ERROR_NO_PRODUCTS);
    }
    Opportunity record;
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
      record = LOBA_ProdutoSelector.selectFitFacts(deal.ids[0]);
      if (record == null) {
        return failure(
          ERROR_DEAL_NOT_FOUND + request.oportunidade.trim() + '.'
        );
      }
    }
    LOBA_ProdutosRegras.Facts facts = factsOf(record);
    Date today = Date.today();
    List<LOBA_ProdutosRegras.Evaluation> evaluations;
    if (named) {
      List<Product2> products = match(request.produtos, catalogue);
      if (products.isEmpty()) {
        return failure(ERROR_NOT_FOUND + request.produtos.trim() + '.');
      }
      evaluations = evaluateAll(products, facts, today);
    } else {
      evaluations = suggestions(catalogue, record, facts, today);
      if (evaluations.isEmpty()) {
        return failure(ERROR_NO_SUGGESTIONS + facts.dealName + '.');
      }
    }
    Response response = new Response();
    response.sucesso = true;
    response.avaliacao = text(evaluations, facts, named ? null : record);
    response.registos = new List<Product2>();
    for (LOBA_ProdutosRegras.Evaluation evaluation : evaluations) {
      response.registos.add(evaluation.product);
    }
    return response;
  }

  private static List<LOBA_ProdutosRegras.Evaluation> evaluateAll(
    List<Product2> products,
    LOBA_ProdutosRegras.Facts facts,
    Date today
  ) {
    List<LOBA_ProdutosRegras.Evaluation> evaluations = new List<LOBA_ProdutosRegras.Evaluation>();
    for (Product2 product : products) {
      evaluations.add(LOBA_ProdutosRegras.evaluate(product, facts, today));
    }
    evaluations.sort();
    return evaluations;
  }

  /**
   * The equipment that suits a deal, best fit first: for a replacement only the family to replace (up to 5), else up
   * to 2 per family (up to 8); only products for the establishment's type.
   */
  private static List<LOBA_ProdutosRegras.Evaluation> suggestions(
    List<Product2> catalogue,
    Opportunity record,
    LOBA_ProdutosRegras.Facts facts,
    Date today
  ) {
    String family = record.LOBA_Familia_Substituir__c;
    List<Product2> candidates = new List<Product2>();
    for (Product2 product : catalogue) {
      if (
        NOT_EQUIPMENT.contains(product.Family) ||
        (family != null &&
        product.Family != family) ||
        !suits(product, facts.establishmentType)
      ) {
        continue;
      }
      candidates.add(product);
    }
    List<LOBA_ProdutosRegras.Evaluation> picked = new List<LOBA_ProdutosRegras.Evaluation>();
    Map<String, Integer> countByFamily = new Map<String, Integer>();
    for (
      LOBA_ProdutosRegras.Evaluation evaluation : evaluateAll(
        candidates,
        facts,
        today
      )
    ) {
      Integer inFamily = countByFamily.get(evaluation.product.Family) ?? 0;
      if (family == null && inFamily == PER_FAMILY) {
        continue;
      }
      countByFamily.put(evaluation.product.Family, inFamily + 1);
      picked.add(evaluation);
      if (picked.size() == (family == null ? MAX_SUGGESTIONS : MAX_PRODUCTS)) {
        break;
      }
    }
    return picked;
  }

  /** True when the product is for this type of establishment, or either is unknown. */
  private static Boolean suits(Product2 product, String establishmentType) {
    if (
      String.isBlank(establishmentType) ||
      String.isBlank(product.LOBA_Tipos_Plausiveis__c)
    ) {
      return true;
    }
    return new Set<String>(product.LOBA_Tipos_Plausiveis__c.split(';'))
      .contains(establishmentType);
  }

  /**
   * Products asked for, in the order asked, without repeats (up to MAX_SUGGESTIONS): by code, by family (its name
   * or label, e.g. "Lavagem") or by the words of their name in any order, singular or plural ("fornos combinados").
   */
  private static List<Product2> match(String asked, List<Product2> catalogue) {
    List<Product2> found = new List<Product2>();
    Set<Id> seen = new Set<Id>();
    for (String term : asked.split('[;\\n]')) {
      String wanted = LOBA_Pesquisa.plain(term);
      if (wanted == '') {
        continue;
      }
      List<String> words = singularWords(wanted);
      for (Product2 product : catalogue) {
        if (found.size() == MAX_SUGGESTIONS) {
          return found;
        }
        Boolean sameCode = LOBA_Pesquisa.plain(product.ProductCode) == wanted;
        Boolean sameFamily =
          LOBA_Pesquisa.plain(product.Family) == wanted ||
          LOBA_Pesquisa.plain(
            LOBA_PicklistLabels.labelOf(Product2.Family, product.Family)
          ) == wanted;
        Boolean inName = !words.isEmpty() && hasAll(product.Name, words);
        if ((sameCode || sameFamily || inName) && !seen.contains(product.Id)) {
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

  /**
   * The words that tell products apart, without a final plural "s": 3 letters or more, or with a digit ("6", "1/1");
   * "maquinas de lavar" → maquina, lavar; "forno combinado 6 gn" → forno, combinado, 6.
   */
  private static List<String> singularWords(String plainText) {
    List<String> words = new List<String>();
    for (String word : plainText.split(' ')) {
      if (word.length() >= 3 || word.containsAny('0123456789')) {
        words.add(singular(word));
      }
    }
    return words;
  }

  private static String singular(String word) {
    return word.length() > 3 && word.endsWith('s') ? word.removeEnd('s') : word;
  }

  private static Boolean hasAll(String name, List<String> words) {
    Set<String> nameWords = new Set<String>(
      singularWords(LOBA_Pesquisa.plain(name))
    );
    for (String word : words) {
      if (!nameWords.contains(word)) {
        return false;
      }
    }
    return true;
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

  /** The header says what was evaluated; suggested (a deal without named products) says how they were chosen. */
  private static String text(
    List<LOBA_ProdutosRegras.Evaluation> evaluations,
    LOBA_ProdutosRegras.Facts facts,
    Opportunity suggestedFor
  ) {
    String what;
    if (facts == null) {
      what = 'AVALIAÇÃO dos produtos entre si (sem oportunidade: só eficiência, garantia e ruído)';
    } else if (suggestedFor == null) {
      what = 'AVALIAÇÃO para ' + facts.dealName;
    } else {
      what =
        'SUGESTÕES do catálogo para ' +
        facts.dealName +
        ': equipamento' +
        (String.isBlank(facts.establishmentType)
          ? ''
          : ' indicado para ' +
            LOBA_PicklistLabels.labelOf(
              Account.LOBA_Tipo_Estabelecimento__c,
              facts.establishmentType
            )) +
        (suggestedFor.LOBA_Familia_Substituir__c == null
          ? ', até ' + PER_FAMILY + ' por família'
          : ' da família a substituir (' +
            LOBA_PicklistLabels.labelOf(
              Opportunity.LOBA_Familia_Substituir__c,
              suggestedFor.LOBA_Familia_Substituir__c
            ) +
            ')');
    }
    List<String> lines = new List<String>{
      what + '; o mais indicado primeiro; sem preços (são do Quotation Manager)'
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
