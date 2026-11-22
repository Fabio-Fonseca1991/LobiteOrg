/**
 * Agent action "LOBA Guardar necessidades" (Quotation Manager, confirmation 1): after the rep's OK, saves the needs
 * on the deal in the stored format of LOBA_Necessidades, with the time. The deal's proposal step then reads
 * «2 · Necessidades validadas». The rep writes his own deal (user mode).
 */
public with sharing class LOBA_GuardarNecessidades {
  public static final String ERROR_CLOSED = 'A oportunidade está fechada: não se guardam necessidades.';
  private static final String REVIEW = 'rever';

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
    @InvocableVariable(
      label='Modo'
      description='rever: confere e mostra as necessidades como ficam gravadas, sem gravar; vazio: grava'
    )
    public String modo;
  }

  /** What was saved, or why not. */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(
      label='Resumo'
      description='O que ficou guardado (ou, a rever, o que fica guardado), para mostrar ao comercial'
    )
    public String resumo;
    @InvocableVariable(
      label='Necessidades (como ficam gravadas)'
      description='As necessidades no formato gravado; o agente passa-as sem mudar quando o comercial der o OK'
    )
    public String necessidades = '';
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
    // The agent sends one request at a time; a Flow that sends more gets the rule's answer for the others.
    if (requests.size() > 1) {
      List<Response> responses = guardar(new List<Request>{ requests[0] });
      for (Integer i = 1; i < requests.size(); i++) {
        Response extra = new Response();
        extra.sucesso = false;
        extra.erro = LOBA_UmaDeCadaVez.ERROR;
        responses.add(extra);
      }
      return responses;
    }
    String off = LOBA_Capacidades.refusal(LOBA_Capacidades.NEEDS);
    if (off != null && !requests.isEmpty()) {
      Response refused = new Response();
      refused.sucesso = false;
      refused.erro = off;
      return new List<Response>{ refused };
    }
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
    response.necessidades = stored;
    // The agent shows this before the rep's OK and passes exactly it back to save (confirmation 1).
    if (LOBA_Pesquisa.plain(request.modo) == REVIEW) {
      response.sucesso = true;
      response.resumo =
        'Necessidades a gravar: ' +
        counted(needs.size(), deadline) +
        '.\n' +
        stored;
      return response;
    }
    try {
      Database.update(
        new Opportunity(
          Id = deal.Id,
          LOBA_Necessidades_Validadas__c = stored,
          LOBA_Necessidades_Validadas_Em__c = Datetime.now()
        ),
        AccessLevel.USER_MODE
      );
    } catch (DmlException e) {
      // An Opportunity rule refused the deal: its pt-PT text says what to fix.
      response.erro = e.getDmlMessage(0);
      return response;
    }
    response.sucesso = true;
    response.resumo =
      'Necessidades guardadas: ' +
      counted(needs.size(), deadline) +
      '.\n' +
      stored;
    return response;
  }

  /** «2 requisitos, prazo 31/01/2027» or «1 requisito, sem prazo». */
  private static String counted(Integer size, Date deadline) {
    return size +
      (size == 1 ? ' requisito' : ' requisitos') +
      (deadline == null
        ? ', sem prazo'
        : ', prazo ' + LOBA_OpportunityContextFormatter.formatDate(deadline));
  }
}
