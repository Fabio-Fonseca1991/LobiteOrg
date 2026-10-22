/**
 * Agent action "LOBA Guardar necessidades" (Quotation Manager, confirmation 1): after the rep's OK, saves the needs
 * on the deal in the stored format of LOBA_Necessidades, with the time. The deal's proposal step then reads
 * «2 · Necessidades validadas». The rep writes his own deal (user mode).
 */
public with sharing class LOBA_GuardarNecessidades {
  public static final String ERROR_CLOSED = 'A oportunidade está fechada: não se guardam necessidades.';

  /** The deal and the needs the rep confirmed. */
  public class Request {
    @InvocableVariable(
      label='Oportunidade'
      description='Id ou nome da oportunidade'
      required=true
    )
    public String oportunidade;
    @InvocableVariable(
      label='Necessidades'
      description='Uma linha por requisito, «n. função · quantidade · fonte» (quantidade inteira ou ?; fonte RFP, reunião ou comercial), e no fim «PRAZO dd/mm/aaaa» se houver'
      required=true
    )
    public String necessidades;
  }

  /** What was saved, or why not. */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(
      label='Resumo'
      description='O que ficou guardado, para mostrar ao comercial'
    )
    public String resumo;
  }

  /**
   * Saves each deal's needs.
   * @param requests Deals and needs
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA Guardar necessidades'
    description='Grava na oportunidade as necessidades que o comercial confirmou (requisitos numerados e prazo). Só depois do OK do comercial.'
    category='LOBA'
  )
  public static List<Response> guardar(List<Request> requests) {
    List<String> terms = new List<String>();
    for (Request request : requests) {
      terms.add(request.oportunidade);
    }
    Map<String, LOBA_Pesquisa.Matches> matches = LOBA_Pesquisa.opportunities(
      terms
    );
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      responses.add(save(request, matches.get(request.oportunidade)));
    }
    return responses;
  }

  private static Response save(Request request, LOBA_Pesquisa.Matches match) {
    Response response = new Response();
    response.sucesso = false;
    if (match == null || match.ids.size() != 1) {
      response.erro = match != null &&
        match.ids.size() > 1
        ? LOBA_LerProposta.ERROR_SEVERAL
        : LOBA_LerProposta.ERROR_NOT_FOUND +
          (request.oportunidade ?? '').trim() +
          '.';
      return response;
    }
    List<LOBA_Necessidades.Requisito> needs;
    Date deadline;
    try {
      needs = LOBA_Necessidades.parse(request.necessidades);
      deadline = LOBA_Necessidades.prazo(request.necessidades);
    } catch (LOBA_Necessidades.FormatoException e) {
      response.erro = e.getMessage();
      return response;
    }
    Opportunity deal = LOBA_PropostaSelector.selectDeal(match.ids[0]);
    if (deal == null) {
      response.erro =
        LOBA_LerProposta.ERROR_NOT_FOUND +
        request.oportunidade.trim() +
        '.';
      return response;
    }
    if (deal.IsClosed) {
      response.erro = ERROR_CLOSED;
      return response;
    }
    String stored = LOBA_Necessidades.format(needs, deadline);
    Database.update(
      new Opportunity(
        Id = deal.Id,
        LOBA_Necessidades_Validadas__c = stored,
        LOBA_Necessidades_Validadas_Em__c = Datetime.now()
      ),
      AccessLevel.USER_MODE
    );
    response.sucesso = true;
    response.resumo =
      'Necessidades guardadas: ' +
      needs.size() +
      (needs.size() == 1 ? ' requisito' : ' requisitos') +
      (deadline == null
        ? ', sem prazo'
        : ', prazo ' + LOBA_OpportunityContextFormatter.formatDate(deadline)) +
      '.\n' +
      stored;
    return response;
  }
}
