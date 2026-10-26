/**
 * Agent action "LOBA Estado da proposta" (Passo 7): after the rep's OK, the quote is presented to the client, accepted
 * or denied. A denial needs the reason, read from the rep's words into the six recorded reasons (never guessed: an
 * unclear reason is asked back), and the client's words as he tells them. The Quote rules decide what is allowed;
 * their pt-PT message comes back as it is.
 */
public with sharing class LOBA_EstadoProposta {
  public static final String ERROR_STATE = 'Indica o estado: apresentada, aceite ou recusada.';
  public static final String ERROR_REASON =
    'Não percebi o motivo: escolhe entre Preço, Concorrência, Prazo de entrega, Eficiência energética, ' +
    'Projeto adiado ou Sem orçamento.';
  private static final String DENIED = 'Denied';
  private static final String PROPOSE = 'propor';
  private static final Map<String, String> STATE_WORDS = new Map<String, String>{
    'apresentada' => 'Presented',
    'apresentar' => 'Presented',
    'enviada' => 'Presented',
    'aceite' => 'Accepted',
    'aceita' => 'Accepted',
    'aceitou' => 'Accepted',
    'ganha' => 'Accepted',
    'recusada' => DENIED,
    'recusou' => DENIED,
    'perdida' => DENIED
  };
  /** Reason → words that say it, checked in this order («sem orçamento» before «orçamento» means price). */
  private static final List<List<String>> REASON_WORDS = new List<List<String>>{
    new List<String>{
      'Sem orcamento',
      'sem orcamento',
      'sem verba',
      'sem dinheiro',
      'nao tem orcamento'
    },
    new List<String>{
      'Projeto adiado',
      'adia',
      'adiou',
      'mais tarde',
      'proximo ano',
      'para o ano',
      'suspen'
    },
    new List<String>{
      'Concorrencia',
      'concorr',
      'outro fornecedor',
      'outra empresa',
      'outra proposta'
    },
    new List<String>{
      'Prazo de entrega',
      'prazo',
      'entrega',
      'demora',
      'a tempo'
    },
    new List<String>{
      'Eficiencia energetica',
      'consumo',
      'energ',
      'eficien',
      'gasta'
    },
    new List<String>{
      'Preco',
      'caro',
      'preco',
      'barato',
      'desconto',
      'custo',
      'valor'
    }
  };

  /** The quote, the new state and, for a denial, why and what the client said. */
  public class Request {
    @InvocableVariable(
      label='Proposta'
      description='Id ou número da proposta, ou o nome da oportunidade'
      required=true
    )
    public String proposta;
    @InvocableVariable(
      label='Estado'
      description='apresentada, aceite ou recusada'
      required=true
    )
    public String estado;
    @InvocableVariable(
      label='Motivo'
      description='Só se recusada: o motivo nas palavras do comercial («achou caro»)'
    )
    public String motivo;
    @InvocableVariable(
      label='Palavras do cliente'
      description='Só se recusada: o que o cliente disse, como o comercial contou'
    )
    public String palavras;
  }

  /** What happened. */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso = false;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(label='Resumo')
    public String resumo;
    @InvocableVariable(
      label='Fase proposta'
      description='A fase que a resposta pede para a oportunidade (LOBA Fase da oportunidade, modo propor); vazia quando fica'
    )
    public String fase = '';
  }

  /**
   * Changes each quote's state.
   * @param requests Quotes and states
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA Estado da proposta'
    description='Marca a proposta como apresentada ao cliente, aceite ou recusada (com o motivo e as palavras do cliente). Só depois do OK do comercial.'
    category='LOBA'
  )
  public static List<Response> mudar(List<Request> requests) {
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      responses.add(change(request));
    }
    return responses;
  }

  /**
   * The recorded reason for the rep's words.
   * @param words The reason as he said it
   * @return LOBA_Motivo_Perda API value, or null when unclear
   */
  public static String reason(String words) {
    String said = LOBA_Pesquisa.plain(words);
    if (said.length() == 0) {
      return null;
    }
    for (List<String> row : REASON_WORDS) {
      if (said == LOBA_Pesquisa.plain(row[0])) {
        return row[0];
      }
      for (Integer i = 1; i < row.size(); i++) {
        if (said.contains(row[i])) {
          return row[0];
        }
      }
    }
    return null;
  }

  private static Response change(Request request) {
    Response response = new Response();
    LOBA_PropostaPesquisa.Encontrada found = LOBA_PropostaPesquisa.find(
      request.proposta
    );
    if (found.proposta == null) {
      response.erro = found.erro;
      return response;
    }
    String status = STATE_WORDS.get(LOBA_Pesquisa.plain(request.estado));
    if (status == null) {
      response.erro = ERROR_STATE;
      return response;
    }
    Quote q = new Quote(Id = found.proposta.Id, Status = status);
    String code;
    if (status == DENIED) {
      code = reason(request.motivo);
      if (code == null) {
        response.erro = ERROR_REASON;
        return response;
      }
      q.LOBA_Motivo_Recusa__c = code;
      q.LOBA_Palavras_Cliente__c = String.isBlank(request.palavras)
        ? null
        : request.palavras.trim().left(255);
    }
    try {
      Database.update(q, AccessLevel.USER_MODE);
    } catch (DmlException e) {
      response.erro = e.getDmlMessage(0);
      return response;
    }
    Quote after = [
      SELECT QuoteNumber, ExpirationDate
      FROM Quote
      WHERE Id = :q.Id
      WITH USER_MODE
    ];
    response.sucesso = true;
    if (status == DENIED) {
      response.resumo =
        'Proposta nº ' +
        after.QuoteNumber +
        ' recusada (' +
        LOBA_PicklistLabels.labelOf(Quote.LOBA_Motivo_Recusa__c, code) +
        '): «' +
        q.LOBA_Palavras_Cliente__c +
        '».';
    } else if (status == 'Presented') {
      response.resumo =
        'Proposta nº ' +
        after.QuoteNumber +
        ' apresentada ao cliente: válida até ' +
        LOBA_OpportunityContextFormatter.formatDate(after.ExpirationDate) +
        '.';
    } else {
      response.resumo =
        'Proposta nº ' +
        after.QuoteNumber +
        ' aceite pelo cliente.';
    }
    proposeStage(response, found.proposta.OpportunityId);
    return response;
  }

  /** The stage the answer asks for comes with it, so the agent proposes it in the same reply (moved after an OK). */
  private static void proposeStage(Response response, Id opportunityId) {
    LOBA_FaseOportunidade.Request request = new LOBA_FaseOportunidade.Request();
    request.oportunidade = opportunityId;
    request.modo = PROPOSE;
    LOBA_FaseOportunidade.Response proposed = LOBA_FaseOportunidade.fase(
      new List<LOBA_FaseOportunidade.Request>{ request }
    )[0];
    if (proposed.sucesso != true || String.isBlank(proposed.fase)) {
      return;
    }
    response.fase = proposed.fase;
    Integer cut = proposed.resumo.indexOf(': proponho ');
    response.resumo +=
      ' ' +
      (cut < 0
        ? proposed.resumo
        : proposed.resumo.substring(cut + 2).capitalize());
  }
}
