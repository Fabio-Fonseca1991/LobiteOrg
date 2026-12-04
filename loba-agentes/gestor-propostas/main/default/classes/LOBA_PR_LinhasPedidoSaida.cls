/**
 * What LOBA_PR_LinhasPedido says and carries: the text of a preview, the payload that travels through the token (and its
 * reading back, in user mode), and the money and quantity formats. Split from LOBA_PR_LinhasPedido to keep each class
 * under 500 lines; callers use the delegates there.
 */
public with sharing class LOBA_PR_LinhasPedidoSaida {
  private static final String SEP = ' · ';

  private LOBA_PR_LinhasPedidoSaida() {
    // Static methods only.
  }

  /**
   * One line per resolved line («3 × Mercedes Sprinter 317 · 45 000 € · 135 000 €», then the stock and the discount
   * when there are any), the sentence of each line that is not resolved, and the total at list prices.
   * @param linhas Lines from match
   * @return The text, one line per request, the total last
   */
  public static String texto(List<LOBA_PR_LinhasPedido.Linha> linhas) {
    List<String> out = new List<String>();
    Decimal total = 0;
    Boolean anyResolved = false;
    for (LOBA_PR_LinhasPedido.Linha line : linhas) {
      if (!line.resolvida()) {
        out.add(line.erro);
        continue;
      }
      anyResolved = true;
      Decimal price = line.entrada.UnitPrice;
      Decimal amount = price * line.quantidade;
      total += amount;
      List<String> parts = new List<String>{
        line.quantidade +
        ' × ' +
        line.entrada.Product2.Name,
        money(price),
        money(amount)
      };
      if (line.stock != null) {
        parts.add(stockText(line));
      }
      if (line.desconto != null && line.desconto != 0) {
        parts.add(
          String.format(
            System.Label.LOBA_PR_LinhasPedido_Desconto,
            new List<String>{ qty(line.desconto) }
          )
        );
      }
      out.add(String.join(parts, SEP));
    }
    if (anyResolved) {
      out.add(
        String.format(
          System.Label.LOBA_PR_LinhasPedido_Total,
          new List<String>{ money(total) }
        )
      );
    }
    return String.join(out, '\n');
  }

  private static String stockText(LOBA_PR_LinhasPedido.Linha line) {
    Decimal missing = line.quantidade - line.stock;
    return missing <= 0
      ? String.format(
          System.Label.LOBA_PR_LinhasPedido_EmStock,
          new List<String>{ qty(line.stock) }
        )
      : String.format(
          System.Label.LOBA_PR_LinhasPedido_AEncomendar,
          new List<String>{ qty(missing), qty(line.stock) }
        );
  }

  /**
   * The resolved lines as plain values that survive JSON, for the token (LOBA_PR_Pedido): per line the entry's Id (e),
   * the quantity (q) and the discount (d, or null). Lines that are not resolved are left out.
   * @param linhas Lines from match
   * @return A list of maps
   */
  public static List<Object> toPayload(
    List<LOBA_PR_LinhasPedido.Linha> linhas
  ) {
    List<Object> payload = new List<Object>();
    for (LOBA_PR_LinhasPedido.Linha line : linhas) {
      if (line.resolvida()) {
        payload.add(
          new Map<String, Object>{
            'e' => String.valueOf(line.entrada.Id),
            'q' => line.quantidade,
            'd' => line.desconto
          }
        );
      }
    }
    return payload;
  }

  /**
   * Reads the lines of a payload again, in user mode, and refuses an entry that no longer exists or is not visible, is
   * no longer active, or is not in the deal's price book. The prices are the entries' prices now.
   * @param payload What toPayload gave, after the token's JSON
   * @param pricebookId The deal's price book
   * @return The lines, or the reason in erro
   */
  public static LOBA_PR_LinhasPedido.Leitura fromPayload(
    List<Object> payload,
    Id pricebookId
  ) {
    LOBA_PR_LinhasPedido.Leitura result = new LOBA_PR_LinhasPedido.Leitura();
    List<Id> ids = new List<Id>();
    List<Integer> quantities = new List<Integer>();
    List<Decimal> discounts = new List<Decimal>();
    try {
      for (Object raw : payload ?? new List<Object>()) {
        Map<String, Object> row = (Map<String, Object>) raw;
        ids.add(Id.valueOf(String.valueOf(row.get('e'))));
        quantities.add(
          Decimal.valueOf(String.valueOf(row.get('q'))).intValue()
        );
        discounts.add(
          row.get('d') == null
            ? null
            : Decimal.valueOf(String.valueOf(row.get('d')))
        );
      }
    } catch (Exception e) {
      result.erro = System.Label.LOBA_PR_LinhasPedido_EntradaDesconhecida;
      return result;
    }
    LOBA_PR_LinhasPedido.Entradas entries = LOBA_PR_LinhasPedido.lerPorId(ids);
    Map<Id, PricebookEntry> found = new Map<Id, PricebookEntry>(entries.lista);
    List<String> errors = new List<String>();
    for (Integer i = 0; i < ids.size(); i++) {
      PricebookEntry entry = found.get(ids[i]);
      String problem = entry == null ||
        quantities[i] < 1
        ? System.Label.LOBA_PR_LinhasPedido_EntradaDesconhecida
        : entryProblem(entry, pricebookId);
      if (problem != null) {
        errors.add(problem);
        continue;
      }
      LOBA_PR_LinhasPedido.Linha line = new LOBA_PR_LinhasPedido.Linha();
      line.entrada = entry;
      line.quantidade = quantities[i];
      line.desconto = discounts[i];
      line.stock = entries.stock(entry);
      result.linhas.add(line);
    }
    if (!errors.isEmpty()) {
      result.linhas = new List<LOBA_PR_LinhasPedido.Linha>();
      result.erro = LOBA_PR_Erros.join(errors);
    }
    return result;
  }

  private static String entryProblem(PricebookEntry entry, Id pricebookId) {
    List<String> name = new List<String>{ entry.Product2.Name };
    if (entry.Pricebook2Id != pricebookId) {
      return String.format(
        System.Label.LOBA_PR_LinhasPedido_EntradaForaDaLista,
        name
      );
    }
    return entry.IsActive
      ? null
      : String.format(System.Label.LOBA_PR_LinhasPedido_EntradaInativa, name);
  }

  /**
   * An amount with its cents when it has them («36 000 €», «12,50 €»), as the proposal readings write it.
   * @param value The amount
   * @return The text; null for null
   */
  public static String money(Decimal value) {
    if (value == null) {
      return null;
    }
    Decimal rounded = value.setScale(2, System.RoundingMode.HALF_UP);
    if (rounded == rounded.setScale(0, System.RoundingMode.HALF_UP)) {
      return LOBA_AC_OpportunityContextFormatter.formatMoney(rounded);
    }
    Decimal positive = rounded.abs();
    Long whole = positive.longValue();
    Long cents = ((positive - whole) * 100)
      .setScale(0, System.RoundingMode.HALF_UP)
      .longValue();
    return (rounded < 0 ? '-' : '') +
      LOBA_AC_OpportunityContextFormatter.formatMoney(Decimal.valueOf(whole))
        .removeEnd(' €') +
      ',' +
      String.valueOf(cents).leftPad(2, '0') +
      ' €';
  }

  /**
   * A quantity without trailing zeros and with the decimal comma («3», «7,5»).
   * @param value The number
   * @return The text; empty for null
   */
  public static String qty(Decimal value) {
    return value == null
      ? ''
      : value.stripTrailingZeros().toPlainString().replace('.', ',');
  }

  /**
   * Unsaved quote lines for the resolved lines (see LOBA_PR_LinhasPedido.toQuoteLines).
   * @param linhas Lines from match or fromPayload
   * @param quoteId The quote
   * @return One QuoteLineItem per resolved line, in order
   */
  public static List<QuoteLineItem> toQuoteLines(
    List<LOBA_PR_LinhasPedido.Linha> linhas,
    Id quoteId
  ) {
    List<QuoteLineItem> built = new List<QuoteLineItem>();
    for (LOBA_PR_LinhasPedido.Linha line : linhas) {
      if (!line.resolvida()) {
        continue;
      }
      QuoteLineItem item = new QuoteLineItem(
        QuoteId = quoteId,
        PricebookEntryId = line.entrada.Id,
        Quantity = line.quantidade,
        UnitPrice = line.entrada.UnitPrice
      );
      if (line.desconto != null) {
        item.Discount = line.desconto;
      }
      built.add(item);
    }
    return built;
  }
}
