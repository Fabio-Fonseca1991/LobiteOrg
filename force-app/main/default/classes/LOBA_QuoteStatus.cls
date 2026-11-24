/**
 * The one owner of the Quote status vocabulary: the API values the lifecycle runs on, the groupings more than one
 * class needs, and the word the rep reads for each status.
 *
 * Draft → In Review → Approved → Presented → Accepted / Denied. The API values are Salesforce's and never change;
 * the words are the client's: rotulo reads them from LOBA_Config (one key per status, Estado_Proposta_<status>), with
 * Lobite's pt-PT words as the default. Anything a rep reads that names a status goes through rotulo, so a client that
 * calls them something else changes records, not code.
 *
 * @example
 * String word = LOBA_QuoteStatus.rotulo(LOBA_QuoteStatus.APPROVED); // "Aprovada"
 * Boolean answered = LOBA_QuoteStatus.answered().contains(quote.Status);
 */
public with sharing class LOBA_QuoteStatus {
  /** The rep's quote, being made or validated. */
  public static final String DRAFT = 'Draft';
  /** With the manager for approval. */
  public static final String IN_REVIEW = 'In Review';
  /** Validated and, when needed, approved: ready to present. */
  public static final String APPROVED = 'Approved';
  /** Delivered to the client. */
  public static final String PRESENTED = 'Presented';
  /** The client said yes. */
  public static final String ACCEPTED = 'Accepted';
  /** The client said no. */
  public static final String DENIED = 'Denied';

  private static final String KEY_PREFIX = 'Estado_Proposta_';
  /** The statuses in the quote's path, in its order. */
  private static final List<String> PATH = new List<String>{
    DRAFT,
    IN_REVIEW,
    APPROVED,
    PRESENTED,
    ACCEPTED,
    DENIED
  };
  /** Lobite's words, for the rep. */
  private static final Map<String, String> DEFAULT_WORDS = new Map<String, String>{
    DRAFT => 'Rascunho',
    IN_REVIEW => 'Em aprovação',
    APPROVED => 'Aprovada',
    PRESENTED => 'Apresentada',
    ACCEPTED => 'Aceite',
    DENIED => 'Recusada'
  };

  private LOBA_QuoteStatus() {
    // Static methods only.
  }

  /**
   * The word the rep reads for a status.
   * @param status The Quote.Status API value
   * @return The configured word (Estado_Proposta_<status>), Lobite's word by default, the status itself when it is
   * not one of the six
   */
  public static String rotulo(String status) {
    String fallback = DEFAULT_WORDS.get(status);
    return fallback == null
      ? status
      : LOBA_Config.textOf(keyOf(status), fallback);
  }

  /**
   * The LOBA_Config key of a status' word.
   * @param status One of the six API values
   * @return E.g. Estado_Proposta_In_Review
   */
  public static String keyOf(String status) {
    return KEY_PREFIX + status.replace(' ', '_');
  }

  /**
   * Every status of the quote's path, in its order.
   * @return Draft, In Review, Approved, Presented, Accepted, Denied
   */
  public static List<String> path() {
    return new List<String>(PATH);
  }

  /**
   * The client has answered: the quote is closed commercially.
   * @return Accepted, Denied
   */
  public static Set<String> answered() {
    return new Set<String>{ ACCEPTED, DENIED };
  }

  /**
   * The quote's content and payment plan are fixed: answered by the client, or waiting for the manager's decision.
   * @return Accepted, Denied, In Review
   */
  public static Set<String> fixed() {
    return new Set<String>{ ACCEPTED, DENIED, IN_REVIEW };
  }

  /**
   * The client has not received the quote yet, whatever the review says: still being made, with the manager, or
   * cleared and waiting to be presented. What the rep can still say about "the proposal I haven't sent".
   * @return Draft, In Review, Approved
   */
  public static Set<String> notYetPresented() {
    return new Set<String>{ DRAFT, IN_REVIEW, APPROVED };
  }

  /**
   * The rep's validation and the manager's approval are behind the quote: it is cleared for the client or already
   * with him. A quote like this is final as it stands, so a fresh calculation of the deal is a new version.
   * @return Approved, Presented, Accepted, Denied
   */
  public static Set<String> approvedOrLater() {
    return new Set<String>{ APPROVED, PRESENTED, ACCEPTED, DENIED };
  }
}
