/**
 * The gift (decided with Fábio, 2026-10-22): a LOBA client (any won deal at the establishment) replacing equipment
 * gets, for each Premium piece on the quote, one unit of the chemical that goes with it (Product2.LOBA_Quimico_Oferta__c).
 * The gift line shows the chemical at list price with a 100 % discount and «Oferta», so the client sees its value, and
 * it is left out of the approval limit and the first-purchase minimum. With the capability Ofertas off
 * (LOBA_Capacidades) there is no gift line.
 */
public with sharing class LOBA_OfertaQuimico {
  public static final String GIFT = 'Oferta';
  private static String RT_REPLACEMENT {
    get {
      return LOBA_Config.replacementRecordType();
    }
  }
  private static final String PREMIUM = 'Premium';
  private static final String EQUIPMENT = 'Equipamento';

  /**
   * The gift lines for a quote's lines.
   * @param deal Deal with RecordType.DeveloperName
   * @param buyer The establishment's won deals
   * @param lines Quote lines with Product2Id and Quantity
   * @param entriesByProduct The price book's entries by product Id, with the catalogue fields
   * @return Gift lines, one per chemical (none when the deal or the buyer doesn't qualify)
   */
  public static List<QuoteLineItem> lines(
    Opportunity deal,
    LOBA_Comprador buyer,
    List<QuoteLineItem> lines,
    Map<Id, PricebookEntry> entriesByProduct
  ) {
    List<QuoteLineItem> gifts = new List<QuoteLineItem>();
    if (
      !LOBA_Capacidades.isOn(LOBA_Capacidades.GIFTS) ||
      deal.RecordType?.DeveloperName != RT_REPLACEMENT ||
      buyer == null ||
      !buyer.temGanha
    ) {
      return gifts;
    }
    Map<Id, Decimal> unitsByChemical = new Map<Id, Decimal>();
    for (QuoteLineItem line : lines) {
      PricebookEntry entry = entriesByProduct.get(line.Product2Id);
      Product2 product = entry?.Product2;
      if (
        product == null ||
        product.LOBA_Gama__c != PREMIUM ||
        product.LOBA_Classe_Linha__c != EQUIPMENT ||
        product.LOBA_Quimico_Oferta__c == null ||
        !entriesByProduct.containsKey(product.LOBA_Quimico_Oferta__c)
      ) {
        continue;
      }
      Id chemical = product.LOBA_Quimico_Oferta__c;
      unitsByChemical.put(
        chemical,
        (unitsByChemical.get(chemical) ?? 0) + line.Quantity
      );
    }
    for (Id chemical : unitsByChemical.keySet()) {
      PricebookEntry entry = entriesByProduct.get(chemical);
      gifts.add(
        new QuoteLineItem(
          Product2Id = chemical,
          PricebookEntryId = entry.Id,
          Quantity = unitsByChemical.get(chemical),
          UnitPrice = entry.UnitPrice,
          Discount = 100,
          Description = GIFT,
          LOBA_Oferta__c = true
        )
      );
    }
    return gifts;
  }
}
