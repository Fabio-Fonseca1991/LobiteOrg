/**
 * Finds the deal or account a sales rep names in a conversation with the Agente Comercial ("a Acme",
 * "o Holiday Inn"), among the records the rep can see (user mode). Accepts an Id (alone or after its object name,
 * as the agent copies the record open on the rep's page: «Opportunity 006…») or part of a name, ignores
 * case and accents, finds the rep's own records also by their words in any order ("Acme Sales Cloud" finds
 * "Acme · Implementação Sales Cloud"), and returns the candidates when the name is not unique so
 * the agent can ask which one. opportunitiesOrPage() also turns the quote or account open on the page into its deals.
 * A deal's label shows its value: the field the org names in LOBA_Config_Org__mdt Campo_Valor (LOBA_AC_CampoValor).
 *
 * @example
 * LOBA_AC_Pesquisa.Matches matches = LOBA_AC_Pesquisa.opportunities(new List<String>{ 'Acme' }).get('Acme');
 */
public with sharing class LOBA_AC_Pesquisa {
  /** Most candidates returned for an ambiguous name. */
  public static final Integer MAX_CANDIDATES = 5;
  /** Shorter words ("o", "do", "de") are left out of the match by words. */
  public static final Integer MIN_WORD_LENGTH = 3;

  private static final Integer MAX_ROWS = 500;
  /** What a deal's label reads; the value fields are added by LOBA_AC_CampoValor. */
  private static final List<String> DEAL_FIELDS = new List<String>{
    'Id',
    'Name',
    'StageName',
    'Account.Name'
  };
  private static final List<String> PAGE_DEAL_FIELDS = new List<String>{
    'Id',
    'Name',
    'StageName',
    'AccountId',
    'Account.Name',
    'Account.ParentId'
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

  private LOBA_AC_Pesquisa() {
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
    Map<String, Object> binds = new Map<String, Object>{
      'opportunityIds' => opportunityIds,
      'maxRows' => MAX_ROWS
    };
    String named = nameFilter(likePatterns(terms), binds);
    try {
      if (!opportunityIds.isEmpty()) {
        rows.addAll(selectDeals(DEAL_FIELDS, 'Id IN :opportunityIds', binds));
      }
      if (named != null) {
        rows.addAll(
          selectDeals(
            DEAL_FIELDS,
            'IsClosed = FALSE AND (' + named + ') ORDER BY Name LIMIT :maxRows',
            binds
          )
        );
      }
      // LIKE is accent-sensitive ("Gale" misses "Galé"): every open deal the user can see is compared without
      // accents too, not only his own (a manager who owns none typed «pasteis de belem», 2026-11-02).
      rows.addAll(
        selectDeals(
          DEAL_FIELDS,
          'IsClosed = FALSE ORDER BY Name LIMIT :maxRows',
          binds
        )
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
   * Finds deals like opportunities(), and from the record open on the rep's page: a quote's Id finds its deal (also a
   * closed one), an account's Id its open deals (a parent account also through its child accounts), by close date, as
   * candidates when there are several. Only for the deal tools: opportunities() keeps an account's Id an account.
   * @param terms What the agent passed, one per request
   * @return Matches by term (an account without open deals gets an empty result)
   */
  public static Map<String, Matches> opportunitiesOrPage(List<String> terms) {
    Map<String, Id> pageIds = new Map<String, Id>();
    List<String> searched = new List<String>();
    for (String term : terms ?? new List<String>()) {
      Id record = recordId(term);
      Schema.SObjectType type = record?.getSobjectType();
      if (type == Quote.SObjectType || type == Account.SObjectType) {
        pageIds.put(term, record);
      } else {
        searched.add(term);
      }
    }
    Map<String, Matches> result = searched.isEmpty()
      ? new Map<String, Matches>()
      : opportunities(searched);
    if (pageIds.isEmpty()) {
      return result;
    }
    Map<Id, List<Opportunity>> dealsByPage = pageDeals(
      new Set<Id>(pageIds.values())
    );
    for (String term : pageIds.keySet()) {
      Matches matches = new Matches();
      List<Opportunity> deals = dealsByPage.get(pageIds.get(term));
      for (Opportunity deal : deals ?? new List<Opportunity>()) {
        if (matches.ids.size() == MAX_CANDIDATES) {
          break;
        }
        matches.ids.add(deal.Id);
        matches.labels.add(label(deal));
      }
      result.put(term, matches);
    }
    return result;
  }

  /**
   * The Id of a deal, account or quote in the text, alone or after its object name («Quote 0Q0…»).
   * @param term What the agent passed
   * @return The first such Id; null for a name or blank
   */
  public static Id recordId(String term) {
    for (String word : (term ?? '').split('[^a-zA-Z0-9]+')) {
      if (!Pattern.matches('[a-zA-Z0-9]{15}|[a-zA-Z0-9]{18}', word)) {
        continue;
      }
      try {
        Id candidate = Id.valueOf(word);
        Schema.SObjectType type = candidate.getSobjectType();
        if (
          type == Opportunity.SObjectType ||
          type == Account.SObjectType ||
          type == Quote.SObjectType
        ) {
          return candidate;
        }
      } catch (Exception e) {
        // A 15 or 18 letter word that isn't an Id: part of a name.
        continue;
      }
    }
    return null;
  }

  /**
   * Finds accounts by Id or name.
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
          SELECT Id, Name, BillingCity, Industry
          FROM Account
          WHERE Id IN :accountIds
          WITH USER_MODE
        ]
      );
      rows.addAll(
        [
          SELECT Id, Name, BillingCity, Industry
          FROM Account
          WHERE Name LIKE :patterns
          WITH USER_MODE
          ORDER BY Name
          LIMIT :MAX_ROWS
        ]
      );
      rows.addAll(
        [
          SELECT Id, Name, BillingCity, Industry
          FROM Account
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
    Id termId = recordId(term);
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
      Decimal value = LOBA_AC_Config.value(record);
      if (value != null) {
        parts.add(LOBA_AC_OpportunityContextFormatter.formatMoney(value));
      }
      return record.Name +
        ' (' +
        String.join(withoutBlanks(parts), ' · ') +
        ')';
    }
    Account record = (Account) row;
    List<String> parts = new List<String>{
      LOBA_AC_PicklistLabels.labelOf(Account.Industry, record.Industry),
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
      Id candidate = recordId(term);
      if (candidate != null && candidate.getSObjectType() == type) {
        ids.add(candidate);
      }
    }
    return ids;
  }

  /** The deals of each quote or account open on a page: a quote's deal, an account's open deals by close date. */
  private static Map<Id, List<Opportunity>> pageDeals(Set<Id> recordIds) {
    Set<Id> accountIds = new Set<Id>();
    for (Id record : recordIds) {
      if (record.getSobjectType() == Account.SObjectType) {
        accountIds.add(record);
      }
    }
    Map<Id, List<Id>> quotesByDeal = new Map<Id, List<Id>>();
    Map<Id, List<Opportunity>> byPage = new Map<Id, List<Opportunity>>();
    try {
      for (Quote proposal : [
        SELECT Id, OpportunityId
        FROM Quote
        WHERE Id IN :recordIds
        WITH USER_MODE
      ]) {
        if (!quotesByDeal.containsKey(proposal.OpportunityId)) {
          quotesByDeal.put(proposal.OpportunityId, new List<Id>());
        }
        quotesByDeal.get(proposal.OpportunityId).add(proposal.Id);
      }
      Map<String, Object> binds = new Map<String, Object>{
        'quoteDealIds' => quotesByDeal.keySet(),
        'accountIds' => accountIds,
        'maxRows' => MAX_ROWS
      };
      for (
        Opportunity deal : selectDeals(
          PAGE_DEAL_FIELDS,
          'Id IN :quoteDealIds OR (IsClosed = FALSE AND (AccountId IN :accountIds' +
          ' OR Account.ParentId IN :accountIds)) ORDER BY CloseDate, Name LIMIT :maxRows',
          binds
        )
      ) {
        List<Id> pages = new List<Id>(
          quotesByDeal.get(deal.Id) ?? new List<Id>()
        );
        if (accountIds.contains(deal.AccountId)) {
          pages.add(deal.AccountId);
        }
        if (accountIds.contains(deal.Account?.ParentId)) {
          pages.add(deal.Account.ParentId);
        }
        for (Id page : pages) {
          if (!byPage.containsKey(page)) {
            byPage.put(page, new List<Opportunity>());
          }
          byPage.get(page).add(deal);
        }
      }
    } catch (QueryException e) {
      // The rep can't read quotes or opportunities: the page gives no deal.
      return new Map<Id, List<Opportunity>>();
    }
    return byPage;
  }

  /**
   * Deals in user mode, with the given fields and the deal's value. The value field is the org's own
   * (LOBA_Config_Org__mdt Campo_Valor, checked against the schema by LOBA_AC_CampoValor), so the query is dynamic: its
   * fields and filter are code constants and every value is a bind, never part of the text.
   */
  private static List<Opportunity> selectDeals(
    List<String> fields,
    String filter,
    Map<String, Object> binds
  ) {
    return Database.queryWithBinds(
      'SELECT ' +
        String.join(LOBA_AC_CampoValor.selectFields(fields), ', ') +
        ' FROM Opportunity WHERE ' +
        filter,
      binds,
      AccessLevel.USER_MODE
    );
  }

  /**
   * "Name LIKE :pattern0 OR Account.Name LIKE :pattern0 OR …": each pattern becomes a bind of its own, added to the
   * binds; null without patterns.
   */
  private static String nameFilter(
    List<String> patterns,
    Map<String, Object> binds
  ) {
    List<String> filters = new List<String>();
    for (Integer i = 0; i < patterns.size(); i++) {
      String bind = 'pattern' + i;
      binds.put(bind, patterns[i]);
      filters.add('Name LIKE :' + bind + ' OR Account.Name LIKE :' + bind);
    }
    return filters.isEmpty() ? null : String.join(filters, ' OR ');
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
