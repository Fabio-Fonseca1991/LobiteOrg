/**
 * The rep's discount for a new client's first purchase, in his words (Quotation Manager, Passo 7): «8», «8 %»,
 * «oito», «oito por cento». Only whole numbers from 0 to the rules' maximum (LOBA_Regra_Proposta__mdt, 10) are
 * taken; the model never proposes one, and anything else is refused so the rep says it again. Blank means 0.
 */
public with sharing class LOBA_PercentagemComercial {
  private static final String ERROR = 'Indica uma percentagem inteira de 0 a {0}.';
  private static final Pattern WHOLE_NUMBER = Pattern.compile('^\\d{1,2}$');
  private static final Map<String, String> DEFAULT_NUMBER_WORDS = new Map<String, String>{
    'zero' => '0',
    'um' => '1',
    'uma' => '1',
    'dois' => '2',
    'duas' => '2',
    'tres' => '3',
    'quatro' => '4',
    'cinco' => '5',
    'seis' => '6',
    'sete' => '7',
    'oito' => '8',
    'nove' => '9',
    'dez' => '10'
  };

  /** A percentage that isn't a whole number from 0 to the maximum. */
  public class InvalidaException extends Exception {
  }

  /**
   * What the rep is told when the percentage can't be taken.
   * @return «Indica uma percentagem inteira de 0 a 10.» with the rules' maximum
   */
  public static String error() {
    return String.format(ERROR, new List<Object>{ max() });
  }

  /**
   * Reads the rep's percentage.
   * @param words What he said
   * @return 0 to the rules' maximum
   * @throws InvalidaException Anything else
   */
  public static Integer parse(String words) {
    if (String.isBlank(words)) {
      return 0;
    }
    String said = LOBA_Pesquisa.plain(words)
      .replace(percentWord(), '')
      .replace('%', '')
      .trim();
    Integer percent = numberOf(said);
    if (percent == null && WHOLE_NUMBER.matcher(said).matches()) {
      percent = Integer.valueOf(said);
    }
    if (percent != null && percent <= max()) {
      return percent;
    }
    throw new InvalidaException(error());
  }

  /** The word that follows the number: the configured one, or Lobite's when nothing is left of it once normalised. */
  private static String percentWord() {
    String word = LOBA_Pesquisa.plain(
        LOBA_Config.textOf(LOBA_Config.PERCENT_WORD, 'por cento')
      )
      .replaceAll('[^a-z0-9 ]', '')
      .trim();
    return word == '' ? 'por cento' : word;
  }

  /** The number a word says, or null: the configured words, else Lobite's. */
  private static Integer numberOf(String said) {
    Map<String, String> words = LOBA_Config.mapOf(
      LOBA_Config.NUMBER_WORDS,
      DEFAULT_NUMBER_WORDS
    );
    for (String word : words.keySet()) {
      if (LOBA_Pesquisa.plain(word) == said && words.get(word).isNumeric()) {
        return Integer.valueOf(words.get(word));
      }
    }
    return null;
  }

  private static Integer max() {
    return LOBA_RegrasProposta.get().descontoNovoClienteMax.intValue();
  }
}
