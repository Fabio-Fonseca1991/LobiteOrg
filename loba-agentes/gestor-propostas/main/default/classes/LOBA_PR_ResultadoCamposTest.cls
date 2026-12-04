/**
 * Tests of what LOBA_PR_Resultado.relatar says about the two optional proposal fields the org may have («needs approval»
 * and «what is missing», LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD and QUOTE_MISSING_FIELD). The standard Quote fields
 * IsSyncing (a checkbox) and Description (a text) stand for them, as both exist in an empty org.
 */
@IsTest
private class LOBA_PR_ResultadoCamposTest {
  @TestSetup
  static void makeData() {
    Account client = LOBA_PR_TestData.createAccount('Cliente Resultado');
    LOBA_PR_TestData.createDeal(client.Id, 'Negocio Resultado');
    LOBA_PR_TestData.createProduct('Produto Resultado', 100);
  }

  @IsTest
  static void shouldReportApprovalAndWhatIsMissing_WhenTheOptionalFieldsAreConfigured() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD,
      'IsSyncing'
    );
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_MISSING_FIELD,
      'Description'
    );
    Opportunity deal = deal();
    LOBA_PR_Resultado.Foto antes = LOBA_PR_Resultado.fotografar(deal.Id);
    Quote proposal = LOBA_PR_TestData.createQuote(deal.Id, 'Com campos');
    proposal.Description = 'o NIF do cliente';
    update proposal;
    update new Pricebook2(Id = Test.getStandardPricebookId(), IsActive = true);
    deal.SyncedQuoteId = proposal.Id;
    update deal;
    String quoteNumber = quote(proposal.Id).QuoteNumber;

    List<String> report = LOBA_PR_Resultado.relatar(
      antes,
      LOBA_PR_Resultado.fotografar(deal.Id),
      proposal.Id
    );

    Assert.isTrue(
      report.contains(
        String.format(
          System.Label.LOBA_PR_Resultado_PrecisaAprovacao,
          new List<String>{ quoteNumber }
        )
      ),
      String.join(report, ' | ')
    );
    Assert.isTrue(
      report.contains(
        String.format(
          System.Label.LOBA_PR_Resultado_Falta,
          new List<String>{ quoteNumber, 'o NIF do cliente' }
        )
      ),
      String.join(report, ' | ')
    );
  }

  @IsTest
  static void shouldNotSayItNeedsApproval_WhenTheProposalCanNoLongerChange() {
    // Seen in the first client org: right after an approval the report said «foi aprovada» and «precisa de aprovação».
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD,
      'IsSyncing'
    );
    Opportunity deal = deal();
    LOBA_PR_Resultado.Foto antes = LOBA_PR_Resultado.fotografar(deal.Id);
    Quote proposal = LOBA_PR_TestData.createQuote(deal.Id, 'Ja apresentada');
    update new Pricebook2(Id = Test.getStandardPricebookId(), IsActive = true);
    deal.SyncedQuoteId = proposal.Id;
    update deal;
    proposal.Status = LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);
    update proposal;
    String quoteNumber = quote(proposal.Id).QuoteNumber;

    List<String> report = LOBA_PR_Resultado.relatar(
      antes,
      LOBA_PR_Resultado.fotografar(deal.Id),
      proposal.Id
    );

    Assert.isFalse(
      report.contains(
        String.format(
          System.Label.LOBA_PR_Resultado_PrecisaAprovacao,
          new List<String>{ quoteNumber }
        )
      ),
      String.join(report, ' | ')
    );
  }

  @IsTest
  static void shouldNotReportThem_WhenTheOptionalFieldsAreNotConfigured() {
    Opportunity deal = deal();
    LOBA_PR_Resultado.Foto antes = LOBA_PR_Resultado.fotografar(deal.Id);
    Quote proposal = LOBA_PR_TestData.createQuote(deal.Id, 'Sem campos');
    proposal.Description = 'o NIF do cliente';
    update proposal;

    List<String> report = LOBA_PR_Resultado.relatar(
      antes,
      LOBA_PR_Resultado.fotografar(deal.Id),
      proposal.Id
    );

    Assert.areEqual(2, report.size(), String.join(report, ' | '));
    Assert.isFalse(String.join(report, ' ').contains('o NIF do cliente'));
  }

  @IsTest
  static void shouldSayNothingOfApproval_WhenTheCheckboxIsFalseAndTheTextBlank() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD,
      'IsSyncing'
    );
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_MISSING_FIELD,
      'Description'
    );
    Opportunity deal = deal();
    LOBA_PR_Resultado.Foto antes = LOBA_PR_Resultado.fotografar(deal.Id);
    Quote proposal = LOBA_PR_TestData.createQuote(deal.Id, 'Limpa');

    List<String> report = LOBA_PR_Resultado.relatar(
      antes,
      LOBA_PR_Resultado.fotografar(deal.Id),
      proposal.Id
    );

    Assert.areEqual(2, report.size(), String.join(report, ' | '));
  }

  @IsTest
  static void shouldCarryOn_WhenAnOptionalFieldDoesNotExist() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD,
      'Nao_Existe__c'
    );
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_MISSING_FIELD,
      'Tambem_Nao__c'
    );
    Opportunity deal = deal();
    LOBA_PR_Resultado.Foto antes = LOBA_PR_Resultado.fotografar(deal.Id);
    Quote proposal = LOBA_PR_TestData.createQuote(deal.Id, 'Campo em falta');

    List<String> report = LOBA_PR_Resultado.relatar(
      antes,
      LOBA_PR_Resultado.fotografar(deal.Id),
      proposal.Id
    );

    Assert.areEqual(2, report.size(), String.join(report, ' | '));
  }

  // ─── Helpers ──────────────────────────────────────────────────────────

  private static Opportunity deal() {
    return [
      SELECT Id, StageName, Amount, CloseDate
      FROM Opportunity
      WHERE Name = 'Negocio Resultado'
    ];
  }

  private static Quote quote(Id quoteId) {
    return [
      SELECT QuoteNumber, Status, TotalPrice, ExpirationDate, SystemModstamp
      FROM Quote
      WHERE Id = :quoteId
    ];
  }
}
