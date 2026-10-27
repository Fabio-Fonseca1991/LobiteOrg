/**
 * Agent action "LOBA Comentário da aprovação" (Passo 7): the manager's latest decision on a quote, who, when and his
 * comment, read from the standard approval history (a rejection's comment lives only there). Read-only.
 */
public with sharing class LOBA_ComentarioAprovacao {
  private static final Map<String, String> DECISION = new Map<String, String>{
    'Approved' => 'Aprovada',
    'Rejected' => 'Rejeitada',
    'Removed' => 'Retirada'
  };

  /** The quote. */
  public class Request {
    @InvocableVariable(
      label='Proposta'
      description='Id ou número da proposta, ou o nome da oportunidade'
      required=true
    )
    public String proposta;
  }

  /** The decision, or why there is none. */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso = false;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(
      label='Comentário'
      description='A última decisão do gestor, quem, quando e o comentário'
    )
    public String comentario;
  }

  /**
   * Reads each quote's latest decision.
   * @param requests Quotes
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA Comentário da aprovação'
    description='Diz a última decisão do gestor sobre a proposta (aprovada, rejeitada ou retirada), quem, quando e o comentário. Não grava nada.'
    category='LOBA'
  )
  public static List<Response> ler(List<Request> requests) {
    List<String> terms = new List<String>();
    for (Request request : requests) {
      terms.add(request.proposta);
    }
    List<LOBA_PropostaPesquisa.Encontrada> found = LOBA_PropostaPesquisa.findAll(
      terms
    );
    Set<Id> quoteIds = new Set<Id>();
    for (LOBA_PropostaPesquisa.Encontrada one : found) {
      if (one.proposta != null) {
        quoteIds.add(one.proposta.Id);
      }
    }
    Map<Id, ProcessInstance> latestByQuote = latestProcesses(quoteIds);
    List<Response> responses = new List<Response>();
    for (LOBA_PropostaPesquisa.Encontrada one : found) {
      Response response = new Response();
      if (one.proposta == null) {
        response.erro = one.erro;
      } else {
        response.sucesso = true;
        response.comentario = latest(
          one.proposta,
          latestByQuote.get(one.proposta.Id)
        );
      }
      responses.add(response);
    }
    return responses;
  }

  /** Each quote's latest approval, with its steps, in one query. */
  private static Map<Id, ProcessInstance> latestProcesses(Set<Id> quoteIds) {
    Map<Id, ProcessInstance> latest = new Map<Id, ProcessInstance>();
    if (quoteIds.isEmpty()) {
      return latest;
    }
    for (ProcessInstance process : [
      SELECT
        Id,
        Status,
        CreatedDate,
        TargetObjectId,
        (
          SELECT StepStatus, Comments, Actor.Name, CreatedDate
          FROM Steps
          ORDER BY CreatedDate DESC, Id DESC
        )
      FROM ProcessInstance
      WHERE TargetObjectId IN :quoteIds
      ORDER BY CreatedDate DESC
    ]) {
      if (!latest.containsKey(process.TargetObjectId)) {
        latest.put(process.TargetObjectId, process);
      }
    }
    return latest;
  }

  private static String latest(Quote q, ProcessInstance process) {
    if (process == null) {
      return 'Ainda sem decisão: a proposta nº ' +
        q.QuoteNumber +
        ' não foi submetida para aprovação.';
    }
    for (ProcessInstanceStep step : process.Steps) {
      if (DECISION.containsKey(step.StepStatus)) {
        return DECISION.get(step.StepStatus) +
          ' por ' +
          step.Actor.Name +
          ' a ' +
          LOBA_OpportunityContextFormatter.formatDate(step.CreatedDate.date()) +
          (String.isBlank(step.Comments)
            ? ', sem comentário.'
            : ': «' + step.Comments + '»');
      }
    }
    return 'Ainda sem decisão do gestor: em aprovação desde ' +
      LOBA_OpportunityContextFormatter.formatDate(process.CreatedDate.date()) +
      '.';
  }
}
