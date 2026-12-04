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

  /**
   * A new product with an active entry in the standard price book (stored). Run it as an administrator: a rep cannot
   * create products.
   * @param name Product name
   * @param price The entry's unit price
   * @return The inserted entry, with Product2Id and UnitPrice filled
   */
  public static PricebookEntry createProduct(String name, Decimal price) {
    Product2 item = (Product2) LOBA_AC_TestData.fillRequired(
      new Product2(Name = name, IsActive = true)
    );
    insert item;
    PricebookEntry entry = new PricebookEntry(
      Pricebook2Id = Test.getStandardPricebookId(),
      Product2Id = item.Id,
      UnitPrice = price,
      IsActive = true
    );
    insert entry;
    return entry;
  }

  /**
   * A client account (stored), as the Assistente Comercial's factory makes it.
   * @param name Account name
   * @return The inserted account
   */
  public static Account createAccount(String name) {
    Account client = LOBA_AC_TestData.newAccount(name);
    insert client;
    return client;
  }

  /**
   * An open deal on an account, on the standard price book, in the org's first open stage (stored).
   * @param accountId The account
   * @param name Deal name
   * @return The inserted deal
   */
  public static Opportunity createDeal(Id accountId, String name) {
    return createDeal(accountId, name, null);
  }

  /**
   * An open deal on an account, on the standard price book (stored).
   * @param accountId The account
   * @param name Deal name
   * @param stage The stage name, or null for the org's first open stage
   * @return The inserted deal
   */
  public static Opportunity createDeal(
    Id accountId,
    String name,
    String stage
  ) {
    return insertDeal(accountId, name, stage ?? firstOpenStage());
  }

  /**
   * A closed deal on an account, on the standard price book, in the configured won or lost stage (stored).
   * @param accountId The account
   * @param name Deal name
   * @param won True for the won stage (STAGE_WON), false for the lost one (STAGE_LOST)
   * @return The inserted deal
   */
  public static Opportunity createClosedDeal(
    Id accountId,
    String name,
    Boolean won
  ) {
    return insertDeal(
      accountId,
      name,
      LOBA_AC_Config.get(
        won ? LOBA_AC_Config.STAGE_WON : LOBA_AC_Config.STAGE_LOST
      )
    );
  }

  /**
   * A stored proposal on a deal with one line per entry, each at the entry's price.
   * @param dealId The deal
   * @param name The proposal's name
   * @param entries Standard price book entries (see createProduct)
   * @param quantities One quantity per entry, in the same order
   * @return The inserted quote (read TotalPrice by querying it again)
   * @throws IllegalArgumentException When the two lists differ in size
   */
  public static Quote createQuoteWithLines(
    Id dealId,
    String name,
    List<PricebookEntry> entries,
    List<Decimal> quantities
  ) {
    if (entries.size() != quantities.size()) {
      throw new IllegalArgumentException(
        'As quantidades têm de ser tantas como as entradas.'
      );
    }
    Quote proposal = createQuote(dealId, name);
    List<QuoteLineItem> lines = new List<QuoteLineItem>();
    for (Integer i = 0; i < entries.size(); i++) {
      lines.add(
        (QuoteLineItem) LOBA_AC_TestData.fillRequired(
          new QuoteLineItem(
            QuoteId = proposal.Id,
            PricebookEntryId = entries[i].Id,
            Quantity = quantities[i],
            UnitPrice = entries[i].UnitPrice
          )
        )
      );
    }
    insert lines;
    return proposal;
  }

  /**
   * A second user for access tests: a rep on the standard Salesforce profile «Standard User», which every empty
   * Developer org has, with no permission set (so no package field and no team view). He can create and edit accounts,
   * deals, quotes and their lines (insert as user works inside System.runAs); he can only read products, price books
   * and price book entries; he cannot edit calculated fields such as Quote.GrandTotal; and the fields the package adds
   * stay read-only to him until a permission set gives them.
   * @return The inserted user
   */
  public static User createRep() {
    return LOBA_AC_TestData.createUser('Standard User', null);
  }

  private static Opportunity insertDeal(
    Id accountId,
    String name,
    String stage
  ) {
    Opportunity deal = (Opportunity) LOBA_AC_TestData.fillRequired(
      new Opportunity(
        AccountId = accountId,
        Name = name,
        StageName = stage,
        CloseDate = Date.today().addDays(30),
        Pricebook2Id = Test.getStandardPricebookId()
      )
    );
    insert deal;
    return deal;
  }

  private static String firstOpenStage() {
    return [
      SELECT MasterLabel
      FROM OpportunityStage
      WHERE IsActive = TRUE AND IsClosed = FALSE
      ORDER BY SortOrder
      LIMIT 1
    ]
    .MasterLabel;
  }
}
