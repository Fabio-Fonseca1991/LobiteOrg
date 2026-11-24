/**
 * Agent action "LOBA Fase da oportunidade" (Passo 7): the deal's stage follows its quote, but only with the rep's OK.
 * «propor» says the next stage the current quote calls for; «mudar» moves the deal there (the agent asks first):
 * - Presented → Proposta (Projeto, Substituição) or Negociação (Contrato), never backwards;
 * - Accepted → Ganha;
 * - Denied, with no other version still open → Perdida, with the quote's reason as the loss reason.
 */
public with sharing class LOBA_FaseOportunidade {
  private static final String MOVE = 'mudar';
  private static final Set<String> OPEN_STATUSES = new Set<String>{
    LOBA_QuoteStatus.DRAFT,
    LOBA_QuoteStatus.IN_REVIEW,
    LOBA_QuoteStatus.APPROVED,
    LOBA_QuoteStatus.PRESENTED
  };

  /** The stages of each record type, in order (LOBA_Config: the record types and the stage names). */
  private static Map<String, List<String>> stages() {
    return new Map<String, List<String>>{
      LOBA_Config.projectRecordType() => new List<String>{
        LOBA_Config.qualificationStage(),
        LOBA_Config.surveyStage(),
        LOBA_Config.proposalStage(),
        LOBA_Config.negotiationStage()
      },
      LOBA_Config.replacementRecordType() => new List<String>{
        LOBA_Config.qualificationStage(),
        LOBA_Config.proposalStage()
      },
      LOBA_Config.contractRecordType() => new List<String>{
        LOBA_Config.renewalStage(),
        LOBA_Config.negotiationStage()
      }
    };
  }

  /** The deal and what to do. */
  public class Request {
    @InvocableVariable(
      label='Oportunidade'
      description='Id ou nome da oportunidade'
      required=true
    )
    public String oportunidade;
    @InvocableVariable(label='Modo' description='propor ou mudar')
    public String modo;
  }

  /** The stage proposed or set. */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso = false;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(label='Resumo')
    public String resumo;
    @InvocableVariable(
      label='Fase'
      description='A fase proposta ou aplicada; vazia quando não há mudança'
    )
    public String fase;
  }

  /**
   * Proposes or applies each deal's next stage.
   * @param requests Deals
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA Fase da oportunidade'
    description='Propõe a fase da oportunidade que a proposta pede (apresentada → Proposta ou Negociação, aceite → Ganha, recusada → Perdida) ou aplica-a depois do OK do comercial.'
    category='LOBA'
  )
  public static List<Response> fase(List<Request> requests) {
    String off = LOBA_Capacidades.refusal(LOBA_Capacidades.STAGE);
    if (off != null) {
      return refused(requests.size(), off);
    }
    List<String> terms = new List<String>();
    for (Request request : requests) {
      terms.add(request.oportunidade);
    }
    Map<String, LOBA_Pesquisa.Matches> matches = LOBA_Pesquisa.opportunities(
      terms
    );
    // Every deal's quotes and stage in two queries, for a status change on many quotes at once.
    Set<Id> dealIds = new Set<Id>();
    for (LOBA_Pesquisa.Matches match : matches.values()) {
      if (match != null && match.ids.size() == 1) {
        dealIds.add(match.ids[0]);
      }
    }
    Map<Id, List<Quote>> quotesByDeal = LOBA_PropostaPesquisa.ofDeals(dealIds);
    Map<Id, Opportunity> deals = new Map<Id, Opportunity>(
      [
        SELECT Id, StageName, RecordType.DeveloperName
        FROM Opportunity
        WHERE Id IN :dealIds
        WITH USER_MODE
      ]
    );
    List<Response> responses = new List<Response>();
    Map<Id, Opportunity> moves = new Map<Id, Opportunity>();
    Map<Integer, Id> moving = new Map<Integer, Id>();
    for (Integer i = 0; i < requests.size(); i++) {
      LOBA_Pesquisa.Matches match = matches.get(requests[i].oportunidade);
      Id dealId = match != null && match.ids.size() == 1 ? match.ids[0] : null;
      Response response = respond(
        requests[i],
        match,
        dealId == null ? null : deals.get(dealId),
        dealId == null ? null : quotesByDeal.get(dealId),
        moves
      );
      if (
        moves.containsKey(dealId) &&
        response.sucesso != true &&
        response.erro == null
      ) {
        moving.put(i, dealId);
      }
      responses.add(response);
    }
    move(moves, moving, responses);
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

  private static Response respond(
    Request request,
    LOBA_Pesquisa.Matches match,
    Opportunity deal,
    List<Quote> quotes,
    Map<Id, Opportunity> moves
  ) {
    Response response = new Response();
    if (match == null || match.ids.size() != 1) {
      response.erro = match != null &&
        match.ids.size() > 1
        ? LOBA_LerProposta.ERROR_SEVERAL
        : LOBA_LerProposta.ERROR_NOT_FOUND +
          (request.oportunidade ?? '').trim() +
          '.';
      return response;
    }
    if (deal == null) {
      response.erro =
        LOBA_LerProposta.ERROR_NOT_FOUND +
        (request.oportunidade ?? '').trim() +
        '.';
      return response;
    }
    if (quotes == null || quotes.isEmpty()) {
      response.erro = LOBA_PropostaPesquisa.ERROR_NONE;
      return response;
    }
    Quote current = current(quotes);
    String target = target(deal, current, quotes);
    String why =
      'A proposta nº ' +
      current.QuoteNumber +
      ' (' +
      LOBA_QuoteStatus.rotulo(current.Status).toLowerCase() +
      ')';
    if (target == null) {
      response.sucesso = true;
      response.resumo =
        why +
        ': a oportunidade fica em ' +
        deal.StageName +
        '.';
      return response;
    }
    response.fase = target;
    String reason = target == LOBA_Config.lostStage() &&
      current.LOBA_Motivo_Recusa__c != null
      ? LOBA_PicklistLabels.labelOf(
          Quote.LOBA_Motivo_Recusa__c,
          current.LOBA_Motivo_Recusa__c
        )
      : null;
    if (LOBA_Pesquisa.plain(request.modo) != MOVE) {
      response.sucesso = true;
      response.resumo =
        why +
        ': proponho mudar a oportunidade de ' +
        deal.StageName +
        ' para ' +
        target +
        (reason == null ? '' : ' (motivo: ' + reason + ')') +
        '. Mudo?';
      return response;
    }
    Opportunity moved = new Opportunity(Id = deal.Id, StageName = target);
    if (target == LOBA_Config.lostStage()) {
      moved.LOBA_Motivo_Perda__c = current.LOBA_Motivo_Recusa__c;
    }
    // Saved with the others in move(); the summary waits for the result.
    moves.put(deal.Id, moved);
    response.resumo =
      'Oportunidade em ' +
      target +
      (reason == null ? '' : ' (motivo: ' + reason + ')') +
      '.';
    return response;
  }

  /** Saves every stage change at once; each response gets its deal's result. */
  private static void move(
    Map<Id, Opportunity> moves,
    Map<Integer, Id> moving,
    List<Response> responses
  ) {
    if (moves.isEmpty()) {
      return;
    }
    List<Opportunity> rows = moves.values();
    List<Database.SaveResult> results = Database.update(
      rows,
      false,
      AccessLevel.USER_MODE
    );
    Map<Id, String> failed = new Map<Id, String>();
    for (Integer k = 0; k < rows.size(); k++) {
      if (!results[k].isSuccess()) {
        failed.put(rows[k].Id, results[k].getErrors()[0].getMessage());
      }
    }
    for (Integer i : moving.keySet()) {
      Response response = responses[i];
      Id dealId = moving.get(i);
      if (failed.containsKey(dealId)) {
        response.erro = failed.get(dealId);
        response.resumo = null;
      } else {
        response.sucesso = true;
      }
    }
  }

  private static Quote current(List<Quote> quotes) {
    for (Quote q : quotes) {
      if (q.Opportunity.SyncedQuoteId == q.Id) {
        return q;
      }
    }
    for (Quote q : quotes) {
      if (!q.LOBA_Substituida__c) {
        return q;
      }
    }
    return quotes[0];
  }

  @TestVisible
  private static String target(
    Opportunity deal,
    Quote current,
    List<Quote> quotes
  ) {
    String won = LOBA_Config.wonStage();
    String lost = LOBA_Config.lostStage();
    if (current.Status == LOBA_QuoteStatus.ACCEPTED) {
      return deal.StageName == won ? null : won;
    }
    if (current.Status == LOBA_QuoteStatus.DENIED) {
      for (Quote other : quotes) {
        if (
          other.Id != current.Id &&
          !other.LOBA_Substituida__c &&
          OPEN_STATUSES.contains(other.Status)
        ) {
          return null;
        }
      }
      return deal.StageName == lost ? null : lost;
    }
    if (current.Status == LOBA_QuoteStatus.PRESENTED) {
      List<String> order = stages().get(deal.RecordType.DeveloperName) ??
        new List<String>();
      String wanted = deal.RecordType.DeveloperName ==
        LOBA_Config.contractRecordType()
        ? LOBA_Config.negotiationStage()
        : LOBA_Config.proposalStage();
      Integer now = order.indexOf(deal.StageName);
      return now >= 0 && now < order.indexOf(wanted) ? wanted : null;
    }
    return null;
  }
}
