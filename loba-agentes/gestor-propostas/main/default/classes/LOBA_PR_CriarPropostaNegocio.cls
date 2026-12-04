/**
 * The products a deal already has, as the lines of a new proposal (what Salesforce's own «New Quote» does). Used by
 * LOBA_PR_CriarProposta when the user named no products: the review is built from the deal's lines, in the deal's order,
 * each at the deal line's own price, quantity, discount and description, and the save writes exactly those lines.
 *
 * One query in the review (the deal's lines with their price book entry and product, in user mode, with only the fields
 * the user can read, so a field he cannot see never fails it). Nothing is read in the save: the token carries what the
 * save needs (the deal line's Id, its price, its description and its exact quantity) next to the lines' usual keys,
 * which LOBA_PR_LinhasPedido still checks. The only prices written are the entry's price or the deal line's own.
 *
 * The line's discount is OpportunityLineItem.Discount when the user can read it; otherwise it is derived from the
 * line's TotalPrice: 100 × (1 − TotalPrice ÷ (Quantity × UnitPrice)), at two decimals.
 *
 * A deal line whose entry or product is inactive, or whose entry the user cannot read, cannot go on a proposal: it is
 * named in the review and left out.
 */
public with sharing class LOBA_PR_CriarPropostaNegocio {
  public static final Integer MAX_LINES = 200;
  /** Token keys of a deal line, next to the keys of LOBA_PR_LinhasPedido.toPayload (e, q, d). */
  public static final String KEY_PRICE = 'p';
  public static final String KEY_DEAL_LINE = 'o';
  public static final String KEY_DESCRIPTION = 'x';
  public static final String KEY_QUANTITY = 'qd';

  /** Tests: a deal line's Id and the total to derive its discount from, as when the user cannot read Discount. */
  @TestVisible
  private static Map<Id, Decimal> totalOverride = new Map<Id, Decimal>();

  /** What a line carries beyond LOBA_PR_LinhasPedido.Linha. */
  public class Extra {
    public Id linhaId;
    /** The deal line's sales price. */
    public Decimal preco;
    /** The entry's list price. */
    public Decimal tabela;
    public String descricao;
    /** The deal line's exact quantity. */
    public Decimal quantidade;
  }

  /** The deal's lines read for a proposal. */
  public class Leitura {
    /** The lines that can go, in the deal's order. */
    public List<LOBA_PR_LinhasPedido.Linha> linhas = new List<LOBA_PR_LinhasPedido.Linha>();
    /** One per line, same order. */
    public List<Extra> extras = new List<Extra>();
    /** The names of the lines that cannot go. */
    public List<String> ignoradas = new List<String>();
    /** The sentence that refuses the deal's lines (none of them can go), or null. */
    public String erro;
    /** True when the lines are the deal's own; false when they come from the user's words. */
    public Boolean doNegocio = false;

    /**
     * The review's text: the sentence, the lines, the total after the discounts and the lines left out.
     * @return The text, one line per sentence
     */
    public String texto() {
      if (!doNegocio) {
        return LOBA_PR_LinhasPedido.texto(linhas);
      }
      List<String> out = new List<String>{
        System.Label.LOBA_PR_CriarProposta_NegocioIntro
      };
      Decimal total = 0;
      for (Integer i = 0; i < linhas.size(); i++) {
        LOBA_PR_LinhasPedido.Linha line = linhas[i];
        Extra extra = extras[i];
        Decimal amount = extra.preco * extra.quantidade;
        List<String> parts = new List<String>{
          LOBA_PR_LinhasPedido.qty(extra.quantidade) +
          ' × ' +
          line.entrada.Product2.Name,
          LOBA_PR_LinhasPedido.money(extra.preco),
          LOBA_PR_LinhasPedido.money(amount)
        };
        if (extra.tabela != extra.preco) {
          parts.add(
            String.format(
              System.Label.LOBA_PR_CriarProposta_NegocioTabela,
              new List<String>{ LOBA_PR_LinhasPedido.money(extra.tabela) }
            )
          );
        }
        if (line.desconto != null && line.desconto != 0) {
          parts.add(
            String.format(
              System.Label.LOBA_PR_LinhasPedido_Desconto,
              new List<String>{ LOBA_PR_LinhasPedido.qty(line.desconto) }
            )
          );
        }
        total += lineTotal(extra.quantidade, extra.preco, line.desconto);
        out.add(String.join(parts, ' · '));
      }
      out.add(
        String.format(
          System.Label.LOBA_PR_CriarProposta_NegocioTotal,
          new List<String>{ LOBA_PR_LinhasPedido.money(total) }
        )
      );
      if (!ignoradas.isEmpty()) {
        out.add(ignoradasTexto(System.Label.LOBA_PR_CriarProposta_NegocioIgnoradas, ignoradas));
      }
      return String.join(out, '\n');
    }

    /**
     * The lines for the token: the usual keys and, for each, the deal line's own values.
     * @return A list of maps, as LOBA_PR_LinhasPedido.toPayload gives
     */
    public List<Object> toPayload() {
      List<Object> payload = LOBA_PR_LinhasPedido.toPayload(linhas);
      if (!doNegocio) {
        return payload;
      }
      for (Integer i = 0; i < payload.size(); i++) {
        Map<String, Object> row = (Map<String, Object>) payload[i];
        row.put(KEY_PRICE, extras[i].preco);
        row.put(KEY_DEAL_LINE, String.valueOf(extras[i].linhaId));
        row.put(KEY_DESCRIPTION, extras[i].descricao);
        row.put(KEY_QUANTITY, extras[i].quantidade);
      }
      return payload;
    }
  }

  private LOBA_PR_CriarPropostaNegocio() {
    // Static methods only.
  }

  /**
   * The lines of a proposal. With products named they are matched to the deal's price book, exactly as before. With none
   * named, and the deal having products, they are the deal's own (one query); a deal without products gives no lines.
   * @param deal The deal (Id and Pricebook2Id)
   * @param linhasPedidas The «linhas» the user gave
   * @return The lines (doNegocio says where they came from), or erro when none of the deal's lines can go
   */
  public static Leitura ler(Opportunity deal, String linhasPedidas) {
    String query = String.isBlank(linhasPedidas) ? buildQuery() : null;
    List<OpportunityLineItem> rows = query == null
      ? new List<OpportunityLineItem>()
      : (List<OpportunityLineItem>) Database.queryWithBinds(
          query,
          new Map<String, Object>{ 'dealId' => deal.Id },
          AccessLevel.USER_MODE
        );
    Leitura read = new Leitura();
    if (rows.isEmpty()) {
      read.linhas = LOBA_PR_LinhasPedido.match(
        LOBA_PR_LinhasPedido.parse(linhasPedidas),
        deal.Pricebook2Id
      );
      return read;
    }
    if (rows.size() > MAX_LINES) {
      // Never a silent cut: a proposal that dropped some of the deal's products would not be the deal's.
      read.erro = String.format(
        System.Label.LOBA_PR_CriarProposta_NegocioMuitas,
        new List<String>{ String.valueOf(MAX_LINES) }
      );
      return read;
    }
    read.doNegocio = true;
    for (OpportunityLineItem row : rows) {
      Map<String, Object> values = row.getPopulatedFieldsAsMap();
      PricebookEntry entry = (PricebookEntry) values.get('PricebookEntry');
      Decimal quantity = (Decimal) values.get('Quantity');
      if (!usable(entry) || quantity == null || quantity <= 0) {
        read.ignoradas.add(nameOf(row, entry));
        continue;
      }
      LOBA_PR_LinhasPedido.Linha line = new LOBA_PR_LinhasPedido.Linha();
      line.entrada = entry;
      line.quantidade = Math.max(1, quantity.round(System.RoundingMode.CEILING).intValue());
      Extra extra = new Extra();
      extra.linhaId = row.Id;
      extra.preco = (Decimal) values.get('UnitPrice') ?? entry.UnitPrice;
      extra.tabela = entry.UnitPrice;
      extra.descricao = (String) values.get('Description');
      extra.quantidade = quantity;
      line.desconto = discount(row.Id, values, quantity, extra.preco);
      read.linhas.add(line);
      read.extras.add(extra);
    }
    if (read.linhas.isEmpty()) {
      read.erro = ignoradasTexto(System.Label.LOBA_PR_CriarProposta_NegocioNenhuma, read.ignoradas);
    }
    return read;
  }

  /**
   * The quote lines of a save: the usual ones, with the deal line's price, description, exact quantity and, when the
   * org lets the user write it, the link to the deal line. Lines that came from words are left as they are.
   * @param linhas The lines read back from the token
   * @param payload The token's lines, as they were written (same order)
   * @param quoteId The quote
   * @return One QuoteLineItem per line
   */
  public static List<QuoteLineItem> toQuoteLines(
    List<LOBA_PR_LinhasPedido.Linha> linhas,
    List<Object> payload,
    Id quoteId
  ) {
    List<QuoteLineItem> built = LOBA_PR_LinhasPedido.toQuoteLines(linhas, quoteId);
    Map<String, Schema.SObjectField> fields = Schema.SObjectType.QuoteLineItem.fields.getMap();
    Boolean canLink = createable(fields, 'OpportunityLineItemId');
    Boolean canDescribe = createable(fields, 'Description');
    for (Integer i = 0; i < built.size() && i < (payload ?? new List<Object>()).size(); i++) {
      Map<String, Object> row = (Map<String, Object>) payload[i];
      if (!row.containsKey(KEY_DEAL_LINE)) {
        continue;
      }
      built[i].UnitPrice = Decimal.valueOf(String.valueOf(row.get(KEY_PRICE)));
      built[i].Quantity = Decimal.valueOf(String.valueOf(row.get(KEY_QUANTITY)));
      if (canLink) {
        built[i].put('OpportunityLineItemId', Id.valueOf(String.valueOf(row.get(KEY_DEAL_LINE))));
      }
      if (canDescribe && row.get(KEY_DESCRIPTION) != null) {
        built[i].put('Description', String.valueOf(row.get(KEY_DESCRIPTION)));
      }
    }
    return built;
  }

  /**
   * The discount of a deal line, in percent at two decimals.
   * @param quantity The line's quantity
   * @param unitPrice The line's sales price
   * @param totalPrice The line's total price
   * @return 100 × (1 − total ÷ (quantity × price)); null when there is no discount or quantity × price is not above 0
   */
  public static Decimal derivedDiscount(Decimal quantity, Decimal unitPrice, Decimal totalPrice) {
    if (quantity == null || unitPrice == null || totalPrice == null || quantity * unitPrice <= 0) {
      return null;
    }
    Decimal percent = (100 * (1 - totalPrice / (quantity * unitPrice))).setScale(2, System.RoundingMode.HALF_UP);
    return percent == 0 ? null : percent;
  }

  /**
   * What a line comes to after its discount, at two decimals.
   * @param quantity Units
   * @param price Unit price
   * @param discount Percent, or null
   * @return The line's total
   */
  public static Decimal lineTotal(Decimal quantity, Decimal price, Decimal discount) {
    return (quantity * price * (1 - (discount ?? 0) / 100)).setScale(2, System.RoundingMode.HALF_UP);
  }

  private static Decimal discount(Id lineId, Map<String, Object> values, Decimal quantity, Decimal price) {
    if (totalOverride.containsKey(lineId)) {
      return derivedDiscount(quantity, price, totalOverride.get(lineId));
    }
    if (values.containsKey('Discount')) {
      Decimal given = (Decimal) values.get('Discount');
      return given == null || given == 0 ? null : given;
    }
    return derivedDiscount(quantity, price, (Decimal) values.get('TotalPrice'));
  }

  private static Boolean usable(PricebookEntry entry) {
    if (entry == null || entry.Id == null) {
      return false;
    }
    Map<String, Object> entryValues = entry.getPopulatedFieldsAsMap();
    Product2 product = (Product2) entryValues.get('Product2');
    return entryValues.get('UnitPrice') != null &&
      entryValues.get('IsActive') == true &&
      product != null &&
      product.getPopulatedFieldsAsMap().get('Name') != null &&
      product.getPopulatedFieldsAsMap().get('IsActive') != false;
  }

  private static String nameOf(OpportunityLineItem row, PricebookEntry entry) {
    Map<String, Object> values = row.getPopulatedFieldsAsMap();
    Product2 product = entry == null ? null : (Product2) entry.getPopulatedFieldsAsMap().get('Product2');
    String name = product == null ? null : (String) product.getPopulatedFieldsAsMap().get('Name');
    return name ?? (String) values.get('Name') ?? String.valueOf(row.Id);
  }

  private static String ignoradasTexto(String label, List<String> names) {
    return String.format(label, new List<String>{ String.join(names, '; ') });
  }

  private static Boolean createable(Map<String, Schema.SObjectField> fields, String name) {
    Schema.SObjectField field = fields.get(name);
    return field != null && field.getDescribe().isCreateable();
  }

  /** The query on the deal's lines with the fields the user can read; null when the line's own essentials are hidden. */
  private static String buildQuery() {
    Map<String, Schema.SObjectField> line = Schema.SObjectType.OpportunityLineItem.fields.getMap();
    Map<String, Schema.SObjectField> entry = Schema.SObjectType.PricebookEntry.fields.getMap();
    Map<String, Schema.SObjectField> product = Schema.SObjectType.Product2.fields.getMap();
    if (!readable(line, 'PricebookEntryId') || !readable(line, 'Quantity') || !readable(line, 'UnitPrice')) {
      return null;
    }
    List<String> fields = new List<String>{ 'Id' };
    for (String name : new List<String>{ 'PricebookEntryId', 'Quantity', 'UnitPrice', 'TotalPrice', 'Discount', 'Description', 'Name' }) {
      if (readable(line, name)) {
        fields.add(name);
      }
    }
    for (String name : new List<String>{ 'UnitPrice', 'IsActive' }) {
      if (readable(entry, name)) {
        fields.add('PricebookEntry.' + name);
      }
    }
    for (String name : new List<String>{ 'Name', 'IsActive' }) {
      if (readable(product, name)) {
        fields.add('PricebookEntry.Product2.' + name);
      }
    }
    List<String> order = new List<String>();
    for (String name : new List<String>{ 'SortOrder', 'CreatedDate' }) {
      if (readable(line, name)) {
        order.add(name);
      }
    }
    order.add('Id');
    return 'SELECT ' +
      String.join(fields, ', ') +
      ' FROM OpportunityLineItem WHERE OpportunityId = :dealId ORDER BY ' +
      String.join(order, ', ') +
      ' LIMIT ' +
      (MAX_LINES + 1);
  }

  private static Boolean readable(Map<String, Schema.SObjectField> fields, String name) {
    Schema.SObjectField field = fields.get(name);
    return field != null && field.getDescribe().isAccessible();
  }
}
