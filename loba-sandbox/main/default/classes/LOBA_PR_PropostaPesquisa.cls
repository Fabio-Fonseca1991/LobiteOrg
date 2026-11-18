/**
 * Finds the quote the rep means (Quotation Manager, Passo 7): its Id, its number («00000140», «nº 140») or the deal's
 * name, which gives the deal's current version (synced first, else the latest not replaced). User mode: only quotes
 * the rep may see.
 * Clone of LOBA_PropostaPesquisa (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_PropostaPesquisa {
  public static final String ERROR_BLANK = 'Indica a proposta: o número ou a oportunidade.';
  public static final String ERROR_NOT_FOUND = 'Proposta não encontrada ou sem acesso: ';
  public static final String ERROR_NONE = 'Esta oportunidade ainda não tem proposta.';
  private static final Pattern NUMBER_TEXT = Pattern.compile(
    '^(?:n[ºo.]?\\s*)?(\\d{1,8})$'
  );

  /** The quote found, or why not. */
  public class Encontrada {
    public Quote proposta;
    public String erro;
    /** One deal per line when the name fits several. */
    public String candidatos;
  }

  /**
   * Finds a quote.
   * @param term Id, number or the deal's name
   * @return The quote, or the reason in pt-PT
   */
  public static Encontrada find(String term) {
    return findAll(new List<String>{ term })[0];
  }

  /**
   * Finds many quotes in a few queries (one per kind of term, plus the deal-name search), for bulk callers.
   * @param terms Ids, numbers or deals' names
   * @return One result per term, in the same order
   */
  public static List<Encontrada> findAll(List<String> terms) {
    List<Encontrada> results = new List<Encontrada>();
    Set<Id> ids = new Set<Id>();
    Set<String> numbers = new Set<String>();
    List<String> names = new List<String>();
    List<String> keys = new List<String>();
    for (String term : terms) {
      Encontrada found = new Encontrada();
      results.add(found);
      String key = null;
      if (String.isBlank(term)) {
        found.erro = ERROR_BLANK;
      } else {
        String text = term.trim();
        Id quoteId = quoteId(text);
        Matcher digits = NUMBER_TEXT.matcher(LOBA_PR_Pesquisa.plain(text));
        if (quoteId != null) {
          ids.add(quoteId);
          key = 'id:' + quoteId;
        } else if (digits.matches()) {
          String quoteNumber = digits.group(1).leftPad(8, '0');
          numbers.add(quoteNumber);
          key = 'nº:' + quoteNumber;
        } else {
          names.add(text);
          key = 'deal:' + text;
        }
      }
      keys.add(key);
    }
    Map<String, Quote> byKey = new Map<String, Quote>();
    if (!ids.isEmpty()) {
      for (Quote q : queryQuotes('Id IN :ids', ids, null, null)) {
        byKey.put('id:' + q.Id, q);
      }
    }
    if (!numbers.isEmpty()) {
      // Latest first: when a number repeats, the newest quote is the one meant (as a single lookup always took).
      for (
        Quote q : queryQuotes('QuoteNumber IN :numbers', null, numbers, null)
      ) {
        if (!byKey.containsKey('nº:' + q.QuoteNumber)) {
          byKey.put('nº:' + q.QuoteNumber, q);
        }
      }
    }
    Map<String, LOBA_PR_Pesquisa.Matches> deals = names.isEmpty()
      ? new Map<String, LOBA_PR_Pesquisa.Matches>()
      : LOBA_PR_Pesquisa.opportunities(names);
    Set<Id> dealIds = new Set<Id>();
    for (LOBA_PR_Pesquisa.Matches match : deals.values()) {
      if (match != null && match.ids.size() == 1) {
        dealIds.add(match.ids[0]);
      }
    }
    Map<Id, List<Quote>> quotesByDeal = ofDeals(dealIds);
    for (Integer i = 0; i < terms.size(); i++) {
      Encontrada found = results[i];
      String key = keys[i];
      if (key == null) {
        continue;
      }
      String text = terms[i].trim();
      if (key.startsWith('deal:')) {
        LOBA_PR_Pesquisa.Matches match = deals.get(text);
        if (match != null && match.ids.size() > 1) {
          found.erro = LOBA_PR_LerProposta.ERROR_SEVERAL;
          found.candidatos = String.join(match.labels, '\n');
        } else if (match == null || match.ids.isEmpty()) {
          found.erro = ERROR_NOT_FOUND + text + '.';
        } else {
          List<Quote> current = current(quotesByDeal.get(match.ids[0]));
          found.proposta = current.isEmpty() ? null : current[0];
          found.erro = current.isEmpty() ? ERROR_NONE : null;
        }
      } else {
        found.proposta = byKey.get(key);
        found.erro = found.proposta == null
          ? ERROR_NOT_FOUND + text + '.'
          : null;
      }
    }
    return results;
  }

  /**
   * A deal's quotes, latest first.
   * @param opportunityId Deal
   * @return Quotes with the fields the actions read
   */
  public static List<Quote> ofDeal(Id opportunityId) {
    return ofDeals(new Set<Id>{ opportunityId }).get(opportunityId);
  }

  /**
   * Several deals' quotes in one query, each latest first.
   * @param opportunityIds Deals
   * @return Quotes by deal (an empty list for a deal without quotes)
   */
  public static Map<Id, List<Quote>> ofDeals(Set<Id> opportunityIds) {
    Map<Id, List<Quote>> byDeal = new Map<Id, List<Quote>>();
    for (Id dealId : opportunityIds) {
      byDeal.put(dealId, new List<Quote>());
    }
    if (!opportunityIds.isEmpty()) {
      for (
        Quote q : queryQuotes(
          'OpportunityId IN :dealIds',
          null,
          null,
          opportunityIds
        )
      ) {
        byDeal.get(q.OpportunityId).add(q);
      }
    }
    return byDeal;
  }

  private static List<Quote> current(List<Quote> quotes) {
    for (Quote q : quotes) {
      if (q.Opportunity.SyncedQuoteId == q.Id) {
        return new List<Quote>{ q };
      }
    }
    for (Quote q : quotes) {
      if (!q.LOBA_Substituida__c) {
        return new List<Quote>{ q };
      }
    }
    return new List<Quote>();
  }

  private static Id quoteId(String text) {
    if (
      !(text.length() == 15 || text.length() == 18) || !text.startsWith('0Q0')
    ) {
      return null;
    }
    try {
      return Id.valueOf(text);
    } catch (StringException e) {
      return null;
    }
  }

  private static List<Quote> queryQuotes(
    String clause,
    Set<Id> ids,
    Set<String> numbers,
    Set<Id> dealIds
  ) {
    return Database.queryWithBinds(
      'SELECT Id, QuoteNumber, Name, Status, TotalPrice, ExpirationDate, CreatedDate, OpportunityId, ' +
        'Opportunity.Name, Opportunity.StageName, Opportunity.SyncedQuoteId, Opportunity.RecordType.DeveloperName, ' +
        'LOBA_Validada__c, LOBA_Aprovada__c, LOBA_Aprovada_Em__c, LOBA_Precisa_Aprovacao__c, LOBA_Substituida__c, ' +
        'LOBA_Motivo_Recusa__c, LOBA_Palavras_Cliente__c FROM Quote WHERE ' +
        clause +
        ' ORDER BY CreatedDate DESC, QuoteNumber DESC LIMIT 2000',
      new Map<String, Object>{
        'ids' => ids,
        'numbers' => numbers,
        'dealIds' => dealIds
      },
      AccessLevel.USER_MODE
    );
  }
}
