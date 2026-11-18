/**
 * Tests for LOBA_PR_OfertaQuimico: the chemical a LOBA client gets with each Premium piece on a replacement.
 * Clone of LOBA_OfertaQuimicoTest (Quotation Manager v28), 2026-11-18.
 */
@IsTest
private class LOBA_PR_OfertaQuimicoTest {
  @TestSetup
  static void setup() {
    LOBA_PR_TestDataPropostas.createCatalogue();
  }

  @IsTest
  static void shouldGiveOneKitPerPremiumOven_WhenClientReplaces() {
    List<QuoteLineItem> gifts = gifts(
      'LOBA_Substituicao_Equipamento',
      true,
      'LOBA-CF-02',
      2
    );

    Assert.areEqual(1, gifts.size(), 'One line');
    QuoteLineItem gift = gifts[0];
    Assert.areEqual(
      entries().get(code('LOBA-CS-03')).Id,
      gift.PricebookEntryId,
      'Oven cleaning kit'
    );
    Assert.areEqual(2, gift.Quantity, 'One per oven');
    Assert.areEqual(89, gift.UnitPrice, 'At list price, so its value shows');
    Assert.areEqual(100, gift.Discount, 'Free');
    Assert.areEqual('Oferta', gift.Description, 'Marked');
    Assert.isTrue(gift.LOBA_Oferta__c, 'Flag');
  }

  @IsTest
  static void shouldGiveTablets_WhenTheCoffeeMachineIsReplaced() {
    List<QuoteLineItem> gifts = gifts(
      'LOBA_Substituicao_Equipamento',
      true,
      'LOBA-CB-02',
      1
    );

    Assert.areEqual(
      entries().get(code('LOBA-CS-05')).Id,
      gifts[0].PricebookEntryId,
      'Coffee machine tablets'
    );
  }

  @IsTest
  static void shouldGiveNothing_WhenProjectOrProspectOrNoChemical() {
    Assert.isTrue(
      gifts('LOBA_Projeto_Cozinha', true, 'LOBA-CF-02', 1).isEmpty(),
      'Projects: no gift'
    );
    Assert.isTrue(
      gifts('LOBA_Substituicao_Equipamento', false, 'LOBA-CF-02', 1).isEmpty(),
      'Prospect: no gift'
    );
    Assert.isTrue(
      gifts('LOBA_Substituicao_Equipamento', true, 'LOBA-AT-03', 1).isEmpty(),
      'Premium service: none'
    );
    Assert.isTrue(
      gifts('LOBA_Substituicao_Equipamento', true, 'LOBA-CF-06', 1).isEmpty(),
      'Not Premium'
    );
  }

  private static List<QuoteLineItem> gifts(
    String recordType,
    Boolean client,
    String productCode,
    Integer quantity
  ) {
    Opportunity deal = new Opportunity(
      RecordType = new RecordType(DeveloperName = recordType)
    );
    LOBA_PR_Comprador buyer = new LOBA_PR_Comprador();
    buyer.temGanha = client;
    Id productId = code(productCode);
    List<QuoteLineItem> lines = new List<QuoteLineItem>{
      new QuoteLineItem(
        Product2Id = productId,
        Quantity = quantity,
        PricebookEntryId = entries().get(productId).Id
      )
    };
    return LOBA_PR_OfertaQuimico.lines(deal, buyer, lines, entries());
  }

  private static Map<Id, PricebookEntry> entries() {
    Map<Id, PricebookEntry> byProduct = new Map<Id, PricebookEntry>();
    for (
      PricebookEntry e : LOBA_PR_PropostaSelector.selectCatalogue(
        Test.getStandardPricebookId()
      )
    ) {
      byProduct.put(e.Product2Id, e);
    }
    return byProduct;
  }

  private static Id code(String productCode) {
    return [SELECT Id FROM Product2 WHERE ProductCode = :productCode].Id;
  }
}
