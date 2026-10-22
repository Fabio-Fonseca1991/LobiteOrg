/**
 * The rep's discount for a new client's first purchase, in his words (Quotation Manager, Passo 7): «8», «8 %»,
 * «oito», «oito por cento». Only whole numbers from 0 to 10 are taken; the model never proposes one, and anything
 * else is refused so the rep says it again. Blank means 0.
 */
public with sharing class LOBA_PercentagemComercial {
  public static final String ERROR = 'Indica uma percentagem inteira de 0 a 10.';
  private static final Integer MAX = 10;
  private static final Pattern WHOLE_NUMBER = Pattern.compile('^\\d{1,2}$');
  private static final Map<String, Integer> NUMBER_WORDS = new Map<String, Integer>{
    'zero' => 0,
    'um' => 1,
    'uma' => 1,
    'dois' => 2,
    'duas' => 2,
    'tres' => 3,
    'quatro' => 4,
    'cinco' => 5,
    'seis' => 6,
    'sete' => 7,
    'oito' => 8,
    'nove' => 9,
    'dez' => 10
  };

  /** A percentage that isn't a whole number from 0 to 10. */
  public class InvalidaException extends Exception {
  }

  /**
   * Reads the rep's percentage.
   * @param words What he said
   * @return 0 to 10
   * @throws InvalidaException Anything else
   */
  public static Integer parse(String words) {
    if (String.isBlank(words)) {
      return 0;
    }
    String said = LOBA_Pesquisa.plain(words)
      .replace('por cento', '')
      .replace('%', '')
      .trim();
    if (NUMBER_WORDS.containsKey(said)) {
      return NUMBER_WORDS.get(said);
    }
    if (WHOLE_NUMBER.matcher(said).matches() && Integer.valueOf(said) <= MAX) {
      return Integer.valueOf(said);
    }
    throw new InvalidaException(ERROR);
  }
}
