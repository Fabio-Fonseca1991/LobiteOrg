/**
 * Test records for the proposal readings, on no particular org's data model. In-memory proposals (read-only fields such
 * as QuoteNumber and TotalPrice come through JSON, as a query would fill them) keep the wording and rule tests free of
 * the org's own validation rules; stored ones use the standard price book and the LOBA_AC_TestData factory, which fills
 * the org's required fields.
 */
@IsTest
public class LOBA_PR_TestData {
  public static final Id QUOTE_ONE = '0Q0000000000001AAA';
  public static final Id QUOTE_TWO = '0Q0000000000002AAA';
  public static final Id DEAL_ONE = '006000000000001AAA';
  public static final Id DEAL_TWO = '006000000000002AAA';

  /**
   * A proposal as a query reads it (not stored).
   * @param id Quote Id
   * @param quoteNumber The auto-number, e.g. "00000017"
   * @param status Quote.Status API value
   * @param total TotalPrice (GrandTotal is the same)
   * @param created CreatedDate
   * @param expires ExpirationDate, or null
   * @param dealId The deal's Id
   * @param dealName The deal's name
   * @param dealClosed Opportunity.IsClosed
   * @param syncedQuoteId Opportunity.SyncedQuoteId, or null
   * @param accountName The deal's account name
   * @return The quote
   */
  public static Quote quote(
    Id id,
    String quoteNumber,
    String status,
    Decimal total,
    Datetime created,
    Date expires,
    Id dealId,
    String dealName,
    Boolean dealClosed,
    Id syncedQuoteId,
    String accountName
  ) {
    Map<String, Object> deal = new Map<String, Object>{
      'attributes' => new Map<String, Object>{ 'type' => 'Opportunity' },
      'Id' => dealId,
      'Name' => dealName,
      'StageName' => 'Prospecting',
      'IsClosed' => dealClosed,
      'SyncedQuoteId' => syncedQuoteId,
      'Account' => new Map<String, Object>{
        'attributes' => new Map<String, Object>{ 'type' => 'Account' },
        'Name' => accountName
      }
    };
    Map<String, Object> record = new Map<String, Object>{
      'attributes' => new Map<String, Object>{ 'type' => 'Quote' },
      'Id' => id,
      'QuoteNumber' => quoteNumber,
      'Name' => 'Proposta ' + quoteNumber,
      'Status' => status,
      'TotalPrice' => total,
      'GrandTotal' => total,
      'CreatedDate' => created,
      'ExpirationDate' => expires,
      'OpportunityId' => dealId,
      'Opportunity' => deal
    };
    return (Quote) JSON.deserialize(JSON.serialize(record), Quote.class);
  }

  /**
   * A proposal line as a query reads it (not stored).
   * @param product Product name
   * @param quantity Quantity
   * @param unitPrice Unit price
   * @param discount Discount in percent, or null
   * @param total The line's total
   * @return The line
   */
  public static QuoteLineItem line(
    String product,
    Decimal quantity,
    Decimal unitPrice,
    Decimal discount,
    Decimal total
  ) {
    return (QuoteLineItem) JSON.deserialize(
      JSON.serialize(
        new Map<String, Object>{
          'attributes' => new Map<String, Object>{ 'type' => 'QuoteLineItem' },
          'Quantity' => quantity,
          'UnitPrice' => unitPrice,
          'Discount' => discount,
          'TotalPrice' => total,
          'Product2' => new Map<String, Object>{
            'attributes' => new Map<String, Object>{ 'type' => 'Product2' },
            'Name' => product
          }
        }
      ),
      QuoteLineItem.class
    );
  }

  /**
   * A stored proposal of a deal, on the standard price book.
   * @param dealId The deal
   * @param name The proposal's name
   * @return The inserted quote
   */
  public static Quote createQuote(Id dealId, String name) {
    Quote proposal = (Quote) LOBA_AC_TestData.fillRequired(
      new Quote(
        Name = name,
        OpportunityId = dealId,
        Pricebook2Id = Test.getStandardPricebookId(),
        ExpirationDate = Date.today().addDays(30)
      )
    );
    insert proposal;
    return proposal;
  }

  /**
   * A stored line on a proposal: a new product in the standard price book.
   * @param quoteId The proposal
   * @param product Product name
   * @param quantity Quantity
   * @param unitPrice Unit (and list) price
   * @return The inserted line
   */
  public static QuoteLineItem createLine(
    Id quoteId,
    String product,
    Decimal quantity,
    Decimal unitPrice
  ) {
    Product2 item = (Product2) LOBA_AC_TestData.fillRequired(
      new Product2(Name = product, IsActive = true)
    );
    insert item;
    PricebookEntry entry = new PricebookEntry(
      Pricebook2Id = Test.getStandardPricebookId(),
      Product2Id = item.Id,
      UnitPrice = unitPrice,
      IsActive = true
    );
    insert entry;
    QuoteLineItem line = (QuoteLineItem) LOBA_AC_TestData.fillRequired(
      new QuoteLineItem(
        QuoteId = quoteId,
        PricebookEntryId = entry.Id,
        Quantity = quantity,
        UnitPrice = unitPrice
      )
    );
    insert line;
    return line;
  }
}
