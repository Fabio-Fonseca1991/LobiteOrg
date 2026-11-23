/**
 * The refusal reasons of a denied quote and the rep's words that say each one (Quotation Manager, Passo 7). The reasons
 * are LOBA_Motivo_Perda values, never guessed: words that name none, or several, are asked back by the caller.
 * Lobite's words are the default; a client changes the list (Motivos_Recusa) and the words of each reason
 * (Palavras_Motivo_<reason>) in LOBA_Config.
 */
public with sharing class LOBA_MotivosRecusa {
  /**
   * Lobite's rows, reason → what says it: phrases (with a space) and whole words; a word ending in * takes any
   * ending. Phrases are read first and take their words away from the others («prazo de pagamento» is price, not
   * delivery). LOBA_Config.REFUSAL_REASONS and Palavras_Motivo_<reason> replace the list and the words of each reason.
   */
  private static final List<List<String>> DEFAULT_REASON_WORDS = new List<List<String>>{
    new List<String>{
      'Sem orcamento',
      'sem orcamento',
      'sem verba',
      'sem dinheiro',
      'nao tem orcamento',
      'nao ha orcamento',
      'falta de orcamento'
    },
    new List<String>{
      'Projeto adiado',
      'adia',
      'adiou',
      'adiaram',
      'adiad*',
      'adiar*',
      'adiamento*',
      'mais tarde',
      'proximo ano',
      'para o ano',
      'ano que vem',
      'suspen*'
    },
    new List<String>{
      'Concorrencia',
      'concorr*',
      'outro fornecedor',
      'outra empresa',
      'outra proposta',
      'outra marca'
    },
    new List<String>{
      'Prazo de entrega',
      'prazo',
      'prazos',
      'entrega*',
      'demora*',
      'a tempo'
    },
    new List<String>{
      'Eficiencia energetica',
      'consum*',
      'consom*',
      'energ*',
      'eficien*',
      'eletricidade'
    },
    new List<String>{
      'Preco',
      'caro',
      'cara',
      'caros',
      'caras',
      'preco*',
      'barat*',
      'desconto*',
      'custo*',
      'valor',
      'valores',
      'prazo de pagamento',
      'prazos de pagamento',
      'condicoes de pagamento',
      'forma de pagamento'
    }
  };

  /**
   * The recorded reasons the rep's words name: one is the reason; none or several are asked back, never guessed.
   * @param words The reason as he said it
   * @return LOBA_Motivo_Perda API values, in the order they are tried
   */
  public static List<String> read(String words) {
    String said =
      ' ' +
      LOBA_Pesquisa.plain(words).replaceAll('[^a-z0-9]+', ' ').trim() +
      ' ';
    List<String> found = new List<String>();
    if (said.trim().length() == 0) {
      return found;
    }
    List<List<String>> rows = table();
    for (List<String> row : rows) {
      if (said.trim() == normalised(row[0])) {
        return new List<String>{ row[0] };
      }
    }
    Set<String> named = new Set<String>();
    for (List<String> row : rows) {
      for (Integer i = 1; i < row.size(); i++) {
        String phrase = ' ' + row[i] + ' ';
        if (row[i].contains(' ') && said.contains(phrase)) {
          named.add(row[0]);
          said = said.replace(phrase, ' | ');
        }
      }
    }
    List<String> saidWords = said.split(' ');
    for (List<String> row : rows) {
      for (Integer i = 1; i < row.size(); i++) {
        if (!row[i].contains(' ') && says(saidWords, row[i])) {
          named.add(row[0]);
        }
      }
    }
    for (List<String> row : rows) {
      if (named.contains(row[0])) {
        found.add(row[0]);
      }
    }
    return found;
  }

  /**
   * The LOBA_Config key of a reason's words.
   * @param reason A LOBA_Motivo_Perda value
   * @return E.g. Palavras_Motivo_Prazo_de_entrega
   */
  public static String wordsKey(String reason) {
    return LOBA_Config.REASON_WORDS_PREFIX +
      reason.replaceAll('[^A-Za-z0-9]+', '_');
  }

  /** Each reason followed by the words that say it: the configured ones, else Lobite's. */
  private static List<List<String>> table() {
    Map<String, List<String>> defaults = new Map<String, List<String>>();
    List<String> defaultReasons = new List<String>();
    for (List<String> row : DEFAULT_REASON_WORDS) {
      List<String> words = new List<String>(row);
      defaults.put(words.remove(0), words);
      defaultReasons.add(row[0]);
    }
    List<List<String>> rows = new List<List<String>>();
    for (
      String reason : LOBA_Config.listOf(
        LOBA_Config.REFUSAL_REASONS,
        defaultReasons
      )
    ) {
      List<String> row = new List<String>{ reason };
      Set<String> seen = new Set<String>();
      for (
        String word : LOBA_Config.wordsOf(
          wordsKey(reason),
          defaults.get(reason) ?? new List<String>()
        )
      ) {
        String normal = normalised(word);
        if (String.isNotBlank(normal) && seen.add(normal)) {
          row.add(normal);
        }
      }
      rows.add(row);
    }
    return rows;
  }

  /**
   * A word as the rep's text is read: lower case, without accents, punctuation as spaces, a trailing * kept.
   * @return The word, or "" when nothing is left of it
   */
  private static String normalised(String word) {
    String plain = LOBA_Pesquisa.plain(word);
    String body = plain.replaceAll('[^a-z0-9]+', ' ').trim();
    return body == '' ? '' : body + (plain.trim().endsWith('*') ? '*' : '');
  }

  private static Boolean says(List<String> saidWords, String word) {
    Boolean anyEnding = word.endsWith('*');
    String stem = word.removeEnd('*');
    for (String said : saidWords) {
      if (anyEnding ? said.startsWith(stem) : said == stem) {
        return true;
      }
    }
    return false;
  }

  /**
   * The reasons the action reads.
   * @return LOBA_Motivo_Perda values, configured or Lobite's, in the order they are tried
   */
  public static List<String> codes() {
    List<String> codes = new List<String>();
    for (List<String> row : table()) {
      codes.add(row[0]);
    }
    return codes;
  }
}
