/**
 * Agent action "LOBA Comentário da aprovação" (Passo 7): the manager's latest decision on a quote, who, when and his
 * comment, read from the standard approval history (a rejection's comment lives only there). Without history it reads
 * the quote itself: approved before the Quotation Manager (the sample data ticks Aprovada and can't load history
 * rows), no approval needed, not validated yet, or validated and not submitted. An approval that a later change undid
 * (LOBA_QuoteHandler: the quote went back to Draft) is named as such, followed by what the quote needs now. Read-only.
 * Clone of LOBA_ComentarioAprovacao (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_ComentarioAprovacao {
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
    label='LOBA PR Comentário da aprovação'
    description='Diz a última decisão do gestor sobre a proposta (aprovada, rejeitada ou retirada), quem, quando e o comentário. Não grava nada.'
    category='LOBA'
  )
  public static List<Response> ler(List<Request> requests) {
    List<String> terms = new List<String>();
    for (Request request : requests) {
      terms.add(request.proposta);
    }
    List<LOBA_PR_PropostaPesquisa.Encontrada> found = LOBA_PR_PropostaPesquisa.findAll(
      terms
    );
    Set<Id> quoteIds = new Set<Id>();
    for (LOBA_PR_PropostaPesquisa.Encontrada one : found) {
      if (one.proposta != null) {
        quoteIds.add(one.proposta.Id);
      }
    }
    Map<Id, ProcessInstance> latestByQuote = latestProcesses(quoteIds);
    List<Response> responses = new List<Response>();
    for (LOBA_PR_PropostaPesquisa.Encontrada one : found) {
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
      return withoutHistory(q);
    }
    for (ProcessInstanceStep step : process.Steps) {
      if (DECISION.containsKey(step.StepStatus)) {
        // Not «decision»: Apex names ignore case, and the map is DECISION.
        String decided =
          DECISION.get(step.StepStatus) +
          ' por ' +
          step.Actor.Name +
          ' a ' +
          LOBA_PR_OpportunityContextFormatter.formatDate(
            step.CreatedDate.date()
          ) +
          (String.isBlank(step.Comments)
            ? ', sem comentário.'
            : ': «' + step.Comments + '»');
        if (step.StepStatus == 'Approved' && q.LOBA_Aprovada__c != true) {
          return decided +
            ' Depois disso a proposta mudou e essa aprovação deixou de valer. ' +
            needs(q);
        }
        return decided;
      }
    }
    return 'Ainda sem decisão do gestor: em aprovação desde ' +
      LOBA_PR_OpportunityContextFormatter.formatDate(
        process.CreatedDate.date()
      ) +
      '.';
  }

  /**
   * What the quote itself says when it has no approval history. Grande Real's quote was approved before Passo 7: the
   * agent must not say it was never submitted (2026-11-02).
   */
  private static String withoutHistory(Quote q) {
    String quote = 'a proposta nº ' + q.QuoteNumber;
    if (q.LOBA_Aprovada__c == true) {
      return 'Aprovada' +
        (q.LOBA_Aprovada_Em__c == null
          ? ''
          : ' a ' +
            LOBA_PR_OpportunityContextFormatter.formatDate(
              q.LOBA_Aprovada_Em__c.date()
            )) +
        ': ' +
        quote +
        ' está aprovada pelo gestor, sem histórico de aprovação no Salesforce (aprovação anterior ao Quotation Manager), por isso sem comentário.';
    }
    return needs(q);
  }

  /** What a quote without the manager's approval needs: nothing under the limits, else validating and submitting. */
  private static String needs(Quote q) {
    String quote = 'a proposta nº ' + q.QuoteNumber;
    if (q.LOBA_Precisa_Aprovacao__c != true) {
      LOBA_PR_RegrasProposta.Limites limits = LOBA_PR_RegrasProposta.get();
      return 'Sem aprovação: ' +
        quote +
        ' não precisa de aprovação do gestor (total até ' +
        LOBA_PR_OpportunityContextFormatter.formatMoney(
          limits.limiteAprovacao
        ) +
        ' e descontos até ' +
        LOBA_PR_PropostaContexto.num(limits.descontoSemAprovacao) +
        ' %).';
    }
    if (q.LOBA_Validada__c != true) {
      return 'Ainda sem decisão: ' +
        quote +
        ' precisa de aprovação do gestor, mas ainda não foi validada nem submetida.';
    }
    return 'Ainda sem decisão: ' +
      quote +
      ' está validada e precisa de aprovação do gestor, mas ainda não foi submetida.';
  }
}
