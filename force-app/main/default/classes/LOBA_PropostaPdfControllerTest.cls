/**
 * Tests for the quote PDF page's controller (LOBA_PropostaPdf): what the document shows, from the quote, its lines,
 * its client and the company details in LOBA_Regra_Proposta__mdt.Padrao.
 */
@IsTest
private class LOBA_PropostaPdfControllerTest {
  @TestSetup
  static void setup() {
    Map<String, PricebookEntry> entries = LOBA_TestDataPropostas.createCatalogue();
    LOBA_TestDataPropostas.createRuralProject(entries);
    LOBA_TestDataPropostas.createClientReplacement(entries);
  }

  @IsTest
  static void shouldPrintFixedTotals_WithADiscountAndAGift_ForTheRep() {
    User rep = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    LOBA_PropostaPdfController pdf;

    System.runAs(rep) {
      // 2 ovens at 17 800 € with 3,3 % off and their 2 gift kits at 89 €: 35 778,00 € gross, 34 425,20 € net.
      Quote proposal = clientQuoteWithAGift();
      pdf = new LOBA_PropostaPdfController(proposal.Id);
    }

    Map<String, LOBA_PropostaPdfController.Linha> byCode = new Map<String, LOBA_PropostaPdfController.Linha>();
    for (LOBA_PropostaPdfController.Linha line : pdf.linhas) {
      byCode.put(line.referencia, line);
    }
    Assert.areEqual('3,3 %', byCode.get('LOBA-CF-02').desconto, 'Discounted');
    Assert.areEqual('Oferta', byCode.get('LOBA-CS-03').desconto, 'Gift');
    Assert.isTrue(pdf.temOferta, 'The gift note');
    Assert.areEqual(
      '35 778,00 €',
      pdf.totalBruto,
      'Gross, gifts at list price'
    );
    Assert.areEqual('1 352,80 €', pdf.totalDescontos, 'Discounts and gifts');
    Assert.areEqual('34 425,20 €', pdf.totalSemIva, 'Net');
    // 7 917,796 €: rounded up, not cut.
    Assert.areEqual('7 917,80 €', pdf.valorIva, 'IVA 23 %, rounded half up');
    Assert.areEqual('42 343,00 €', pdf.totalComIva, 'Total with IVA');
    Assert.areEqual('23 %', pdf.taxaIva, 'Rate');
    Assert.areEqual(
      LOBA_TestDataPropostas.ACCOUNT_CLIENTE,
      pdf.cliente,
      'The rep reads the client'
    );
  }

  @IsTest
  static void shouldRefuse_WhenTheQuoteCannotBeRead() {
    Quote gone = quoteWithLines();
    delete gone;

    try {
      new LOBA_PropostaPdfController(gone.Id);
      Assert.fail('An empty proposal must not render');
    } catch (LOBA_PropostaPdfController.PropostaException e) {
      Assert.isTrue(e.getMessage().contains('não encontrada'), e.getMessage());
    }
  }

  @IsTest
  static void shouldShowTheQuoteItsLinesAndItsTotalsWithIva() {
    Quote proposal = quoteWithLines();
    Integer lineCount = [
      SELECT COUNT()
      FROM QuoteLineItem
      WHERE QuoteId = :proposal.Id
    ];

    LOBA_PropostaPdfController pdf = new LOBA_PropostaPdfController(
      proposal.Id
    );

    Assert.areEqual(proposal.QuoteNumber, pdf.proposta.QuoteNumber, 'Number');
    Assert.areEqual(lineCount, pdf.linhas.size(), 'Every line');
    Decimal net = proposal.TotalPrice.setScale(2);
    Decimal iva = (net * 0.23).setScale(2, System.RoundingMode.HALF_UP);
    Assert.areEqual(
      LOBA_PropostaPdfController.euros(net),
      pdf.totalSemIva,
      'Net'
    );
    Assert.areEqual(
      LOBA_PropostaPdfController.euros(iva),
      pdf.valorIva,
      'IVA 23 %'
    );
    Assert.areEqual(
      LOBA_PropostaPdfController.euros(net + iva),
      pdf.totalComIva,
      'Gross'
    );
    Assert.isNotNull(pdf.linhas[0].referencia, 'Product code');
  }

  @IsTest
  static void shouldShowTheClientAndTheCompany() {
    Quote proposal = quoteWithLines();

    LOBA_PropostaPdfController pdf = new LOBA_PropostaPdfController(
      proposal.Id
    );

    Assert.areEqual(
      [SELECT Account.Name FROM Quote WHERE Id = :proposal.Id].Account.Name,
      pdf.cliente,
      'Client'
    );
    Assert.areEqual(
      LOBA_Regra_Proposta__mdt.getInstance('Padrao').LOBA_Empresa_Nome__c,
      pdf.empresa.LOBA_Empresa_Nome__c,
      'Company from the rules record'
    );
    Assert.isTrue(pdf.dataEmissao.contains('/'), 'Date as dd/mm/aaaa');
  }

  @IsTest
  static void shouldWriteEurosTheWayPortugalDoes() {
    Assert.areEqual(
      '17 800,00 €',
      LOBA_PropostaPdfController.euros(17800),
      'Thousands'
    );
    Assert.areEqual(
      '1 234 567,89 €',
      LOBA_PropostaPdfController.euros(1234567.891),
      'Millions, cents'
    );
    Assert.areEqual('0,00 €', LOBA_PropostaPdfController.euros(null), 'None');
    Assert.areEqual('0,00 €', LOBA_PropostaPdfController.euros(0), 'Zero');
    Assert.areEqual(
      '999,99 €',
      LOBA_PropostaPdfController.euros(999.99),
      'Under a thousand'
    );
    Assert.areEqual(
      '1 000,00 €',
      LOBA_PropostaPdfController.euros(1000),
      'A thousand'
    );
    Assert.areEqual(
      '100 000,00 €',
      LOBA_PropostaPdfController.euros(100000),
      'Full groups of three'
    );
    Assert.areEqual(
      '-1 234,50 €',
      LOBA_PropostaPdfController.euros(-1234.5),
      'Negative'
    );
  }

  private static Quote clientQuoteWithAGift() {
    Opportunity deal = [
      SELECT Id
      FROM Opportunity
      WHERE Name = :LOBA_TestDataPropostas.OPP_CLIENTE
    ];
    Quote proposal = new Quote(
      Name = 'Teste PDF com oferta',
      OpportunityId = deal.Id,
      Pricebook2Id = Test.getStandardPricebookId(),
      Status = 'Draft'
    );
    Database.insert(proposal, AccessLevel.USER_MODE);
    Map<String, PricebookEntry> entries = new Map<String, PricebookEntry>();
    for (PricebookEntry entry : [
      SELECT Id, Product2Id, Product2.ProductCode, UnitPrice
      FROM PricebookEntry
      WHERE Product2.ProductCode IN ('LOBA-CF-02', 'LOBA-CS-03')
    ]) {
      entries.put(entry.Product2.ProductCode, entry);
    }
    Database.insert(
      new List<QuoteLineItem>{
        new QuoteLineItem(
          QuoteId = proposal.Id,
          PricebookEntryId = entries.get('LOBA-CF-02').Id,
          Product2Id = entries.get('LOBA-CF-02').Product2Id,
          Quantity = 2,
          UnitPrice = entries.get('LOBA-CF-02').UnitPrice,
          Discount = 3.3
        ),
        new QuoteLineItem(
          QuoteId = proposal.Id,
          PricebookEntryId = entries.get('LOBA-CS-03').Id,
          Product2Id = entries.get('LOBA-CS-03').Product2Id,
          Quantity = 2,
          UnitPrice = entries.get('LOBA-CS-03').UnitPrice,
          Discount = 100,
          LOBA_Oferta__c = true
        )
      },
      AccessLevel.USER_MODE
    );
    return proposal;
  }

  private static Quote quoteWithLines() {
    return [
      SELECT Id, QuoteNumber, TotalPrice
      FROM Quote
      WHERE Id IN (SELECT QuoteId FROM QuoteLineItem)
      ORDER BY CreatedDate
      LIMIT 1
    ];
  }
}
