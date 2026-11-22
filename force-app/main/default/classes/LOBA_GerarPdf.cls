/**
 * Agent action "LOBA Gerar PDF" (Passo 7): saves the quote as a PDF in its Quote PDFs, as the standard Create PDF →
 * Save to Quote does, from the page LOBA_PropostaPdf (since 2026-10-29, instead of the quote template «LOBA
 * Proposta»: Fábio wanted a real company's document). Only for a quote the rep validated and, when it needs his
 * manager, that was approved. Rendering a page counts as a callout, so every PDF is rendered before the one write.
 * The rep sends the PDF himself: the agent never emails it. A PDF that fails is logged in LOBA_Falha_Tecnica__c
 * (operation PDF_PROPOSTA, the exception's type as the step); from the button, the rep also gets a bell notification.
 */
public with sharing class LOBA_GerarPdf {
  public static final String ERROR_NOT_VALIDATED = 'Valida a proposta antes de gerar o PDF.';
  public static final String ERROR_NOT_APPROVED = 'Esta proposta precisa da aprovação do teu gestor antes do PDF.';
  public static final String ERROR_RENDER = 'Não foi possível gerar o PDF da proposta: tenta outra vez ou fala com o administrador.';
  private static final String QUEUE = 'fila';
  /** Bell notification when a PDF from the button fails, after the rep was told it was on its way. */
  private static final String NOTIFICATION_TYPE = 'LOBA_Proposta_Pdf';
  private static final String COMPANY = 'Padrao';
  /** Tests can't render a page; these quotes' render fails. */
  @TestVisible
  private static Set<Id> renderFailsFor = new Set<Id>();

  /** The render failed. */
  public class RenderException extends Exception {
  }

  /** The button's PDFs, rendered and saved outside the Lightning session that clicked (the checks already ran). */
  public class EmFila implements Queueable, Database.AllowsCallouts {
    private final List<Id> quoteIds;

    /**
     * @param quoteIds Quotes already checked
     */
    public EmFila(List<Id> quoteIds) {
      this.quoteIds = quoteIds;
    }

    /**
     * Renders every PDF, then saves them in one write. A quote that fails doesn't stop the others: it is logged
     * for the administrator and the rep gets a bell notification, since the button told him the PDF was coming.
     * @param context Queueable context
     */
    public void execute(QueueableContext context) {
      // A quote deleted or no longer visible since the click would render as an empty proposal.
      Set<Id> readable = new Map<Id, Quote>(
          [SELECT Id FROM Quote WHERE Id IN :quoteIds WITH USER_MODE]
        )
        .keySet();
      List<QuoteDocument> docs = new List<QuoteDocument>();
      List<LOBA_FalhasTecnicas.Falha> failures = new List<LOBA_FalhasTecnicas.Falha>();
      for (Id quoteId : quoteIds) {
        try {
          if (!readable.contains(quoteId)) {
            throw new RenderException('Proposta não encontrada.');
          }
          docs.add(
            new QuoteDocument(QuoteId = quoteId, Document = render(quoteId))
          );
        } catch (Exception e) {
          failures.add(failure(quoteId, e));
        }
      }
      failures.addAll(
        saveFailures(docs, Database.insert(docs, false, AccessLevel.USER_MODE))
      );
      LOBA_FalhasTecnicas.registar(failures);
      notifyRep(failures);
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
      description='fila: confere já e gera o PDF em segundo plano (o botão da Quote, numa sessão Lightning onde a página do PDF não se desenha); vazio: gera já'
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
    description='Guarda o PDF da proposta nos PDFs da proposta. Só para uma proposta validada e, quando precisa, aprovada pelo gestor. Não envia nada ao cliente.'
    category='LOBA'
  )
  public static List<Response> gerar(List<Request> requests) {
    String off = LOBA_Capacidades.refusal(LOBA_Capacidades.PDF);
    if (off != null) {
      return refused(requests.size(), off);
    }
    List<Response> responses = new List<Response>();
    Map<Integer, Quote> ready = new Map<Integer, Quote>();
    Map<Integer, Blob> pdfs = new Map<Integer, Blob>();
    Map<Id, Quote> queued = new Map<Id, Quote>();
    List<LOBA_FalhasTecnicas.Falha> failures = new List<LOBA_FalhasTecnicas.Falha>();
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
      } else if (q.LOBA_Validada__c != true) {
        response.erro = ERROR_NOT_VALIDATED;
      } else if (
        q.LOBA_Precisa_Aprovacao__c == true &&
        q.LOBA_Aprovada__c != true
      ) {
        response.erro = ERROR_NOT_APPROVED;
      } else if (LOBA_Pesquisa.plain(requests[i].modo) == QUEUE) {
        // The Quote button runs in the rep's Lightning session, where a page renders blank as a PDF: the job
        // renders it in its own context and saves it as the rep.
        queued.put(q.Id, q);
        response.sucesso = true;
        response.resumo =
          'A gerar o PDF da proposta nº ' +
          q.QuoteNumber +
          ': aparece nos PDFs da proposta dentro de alguns segundos (atualiza a página). Se falhar, recebes uma notificação.';
      } else {
        // Callouts first: no rendering may follow a write in the same transaction.
        try {
          pdfs.put(i, render(q.Id));
          ready.put(i, q);
        } catch (Exception e) {
          response.erro = ERROR_RENDER;
          failures.add(failure(q.Id, e));
        }
      }
    }
    if (!queued.isEmpty()) {
      System.enqueueJob(new EmFila(new List<Id>(queued.keySet())));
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
    // Logged last: no rendering may follow a write.
    failures.addAll(saveFailures(docs, results));
    LOBA_FalhasTecnicas.registar(failures);
    return responses;
  }

  /** The refusal, once per request: the capability is off, so nothing is read or written. */
  private static List<Response> refused(Integer count, String reason) {
    List<Response> responses = new List<Response>();
    while (responses.size() < count) {
      Response response = new Response();
      response.sucesso = false;
      response.erro = reason;
      responses.add(response);
    }
    return responses;
  }

  /**
   * The quote's PDF from the page LOBA_PropostaPdf; tests can't render a page, so they get a fixed blob. Without
   * the company details the page would print a proposal from nobody, so it isn't rendered.
   */
  private static Blob render(Id quoteId) {
    if (renderFailsFor.contains(quoteId)) {
      throw new RenderException('Falha simulada nos testes.');
    }
    if (
      String.isBlank(
        LOBA_Regra_Proposta__mdt.getInstance(COMPANY)?.LOBA_Empresa_Nome__c
      )
    ) {
      throw new RenderException('Faltam os dados da empresa.');
    }
    PageReference page = Page.LOBA_PropostaPdf;
    page.getParameters().put('id', quoteId);
    return Test.isRunningTest()
      ? Blob.valueOf('PDF de teste')
      : page.getContentAsPDF();
  }

  /** A render failure for the log: the quote and the exception's type, never its message. */
  private static LOBA_FalhasTecnicas.Falha failure(Id quoteId, Exception e) {
    LOBA_FalhasTecnicas.Falha failure = new LOBA_FalhasTecnicas.Falha(
      LOBA_FalhasTecnicas.PDF_PROPOSTA,
      quoteId,
      null
    );
    failure.passo = e.getTypeName().substringAfterLast('.').left(20);
    return failure;
  }

  /** The PDFs that couldn't be saved, by quote (a failed insert has no Id of its own). */
  private static List<LOBA_FalhasTecnicas.Falha> saveFailures(
    List<QuoteDocument> docs,
    List<Database.SaveResult> results
  ) {
    List<LOBA_FalhasTecnicas.Falha> failures = new List<LOBA_FalhasTecnicas.Falha>();
    for (Integer i = 0; i < results.size(); i++) {
      if (!results[i].isSuccess()) {
        LOBA_FalhasTecnicas.Falha failure = new LOBA_FalhasTecnicas.Falha(
          LOBA_FalhasTecnicas.PDF_PROPOSTA,
          docs[i].QuoteId,
          results[i].getErrors()[0].getStatusCode()
        );
        failure.passo = 'guardar';
        failures.add(failure);
      }
    }
    return failures;
  }

  /** One bell notification per failed quote, to the rep who clicked; a failure here only goes to the debug log. */
  private static void notifyRep(List<LOBA_FalhasTecnicas.Falha> failures) {
    if (failures.isEmpty()) {
      return;
    }
    try {
      Id type = [
        SELECT Id
        FROM CustomNotificationType
        WHERE DeveloperName = :NOTIFICATION_TYPE
        WITH SYSTEM_MODE
        LIMIT 1
      ]
      .Id;
      Set<Id> told = new Set<Id>();
      for (LOBA_FalhasTecnicas.Falha failure : failures) {
        if (told.add(failure.registoId)) {
          Messaging.CustomNotification notification = new Messaging.CustomNotification();
          notification.setNotificationTypeId(type);
          notification.setTitle('PDF da proposta não gerado');
          notification.setBody(ERROR_RENDER);
          notification.setTargetId(failure.registoId);
          notification.send(new Set<String>{ UserInfo.getUserId() });
        }
      }
    } catch (Exception e) {
      System.debug(
        LoggingLevel.WARN,
        'LOBA PDF: notificação não enviada: ' + e.getTypeName()
      );
    }
  }
}
