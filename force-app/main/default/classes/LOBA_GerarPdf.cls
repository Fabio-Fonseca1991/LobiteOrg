/**
 * Agent action "LOBA Gerar PDF" (Passo 7): saves the quote as a PDF from Fábio's quote template «LOBA Proposta»
 * (LOBA_Regra_Proposta__mdt.Padrao) in its Quote PDFs, as the standard Create PDF → Save to Quote does. Only for a
 * quote the rep validated and, when it needs his manager, that was approved. Rendering the template counts as a
 * callout, so every PDF is rendered before the one write. The rep sends the PDF himself: the agent never emails it.
 */
public with sharing class LOBA_GerarPdf {
  public static final String ERROR_NOT_VALIDATED = 'Valida a proposta antes de gerar o PDF.';
  public static final String ERROR_NOT_APPROVED = 'Esta proposta precisa da aprovação do teu gestor antes do PDF.';
  public static final String ERROR_NO_TEMPLATE = 'Falta o modelo de PDF da LOBA (LOBA_Regra_Proposta__mdt.Padrao): fala com o administrador.';
  public static final String ERROR_BAD_TEMPLATE = 'O Id do modelo de PDF não é de um modelo de proposta (LOBA Regra Proposta · Padrão): fala com o administrador.';
  public static final String ERROR_RENDER = 'Não foi possível gerar o PDF com o modelo da LOBA: fala com o administrador (o modelo pode ter sido apagado ou recriado).';
  private static final String VIEWER = '/quote/quoteTemplateDataViewer.apexp';
  private static final String QUEUE = 'fila';
  /** Quote templates' key prefix: the Id in the rules record is this org's (templates aren't metadata). */
  private static final String TEMPLATE_PREFIX = '0EH';
  /** Tests can't render a page; this makes the render fail as a deleted template would. */
  @TestVisible
  private static Boolean renderFails = false;

  /** The render failed. */
  public class RenderException extends Exception {
  }

  /** The button's PDFs, rendered and saved outside the Lightning session that clicked (the checks already ran). */
  public class EmFila implements Queueable, Database.AllowsCallouts {
    private final List<Id> quoteIds;
    private final String template;

    /**
     * @param quoteIds Quotes already checked
     * @param template Quote template Id
     */
    public EmFila(List<Id> quoteIds, String template) {
      this.quoteIds = quoteIds;
      this.template = template;
    }

    /**
     * Renders every PDF, then saves them in one write.
     * @param context Queueable context
     */
    public void execute(QueueableContext context) {
      List<QuoteDocument> docs = new List<QuoteDocument>();
      for (Id quoteId : quoteIds) {
        docs.add(
          new QuoteDocument(
            QuoteId = quoteId,
            Document = render(quoteId, template)
          )
        );
      }
      Database.insert(docs, false, AccessLevel.USER_MODE);
    }
  }

  /** The quote. */
  public class Request {
    @InvocableVariable(
      label='Proposta'
      description='Id ou número da proposta, ou a oportunidade'
      required=true
    )
    public String proposta;
    @InvocableVariable(
      label='Modo'
      description='fila: confere já e gera o PDF em segundo plano (o botão da Quote, numa sessão Lightning onde a página do modelo não se desenha); vazio: gera já'
    )
    public String modo;
  }

  /** What was saved, or why not. */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso = false;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(label='Resumo')
    public String resumo;
    @InvocableVariable(label='Id do PDF')
    public Id documentoId;
  }

  /**
   * Saves each quote's PDF.
   * @param requests Quotes
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA Gerar PDF'
    description='Guarda o PDF da proposta, com o modelo LOBA Proposta, nos PDFs da proposta. Só para uma proposta validada e, quando precisa, aprovada pelo gestor. Não envia nada ao cliente.'
    category='LOBA'
  )
  public static List<Response> gerar(List<Request> requests) {
    String template = LOBA_RegrasProposta.get().modeloPdf;
    List<Response> responses = new List<Response>();
    Map<Integer, Quote> ready = new Map<Integer, Quote>();
    Map<Integer, Blob> pdfs = new Map<Integer, Blob>();
    Map<Id, Quote> queued = new Map<Id, Quote>();
    List<String> terms = new List<String>();
    for (Request request : requests) {
      terms.add(request.proposta);
    }
    List<LOBA_PropostaPesquisa.Encontrada> found = LOBA_PropostaPesquisa.findAll(
      terms
    );
    for (Integer i = 0; i < requests.size(); i++) {
      Response response = new Response();
      responses.add(response);
      Quote q = found[i].proposta;
      if (q == null) {
        response.erro = found[i].erro;
      } else if (String.isBlank(template)) {
        response.erro = ERROR_NO_TEMPLATE;
      } else if (!isTemplateId(template)) {
        response.erro = ERROR_BAD_TEMPLATE;
      } else if (q.LOBA_Validada__c != true) {
        response.erro = ERROR_NOT_VALIDATED;
      } else if (
        q.LOBA_Precisa_Aprovacao__c == true &&
        q.LOBA_Aprovada__c != true
      ) {
        response.erro = ERROR_NOT_APPROVED;
      } else if (LOBA_Pesquisa.plain(requests[i].modo) == QUEUE) {
        // The Quote button runs in the rep's Lightning session, where the template page renders blank: the job
        // renders it in its own context and saves it as the rep.
        queued.put(q.Id, q);
        response.sucesso = true;
        response.resumo =
          'A gerar o PDF da proposta nº ' +
          q.QuoteNumber +
          ': aparece nos PDFs da proposta dentro de alguns segundos (atualiza a página).';
      } else {
        // Callouts first: no rendering may follow a write in the same transaction.
        try {
          pdfs.put(i, render(q.Id, template));
          ready.put(i, q);
        } catch (Exception e) {
          response.erro = ERROR_RENDER;
        }
      }
    }
    if (!queued.isEmpty()) {
      System.enqueueJob(new EmFila(new List<Id>(queued.keySet()), template));
    }
    List<Integer> at = new List<Integer>(ready.keySet());
    List<QuoteDocument> docs = new List<QuoteDocument>();
    for (Integer i : at) {
      docs.add(
        new QuoteDocument(QuoteId = ready.get(i).Id, Document = pdfs.get(i))
      );
    }
    List<Database.SaveResult> results = Database.insert(
      docs,
      false,
      AccessLevel.USER_MODE
    );
    for (Integer k = 0; k < at.size(); k++) {
      Response response = responses[at[k]];
      if (results[k].isSuccess()) {
        response.sucesso = true;
        response.documentoId = results[k].getId();
        response.resumo =
          'PDF da proposta nº ' +
          ready.get(at[k]).QuoteNumber +
          ' guardado nos PDFs da proposta, para o enviares ao cliente.';
      } else {
        response.erro = results[k].getErrors()[0].getMessage();
      }
    }
    return responses;
  }

  private static Boolean isTemplateId(String template) {
    String id = template.trim();
    return id.startsWith(TEMPLATE_PREFIX) &&
      (id.length() == 15 ||
      id.length() == 18);
  }

  /** The template's PDF of the quote; tests can't render a page, so they get a fixed blob. */
  private static Blob render(Id quoteId, String template) {
    if (renderFails) {
      throw new RenderException('Falha simulada nos testes.');
    }
    PageReference page = new PageReference(VIEWER);
    page.getParameters().put('id', quoteId);
    page.getParameters().put('summlid', template);
    return Test.isRunningTest()
      ? Blob.valueOf('PDF de teste')
      : page.getContentAsPDF();
  }
}
