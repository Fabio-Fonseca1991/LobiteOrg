/**
 * The Quotation Manager's limits, from LOBA_Regra_Proposta__mdt.Padrao (all amounts without VAT). When the record is
 * missing, the values approved by Fábio on 2026-10-22.
 */
public with sharing class LOBA_RegrasProposta {
  private static final String RECORD = 'Padrao';
  private static Limites cached;

  /** The limits, read once per transaction. */
  public class Limites {
    /** Quote total after discounts above which the rep's manager approves (40 000 €). */
    public Decimal limiteAprovacao = 40000;
    /** Highest line discount the rep gives alone, in % (5). */
    public Decimal descontoSemAprovacao = 5;
    /** New client's first purchase: the rep chooses 0 to this % (10). */
    public Decimal descontoNovoClienteMax = 10;
    /** Equipment at list price above which a new client gets a discount (10 000 €). */
    public Decimal minimoPrimeiraCompra = 10000;
    /** Loyalty discount, % (5). */
    public Decimal descontoFidelizacao = 5;
    /** Discount for a contract of anosContratoMin years or more, % (5). */
    public Decimal descontoContrato = 5;
    /** Share of the available power that brings a warning, % (90). */
    public Decimal avisoKwPct = 90;
    /** Years since the establishment's first won deal for loyalty (3). */
    public Integer anosFidelizacao = 3;
    /** Loyalty also needs a won deal within these months (24). */
    public Integer mesesAtividade = 24;
    /** Contracts of this many years or more get the discount (2). */
    public Integer anosContratoMin = 2;
    /** Days a presented quote is valid (30). */
    public Integer validadeDias = 30;
    /** Payment condition by default (a LOBA_Condicao_Pagamento__mdt record). */
    public String pagamentoPadrao = 'P30_70';
    /** Payment condition by default for a small quote. */
    public String pagamentoPequeno = 'P100';
    /** A quote under this total is small (5 000 €). */
    public Decimal pagamentoLimitePequeno = 5000;
    /** Payment term, in days from the invoice, from which the manager approves (60). */
    public Integer prazoDiasAprovacao = 60;
    /** Days overdue above which the client's credit is Atenção (30). */
    public Integer creditoDiasAtencao = 30;
    /** Days overdue above which the client's credit is Bloqueado (90). */
    public Integer creditoDiasBloqueio = 90;
  }

  /**
   * The limits.
   * @return Limits from the Padrao record, or the approved defaults
   */
  public static Limites get() {
    if (cached != null) {
      return cached;
    }
    cached = new Limites();
    LOBA_Regra_Proposta__mdt rule = LOBA_Regra_Proposta__mdt.getInstance(
      RECORD
    );
    if (rule != null) {
      cached.limiteAprovacao = rule.LOBA_Limite_Aprovacao__c ??
        cached.limiteAprovacao;
      cached.descontoSemAprovacao = rule.LOBA_Desconto_Sem_Aprovacao__c ??
        cached.descontoSemAprovacao;
      cached.descontoNovoClienteMax = rule.LOBA_Desconto_Novo_Cliente_Max__c ??
        cached.descontoNovoClienteMax;
      cached.minimoPrimeiraCompra = rule.LOBA_Minimo_Primeira_Compra__c ??
        cached.minimoPrimeiraCompra;
      cached.descontoFidelizacao = rule.LOBA_Desconto_Fidelizacao__c ??
        cached.descontoFidelizacao;
      cached.descontoContrato = rule.LOBA_Desconto_Contrato__c ??
        cached.descontoContrato;
      cached.avisoKwPct = rule.LOBA_Aviso_kW_Pct__c ?? cached.avisoKwPct;
      cached.anosFidelizacao = whole(
        rule.LOBA_Anos_Fidelizacao__c,
        cached.anosFidelizacao
      );
      cached.mesesAtividade = whole(
        rule.LOBA_Meses_Atividade__c,
        cached.mesesAtividade
      );
      cached.anosContratoMin = whole(
        rule.LOBA_Anos_Contrato_Min__c,
        cached.anosContratoMin
      );
      cached.validadeDias = whole(
        rule.LOBA_Validade_Dias__c,
        cached.validadeDias
      );
      cached.pagamentoPadrao = rule.LOBA_Pagamento_Padrao__c ??
        cached.pagamentoPadrao;
      cached.pagamentoPequeno = rule.LOBA_Pagamento_Pequeno__c ??
        cached.pagamentoPequeno;
      cached.pagamentoLimitePequeno = rule.LOBA_Pagamento_Limite_Pequeno__c ??
        cached.pagamentoLimitePequeno;
      cached.prazoDiasAprovacao = whole(
        rule.LOBA_Prazo_Dias_Aprovacao__c,
        cached.prazoDiasAprovacao
      );
      cached.creditoDiasAtencao = whole(
        rule.LOBA_Credito_Dias_Atencao__c,
        cached.creditoDiasAtencao
      );
      cached.creditoDiasBloqueio = whole(
        rule.LOBA_Credito_Dias_Bloqueio__c,
        cached.creditoDiasBloqueio
      );
    }
    return cached;
  }

  private static Integer whole(Decimal value, Integer fallback) {
    return value == null ? fallback : value.intValue();
  }
}
