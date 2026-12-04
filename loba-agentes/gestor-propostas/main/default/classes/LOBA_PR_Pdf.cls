/**
 * Agent action "LOBA PDF da proposta": shows a proposal's PDF, or generates it when the org has none or the latest no
 * longer matches the proposal. The user asked for exactly this, so there is no preview and no token. It never sends
 * anything to anyone.
 *
 * Out of date: the latest PDF no longer says what the proposal says when its total (QuoteDocument.GrandTotal, which the
 * platform keeps from the moment the document was made) differs from the proposal's now, or when a line changed after
 * the document was made (a change of text alone leaves the total and the proposal's own date as they were). A change of
 * status, owner or dates alone does not make it out of date: presenting or accepting a proposal is not a reason for a new
 * PDF.
 *
 * Show («mostrar», the default): the proposal's documents (QuoteDocument, newest first, read as the user): the latest as
 * the record card, a line with its name and date and how many others there are; when it is out of date, a warning not to
 * send it and, when a new one can be generated, the offer. With none: when the proposal's status is one that has a PDF
 * (LOBA_AC_Config.PDF_STATUSES) and it changed less than five minutes ago, the organisation's own automation may still be
 * generating it and the answer says so; otherwise it says there is none and, when the org names a page and the status
 * allows it, that it can be generated; when the status has no PDF yet, it says what comes first.
 *
 * Generate («gerar»): only when the org names a page (LOBA_AC_Config.QUOTE_PDF_PAGE), the page exists, the status is in
 * PDF_STATUSES and the proposal has no document or its latest is out of date (it never makes a second copy of a PDF that
 * still matches: it shows the one there is). The page is rendered for the quote before anything is written, and the
 * QuoteDocument is inserted as the user; an older document stays, as the history of what was sent. A closed deal does not
 * stop it: an accepted proposal belongs to a won deal and still has its PDF. A failure to render or to insert is answered
 * in the org's words (LOBA_PR_Erros), says that the PDF was not created and, for the render, that the page needs the
 * user's access; when the latest is out of date, the answer starts with the warning not to send it.
 *
 * Inside a test the platform's render throws (docs/produto/propostas-escrita.md, row 21), so the render goes through a
 * replaceable seam, desenhador.
 *
 * @example
 * "Mostra-me o PDF da proposta da Frota Norte" → modo mostrar, proposta "Frota Norte"
 * "Faz o PDF" (on a proposal's page) → modo gerar, registoAberto = the page's record Id
 */
public with sharing class LOBA_PR_Pdf {
  public static final String MODE_SHOW = 'mostrar';
  public static final String MODE_GENERATE = 'gerar';
  private static final Integer MAX_DOCUMENTS = 50;

  /** What the user asked for. */
  public class Request {
    @InvocableVariable(
      label='Proposta'
      description='O número da proposta, o nome da oportunidade ou do cliente, ou o Id da proposta, da oportunidade ou da conta; vazio quando o comercial tem a proposta aberta no ecrã'
    )
    public String proposta;
    @InvocableVariable(
      label='Registo aberto'
      description='O Id do registo aberto no ecrã do comercial (proposta, oportunidade ou conta), quando existe; usado quando «proposta» está vazia ou não encontra nada'
    )
    public String registoAberto;
    @InvocableVariable(
      label='Modo'
      description='«mostrar» (o valor por omissão) mostra o PDF que a proposta já tem e avisa quando já não corresponde à proposta; «gerar» cria-o a partir da página da organização quando a proposta ainda não tem nenhum ou o mais recente já não corresponde'
    )
    public String modo;
  }

  /** The PDF shown or created, or why none. */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso = false;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(
      label='Candidatos'
      description='Quando as palavras servem a várias oportunidades: uma por linha, para o comercial escolher'
    )
    public String candidatos = '';
    @InvocableVariable(
      label='Resumo'
      description='O PDF que a proposta tem (nome e data, e se há mais), ou o que foi criado, ou porque não há PDF e o que fazer'
    )
    public String resumo;
    @InvocableVariable(label='Id da proposta')
    public String propostaId;
    @InvocableVariable(label='Número da proposta')
    public String propostaNumero;
    @InvocableVariable(label='Id do documento')
    public String documentoId;
    @InvocableVariable(
      label='Documento'
      description='O PDF mais recente da proposta, que o painel mostra como cartão'
    )
    public List<QuoteDocument> registos;
    @InvocableVariable(
      label='Gerado'
      description='Verdadeiro quando esta chamada criou o PDF'
    )
    public Boolean gerado = false;
  }

  /** The render, replaceable by a test. */
  public interface Desenhador {
    /**
     * @param page The name of the Visualforce page
     * @param quoteId The proposal the page is rendered for
     * @return The PDF's bytes
     */
    Blob pdf(String page, Id quoteId);
  }

  /** A test sets it to take the place of the platform's render; null in production. */
  @TestVisible
  private static Desenhador desenhador;
  /**
   * A test sets it to say whether the configured page exists (the package ships no page, so an empty org has none);
   * null in production, which asks the org.
   */
  @TestVisible
  private static Boolean pageExists;
  /** How long after a change a missing PDF may still be on its way, in minutes. */
  @TestVisible
  private static Integer recentMinutes = 5;

  /**
   * Shows or generates the PDF of each proposal asked for (one per call).
   * @param requests The requests; a second one in the same call is refused
   * @return One response per request, in order
   */
  @InvocableMethod(
    label='LOBA PDF da proposta'
    description='Mostra o PDF de uma proposta, ou gera-o a partir da página da organização quando a proposta ainda não tem nenhum ou o mais recente já não corresponde ao total ou às linhas (só numa proposta apresentada ou aceite). Nunca envia nada ao cliente.'
    category='LOBA'
  )
  public static List<Response> tratar(List<Request> requests) {
    List<Response> responses = new List<Response>();
    for (Integer i = 0; i < requests.size(); i++) {
      if (i > 0) {
        Response extra = new Response();
        extra.erro = System.Label.LOBA_PR_Geral_UmaDeCadaVez;
        responses.add(extra);
      } else {
        responses.add(layout(handle(requests[0])));
      }
    }
    return responses;
  }

  /** The answer's lines as the host's panel needs them (LOBA_PR_Texto). */
  private static Response layout(Response response) {
    response.resumo = LOBA_PR_Texto.paraPainel(response.resumo, false);
    return response;
  }

  private static Response handle(Request request) {
    Response response = new Response();
    String mode = String.isBlank(request.modo)
      ? MODE_SHOW
      : request.modo.trim().toLowerCase();
    if (mode != MODE_SHOW && mode != MODE_GENERATE) {
      response.erro = System.Label.LOBA_PR_Pdf_ModoInvalido;
      return response;
    }
    LOBA_PR_PropostaLeitura.Encontrada found = LOBA_PR_PropostaLeitura.find(
      request.proposta,
      LOBA_AC_Pesquisa.recordId(request.registoAberto)
    );
    if (found.proposta == null) {
      response.erro = found.erro;
      response.candidatos = found.candidatos;
      return response;
    }
    Quote proposal = found.proposta;
    response.propostaId = String.valueOf(proposal.Id);
    response.propostaNumero = proposal.QuoteNumber;
    List<QuoteDocument> documents = documentsOf(proposal.Id);
    if (!documents.isEmpty()) {
      Boolean outdated = isOutdated(proposal, documents[0]);
      if (outdated && mode == MODE_GENERATE) {
        return generate(response, proposal, true);
      }
      return show(
        response,
        proposal,
        documents,
        mode == MODE_GENERATE,
        outdated
      );
    }
    return mode == MODE_SHOW
      ? none(response, proposal)
      : generate(response, proposal, false);
  }

  // ─── Show ────────────────────────────────────────────────────────────

  /**
   * The latest document as the card. Asked to generate, it says why it made no other (the latest still matches); when
   * the latest is out of date (only when asked to show), it warns not to send it and offers a new one when it can.
   */
  private static Response show(
    Response response,
    Quote proposal,
    List<QuoteDocument> documents,
    Boolean askedToGenerate,
    Boolean outdated
  ) {
    QuoteDocument latest = documents[0];
    List<String> sentences = new List<String>();
    if (askedToGenerate) {
      sentences.add(
        String.format(
          System.Label.LOBA_PR_Pdf_JaTem,
          new List<String>{ proposal.QuoteNumber }
        )
      );
    }
    sentences.add(
      String.format(
        System.Label.LOBA_PR_Pdf_Atual,
        new List<String>{
          proposal.QuoteNumber,
          latest.Name,
          LOBA_AC_OpportunityContextFormatter.formatDate(
            LOBA_AC_DataHora.localDay(latest.CreatedDate)
          )
        }
      )
    );
    if (outdated) {
      sentences.add(outdatedWarning(proposal));
      if (pageError() == null && hasPdfStatus(proposal)) {
        sentences.add(System.Label.LOBA_PR_Pdf_PossoGerarNovo);
      }
    }
    if (documents.size() > 1) {
      sentences.add(
        String.format(
          System.Label.LOBA_PR_Pdf_Outros,
          new List<String>{ String.valueOf(documents.size() - 1) }
        )
      );
    }
    return done(response, sentences, latest, false);
  }

  /** There is no PDF and the user only asked to see it: what the state of the proposal says about it. */
  private static Response none(Response response, Quote proposal) {
    List<String> numbers = new List<String>{ proposal.QuoteNumber };
    response.sucesso = true;
    if (!hasPdfStatus(proposal)) {
      response.resumo = String.format(
        System.Label.LOBA_PR_Pdf_EstadoSemPdf,
        new List<String>{
          proposal.QuoteNumber,
          LOBA_AC_PicklistLabels.labelOf(Quote.Status, proposal.Status)
        }
      );
    } else if (changedRecently(proposal.Id)) {
      response.resumo = String.format(
        System.Label.LOBA_PR_Pdf_AindaAGerar,
        numbers
      );
    } else if (pageError() == null) {
      response.resumo = String.format(
        System.Label.LOBA_PR_Pdf_SemPdfPodesGerar,
        numbers
      );
    } else {
      response.resumo = String.format(System.Label.LOBA_PR_Pdf_SemPdf, numbers);
    }
    return response;
  }

  // ─── Generate ────────────────────────────────────────────────────────

  /**
   * Generates the proposal's PDF. Replacing: the proposal has documents but the latest is out of date, so every refusal
   * starts with the warning not to send it, and the answer says why there is a new one.
   */
  private static Response generate(
    Response response,
    Quote proposal,
    Boolean replacing
  ) {
    String warning = replacing ? outdatedWarning(proposal) + ' ' : '';
    String pageProblem = pageError();
    if (pageProblem != null) {
      response.erro = warning + pageProblem;
      return response;
    }
    if (!hasPdfStatus(proposal)) {
      response.erro = String.format(
        replacing
          ? System.Label.LOBA_PR_Pdf_DesatualizadoEstado
          : System.Label.LOBA_PR_Pdf_EstadoSemPdf,
        new List<String>{
          proposal.QuoteNumber,
          LOBA_AC_PicklistLabels.labelOf(Quote.Status, proposal.Status)
        }
      );
      return response;
    }
    String page = LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_PDF_PAGE).trim();
    // Everything that can fail by itself comes before the first write: the render, then the insert.
    Blob pdf;
    try {
      pdf = (desenhador ?? new PlatformRender()).pdf(page, proposal.Id);
    } catch (Exception e) {
      return notCreated(
        response,
        proposal,
        LOBA_PR_Erros.fromException(e),
        page,
        warning
      );
    }
    if (pdf == null || pdf.size() == 0) {
      return notCreated(
        response,
        proposal,
        System.Label.LOBA_PR_Pdf_Vazio,
        page,
        warning
      );
    }
    try {
      insert as user new QuoteDocument(QuoteId = proposal.Id, Document = pdf);
    } catch (Exception e) {
      return notCreated(
        response,
        proposal,
        LOBA_PR_Erros.fromException(e),
        null,
        warning
      );
    }
    List<QuoteDocument> documents = documentsOf(proposal.Id);
    if (documents.isEmpty()) {
      return notCreated(
        response,
        proposal,
        System.Label.LOBA_PR_Pdf_Vazio,
        null,
        warning
      );
    }
    return done(
      response,
      new List<String>{
        String.format(
          replacing
            ? System.Label.LOBA_PR_Pdf_GeradoNovo
            : System.Label.LOBA_PR_Pdf_Gerado,
          new List<String>{ proposal.QuoteNumber, documents[0].Name }
        )
      },
      documents[0],
      true
    );
  }

  /**
   * The PDF was not created: says so with the reason and, for a render, that the page needs the user's access; after the
   * warning when the latest PDF is out of date (blank otherwise).
   */
  private static Response notCreated(
    Response response,
    Quote proposal,
    String reason,
    String page,
    String warning
  ) {
    String sentence = String.format(
      System.Label.LOBA_PR_Pdf_NaoGerado,
      new List<String>{ proposal.QuoteNumber, reason }
    );
    response.erro =
      warning +
      (page == null
        ? sentence
        : sentence +
          ' ' +
          String.format(
            System.Label.LOBA_PR_Pdf_AcessoPagina,
            new List<String>{ page }
          ));
    return response;
  }

  /** The platform's render of a Visualforce page into a PDF. */
  private class PlatformRender implements Desenhador {
    public Blob pdf(String page, Id quoteId) {
      PageReference reference = new PageReference('/apex/' + page);
      reference.getParameters().put('id', String.valueOf(quoteId));
      return reference.getContentAsPDF();
    }
  }

  // ─── Rules ───────────────────────────────────────────────────────────

  /** Why the org cannot generate a PDF: no page named, or the page is not there; null when it can. */
  private static String pageError() {
    String page = (LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_PDF_PAGE) ?? '')
      .trim();
    if (page == '') {
      return System.Label.LOBA_PR_Pdf_SemPagina;
    }
    // Setup metadata, the same for everyone: read in system mode, as LOBA_AC_VerificarConfig does.
    Boolean exists = pageExists ??
      !([
          SELECT Id
          FROM ApexPage
          WHERE Name = :page AND NamespacePrefix = NULL
          WITH SYSTEM_MODE
          LIMIT 1
        ])
        .isEmpty();
    return !exists
      ? String.format(
          System.Label.LOBA_PR_Pdf_PaginaInexistente,
          new List<String>{ page }
        )
      : null;
  }

  private static Boolean hasPdfStatus(Quote proposal) {
    return LOBA_AC_Config.getList(LOBA_AC_Config.PDF_STATUSES)
      .contains(proposal.Status);
  }

  /**
   * The latest PDF no longer says what the proposal says: its total, kept by the platform from when it was made, differs
   * from the proposal's now, or a line changed after it was made. Status, owner and dates alone do not count. Lines the
   * user cannot read leave only the total to compare.
   */
  private static Boolean isOutdated(Quote proposal, QuoteDocument latest) {
    if (
      latest.GrandTotal != null &&
      proposal.GrandTotal != null &&
      latest.GrandTotal != proposal.GrandTotal
    ) {
      return true;
    }
    try {
      return [
        SELECT COUNT()
        FROM QuoteLineItem
        WHERE QuoteId = :proposal.Id AND LastModifiedDate > :latest.CreatedDate
        WITH USER_MODE
      ] > 0;
    } catch (QueryException e) {
      return false;
    }
  }

  private static String outdatedWarning(Quote proposal) {
    return String.format(
      System.Label.LOBA_PR_Pdf_Desatualizado,
      new List<String>{ proposal.QuoteNumber }
    );
  }

  /** The proposal changed in the last few minutes (a PDF the org generates may still be on its way). */
  private static Boolean changedRecently(Id quoteId) {
    List<Quote> rows = [
      SELECT SystemModstamp
      FROM Quote
      WHERE Id = :quoteId
      WITH USER_MODE
    ];
    return !rows.isEmpty() &&
      rows[0].SystemModstamp > Datetime.now().addMinutes(-recentMinutes);
  }

  private static List<QuoteDocument> documentsOf(Id quoteId) {
    return [
      SELECT Id, Name, CreatedDate, QuoteId, GrandTotal
      FROM QuoteDocument
      WHERE QuoteId = :quoteId
      WITH USER_MODE
      ORDER BY CreatedDate DESC, Id DESC
      LIMIT :MAX_DOCUMENTS
    ];
  }

  private static Response done(
    Response response,
    List<String> sentences,
    QuoteDocument latest,
    Boolean created
  ) {
    response.sucesso = true;
    response.resumo = String.join(sentences, '\n');
    response.documentoId = String.valueOf(latest.Id);
    response.registos = new List<QuoteDocument>{ latest };
    response.gerado = created;
    return response;
  }
}
