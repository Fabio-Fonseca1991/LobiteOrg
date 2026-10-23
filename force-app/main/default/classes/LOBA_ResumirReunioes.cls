/**
 * Agent action "LOBA Resumir reuniões" (Passo 7): saves on the deal the short summary the agent wrote from the meeting
 * and call notes «LOBA Ler proposta» returned, labelled as the agent's text, never presented as facts. Fábio asked for
 * numbers plus a written summary (2026-10-22); the numbers are LOBA_ResumoReunioes'. The rep writes his own deal.
 */
public with sharing class LOBA_ResumirReunioes {
  public static final String LABEL = 'Resumo das notas das reuniões (gerado pelo agente):\n';
  public static final String ERROR_BLANK = 'Escreve o resumo das notas.';
  public static final Integer MAX_LENGTH = 2000;

  /** The deal and the summary. */
  public class Request {
    @InvocableVariable(
      label='Oportunidade'
      description='Id ou nome da oportunidade'
      required=true
    )
    public String oportunidade;
    @InvocableVariable(
      label='Resumo'
      description='Resumo curto, só com o que as notas das reuniões e chamadas dizem'
      required=true
    )
    public String resumo;
  }

  /** What was saved, or why not. */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso = false;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(label='Resumo')
    public String resumo;
  }

  /**
   * Saves each deal's summary.
   * @param requests Deals and summaries
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA Resumir reuniões'
    description='Grava na oportunidade o resumo das notas das reuniões e chamadas, marcado como texto do agente. Só depois do OK do comercial.'
    category='LOBA'
  )
  public static List<Response> resumir(List<Request> requests) {
    List<String> terms = new List<String>();
    for (Request request : requests) {
      terms.add(request.oportunidade);
    }
    Map<String, LOBA_Pesquisa.Matches> matches = LOBA_Pesquisa.opportunities(
      terms
    );
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      Response response = new Response();
      LOBA_Pesquisa.Matches match = matches.get(request.oportunidade);
      if (String.isBlank(request.resumo)) {
        response.erro = ERROR_BLANK;
      } else if (match == null || match.ids.size() != 1) {
        response.erro = match != null &&
          match.ids.size() > 1
          ? LOBA_LerProposta.ERROR_SEVERAL
          : LOBA_LerProposta.ERROR_NOT_FOUND +
            (request.oportunidade ?? '').trim() +
            '.';
      } else {
        String text = (LABEL + request.resumo.trim()).left(MAX_LENGTH);
        try {
          Database.update(
            new Opportunity(
              Id = match.ids[0],
              LOBA_Resumo_Reunioes__c = text,
              LOBA_Resumo_Reunioes_Em__c = Datetime.now()
            ),
            AccessLevel.USER_MODE
          );
          response.sucesso = true;
          response.resumo = 'Resumo das reuniões guardado na oportunidade.';
        } catch (DmlException e) {
          response.erro = e.getDmlMessage(0);
        }
      }
      responses.add(response);
    }
    return responses;
  }
}
