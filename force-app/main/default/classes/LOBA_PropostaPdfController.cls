/**
 * Controller of the quote PDF page LOBA_PropostaPdf (Passo 7, Fábio 2026-10-29: «as accurate as possible from a real
 * company»), which LOBA Gerar PDF renders instead of the standard quote template. Reads the quote, its lines, the
 * client, the rep and the company details (LOBA_Regra_Proposta__mdt.Padrao), and writes every amount the way
 * Portugal does («17 800,00 €»). The quote's values are without IVA; the page adds IVA at 23 %. Read-only.
 */
public with sharing class LOBA_PropostaPdfController {
  /** IVA rate (Portugal mainland, normal rate). */
  public static final Decimal IVA_PCT = 23;
  private static final String RULES = 'Padrao';

  public Quote proposta { get; private set; }
  public List<Linha> linhas { get; private set; }
  public LOBA_Regra_Proposta__mdt empresa { get; private set; }
  public List<String> moradaEmpresa { get; private set; }
  public String cliente { get; private set; }
  public String nifCliente { get; private set; }
  public List<String> moradaCliente { get; private set; }
  public String contacto { get; private set; }
  public String comercial { get; private set; }
  public String comercialContactos { get; private set; }
  public String dataEmissao { get; private set; }
  public String validaAte { get; private set; }
  public String totalBruto { get; private set; }
  public String totalDescontos { get; private set; }
  public String totalSemIva { get; private set; }
  public String valorIva { get; private set; }
  public String totalComIva { get; private set; }
  public String taxaIva { get; private set; }
  public String descontoRegra { get; private set; }
  public Boolean temOferta { get; private set; }
  /** The payment plan: the condition's label (null when it no longer fits the quote), the term and one row per instalment. */
  public String condicaoPagamento { get; private set; }
  public String prazoPagamento { get; private set; }
  public List<LinhaPlano> plano { get; private set; }

  /** Nothing to print: the quote isn't readable. An empty proposal must not reach a client. */
  public class PropostaException extends Exception {
  }

  /** For the page: the quote comes in the «id» parameter. */
  public LOBA_PropostaPdfController() {
    this((Id) ApexPages.currentPage().getParameters().get('id'));
  }

  @TestVisible
  private LOBA_PropostaPdfController(Id quoteId) {
    linhas = new List<Linha>();
    temOferta = false;
    empresa = LOBA_Regra_Proposta__mdt.getInstance(RULES) ??
      new LOBA_Regra_Proposta__mdt();
    moradaEmpresa = lines(empresa.LOBA_Empresa_Morada__c);
    taxaIva = IVA_PCT.format() + ' %';
    List<Quote> found = [
      SELECT
        Id,
        QuoteNumber,
        Name,
        CreatedDate,
        ExpirationDate,
        Subtotal,
        TotalPrice,
        LOBA_Desconto_Regra__c,
        Status,
        OpportunityId,
        LOBA_Condicao_Pagamento__c,
        LOBA_Condicao_Aplicada__c,
        LOBA_Prazo_Pagamento_Dias__c,
        Account.LOBA_Potencial__c,
        Account.ParentId,
        Account.LOBA_Limite_Credito__c,
        Account.LOBA_Saldo_Aberto__c,
        Account.LOBA_Valor_Vencido__c,
        Account.LOBA_Dias_Atraso_Max__c,
        Account.LOBA_Saldo_Atualizado_Em__c,
        Account.Parent.Name,
        Account.Parent.LOBA_Limite_Credito__c,
        Account.Parent.LOBA_Saldo_Aberto__c,
        Account.Parent.LOBA_Valor_Vencido__c,
        Account.Parent.LOBA_Dias_Atraso_Max__c,
        Account.Parent.LOBA_Saldo_Atualizado_Em__c,
        Contact.Name,
        Account.Name,
        Account.LOBA_NIF__c,
        Account.Parent.LOBA_NIF__c,
        Account.BillingStreet,
        Account.BillingPostalCode,
        Account.BillingCity,
        Opportunity.Name,
        Opportunity.Owner.Name,
        Opportunity.Owner.Email,
        Opportunity.Owner.Phone,
        Opportunity.Owner.MobilePhone,
        (
          SELECT
            Product2.ProductCode,
            Product2.Name,
            Description,
            Quantity,
            UnitPrice,
            Discount,
            TotalPrice,
            LOBA_Oferta__c
          FROM QuoteLineItems
          ORDER BY SortOrder, CreatedDate
        )
      FROM Quote
      WHERE Id = :quoteId
      WITH USER_MODE
    ];
    if (found.isEmpty()) {
      throw new PropostaException('Proposta não encontrada: ' + quoteId);
    }
    proposta = found[0];
    readClient();
    readTotals();
    readPlan();
  }

  private void readClient() {
    cliente = proposta.Account?.Name;
    nifCliente = proposta.Account?.LOBA_NIF__c ??
      proposta.Account?.Parent?.LOBA_NIF__c;
    moradaCliente = lines(proposta.Account?.BillingStreet);
    String place = String.join(
      new List<String>{
        proposta.Account?.BillingPostalCode ?? '',
        proposta.Account?.BillingCity ?? ''
      },
      ' '
    );
    if (String.isNotBlank(place)) {
      moradaCliente.add(place.trim());
    }
    contacto = proposta.Contact?.Name;
    User rep = proposta.Opportunity?.Owner;
    comercial = rep?.Name;
    List<String> reach = new List<String>();
    for (
      String value : new List<String>{
        rep?.MobilePhone ?? rep?.Phone,
        rep?.Email
      }
    ) {
      if (String.isNotBlank(value)) {
        reach.add(value);
      }
    }
    comercialContactos = String.join(reach, ' · ');
    dataEmissao = day(proposta.CreatedDate.date());
    validaAte = proposta.ExpirationDate == null
      ? null
      : day(proposta.ExpirationDate);
    descontoRegra = proposta.LOBA_Desconto_Regra__c;
  }

  private void readTotals() {
    Decimal gross = 0;
    for (QuoteLineItem item : proposta.QuoteLineItems) {
      Linha line = new Linha(item);
      temOferta = temOferta || line.oferta;
      gross += (item.UnitPrice ?? 0) * (item.Quantity ?? 0);
      linhas.add(line);
    }
    Decimal net = (proposta.TotalPrice ?? 0).setScale(2);
    Decimal iva = (net *
      IVA_PCT /
      100)
      .setScale(2, System.RoundingMode.HALF_UP);
    totalBruto = euros(gross);
    totalDescontos = euros(gross - net);
    totalSemIva = euros(net);
    valorIva = euros(iva);
    totalComIva = euros(net + iva);
  }

  /** The instalments the client pays, never why (the client's balance stays out of the document). */
  private void readPlan() {
    plano = new List<LinhaPlano>();
    LOBA_PagamentoRegras.Plano plan = LOBA_PagamentoQuote.of(proposta);
    if (plan.erro != null) {
      return;
    }
    condicaoPagamento = plan.rotulo;
    prazoPagamento = plan.prazoDias == 0
      ? 'a pronto pagamento'
      : 'a ' + plan.prazoDias + ' dias da data da fatura';
    for (LOBA_PagamentoRegras.Parcela part : plan.parcelas) {
      plano.add(new LinhaPlano(part));
    }
  }

  /**
   * An amount as Portugal writes it: thousands with a space, cents after a comma, the euro sign after.
   * @param value Amount
   * @return E.g. «1 234 567,89 €»; «0,00 €» for none
   */
  public static String euros(Decimal value) {
    Decimal rounded = (value ?? 0).setScale(2, System.RoundingMode.HALF_UP);
    String digits = String.valueOf(rounded.abs());
    String whole = digits.substringBefore('.');
    String cents = digits.substringAfter('.');
    // Left to right: the first group takes what the threes leave over.
    Integer first = Math.mod(whole.length(), 3) == 0
      ? 3
      : Math.mod(whole.length(), 3);
    List<String> groups = new List<String>{ whole.left(first) };
    for (Integer at = first; at < whole.length(); at += 3) {
      groups.add(whole.substring(at, at + 3));
    }
    return (rounded < 0 ? '-' : '') +
      String.join(groups, ' ') +
      ',' +
      cents +
      ' €';
  }

  private static String day(Date value) {
    return String.valueOf(value.day()).leftPad(2, '0') +
      '/' +
      String.valueOf(value.month()).leftPad(2, '0') +
      '/' +
      value.year();
  }

  private static List<String> lines(String text) {
    List<String> result = new List<String>();
    for (String line : (text ?? '').split('\n')) {
      if (String.isNotBlank(line)) {
        result.add(line.trim());
      }
    }
    return result;
  }

  /** One instalment of the payment plan, ready to print. */
  public class LinhaPlano {
    public String parcela { get; private set; }
    public String momento { get; private set; }
    public String pct { get; private set; }
    public String valor { get; private set; }

    LinhaPlano(LOBA_PagamentoRegras.Parcela part) {
      parcela = part.numero + '.ª';
      momento = part.momento;
      pct = part.pct == null ? '—' : LOBA_PropostaContexto.num(part.pct) + ' %';
      valor = part.valor == null ? '—' : euros(part.valor);
    }
  }

  /**
   * One line of the quote, ready to print.
   */
  public class Linha {
    public String referencia { get; private set; }
    public String descricao { get; private set; }
    public String quantidade { get; private set; }
    public String precoUnitario { get; private set; }
    public String desconto { get; private set; }
    public String total { get; private set; }
    public Boolean oferta { get; private set; }

    Linha(QuoteLineItem item) {
      oferta = item.LOBA_Oferta__c == true;
      referencia = item.Product2?.ProductCode;
      descricao = item.Product2?.Name ?? item.Description;
      quantidade = (item.Quantity ?? 0).format();
      precoUnitario = euros(item.UnitPrice);
      desconto = oferta
        ? 'Oferta'
        : (item.Discount == null ||
            item.Discount == 0
            ? '—'
            : item.Discount.format() + ' %');
      total = euros(item.TotalPrice);
    }
  }
}
