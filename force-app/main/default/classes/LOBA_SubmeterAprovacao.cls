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
  public static String ERROR_NOT_DRAFT {
    get {
      return 'Só se submete uma proposta em ' +
        LOBA_QuoteStatus.rotulo(DRAFT) +
        '.';
    }
  }
  public static final String ERROR_NOT_PENDING = 'A proposta não está em aprovação.';
  public static final String ERROR_RECALL = 'Não foi possível retirar a proposta da aprovação: só quem a submeteu a pode retirar; o gestor pode rejeitá-la.';
  public static final String ERROR_SUBMIT = 'O processo de aprovação não aceitou a proposta: fala com o administrador.';
  private static final String DRAFT = LOBA_QuoteStatus.DRAFT;
  private static final String IN_REVIEW = LOBA_QuoteStatus.IN_REVIEW;
  private static final String APPROVED = LOBA_QuoteStatus.APPROVED;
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
    String off = LOBA_Capacidades.refusal(LOBA_Capacidades.APPROVAL);
    if (off != null) {
      return refused(requests.size(), off);
    }
    List<String> terms = new List<String>();
    for (Request request : requests) {
      terms.add(request.proposta);
    }
    List<LOBA_PropostaPesquisa.Encontrada> found = LOBA_PropostaPesquisa.findAll(
      terms
    );
    List<Response> responses = new List<Response>();
    Map<Integer, Quote> toSubmit = new Map<Integer, Quote>();
    Map<Integer, Quote> toRecall = new Map<Integer, Quote>();
    for (Integer i = 0; i < requests.size(); i++) {
      Response response = new Response();
      responses.add(response);
      Quote q = found[i].proposta;
      if (q == null) {
        response.erro = found[i].erro;
      } else if (LOBA_Pesquisa.plain(requests[i].modo) == RECALL) {
        toRecall.put(i, q);
      } else {
        toSubmit.put(i, q);
      }
    }
    submit(toSubmit, responses);
    recall(toRecall, responses);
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
   * Why the current user may not submit this quote for approval: the rule the approval process can't check (it can't
   * read the limits). The Quotation Manager offers the standard Submit for Approval action only when this is null.
   * @param q The quote, with Status, LOBA_Validada__c and LOBA_Precisa_Aprovacao__c
   * @return The reason in pt-PT, or null when it may be submitted
   */
  public static String motivoParaNaoSubmeter(Quote q) {
    // Without approval in this organisation (LOBA_Capacidades) nothing is submitted, whatever the quote needs.
    String off = LOBA_Capacidades.refusal(LOBA_Capacidades.APPROVAL);
    if (off != null) {
      return off;
    }
    if (q.Status == IN_REVIEW) {
      return ERROR_PENDING;
    }
    // Validating approved it (LOBA_QuoteHandler): the reason is that no approval is needed.
    if (q.Status == APPROVED && q.LOBA_Precisa_Aprovacao__c != true) {
      return ERROR_NOT_NEEDED;
    }
    if (q.Status != DRAFT) {
      return ERROR_NOT_DRAFT;
    }
    if (q.LOBA_Validada__c != true) {
      return ERROR_NOT_VALIDATED;
    }
    if (q.LOBA_Precisa_Aprovacao__c != true) {
      return ERROR_NOT_NEEDED;
    }
    return manager()?.ManagerId == null ? ERROR_NO_MANAGER : null;
  }

  /** The running user's manager, read once per user and transaction (tests switch users with runAs). */
  private static final Map<Id, User> MANAGERS = new Map<Id, User>();

  private static User manager() {
    Id me = UserInfo.getUserId();
    if (!MANAGERS.containsKey(me)) {
      MANAGERS.put(
        me,
        [SELECT ManagerId, Manager.Name FROM User WHERE Id = :me]
      );
    }
    return MANAGERS.get(me);
  }

  private static void submit(
    Map<Integer, Quote> quotes,
    List<Response> responses
  ) {
    List<Integer> at = new List<Integer>();
    List<Approval.ProcessSubmitRequest> submissions = new List<Approval.ProcessSubmitRequest>();
    Set<Id> queued = new Set<Id>();
    for (Integer i : quotes.keySet()) {
      Quote q = quotes.get(i);
      String reason = queued.contains(q.Id)
        ? ERROR_PENDING
        : motivoParaNaoSubmeter(q);
      if (reason != null) {
        responses[i].erro = reason;
        continue;
      }
      Approval.ProcessSubmitRequest submission = new Approval.ProcessSubmitRequest();
      submission.setObjectId(q.Id);
      submission.setComments('Submetida pelo Quotation Manager LOBA.');
      submissions.add(submission);
      at.add(i);
      queued.add(q.Id);
    }
    if (submissions.isEmpty()) {
      return;
    }
    List<Approval.ProcessResult> results = Approval.process(submissions, false);
    for (Integer k = 0; k < at.size(); k++) {
      Response response = responses[at[k]];
      if (results[k].isSuccess()) {
        response.sucesso = true;
        response.resumo =
          'Proposta nº ' +
          quotes.get(at[k]).QuoteNumber +
          ' enviada para aprovação de ' +
          manager().Manager.Name +
          '. Fica bloqueada até ele responder; recebes a resposta no histórico de aprovações.';
      } else {
        // The platform's text is English and technical; the rep gets what to do.
        response.erro = ERROR_SUBMIT;
      }
    }
  }

  private static void recall(
    Map<Integer, Quote> quotes,
    List<Response> responses
  ) {
    Set<Id> inReview = new Set<Id>();
    for (Quote q : quotes.values()) {
      if (q.Status == IN_REVIEW) {
        inReview.add(q.Id);
      }
    }
    Map<Id, Id> pendingByQuote = new Map<Id, Id>();
    if (!inReview.isEmpty()) {
      // User mode: the rep takes back only an approval he can see.
      for (ProcessInstanceWorkitem item : [
        SELECT Id, ProcessInstance.TargetObjectId
        FROM ProcessInstanceWorkitem
        WHERE ProcessInstance.TargetObjectId IN :inReview
        WITH USER_MODE
      ]) {
        pendingByQuote.put(item.ProcessInstance.TargetObjectId, item.Id);
      }
    }
    List<Integer> at = new List<Integer>();
    List<Approval.ProcessWorkitemRequest> takeBacks = new List<Approval.ProcessWorkitemRequest>();
    for (Integer i : quotes.keySet()) {
      Id pending = pendingByQuote.remove(quotes.get(i).Id);
      if (pending == null) {
        responses[i].erro = ERROR_NOT_PENDING;
        continue;
      }
      Approval.ProcessWorkitemRequest takeBack = new Approval.ProcessWorkitemRequest();
      takeBack.setWorkitemId(pending);
      takeBack.setAction('Removed');
      takeBack.setComments('Retirada pelo comercial.');
      takeBacks.add(takeBack);
      at.add(i);
    }
    if (takeBacks.isEmpty()) {
      return;
    }
    List<Approval.ProcessResult> results;
    try {
      results = Approval.process(takeBacks, false);
    } catch (Exception e) {
      // A refused recall can throw instead of returning its result (only the submitter may recall).
      for (Integer i : at) {
        responses[i].erro = ERROR_RECALL;
      }
      return;
    }
    for (Integer k = 0; k < at.size(); k++) {
      Response response = responses[at[k]];
      if (results[k].isSuccess()) {
        response.sucesso = true;
        response.resumo =
          'Proposta nº ' +
          quotes.get(at[k]).QuoteNumber +
          ' retirada da aprovação: volta a ' +
          LOBA_QuoteStatus.rotulo(DRAFT) +
          ', por validar.';
      } else {
        response.erro = ERROR_RECALL;
      }
    }
  }
}
