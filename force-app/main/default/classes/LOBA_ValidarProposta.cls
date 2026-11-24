/**
 * Agent action "LOBA Validar proposta" (also behind the Quote's «Validar proposta» button): the rep confirms he
 * checked the prices, the risks and the doubts; the Draft quote is marked validated, by him, now. It then says whether
 * his manager must approve before he presents it; when not, the Quote trigger has already made it Approved. Only a
 * Draft; any later change to a line or discount clears it.
 */
public with sharing class LOBA_ValidarProposta {
  public static String ERROR_NOT_DRAFT {
    get {
      return 'Só se valida uma proposta em ' +
        LOBA_QuoteStatus.rotulo(DRAFT) +
        '.';
    }
  }
  private static final String DRAFT = LOBA_QuoteStatus.DRAFT;

  /** The quote. */
  public class Request {
    @InvocableVariable(
      label='Proposta'
      description='Id ou número da proposta, ou o nome da oportunidade'
      required=true
    )
    public String proposta;
  }

  /** What happened. */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso = false;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(label='Resumo')
    public String resumo;
    @InvocableVariable(label='Precisa de aprovação')
    public Boolean precisaAprovacao = false;
    @InvocableVariable(
      label='Id da proposta (texto)'
      description='A proposta, para a ação padrão Submit for Approval'
    )
    public String propostaId = '';
    @InvocableVariable(
      label='Pode submeter'
      description='Verdadeiro quando o comercial pode enviar a proposta ao gestor (ação padrão Submit for Approval)'
    )
    public Boolean podeSubmeter = false;
    @InvocableVariable(
      label='Porque não pode submeter'
      description='O motivo em pt-PT quando não pode, vazio quando pode'
    )
    public String motivoSubmeter = '';
  }

  /**
   * Fills the agent's gate for the standard Submit for Approval action (the rule is LOBA_SubmeterAprovacao's).
   * @param response The response to fill
   * @param q The quote as it is now
   */
  public static void gate(Response response, Quote q) {
    String reason = LOBA_SubmeterAprovacao.motivoParaNaoSubmeter(q);
    response.propostaId = q.Id;
    response.podeSubmeter = reason == null;
    response.motivoSubmeter = reason ?? '';
  }

  /**
   * Validates each quote.
   * @param requests Quotes
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA Validar proposta'
    description='Marca a proposta em Rascunho como validada pelo comercial (preços, riscos e dúvidas revistos) e diz se precisa de aprovação do gestor. Só depois do OK do comercial.'
    category='LOBA'
  )
  public static List<Response> validar(List<Request> requests) {
    List<String> terms = new List<String>();
    for (Request request : requests) {
      terms.add(request.proposta);
    }
    List<LOBA_PropostaPesquisa.Encontrada> found = LOBA_PropostaPesquisa.findAll(
      terms
    );
    List<Response> responses = new List<Response>();
    // One update per quote, even when two requests name the same one.
    Map<Id, Quote> updates = new Map<Id, Quote>();
    for (Integer i = 0; i < requests.size(); i++) {
      Response response = new Response();
      responses.add(response);
      Quote q = found[i].proposta;
      if (q == null) {
        response.erro = found[i].erro;
      } else if (q.Status != DRAFT) {
        response.erro = ERROR_NOT_DRAFT;
      } else {
        // Who and when are stamped by the Quote trigger: the rep can't edit them.
        updates.put(q.Id, new Quote(Id = q.Id, LOBA_Validada__c = true));
      }
    }
    Map<Id, String> failed = new Map<Id, String>();
    List<Quote> rows = updates.values();
    List<Database.SaveResult> results = Database.update(
      rows,
      false,
      AccessLevel.USER_MODE
    );
    for (Integer i = 0; i < rows.size(); i++) {
      if (!results[i].isSuccess()) {
        failed.put(rows[i].Id, results[i].getErrors()[0].getMessage());
      }
    }
    Map<Id, Quote> validated = new Map<Id, Quote>(
      [
        SELECT
          Id,
          QuoteNumber,
          Status,
          LOBA_Validada__c,
          LOBA_Precisa_Aprovacao__c,
          LOBA_Plano_Pagamento__c
        FROM Quote
        WHERE Id IN :updates.keySet()
        WITH USER_MODE
      ]
    );
    for (Integer i = 0; i < requests.size(); i++) {
      Quote q = found[i].proposta;
      Response response = responses[i];
      if (q == null || !updates.containsKey(q.Id)) {
        continue;
      }
      if (failed.containsKey(q.Id)) {
        response.erro = failed.get(q.Id);
        continue;
      }
      Quote after = validated.get(q.Id);
      response.sucesso = true;
      response.precisaAprovacao = after.LOBA_Precisa_Aprovacao__c;
      response.resumo =
        'Proposta nº ' +
        after.QuoteNumber +
        ' validada por ti. ' +
        (response.precisaAprovacao
          ? 'Precisa de aprovação do teu gestor antes de a apresentares.'
          : 'Não precisa de aprovação do gestor: está ' +
            LOBA_QuoteStatus.rotulo(after.Status) +
            ' e podes apresentá-la ao cliente.') +
        (String.isBlank(after.LOBA_Plano_Pagamento__c)
          ? ''
          : '\nPagamento: ' + after.LOBA_Plano_Pagamento__c);
      gate(response, after);
    }
    return responses;
  }
}
