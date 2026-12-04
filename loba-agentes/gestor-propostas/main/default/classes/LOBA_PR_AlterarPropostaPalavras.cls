/**
 * The user's words about the lines a proposal already has («tirar», «quantidades», «descontosLinhas») matched to those
 * lines by product name and code, without case or accents and with the words in any order: part of the work of
 * LOBA_PR_AlterarProposta, split from LOBA_PR_AlterarPropostaLeitura to keep each class under 500 lines. A word that fits
 * several lines or none is never guessed: it becomes a question in the change's erro. Nothing is read from the org and
 * nothing is written here.
 */
public with sharing class LOBA_PR_AlterarPropostaPalavras {
  /** «words: value» as the user wrote it. */
  private class Par {
    String texto;
    String palavras;
    String valor;
  }

  private LOBA_PR_AlterarPropostaPalavras() {
    // Static methods only.
  }

  /**
   * Matches the user's words to the proposal's lines. The Mudanca carries the lines that leave, the new quantities and the
   * new discounts, or in erro every question (a word that fits several lines or none, a value that is not a number, a
   * line asked to leave and to change).
   * @param quote The proposal
   * @param atuais Its lines, from linhas
   * @param tirar Product words of the lines to remove, separated by «;»
   * @param quantidades «Words: quantity» for lines that stay, separated by «;»
   * @param descontos «Words: percent» for lines that stay, separated by «;»
   * @return The change so far
   */
  public static LOBA_PR_AlterarPropostaLeitura.Mudanca ler(
    Quote quote,
    List<QuoteLineItem> atuais,
    String tirar,
    String quantidades,
    String descontos
  ) {
    LOBA_PR_AlterarPropostaLeitura.Mudanca change = new LOBA_PR_AlterarPropostaLeitura.Mudanca();
    change.proposta = quote;
    change.atuais = atuais;
    List<String> errors = new List<String>();
    for (String part : split(tirar)) {
      QuoteLineItem line = find(atuais, part, quote.QuoteNumber, errors);
      if (line != null) {
        change.sai.add(line.Id);
      }
    }
    for (Par pair : pares(quantidades)) {
      Integer quantity = quantidadeDe(pair.valor);
      if (quantity == null || String.isBlank(pair.palavras)) {
        errors.add(
          String.format(
            System.Label.LOBA_PR_AlterarProposta_QuantidadeInvalida,
            new List<String>{ pair.texto }
          )
        );
        continue;
      }
      QuoteLineItem line = find(
        atuais,
        pair.palavras,
        quote.QuoteNumber,
        errors
      );
      if (line != null) {
        change.quantidade.put(line.Id, quantity);
      }
    }
    for (Par pair : pares(descontos)) {
      try {
        if (String.isBlank(pair.palavras)) {
          throw new IllegalArgumentException(pair.texto);
        }
        Decimal discount = descontoDe(pair.valor);
        QuoteLineItem line = find(
          atuais,
          pair.palavras,
          quote.QuoteNumber,
          errors
        );
        if (line != null) {
          change.desconto.put(line.Id, discount == 0 ? null : discount);
        }
      } catch (IllegalArgumentException e) {
        errors.add(
          String.format(
            System.Label.LOBA_PR_AlterarProposta_DescontoLinhaInvalido,
            new List<String>{ pair.texto }
          )
        );
      }
    }
    leavingAndChanging(change, errors);
    change.erro = errors.isEmpty() ? null : LOBA_PR_Erros.join(errors);
    return change;
  }

  /** A line asked to leave and to change is a question: the line stays out of the changes. */
  private static void leavingAndChanging(
    LOBA_PR_AlterarPropostaLeitura.Mudanca change,
    List<String> errors
  ) {
    for (QuoteLineItem line : change.atuais) {
      if (
        change.sai.contains(line.Id) &&
        (change.quantidade.containsKey(line.Id) ||
        change.desconto.containsKey(line.Id))
      ) {
        errors.add(
          String.format(
            System.Label.LOBA_PR_AlterarProposta_TiraEMuda,
            new List<String>{ line.Product2.Name }
          )
        );
        change.quantidade.remove(line.Id);
        change.desconto.remove(line.Id);
      }
    }
  }

  // ─── Reading the words ───────────────────────────────────────────────

  private static List<String> split(String text) {
    List<String> parts = new List<String>();
    for (String part : (text ?? '').split('[;\\n\\r]+')) {
      String clean = part.normalizeSpace();
      if (clean != '') {
        parts.add(clean);
      }
    }
    return parts;
  }

  private static List<Par> pares(String text) {
    List<Par> pairs = new List<Par>();
    for (String part : split(text)) {
      Par pair = new Par();
      pair.texto = part;
      Integer colon = part.lastIndexOf(':');
      if (colon > 0) {
        pair.palavras = part.substring(0, colon).trim();
        pair.valor = part.substring(colon + 1).trim();
      }
      pairs.add(pair);
    }
    return pairs;
  }

  /** A whole number of 1 or more; null otherwise. */
  private static Integer quantidadeDe(String raw) {
    if (raw == null || !Pattern.matches('\\d{1,6}', raw)) {
      return null;
    }
    Integer value = Integer.valueOf(raw);
    return value >= 1 ? value : null;
  }

  /** A percent from 0 to 100 («5», «5 %», «2,5»). */
  private static Decimal descontoDe(String raw) {
    if (raw == null) {
      throw new IllegalArgumentException('');
    }
    Decimal value;
    try {
      value = Decimal.valueOf(raw.replace('%', '').replace(',', '.').trim());
    } catch (Exception e) {
      throw new IllegalArgumentException(raw);
    }
    if (value < 0 || value > 100) {
      throw new IllegalArgumentException(raw);
    }
    return value;
  }

  /** The line whose product name and code hold every word; a question in errors when none or several do. */
  private static QuoteLineItem find(
    List<QuoteLineItem> lines,
    String words,
    String quoteNumber,
    List<String> errors
  ) {
    List<String> wanted = new List<String>();
    for (String word : LOBA_AC_Pesquisa.plain(words).split('[^a-z0-9]+')) {
      if (word != '') {
        wanted.add(word);
      }
    }
    List<QuoteLineItem> hits = new List<QuoteLineItem>();
    for (QuoteLineItem line : lines) {
      String text = LOBA_AC_Pesquisa.plain(
        line.Product2.Name + ' ' + (line.Product2.ProductCode ?? '')
      );
      Boolean all = !wanted.isEmpty();
      for (String word : wanted) {
        all = all && text.contains(word);
      }
      if (all) {
        hits.add(line);
      }
    }
    hits = narrow(hits, words);
    if (hits.size() == 1) {
      return hits[0];
    }
    errors.add(
      hits.isEmpty()
        ? String.format(
            System.Label.LOBA_PR_AlterarProposta_LinhaNenhuma,
            new List<String>{ quoteNumber, words.trim() }
          )
        : String.format(
            System.Label.LOBA_PR_AlterarProposta_LinhaVarias,
            new List<String>{
              words.trim(),
              String.valueOf(hits.size()),
              quoteNumber,
              names(hits)
            }
          )
    );
    return null;
  }

  /** The lines whose code, or else whose name, equals the words; all of them when none does. */
  private static List<QuoteLineItem> narrow(
    List<QuoteLineItem> hits,
    String words
  ) {
    String wanted = LOBA_AC_Pesquisa.plain(words);
    List<QuoteLineItem> byCode = new List<QuoteLineItem>();
    List<QuoteLineItem> byName = new List<QuoteLineItem>();
    for (QuoteLineItem line : hits) {
      if (LOBA_AC_Pesquisa.plain(line.Product2.ProductCode) == wanted) {
        byCode.add(line);
      }
      if (LOBA_AC_Pesquisa.plain(line.Product2.Name) == wanted) {
        byName.add(line);
      }
    }
    return !byCode.isEmpty() ? byCode : (!byName.isEmpty() ? byName : hits);
  }

  private static String names(List<QuoteLineItem> lines) {
    List<String> parts = new List<String>();
    for (Integer i = 0; i < lines.size(); i++) {
      parts.add((i + 1) + '. ' + lines[i].Product2.Name);
    }
    return String.join(parts, '; ');
  }
}
