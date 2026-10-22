/**
 * Agent action "LOBA Fase da oportunidade" (Passo 7): the deal's stage follows its quote, but only with the rep's OK.
 * «propor» says the next stage the current quote calls for; «mudar» moves the deal there (the agent asks first):
 * - Presented → Proposta (Projeto, Substituição) or Negociação (Contrato), never backwards;
 * - Accepted → Ganha;
 * - Denied, with no other version still open → Perdida, with the quote's reason as the loss reason.
 */
public with sharing class LOBA_FaseOportunidade {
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
    label='LOBA Fase da oportunidade'
    description='Propõe a fase da oportunidade que a proposta pede (apresentada → Proposta ou Negociação, aceite → Ganha, recusada → Perdida) ou aplica-a depois do OK do comercial.'
    category='LOBA'
  )
  public static List<Response> fase(List<Request> requests) {
    List<String> terms = new List<String>();
    for (Request request : requests) {
      terms.add(request.oportunidade);
    }
    Map<String, LOBA_Pesquisa.Matches> matches = LOBA_Pesquisa.opportunities(
      terms
    );
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      responses.add(respond(request, matches.get(request.oportunidade)));
    }
    return responses;
  }

  private static Response respond(
    Request request,
    LOBA_Pesquisa.Matches match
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
    List<Quote> quotes = LOBA_PropostaPesquisa.ofDeal(match.ids[0]);
    if (quotes.isEmpty()) {
      response.erro = LOBA_PropostaPesquisa.ERROR_NONE;
      return response;
    }
    Quote current = current(quotes);
    Opportunity deal = [
      SELECT Id, StageName, RecordType.DeveloperName
      FROM Opportunity
      WHERE Id = :match.ids[0]
      WITH USER_MODE
    ];
    String target = target(deal, current, quotes);
    String why =
      'A proposta nº ' +
      current.QuoteNumber +
      ' está ' +
      (LOBA_PropostaContexto.ESTADO.get(current.Status) ?? current.Status)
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
    if (target == LOST) {
      moved.LOBA_Motivo_Perda__c = current.LOBA_Motivo_Recusa__c;
    }
    try {
      Database.update(moved, AccessLevel.USER_MODE);
      response.sucesso = true;
      response.resumo =
        'Oportunidade em ' +
        target +
        (reason == null ? '' : ' (motivo: ' + reason + ')') +
        '.';
    } catch (DmlException e) {
      response.erro = e.getDmlMessage(0);
    }
    return response;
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
