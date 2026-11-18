/**
 * Agent action "LOBA Fase da oportunidade" (Passo 7): the deal's stage follows its quote, but only with the rep's OK.
 * «propor» says the next stage the current quote calls for; «mudar» moves the deal there (the agent asks first):
 * - Presented → Proposta (Projeto, Substituição) or Negociação (Contrato), never backwards;
 * - Accepted → Ganha;
 * - Denied, with no other version still open → Perdida, with the quote's reason as the loss reason.
 * Clone of LOBA_FaseOportunidade (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_FaseOportunidade {
  private static final String MOVE = 'mudar';
  private static final String WON = 'Ganha';
  private static final String LOST = 'Perdida';
  private static final Set<String> OPEN_STATUSES = new Set<String>{
    'Draft',
    'In Review',
    'Approved',
    'Presented'
  };
  private static final Map<String, List<String>> STAGES = new Map<String, List<String>>{
    'LOBA_Projeto_Cozinha' => new List<String>{
      'Qualificação',
      'Levantamento técnico',
      'Proposta',
      'Negociação'
    },
    'LOBA_Substituicao_Equipamento' => new List<String>{
      'Qualificação',
      'Proposta'
    },
    'LOBA_Contrato' => new List<String>{ 'Renovação', 'Negociação' }
  };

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
    label='LOBA PR Fase da oportunidade'
    description='Propõe a fase da oportunidade que a proposta pede (apresentada → Proposta ou Negociação, aceite → Ganha, recusada → Perdida) ou aplica-a depois do OK do comercial.'
    category='LOBA'
  )
  public static List<Response> fase(List<Request> requests) {
    List<String> terms = new List<String>();
    for (Request request : requests) {
      terms.add(request.oportunidade);
    }
    Map<String, LOBA_PR_Pesquisa.Matches> matches = LOBA_PR_Pesquisa.opportunities(
      terms
    );
    // Every deal's quotes and stage in two queries, for a status change on many quotes at once.
    Set<Id> dealIds = new Set<Id>();
    for (LOBA_PR_Pesquisa.Matches match : matches.values()) {
      if (match != null && match.ids.size() == 1) {
        dealIds.add(match.ids[0]);
      }
    }
    Map<Id, List<Quote>> quotesByDeal = LOBA_PR_PropostaPesquisa.ofDeals(
      dealIds
    );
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
      LOBA_PR_Pesquisa.Matches match = matches.get(requests[i].oportunidade);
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

  private static Response respond(
    Request request,
    LOBA_PR_Pesquisa.Matches match,
    Opportunity deal,
    List<Quote> quotes,
    Map<Id, Opportunity> moves
  ) {
    Response response = new Response();
    if (match == null || match.ids.size() != 1) {
      response.erro = match != null &&
        match.ids.size() > 1
        ? LOBA_PR_LerProposta.ERROR_SEVERAL
        : LOBA_PR_LerProposta.ERROR_NOT_FOUND +
          (request.oportunidade ?? '').trim() +
          '.';
      return response;
    }
    if (deal == null) {
      response.erro =
        LOBA_PR_LerProposta.ERROR_NOT_FOUND +
        (request.oportunidade ?? '').trim() +
        '.';
      return response;
    }
    if (quotes == null || quotes.isEmpty()) {
      response.erro = LOBA_PR_PropostaPesquisa.ERROR_NONE;
      return response;
    }
    Quote current = current(quotes);
    String target = target(deal, current, quotes);
    String why =
      'A proposta nº ' +
      current.QuoteNumber +
      ' está ' +
      (LOBA_PR_PropostaContexto.ESTADO.get(current.Status) ?? current.Status)
        .toLowerCase();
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
    String reason = target == LOST &&
      current.LOBA_Motivo_Recusa__c != null
      ? LOBA_PR_PicklistLabels.labelOf(
          Quote.LOBA_Motivo_Recusa__c,
          current.LOBA_Motivo_Recusa__c
        )
      : null;
    if (LOBA_PR_Pesquisa.plain(request.modo) != MOVE) {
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
    if (target == LOST) {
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

  private static String target(
    Opportunity deal,
    Quote current,
    List<Quote> quotes
  ) {
    if (current.Status == 'Accepted') {
      return deal.StageName == WON ? null : WON;
    }
    if (current.Status == 'Denied') {
      for (Quote other : quotes) {
        if (
          other.Id != current.Id &&
          !other.LOBA_Substituida__c &&
          OPEN_STATUSES.contains(other.Status)
        ) {
          return null;
        }
      }
      return deal.StageName == LOST ? null : LOST;
    }
    if (current.Status == 'Presented') {
      List<String> order = STAGES.get(deal.RecordType.DeveloperName) ??
        new List<String>();
      String wanted = deal.RecordType.DeveloperName == 'LOBA_Contrato'
        ? 'Negociação'
        : 'Proposta';
      Integer now = order.indexOf(deal.StageName);
      return now >= 0 && now < order.indexOf(wanted) ? wanted : null;
    }
    return null;
  }
}
