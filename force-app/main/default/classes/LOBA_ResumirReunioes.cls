/**
 * Agent action "LOBA Resumir reuniões" (Passo 7): saves on the deal the short summary the agent wrote from the meeting
 * and call notes «LOBA Ler proposta» returned, labelled as the agent's text, never presented as facts. Fábio asked for
 * numbers plus a written summary (2026-10-22); the numbers are LOBA_ResumoReunioes'. The rep writes his own deal.
 */
public with sharing class LOBA_ResumirReunioes {
  public static final String LABEL = 'Resumo das notas das reuniões (gerado pelo agente):\n';
  public static final String ERROR_BLANK = 'Escreve o resumo das notas.';
  public static final Integer MAX_LENGTH = 2000;
  private static final String REVIEW = 'rever';

  /** The summary as stored after the label, trimmed to fit the field. */
  private static String clean(String summary) {
    return summary.trim().left(MAX_LENGTH - LABEL.length());
  }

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
    @InvocableVariable(
      label='Modo'
      description='rever: mostra o resumo como fica gravado, sem gravar; vazio: grava'
    )
    public String modo;
  }

  /** What was saved, or why not. */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso = false;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(label='Resumo')
    public String resumo;
    @InvocableVariable(
      label='Texto (como fica gravado)'
      description='O resumo como fica gravado, sem a etiqueta; o agente passa-o sem mudar quando o comercial der o OK'
    )
    public String texto = '';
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
    // The agent sends one request at a time; a Flow that sends more gets the rule's answer for the others.
    if (requests.size() > 1) {
      List<Response> responses = resumir(new List<Request>{ requests[0] });
      for (Integer i = 1; i < requests.size(); i++) {
        Response extra = new Response();
        extra.sucesso = false;
        extra.erro = LOBA_UmaDeCadaVez.ERROR;
        responses.add(extra);
      }
      return responses;
    }
    String off = LOBA_Capacidades.refusal(LOBA_Capacidades.MEETINGS);
    if (off != null && !requests.isEmpty()) {
      Response refused = new Response();
      refused.sucesso = false;
      refused.erro = off;
      return new List<Response>{ refused };
    }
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
      } else if (LOBA_Pesquisa.plain(request.modo) == REVIEW) {
        // Shown before the rep's OK; the agent passes exactly this text back to save.
        response.sucesso = true;
        response.texto = clean(request.resumo);
        response.resumo = 'Resumo a gravar na oportunidade:\n' + response.texto;
      } else {
        String text = LABEL + clean(request.resumo);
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
