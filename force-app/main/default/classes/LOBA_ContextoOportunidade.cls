/**
 * Agent action "LOBA Contexto da oportunidade" (Passo 6): everything the Agente Comercial may say about one
 * deal, as text. The Passo 4 context (deal, account, activity, decision-maker, purchases, similar deals,
 * "sem dados"), plus the risk and its reasons, the latest risk alert and the probability of success with its
 * factors. A deal in Proposta also gets its pitch (LOBA_Pitch); any open deal gets it when asked. The client emails
 * the rep hasn't answered on the deal come last (LOBA_EmailsPorResponder), with the client's words marked as his; for
 * the pitch practice (treino), whose facts go into the agent's instructions, without them. Finds the deal by Id or
 * name among those the rep can see, or from the record open on his page (a quote's deal, an account's open deals);
 * several matches come back as candidates.
 */
public with sharing class LOBA_ContextoOportunidade {
  public static final String ERROR_BLANK = 'Indica a oportunidade.';
  public static final String ERROR_NOT_FOUND = 'Oportunidade não encontrada ou sem acesso: ';
  public static final String ERROR_SEVERAL = 'Há várias oportunidades com esse nome. Qual delas?';
  public static final String ERROR_NO_OPEN_DEAL = 'Esta conta não tem oportunidades abertas.';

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
    @InvocableVariable(
      label='Pitch'
      description='Verdadeiro para juntar o pitch (argumentos, objeções e pedido) em qualquer fase; na fase Proposta vem sempre'
    )
    public Boolean pitch;
    @InvocableVariable(
      label='Treino'
      description='Verdadeiro para o treino de pitch: os emails do cliente por responder vêm sem o texto dele'
    )
    public Boolean treino;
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
    @InvocableVariable(
      label='Oportunidade'
      description='O registo da oportunidade, que o painel mostra como cartão para a abrir'
    )
    public Opportunity registo;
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
    Map<String, LOBA_Pesquisa.Matches> matches = LOBA_Pesquisa.opportunitiesOrPage(
      terms
    );
    Set<Id> found = new Set<Id>();
    Set<Id> pitchAsked = new Set<Id>();
    for (Request request : requests) {
      LOBA_Pesquisa.Matches match = matches.get(request.oportunidade);
      if (match != null && match.ids.size() == 1) {
        found.add(match.ids[0]);
        if (request.pitch == true) {
          pitchAsked.add(match.ids[0]);
        }
      }
    }
    Map<Id, Facts> factsById = collectFacts(found, pitchAsked);

    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      responses.add(
        respond(request, matches.get(request.oportunidade), factsById)
      );
    }
    return responses;
  }

  private static Response respond(
    Request request,
    LOBA_Pesquisa.Matches match,
    Map<Id, Facts> factsById
  ) {
    String term = request.oportunidade;
    Response response = new Response();
    response.sucesso = false;
    if (String.isBlank(term)) {
      response.erro = ERROR_BLANK;
    } else if (match == null || match.ids.isEmpty()) {
      response.erro = LOBA_Pesquisa.recordId(term)?.getSobjectType() ==
        Account.SObjectType
        ? ERROR_NO_OPEN_DEAL
        : ERROR_NOT_FOUND + term.trim() + '.';
    } else if (match.ids.size() > 1) {
      response.erro = ERROR_SEVERAL;
      response.candidatos = String.join(match.labels, '\n');
    } else if (!factsById.containsKey(match.ids[0])) {
      response.erro = ERROR_NOT_FOUND + term.trim() + '.';
    } else {
      Facts found = factsById.get(match.ids[0]);
      response.sucesso = true;
      response.opportunityId = match.ids[0];
      response.registo = found.record;
      String emails = request.treino == true
        ? found.emailsWithoutText
        : found.emails;
      response.contexto =
        found.text +
        (emails == null ? '' : '\n' + emails) +
        (found.pitch != null && (request.pitch == true || found.proposalStage)
          ? '\n' + found.pitch
          : '');
    }
    return response;
  }

  /** What the agent reads about one deal. */
  private class Facts {
    String text;
    /** The client emails waiting on the deal: with the client's words for the analysis, without them for the practice. */
    String emails;
    String emailsWithoutText;
    /** Built only for the deals that need it. */
    String pitch;
    /** Open and in Proposta: the pitch comes without being asked. */
    Boolean proposalStage;
    /** The deal as a record, for its card in the conversation. */
    Opportunity record;
  }

  /** Context, risk, alert and probability of each deal, as the agent reads them, and the pitch where needed. */
  private static Map<Id, Facts> collectFacts(
    Set<Id> opportunityIds,
    Set<Id> pitchAsked
  ) {
    Map<Id, Facts> factsById = new Map<Id, Facts>();
    if (opportunityIds.isEmpty()) {
      return factsById;
    }
    Map<Id, LOBA_OpportunityContext> contexts;
    try {
      contexts = LOBA_OpportunityContextService.getContexts(opportunityIds);
    } catch (LOBA_OpportunityContextService.ContextException e) {
      return factsById;
    }
    LOBA_RiskRules rules = LOBA_RiskRules.load();
    Map<String, Decimal> stages = LOBA_Probabilidade.stageProbabilities();
    Map<Id, LOBA_Alerta__c> alerts = LOBA_AgentSelector.selectLatestAlerts(
      contexts.keySet()
    );
    Set<Id> pitchIds = new Set<Id>(pitchAsked);
    for (LOBA_OpportunityContext context : contexts.values()) {
      if (isProposalStage(context)) {
        pitchIds.add(context.opportunityId);
      }
    }
    pitchIds.retainAll(contexts.keySet());
    Map<Id, Opportunity> pitchRecords = pitchRecords(pitchIds);
    Datetime now = Datetime.now();
    Map<Id, List<LOBA_EmailsPrioridade.Email>> waiting = waitingEmails(
      contexts.keySet(),
      now
    );
    for (LOBA_OpportunityContext context : contexts.values()) {
      LOBA_RiskScoringService.Result risk = LOBA_RiskScoringService.score(
        context,
        rules
      );
      Facts found = new Facts();
      found.proposalStage = isProposalStage(context);
      found.record = LOBA_Cartoes.opportunity(context);
      found.text = String.join(
        new List<String>{
          LOBA_OpportunityContextFormatter.format(context),
          riskLine(context, risk),
          alertLine(alerts.get(context.opportunityId)),
          LOBA_Probabilidade.estimate(context, risk, stages).text()
        },
        '\n'
      );
      List<LOBA_EmailsPrioridade.Email> emails = waiting.get(
        context.opportunityId
      );
      if (emails != null) {
        found.emails = emailLines(emails, now, true);
        found.emailsWithoutText = emailLines(emails, now, false);
      }
      if (pitchIds.contains(context.opportunityId)) {
        Opportunity record = pitchRecords.get(context.opportunityId);
        found.pitch = LOBA_Pitch.build(
            context,
            record,
            doubtsOf(record, context.proposal),
            Date.today()
          )
          .text();
      }
      factsById.put(context.opportunityId, found);
    }
    return factsById;
  }

  /** The rep's unanswered client emails on these deals; without access to emails, none. */
  private static Map<Id, List<LOBA_EmailsPrioridade.Email>> waitingEmails(
    Set<Id> opportunityIds,
    Datetime now
  ) {
    Map<Id, List<LOBA_EmailsPrioridade.Email>> byDeal = new Map<Id, List<LOBA_EmailsPrioridade.Email>>();
    List<LOBA_EmailsPrioridade.Email> pending;
    try {
      pending = LOBA_EmailsPorResponder.pending(UserInfo.getUserId(), now);
    } catch (QueryException e) {
      return byDeal;
    }
    for (LOBA_EmailsPrioridade.Email email : pending) {
      if (!opportunityIds.contains(email.opportunityId)) {
        continue;
      }
      if (!byDeal.containsKey(email.opportunityId)) {
        byDeal.put(
          email.opportunityId,
          new List<LOBA_EmailsPrioridade.Email>()
        );
      }
      byDeal.get(email.opportunityId).add(email);
    }
    return byDeal;
  }

  /** One EMAIL POR RESPONDER line per email, with or without the client's words. */
  private static String emailLines(
    List<LOBA_EmailsPrioridade.Email> emails,
    Datetime now,
    Boolean withText
  ) {
    List<String> lines = new List<String>();
    for (LOBA_EmailsPrioridade.Email email : emails) {
      lines.add(LOBA_EmailsPrioridade.contextLine(email, now, withText));
    }
    return String.join(lines, '\n');
  }

  private static Boolean isProposalStage(LOBA_OpportunityContext context) {
    return context.isClosed != true &&
      context.stage == LOBA_Pitch.STAGE_PROPOSAL;
  }

  /** Without access to one of the extra fields, the pitch still comes from the context alone. */
  private static Map<Id, Opportunity> pitchRecords(Set<Id> opportunityIds) {
    try {
      return LOBA_AgentSelector.selectPitchFacts(opportunityIds);
    } catch (QueryException e) {
      return new Map<Id, Opportunity>();
    }
  }

  /** The doubts recorded on the proposal the context shows. */
  private static String doubtsOf(
    Opportunity record,
    LOBA_OpportunityContext.Proposal proposal
  ) {
    if (record == null || proposal == null) {
      return null;
    }
    for (Quote version : record.Quotes) {
      if (version.Id == proposal.quoteId) {
        return version.LOBA_Duvidas__c;
      }
    }
    return null;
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

  private static String when(Datetime moment) {
    return moment.format('dd/MM/yyyy HH:mm', LOBA_Config.timeZoneId());
  }
}
