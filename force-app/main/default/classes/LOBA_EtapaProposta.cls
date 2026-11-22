/**
 * The one owner of the proposal step vocabulary. The Quotation Manager tracks a proposal through eight steps; each has
 * a neutral code the agent compares (1 … 7, 8A accepted, 8R refused) and a text the rep reads.
 *
 * The code comes from facts only (the synced quote's status, the lines, the validated needs), never from a text: a
 * client that words the steps differently changes records, not the agent's gates. The text is read from LOBA_Config
 * (one key per step, Passo_Proposta_<code>) with Lobite's pt-PT text as the default, so the opportunity formula field
 * LOBA_Etapa_Proposta__c, which writes the same texts, keeps agreeing with it in an org without configuration.
 *
 * @example
 * String code = LOBA_EtapaProposta.codeOf(true, LOBA_QuoteStatus.PRESENTED, true, true); // "7"
 * String text = LOBA_EtapaProposta.label(code); // "7 · Apresentada"
 */
public with sharing class LOBA_EtapaProposta {
  /** No lines and the needs are not validated yet. */
  public static final String NEEDS_TO_VALIDATE = '1';
  /** The rep validated the client's needs. */
  public static final String NEEDS_VALIDATED = '2';
  /** The deal has product lines. */
  public static final String PRODUCTS_ADDED = '3';
  /** The deal has a synced quote that is still the rep's (Draft). */
  public static final String QUOTE_CREATED = '4';
  /** The quote is with the manager. */
  public static final String IN_APPROVAL = '5';
  /** The quote is validated and, when needed, approved. */
  public static final String APPROVED = '6';
  /** The quote is with the client. */
  public static final String PRESENTED = '7';
  /** The client said yes. */
  public static final String ACCEPTED = '8A';
  /** The client said no. */
  public static final String REFUSED = '8R';

  private static final String KEY_PREFIX = 'Passo_Proposta_';
  /** The steps in their order. */
  private static final List<String> ORDER = new List<String>{
    NEEDS_TO_VALIDATE,
    NEEDS_VALIDATED,
    PRODUCTS_ADDED,
    QUOTE_CREATED,
    IN_APPROVAL,
    APPROVED,
    PRESENTED,
    ACCEPTED,
    REFUSED
  };
  /** The step each status of a synced quote puts the deal in; any other status is QUOTE_CREATED. */
  private static final Map<String, String> BY_STATUS = new Map<String, String>{
    LOBA_QuoteStatus.IN_REVIEW => IN_APPROVAL,
    LOBA_QuoteStatus.APPROVED => APPROVED,
    LOBA_QuoteStatus.PRESENTED => PRESENTED,
    LOBA_QuoteStatus.ACCEPTED => ACCEPTED,
    LOBA_QuoteStatus.DENIED => REFUSED
  };
  /** Lobite's texts, for the rep. */
  private static final Map<String, String> DEFAULT_LABELS = new Map<String, String>{
    NEEDS_TO_VALIDATE => '1 · Necessidades por validar',
    NEEDS_VALIDATED => '2 · Necessidades validadas',
    PRODUCTS_ADDED => '3 · Produtos adicionados',
    QUOTE_CREATED => '4 · Proposta criada',
    IN_APPROVAL => '5 · Em aprovação',
    APPROVED => '6 · Aprovada',
    PRESENTED => '7 · Apresentada',
    ACCEPTED => '8 · Aceite',
    REFUSED => '8 · Recusada'
  };

  private LOBA_EtapaProposta() {
    // Static methods only.
  }

  /**
   * Every step's code, in the proposal's order.
   * @return 1 to 7, then 8A and 8R
   */
  public static List<String> codes() {
    return new List<String>(ORDER);
  }

  /**
   * The step a deal is in, from the facts (the same rules as the formula LOBA_Etapa_Proposta__c).
   * @param hasSyncedQuote Whether the deal has a synced quote
   * @param quoteStatus The synced quote's Status API value (null when there is none or it can't be read)
   * @param hasLines Whether the deal has product lines
   * @param needsValidated Whether the rep validated the client's needs
   * @return The step's code
   */
  public static String codeOf(
    Boolean hasSyncedQuote,
    String quoteStatus,
    Boolean hasLines,
    Boolean needsValidated
  ) {
    if (hasSyncedQuote == true) {
      return codeOfQuoteStatus(quoteStatus);
    }
    if (hasLines == true) {
      return PRODUCTS_ADDED;
    }
    return needsValidated == true ? NEEDS_VALIDATED : NEEDS_TO_VALIDATE;
  }

  /**
   * The step a quote's status puts its deal in.
   * @param quoteStatus A Quote.Status API value
   * @return 5 to 8R for In Review to Denied; 4 for Draft or anything else
   */
  public static String codeOfQuoteStatus(String quoteStatus) {
    String code = BY_STATUS.get(quoteStatus);
    return code == null ? QUOTE_CREATED : code;
  }

  /**
   * The text the rep reads for a step.
   * @param code A step's code
   * @return The configured text (Passo_Proposta_<code>), Lobite's by default, the code itself when it is not one of
   * the nine
   */
  public static String label(String code) {
    String fallback = DEFAULT_LABELS.get(code);
    return fallback == null ? code : LOBA_Config.textOf(keyOf(code), fallback);
  }

  /**
   * The LOBA_Config key of a step's text.
   * @param code One of the nine codes
   * @return E.g. Passo_Proposta_8A
   */
  public static String keyOf(String code) {
    return KEY_PREFIX + code;
  }
}
