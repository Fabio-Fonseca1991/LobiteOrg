/**
 * Agent action "LOBA Estado da proposta" (Passo 7): after the rep's OK, the quote is presented to the client, accepted
 * or denied. A denial needs the reason, read from the rep's words into the six recorded reasons (never guessed: an
 * unclear reason is asked back), and the client's words as he tells them. The Quote rules decide what is allowed;
 * their pt-PT message comes back as it is.
 */
public with sharing class LOBA_EstadoProposta {
  public static String ERROR_STATE {
    get {
      return 'Indica o estado: ' +
        readAs(PRESENTED) +
        ', ' +
        readAs(ACCEPTED) +
        ' ou ' +
        readAs(DENIED) +
        '.';
    }
  }
  public static final String ERROR_REASON =
    'Não percebi o motivo: escolhe entre Preço, Concorrência, Prazo de entrega, Eficiência energética, ' +
    'Projeto adiado ou Sem orçamento.';
  private static final String PRESENTED = LOBA_QuoteStatus.PRESENTED;
  private static final String ACCEPTED = LOBA_QuoteStatus.ACCEPTED;
  private static final String DENIED = LOBA_QuoteStatus.DENIED;
  private static final String PROPOSE = 'propor';
  private static final Map<String, String> STATE_WORDS = new Map<String, String>{
    'apresentada' => 'Presented',
    'apresentar' => 'Presented',
    'enviada' => 'Presented',
    'aceite' => 'Accepted',
    'aceita' => 'Accepted',
    'aceitou' => 'Accepted',
    'ganha' => 'Accepted',
    'apresentei' => 'Presented',
    'aceitaram' => 'Accepted',
    'recusada' => DENIED,
    'recusou' => DENIED,
    'recusaram' => DENIED,
    'perdida' => DENIED
  };
  private static final String REVIEW = 'rever';
  /** The proposal step each answer moves the deal to (its synced quote's status). */
  private static final Map<String, String> STEP = new Map<String, String>{
    'Presented' => '7 · Apresentada',
    'Accepted' => '8 · Aceite',
    DENIED => '8 · Recusada'
  };
  public static final String ERROR_REASONS = 'O motivo pode ser {0}: qual foi?';
  public static final String ERROR_TWICE = 'Esta proposta já vai noutro pedido desta chamada.';
  public static final String ERROR_WORDS = 'Falta o que o cliente disse: diz-me as palavras dele.';
  /**
   * Reason → what says it: phrases (with a space) and whole words; a word ending in * takes any ending. Phrases are
   * read first and take their words away from the others («prazo de pagamento» is price, not delivery).
   */
  private static final List<List<String>> REASON_WORDS = new List<List<String>>{
    new List<String>{
      'Sem orcamento',
      'sem orcamento',
      'sem verba',
      'sem dinheiro',
      'nao tem orcamento',
      'nao ha orcamento',
      'falta de orcamento'
    },
    new List<String>{
      'Projeto adiado',
      'adia',
      'adiou',
      'adiaram',
      'adiad*',
      'adiar*',
      'adiamento*',
      'mais tarde',
      'proximo ano',
      'para o ano',
      'ano que vem',
      'suspen*'
    },
    new List<String>{
      'Concorrencia',
      'concorr*',
      'outro fornecedor',
      'outra empresa',
      'outra proposta',
      'outra marca'
    },
    new List<String>{
      'Prazo de entrega',
      'prazo',
      'prazos',
      'entrega*',
      'demora*',
      'a tempo'
    },
    new List<String>{
      'Eficiencia energetica',
      'consum*',
      'consom*',
      'energ*',
      'eficien*',
      'eletricidade'
    },
    new List<String>{
      'Preco',
      'caro',
      'cara',
      'caros',
      'caras',
      'preco*',
      'barat*',
      'desconto*',
      'custo*',
      'valor',
      'valores',
      'prazo de pagamento',
      'prazos de pagamento',
      'condicoes de pagamento',
      'forma de pagamento'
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
    @InvocableVariable(
      label='Modo'
      description='rever: diz o que vai ser registado e confere o motivo e as palavras, sem registar; vazio: regista'
    )
    public String modo;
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
    @InvocableVariable(
      label='Estado lido'
      description='A rever: apresentada, aceite ou recusada, como vai ser registado; o agente passa-o sem mudar'
    )
    public String estadoLido = '';
    @InvocableVariable(
      label='Motivo lido'
      description='A rever, numa recusa: o motivo como vai ser registado; o agente passa-o sem mudar'
    )
    public String motivoLido = '';
    @InvocableVariable(
      label='Palavras lidas'
      description='A rever, numa recusa: as palavras do cliente como vão ser registadas; o agente passa-as sem mudar'
    )
    public String palavrasLidas = '';
    @InvocableVariable(
      label='Etapa'
      description='Depois de registar: a etapa da proposta (7 · Apresentada, 8 · Aceite ou 8 · Recusada)'
    )
    public String etapa = '';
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
    List<String> terms = new List<String>();
    for (Request request : requests) {
      terms.add(request.proposta);
    }
    List<LOBA_PropostaPesquisa.Encontrada> found = LOBA_PropostaPesquisa.findAll(
      terms
    );
    List<Response> responses = new List<Response>();
    Map<Id, Quote> updates = new Map<Id, Quote>();
    Map<Integer, Quote> planned = new Map<Integer, Quote>();
    for (Integer i = 0; i < requests.size(); i++) {
      Response response = new Response();
      responses.add(response);
      Quote q = plan(requests[i], found[i], response);
      if (q == null) {
        continue;
      }
      // The agent shows this line before the rep's OK and passes the values read back unchanged to record.
      if (LOBA_Pesquisa.plain(requests[i].modo) == REVIEW) {
        preview(q, found[i].proposta.QuoteNumber, response);
        continue;
      }
      if (updates.containsKey(q.Id)) {
        response.erro = ERROR_TWICE;
        continue;
      }
      updates.put(q.Id, q);
      planned.put(i, q);
    }
    List<Quote> rows = updates.values();
    List<Database.SaveResult> results = Database.update(
      rows,
      false,
      AccessLevel.USER_MODE
    );
    Map<Id, String> failed = new Map<Id, String>();
    for (Integer k = 0; k < rows.size(); k++) {
      if (!results[k].isSuccess()) {
        failed.put(rows[k].Id, results[k].getErrors()[0].getMessage());
      }
    }
    Map<Id, Quote> after = new Map<Id, Quote>(
      [
        SELECT Id, QuoteNumber, ExpirationDate, OpportunityId
        FROM Quote
        WHERE Id IN :updates.keySet()
        WITH USER_MODE
      ]
    );
    Map<Integer, Id> done = new Map<Integer, Id>();
    for (Integer i : planned.keySet()) {
      Quote q = planned.get(i);
      if (failed.containsKey(q.Id)) {
        responses[i].erro = failed.get(q.Id);
        continue;
      }
      responses[i].sucesso = true;
      responses[i].resumo = summary(q, after.get(q.Id));
      responses[i].etapa = STEP.get(q.Status);
      done.put(i, after.get(q.Id).OpportunityId);
    }
    proposeStages(responses, done);
    return responses;
  }

  /**
   * The recorded reasons the rep's words name: one is the reason; none or several are asked back, never guessed.
   * @param words The reason as he said it
   * @return LOBA_Motivo_Perda API values, in the order of the value set's rows above
   */
  public static List<String> reasons(String words) {
    String said =
      ' ' +
      LOBA_Pesquisa.plain(words).replaceAll('[^a-z0-9]+', ' ').trim() +
      ' ';
    List<String> found = new List<String>();
    if (said.trim().length() == 0) {
      return found;
    }
    for (List<String> row : REASON_WORDS) {
      if (said.trim() == LOBA_Pesquisa.plain(row[0])) {
        return new List<String>{ row[0] };
      }
    }
    Set<String> named = new Set<String>();
    for (List<String> row : REASON_WORDS) {
      for (Integer i = 1; i < row.size(); i++) {
        String phrase = ' ' + row[i] + ' ';
        if (row[i].contains(' ') && said.contains(phrase)) {
          named.add(row[0]);
          said = said.replace(phrase, ' | ');
        }
      }
    }
    List<String> saidWords = said.split(' ');
    for (List<String> row : REASON_WORDS) {
      for (Integer i = 1; i < row.size(); i++) {
        if (!row[i].contains(' ') && says(saidWords, row[i])) {
          named.add(row[0]);
        }
      }
    }
    for (List<String> row : REASON_WORDS) {
      if (named.contains(row[0])) {
        found.add(row[0]);
      }
    }
    return found;
  }

  private static Boolean says(List<String> saidWords, String word) {
    Boolean anyEnding = word.endsWith('*');
    String stem = word.removeEnd('*');
    for (String said : saidWords) {
      if (anyEnding ? said.startsWith(stem) : said == stem) {
        return true;
      }
    }
    return false;
  }

  private static String askBack(List<String> codes) {
    List<String> labels = new List<String>();
    for (String code : codes) {
      labels.add(
        LOBA_PicklistLabels.labelOf(Quote.LOBA_Motivo_Recusa__c, code)
      );
    }
    String last = labels.remove(labels.size() - 1);
    return String.format(
      ERROR_REASONS,
      new List<Object>{ String.join(labels, ', ') + ' ou ' + last }
    );
  }

  /**
   * The status the rep's words name: the words of the answer list, or the word the rep reads for the status (the
   * preview hands it back as it is).
   * @param words The rep's answer
   * @return Presented, Accepted or Denied; null when the words name none
   */
  @TestVisible
  private static String statusOf(String words) {
    String plain = LOBA_Pesquisa.plain(words);
    String status = STATE_WORDS.get(plain);
    if (status != null) {
      return status;
    }
    for (String answer : new List<String>{ PRESENTED, ACCEPTED, DENIED }) {
      if (plain == LOBA_Pesquisa.plain(readAs(answer))) {
        return answer;
      }
    }
    return null;
  }

  /**
   * The state in the words the rep reads, and the action takes back.
   * @param status Presented, Accepted or Denied
   * @return The status word in lower case (Lobite: apresentada, aceite, recusada)
   */
  @TestVisible
  private static String readAs(String status) {
    return LOBA_QuoteStatus.rotulo(status).toLowerCase();
  }

  /** The quote's change for one request, or null with the reason in the response. */
  private static Quote plan(
    Request request,
    LOBA_PropostaPesquisa.Encontrada found,
    Response response
  ) {
    if (found.proposta == null) {
      response.erro = found.erro;
      return null;
    }
    String status = statusOf(request.estado);
    if (status == null) {
      response.erro = ERROR_STATE;
      return null;
    }
    Quote q = new Quote(Id = found.proposta.Id, Status = status);
    if (status == DENIED) {
      List<String> codes = reasons(request.motivo);
      if (codes.size() != 1) {
        response.erro = codes.isEmpty() ? ERROR_REASON : askBack(codes);
        return null;
      }
      q.LOBA_Motivo_Recusa__c = codes[0];
      if (String.isBlank(request.palavras)) {
        response.erro = ERROR_WORDS;
        return null;
      }
      q.LOBA_Palavras_Cliente__c = request.palavras.trim().left(255);
    }
    return q;
  }

  /** What the change will record, in one line for the OK, and the values to pass back. */
  private static void preview(Quote q, String quoteNumber, Response response) {
    response.sucesso = true;
    response.estadoLido = readAs(q.Status);
    response.motivoLido = q.LOBA_Motivo_Recusa__c ?? '';
    response.palavrasLidas = q.LOBA_Palavras_Cliente__c ?? '';
    String what = q.Status == DENIED
      ? ' ' +
        readAs(DENIED) +
        ' (' +
        LOBA_PicklistLabels.labelOf(
          Quote.LOBA_Motivo_Recusa__c,
          q.LOBA_Motivo_Recusa__c
        ) +
        '): «' +
        q.LOBA_Palavras_Cliente__c +
        '».'
      : (q.Status == PRESENTED
          ? ' ' + readAs(PRESENTED) + ' ao cliente.'
          : ' ' + readAs(ACCEPTED) + ' pelo cliente.');
    response.resumo = 'Vou registar: proposta nº ' + quoteNumber + what;
  }

  private static String summary(Quote q, Quote after) {
    if (q.Status == DENIED) {
      return 'Proposta nº ' +
        after.QuoteNumber +
        ' ' +
        readAs(DENIED) +
        ' (' +
        LOBA_PicklistLabels.labelOf(
          Quote.LOBA_Motivo_Recusa__c,
          q.LOBA_Motivo_Recusa__c
        ) +
        '): «' +
        q.LOBA_Palavras_Cliente__c +
        '».';
    }
    if (q.Status == PRESENTED) {
      return 'Proposta nº ' +
        after.QuoteNumber +
        ' ' +
        readAs(PRESENTED) +
        ' ao cliente: válida até ' +
        LOBA_OpportunityContextFormatter.formatDate(after.ExpirationDate) +
        '.';
    }
    return 'Proposta nº ' +
      after.QuoteNumber +
      ' ' +
      readAs(ACCEPTED) +
      ' pelo cliente.';
  }

  /** The stage each answer asks for comes with it, so the agent proposes it in the same reply (moved after an OK). */
  private static void proposeStages(
    List<Response> responses,
    Map<Integer, Id> dealByResponse
  ) {
    if (dealByResponse.isEmpty()) {
      return;
    }
    List<Integer> at = new List<Integer>(dealByResponse.keySet());
    List<LOBA_FaseOportunidade.Request> requests = new List<LOBA_FaseOportunidade.Request>();
    for (Integer i : at) {
      LOBA_FaseOportunidade.Request request = new LOBA_FaseOportunidade.Request();
      request.oportunidade = dealByResponse.get(i);
      request.modo = PROPOSE;
      requests.add(request);
    }
    List<LOBA_FaseOportunidade.Response> proposed = LOBA_FaseOportunidade.fase(
      requests
    );
    for (Integer k = 0; k < at.size(); k++) {
      Response response = responses[at[k]];
      if (proposed[k].sucesso != true || String.isBlank(proposed[k].fase)) {
        continue;
      }
      response.fase = proposed[k].fase;
      Integer cut = proposed[k].resumo.indexOf(': proponho ');
      response.resumo +=
        ' ' +
        (cut < 0
          ? proposed[k].resumo
          : proposed[k].resumo.substring(cut + 2).capitalize());
    }
  }
}
