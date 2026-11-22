/**
 * Agent action "LOBA Propor produtos" (Quotation Manager, before confirmation 2; read-only): for each validated
 * requirement the catalogue product, quantity and source, list price and the rules' cons; the requirements with no
 * product; installation and transport; the total at list price against the budget; the kitchen's power and floor;
 * the client's denied quotes; and, on the rep's words, removals, quantities, a cheaper product or why a line is there.
 * Every price and quantity is Apex's: the model only shows them. The lines go back as JSON for "LOBA Gravar produtos".
 * Adding to a proposal that has products (LOBA_AcrescentarProdutos) starts from the deal's current lines instead.
 */
public with sharing class LOBA_ProporProdutos {
  public static final String ERROR_NO_NEEDS = 'Primeiro confirma as necessidades (confirmação 1).';
  public static final String ERROR_NO_NEEDS_LINES = 'Esta oportunidade não tem necessidades gravadas: posso acrescentar produtos às linhas atuais («acrescenta …»); para tirar ou mudar as linhas atuais, muda-as na oportunidade.';
  private static final String PRICE = 'Preco';
  private static final String DENIED = LOBA_QuoteStatus.DENIED;
  private static String RT_CONTRACT {
    get {
      return LOBA_Config.contractRecordType();
    }
  }
  private static final Map<String, String> ASKED_BY = new Map<String, String>{
    'RFP' => 'o RFP pede',
    'reunião' => 'numa reunião pediram',
    'comercial' => 'pediste'
  };

  /** The deal and, optionally, the rep's changes. */
  public class Request {
    @InvocableVariable(
      label='Oportunidade'
      description='Id ou nome da oportunidade'
      required=true
    )
    public String oportunidade;
    @InvocableVariable(
      label='Ajustes'
      description='As palavras do comercial, tal como as disse: «tira o 5», «requisito 2 com 2», «2 placas», «mais barato 1», «porque 1»; vazio para a primeira proposta'
    )
    public String ajustes;
    @InvocableVariable(
      label='Alterações anteriores'
      description='As alterações já aplicadas, como esta ação as devolveu (Alterações aplicadas); vazio na primeira proposta'
    )
    public String anteriores;
    @InvocableVariable(
      label='Acrescentar'
      description='O que o comercial quer acrescentar a uma proposta que já tem produtos, um item por linha: «função · quantidade · fonte» (quantidade ou ?; fonte comercial ou reunião); vazio no resto'
    )
    public String acrescentar;
    @InvocableVariable(
      label='Acrescentados antes'
      description='Os itens já acrescentados nesta proposta, como esta ação os devolveu (Acrescentados); vazio no resto'
    )
    public String acrescentados;
    @InvocableVariable(
      label='Manter as linhas atuais'
      description='Verdadeiro para partir das linhas atuais da oportunidade (depois de acrescentar), em vez das necessidades'
    )
    public Boolean manter;
  }

  /** The proposal, or why there is none. */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(
      label='Proposta'
      description='Uma linha por requisito com produto, quantidade e fonte, preço de tabela e contras; requisitos sem produto; total, cozinha, histórico de recusas'
    )
    public String proposta;
    @InvocableVariable(
      label='Linhas'
      description='As linhas para LOBA Gravar produtos, sem alterar'
    )
    public String linhasJson;
    @InvocableVariable(
      label='Alterações aplicadas'
      description='As alterações do comercial aplicadas até agora (sem os «porque»), para passar na próxima chamada'
    )
    public String ajustes;
    @InvocableVariable(
      label='Candidatos'
      description='Uma oportunidade por linha quando o nome não é único'
    )
    public String candidatos;
    @InvocableVariable(
      label='Produtos'
      description='Os produtos propostos, que o painel mostra como cartões'
    )
    public List<Product2> registos;
    @InvocableVariable(
      label='Acrescentados'
      description='Os itens acrescentados nesta proposta, para a próxima chamada e para gravar com os produtos'
    )
    public String acrescentados = '';
  }

  /**
   * Proposes the products of each deal.
   * @param requests Deals and the rep's changes
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA Propor produtos'
    description='Propõe os produtos do catálogo para as necessidades validadas da oportunidade (quantidade, fonte, preço de tabela, prós e contras, requisitos sem produto, potência da cozinha, recusas anteriores) e aplica as alterações do comercial. Não grava nada.'
    category='LOBA'
  )
  public static List<Response> propor(List<Request> requests) {
    // The agent sends one request at a time; a Flow that sends more gets the rule's answer for the others.
    if (requests.size() > 1) {
      List<Response> responses = propor(new List<Request>{ requests[0] });
      for (Integer i = 1; i < requests.size(); i++) {
        Response extra = new Response();
        extra.sucesso = false;
        extra.erro = LOBA_UmaDeCadaVez.ERROR;
        responses.add(extra);
      }
      return responses;
    }
    String off = LOBA_Capacidades.refusal(LOBA_Capacidades.PRODUCTS);
    if (off != null && !requests.isEmpty()) {
      Response refused = new Response();
      refused.sucesso = false;
      refused.erro = off;
      return new List<Response>{ refused };
    }
    List<String> terms = new List<String>();
    for (Request request : requests) {
      terms.add(request.oportunidade);
    }
    Map<String, LOBA_Pesquisa.Matches> matches = LOBA_Pesquisa.opportunities(
      terms
    );
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      responses.add(
        respond(request, matches.get(request.oportunidade), Date.today())
      );
    }
    return responses;
  }

  private static Response respond(
    Request request,
    LOBA_Pesquisa.Matches match,
    Date today
  ) {
    Response response = new Response();
    response.sucesso = false;
    if (match == null || match.ids.size() != 1) {
      response.erro = match != null &&
        match.ids.size() > 1
        ? LOBA_LerProposta.ERROR_SEVERAL
        : LOBA_LerProposta.ERROR_NOT_FOUND +
          (request.oportunidade ?? '').trim() +
          '.';
      response.candidatos = match != null &&
        match.ids.size() > 1
        ? String.join(match.labels, '\n')
        : null;
      return response;
    }
    LOBA_PropostaContexto.Contexto c = LOBA_PropostaContexto.build(
      match.ids[0],
      today
    );
    if (c == null) {
      response.erro =
        LOBA_LerProposta.ERROR_NOT_FOUND +
        request.oportunidade.trim() +
        '.';
      return response;
    }
    LOBA_AcrescentarProdutos.Inicio start = LOBA_AcrescentarProdutos.inicio(
      c,
      request.manter == true ||
        String.isNotBlank(request.acrescentar) ||
        String.isNotBlank(request.acrescentados),
      request.acrescentados,
      request.acrescentar
    );
    if (start.erro != null) {
      response.erro = start.erro;
      return response;
    }
    // The earlier changes come first, so a new word on the same requirement wins.
    LOBA_AjustesProdutos.Pedido asked = LOBA_AjustesProdutos.parse(
      String.join(
        new List<String>{ request.anteriores ?? '', request.ajustes ?? '' },
        '; '
      ),
      start.necessidades
    );
    // «Acrescenta X» now brings back an X he took out in an earlier turn (not one he takes out in the same words).
    Set<Integer> takenNow = LOBA_AjustesProdutos.parse(
        request.ajustes,
        start.necessidades
      )
      .remover;
    for (Integer n : start.agora) {
      if (!takenNow.contains(n)) {
        asked.remover.remove(n);
      }
    }
    Proposal built = new Proposal(c, start, asked, today);
    response.sucesso = true;
    response.proposta = built.text();
    response.linhasJson = built.json();
    response.ajustes = LOBA_AjustesProdutos.texto(asked);
    response.registos = built.cards;
    response.acrescentados = LOBA_AcrescentarProdutos.texto(start.ditas);
    return response;
  }

  /** One proposal being built. */
  private class Proposal {
    LOBA_PropostaContexto.Contexto c;
    LOBA_ProdutosRegras.Facts facts;
    LOBA_AjustesProdutos.Pedido asked;
    Date today;
    Boolean deniedOnPrice = false;
    Map<String, PricebookEntry> byCode = new Map<String, PricebookEntry>();
    List<LOBA_Quantidades.Linha> lines = new List<LOBA_Quantidades.Linha>();
    List<LOBA_Quantidades.Linha> derived = new List<LOBA_Quantidades.Linha>();
    List<String> out = new List<String>();
    List<Product2> cards = new List<Product2>();

    Proposal(
      LOBA_PropostaContexto.Contexto c,
      LOBA_AcrescentarProdutos.Inicio start,
      LOBA_AjustesProdutos.Pedido asked,
      Date today
    ) {
      this.c = c;
      this.asked = asked;
      this.today = today;
      facts = LOBA_AvaliarProdutos.factsOf(c.deal);
      for (PricebookEntry entry : c.catalogo) {
        byCode.put(entry.Product2.ProductCode, entry);
      }
      for (Quote proposal : all()) {
        deniedOnPrice |=
          proposal.Status == DENIED &&
          proposal.LOBA_Motivo_Recusa__c == PRICE &&
          !proposal.LOBA_Substituida__c;
      }
      out.add('PRODUTOS para ' + c.deal.Name + ' (preços de tabela, sem IVA):');
      // Adding: the current lines as the client saw them, then only the added requirements.
      for (LOBA_Quantidades.Linha line : start.linhas) {
        if (!asked.remover.contains(line.requisito)) {
          lines.add(line);
          cards.add(line.entrada.Product2);
          out.addAll(
            LOBA_AcrescentarProdutos.mantida(
              line,
              start,
              asked,
              c.catalogo,
              facts
            )
          );
        }
      }
      for (LOBA_Necessidades.Requisito need : start.aPropor()) {
        if (!asked.remover.contains(need.numero)) {
          add(need);
        }
      }
      derived = LOBA_Quantidades.derived(
        lines,
        c.deal.Account.LOBA_Regiao__c,
        byCode
      );
      for (LOBA_Quantidades.Linha line : derived) {
        out.add(
          '- ' +
            line.entrada.Product2.Name +
            ' · ' +
            line.quantidade +
            ' · ' +
            money(line)
        );
        cards.add(line.entrada.Product2);
      }
      summary();
    }

    void add(LOBA_Necessidades.Requisito need) {
      if (asked.quantidades.containsKey(need.numero)) {
        need.quantidade = asked.quantidades.get(need.numero);
        need.fonte = 'comercial';
      }
      LOBA_CorresponderProdutos.Resultado found = LOBA_CorresponderProdutos.match(
        need,
        c.catalogo,
        facts,
        today
      );
      String head = '- (' + need.numero + ') ' + need.funcao + ' → ';
      if (found.produto == null) {
        out.add(head + found.motivo);
        return;
      }
      LOBA_Quantidades.Linha line = LOBA_Quantidades.of(
        need,
        found.entrada,
        facts?.mealsPerDay,
        contractYears()
      );
      lines.add(line);
      cards.add(found.produto);
      LOBA_ProdutosRegras.Evaluation rules = LOBA_ProdutosRegras.evaluate(
        found.produto,
        facts,
        today
      );
      out.add(
        head +
          found.produto.Name +
          ' · ' +
          line.quantidade +
          ' (' +
          line.fonte +
          ') · ' +
          money(line) +
          (rules.cons.isEmpty()
            ? ''
            : ' · contras: ' + String.join(rules.cons, '; '))
      );
      if (
        asked.maisBarato.contains(need.numero) ||
        (deniedOnPrice &&
        line.entrada.Product2.LOBA_Classe_Linha__c == 'Equipamento')
      ) {
        LOBA_CorresponderProdutos.Alternativa cheaper = LOBA_CorresponderProdutos.alternativa(
          found.entrada,
          c.catalogo,
          facts
        );
        out.add(
          '  mais barato: ' +
          (cheaper.produto == null
            ? 'nenhum' +
              (facts?.mealsPerDay == null
                ? ''
                : ' que sirva as ' +
                  LOBA_PropostaContexto.num(facts.mealsPerDay) +
                  ' refeições/dia')
            : cheaper.diferencas)
        );
      }
      if (asked.porque.contains(need.numero)) {
        out.add(why(need, found, rules));
      }
    }

    String why(
      LOBA_Necessidades.Requisito need,
      LOBA_CorresponderProdutos.Resultado found,
      LOBA_ProdutosRegras.Evaluation rules
    ) {
      List<String> parts = new List<String>{
        (ASKED_BY.get(need.fonte) ?? 'pedido') +
        ' «' +
        need.funcao +
        '»',
        'Prós: ' + (rules.pros.isEmpty() ? '—' : String.join(rules.pros, '; ')),
        'Contras: ' +
        (rules.cons.isEmpty() ? '—' : String.join(rules.cons, '; '))
      };
      if (!found.alternativas.isEmpty()) {
        parts.add('também serviria: ' + found.alternativas[0].Name);
      }
      for (Quote proposal : all()) {
        for (QuoteLineItem item : proposal.QuoteLineItems) {
          if (
            item.Product2.ProductCode == found.produto.ProductCode &&
            proposal.Status == DENIED
          ) {
            parts.add(
              'esteve na proposta nº ' +
                proposal.QuoteNumber +
                ', recusada' +
                (proposal.LOBA_Motivo_Recusa__c == null
                  ? ''
                  : ' por ' +
                    LOBA_PicklistLabels.labelOf(
                        Quote.LOBA_Motivo_Recusa__c,
                        proposal.LOBA_Motivo_Recusa__c
                      )
                      .toLowerCase()) +
                (String.isBlank(proposal.LOBA_Palavras_Cliente__c)
                  ? ''
                  : ' («' + proposal.LOBA_Palavras_Cliente__c + '»)')
            );
          }
        }
      }
      return 'PORQUÊ (' +
        need.numero +
        ') ' +
        found.produto.Name +
        ': ' +
        String.join(parts, '; ');
    }

    void summary() {
      Decimal total = 0;
      for (LOBA_Quantidades.Linha line : allLines()) {
        total += line.entrada.UnitPrice * line.quantidade;
      }
      Decimal budget = c.deal.LOBA_Orcamento_Indicado__c;
      out.add(
        'TOTAL ' +
          LOBA_OpportunityContextFormatter.formatMoney(total) +
          ' a preços de tabela, sem IVA' +
          (budget == null
            ? ''
            : ' · orçamento indicado ' +
              LOBA_OpportunityContextFormatter.formatMoney(budget))
      );
      LOBA_CozinhaTotais.Totais totals = LOBA_CozinhaTotais.of(
        allLines(),
        c.deal,
        LOBA_RegrasProposta.get().avisoKwPct
      );
      out.add('COZINHA ' + totals.linha());
      if (!totals.avisos.isEmpty()) {
        out.add('AVISOS ' + String.join(totals.avisos, '; '));
      }
      if (!totals.riscos.isEmpty()) {
        out.add('RISCOS ' + String.join(totals.riscos, '; '));
      }
      String history = LOBA_HistoricoPropostas.resumo(all());
      if (history != null) {
        out.add('HISTÓRICO ' + history);
      }
      if (!asked.naoPercebi.isEmpty()) {
        out.add('NÃO PERCEBI ' + String.join(asked.naoPercebi, '; '));
      }
    }

    List<Quote> all() {
      List<Quote> quotes = new List<Quote>(c.propostasDeal);
      quotes.addAll(c.propostasConta);
      return quotes;
    }

    List<LOBA_Quantidades.Linha> allLines() {
      List<LOBA_Quantidades.Linha> all = new List<LOBA_Quantidades.Linha>(
        lines
      );
      all.addAll(derived);
      return all;
    }

    String text() {
      return String.join(out, '\n');
    }

    /** A contract deal's length in years (its contract line is one per year), else null. */
    Integer contractYears() {
      return c.deal.RecordType?.DeveloperName == RT_CONTRACT &&
        c.deal.LOBA_Duracao_Contrato_Anos__c != null
        ? Integer.valueOf(c.deal.LOBA_Duracao_Contrato_Anos__c)
        : null;
    }

    String json() {
      List<Map<String, Object>> rows = new List<Map<String, Object>>();
      for (LOBA_Quantidades.Linha line : allLines()) {
        Map<String, Object> row = new Map<String, Object>{
          'requisito' => line.requisito,
          'codigo' => line.entrada.Product2.ProductCode,
          'quantidade' => line.quantidade,
          'fonte' => line.fonte
        };
        // A current line is saved again with its own Description (a loaded line may have none).
        if (line.naProposta) {
          row.put('descricao', line.descricao);
        }
        rows.add(row);
      }
      return JSON.serialize(rows);
    }
  }

  private static String money(LOBA_Quantidades.Linha line) {
    return LOBA_OpportunityContextFormatter.formatMoney(
      line.entrada.UnitPrice * line.quantidade
    );
  }
}
