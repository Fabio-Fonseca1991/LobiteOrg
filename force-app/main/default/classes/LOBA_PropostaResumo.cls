/**
 * The quote a deal's saved lines make (Quotation Manager, confirmation 3), computed once for "LOBA Preparar proposta"
 * (read) and "LOBA Criar proposta" (write): the lines at list price, the discount rule (LOBA_DescontosProposta) on its
 * class, the gift chemicals, the totals, whether the rep's manager must approve (total above the limit or a line
 * discount above what the rep gives alone, as Quote.LOBA_Precisa_Aprovacao__c says), the risks and doubts, and the
 * acceptance rates. Nothing is written here.
 */
public with sharing class LOBA_PropostaResumo {
  public static final String ERROR_NO_LINES = 'A oportunidade não tem produtos: confirma-os primeiro (confirmação 2).';
  public static final String ERROR_IN_REVIEW = 'Há uma proposta desta oportunidade em aprovação: retira-a da aprovação antes de criar outra.';
  public static final String ERROR_CLOSED = 'A oportunidade está fechada: uma proposta nova precisa de uma oportunidade aberta.';
  private static final String GIFT = LOBA_OfertaQuimico.GIFT;
  private static final String STATUS_IN_REVIEW = LOBA_QuoteStatus.IN_REVIEW;
  private static final Set<String> APPROVED_OR_LATER = LOBA_QuoteStatus.approvedOrLater();

  /** Why there is no quote, or null. */
  public String erro;
  /** The deal's quote waiting for the manager: the summary is only to read, Criar refuses. */
  public Quote emAprovacao;
  /** The deal's current quote is past the review (Approved, Presented, Accepted or Denied): this summary is a new version with today's rules. */
  public Quote enviada;
  /** A new client's first purchase qualifies and the rep hasn't said his %. */
  public Boolean pedePercentagem = false;
  /** The rep's % as read (0 to 10), or null when he hasn't said one. */
  public Integer percentagem;
  public LOBA_PropostaContexto.Contexto c;
  public LOBA_DescontosProposta.Decisao decisao;
  /** The quote lines to insert, gifts last (no QuoteId yet). */
  public List<QuoteLineItem> linhas = new List<QuoteLineItem>();
  public Map<Id, Product2> produtos = new Map<Id, Product2>();
  public Decimal totalTabela = 0;
  public Decimal totalFinal = 0;
  public Decimal maiorDesconto = 0;
  public Boolean precisaAprovacao = false;
  public List<String> motivosAprovacao = new List<String>();
  public LOBA_RiscosProposta.Lista riscos = new LOBA_RiscosProposta.Lista();
  public LOBA_AceitacaoPropostas.Taxas taxas;

  /**
   * Computes the quote of a deal.
   * @param opportunityId Deal
   * @param percentWords The rep's % for a first purchase, in his words, or blank
   * @param today Today
   * @return The summary; erro set when there is no quote to make
   */
  public static LOBA_PropostaResumo build(
    Id opportunityId,
    String percentWords,
    Date today
  ) {
    LOBA_PropostaResumo r = new LOBA_PropostaResumo();
    r.c = LOBA_PropostaContexto.build(opportunityId, today);
    if (r.c == null) {
      r.erro = LOBA_LerProposta.ERROR_NOT_FOUND + opportunityId + '.';
      return r;
    }
    // A won or lost deal keeps the products and amount it closed with (the purchases and similar deals read them).
    if (r.c.deal.IsClosed == true) {
      r.erro = ERROR_CLOSED;
      return r;
    }
    // Latest first: the first one not replaced is the deal's current quote.
    for (Quote proposal : r.c.propostasDeal) {
      if (proposal.Status == STATUS_IN_REVIEW) {
        r.emAprovacao = proposal;
        break;
      }
      if (!proposal.LOBA_Substituida__c) {
        r.enviada = APPROVED_OR_LATER.contains(proposal.Status)
          ? proposal
          : null;
        break;
      }
    }
    Integer percent;
    if (String.isNotBlank(percentWords)) {
      try {
        percent = LOBA_PercentagemComercial.parse(percentWords);
      } catch (LOBA_PercentagemComercial.InvalidaException e) {
        r.erro = e.getMessage();
        return r;
      }
    }
    r.percentagem = percent;
    Map<Id, PricebookEntry> byId = new Map<Id, PricebookEntry>(r.c.catalogo);
    Map<Id, PricebookEntry> byProduct = new Map<Id, PricebookEntry>();
    for (PricebookEntry entry : r.c.catalogo) {
      byProduct.put(entry.Product2Id, entry);
      r.produtos.put(entry.Product2Id, entry.Product2);
    }
    List<OpportunityLineItem> items = new List<OpportunityLineItem>();
    Decimal equipment = 0;
    for (OpportunityLineItem item : r.c.deal.OpportunityLineItems) {
      PricebookEntry entry = byId.get(item.PricebookEntryId);
      if (entry == null || item.Description == GIFT) {
        continue;
      }
      items.add(item);
      r.linhas.add(
        new QuoteLineItem(
          PricebookEntryId = entry.Id,
          Product2Id = entry.Product2Id,
          Quantity = item.Quantity,
          UnitPrice = entry.UnitPrice,
          Description = item.Description
        )
      );
      if (entry.Product2.LOBA_Classe_Linha__c == 'Equipamento') {
        equipment += entry.UnitPrice * item.Quantity;
      }
    }
    if (r.linhas.isEmpty()) {
      r.erro = ERROR_NO_LINES;
      return r;
    }
    LOBA_RegrasProposta.Limites limits = LOBA_RegrasProposta.get();
    r.decisao = LOBA_DescontosProposta.decide(
      r.c.deal,
      r.c.comprador,
      equipment,
      percent,
      limits,
      today
    );
    r.pedePercentagem = r.decisao.pedePercentagem;
    LOBA_DescontosProposta.apply(r.decisao, r.linhas, r.produtos);
    r.linhas.addAll(
      LOBA_OfertaQuimico.lines(r.c.deal, r.c.comprador, r.linhas, byProduct)
    );
    r.totals(limits);
    r.riscos = LOBA_RiscosProposta.of(
      r.c,
      LOBA_Quantidades.fromItems(items, r.c.catalogo),
      r.totalFinal,
      today
    );
    List<Quote> quotes = new List<Quote>(r.c.propostasDeal);
    quotes.addAll(r.c.propostasConta);
    r.taxas = LOBA_AceitacaoPropostas.of(
      r.c.deal,
      LOBA_OpportunityContextSelector.selectClosedOpportunities(
        new Set<Id>{ r.c.deal.RecordTypeId },
        new Set<Id>{ r.c.deal.Id },
        today.addDays(-365),
        today
      ),
      quotes
    );
    return r;
  }

  private void totals(LOBA_RegrasProposta.Limites limits) {
    for (QuoteLineItem line : linhas) {
      Decimal gross = line.UnitPrice * line.Quantity;
      totalFinal += gross * (1 - (line.Discount ?? 0) / 100);
      if (line.LOBA_Oferta__c != true) {
        totalTabela += gross;
        maiorDesconto = Math.max(maiorDesconto, line.Discount ?? 0);
      }
    }
    totalFinal = totalFinal.setScale(2, System.RoundingMode.HALF_UP);
    if (totalFinal > limits.limiteAprovacao) {
      motivosAprovacao.add(
        'total de ' +
          money(totalFinal) +
          ' acima de ' +
          money(limits.limiteAprovacao)
      );
    }
    if (maiorDesconto > limits.descontoSemAprovacao) {
      motivosAprovacao.add(
        'desconto de ' +
          LOBA_PropostaContexto.num(maiorDesconto) +
          ' % acima de ' +
          LOBA_PropostaContexto.num(limits.descontoSemAprovacao) +
          ' %'
      );
    }
    precisaAprovacao = !motivosAprovacao.isEmpty();
  }

  /**
   * The approval line.
   * @return E.g. "Precisa de aprovação do teu gestor: desconto de 8 % acima de 5 %."
   */
  public String aprovacao() {
    return precisaAprovacao
      ? 'Precisa de aprovação do teu gestor: ' +
        String.join(motivosAprovacao, '; ') +
        '.'
      : 'Não precisa de aprovação: tu validas e apresentas.';
  }

  /**
   * The whole quote in pt-PT, line by line.
   * @return Text for the agent
   */
  public String texto() {
    List<String> out = new List<String>();
    if (emAprovacao != null) {
      out.add(
        'EM APROVAÇÃO a proposta nº ' +
          emAprovacao.QuoteNumber +
          ' espera a decisão do teu gestor: este resumo é só para ler; para criar outra versão, retira-a primeiro da aprovação.'
      );
    } else if (enviada != null) {
      out.add(
        'NOVA VERSÃO a proposta nº ' +
          enviada.QuoteNumber +
          ' (' +
          LOBA_QuoteStatus.rotulo(enviada.Status) +
          ', ' +
          LOBA_OpportunityContextFormatter.formatMoney(enviada.TotalPrice) +
          ') fica como está; isto é o que uma nova versão daria com as regras de hoje.'
      );
    }
    out.add('PROPOSTA para ' + c.deal.Name + ' (valores sem IVA)');
    for (QuoteLineItem line : linhas) {
      Product2 product = produtos.get(line.Product2Id);
      Decimal gross = line.UnitPrice * line.Quantity;
      if (line.LOBA_Oferta__c == true) {
        out.add(
          '- Oferta: ' +
            LOBA_PropostaContexto.num(line.Quantity) +
            ' × ' +
            product.Name +
            ' (' +
            money(gross) +
            ' a preço de tabela, 100 % de desconto)'
        );
      } else {
        out.add(
          '- ' +
            LOBA_PropostaContexto.num(line.Quantity) +
            ' × ' +
            product.Name +
            ' · ' +
            money(gross) +
            (line.Discount == null
              ? ''
              : ' · ' +
                LOBA_PropostaContexto.num(line.Discount) +
                ' % → ' +
                money(gross * (1 - line.Discount / 100)))
        );
      }
    }
    if (String.isNotBlank(decisao.explicacao)) {
      out.add('DESCONTO ' + decisao.explicacao);
    }
    Decimal budget = c.deal.LOBA_Orcamento_Indicado__c;
    out.add(
      'TOTAL ' +
        money(totalTabela) +
        ' a preços de tabela → ' +
        money(totalFinal) +
        ' com desconto' +
        (budget == null ? '' : ' · orçamento indicado ' + money(budget))
    );
    // The plan a quote of this total gets while nobody chooses a condition, and the balance it follows from.
    LOBA_ContaCorrente.Estado credit = LOBA_ContaCorrente.of(
      c.deal.Account,
      LOBA_RegrasProposta.get()
    );
    out.add(
      'PAGAMENTO ' +
      LOBA_PagamentoRegras.plan(
          null,
          null,
          totalFinal,
          c.deal.Account?.LOBA_Potencial__c,
          credit
        )
        .texto()
        .replace('\n', ' | ')
    );
    out.addAll(
      LOBA_ContaCorrente.linhas(c.deal.Account, LOBA_RegrasProposta.get())
    );
    out.add('APROVAÇÃO ' + aprovacao());
    if (!riscos.riscos.isEmpty()) {
      out.add('RISCOS\n- ' + String.join(riscos.riscos, '\n- '));
    }
    if (!riscos.duvidas.isEmpty()) {
      out.add('DÚVIDAS\n- ' + String.join(riscos.duvidas, '\n- '));
    }
    out.add('ACEITAÇÃO ' + taxas.texto());
    return String.join(out, '\n');
  }

  private static String money(Decimal value) {
    return LOBA_OpportunityContextFormatter.formatMoney(value);
  }
}
