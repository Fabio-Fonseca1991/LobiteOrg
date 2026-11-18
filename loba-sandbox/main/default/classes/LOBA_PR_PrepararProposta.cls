/**
 * Agent action "LOBA Preparar proposta" (Quotation Manager, before confirmation 3; read-only): the quote the deal's
 * products make, with the discount rule and why, the gift, the totals against the budget, whether the rep's manager
 * must approve, what can go wrong and how often similar quotes are accepted. When a new client's first purchase
 * qualifies and the rep hasn't said his %, it says so and asks (precisaPercentagem).
 * Clone of LOBA_PrepararProposta (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_PrepararProposta {
  /** The deal and, for a first purchase, the rep's %. */
  public class Request {
    @InvocableVariable(
      label='Oportunidade'
      description='Id ou nome da oportunidade'
      required=true
    )
    public String oportunidade;
    @InvocableVariable(
      label='Percentagem'
      description='Só na primeira compra de um cliente novo: a percentagem que o comercial disse, nas palavras dele («8», «oito»); vazio se ainda não disse'
    )
    public String percentagem;
  }

  /** The summary, or why there is none. */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso = false;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(
      label='Resumo'
      description='A proposta linha a linha, desconto e regra, oferta, total, aprovação, riscos, dúvidas e taxas de aceitação'
    )
    public String resumo;
    @InvocableVariable(
      label='Precisa de percentagem'
      description='Verdadeiro quando o agente tem de perguntar ao comercial que percentagem dá (de 0 ao máximo das regras, que o resumo diz)'
    )
    public Boolean precisaPercentagem = false;
    @InvocableVariable(
      label='Precisa de aprovação'
      description='Verdadeiro quando o gestor do comercial tem de aprovar'
    )
    public Boolean precisaAprovacao = false;
    @InvocableVariable(
      label='Percentagem lida'
      description='A percentagem do comercial como foi lida (de 0 ao máximo das regras), vazia se ainda não disse; o agente passa-a sem mudar a LOBA Criar proposta'
    )
    public String percentagem = '';
  }

  /**
   * Prepares each deal's quote.
   * @param requests Deals
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA PR Preparar proposta'
    description='Mostra a proposta que os produtos da oportunidade fazem (desconto e regra, oferta, total, se precisa de aprovação, riscos, dúvidas, taxas de aceitação). Não grava nada.'
    category='LOBA'
  )
  public static List<Response> preparar(List<Request> requests) {
    // The agent sends one request at a time; a Flow that sends more gets the rule's answer for the others.
    if (requests.size() > 1) {
      List<Response> responses = preparar(new List<Request>{ requests[0] });
      for (Integer i = 1; i < requests.size(); i++) {
        Response extra = new Response();
        extra.sucesso = false;
        extra.erro = LOBA_PR_UmaDeCadaVez.ERROR;
        responses.add(extra);
      }
      return responses;
    }
    List<String> terms = new List<String>();
    for (Request request : requests) {
      terms.add(request.oportunidade);
    }
    Map<String, LOBA_PR_Pesquisa.Matches> matches = LOBA_PR_Pesquisa.opportunities(
      terms
    );
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      Response response = new Response();
      LOBA_PR_Pesquisa.Matches match = matches.get(request.oportunidade);
      if (match == null || match.ids.size() != 1) {
        response.erro = match != null &&
          match.ids.size() > 1
          ? LOBA_PR_LerProposta.ERROR_SEVERAL
          : LOBA_PR_LerProposta.ERROR_NOT_FOUND +
            (request.oportunidade ?? '').trim() +
            '.';
      } else {
        LOBA_PR_PropostaResumo built = LOBA_PR_PropostaResumo.build(
          match.ids[0],
          request.percentagem,
          Date.today()
        );
        response.erro = built.erro;
        if (built.erro == null) {
          response.sucesso = true;
          response.resumo = built.texto();
          response.precisaPercentagem = built.pedePercentagem;
          response.precisaAprovacao = built.precisaAprovacao;
          response.percentagem = built.percentagem == null
            ? ''
            : String.valueOf(built.percentagem);
        }
      }
      responses.add(response);
    }
    return responses;
  }
}
