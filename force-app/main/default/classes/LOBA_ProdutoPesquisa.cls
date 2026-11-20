/**
 * Finds catalogue products by code, family or the words of their name (moved from LOBA_AvaliarProdutos for the
 * Quotation Manager, Passo 7; same behaviour). Also tokenises a requirement's words for LOBA_CorresponderProdutos.
 */
public with sharing class LOBA_ProdutoPesquisa {
  /**
   * Products asked for, in the order asked, without repeats (up to MAX_SUGGESTIONS): by code, by family (its name
   * or label, e.g. "Lavagem") or by the words of their name in any order, singular or plural ("fornos combinados").
   * @param asked Codes, families or names, separated by ";" or new lines
   * @param catalogue Products
   * @param max How many at most
   * @return Products found
   */
  public static List<Product2> find(
    String asked,
    List<Product2> catalogue,
    Integer max
  ) {
    List<Product2> found = new List<Product2>();
    Set<Id> seen = new Set<Id>();
    for (String term : asked.split('[;\\n]')) {
      String wanted = LOBA_Pesquisa.plain(term);
      if (wanted == '') {
        continue;
      }
      List<String> words = singularWords(wanted);
      for (Product2 product : catalogue) {
        if (found.size() == max) {
          return found;
        }
        Boolean sameCode = LOBA_Pesquisa.plain(product.ProductCode) == wanted;
        Boolean sameFamily =
          LOBA_Pesquisa.plain(product.Family) == wanted ||
          LOBA_Pesquisa.plain(
            LOBA_PicklistLabels.labelOf(Product2.Family, product.Family)
          ) == wanted;
        Boolean inName = !words.isEmpty() && hasAll(product.Name, words);
        if ((sameCode || sameFamily || inName) && !seen.contains(product.Id)) {
          found.add(product);
          seen.add(product.Id);
          if (sameCode) {
            break;
          }
        }
      }
    }
    return found;
  }

  /**
   * The words that tell products apart, without a final plural "s": 3 letters or more, or with a digit ("6", "1/1");
   * "maquinas de lavar" → maquina, lavar; "forno combinado 6 gn" → forno, combinado, 6.
   */
  public static List<String> singularWords(String plainText) {
    List<String> words = new List<String>();
    for (String word : plainText.split(' ')) {
      if (word.length() >= 3 || word.containsAny('0123456789')) {
        words.add(singular(word));
      }
    }
    return words;
  }

  private static String singular(String word) {
    return word.length() > 3 && word.endsWith('s') ? word.removeEnd('s') : word;
  }

  public static Boolean hasAll(String name, List<String> words) {
    // tokens(), not singularWords(): a catalogue name has punctuation («… de túnel, 1 200 pratos/h») and «túnel,»
    // is not the word the rep says.
    Set<String> nameWords = new Set<String>(tokens(name));
    for (String word : words) {
      if (!nameWords.contains(word)) {
        return false;
      }
    }
    return true;
  }

  /**
   * The words of a text that tell products apart, split on anything but letters, digits and "/", singular, 3 letters
   * or more or with a digit: "Contrato de assistência, 24 h e 2 visitas" → contrato, assistencia, 24, 2, visita.
   * @param text Any text
   * @return Words
   */
  public static List<String> tokens(String text) {
    List<String> words = new List<String>();
    for (String word : LOBA_Pesquisa.plain(text).split('[^a-z0-9/]+')) {
      if (
        word.length() >= 3 ||
        (word.length() > 0 && word.containsAny('0123456789'))
      ) {
        words.add(singular(word));
      }
    }
    return words;
  }
}
