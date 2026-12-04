/**
 * Tests of LOBA_PR_Pdf, generating («gerar»): what stops it and what happens. The platform's render throws inside a test
 * (docs/produto/propostas-escrita.md, row 21), so a test replaces it with a seam (LOBA_PR_Pdf.desenhador) that gives bytes,
 * throws or returns nothing; the real render is exercised only for the failure the platform gives inside a test. The
 * package ships no page, so a test also says whether the configured page exists (LOBA_PR_Pdf.pageExists). Showing is in
 * LOBA_PR_PdfTest.
 */
@IsTest
private class LOBA_PR_PdfGerarTest {
  private static final String PAGE = 'LOBA_Pagina_De_Teste';

  /** A render that gives a few bytes, and remembers what it was asked. */
  private class Bytes implements LOBA_PR_Pdf.Desenhador {
    String askedPage;
    Id askedQuote;

    public Blob pdf(String page, Id quoteId) {
      askedPage = page;
      askedQuote = quoteId;
      return Blob.valueOf('%PDF-teste');
    }
  }

  /** A render the platform refuses. */
  private class Fails implements LOBA_PR_Pdf.Desenhador {
    public Blob pdf(String page, Id quoteId) {
      throw new VisualforceException('A página falhou ao desenhar');
    }
  }

  /** A render that gives nothing. */
  private class Empty implements LOBA_PR_Pdf.Desenhador {
    public Blob pdf(String page, Id quoteId) {
      return null;
    }
  }

  /** A render that gives bytes while the proposal is deleted, so the insert that follows is refused. */
  private class DeletesTheProposal implements LOBA_PR_Pdf.Desenhador {
    public Blob pdf(String page, Id quoteId) {
      delete new Quote(Id = quoteId);
      return Blob.valueOf('%PDF-teste');
    }
  }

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

  // ─── Generate: what stops it ─────────────────────────────────────────

  @IsTest
  static void shouldRefuse_WhenTheOrgNamesNoPage() {
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);
    LOBA_PR_Pdf.desenhador = new Bytes();

    LOBA_PR_Pdf.Response response = run(String.valueOf(presented.Id), 'gerar');

    Assert.isFalse(response.sucesso);
    Assert.areEqual(System.Label.LOBA_PR_Pdf_SemPagina, response.erro);
    Assert.areEqual(0, documents(presented.Id));
  }

  @IsTest
  static void shouldRefuse_WhenThePageDoesNotExist() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_PDF_PAGE, PAGE);
    LOBA_PR_Pdf.pageExists = false;
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);
    LOBA_PR_Pdf.desenhador = new Bytes();

    LOBA_PR_Pdf.Response response = run(String.valueOf(presented.Id), 'gerar');

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Pdf_PaginaInexistente,
        new List<String>{ PAGE }
      ),
      response.erro
    );
    Assert.areEqual(0, documents(presented.Id));
  }

  @IsTest
  static void shouldAskTheOrgForThePage_WhenNoTestSaysIfItExists() {
    // The package ships no page and an empty org has none: the real lookup answers «does not exist».
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_PDF_PAGE, PAGE);
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);

    LOBA_PR_Pdf.Response response = run(String.valueOf(presented.Id), 'gerar');

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Pdf_PaginaInexistente,
        new List<String>{ PAGE }
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldRefuse_WhenTheStatusHasNoPdfYet() {
    withPage();
    Quote draft = quote(null);
    LOBA_PR_Pdf.desenhador = new Bytes();

    LOBA_PR_Pdf.Response response = run(String.valueOf(draft.Id), 'gerar');

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Pdf_EstadoSemPdf,
        new List<String>{
          draft.QuoteNumber,
          LOBA_PR_EstadoPropostaTestHelp.label(draft.Status)
        }
      ),
      response.erro
    );
    Assert.areEqual(0, documents(draft.Id));
  }

  @IsTest
  static void shouldNotMakeASecondDocument_WhenTheLatestStillMatches() {
    withPage();
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);
    QuoteDocument existing = addDocument(presented.Id);
    Bytes render = new Bytes();
    LOBA_PR_Pdf.desenhador = render;

    LOBA_PR_Pdf.Response response = run(String.valueOf(presented.Id), 'gerar');

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isFalse(response.gerado);
    Assert.areEqual(String.valueOf(existing.Id), response.documentoId);
    Assert.isNull(render.askedQuote, 'Nothing was rendered');
    Assert.areEqual(1, documents(presented.Id));
    Assert.isTrue(
      response.resumo.startsWith(
        String.format(
          System.Label.LOBA_PR_Pdf_JaTem,
          new List<String>{ presented.QuoteNumber }
        )
      ),
      response.resumo
    );
  }

  // ─── Generate: when the latest no longer matches ─────────────────────

  /** A proposal with one line of 2 × 100, its PDF made then, and the line's quantity raised to 3 since. */
  private static Quote withOutdatedPdf(String statusRole) {
    Quote proposal = quote(statusRole);
    QuoteLineItem line = LOBA_PR_TestData.createLine(
      proposal.Id,
      'Forno Pdf Teste',
      2,
      100
    );
    addDocument(proposal.Id);
    update new QuoteLineItem(Id = line.Id, Quantity = 3);
    return proposal;
  }

  private static String warning(Quote proposal) {
    return String.format(
      System.Label.LOBA_PR_Pdf_Desatualizado,
      new List<String>{ proposal.QuoteNumber }
    );
  }

  @IsTest
  static void shouldCreateANewDocument_WhenTheLatestNoLongerMatchesTheProposal() {
    withPage();
    Quote presented = withOutdatedPdf(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);
    Id oldId = [SELECT Id FROM QuoteDocument WHERE QuoteId = :presented.Id].Id;
    Bytes render = new Bytes();
    LOBA_PR_Pdf.desenhador = render;

    LOBA_PR_Pdf.Response response = run(String.valueOf(presented.Id), 'gerar');

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(response.gerado);
    Assert.areEqual(presented.Id, render.askedQuote);
    Assert.areEqual(2, documents(presented.Id), 'The old one stays');
    QuoteDocument created = [
      SELECT Id, Name
      FROM QuoteDocument
      WHERE QuoteId = :presented.Id AND Id != :oldId
    ];
    Assert.areEqual(String.valueOf(created.Id), response.documentoId);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Pdf_GeradoNovo,
        new List<String>{ presented.QuoteNumber, created.Name }
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldRefuseAndWarn_WhenTheLatestNoLongerMatchesAndTheStatusHasNoPdf() {
    withPage();
    Quote draft = withOutdatedPdf(null);
    Bytes render = new Bytes();
    LOBA_PR_Pdf.desenhador = render;

    LOBA_PR_Pdf.Response response = run(String.valueOf(draft.Id), 'gerar');

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Pdf_DesatualizadoEstado,
        new List<String>{
          draft.QuoteNumber,
          LOBA_PR_EstadoPropostaTestHelp.label(draft.Status)
        }
      ),
      response.erro
    );
    Assert.isNull(render.askedQuote, 'Nothing was rendered');
    Assert.areEqual(1, documents(draft.Id));
  }

  @IsTest
  static void shouldWarnFirst_WhenTheLatestNoLongerMatchesAndTheRenderFails() {
    withPage();
    Quote presented = withOutdatedPdf(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);
    LOBA_PR_Pdf.desenhador = new Fails();

    LOBA_PR_Pdf.Response response = run(String.valueOf(presented.Id), 'gerar');

    Assert.isFalse(response.sucesso);
    Assert.isTrue(
      response.erro.startsWith(warning(presented) + ' '),
      response.erro
    );
    Assert.isTrue(
      response.erro.contains(
        String.format(
            System.Label.LOBA_PR_Pdf_NaoGerado,
            new List<String>{ presented.QuoteNumber, '' }
          )
          .substringBefore(': ')
      ),
      response.erro
    );
    Assert.areEqual(1, documents(presented.Id));
  }

  // ─── Generate: what happens ──────────────────────────────────────────

  @IsTest
  static void shouldCreateTheDocument_WhenEverythingAllowsIt() {
    withPage();
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);
    Bytes render = new Bytes();
    LOBA_PR_Pdf.desenhador = render;

    LOBA_PR_Pdf.Response response = run(String.valueOf(presented.Id), 'GERAR');

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(response.gerado);
    Assert.areEqual(PAGE, render.askedPage);
    Assert.areEqual(presented.Id, render.askedQuote);
    Assert.areEqual(1, documents(presented.Id));
    QuoteDocument created = [
      SELECT Id, Name, CreatedById
      FROM QuoteDocument
      WHERE QuoteId = :presented.Id
    ];
    Assert.areEqual(String.valueOf(created.Id), response.documentoId);
    Assert.areEqual(1, response.registos.size());
    Assert.areEqual(created.Id, response.registos[0].Id);
    Assert.areEqual(UserInfo.getUserId(), created.CreatedById);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Pdf_Gerado,
        new List<String>{ presented.QuoteNumber, created.Name }
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldCreateTheDocumentOfAnAcceptedProposal_WhenItsDealIsWon() {
    // Accepting often closes the deal; the PDF of an accepted proposal still has to be made.
    withPage();
    Quote accepted = quote(LOBA_AC_Config.QUOTE_STATUS_ACCEPTED);
    update new Opportunity(
      Id = accepted.OpportunityId,
      StageName = LOBA_AC_Config.get(LOBA_AC_Config.STAGE_WON)
    );
    LOBA_PR_Pdf.desenhador = new Bytes();

    LOBA_PR_Pdf.Response response = run(String.valueOf(accepted.Id), 'gerar');

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(response.gerado);
  }

  @IsTest
  static void shouldCreateTheDocumentInTheUsersName_WhenARepAsks() {
    withPage();
    User rep = LOBA_PR_TestData.createRep();
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);
    LOBA_PR_Pdf.desenhador = new Bytes();

    LOBA_PR_Pdf.Response response;
    System.runAs(rep) {
      response = run(String.valueOf(presented.Id), 'gerar');
    }

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.areEqual(
      rep.Id,
      [SELECT CreatedById FROM QuoteDocument WHERE QuoteId = :presented.Id]
      .CreatedById
    );
  }

  @IsTest
  static void shouldSayThePdfWasNotCreated_WhenTheRenderFails() {
    withPage();
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);
    LOBA_PR_Pdf.desenhador = new Fails();

    LOBA_PR_Pdf.Response response = run(String.valueOf(presented.Id), 'gerar');

    Assert.isFalse(response.sucesso);
    Assert.isFalse(response.gerado);
    Assert.isNull(response.documentoId);
    Assert.isTrue(
      response.erro.startsWith(
        String.format(
          System.Label.LOBA_PR_Pdf_NaoGerado,
          new List<String>{
            presented.QuoteNumber,
            LOBA_PR_Erros.fromException(
              new VisualforceException('A página falhou ao desenhar')
            )
          }
        )
      ),
      response.erro
    );
    Assert.isTrue(
      response.erro.endsWith(
        String.format(
          System.Label.LOBA_PR_Pdf_AcessoPagina,
          new List<String>{ PAGE }
        )
      ),
      'It says the page needs the user\'s access: ' + response.erro
    );
    Assert.areEqual(0, documents(presented.Id));
  }

  @IsTest
  static void shouldSayThePdfWasNotCreated_WhenThePlatformsRenderThrowsInATest() {
    // No seam: the platform's own render, which throws inside a test. It proves the real render is called and its failure told.
    withPage();
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);

    LOBA_PR_Pdf.Response response = run(String.valueOf(presented.Id), 'gerar');

    Assert.isFalse(response.sucesso);
    Assert.isTrue(
      response.erro.startsWith(
        String.format(
            System.Label.LOBA_PR_Pdf_NaoGerado,
            new List<String>{ presented.QuoteNumber, '' }
          )
          .substringBefore(': ')
      ),
      response.erro
    );
    Assert.areEqual(0, documents(presented.Id));
  }

  @IsTest
  static void shouldSayThePdfWasNotCreated_WhenTheRenderIsEmpty() {
    withPage();
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);
    LOBA_PR_Pdf.desenhador = new Empty();

    LOBA_PR_Pdf.Response response = run(String.valueOf(presented.Id), 'gerar');

    Assert.isFalse(response.sucesso);
    Assert.isTrue(
      response.erro.contains(System.Label.LOBA_PR_Pdf_Vazio),
      response.erro
    );
    Assert.areEqual(0, documents(presented.Id));
  }

  @IsTest
  static void shouldSayThePdfWasNotCreated_WhenTheOrgRefusesTheDocument() {
    withPage();
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);
    LOBA_PR_Pdf.desenhador = new DeletesTheProposal();

    LOBA_PR_Pdf.Response response = run(String.valueOf(presented.Id), 'gerar');

    Assert.isFalse(response.sucesso);
    Assert.isFalse(response.gerado);
    Assert.isTrue(
      response.erro.startsWith(
        String.format(
            System.Label.LOBA_PR_Pdf_NaoGerado,
            new List<String>{ presented.QuoteNumber, '' }
          )
          .substringBefore(': ')
      ),
      response.erro
    );
    Assert.isFalse(
      response.erro.contains(PAGE),
      'The page is not blamed for an insert that failed'
    );
  }
}
