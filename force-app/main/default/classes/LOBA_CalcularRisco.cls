/**
 * "LOBA Calcular risco" for Flows and the Agente Comercial (roadmap Fase 2.2): the risk of an opportunity,
 * computed now and never saved, so the agent can explain it without changing data.
 */
public with sharing class LOBA_CalcularRisco {
  /**
   * One opportunity to score.
   */
  public class Request {
    @InvocableVariable(label='Oportunidade' required=true)
    public Id opportunityId;
  }

  /**
   * Its risk.
   */
  public class Response {
    @InvocableVariable(
      label='Score'
      description='0 a 100; vazio se a oportunidade está fechada ou sem acesso'
    )
    public Integer score;
    @InvocableVariable(label='Nível' description='Alto, Medio ou Baixo')
    public String nivel;
    @InvocableVariable(
      label='Motivos'
      description='Um motivo por linha, o mais pesado primeiro'
    )
    public String motivos;
    @InvocableVariable(
      label='Segmento'
      description='Potencial usado para as regras: A, B ou C'
    )
    public String segmento;
    @InvocableVariable(
      label='Valor mínimo de alerta'
      description='Em euros, para o segmento'
    )
    public Decimal valorMinimoAlerta;
  }

  /**
   * Scores the opportunities, one response per request in the same order.
   * @param requests Opportunities
   * @return Responses
   */
  @InvocableMethod(
    label='LOBA Calcular risco'
    description='Calcula o risco de uma oportunidade (score, nível e motivos) sem gravar nada.'
    category='LOBA'
  )
  public static List<Response> calcular(List<Request> requests) {
    Set<Id> ids = new Set<Id>();
    for (Request request : requests) {
      ids.add(request.opportunityId);
    }
    Map<Id, LOBA_RiskScoringService.Result> results = LOBA_RiskScoringService.score(
      ids
    );
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      LOBA_RiskScoringService.Result result = results.get(
        request.opportunityId
      );
      Response response = new Response();
      if (result != null) {
        response.score = result.score;
        response.nivel = result.level;
        response.motivos = result.reasonsText();
        response.segmento = result.segment;
        response.valorMinimoAlerta = result.alertMinimum;
      }
      responses.add(response);
    }
    return responses;
  }
}
