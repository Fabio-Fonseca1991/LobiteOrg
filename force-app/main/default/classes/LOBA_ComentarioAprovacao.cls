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
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      Response response = new Response();
      LOBA_PropostaPesquisa.Encontrada found = LOBA_PropostaPesquisa.find(
        request.proposta
      );
      if (found.proposta == null) {
        response.erro = found.erro;
      } else {
        response.sucesso = true;
        response.comentario = latest(found.proposta);
      }
      responses.add(response);
    }
    return responses;
  }

  private static String latest(Quote q) {
    List<ProcessInstance> processes = [
      SELECT
        Id,
        Status,
        CreatedDate,
        (
          SELECT StepStatus, Comments, Actor.Name, CreatedDate
          FROM Steps
          ORDER BY CreatedDate DESC, Id DESC
        )
      FROM ProcessInstance
      WHERE TargetObjectId = :q.Id
      ORDER BY CreatedDate DESC
      LIMIT 1
    ];
    if (processes.isEmpty()) {
      return 'Ainda sem decisão: a proposta nº ' +
        q.QuoteNumber +
        ' não foi submetida para aprovação.';
    }
    for (ProcessInstanceStep step : processes[0].Steps) {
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
      LOBA_OpportunityContextFormatter.formatDate(
        processes[0].CreatedDate.date()
      ) +
      '.';
  }
}
