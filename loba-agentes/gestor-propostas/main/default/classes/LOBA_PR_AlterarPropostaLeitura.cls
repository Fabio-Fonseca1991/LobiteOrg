/**
 * What LOBA_PR_AlterarProposta reads and works out before it shows or saves anything: the proposal with its deal, its
 * lines and the refusals of a proposal that may not change. The user's words about the lines already there («tirar»,
 * «quantidades», «descontosLinhas») are matched to them by LOBA_PR_AlterarPropostaPalavras. Read-only, in user mode, and
 * no client's stage, status or field is named here: they come from LOBA_AC_Config.
 *
 * The result of the work is a Mudanca: what leaves, which lines change quantity or discount, the new lines, the
 * conditions and the proposal-level discount. fechar applies the proposal discount to the lines when the org keeps no
 * discount field of its own and drops every change that changes nothing; finais gives the lines as they will be.
 *
 * @example
 * Mudanca change = LOBA_PR_AlterarPropostaPalavras.ler(quote, lines, 'Vito', 'Sprinter 317: 5', null);
 * LOBA_PR_AlterarPropostaLeitura.fechar(change);
 */
public with sharing class LOBA_PR_AlterarPropostaLeitura {
  private static final Integer MAX_LINES = 500;
  private static final List<String> QUOTE_FIELDS = new List<String>{
    'Id',
    'QuoteNumber',
    'Name',
    'Status',
    'Pricebook2Id',
    'TotalPrice',
    'SystemModstamp',
    'OwnerId',
    'Owner.Name',
    'OpportunityId',
    'Opportunity.Name',
    'Opportunity.StageName',
    'Opportunity.IsClosed',
    'Opportunity.Account.Name'
  };

  /** One line of the proposal as it will be. */
  public class LinhaFinal {
    /** The line's Id; null for a new line. */
    public Id linhaId;
    /** The product's name. */
    public String nome;
    /** The unit price. */
    public Decimal preco;
    /** The quantity. */
    public Decimal quantidade;
    /** The line's discount in percent; null for none. */
    public Decimal desconto;

    /**
     * The line's amount after its discount.
     * @return Unit price times quantity less the discount
     */
    public Decimal total() {
      return preco * quantidade * (1 - (desconto ?? 0) / 100);
    }
  }

  /** Everything a request asks to change on one proposal. */
  public class Mudanca {
    /** The proposal, read by quote (with the fields the conditions and the discount need). */
    public Quote proposta;
    /** Its lines as they are now. */
    public List<QuoteLineItem> atuais = new List<QuoteLineItem>();
    /** The Ids of the lines that leave. */
    public Set<Id> sai = new Set<Id>();
    /** The new quantity of lines that stay, by line Id. */
    public Map<Id, Integer> quantidade = new Map<Id, Integer>();
    /** The new discount of lines that stay, by line Id; a key with a null value removes the discount. */
    public Map<Id, Decimal> desconto = new Map<Id, Decimal>();
    /** The lines to add, matched to the proposal's price book. */
    public List<LOBA_PR_LinhasPedido.Linha> novas = new List<LOBA_PR_LinhasPedido.Linha>();
    /** The conditions asked for, as typed values by field name. */
    public LOBA_PR_CamposEscrita.Result condicoes = new LOBA_PR_CamposEscrita.Result();
    /** The proposal-level discount asked for in percent; 0 removes it; null when none was asked. */
    public Decimal descontoGeral;
    /** The org's proposal-level discount field (as the schema spells it); null when the lines carry the discount. */
    public String campoDesconto;
    /** The sentence that stops the review (a question or a refusal); null when the words were understood. */
    public String erro;

    /**
     * Whether anything changes once fechar has dropped what changes nothing.
     * @return True when the proposal would be different
     */
    public Boolean temMudanca() {
      return !sai.isEmpty() ||
        !quantidade.isEmpty() ||
        !desconto.isEmpty() ||
        !novas.isEmpty() ||
        !condicoes.values.isEmpty() ||
        (campoDesconto != null &&
        descontoGeral != null);
    }
  }

  private LOBA_PR_AlterarPropostaLeitura() {
    // Static methods only.
  }

  // ─── The proposal ────────────────────────────────────────────────────

  /**
   * The proposal in user mode with its deal and the fields the preview needs.
   * @param quoteId The proposal
   * @param extraFields More Quote fields to read, as the schema spells them (never the user's text): the conditions'
   * fields and the discount field, which fechar compares with what the user asked
   * @return The proposal; null when it is gone or the user cannot read it
   */
  public static Quote quote(Id quoteId, List<String> extraFields) {
    if (quoteId == null) {
      return null;
    }
    List<String> fields = new List<String>(QUOTE_FIELDS);
    Set<String> seen = new Set<String>();
    for (String field : fields) {
      seen.add(field.toLowerCase());
    }
    for (String field : extraFields ?? new List<String>()) {
      if (seen.add(field.toLowerCase())) {
        fields.add(field);
      }
    }
    List<Quote> rows = Database.queryWithBinds(
      'SELECT ' + String.join(fields, ', ') + ' FROM Quote WHERE Id = :quoteId',
      new Map<String, Object>{ 'quoteId' => quoteId },
      AccessLevel.USER_MODE
    );
    return rows.isEmpty() ? null : rows[0];
  }

  /**
   * The proposal's lines in user mode, in their order.
   * @param quoteId The proposal
   * @return The lines (at most 500)
   */
  public static List<QuoteLineItem> linhas(Id quoteId) {
    return [
      SELECT
        Id,
        QuoteId,
        Quantity,
        UnitPrice,
        Discount,
        TotalPrice,
        PricebookEntryId,
        Product2Id,
        Product2.Name,
        Product2.ProductCode
      FROM QuoteLineItem
      WHERE QuoteId = :quoteId
      WITH USER_MODE
      ORDER BY LineNumber, Id
      LIMIT :MAX_LINES
    ];
  }

  /**
   * Why the proposal may not change: its deal is closed (the product writes nothing on a closed deal), or its status is
   * not one of LOBA_AC_Config.editableStatuses().
   * @param quote A proposal read by quote
   * @return The sentence; null when it may change
   */
  public static String recusa(Quote quote) {
    String closed = LOBA_PR_NegocioAlvo.closedReason(quote.Opportunity);
    if (closed != null) {
      return closed;
    }
    if (LOBA_AC_Config.editableStatuses().contains(quote.Status)) {
      return null;
    }
    return String.format(
      System.Label.LOBA_PR_AlterarProposta_NaoMuda,
      new List<String>{
        quote.QuoteNumber,
        LOBA_AC_PicklistLabels.labelOf(Schema.Quote.Status, quote.Status)
      }
    );
  }

  /**
   * Whether the field is one the user may fill on an existing proposal (it exists on Quote and is updateable).
   * @param name A field name, possibly in another case
   * @return The name as the schema spells it; null when none
   */
  public static String campoAtualizavel(String name) {
    Schema.SObjectField token = String.isBlank(name)
      ? null
      : Schema.SObjectType.Quote.fields.getMap().get(name.trim());
    return token != null && token.getDescribe().isUpdateable()
      ? token.getDescribe().getName()
      : null;
  }

  /**
   * Finishes the change: applies the proposal-level discount to the lines when the org keeps no discount field of its
   * own (every line that did not get a discount of its own in this request, the new ones too), then drops every change
   * that changes nothing (a quantity or a discount already as asked, a condition already with that value).
   * @param change The change read by ler, with its new lines, conditions and discount filled
   */
  public static void fechar(Mudanca change) {
    if (change.descontoGeral != null && change.campoDesconto == null) {
      Decimal discount = change.descontoGeral == 0
        ? null
        : change.descontoGeral;
      for (QuoteLineItem line : change.atuais) {
        if (
          !change.sai.contains(line.Id) && !change.desconto.containsKey(line.Id)
        ) {
          change.desconto.put(line.Id, discount);
        }
      }
      for (LOBA_PR_LinhasPedido.Linha line : change.novas) {
        line.desconto = line.desconto ?? discount;
      }
    }
    for (QuoteLineItem line : change.atuais) {
      if (
        change.quantidade.get(line.Id) != null &&
        Decimal.valueOf(change.quantidade.get(line.Id)) == line.Quantity
      ) {
        change.quantidade.remove(line.Id);
      }
      if (
        change.desconto.containsKey(line.Id) &&
        (change.desconto.get(line.Id) ?? 0) == (line.Discount ?? 0)
      ) {
        change.desconto.remove(line.Id);
      }
    }
    dropEqualConditions(change);
    if (
      change.campoDesconto != null &&
      change.descontoGeral != null &&
      (change.descontoGeral ==
      (current(change.proposta, change.campoDesconto) ?? 0))
    ) {
      change.descontoGeral = null;
    }
  }

  private static void dropEqualConditions(Mudanca change) {
    Map<String, Schema.SObjectField> fields = Schema.SObjectType.Quote.fields.getMap();
    List<String> kept = new List<String>();
    for (String name : change.condicoes.order) {
      Schema.DescribeFieldResult field = fields.get(name).getDescribe();
      String before = LOBA_AC_CamposExtra.format(
        field,
        change.proposta.get(name)
      );
      String after = LOBA_AC_CamposExtra.format(
        field,
        change.condicoes.values.get(name)
      );
      if (before == after) {
        change.condicoes.values.remove(name);
      } else {
        kept.add(name);
      }
    }
    change.condicoes.order = kept;
  }

  /**
   * The value a proposal field has now, as a number.
   * @param quote The proposal, read with the field
   * @param field The field's API name
   * @return The number; null for an empty field
   */
  public static Decimal current(Quote quote, String field) {
    Object value = quote.get(field);
    return value == null ? null : Decimal.valueOf(String.valueOf(value));
  }

  /**
   * The lines as the proposal will have them: the lines that stay, with their new quantity and discount, then the new ones.
   * @param change The change, closed by fechar
   * @return One entry per line, in order
   */
  public static List<LinhaFinal> finais(Mudanca change) {
    List<LinhaFinal> result = new List<LinhaFinal>();
    for (QuoteLineItem line : change.atuais) {
      if (change.sai.contains(line.Id)) {
        continue;
      }
      LinhaFinal one = new LinhaFinal();
      one.linhaId = line.Id;
      one.nome = line.Product2.Name;
      one.preco = line.UnitPrice;
      one.quantidade = change.quantidade.containsKey(line.Id)
        ? change.quantidade.get(line.Id)
        : line.Quantity;
      one.desconto = change.desconto.containsKey(line.Id)
        ? change.desconto.get(line.Id)
        : line.Discount;
      result.add(one);
    }
    for (LOBA_PR_LinhasPedido.Linha line : change.novas) {
      LinhaFinal one = new LinhaFinal();
      one.nome = line.entrada.Product2.Name;
      one.preco = line.entrada.UnitPrice;
      one.quantidade = line.quantidade;
      one.desconto = line.desconto;
      result.add(one);
    }
    return result;
  }
}
