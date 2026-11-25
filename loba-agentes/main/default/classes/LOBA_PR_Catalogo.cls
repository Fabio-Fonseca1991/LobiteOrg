/**
 * Agent action "LOBA Catálogo de produtos": the products a deal can take, with their prices and, when the org keeps
 * stock, the units in stock. Read-only, in user mode. It is the first thing the agent asks before creating a proposal
 * («que produtos posso pôr?»), so the rep never has to guess a name.
 *
 * The deal comes from its name or Id, or from the record open on the rep's page (a deal, a quote or an account;
 * LOBA_AC_Pesquisa.opportunitiesOrPage, which follows the team rule). Several deals give candidates and no list. The
 * list is the deal's own price book (nothing outside it is ever shown), sorted by product name, optionally narrowed by
 * words (name, code or family, without accents or case, in any order) and cut at the limit with «e mais N». The entry
 * reading and the word matching are LOBA_PR_LinhasPedido's.
 *
 * @example
 * "Que produtos posso pôr na Frota Norte?" → oportunidade "Frota Norte"
 * "E carrinhas Mercedes?" (on a deal's page) → registoAberto = the page's Id, procura "Mercedes"
 */
public with sharing class LOBA_PR_Catalogo {
  private static final Integer DEFAULT_LIMIT = 20;
  private static final Integer MAX_LIMIT = 50;
  private static final String SEP = ' · ';

  /** Which deal and which products. */
  public class Request {
    @InvocableVariable(
      label='Oportunidade'
      description='O nome da oportunidade (negócio) ou o seu Id; vazio quando o comercial tem a oportunidade aberta no ecrã'
    )
    public String oportunidade;
    @InvocableVariable(
      label='Registo aberto'
      description='O Id do registo aberto no ecrã do comercial (oportunidade, proposta ou conta), quando existe; usado quando «oportunidade» está vazia ou não encontra nada'
    )
    public String registoAberto;
    @InvocableVariable(
      label='Procura'
      description='Palavras de um produto, um código ou uma família (por exemplo «carrinha» ou «Sprinter 317»); vazio lista todos os produtos'
    )
    public String procura;
    @InvocableVariable(
      label='Limite'
      description='Quantos produtos mostrar: 20 se não for dito, no máximo 50'
    )
    public Integer limite;
  }

  /** The list, the candidates, or why there is neither. */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso = false;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(
      label='Candidatos'
      description='Quando as palavras servem a várias oportunidades: uma por linha, para o comercial escolher'
    )
    public String candidatos = '';
    @InvocableVariable(
      label='Texto'
      description='O cabeçalho (oportunidade e lista de preços) e um produto por linha: nome, código, preço e unidades em stock, por ordem de nome, com «e mais N» quando há mais'
    )
    public String texto;
    @InvocableVariable(
      label='Total'
      description='Quantos produtos correspondem à procura, também os que não couberam no limite'
    )
    public Integer total = 0;
    @InvocableVariable(label='Id da oportunidade')
    public String oportunidadeId = '';
    @InvocableVariable(label='Nome da oportunidade')
    public String oportunidadeNome = '';
  }

  /**
   * Lists the products of each deal's price book (one request per call).
   * @param requests The deal and the words
   * @return One response per request, in order; a second request is refused
   */
  @InvocableMethod(
    label='LOBA Catálogo de produtos'
    description='Lista os produtos que uma oportunidade pode levar (os da sua lista de preços), com preço e, quando a organização o guarda, as unidades em stock; pode filtrar por palavras, código ou família. Usa-a antes de criar ou alterar uma proposta para saber o que há e a que preço; nunca serve para alterar um preço. Só leitura.'
    category='LOBA'
  )
  public static List<Response> listar(List<Request> requests) {
    List<Response> responses = new List<Response>();
    for (Integer i = 0; i < requests.size(); i++) {
      if (i > 0) {
        Response extra = new Response();
        extra.erro = System.Label.LOBA_PR_Geral_UmaDeCadaVez;
        responses.add(extra);
      } else {
        responses.add(readOne(requests[0]));
      }
    }
    return responses;
  }

  private static Response readOne(Request request) {
    Response response = new Response();
    List<String> terms = askedTerms(request);
    if (terms.isEmpty()) {
      response.erro = System.Label.LOBA_PR_Catalogo_PedeNegocio;
      return response;
    }
    LOBA_AC_Pesquisa.Matches chosen = null;
    Map<String, LOBA_AC_Pesquisa.Matches> found = LOBA_AC_Pesquisa.opportunitiesOrPage(
      terms
    );
    for (String term : terms) {
      LOBA_AC_Pesquisa.Matches matches = found.get(term);
      if (chosen == null && matches != null && !matches.ids.isEmpty()) {
        chosen = matches;
      }
    }
    if (chosen == null) {
      response.erro = String.format(
        System.Label.LOBA_PR_Catalogo_SemNegocio,
        new List<String>{ terms[0] }
      );
    } else if (chosen.ids.size() > 1) {
      response.erro = System.Label.LOBA_PR_Catalogo_VariosNegocios;
      response.candidatos = String.join(chosen.labels, '\n');
    } else {
      fill(response, chosen.ids[0], request);
    }
    return response;
  }

  /** The deal's name or Id first, then the record open on the page; blanks and repeats left out. */
  private static List<String> askedTerms(Request request) {
    List<String> terms = new List<String>();
    for (
      String term : new List<String>{
        request.oportunidade,
        request.registoAberto
      }
    ) {
      if (String.isNotBlank(term) && !terms.contains(term.trim())) {
        terms.add(term.trim());
      }
    }
    return terms;
  }

  private static void fill(Response response, Id dealId, Request request) {
    List<Opportunity> deals;
    try {
      deals = [
        SELECT Id, Name, Pricebook2Id, Pricebook2.Name
        FROM Opportunity
        WHERE Id = :dealId
        WITH USER_MODE
      ];
    } catch (QueryException e) {
      deals = new List<Opportunity>();
    }
    if (deals.isEmpty()) {
      response.erro = String.format(
        System.Label.LOBA_PR_Catalogo_SemNegocio,
        new List<String>{ String.valueOf(dealId) }
      );
      return;
    }
    Opportunity deal = deals[0];
    response.oportunidadeId = deal.Id;
    response.oportunidadeNome = deal.Name;
    if (deal.Pricebook2Id == null) {
      response.erro = String.format(
        System.Label.LOBA_PR_Catalogo_SemListaDePrecos,
        new List<String>{ deal.Name }
      );
      return;
    }
    LOBA_PR_LinhasPedido.Entradas entries = LOBA_PR_LinhasPedido.ler(
      deal.Pricebook2Id
    );
    List<PricebookEntry> matched = LOBA_PR_LinhasPedido.filtrar(
      entries.lista,
      request.procura
    );
    response.sucesso = true;
    response.total = matched.size();
    response.texto = text(
      deal,
      entries,
      matched,
      request.procura,
      effectiveLimit(request.limite)
    );
  }

  private static String text(
    Opportunity deal,
    LOBA_PR_LinhasPedido.Entradas entries,
    List<PricebookEntry> matched,
    String words,
    Integer maxLines
  ) {
    String book = deal.Pricebook2.Name;
    List<String> lines = new List<String>{
      String.format(
        System.Label.LOBA_PR_Catalogo_Titulo,
        new List<String>{ deal.Name, book }
      )
    };
    if (matched.isEmpty()) {
      lines.add(
        String.isBlank(words)
          ? String.format(
              System.Label.LOBA_PR_Catalogo_SemProdutos,
              new List<String>{ book }
            )
          : String.format(
              System.Label.LOBA_PR_Catalogo_SemProdutosCom,
              new List<String>{ book, words.trim() }
            )
      );
    }
    for (Integer i = 0; i < Math.min(matched.size(), maxLines); i++) {
      lines.add(productLine(matched[i], entries));
    }
    if (matched.size() > maxLines) {
      lines.add(
        String.format(
          System.Label.LOBA_PR_Catalogo_EMais,
          new List<String>{ String.valueOf(matched.size() - maxLines) }
        )
      );
    }
    return String.join(lines, '\n');
  }

  /** «Name · code · price · N em stock»: the code and the stock only when there are any. */
  private static String productLine(
    PricebookEntry entry,
    LOBA_PR_LinhasPedido.Entradas entries
  ) {
    List<String> parts = new List<String>{ entry.Product2.Name };
    if (String.isNotBlank(entry.Product2.ProductCode)) {
      parts.add(entry.Product2.ProductCode);
    }
    parts.add(LOBA_PR_LinhasPedido.money(entry.UnitPrice));
    Decimal stock = entries.stock(entry);
    if (stock != null) {
      parts.add(
        String.format(
          System.Label.LOBA_PR_Catalogo_EmStock,
          new List<String>{ LOBA_PR_LinhasPedido.qty(stock) }
        )
      );
    }
    return String.join(parts, SEP);
  }

  /**
   * How many products to show.
   * @param howMany What the agent passed
   * @return 20 when blank or below 1, at most 50
   */
  @TestVisible
  private static Integer effectiveLimit(Integer howMany) {
    if (howMany == null || howMany < 1) {
      return DEFAULT_LIMIT;
    }
    return Math.min(howMany, MAX_LIMIT);
  }
}
