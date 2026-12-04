/**
 * Tests of LOBA_PR_Resultado.relatar: the sentences of what the org's automation did between two pictures. The
 * automation is played by the tests themselves (they change the records between the pictures). The standard Quote fields
 * IsSyncing (a checkbox the org's own flag would be) and Description (a text the org's «what is missing» would be) stand
 * for the two optional fields. An Asset lookup on the deal line and the Order link to a deal do not exist in an empty org,
 * so the asset counting and the orders are tested on pictures built by hand.
 */
@IsTest
private class LOBA_PR_ResultadoTest {
  @TestSetup
  static void makeData() {
    Account client = LOBA_PR_TestData.createAccount('Cliente Resultado');
    LOBA_PR_TestData.createDeal(client.Id, 'Negocio Resultado');
    LOBA_PR_TestData.createProduct('Produto Resultado', 100);
  }

  @IsTest
  static void shouldReportNothing_WhenNothingChanged() {
    Opportunity deal = deal();
    LOBA_PR_TestData.createQuote(deal.Id, 'Proposta quieta');

    LOBA_PR_Resultado.Foto antes = LOBA_PR_Resultado.fotografar(deal.Id);
    LOBA_PR_Resultado.Foto depois = LOBA_PR_Resultado.fotografar(deal.Id);

    Assert.isTrue(LOBA_PR_Resultado.relatar(antes, depois, null).isEmpty());
  }

  @IsTest
  static void shouldDescribeTheProposal_WhenItWasCreatedBetweenThePictures() {
    Opportunity deal = deal();
    LOBA_PR_Resultado.Foto antes = LOBA_PR_Resultado.fotografar(deal.Id);
    Quote created = LOBA_PR_TestData.createQuoteWithLines(
      deal.Id,
      'Proposta nova',
      new List<PricebookEntry>{ entry() },
      new List<Decimal>{ 3 }
    );
    Quote saved = quote(created.Id);

    List<String> report = LOBA_PR_Resultado.relatar(
      antes,
      LOBA_PR_Resultado.fotografar(deal.Id),
      created.Id
    );

    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Resultado_PropostaAgora,
        new List<String>{
          saved.QuoteNumber,
          LOBA_AC_PicklistLabels.labelOf(Quote.Status, saved.Status),
          LOBA_AC_OpportunityContextFormatter.formatMoney(300)
        }
      ),
      report[0]
    );
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Resultado_Validade,
        new List<String>{
          saved.QuoteNumber,
          LOBA_AC_OpportunityContextFormatter.formatDate(saved.ExpirationDate)
        }
      ),
      report[1]
    );
    Assert.areEqual(2, report.size());
  }

  @IsTest
  static void shouldGiveTheProposalWithoutTotal_WhenItHasNoLines() {
    Opportunity deal = deal();
    LOBA_PR_Resultado.Foto antes = LOBA_PR_Resultado.fotografar(deal.Id);
    Quote created = LOBA_PR_TestData.createQuote(
      deal.Id,
      'Proposta sem linhas'
    );
    Quote saved = quote(created.Id);

    List<String> report = LOBA_PR_Resultado.relatar(
      antes,
      LOBA_PR_Resultado.fotografar(deal.Id),
      created.Id
    );

    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Resultado_PropostaAgoraSemTotal,
        new List<String>{
          saved.QuoteNumber,
          LOBA_AC_PicklistLabels.labelOf(Quote.Status, saved.Status)
        }
      ),
      report[0]
    );
  }

  @IsTest
  static void shouldReportTheOtherProposalsStatus_WhenAutomationChangedIt() {
    Opportunity deal = deal();
    Quote first = LOBA_PR_TestData.createQuote(deal.Id, 'Primeira');
    LOBA_PR_Resultado.Foto antes = LOBA_PR_Resultado.fotografar(deal.Id);
    Quote second = LOBA_PR_TestData.createQuote(deal.Id, 'Segunda');
    first.Status = 'Denied';
    update first;

    List<String> report = LOBA_PR_Resultado.relatar(
      antes,
      LOBA_PR_Resultado.fotografar(deal.Id),
      second.Id
    );

    Assert.areEqual(3, report.size(), String.join(report, ' | '));
    Assert.isTrue(report[0].contains(quote(second.Id).QuoteNumber));
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Resultado_PropostaPassouA,
        new List<String>{
          quote(first.Id).QuoteNumber,
          LOBA_AC_PicklistLabels.labelOf(Quote.Status, 'Denied')
        }
      ),
      report[2]
    );
  }

  @IsTest
  static void shouldNotRepeatTheNamedProposal_WhenItsStatusChanged() {
    Opportunity deal = deal();
    Quote proposal = LOBA_PR_TestData.createQuote(deal.Id, 'Unica');
    LOBA_PR_Resultado.Foto antes = LOBA_PR_Resultado.fotografar(deal.Id);
    proposal.Status = 'Presented';
    update proposal;

    List<String> report = LOBA_PR_Resultado.relatar(
      antes,
      LOBA_PR_Resultado.fotografar(deal.Id),
      proposal.Id
    );

    Assert.areEqual(2, report.size(), String.join(report, ' | '));
    Assert.isTrue(
      report[0]
        .contains(LOBA_AC_PicklistLabels.labelOf(Quote.Status, 'Presented'))
    );
    Assert.isFalse(
      report[0].contains(' passou a '),
      'the named proposal is told as it is now, once'
    );
  }

  @IsTest
  static void shouldReportTheStageAndTheValue_WhenTheyChanged() {
    Opportunity deal = deal();
    deal.Amount = 1000;
    update deal;
    LOBA_PR_Resultado.Foto antes = LOBA_PR_Resultado.fotografar(deal.Id);
    String oldStage = deal.StageName;
    String newStage = [
      SELECT MasterLabel
      FROM OpportunityStage
      WHERE
        IsActive = TRUE
        AND IsClosed = FALSE
        AND MasterLabel != :deal.StageName
      ORDER BY SortOrder
      LIMIT 1
    ]
    .MasterLabel;
    deal.StageName = newStage;
    deal.Amount = 2500;
    update deal;

    List<String> report = LOBA_PR_Resultado.relatar(
      antes,
      LOBA_PR_Resultado.fotografar(deal.Id),
      null
    );

    Assert.areEqual(2, report.size(), String.join(report, ' | '));
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Resultado_EtapaPassou,
        new List<String>{
          LOBA_AC_PicklistLabels.labelOf(Opportunity.StageName, oldStage),
          LOBA_AC_PicklistLabels.labelOf(Opportunity.StageName, newStage)
        }
      ),
      report[0]
    );
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Resultado_ValorPassou,
        new List<String>{
          LOBA_AC_OpportunityContextFormatter.formatMoney(1000),
          LOBA_AC_OpportunityContextFormatter.formatMoney(2500)
        }
      ),
      report[1]
    );
  }

  @IsTest
  static void shouldSaySemValor_WhenTheValueWasBlank() {
    Opportunity deal = deal();
    LOBA_PR_Resultado.Foto antes = LOBA_PR_Resultado.fotografar(deal.Id);
    deal.Amount = 500;
    update deal;

    List<String> report = LOBA_PR_Resultado.relatar(
      antes,
      LOBA_PR_Resultado.fotografar(deal.Id),
      null
    );

    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Resultado_ValorPassou,
        new List<String>{
          System.Label.LOBA_PR_Resultado_SemValor,
          LOBA_AC_OpportunityContextFormatter.formatMoney(500)
        }
      ),
      report[0]
    );
  }

  @IsTest
  static void shouldReportTheCloseDate_WhenItChanged() {
    Opportunity deal = deal();
    LOBA_PR_Resultado.Foto antes = LOBA_PR_Resultado.fotografar(deal.Id);
    Date newDate = Date.today().addDays(90);
    deal.CloseDate = newDate;
    update deal;

    List<String> report = LOBA_PR_Resultado.relatar(
      antes,
      LOBA_PR_Resultado.fotografar(deal.Id),
      null
    );

    Assert.areEqual(1, report.size(), String.join(report, ' | '));
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Resultado_FechoPassou,
        new List<String>{
          LOBA_AC_OpportunityContextFormatter.formatDate(
            Date.today().addDays(30)
          ),
          LOBA_AC_OpportunityContextFormatter.formatDate(newDate)
        }
      ),
      report[0]
    );
  }

  @IsTest
  static void shouldReportTheLines_WhenTheirNumberChanged() {
    Opportunity deal = deal();
    LOBA_PR_Resultado.Foto antes = LOBA_PR_Resultado.fotografar(deal.Id);
    insert new OpportunityLineItem(
      OpportunityId = deal.Id,
      PricebookEntryId = entry().Id,
      Quantity = 2,
      UnitPrice = 100
    );

    LOBA_PR_Resultado.Foto depois = LOBA_PR_Resultado.fotografar(deal.Id);
    List<String> report = LOBA_PR_Resultado.relatar(antes, depois, null);

    Assert.isTrue(
      report.contains(
        String.format(
          System.Label.LOBA_PR_Resultado_LinhasPassaram,
          new List<String>{ '0', '1' }
        )
      ),
      String.join(report, ' | ')
    );
  }

  @IsTest
  static void shouldKeepTheOrderOfTheSentences_WhenSeveralThingsChanged() {
    Opportunity deal = deal();
    Quote old = LOBA_PR_TestData.createQuote(deal.Id, 'Antiga');
    LOBA_PR_Resultado.Foto antes = LOBA_PR_Resultado.fotografar(deal.Id);
    Quote fresh = LOBA_PR_TestData.createQuote(deal.Id, 'Nova');
    old.Status = 'Denied';
    update old;
    deal.Amount = 700;
    update deal;
    LOBA_PR_Resultado.Foto depois = LOBA_PR_Resultado.fotografar(deal.Id);
    LOBA_PR_Resultado.EncomendaFoto order = new LOBA_PR_Resultado.EncomendaFoto();
    order.numero = '00000100';
    order.estado = 'Draft';
    depois.encomendas.add(order);

    List<String> report = LOBA_PR_Resultado.relatar(antes, depois, fresh.Id);

    Assert.isTrue(report[0].contains(quote(fresh.Id).QuoteNumber), report[0]);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Resultado_PropostaPassouA,
        new List<String>{
          quote(old.Id).QuoteNumber,
          LOBA_AC_PicklistLabels.labelOf(Quote.Status, 'Denied')
        }
      ),
      report[2]
    );
    Assert.isTrue(
      report[3].contains(LOBA_AC_OpportunityContextFormatter.formatMoney(700)),
      String.join(report, ' | ')
    );
    Assert.isTrue(report[report.size() - 1].contains('00000100'));
  }

  @IsTest
  static void shouldSayWhatCouldNotBeRead_WhenTheUserHasNoAccess() {
    Opportunity deal = deal();
    LOBA_PR_Resultado.Foto antes = LOBA_PR_Resultado.fotografar(deal.Id);
    User blind = LOBA_AC_TestData.createUser('Standard Platform User', null);
    LOBA_PR_Resultado.Foto depois;
    List<String> report;
    System.runAs(blind) {
      depois = LOBA_PR_Resultado.fotografar(deal.Id);
      report = LOBA_PR_Resultado.relatar(antes, depois, null);
    }

    Assert.isFalse(depois.negocioVisivel);
    Assert.isFalse(depois.propostasVisiveis);
    Assert.isFalse(depois.linhasVisiveis);
    Assert.isTrue(
      report.contains(System.Label.LOBA_PR_Resultado_NaoVisivelNegocio)
    );
    Assert.isTrue(
      report.contains(System.Label.LOBA_PR_Resultado_NaoVisivelPropostas)
    );
    Assert.isTrue(
      report.contains(System.Label.LOBA_PR_Resultado_NaoVisivelLinhas)
    );
  }

  @IsTest
  static void shouldNotInventChanges_WhenThePictureBeforeCouldNotBeRead() {
    LOBA_PR_Resultado.Foto antes = new LOBA_PR_Resultado.Foto();
    Opportunity deal = deal();
    LOBA_PR_Resultado.Foto depois = LOBA_PR_Resultado.fotografar(deal.Id);

    List<String> report = LOBA_PR_Resultado.relatar(antes, depois, null);

    Assert.isFalse(
      String.join(report, ' ').contains(System.Label.LOBA_PR_Resultado_SemValor)
    );
    Assert.isTrue(report.isEmpty(), String.join(report, ' | '));
  }

  @IsTest
  static void shouldGiveTheSameReportAsRelatar_WhenUsingTheConvenience() {
    Opportunity deal = deal();
    LOBA_PR_Resultado.Foto antes = LOBA_PR_Resultado.fotografar(deal.Id);
    Quote proposal = LOBA_PR_TestData.createQuote(deal.Id, 'Conveniencia');

    List<String> viaConvenience = LOBA_PR_Resultado.relatarDepois(
      antes,
      deal.Id,
      proposal.Id
    );

    Assert.areEqual(
      LOBA_PR_Resultado.relatar(
        antes,
        LOBA_PR_Resultado.fotografar(deal.Id),
        proposal.Id
      ),
      viaConvenience
    );
    Assert.areEqual(2, viaConvenience.size());
  }

  @IsTest
  static void shouldGiveTheStamps_WhenAskedForAQuoteOrTheDeal() {
    Opportunity deal = deal();
    Quote proposal = LOBA_PR_TestData.createQuote(deal.Id, 'Carimbo');
    LOBA_PR_Resultado.Foto foto = LOBA_PR_Resultado.fotografar(deal.Id);

    Assert.areEqual(
      quote(proposal.Id).SystemModstamp,
      LOBA_PR_Resultado.carimboProposta(foto, proposal.Id)
    );
    Assert.areEqual(
      [SELECT SystemModstamp FROM Opportunity WHERE Id = :deal.Id]
      .SystemModstamp,
      LOBA_PR_Resultado.carimboNegocio(foto)
    );
    Assert.isNull(
      LOBA_PR_Resultado.carimboProposta(foto, '0Q0000000000001AAA')
    );
    Assert.isNull(LOBA_PR_Resultado.carimboProposta(null, proposal.Id));
    Assert.isNull(LOBA_PR_Resultado.carimboNegocio(null));
  }

  // ─── Helpers ──────────────────────────────────────────────────────────

  private static Opportunity deal() {
    return [
      SELECT Id, StageName, Amount, CloseDate
      FROM Opportunity
      WHERE Name = 'Negocio Resultado'
    ];
  }

  private static PricebookEntry entry() {
    return [
      SELECT Id, UnitPrice
      FROM PricebookEntry
      WHERE
        Product2.Name = 'Produto Resultado'
        AND Pricebook2Id = :Test.getStandardPricebookId()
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
