/**
 * The lines a user asked for in words («3 Sprinter 317; 2 Vito @ 5 %»), matched to the deal's price book. Step 2 of the
 * proposals writing engine: the create action reads the words with parse, matches them with match, shows texto in the
 * preview, carries the lines through the token with toPayload and fromPayload, and builds the quote's lines with
 * toQuoteLines. Nothing here writes a record.
 *
 * Every read is in user mode and only on the price book given (nothing outside the deal's price book is ever matched or
 * written). A product matches on name, code and family, without accents or case and in any order of the words; a code
 * or a name that equals the words exactly wins over longer matches. The units in stock come from the Product2 field the
 * org names in the configuration key LOBA_AC_Config.PRODUCT_STOCK_FIELD; when the key is blank, or names a field that
 * does not exist or the user cannot read, the org keeps no stock and the lines say nothing about it. The field may be a
 * number or text that holds a number; any other text counts as no stock.
 *
 * @example
 * List<LOBA_PR_LinhasPedido.Linha> lines = LOBA_PR_LinhasPedido.match(
 *   LOBA_PR_LinhasPedido.parse('3 Sprinter 317; Vito x2 @ 5 %'),
 *   deal.Pricebook2Id
 * );
 * String preview = LOBA_PR_LinhasPedido.texto(lines);
 */
public with sharing class LOBA_PR_LinhasPedido {
  /** Most candidates listed when several products match. */
  public static final Integer MAX_CANDIDATES = 5;
  /** Most price book entries read (ordered by product name). */
  public static final Integer MAX_ENTRIES = 5000;

  private static final String DECIMAL_TEXT = '\\d+(?:[.,]\\d+)?';
  private static final Pattern DISCOUNT = Pattern.compile(
    '^(.*?)\\s*(?:@\\s*(' +
      DECIMAL_TEXT +
      ')\\s*%|\\(\\s*(' +
      DECIMAL_TEXT +
      ')\\s*%\\s*\\))$'
  );
  private static final Pattern LEADING_QUANTITY = Pattern.compile(
    '^(-?' + DECIMAL_TEXT + ')(?:\\s*[x×*](?=\\s|$)\\s*|\\s+|$)(.*)$'
  );
  private static final Pattern TRAILING_QUANTITY = Pattern.compile(
    '^(.*\\S)(?:\\s+[x*]|\\s*×)\\s*(\\d+)$'
  );
  private static final Pattern PLAIN_NUMBER = Pattern.compile(
    '-?\\d+(\\.\\d+)?'
  );
  private static final Map<String, String> PLAIN_CACHE = new Map<String, String>();

  /** One item of the user's words, read but not yet matched. */
  public class Item {
    /** The item as the user wrote it (spaces normalised). */
    public String texto;
    /** The product words, without the quantity and the discount. */
    public String palavras;
    /** Units asked for: a whole number of 1 or more; 1 when none was written. */
    public Integer quantidade;
    /** Line discount in percent, or null. */
    public Decimal desconto;
    /** Why the item cannot be used (a sentence naming it), or null. */
    public String erro;

    /**
     * Whether the item was read without a problem.
     * @return True when there is no error
     */
    public Boolean ok() {
      return erro == null;
    }
  }

  /** The price book's active entries, read once, and the stock field in use. */
  public class Entradas {
    /** The active entries, by product name. */
    public List<PricebookEntry> lista = new List<PricebookEntry>();
    /** The Product2 field that holds the units in stock; null when the org keeps none. */
    public String campoStock;

    /**
     * The units in stock of an entry's product.
     * @param entrada An entry read by ler
     * @return The units; null when the org keeps no stock or the product has no number
     */
    public Decimal stock(PricebookEntry entrada) {
      if (campoStock == null || entrada?.Product2 == null) {
        return null;
      }
      Object raw = entrada.Product2.get(campoStock);
      String text = raw == null
        ? ''
        : String.valueOf(raw).trim().replace(',', '.');
      return PLAIN_NUMBER.matcher(text).matches()
        ? Decimal.valueOf(text)
        : null;
    }
  }

  /** One requested line after the match. */
  public class Linha {
    /** The item it comes from. */
    public Item item;
    /** The entry when exactly one matched; null otherwise. */
    public PricebookEntry entrada;
    /** Units asked for. */
    public Integer quantidade;
    /** Line discount in percent, or null. */
    public Decimal desconto;
    /** Units in stock; null when the org keeps no stock. */
    public Decimal stock;
    /** The first MAX_CANDIDATES entries when several matched. */
    public List<PricebookEntry> candidatos = new List<PricebookEntry>();
    /** How many entries matched. */
    public Integer correspondencias = 0;
    /** The sentence to show when the line is not resolved: a bad item, nothing found, or which one. */
    public String erro;

    /**
     * Whether exactly one entry matched.
     * @return True when entrada is set
     */
    public Boolean resolvida() {
      return entrada != null;
    }
  }

  /** The lines read back from a payload, or why they cannot be used. */
  public class Leitura {
    /** The lines, in the payload's order; empty when erro is set. */
    public List<Linha> linhas = new List<Linha>();
    /** The sentence that refuses the payload, or null. */
    public String erro;
  }

  private LOBA_PR_LinhasPedido() {
    // Static methods only.
  }

  // ─── Reading the words ───────────────────────────────────────────────

  /**
   * Reads what the agent's model extracted from the user's words: items separated by «;» or new lines, each a quantity
   * and product words in the forms «3 Sprinter 317», «Sprinter 317 x3», «3x Sprinter 317», «3 × Sprinter» or just
   * «Sprinter 317» (1 unit), with an optional discount at the end («@ 5 %» or «(5 %)»). An item that cannot be used
   * carries its error and the others are still read.
   * @param texto The user's items
   * @return The items in order; empty for blank text
   */
  public static List<Item> parse(String texto) {
    List<Item> items = new List<Item>();
    for (String part : (texto ?? '').split('[;\\n\\r]+')) {
      String text = part.normalizeSpace();
      if (text != '') {
        items.add(readItem(text));
      }
    }
    return items;
  }

  private static Item readItem(String text) {
    Item item = new Item();
    item.texto = text;
    String rest = text;
    Matcher discount = DISCOUNT.matcher(rest);
    if (discount.matches()) {
      rest = discount.group(1);
      item.desconto = Decimal.valueOf(
        (discount.group(2) ?? discount.group(3)).replace(',', '.')
      );
    }
    String quantity = null;
    Matcher leading = LEADING_QUANTITY.matcher(rest);
    Matcher trailing = TRAILING_QUANTITY.matcher(rest);
    if (leading.matches()) {
      quantity = leading.group(1);
      rest = leading.group(2);
    } else if (trailing.matches()) {
      quantity = trailing.group(2);
      rest = trailing.group(1);
    }
    item.palavras = rest.trim();
    if (item.palavras == '') {
      item.erro = String.format(
        System.Label.LOBA_PR_LinhasPedido_SemProduto,
        new List<String>{ text }
      );
    } else if (quantity != null && wholeQuantity(quantity) == null) {
      item.erro = String.format(
        System.Label.LOBA_PR_LinhasPedido_QuantidadeInvalida,
        new List<String>{ text }
      );
    } else if (item.desconto != null && item.desconto > 100) {
      item.erro = String.format(
        System.Label.LOBA_PR_LinhasPedido_DescontoInvalido,
        new List<String>{ text }
      );
    }
    item.quantidade = quantity == null ? 1 : wholeQuantity(quantity);
    return item;
  }

  /** The quantity when it is a whole number of 1 or more; null otherwise. */
  private static Integer wholeQuantity(String raw) {
    if (!Pattern.matches('\\d+', raw)) {
      return null;
    }
    try {
      Integer value = Integer.valueOf(raw);
      return value >= 1 ? value : null;
    } catch (Exception e) {
      return null;
    }
  }

  // ─── Reading the price book ──────────────────────────────────────────

  /**
   * Reads the price book's active entries in user mode, in one query, with the product's name, code and family, the
   * price and, when the org keeps stock, the stock field.
   * @param pricebookId The deal's price book
   * @return The entries by product name (at most MAX_ENTRIES) and the stock field in use
   */
  public static Entradas ler(Id pricebookId) {
    Entradas read = new Entradas();
    read.campoStock = stockField();
    read.lista = queryEntries(
      read.campoStock,
      'Pricebook2Id = :pricebookId AND IsActive = TRUE',
      new Map<String, Object>{ 'pricebookId' => pricebookId }
    );
    return read;
  }

  /**
   * Reads entries by Id in user mode, whatever their price book or state, with the same fields and stock field as ler.
   * @param ids The entries' Ids
   * @return The entries that exist and are visible, and the stock field in use
   */
  public static Entradas lerPorId(List<Id> ids) {
    Entradas read = new Entradas();
    read.campoStock = stockField();
    read.lista = queryEntries(
      read.campoStock,
      'Id IN :ids',
      new Map<String, Object>{ 'ids' => ids }
    );
    return read;
  }

  /**
   * The entries whose product name, code and family together contain every word, without accents or case and in any
   * order. Blank words keep every entry.
   * @param entradas Entries read by ler
   * @param palavras The user's words
   * @return The matching entries, in the same order
   */
  public static List<PricebookEntry> filtrar(
    List<PricebookEntry> entradas,
    String palavras
  ) {
    List<String> words = new List<String>();
    for (String word : plain(palavras).split('[^a-z0-9]+')) {
      if (word != '') {
        words.add(word);
      }
    }
    List<PricebookEntry> found = new List<PricebookEntry>();
    for (PricebookEntry entry : entradas) {
      String text = plain(
        entry.Product2.Name +
          ' ' +
          (entry.Product2.ProductCode ?? '') +
          ' ' +
          (entry.Product2.Family ?? '')
      );
      Boolean all = true;
      for (String word : words) {
        all = all && text.contains(word);
      }
      if (all) {
        found.add(entry);
      }
    }
    return found;
  }

  // ─── Matching ────────────────────────────────────────────────────────

  /**
   * Matches each item to the price book's active entries. Exactly one entry resolves the line; several give the first
   * MAX_CANDIDATES as numbered candidates in the line's sentence; none says so. A product code (or else a name) that
   * equals the words exactly wins over the other matches. An item that could not be read keeps its error.
   * @param itens Items read by parse
   * @param pricebookId The deal's price book
   * @return One line per item, in order
   */
  public static List<Linha> match(List<Item> itens, Id pricebookId) {
    List<Linha> lines = new List<Linha>();
    Entradas entries = null;
    for (Item item : itens) {
      Linha line = new Linha();
      line.item = item;
      line.quantidade = item.quantidade;
      line.desconto = item.desconto;
      lines.add(line);
      if (!item.ok()) {
        line.erro = item.erro;
        continue;
      }
      entries = entries ?? ler(pricebookId);
      List<PricebookEntry> found = narrow(
        filtrar(entries.lista, item.palavras),
        item.palavras
      );
      line.correspondencias = found.size();
      if (found.size() == 1) {
        line.entrada = found[0];
        line.stock = entries.stock(found[0]);
      } else if (found.isEmpty()) {
        line.erro = String.format(
          System.Label.LOBA_PR_LinhasPedido_NaoEncontrado,
          new List<String>{ item.palavras }
        );
      } else {
        for (Integer i = 0; i < Math.min(found.size(), MAX_CANDIDATES); i++) {
          line.candidatos.add(found[i]);
        }
        line.erro = String.format(
          System.Label.LOBA_PR_LinhasPedido_VariosProdutos,
          new List<String>{
            String.valueOf(found.size()),
            item.palavras,
            candidateList(line.candidatos)
          }
        );
      }
    }
    return lines;
  }

  // The entries whose code, or else name, equals the words; else those whose name holds the words as one phrase
  // («Classe C 220 d» is not in «… Classe E 220 d», though each of its words is); all of them when none does.
  private static List<PricebookEntry> narrow(
    List<PricebookEntry> found,
    String words
  ) {
    String wanted = plain(words);
    List<PricebookEntry> byCode = new List<PricebookEntry>();
    List<PricebookEntry> byName = new List<PricebookEntry>();
    List<PricebookEntry> byPhrase = new List<PricebookEntry>();
    for (PricebookEntry entry : found) {
      String name = plain(entry.Product2.Name);
      if (plain(entry.Product2.ProductCode) == wanted) {
        byCode.add(entry);
      }
      if (name == wanted) {
        byName.add(entry);
      }
      if (wanted != '' && name.contains(wanted)) {
        byPhrase.add(entry);
      }
    }
    if (!byCode.isEmpty() || !byName.isEmpty()) {
      return byCode.isEmpty() ? byName : byCode;
    }
    return byPhrase.isEmpty() ? found : byPhrase;
  }

  private static String candidateList(List<PricebookEntry> candidates) {
    List<String> parts = new List<String>();
    for (Integer i = 0; i < candidates.size(); i++) {
      Product2 product = candidates[i].Product2;
      parts.add(
        (i + 1) +
          '. ' +
          product.Name +
          (String.isBlank(product.ProductCode)
            ? ''
            : ' (' + product.ProductCode + ')')
      );
    }
    return String.join(parts, '; ');
  }

  // ─── Text, token and formats (LOBA_PR_LinhasPedidoSaida) ─────────────

  /**
   * One line per resolved line («3 × Mercedes Sprinter 317 · 45 000 € · 135 000 €», then the stock and the discount
   * when there are any), the sentence of each line that is not resolved, and the total at list prices.
   * @param linhas Lines from match
   * @return The text, one line per request, the total last
   */
  public static String texto(List<Linha> linhas) {
    return LOBA_PR_LinhasPedidoSaida.texto(linhas);
  }

  /**
   * The resolved lines as plain values that survive JSON, for the token (LOBA_PR_Pedido): per line the entry's Id (e),
   * the quantity (q) and the discount (d, or null). Lines that are not resolved are left out.
   * @param linhas Lines from match
   * @return A list of maps
   */
  public static List<Object> toPayload(List<Linha> linhas) {
    return LOBA_PR_LinhasPedidoSaida.toPayload(linhas);
  }

  /**
   * Reads the lines of a payload again, in user mode, and refuses an entry that no longer exists or is not visible, is
   * no longer active, or is not in the deal's price book. The prices are the entries' prices now.
   * @param payload What toPayload gave, after the token's JSON
   * @param pricebookId The deal's price book
   * @return The lines, or the reason in erro
   */
  public static Leitura fromPayload(List<Object> payload, Id pricebookId) {
    return LOBA_PR_LinhasPedidoSaida.fromPayload(payload, pricebookId);
  }

  /**
   * An amount with its cents when it has them («36 000 €», «12,50 €»), as the proposal readings write it.
   * @param value The amount
   * @return The text; null for null
   */
  public static String money(Decimal value) {
    return LOBA_PR_LinhasPedidoSaida.money(value);
  }

  /**
   * A quantity without trailing zeros and with the decimal comma («3», «7,5»).
   * @param value The number
   * @return The text; empty for null
   */
  public static String qty(Decimal value) {
    return LOBA_PR_LinhasPedidoSaida.qty(value);
  }

  /**
   * Unsaved quote lines for the resolved lines: the entry, the quantity, the entry's price and the discount when one
   * was given. The caller inserts them.
   * @param linhas Lines from match or fromPayload
   * @param quoteId The quote
   * @return One QuoteLineItem per resolved line, in order
   */
  public static List<QuoteLineItem> toQuoteLines(
    List<Linha> linhas,
    Id quoteId
  ) {
    return LOBA_PR_LinhasPedidoSaida.toQuoteLines(linhas, quoteId);
  }

  // ─── Query ───────────────────────────────────────────────────────────

  /** The Product2 field that holds the stock, as the schema spells it; null when none is set or usable. */
  private static String stockField() {
    String configured = (LOBA_AC_Config.get(
        LOBA_AC_Config.PRODUCT_STOCK_FIELD
      ) ?? '')
      .trim();
    Schema.SObjectField token = configured == ''
      ? null
      : Schema.SObjectType.Product2.fields.getMap().get(configured);
    return token != null && token.getDescribe().isAccessible()
      ? token.getDescribe().getName()
      : null;
  }

  /** Entries with the fields every reading needs; the filter and its binds are code constants. */
  private static List<PricebookEntry> queryEntries(
    String stock,
    String filter,
    Map<String, Object> binds
  ) {
    List<String> fields = new List<String>{
      'Id',
      'Pricebook2Id',
      'Product2Id',
      'Product2.Name',
      'Product2.ProductCode',
      'Product2.Family',
      'UnitPrice',
      'IsActive'
    };
    if (stock != null && !fields.contains('Product2.' + stock)) {
      fields.add('Product2.' + stock);
    }
    return Database.queryWithBinds(
      'SELECT ' +
        String.join(fields, ', ') +
        ' FROM PricebookEntry WHERE ' +
        filter +
        ' ORDER BY Product2.Name, Id LIMIT ' +
        MAX_ENTRIES,
      binds,
      AccessLevel.USER_MODE
    );
  }

  private static String plain(String text) {
    String key = text ?? '';
    if (!PLAIN_CACHE.containsKey(key)) {
      PLAIN_CACHE.put(key, LOBA_AC_Pesquisa.plain(key));
    }
    return PLAIN_CACHE.get(key);
  }
}
