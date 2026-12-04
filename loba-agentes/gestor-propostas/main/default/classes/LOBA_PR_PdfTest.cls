/**
 * Tests of LOBA_PR_Pdf: showing a proposal's documents and generating one when there is none. The platform's render
 * throws inside a test (docs/produto/propostas-escrita.md, row 21), so a test replaces it with a seam
 * (LOBA_PR_Pdf.desenhador) that gives bytes, throws or returns nothing; the real render is exercised only for the failure
 * the platform gives inside a test. The package ships no page, so a test also says whether the configured page exists
 * (LOBA_PR_Pdf.pageExists). Standard objects only: a proposal on the standard price book.
 */
@IsTest
private class LOBA_PR_PdfTest {
  private static final String PAGE = 'LOBA_Pagina_De_Teste';

  @TestSetup
  static void makeData() {
    LOBA_PR_EstadoPropostaTestHelp.setup();
  }

  private static Quote quote(String statusRole) {
    return LOBA_PR_EstadoPropostaTestHelp.quote(
      LOBA_PR_EstadoPropostaTestHelp.DEAL,
      'Proposta Pdf',
      statusRole == null ? null : LOBA_AC_Config.get(statusRole)
    );
  }

  private static void withPage() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_PDF_PAGE, PAGE);
    LOBA_PR_Pdf.pageExists = true;
  }

  private static LOBA_PR_Pdf.Response run(String proposta, String modo) {
    LOBA_PR_Pdf.Request request = new LOBA_PR_Pdf.Request();
    request.proposta = proposta;
    request.modo = modo;
    return LOBA_PR_Pdf.tratar(new List<LOBA_PR_Pdf.Request>{ request }).get(0);
  }

  private static QuoteDocument addDocument(Id quoteId) {
    QuoteDocument document = new QuoteDocument(
      QuoteId = quoteId,
      Document = Blob.valueOf('%PDF-antigo')
    );
    insert document;
    return document;
  }

  private static Integer documents(Id quoteId) {
    return [SELECT COUNT() FROM QuoteDocument WHERE QuoteId = :quoteId];
  }

  // ─── Show ────────────────────────────────────────────────────────────

  @IsTest
  static void shouldShowTheLatestDocumentAsTheCard_WhenTheProposalHasSome() {
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);
    addDocument(presented.Id);
    QuoteDocument latest = addDocument(presented.Id);

    LOBA_PR_Pdf.Response response = run(String.valueOf(presented.Id), null);

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isFalse(response.gerado);
    Assert.areEqual(String.valueOf(latest.Id), response.documentoId);
    Assert.areEqual(1, response.registos.size());
    Assert.areEqual(latest.Id, response.registos[0].Id);
    Assert.areEqual(String.valueOf(presented.Id), response.propostaId);
    Assert.areEqual(presented.QuoteNumber, response.propostaNumero);
    Assert.isTrue(
      response.resumo.startsWith(
        String.format(
          System.Label.LOBA_PR_Pdf_Atual,
          new List<String>{
            presented.QuoteNumber,
            response.registos[0].Name,
            LOBA_AC_OpportunityContextFormatter.formatDate(Date.today())
          }
        )
      ),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains(
        String.format(System.Label.LOBA_PR_Pdf_Outros, new List<String>{ '1' })
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldNotMentionOthers_WhenTheProposalHasOneDocument() {
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);
    addDocument(presented.Id);

    LOBA_PR_Pdf.Response response = run(
      String.valueOf(presented.Id),
      'mostrar'
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isFalse(
      response.resumo.contains(
        System.Label.LOBA_PR_Pdf_Outros.substringBefore('{0}')
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldShowTheDocument_WhenTheStatusIsNoLongerOneWithAPdf() {
    // A document that exists is shown whatever the status says.
    Quote draft = quote(null);
    addDocument(draft.Id);

    LOBA_PR_Pdf.Response response = run(String.valueOf(draft.Id), null);

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isNotNull(response.documentoId);
  }

  @IsTest
  static void shouldSayWhatComesFirst_WhenTheStatusHasNoPdfYet() {
    withPage();
    Quote draft = quote(null);

    LOBA_PR_Pdf.Response response = run(String.valueOf(draft.Id), null);

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isNull(response.documentoId);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Pdf_EstadoSemPdf,
        new List<String>{
          draft.QuoteNumber,
          LOBA_PR_EstadoPropostaTestHelp.label(draft.Status)
        }
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldSayItMayStillBeGenerating_WhenItChangedAMomentAgo() {
    withPage();
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);

    LOBA_PR_Pdf.Response response = run(String.valueOf(presented.Id), null);

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Pdf_AindaAGerar,
        new List<String>{ presented.QuoteNumber }
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldOfferToGenerate_WhenThereIsNoneAndTheOrgHasAPage() {
    withPage();
    LOBA_PR_Pdf.recentMinutes = -1;
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);

    LOBA_PR_Pdf.Response response = run(String.valueOf(presented.Id), null);

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Pdf_SemPdfPodesGerar,
        new List<String>{ presented.QuoteNumber }
      ),
      response.resumo
    );
    Assert.areEqual(0, documents(presented.Id), 'Showing writes nothing');
  }

  @IsTest
  static void shouldOnlySayThereIsNone_WhenTheOrgHasNoPage() {
    LOBA_PR_Pdf.recentMinutes = -1;
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);

    LOBA_PR_Pdf.Response response = run(String.valueOf(presented.Id), null);

    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Pdf_SemPdf,
        new List<String>{ presented.QuoteNumber }
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldOnlySayThereIsNone_WhenTheConfiguredPageDoesNotExist() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_PDF_PAGE, PAGE);
    LOBA_PR_Pdf.pageExists = false;
    LOBA_PR_Pdf.recentMinutes = -1;
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);

    LOBA_PR_Pdf.Response response = run(String.valueOf(presented.Id), null);

    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Pdf_SemPdf,
        new List<String>{ presented.QuoteNumber }
      ),
      response.resumo
    );
  }

  // ─── The request itself ──────────────────────────────────────────────

  @IsTest
  static void shouldRefuse_WhenTheModeIsUnknown() {
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);

    LOBA_PR_Pdf.Response response = run(String.valueOf(presented.Id), 'enviar');

    Assert.isFalse(response.sucesso);
    Assert.areEqual(System.Label.LOBA_PR_Pdf_ModoInvalido, response.erro);
  }

  @IsTest
  static void shouldGiveCandidates_WhenTheWordsFitSeveralDeals() {
    Account client = [SELECT Id FROM Account LIMIT 1];
    for (
      String name : new List<String>{ 'Negocio Pdfc Um', 'Negocio Pdfc Dois' }
    ) {
      LOBA_PR_TestData.createQuote(
        LOBA_PR_TestData.createDeal(client.Id, name).Id,
        'Proposta ' + name
      );
    }

    LOBA_PR_Pdf.Response response = run('Negocio Pdfc', null);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_PropostaLeitura.ERROR_SEVERAL, response.erro);
    Assert.isTrue(
      response.candidatos.contains('Negocio Pdfc Um'),
      response.candidatos
    );
  }

  @IsTest
  static void shouldUseTheOpenRecord_WhenNoProposalIsSaid() {
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);
    addDocument(presented.Id);
    LOBA_PR_Pdf.Request request = new LOBA_PR_Pdf.Request();
    request.registoAberto = String.valueOf(presented.Id);

    LOBA_PR_Pdf.Response response = LOBA_PR_Pdf.tratar(
        new List<LOBA_PR_Pdf.Request>{ request }
      )
      .get(0);

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.areEqual(String.valueOf(presented.Id), response.propostaId);
  }

  @IsTest
  static void shouldRefuseTheSecondRequest_WhenTwoComeInOneCall() {
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);
    addDocument(presented.Id);
    LOBA_PR_Pdf.Request one = new LOBA_PR_Pdf.Request();
    one.proposta = String.valueOf(presented.Id);

    List<LOBA_PR_Pdf.Response> responses = LOBA_PR_Pdf.tratar(
      new List<LOBA_PR_Pdf.Request>{ one, one }
    );

    Assert.areEqual(2, responses.size());
    Assert.isTrue(responses[0].sucesso, '' + responses[0].erro);
    Assert.isFalse(responses[1].sucesso);
    Assert.areEqual(System.Label.LOBA_PR_Geral_UmaDeCadaVez, responses[1].erro);
  }
}
