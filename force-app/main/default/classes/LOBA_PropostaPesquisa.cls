/**
 * Finds the quote the rep means (Quotation Manager, Passo 7): its Id, its number («00000140», «nº 140») or the deal's
 * name, which gives the deal's current version (synced first, else the latest not replaced). User mode: only quotes
 * the rep may see.
 */
public with sharing class LOBA_PropostaPesquisa {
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
    Encontrada found = new Encontrada();
    if (String.isBlank(term)) {
      found.erro = ERROR_BLANK;
      return found;
    }
    String text = term.trim();
    Id quoteId = quoteId(text);
    Matcher digits = NUMBER_TEXT.matcher(LOBA_Pesquisa.plain(text));
    List<Quote> quotes;
    if (quoteId != null) {
      quotes = queryQuotes(new Set<Id>{ quoteId }, null, null);
    } else if (digits.matches()) {
      quotes = queryQuotes(null, digits.group(1).leftPad(8, '0'), null);
    } else {
      LOBA_Pesquisa.Matches deals = LOBA_Pesquisa.opportunities(
          new List<String>{ text }
        )
        .get(text);
      if (deals != null && deals.ids.size() > 1) {
        found.erro = LOBA_LerProposta.ERROR_SEVERAL;
        found.candidatos = String.join(deals.labels, '\n');
        return found;
      }
      if (deals == null || deals.ids.isEmpty()) {
        found.erro = ERROR_NOT_FOUND + text + '.';
        return found;
      }
      quotes = current(queryQuotes(null, null, deals.ids[0]));
      if (quotes.isEmpty()) {
        found.erro = ERROR_NONE;
        return found;
      }
    }
    if (quotes.isEmpty()) {
      found.erro = ERROR_NOT_FOUND + text + '.';
      return found;
    }
    found.proposta = quotes[0];
    return found;
  }

  /**
   * A deal's quotes, latest first.
   * @param opportunityId Deal
   * @return Quotes with the fields the actions read
   */
  public static List<Quote> ofDeal(Id opportunityId) {
    return queryQuotes(null, null, opportunityId);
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
    Set<Id> ids,
    String quoteNumber,
    Id opportunityId
  ) {
    String clause = ids != null
      ? 'Id IN :ids'
      : (quoteNumber != null
          ? 'QuoteNumber = :quoteNumber'
          : 'OpportunityId = :opportunityId');
    return Database.queryWithBinds(
      'SELECT Id, QuoteNumber, Name, Status, TotalPrice, ExpirationDate, CreatedDate, OpportunityId, ' +
        'Opportunity.Name, Opportunity.StageName, Opportunity.SyncedQuoteId, Opportunity.RecordType.DeveloperName, ' +
        'LOBA_Validada__c, LOBA_Aprovada__c, LOBA_Precisa_Aprovacao__c, LOBA_Substituida__c, ' +
        'LOBA_Motivo_Recusa__c, LOBA_Palavras_Cliente__c FROM Quote WHERE ' +
        clause +
        ' ORDER BY CreatedDate DESC, QuoteNumber DESC LIMIT 20',
      new Map<String, Object>{
        'ids' => ids,
        'quoteNumber' => quoteNumber,
        'opportunityId' => opportunityId
      },
      AccessLevel.USER_MODE
    );
  }
}
