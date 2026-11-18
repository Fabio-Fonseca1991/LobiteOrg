/**
 * What can go wrong with a quote (Quotation Manager, confirmation 3), from the record only: requirements with no
 * catalogue product (risk) or left out by the rep (doubt), quantities set by a rule (doubt), the total against the
 * client's budget, the kitchen's power, floor and gas over all lines, deliveries after the deadline or the opening,
 * the client's recorded refusals with his words, a competitor on the deal, a contract without length, and a decision
 * date after the deadline. Saved in Quote.LOBA_Riscos__c and LOBA_Duvidas__c. Nothing is inferred.
 * Clone of LOBA_RiscosProposta (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_RiscosProposta {
  public static final String DOUBT_NO_NEEDS = 'Necessidades por confirmar: os produtos não foram comparados com um pedido do cliente.';
  private static final String STATUS_DENIED = 'Denied';
  private static final String RT_CONTRACT = 'LOBA_Contrato';

  /** Risks and doubts, one line each, in pt-PT. */
  public class Lista {
    public List<String> riscos = new List<String>();
    public List<String> duvidas = new List<String>();
  }

  /**
   * Lists the risks and doubts.
   * @param c The deal's context (deal, needs, price book, quotes)
   * @param lines The quote's lines (LOBA_PR_Quantidades.fromItems)
   * @param total The quote's total after discounts
   * @param today Today
   * @return Risks and doubts
   */
  public static Lista of(
    LOBA_PR_PropostaContexto.Contexto c,
    List<LOBA_PR_Quantidades.Linha> lines,
    Decimal total,
    Date today
  ) {
    Lista out = new Lista();
    Opportunity deal = c.deal;
    List<LOBA_PR_Necessidades.Requisito> needs = new List<LOBA_PR_Necessidades.Requisito>();
    Date deadline;
    if (String.isBlank(deal.LOBA_Necessidades_Validadas__c)) {
      // A deal whose products came before the Quotation Manager (e.g. a new version of an older quote).
      out.duvidas.add(DOUBT_NO_NEEDS);
    } else {
      try {
        needs = LOBA_PR_Necessidades.parse(deal.LOBA_Necessidades_Validadas__c);
        deadline = LOBA_PR_Necessidades.prazo(
          deal.LOBA_Necessidades_Validadas__c
        );
      } catch (LOBA_PR_Necessidades.FormatoException e) {
        out.duvidas.add(
          'Necessidades gravadas que não se leem: ' + e.getMessage()
        );
      }
    }
    requirements(out, c, needs, lines, today);
    budget(out, deal.LOBA_Orcamento_Indicado__c, total);
    LOBA_PR_CozinhaTotais.Totais kitchen = LOBA_PR_CozinhaTotais.of(
      lines,
      deal,
      LOBA_PR_RegrasProposta.get().avisoKwPct
    );
    for (String risk : kitchen.riscos) {
      out.riscos.add('Cozinha: ' + risk);
    }
    for (String warning : kitchen.avisos) {
      out.duvidas.add('Cozinha: ' + warning);
    }
    delivery(out, deal, lines, deadline, today);
    refusals(out, c);
    if (String.isNotBlank(deal.LOBA_Concorrente__c)) {
      out.riscos.add(
        'Concorrente na oportunidade: ' + deal.LOBA_Concorrente__c
      );
    }
    if (
      deal.RecordType?.DeveloperName == RT_CONTRACT &&
      deal.LOBA_Duracao_Contrato_Anos__c == null
    ) {
      out.riscos.add(
        'Contrato sem duração: o desconto plurianual e a quantidade dependem dela'
      );
    }
    return out;
  }

  private static void requirements(
    Lista out,
    LOBA_PR_PropostaContexto.Contexto c,
    List<LOBA_PR_Necessidades.Requisito> needs,
    List<LOBA_PR_Quantidades.Linha> lines,
    Date today
  ) {
    Map<Integer, LOBA_PR_Quantidades.Linha> quoted = new Map<Integer, LOBA_PR_Quantidades.Linha>();
    for (LOBA_PR_Quantidades.Linha line : lines) {
      if (line.requisito != null) {
        quoted.put(line.requisito, line);
      }
    }
    LOBA_PR_ProdutosRegras.Facts facts = LOBA_PR_AvaliarProdutos.factsOf(
      c.deal
    );
    for (LOBA_PR_Necessidades.Requisito need : needs) {
      String label = 'Requisito ' + need.numero + ' (' + need.funcao + ')';
      LOBA_PR_Quantidades.Linha line = quoted.get(need.numero);
      if (line == null) {
        LOBA_PR_CorresponderProdutos.Resultado found = LOBA_PR_CorresponderProdutos.match(
          need,
          c.catalogo,
          facts,
          today
        );
        if (found.produto == null) {
          out.riscos.add(
            label + ': ' + LOBA_PR_CorresponderProdutos.NO_PRODUCT
          );
        } else {
          out.duvidas.add(
            label + ' ficou fora da proposta: confirmar com o cliente'
          );
        }
      } else if (line.fonte == LOBA_PR_Quantidades.RULE) {
        out.duvidas.add(
          label + ': quantidade estimada: confirmar com o cliente'
        );
      }
    }
  }

  private static void budget(Lista out, Decimal budget, Decimal total) {
    if (budget == null || total == null) {
      return;
    }
    String amounts = LOBA_PR_OpportunityContextFormatter.formatMoney(total);
    String ofBudget =
      ' do orçamento indicado (' +
      LOBA_PR_OpportunityContextFormatter.formatMoney(budget) +
      ')';
    if (total > budget) {
      out.riscos.add('Total de ' + amounts + ' acima' + ofBudget);
    } else if (total < budget / 2) {
      out.duvidas.add(
        'Total de ' +
          amounts +
          ' abaixo de metade' +
          ofBudget +
          ': confirmar o âmbito com o cliente'
      );
    }
  }

  private static void delivery(
    Lista out,
    Opportunity deal,
    List<LOBA_PR_Quantidades.Linha> lines,
    Date deadline,
    Date today
  ) {
    Date due = deadline;
    if (
      deal.LOBA_Data_Abertura__c != null &&
      (due == null ||
      deal.LOBA_Data_Abertura__c < due)
    ) {
      due = deal.LOBA_Data_Abertura__c;
    }
    if (due == null) {
      return;
    }
    Date decided = deal.CloseDate == null ||
      deal.CloseDate < today
      ? today
      : deal.CloseDate;
    if (decided > due) {
      out.riscos.add(
        'A decisão (fecho a ' +
          day(decided) +
          ') é depois do prazo (' +
          day(due) +
          ')'
      );
      return;
    }
    for (LOBA_PR_Quantidades.Linha line : lines) {
      Decimal days = line.entrada.Product2.LOBA_Prazo_Entrega_Dias__c;
      if (days == null) {
        continue;
      }
      Date arrival = decided.addDays(days.intValue());
      if (arrival > due) {
        out.riscos.add(
          'Entrega de ' +
            line.entrada.Product2.Name +
            ' a ' +
            day(arrival) +
            ', depois do prazo de ' +
            day(due) +
            ' (' +
            days.intValue() +
            ' dias depois da decisão a ' +
            day(decided) +
            ')'
        );
      }
    }
  }

  private static void refusals(Lista out, LOBA_PR_PropostaContexto.Contexto c) {
    List<Quote> quotes = new List<Quote>(c.propostasDeal);
    quotes.addAll(c.propostasConta);
    String history = LOBA_PR_HistoricoPropostas.resumo(quotes);
    if (history == null) {
      return;
    }
    out.riscos.add('Recusas anteriores do cliente: ' + history);
    for (Quote proposal : quotes) {
      if (
        proposal.Status == STATUS_DENIED &&
        !proposal.LOBA_Substituida__c &&
        String.isNotBlank(proposal.LOBA_Palavras_Cliente__c)
      ) {
        out.riscos.add(
          'Proposta nº ' +
            proposal.QuoteNumber +
            ' recusada' +
            (proposal.LOBA_Motivo_Recusa__c == null
              ? ''
              : ' (' +
                LOBA_PR_PicklistLabels.labelOf(
                    Quote.LOBA_Motivo_Recusa__c,
                    proposal.LOBA_Motivo_Recusa__c
                  )
                  .toLowerCase() +
                ')') +
            ': «' +
            proposal.LOBA_Palavras_Cliente__c +
            '»'
        );
      }
    }
  }

  private static String day(Date value) {
    return LOBA_PR_OpportunityContextFormatter.formatDate(value);
  }
}
