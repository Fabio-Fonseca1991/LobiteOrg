/**
 * Agent action "LOBA Validar proposta" (also behind the Quote's «Validar proposta» button): the rep confirms he
 * checked the prices, the risks and the doubts; the Draft quote is marked validated, by him, now. It then says whether
 * his manager must approve before he presents it. Only a Draft; any later change to a line or discount clears it.
 */
public with sharing class LOBA_ValidarProposta {
  public static final String ERROR_NOT_DRAFT = 'Só se valida uma proposta em Rascunho.';
  private static final String DRAFT = 'Draft';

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
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      Response response = new Response();
      LOBA_PropostaPesquisa.Encontrada found = LOBA_PropostaPesquisa.find(
        request.proposta
      );
      Quote q = found.proposta;
      if (q == null) {
        response.erro = found.erro;
      } else if (q.Status != DRAFT) {
        response.erro = ERROR_NOT_DRAFT;
      } else {
        try {
          Database.update(
            new Quote(
              Id = q.Id,
              LOBA_Validada__c = true,
              LOBA_Validada_Por__c = UserInfo.getUserId(),
              LOBA_Validada_Em__c = Datetime.now()
            ),
            AccessLevel.USER_MODE
          );
          response.sucesso = true;
          Quote validated = [
            SELECT Id, Status, LOBA_Validada__c, LOBA_Precisa_Aprovacao__c
            FROM Quote
            WHERE Id = :q.Id
            WITH USER_MODE
          ];
          response.precisaAprovacao = validated.LOBA_Precisa_Aprovacao__c;
          response.resumo =
            'Proposta nº ' +
            q.QuoteNumber +
            ' validada por ti. ' +
            (response.precisaAprovacao
              ? 'Precisa de aprovação do teu gestor antes de a apresentares: queres que a submeta?'
              : 'Não precisa de aprovação: podes apresentá-la ao cliente.');
          gate(response, validated);
        } catch (DmlException e) {
          response.erro = e.getDmlMessage(0);
        }
      }
      responses.add(response);
    }
    return responses;
  }
}
