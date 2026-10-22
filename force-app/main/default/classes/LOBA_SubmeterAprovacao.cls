/**
 * Agent action "LOBA Submeter aprovação" (Passo 7): sends a validated Draft quote that needs approval to the rep's
 * manager through the standard approval process LOBA_Aprovacao_Proposta, or takes it back (recall). It checks first
 * and says why not in pt-PT, instead of the platform's error: the approval process itself can't read the limits
 * (a formula with custom metadata), so this is where they are enforced. Submission is the last write on a quote:
 * afterwards it is locked until the manager answers.
 */
public with sharing class LOBA_SubmeterAprovacao {
  public static final String ERROR_NOT_VALIDATED = 'Valida primeiro a proposta.';
  public static final String ERROR_NOT_NEEDED = 'Esta proposta não precisa de aprovação: podes apresentá-la.';
  public static final String ERROR_PENDING = 'Já está em aprovação.';
  public static final String ERROR_NO_MANAGER = 'Não tens gestor definido: fala com o administrador.';
  public static final String ERROR_NOT_DRAFT = 'Só se submete uma proposta em Rascunho.';
  public static final String ERROR_NOT_PENDING = 'A proposta não está em aprovação.';
  private static final String DRAFT = 'Draft';
  private static final String IN_REVIEW = 'In Review';
  private static final String RECALL = 'retirar';

  /** The quote and what to do. */
  public class Request {
    @InvocableVariable(
      label='Proposta'
      description='Id ou número da proposta, ou o nome da oportunidade'
      required=true
    )
    public String proposta;
    @InvocableVariable(label='Modo' description='submeter ou retirar')
    public String modo;
  }

  /** What happened. */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso = false;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(label='Resumo')
    public String resumo;
  }

  /**
   * Submits or recalls each quote.
   * @param requests Quotes
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA Submeter aprovação'
    description='Envia a proposta validada ao gestor do comercial para aprovação, ou retira-a da aprovação. Só depois do OK do comercial.'
    category='LOBA'
  )
  public static List<Response> submeter(List<Request> requests) {
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      LOBA_PropostaPesquisa.Encontrada found = LOBA_PropostaPesquisa.find(
        request.proposta
      );
      Response response = new Response();
      if (found.proposta == null) {
        response.erro = found.erro;
      } else if (LOBA_Pesquisa.plain(request.modo) == RECALL) {
        recall(found.proposta, response);
      } else {
        submit(found.proposta, response);
      }
      responses.add(response);
    }
    return responses;
  }

  private static void submit(Quote q, Response response) {
    User me = [
      SELECT ManagerId, Manager.Name
      FROM User
      WHERE Id = :UserInfo.getUserId()
    ];
    if (q.Status == IN_REVIEW) {
      response.erro = ERROR_PENDING;
    } else if (q.Status != DRAFT) {
      response.erro = ERROR_NOT_DRAFT;
    } else if (!q.LOBA_Validada__c) {
      response.erro = ERROR_NOT_VALIDATED;
    } else if (!q.LOBA_Precisa_Aprovacao__c) {
      response.erro = ERROR_NOT_NEEDED;
    } else if (me.ManagerId == null) {
      response.erro = ERROR_NO_MANAGER;
    } else {
      Approval.ProcessSubmitRequest submission = new Approval.ProcessSubmitRequest();
      submission.setObjectId(q.Id);
      submission.setComments('Submetida pelo Quotation Manager LOBA.');
      try {
        Approval.process(submission);
        response.sucesso = true;
        response.resumo =
          'Proposta nº ' +
          q.QuoteNumber +
          ' enviada para aprovação de ' +
          me.Manager.Name +
          '. Fica bloqueada até ele responder; recebes a resposta no histórico de aprovações.';
      } catch (Exception e) {
        response.erro = 'Não foi possível submeter: ' + e.getMessage();
      }
    }
  }

  private static void recall(Quote q, Response response) {
    if (q.Status != IN_REVIEW) {
      response.erro = ERROR_NOT_PENDING;
      return;
    }
    List<ProcessInstanceWorkitem> pending = [
      SELECT Id
      FROM ProcessInstanceWorkitem
      WHERE ProcessInstance.TargetObjectId = :q.Id
      LIMIT 1
    ];
    if (pending.isEmpty()) {
      response.erro = ERROR_NOT_PENDING;
      return;
    }
    Approval.ProcessWorkitemRequest takeBack = new Approval.ProcessWorkitemRequest();
    takeBack.setWorkitemId(pending[0].Id);
    takeBack.setAction('Removed');
    takeBack.setComments('Retirada pelo comercial.');
    try {
      Approval.process(takeBack);
      response.sucesso = true;
      response.resumo =
        'Proposta nº ' +
        q.QuoteNumber +
        ' retirada da aprovação: volta a Rascunho, por validar.';
    } catch (Exception e) {
      response.erro = 'Não foi possível retirar: ' + e.getMessage();
    }
  }
}
