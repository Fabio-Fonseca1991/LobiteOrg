/**
 * LOBA's discount rules for a quote (decided with Fábio, 2026-10-22), as a decision table over the deal and the
 * establishment as a buyer. One rule applies, the one with the highest %:
 *
 * | Deal                   | Buyer at the establishment                                    | Rule                | %          | Lines       |
 * | Projeto / Substituição | first won deal over 3 years ago and a won deal in 24 months    | Fidelização         | 5          | Equipamento |
 * | Projeto / Substituição | no won deal, equipment at list price over 10 000 €              | Primeira compra     | rep's 0–10 | Equipamento |
 * | Contrato               | length of 2 or 3 years                                         | Contrato plurianual | 5          | Contrato    |
 * | Contrato               | loyal, as above                                                | Fidelização         | 5          | Contrato    |
 *
 * The 10 000 € test is before any discount, so the discount can't undo it. Installation, transport and consumables
 * are never discounted. The limits come from LOBA_Regra_Proposta__mdt. With the capability Descontos off (LOBA_Capacidades)
 * decide returns no rule, no percentage and no explanation.
 */
public with sharing class LOBA_DescontosProposta {
  public static final String LOYALTY = 'Fidelização';
  public static final String FIRST_PURCHASE = 'Primeira compra';
  public static final String RULE_CONTRACT = 'Contrato plurianual';
  private static String RT_CONTRACT {
    get {
      return LOBA_Config.contractRecordType();
    }
  }
  private static final String CLASS_EQUIPMENT = 'Equipamento';
  private static final String CLASS_CONTRACT = 'Contrato';

  /** The rule that applies, or why none does. */
  public class Decisao {
    /** Fidelização, Primeira compra, Contrato plurianual; null when no discount. */
    public String regra;
    public Decimal pct = 0;
    /** Equipamento, or Contrato on a contract deal. */
    public String classeLinhas;
    /** The % is the rep's choice (first purchase). */
    public Boolean pctDoComercial = false;
    /** A new client's first purchase qualifies and the rep hasn't said his %: the agent asks. */
    public Boolean pedePercentagem = false;
    /** The rule and the facts behind it, in pt-PT. */
    public String explicacao = '';
  }

  /**
   * Decides the discount.
   * @param deal Deal with RecordType.DeveloperName and LOBA_Duracao_Contrato_Anos__c
   * @param buyer The establishment's won deals
   * @param equipamentoTabela Equipment lines at list price, gifts left out
   * @param pctComercial The rep's % for a first purchase, or null when not said yet
   * @param l Limits
   * @param today Today
   * @return The decision
   */
  public static Decisao decide(
    Opportunity deal,
    LOBA_Comprador buyer,
    Decimal equipamentoTabela,
    Integer pctComercial,
    LOBA_RegrasProposta.Limites l,
    Date today
  ) {
    Decisao d = new Decisao();
    Boolean contract = deal.RecordType?.DeveloperName == RT_CONTRACT;
    d.classeLinhas = contract ? CLASS_CONTRACT : CLASS_EQUIPMENT;
    if (!LOBA_Capacidades.isOn(LOBA_Capacidades.DISCOUNTS)) {
      // This organisation has no discount rules: nothing applies, nothing is asked and there is nothing to explain.
      return d;
    }
    String onLines = contract ? ' nas linhas do contrato' : ' no equipamento';
    List<Decisao> options = new List<Decisao>();
    List<String> notes = new List<String>();

    if (buyer.temGanha) {
      Boolean longEnough =
        buyer.primeiraGanha <= today.addYears(-l.anosFidelizacao);
      Boolean active = buyer.ultimaGanha >= today.addMonths(-l.mesesAtividade);
      if (longEnough && active) {
        options.add(
          option(
            d,
            LOYALTY,
            l.descontoFidelizacao,
            false,
            'Fidelização: cliente desde ' +
              day(buyer.primeiraGanha) +
              ' e última compra ganha a ' +
              day(buyer.ultimaGanha) +
              ' → ' +
              pct(l.descontoFidelizacao) +
              onLines +
              '.'
          )
        );
      } else if (longEnough) {
        notes.add(
          'Sem fidelização: a última compra ganha (' +
            day(buyer.ultimaGanha) +
            ') foi há mais de ' +
            l.mesesAtividade +
            ' meses.'
        );
      } else {
        notes.add(
          'Sem fidelização: cliente desde ' +
            day(buyer.primeiraGanha) +
            ', há menos de ' +
            l.anosFidelizacao +
            ' anos.'
        );
      }
    }

    if (contract) {
      String length = deal.LOBA_Duracao_Contrato_Anos__c;
      Integer years = length == null ? null : Integer.valueOf(length);
      if (years != null && years >= l.anosContratoMin) {
        options.add(
          option(
            d,
            RULE_CONTRACT,
            l.descontoContrato,
            false,
            'Contrato plurianual: ' +
              years +
              ' anos → ' +
              pct(l.descontoContrato) +
              onLines +
              '.'
          )
        );
      } else {
        notes.add(
          'Sem desconto de contrato: ' +
            (years == null
              ? 'duração por indicar'
              : 'contrato de ' + years + (years == 1 ? ' ano' : ' anos')) +
            ' (o desconto é a partir de ' +
            l.anosContratoMin +
            ' anos).'
        );
      }
    } else if (!buyer.temGanha) {
      String equipment = LOBA_OpportunityContextFormatter.formatMoney(
        equipamentoTabela ?? 0
      );
      if ((equipamentoTabela ?? 0) <= l.minimoPrimeiraCompra) {
        notes.add(
          'Sem desconto de cliente novo: ' +
            equipment +
            ' em equipamento a preço de tabela, até ' +
            LOBA_OpportunityContextFormatter.formatMoney(
              l.minimoPrimeiraCompra
            ) +
            '.'
        );
      } else if (pctComercial == null) {
        d.pedePercentagem = true;
        notes.add(
          'Primeira compra de um cliente novo com ' +
            equipment +
            ' em equipamento a preço de tabela: podes dar até ' +
            pct(l.descontoNovoClienteMax) +
            '. Quanto?'
        );
      } else {
        Decimal chosen = Math.min(pctComercial, l.descontoNovoClienteMax);
        options.add(
          option(
            d,
            FIRST_PURCHASE,
            chosen,
            true,
            'Primeira compra de um cliente novo: ' +
              equipment +
              ' em equipamento a preço de tabela, acima de ' +
              LOBA_OpportunityContextFormatter.formatMoney(
                l.minimoPrimeiraCompra
              ) +
              ' → escolheste ' +
              pct(chosen) +
              onLines +
              '.'
          )
        );
      }
    }

    Decisao best;
    for (Decisao o : options) {
      if (o.pct > 0 && (best == null || o.pct > best.pct)) {
        best = o;
      }
    }
    if (best != null) {
      d.regra = best.regra;
      d.pct = best.pct;
      d.pctDoComercial = best.pctDoComercial;
      List<String> withRule = new List<String>{ best.explicacao };
      withRule.addAll(notes);
      notes = withRule;
    }
    d.explicacao = notes.isEmpty()
      ? 'Sem desconto: nenhuma regra se aplica.'
      : String.join(notes, ' ');
    return d;
  }

  /**
   * Puts the decision's % on the lines of its class (never on gifts).
   * @param d Decision
   * @param lines Quote lines with Product2Id
   * @param productsById Their products with LOBA_Classe_Linha__c
   */
  public static void apply(
    Decisao d,
    List<QuoteLineItem> lines,
    Map<Id, Product2> productsById
  ) {
    if (d.pct == null || d.pct <= 0) {
      return;
    }
    for (QuoteLineItem line : lines) {
      Product2 product = productsById.get(line.Product2Id);
      if (
        product != null &&
        product.LOBA_Classe_Linha__c == d.classeLinhas &&
        line.LOBA_Oferta__c != true
      ) {
        line.Discount = d.pct;
      }
    }
  }

  private static Decisao option(
    Decisao base,
    String rule,
    Decimal value,
    Boolean byRep,
    String why
  ) {
    Decisao o = new Decisao();
    o.regra = rule;
    o.pct = value;
    o.classeLinhas = base.classeLinhas;
    o.pctDoComercial = byRep;
    o.explicacao = why;
    return o;
  }

  private static String day(Date value) {
    return LOBA_OpportunityContextFormatter.formatDate(value);
  }

  private static String pct(Decimal value) {
    return LOBA_PropostaContexto.num(value) + ' %';
  }
}
