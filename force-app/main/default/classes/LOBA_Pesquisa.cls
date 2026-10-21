/**
 * Finds the deal or account a sales rep names in a conversation with the Agente Comercial ("a Grande Real",
 * "o Holiday Inn"), among the records the rep can see (user mode). Accepts an Id or part of a name, ignores
 * case and accents, finds the rep's own records also by their words in any order ("Vila Galé Ponte de Lima" finds
 * "Hotel Vila Galé Collection Ponte de Lima Vineyards"), and returns the candidates when the name is not unique so
 * the agent can ask which one.
 *
 * @example
 * LOBA_Pesquisa.Matches matches = LOBA_Pesquisa.opportunities(new List<String>{ 'Grande Real' }).get('Grande Real');
 */
public with sharing class LOBA_Pesquisa {
  /** Most candidates returned for an ambiguous name. */
  public static final Integer MAX_CANDIDATES = 5;
  /** Shorter words ("o", "do", "de") are left out of the match by words. */
  public static final Integer MIN_WORD_LENGTH = 3;

  private static final Integer MAX_ROWS = 500;
  private static final Set<String> ACCOUNT_RECORD_TYPES = new Set<String>{
    'LOBA_Estabelecimento',
    'LOBA_Entidade'
  };
  private static final Map<String, String> PLAIN_LETTERS = new Map<String, String>{
    'á' => 'a',
    'à' => 'a',
    'â' => 'a',
    'ã' => 'a',
    'ä' => 'a',
    'é' => 'e',
    'è' => 'e',
    'ê' => 'e',
    'í' => 'i',
    'ì' => 'i',
    'ó' => 'o',
    'ò' => 'o',
    'ô' => 'o',
    'õ' => 'o',
    'ö' => 'o',
    'ú' => 'u',
    'ù' => 'u',
    'ü' => 'u',
    'ç' => 'c'
  };

  /**
   * Records found for one term: one Id when it is unique, up to MAX_CANDIDATES otherwise, none when nothing
   * the rep can see matches.
   */
  public class Matches {
    /** Matching record Ids. */
    public List<Id> ids { get; set; }
    /** One readable line per Id, e.g. "Teste Comercial (Hotel Teste · Proposta · 45 000 €)". */
    public List<String> labels { get; set; }

    /**
     * Creates an empty result.
     */
    public Matches() {
      this.ids = new List<Id>();
      this.labels = new List<String>();
    }
  }

  private LOBA_Pesquisa() {
    // Static methods only.
  }

  /**
   * Finds open opportunities by Id, name or account name (an Id also finds a closed one).
   * @param terms What the rep typed, one per request
   * @return Matches by term (blank terms get an empty result)
   */
  public static Map<String, Matches> opportunities(List<String> terms) {
    Map<String, Matches> result = emptyResults(terms);
    List<Opportunity> rows = new List<Opportunity>();
    Set<Id> opportunityIds = validIds(terms, Opportunity.SObjectType);
    List<String> patterns = likePatterns(terms);
    try {
      rows.addAll(
        [
          SELECT Id, Name, StageName, Amount, Account.Name
          FROM Opportunity
          WHERE Id IN :opportunityIds
          WITH USER_MODE
        ]
      );
      rows.addAll(
        [
          SELECT Id, Name, StageName, Amount, Account.Name
          FROM Opportunity
          WHERE
            IsClosed = FALSE
            AND (Name LIKE :patterns
            OR Account.Name LIKE :patterns)
          WITH USER_MODE
          ORDER BY Name
          LIMIT :MAX_ROWS
        ]
      );
      // LIKE is accent-sensitive ("Gale" misses "Galé"): the rep's own open deals are always compared
      // without accents too.
      rows.addAll(
        [
          SELECT Id, Name, StageName, Amount, Account.Name
          FROM Opportunity
          WHERE IsClosed = FALSE AND OwnerId = :UserInfo.getUserId()
          WITH USER_MODE
          ORDER BY Name
          LIMIT :MAX_ROWS
        ]
      );
    } catch (QueryException e) {
      // The rep can't read opportunities: every term stays without matches.
      return result;
    }
    for (String term : result.keySet()) {
      fill(result.get(term), term, rows);
    }
    return result;
  }

  /**
   * Finds LOBA accounts (establishments and entities) by Id or name.
   * @param terms What the rep typed, one per request
   * @return Matches by term (blank terms get an empty result)
   */
  public static Map<String, Matches> accounts(List<String> terms) {
    Map<String, Matches> result = emptyResults(terms);
    List<Account> rows = new List<Account>();
    Set<Id> accountIds = validIds(terms, Account.SObjectType);
    List<String> patterns = likePatterns(terms);
    try {
      rows.addAll(
        [
          SELECT Id, Name, BillingCity, LOBA_Tipo_Estabelecimento__c
          FROM Account
          WHERE Id IN :accountIds
          WITH USER_MODE
        ]
      );
      rows.addAll(
        [
          SELECT Id, Name, BillingCity, LOBA_Tipo_Estabelecimento__c
          FROM Account
          WHERE
            RecordType.DeveloperName IN :ACCOUNT_RECORD_TYPES
            AND Name LIKE :patterns
          WITH USER_MODE
          ORDER BY Name
          LIMIT :MAX_ROWS
        ]
      );
      rows.addAll(
        [
          SELECT Id, Name, BillingCity, LOBA_Tipo_Estabelecimento__c
          FROM Account
          WHERE
            RecordType.DeveloperName IN :ACCOUNT_RECORD_TYPES
            AND OwnerId = :UserInfo.getUserId()
          WITH USER_MODE
          ORDER BY Name
          LIMIT :MAX_ROWS
        ]
      );
    } catch (QueryException e) {
      return result;
    }
    for (String term : result.keySet()) {
      fill(result.get(term), term, rows);
    }
    return result;
  }

  /**
   * A name without case, accents or repeated spaces, for comparisons.
   * @param text Any text
   * @return The plain text; empty for null
   */
  public static String plain(String text) {
    String lower = (text ?? '').toLowerCase().normalizeSpace();
    String result = '';
    for (String letter : lower.split('')) {
      result += PLAIN_LETTERS.get(letter) ?? letter;
    }
    return result;
  }

  // ─── Matching ────────────────────────────────────────────────────────

  private static void fill(Matches matches, String term, List<SObject> rows) {
    if (String.isBlank(term)) {
      return;
    }
    String wanted = plain(term);
    List<String> words = significantWords(wanted);
    Id termId = asId(term);
    List<SObject> found = new List<SObject>();
    Set<Id> seen = new Set<Id>();
    List<SObject> exact = new List<SObject>();
    for (SObject row : rows) {
      if (seen.contains(row.Id)) {
        continue;
      }
      String name = plain((String) row.get('Name'));
      String parentName = plain(accountName(row));
      if (
        row.Id == termId ||
        name.contains(wanted) ||
        (parentName != '' && parentName.contains(wanted)) ||
        containsAll(name + ' ' + parentName, words)
      ) {
        seen.add(row.Id);
        found.add(row);
        if (row.Id == termId || name == wanted) {
          exact.add(row);
        }
      }
    }
    // The Id or the exact name wins over partial matches; several records with exactly that name stay candidates.
    if (!exact.isEmpty()) {
      found = exact;
    }
    for (SObject row : found) {
      if (matches.ids.size() == MAX_CANDIDATES) {
        break;
      }
      matches.ids.add(row.Id);
      matches.labels.add(label(row));
    }
  }

  /** The words of a plain term that carry meaning: letters and digits, at least MIN_WORD_LENGTH long. */
  private static List<String> significantWords(String wanted) {
    List<String> words = new List<String>();
    for (String word : wanted.split('[^a-z0-9]+')) {
      if (word.length() >= MIN_WORD_LENGTH) {
        words.add(word);
      }
    }
    return words;
  }

  /** True when every word is in the text; false without words. */
  private static Boolean containsAll(String text, List<String> words) {
    if (words.isEmpty()) {
      return false;
    }
    for (String word : words) {
      if (!text.contains(word)) {
        return false;
      }
    }
    return true;
  }

  private static String label(SObject row) {
    if (row instanceof Opportunity) {
      Opportunity record = (Opportunity) row;
      List<String> parts = new List<String>{
        record.Account?.Name,
        record.StageName
      };
      if (record.Amount != null) {
        parts.add(LOBA_OpportunityContextFormatter.formatMoney(record.Amount));
      }
      return record.Name +
        ' (' +
        String.join(withoutBlanks(parts), ' · ') +
        ')';
    }
    Account record = (Account) row;
    List<String> parts = new List<String>{
      LOBA_PicklistLabels.labelOf(
        Account.LOBA_Tipo_Estabelecimento__c,
        record.LOBA_Tipo_Estabelecimento__c
      ),
      record.BillingCity
    };
    List<String> filled = withoutBlanks(parts);
    return filled.isEmpty()
      ? record.Name
      : record.Name + ' (' + String.join(filled, ' · ') + ')';
  }

  private static String accountName(SObject row) {
    return row instanceof Opportunity
      ? ((Opportunity) row).Account?.Name
      : null;
  }

  // ─── Input ───────────────────────────────────────────────────────────

  private static Map<String, Matches> emptyResults(List<String> terms) {
    Map<String, Matches> result = new Map<String, Matches>();
    for (String term : terms ?? new List<String>()) {
      result.put(term, new Matches());
    }
    return result;
  }

  private static Set<Id> validIds(List<String> terms, Schema.SObjectType type) {
    Set<Id> ids = new Set<Id>();
    for (String term : terms ?? new List<String>()) {
      Id candidate = asId(term);
      if (candidate != null && candidate.getSObjectType() == type) {
        ids.add(candidate);
      }
    }
    return ids;
  }

  private static Id asId(String term) {
    String trimmed = (term ?? '').trim();
    if (!Pattern.matches('[a-zA-Z0-9]{15}|[a-zA-Z0-9]{18}', trimmed)) {
      return null;
    }
    try {
      return Id.valueOf(trimmed);
    } catch (StringException e) {
      return null;
    }
  }

  /** "%term%" for each non-blank term, without the LIKE wildcards the rep may have typed. */
  private static List<String> likePatterns(List<String> terms) {
    List<String> patterns = new List<String>();
    for (String term : terms ?? new List<String>()) {
      String cleaned = (term ?? '')
        .replace('%', '')
        .replace('_', ' ')
        .normalizeSpace();
      if (cleaned != '') {
        patterns.add('%' + cleaned + '%');
      }
    }
    return patterns;
  }

  private static List<String> withoutBlanks(List<String> values) {
    List<String> result = new List<String>();
    for (String value : values) {
      if (String.isNotBlank(value)) {
        result.add(value);
      }
    }
    return result;
  }
}
