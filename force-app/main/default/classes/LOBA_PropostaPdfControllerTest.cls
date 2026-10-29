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
