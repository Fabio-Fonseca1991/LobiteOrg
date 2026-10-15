/**
 * Agent action "LOBA Contexto da oportunidade" (Passo 6): everything the Agente Comercial may say about one
 * deal, as text. The Passo 4 context (deal, account, activity, decision-maker, purchases, similar deals,
 * "sem dados"), plus the risk and its reasons, the latest risk alert and the probability of success with its
 * factors. Finds the deal by Id or name among those the rep can see; several matches come back as candidates.
 */
public with sharing class LOBA_ContextoOportunidade {
  public static final String ERROR_BLANK = 'Indica a oportunidade.';
  public static final String ERROR_NOT_FOUND = 'Oportunidade não encontrada ou sem acesso: ';
  public static final String ERROR_SEVERAL = 'Há várias oportunidades com esse nome. Qual delas?';

  /**
   * The deal the rep asks about.
   */
  public class Request {
    @InvocableVariable(
      label='Oportunidade'
      description='Id ou nome da oportunidade, ou o nome da conta'
      required=true
    )
    public String oportunidade;
  }

  /**
   * The facts, or why there are none.
   */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso;
    @InvocableVariable(
      label='Erro'
      description='Mensagem para o comercial quando não há contexto'
    )
    public String erro;
    @InvocableVariable(
      label='Contexto'
      description='Factos da oportunidade: dados, conta, atividade, decisor, compras, semelhantes, risco, alerta e probabilidade de sucesso'
    )
    public String contexto;
    @InvocableVariable(
      label='Candidatos'
      description='Uma oportunidade por linha quando o nome não é único'
    )
    public String candidatos;
    @InvocableVariable(label='Id da oportunidade')
    public Id opportunityId;
  }

  /**
   * Builds the context of each requested deal.
   * @param requests Deals by Id or name
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA Contexto da oportunidade'
    description='Devolve os factos de uma oportunidade (do Salesforce, nada inventado): fase, valor, conta, atividade, decisor, compras, oportunidades semelhantes, risco, alerta e probabilidade de sucesso com os fatores.'
    category='LOBA'
  )
  public static List<Response> obter(List<Request> requests) {
    List<String> terms = new List<String>();
    for (Request request : requests) {
      terms.add(request.oportunidade);
    }
    Map<String, LOBA_Pesquisa.Matches> matches = LOBA_Pesquisa.opportunities(
      terms
    );
    Set<Id> found = new Set<Id>();
    for (LOBA_Pesquisa.Matches match : matches.values()) {
      if (match.ids.size() == 1) {
        found.add(match.ids[0]);
      }
    }
    Map<Id, String> textById = contextTexts(found);

    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      responses.add(
        respond(
          request.oportunidade,
          matches.get(request.oportunidade),
          textById
        )
      );
    }
    return responses;
  }

  private static Response respond(
    String term,
    LOBA_Pesquisa.Matches match,
    Map<Id, String> textById
  ) {
    Response response = new Response();
    response.sucesso = false;
    if (String.isBlank(term)) {
      response.erro = ERROR_BLANK;
    } else if (match == null || match.ids.isEmpty()) {
      response.erro = ERROR_NOT_FOUND + term.trim() + '.';
    } else if (match.ids.size() > 1) {
      response.erro = ERROR_SEVERAL;
      response.candidatos = String.join(match.labels, '\n');
    } else if (!textById.containsKey(match.ids[0])) {
      response.erro = ERROR_NOT_FOUND + term.trim() + '.';
    } else {
      response.sucesso = true;
      response.opportunityId = match.ids[0];
      response.contexto = textById.get(match.ids[0]);
    }
    return response;
  }

  /** Context, risk, alert and probability of each deal, as the agent reads them. */
  private static Map<Id, String> contextTexts(Set<Id> opportunityIds) {
    Map<Id, String> textById = new Map<Id, String>();
    if (opportunityIds.isEmpty()) {
      return textById;
    }
    Map<Id, LOBA_OpportunityContext> contexts;
    try {
      contexts = LOBA_OpportunityContextService.getContexts(opportunityIds);
    } catch (LOBA_OpportunityContextService.ContextException e) {
      return textById;
    }
    LOBA_RiskRules rules = LOBA_RiskRules.load();
    Map<String, Decimal> stages = LOBA_Probabilidade.stageProbabilities();
    Map<Id, LOBA_Alerta__c> alerts = latestAlerts(contexts.keySet());
    for (LOBA_OpportunityContext context : contexts.values()) {
      LOBA_RiskScoringService.Result risk = LOBA_RiskScoringService.score(
        context,
        rules
      );
      textById.put(
        context.opportunityId,
        String.join(
          new List<String>{
            LOBA_OpportunityContextFormatter.format(context),
            riskLine(context, risk),
            alertLine(alerts.get(context.opportunityId)),
            LOBA_Probabilidade.estimate(context, risk, stages).text()
          },
          '\n'
        )
      );
    }
    return textById;
  }

  private static String riskLine(
    LOBA_OpportunityContext context,
    LOBA_RiskScoringService.Result risk
  ) {
    if (context.isClosed == true) {
      return 'RISCO — oportunidade fechada';
    }
    String line =
      'RISCO ' +
      LOBA_PicklistLabels.labelOf(Opportunity.LOBA_Risco_Nivel__c, risk.level) +
      ' ' +
      risk.score;
    return risk.reasons.isEmpty()
      ? line + ': sem sinais de risco'
      : line + ': ' + String.join(risk.reasons, '; ');
  }

  private static String alertLine(LOBA_Alerta__c alert) {
    if (alert == null) {
      return 'ALERTA nenhum';
    }
    List<String> parts = new List<String>{
      'ALERTA ' +
      LOBA_PicklistLabels.labelOf(
        LOBA_Alerta__c.LOBA_Estado__c,
        alert.LOBA_Estado__c
      ) +
      ' desde ' +
      when(alert.CreatedDate)
    };
    if (alert.LOBA_Email_Enviado_Em__c != null) {
      parts.add('email ao comercial enviado');
    }
    if (alert.LOBA_Escalado_Em__c != null) {
      parts.add('escalado ao gestor');
    }
    if (alert.LOBA_Tratado_Em__c != null) {
      parts.add(
        'tratado a ' +
          when(alert.LOBA_Tratado_Em__c) +
          ' (' +
          LOBA_PicklistLabels.labelOf(
            LOBA_Alerta__c.LOBA_Como_Tratado__c,
            alert.LOBA_Como_Tratado__c
          ) +
          ')'
      );
    }
    return String.join(parts, ', ');
  }

  /** The most recent alert of each deal. */
  private static Map<Id, LOBA_Alerta__c> latestAlerts(Set<Id> opportunityIds) {
    Map<Id, LOBA_Alerta__c> latest = new Map<Id, LOBA_Alerta__c>();
    for (LOBA_Alerta__c alert : [
      SELECT
        LOBA_Oportunidade__c,
        CreatedDate,
        LOBA_Estado__c,
        LOBA_Email_Enviado_Em__c,
        LOBA_Escalado_Em__c,
        LOBA_Tratado_Em__c,
        LOBA_Como_Tratado__c
      FROM LOBA_Alerta__c
      WHERE LOBA_Oportunidade__c IN :opportunityIds
      WITH USER_MODE
      ORDER BY CreatedDate DESC
    ]) {
      if (!latest.containsKey(alert.LOBA_Oportunidade__c)) {
        latest.put(alert.LOBA_Oportunidade__c, alert);
      }
    }
    return latest;
  }

  private static String when(Datetime moment) {
    return moment.format('dd/MM/yyyy HH:mm', 'Europe/Lisbon');
  }
}
