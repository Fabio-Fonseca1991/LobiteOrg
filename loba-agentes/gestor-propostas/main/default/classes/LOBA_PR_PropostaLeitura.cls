/**
 * Finds the proposal (Quote) a rep means, read-only, in user mode: by the quote's Id, its number («00000017», «nº 17»),
 * the Id of its opportunity or account (also the record open on the rep's page), or the words of a deal or account name
 * (without case or accents, LOBA_AC_Pesquisa.plain, like the deal search; the rep's words in any order). A name that fits
 * several deals comes back as candidates for the rep to choose from.
 *
 * The current proposal of a deal is its synced quote when it has one, else the most recently created one; the answer
 * says which rule applied when the deal has several. Who sees what: the Id and number lookups and the page record
 * answer to sharing (user mode); the name search follows the team rule of LOBA_AC_Equipa as the deal lists do (a rep
 * searches his own proposals, a user with the team permission the ones he can see).
 *
 * Quotes are read with the standard fields plus the org's extra Quote fields (LOBA_AC_CamposExtra).
 */
public with sharing class LOBA_PR_PropostaLeitura {
  public static final String ERROR_BLANK = 'Indica a proposta: o número, a oportunidade ou o cliente.';
  public static final String ERROR_NOT_FOUND = 'Proposta não encontrada ou sem acesso: ';
  public static final String ERROR_NONE = 'Esta oportunidade ainda não tem proposta.';
  public static final String ERROR_SEVERAL = 'Há várias oportunidades com esse nome. Qual delas?';
  public static final String ERROR_OTHER_OWNER = 'As propostas desta oportunidade são de outro comercial, não tuas.';
  public static final String RULE_SYNCED = 'A proposta atual da oportunidade é a sincronizada.';
  public static final String RULE_LATEST = 'A oportunidade não tem proposta sincronizada: a atual é a criada mais recentemente.';

  /** The standard Quote.Status values that end a proposal's life (the client answered): no validity to flag. */
  private static final Set<String> ANSWERED = new Set<String>{
    'Accepted',
    'Denied'
  };
  private static final Integer MAX_ROWS = 2000;
  private static final Pattern NUMBER_TEXT = Pattern.compile(
    '^(?:n[ºo.]?\\s*)?(\\d{1,8})$'
  );
  /** What a query reads of every proposal; the org's extra fields follow. */
  private static final List<String> FIELDS = new List<String>{
    'Id',
    'QuoteNumber',
    'Name',
    'Status',
    'TotalPrice',
    'GrandTotal',
    'ExpirationDate',
    'CreatedDate',
    'OwnerId',
    'Owner.Name',
    'OpportunityId',
    'Opportunity.Name',
    'Opportunity.StageName',
    'Opportunity.IsClosed',
    'Opportunity.SyncedQuoteId',
    'Opportunity.AccountId',
    'Opportunity.Account.Name'
  };

  /** The proposal found, or why not. */
  public class Encontrada {
    /** The proposal; null when none, or when the candidates must be chosen first. */
    public Quote proposta;
    /** The other proposals of the same deal, newest first. */
    public List<Quote> outras = new List<Quote>();
    /** Why there is no proposal, in pt-PT. */
    public String erro;
    /** One deal per line when the words fit several. */
    public String candidatos = '';
    /** Which rule chose the current proposal, when the deal has several; blank when the rep named one. */
    public String regra = '';
    /** The one deal the words or the page named, when no proposal of it can be read; null otherwise. */
    public Id negocioId;
  }

  private LOBA_PR_PropostaLeitura() {
    // Static methods only.
  }

  /**
   * Finds a proposal.
   * @param term What the rep said: a quote Id or number, a deal or account Id, or words of a deal or account name; may
   * be blank when a page record is given
   * @param pageRecordId The record open on the rep's page (quote, deal or account), used when the words are blank or
   * find nothing; may be null
   * @return The proposal with its sisters, the candidates, or the reason in pt-PT
   */
  public static Encontrada find(String term, Id pageRecordId) {
    Encontrada found = new Encontrada();
    String text = (term ?? '').trim();
    Id target = LOBA_AC_Pesquisa.recordId(text);
    Id page = pageRecordId == null
      ? null
      : LOBA_AC_Pesquisa.recordId(String.valueOf(pageRecordId));
    if (text == '' && page == null) {
      found.erro = ERROR_BLANK;
      return found;
    }
    try {
      if (target != null || (text == '' && page != null)) {
        return byRecord(target ?? page);
      }
      Matcher digits = NUMBER_TEXT.matcher(LOBA_AC_Pesquisa.plain(text));
      found = digits.matches()
        ? byNumber(digits.group(1).leftPad(8, '0'), text)
        : byName(text);
      if (found.proposta == null && found.candidatos == '' && page != null) {
        found = byRecord(page);
      }
    } catch (QueryException e) {
      found.erro = 'Não foi possível ler as propostas: ' + e.getMessage();
    }
    return found;
  }

  /**
   * A deal's proposals, newest first.
   * @param opportunityId The deal
   * @return The proposals the user can read
   */
  public static List<Quote> ofDeal(Id opportunityId) {
    return selectQuotes(
      'OpportunityId = :opportunityId',
      new Map<String, Object>{ 'opportunityId' => opportunityId },
      true
    );
  }

  /**
   * The current proposal of a deal: the synced one, else the most recently created.
   * @param quotes The proposals of one deal
   * @return The current one; null without proposals
   */
  public static Quote current(List<Quote> quotes) {
    Quote latest;
    for (Quote proposal : quotes ?? new List<Quote>()) {
      if (proposal.Opportunity?.SyncedQuoteId == proposal.Id) {
        return proposal;
      }
      if (
        latest == null ||
        (proposal.CreatedDate != null &&
        (latest.CreatedDate == null ||
        proposal.CreatedDate > latest.CreatedDate))
      ) {
        latest = proposal;
      }
    }
    return latest;
  }

  /**
   * «validade terminou em dd/MM/yyyy» for a proposal whose validity has passed while the client has not answered: not
   * for a closed deal nor an accepted or denied proposal, whose validity no longer matters.
   * @param proposal A proposal read with ExpirationDate, Status and Opportunity.IsClosed
   * @param today The reference day
   * @return The note; null when there is nothing to flag
   */
  public static String expiredNote(Quote proposal, Date today) {
    if (
      proposal?.ExpirationDate == null ||
      proposal.ExpirationDate >= today ||
      ANSWERED.contains(proposal.Status) ||
      proposal.Opportunity?.IsClosed == true
    ) {
      return null;
    }
    return 'validade terminou em ' +
      LOBA_AC_OpportunityContextFormatter.formatDate(proposal.ExpirationDate);
  }

  /**
   * Proposals in user mode, newest first. The filter is a code constant and every value a bind, never user text.
   * @param filter A WHERE clause without the keyword, with binds (blank for none)
   * @param binds The bind values, by name
   * @param withExtras True to read the org's extra Quote fields too
   * @return The proposals (at most 2000)
   */
  public static List<Quote> selectQuotes(
    String filter,
    Map<String, Object> binds,
    Boolean withExtras
  ) {
    List<String> fields = withExtras
      ? LOBA_AC_CamposExtra.withExtras(FIELDS, extras())
      : FIELDS;
    Map<String, Object> allBinds = new Map<String, Object>(binds);
    allBinds.put('maxRows', MAX_ROWS);
    return (List<Quote>) Database.queryWithBinds(
      'SELECT ' +
        String.join(fields, ', ') +
        ' FROM Quote' +
        (String.isBlank(filter) ? '' : ' WHERE ' + filter) +
        ' ORDER BY CreatedDate DESC, QuoteNumber DESC LIMIT :maxRows',
      allBinds,
      AccessLevel.USER_MODE
    );
  }

  /** The usable extra Quote fields of this org. */
  public static List<LOBA_AC_CamposExtra.Extra> extras() {
    return LOBA_AC_CamposExtra.resolve(
      'Quote',
      LOBA_AC_Config.EXTRA_FIELDS_QUOTE
    );
  }

  // ─── Lookups ─────────────────────────────────────────────────────────

  private static Encontrada byRecord(Id record) {
    Schema.SObjectType type = record.getSObjectType();
    if (type == Quote.SObjectType) {
      List<Quote> rows = selectQuotes(
        'Id = :record',
        new Map<String, Object>{ 'record' => record },
        true
      );
      return rows.isEmpty()
        ? notFound(String.valueOf(record))
        : ofQuote(rows[0]);
    }
    String filter = type == Opportunity.SObjectType
      ? 'OpportunityId = :record'
      : 'Opportunity.AccountId = :record OR Opportunity.Account.ParentId = :record';
    Encontrada found = group(
      selectQuotes(filter, new Map<String, Object>{ 'record' => record }, true)
    );
    if (
      type == Opportunity.SObjectType &&
      found.proposta == null &&
      found.candidatos == ''
    ) {
      found.negocioId = record;
    }
    return found;
  }

  private static Encontrada byNumber(String quoteNumber, String said) {
    List<Quote> rows = selectQuotes(
      'QuoteNumber = :quoteNumber',
      new Map<String, Object>{ 'quoteNumber' => quoteNumber },
      true
    );
    // The newest when a number repeats (rows come newest first).
    return rows.isEmpty() ? notFound(said) : ofQuote(rows[0]);
  }

  /**
   * By the words of a deal, account or proposal name, among the proposals the team rule lets the user search. When no
   * proposal fits but a deal does, the deal has no proposal yet.
   */
  private static Encontrada byName(String text) {
    Id ownerId = LOBA_AC_Equipa.seesTheTeam() ? null : UserInfo.getUserId();
    List<Quote> rows = ownerId == null
      ? selectQuotes('', new Map<String, Object>(), true)
      : selectQuotes(
          'OwnerId = :ownerId',
          new Map<String, Object>{ 'ownerId' => ownerId },
          true
        );
    Encontrada found = group(matching(rows, text));
    if (found.proposta != null || found.candidatos != '') {
      return found;
    }
    LOBA_AC_Pesquisa.Matches deals = LOBA_AC_Pesquisa.opportunities(
        new List<String>{ text }
      )
      .get(text);
    if (deals != null && deals.ids.size() == 1) {
      // The deal exists: say whether it has no proposal at all or only other people's (the team rule hides those).
      found.erro = ofDeal(deals.ids[0]).isEmpty()
        ? ERROR_NONE
        : ERROR_OTHER_OWNER;
      found.negocioId = deals.ids[0];
      return found;
    }
    return notFound(text);
  }

  /**
   * The proposals whose deal, account or own name fits the words (accent-insensitive, the same match as the deal
   * search: the whole text or every significant word); a deal named exactly as said wins over partial matches.
   * @param rows Proposals read with the deal's and account's names
   * @param text What the rep said
   * @return The matching proposals, in the order given
   */
  public static List<Quote> matching(List<Quote> rows, String text) {
    String wanted = LOBA_AC_Pesquisa.plain(text);
    List<String> words = new List<String>();
    for (String word : wanted.split('[^a-z0-9]+')) {
      if (word.length() >= LOBA_AC_Pesquisa.MIN_WORD_LENGTH) {
        words.add(word);
      }
    }
    List<Quote> fits = new List<Quote>();
    List<Quote> exact = new List<Quote>();
    for (Quote row : rows) {
      String deal = LOBA_AC_Pesquisa.plain(row.Opportunity?.Name);
      String all =
        deal +
        ' ' +
        LOBA_AC_Pesquisa.plain(row.Opportunity?.Account?.Name) +
        ' ' +
        LOBA_AC_Pesquisa.plain(row.Name);
      if (wanted != '' && (all.contains(wanted) || containsAll(all, words))) {
        fits.add(row);
        if (deal == wanted) {
          exact.add(row);
        }
      }
    }
    return exact.isEmpty() ? fits : exact;
  }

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

  // ─── Result ──────────────────────────────────────────────────────────

  /** One deal: its current proposal; several: the candidates (the deals, newest proposal first). */
  @TestVisible
  private static Encontrada group(List<Quote> rows) {
    Encontrada found = new Encontrada();
    List<Id> dealIds = new List<Id>();
    Map<Id, List<Quote>> byDeal = new Map<Id, List<Quote>>();
    for (Quote row : rows) {
      if (!byDeal.containsKey(row.OpportunityId)) {
        byDeal.put(row.OpportunityId, new List<Quote>());
        dealIds.add(row.OpportunityId);
      }
      byDeal.get(row.OpportunityId).add(row);
    }
    if (dealIds.isEmpty()) {
      found.erro = ERROR_NONE;
      return found;
    }
    if (dealIds.size() == 1) {
      return ofDealQuotes(ofDeal(dealIds[0]));
    }
    List<String> labels = new List<String>();
    for (Id dealId : dealIds) {
      if (labels.size() == LOBA_AC_Pesquisa.MAX_CANDIDATES) {
        break;
      }
      labels.add(candidateLabel(byDeal.get(dealId)));
    }
    found.erro = ERROR_SEVERAL;
    found.candidatos = String.join(labels, '\n');
    return found;
  }

  /** "Deal (Account · 2 propostas)": the deal's name first, as the rep will pick it. */
  @TestVisible
  private static String candidateLabel(List<Quote> dealQuotes) {
    Quote first = dealQuotes[0];
    List<String> parts = new List<String>();
    if (first.Opportunity?.Account?.Name != null) {
      parts.add(first.Opportunity.Account.Name);
    }
    parts.add(
      dealQuotes.size() + (dealQuotes.size() == 1 ? ' proposta' : ' propostas')
    );
    return first.Opportunity?.Name + ' (' + String.join(parts, ' · ') + ')';
  }

  /** The proposal the rep named, with the deal's other ones. */
  private static Encontrada ofQuote(Quote named) {
    Encontrada found = new Encontrada();
    found.proposta = named;
    for (Quote other : ofDeal(named.OpportunityId)) {
      if (other.Id != named.Id) {
        found.outras.add(other);
      }
    }
    return found;
  }

  /**
   * The current proposal of a deal and the others.
   * @param quotes The deal's proposals, newest first
   * @return The proposal with the rule that chose it when the deal has several
   */
  @TestVisible
  private static Encontrada ofDealQuotes(List<Quote> quotes) {
    Encontrada found = new Encontrada();
    Quote chosen = current(quotes);
    if (chosen == null) {
      found.erro = ERROR_NONE;
      return found;
    }
    found.proposta = chosen;
    for (Quote other : quotes) {
      if (other.Id != chosen.Id) {
        found.outras.add(other);
      }
    }
    if (!found.outras.isEmpty()) {
      found.regra = chosen.Opportunity?.SyncedQuoteId == chosen.Id
        ? RULE_SYNCED
        : RULE_LATEST;
    }
    return found;
  }

  private static Encontrada notFound(String said) {
    Encontrada found = new Encontrada();
    found.erro = ERROR_NOT_FOUND + said + '.';
    return found;
  }
}
