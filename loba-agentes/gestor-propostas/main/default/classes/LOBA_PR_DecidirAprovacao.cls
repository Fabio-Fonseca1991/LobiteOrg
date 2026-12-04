/**
 * Agent action "LOBA Decidir aprovação": what waits for the user's decision, and approving or rejecting it, for the
 * person the approval is assigned to. Three modes. «listar»: the proposals whose pending step waits for the running
 * user (the actor is him, or a queue or group he belongs to), oldest first, at most 20 lines and 5 cards. «rever»:
 * writes nothing; the proposal's summary, who sent it, which step, the decision and the comment, and a last line that asks
 * for a plain yes; it returns the token (LOBA_PR_Pedido, kind DECISAO) that names the proposal, its stamp and the work
 * item. «gravar»: reads only the token, checks it, checks again that the work item named in it is still pending and
 * assigned to the person talking, and then approves or rejects through LOBA_PR_AprovacaoPlataforma, with his comment.
 *
 * The platform lets any administrator decide a step assigned to someone else, so this action itself refuses to: it never
 * approves for anyone else, and says who the step waits for. A rejection needs a reason. After a save it says what the
 * org did (LOBA_PR_Resultado) and, when another step now waits, for whom.
 *
 * @example
 * "Que propostas esperam por mim?" → modo "listar"
 * "Aprova a proposta 00000031" → modo "rever", proposta "31", decisao "aprovar"; after his OK → modo "gravar", pedido
 */
public with sharing class LOBA_PR_DecidirAprovacao {
  public static final String MODE_LIST = 'listar';
  public static final String MODE_REVIEW = 'rever';
  public static final String MODE_SAVE = 'gravar';
  public static final String DECISION_APPROVE = 'aprovar';
  public static final String DECISION_REJECT = 'rejeitar';

  private static final Integer MAX_LINES = 20;
  private static final Integer MAX_CARDS = 5;

  /** What to do and with which proposal. */
  public class Request {
    @InvocableVariable(
      label='Modo'
      required=true
      description='«listar» para ver o que espera pela decisão de quem fala, «rever» para preparar a decisão sobre uma proposta (não grava nada), «gravar» para a gravar depois do OK de quem decide'
    )
    public String modo;
    @InvocableVariable(
      label='Proposta'
      description='Para «rever»: o número, o Id, ou o nome da oportunidade ou do cliente; vazio quando só há uma proposta à espera ou quando o comercial tem a proposta aberta no ecrã'
    )
    public String proposta;
    @InvocableVariable(
      label='Registo aberto'
      description='O Id do registo aberto no ecrã (proposta, oportunidade ou conta), quando existe; usado quando «proposta» está vazia ou não encontra nada'
    )
    public String registoAberto;
    @InvocableVariable(
      label='Decisão'
      description='Para «rever»: «aprovar» ou «rejeitar»'
    )
    public String decisao;
    @InvocableVariable(
      label='Comentário'
      description='Para «rever»: o comentário que fica no histórico da aprovação; obrigatório ao rejeitar (o motivo)'
    )
    public String comentario;
    @InvocableVariable(
      label='Pedido'
      description='Para «gravar»: o pedido que «rever» devolveu, exatamente como veio; é a única coisa que «gravar» lê'
    )
    public String pedido;
  }

  /** The answer. */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso = false;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(
      label='Candidatos'
      description='Quando as palavras servem a várias oportunidades: uma por linha, para escolher'
    )
    public String candidatos = '';
    @InvocableVariable(
      label='Resumo'
      description='Em «listar», as propostas à espera; em «rever», a proposta, quem a enviou, o passo e a decisão, com a frase que pede o OK; em «gravar», o que foi decidido e o que a organização fez a seguir'
    )
    public String resumo;
    @InvocableVariable(
      label='Pedido'
      description='Só em «rever»: o pedido que «gravar» vai ler'
    )
    public String pedido = '';
    @InvocableVariable(
      label='Total'
      description='Só em «listar»: quantas propostas esperam pela decisão'
    )
    public Integer total = 0;
    @InvocableVariable(label='Id da proposta')
    public String propostaId = '';
    @InvocableVariable(label='Número da proposta')
    public String propostaNumero = '';
    @InvocableVariable(label='Id da oportunidade')
    public String oportunidadeId = '';
    @InvocableVariable(label='Nome da oportunidade')
    public String oportunidadeNome = '';
    @InvocableVariable(
      label='Estado da proposta'
      description='O estado da proposta com o nome que a organização lhe dá'
    )
    public String estado = '';
    @InvocableVariable(
      label='Propostas'
      description='As propostas (no máximo 5), que o painel mostra como cartões'
    )
    public List<Quote> registos;
  }

  private LOBA_PR_DecidirAprovacao() {
    // Static methods only.
  }

  /**
   * Lists, reviews or saves the approver's decision (one request per call).
   * @param requests What to do
   * @return One response per request, in order; a second request is refused
   */
  @InvocableMethod(
    label='LOBA Decidir aprovação'
    description='Para quem aprova: lista as propostas que esperam pela sua decisão, prepara a decisão de uma (aprovar ou rejeitar, sem gravar) e, depois do OK, grava-a. Só decide um passo que está atribuído a quem fala; nunca aprova por outra pessoa.'
    category='LOBA'
  )
  public static List<Response> decidir(List<Request> requests) {
    List<Response> responses = new List<Response>();
    for (Integer i = 0; i < requests.size(); i++) {
      if (i > 0) {
        Response extra = new Response();
        extra.erro = System.Label.LOBA_PR_Geral_UmaDeCadaVez;
        responses.add(extra);
      } else {
        responses.add(semNulos(handle(requests[0])));
      }
    }
    return responses;
  }

  /**
   * An agent script compares these outputs with "": an output left null would not read as empty there.
   * @param response The answer of one request
   * @return The same answer, with '' where a text output the script tests had no value
   */
  private static Response semNulos(Response response) {
    response.pedido = response.pedido ?? '';
    response.resumo = LOBA_PR_Texto.paraPainel(
      response.resumo,
      response.pedido != ''
    );
    return response;
  }

  private static Response handle(Request request) {
    Response response = new Response();
    String word = LOBA_AC_Pesquisa.plain(request.modo).trim();
    if (word == MODE_LIST) {
      listWaiting(response);
    } else if (word == MODE_REVIEW) {
      review(response, request);
    } else if (word == MODE_SAVE) {
      save(response, request.pedido);
    } else {
      response.erro = System.Label.LOBA_PR_Decidir_ModoInvalido;
    }
    return response;
  }

  // ─── Listing ─────────────────────────────────────────────────────────

  private static void listWaiting(Response response) {
    List<LOBA_PR_AprovacaoPlataforma.Item> items = LOBA_PR_AprovacaoPlataforma.itensDoUtilizador();
    LOBA_PR_AprovacaoPlataforma.sortOldestFirst(items);
    Set<Id> ids = new Set<Id>();
    for (LOBA_PR_AprovacaoPlataforma.Item item : items) {
      ids.add(item.alvoId);
    }
    Map<Id, Quote> quotes = new Map<Id, Quote>();
    if (!ids.isEmpty()) {
      quotes.putAll(
        LOBA_PR_PropostaLeitura.selectQuotes(
          'Id IN :ids',
          new Map<String, Object>{ 'ids' => ids },
          false
        )
      );
    }
    List<String> lines = new List<String>();
    List<Quote> cards = new List<Quote>();
    Integer shown = 0;
    for (LOBA_PR_AprovacaoPlataforma.Item item : items) {
      Quote proposal = quotes.get(item.alvoId);
      if (proposal == null) {
        continue;
      }
      shown++;
      if (lines.size() < MAX_LINES) {
        lines.add(LOBA_PR_DecidirTexto.lineOf(item, proposal));
      }
      if (cards.size() < MAX_CARDS) {
        cards.add(LOBA_PR_Aprovacao.card(proposal, null));
      }
    }
    response.sucesso = true;
    response.total = shown;
    response.registos = cards;
    if (shown == 0) {
      response.resumo = System.Label.LOBA_PR_Decidir_NadaEspera;
      return;
    }
    List<String> text = new List<String>{
      shown == 1
        ? System.Label.LOBA_PR_Decidir_UmaEspera
        : String.format(
            System.Label.LOBA_PR_Decidir_VariasEsperam,
            new List<String>{ String.valueOf(shown) }
          )
    };
    text.addAll(lines);
    if (shown > lines.size()) {
      text.add(
        String.format(
          System.Label.LOBA_PR_Catalogo_EMais,
          new List<String>{ String.valueOf(shown - lines.size()) }
        )
      );
    }
    response.resumo = String.join(text, '\n');
  }

  // ─── Review ──────────────────────────────────────────────────────────

  private static void review(Response response, Request request) {
    String decision = decisionOf(request.decisao);
    if (decision == null) {
      response.erro = System.Label.LOBA_PR_Decidir_DecisaoInvalida;
      return;
    }
    String term = request.proposta;
    Id page = LOBA_AC_Pesquisa.recordId(request.registoAberto);
    if (String.isBlank(term) && page == null) {
      // No proposal named: when only one waits for the user, it is that one.
      List<LOBA_PR_AprovacaoPlataforma.Item> mine = LOBA_PR_AprovacaoPlataforma.itensDoUtilizador();
      if (mine.size() == 1) {
        term = String.valueOf(mine[0].alvoId);
      }
    }
    LOBA_PR_PropostaLeitura.Encontrada found = LOBA_PR_PropostaLeitura.find(
      term,
      page
    );
    if (found.proposta == null) {
      response.erro = found.erro;
      response.candidatos = found.candidatos;
      return;
    }
    Quote proposal = found.proposta;
    identify(response, proposal);
    LOBA_PR_AprovacaoPlataforma.Item item = assignedToMe(
      response,
      proposal,
      null
    );
    if (item == null) {
      return;
    }
    String comment = String.isBlank(request.comentario)
      ? null
      : request.comentario.trim();
    if (decision == DECISION_REJECT && comment == null) {
      response.erro = String.format(
        System.Label.LOBA_PR_Decidir_PrecisaMotivo,
        new List<String>{ proposal.QuoteNumber }
      );
      return;
    }
    LOBA_PR_Resultado.Foto picture = LOBA_PR_Resultado.fotografar(
      proposal.OpportunityId
    );
    response.pedido = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.DECISAO,
      proposal.Id,
      LOBA_PR_Resultado.carimboProposta(picture, proposal.Id),
      UserInfo.getUserId(),
      new Map<String, Object>{ 'decisao' => decision, 'comentario' => comment },
      String.valueOf(item.id)
    );
    response.resumo = LOBA_PR_DecidirTexto.reviewText(
      proposal,
      item,
      decision,
      comment
    );
    response.sucesso = true;
  }

  /** aprovar or rejeitar, whatever the form of the verb; null for anything else. */
  private static String decisionOf(String said) {
    String word = LOBA_AC_Pesquisa.plain(said).trim();
    if (word.startsWith('aprov')) {
      return DECISION_APPROVE;
    }
    return word.startsWith('rejeit') || word.startsWith('recus')
      ? DECISION_REJECT
      : null;
  }

  // ─── Saving ──────────────────────────────────────────────────────────

  private static void save(Response response, String token) {
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(token);
    response.erro = LOBA_PR_Pedido.check(parts, LOBA_PR_Pedido.DECISAO);
    if (response.erro != null) {
      return;
    }
    Object said = parts.carga.get('decisao');
    String decision = said instanceof String ? (String) said : null;
    if (decision != DECISION_APPROVE && decision != DECISION_REJECT) {
      response.erro = LOBA_PR_Pedido.ERROR_BROKEN;
      return;
    }
    Object written = parts.carga.get('comentario');
    String comment = written instanceof String ? (String) written : null;
    LOBA_PR_PropostaLeitura.Encontrada found = LOBA_PR_PropostaLeitura.find(
      String.valueOf(parts.registo),
      null
    );
    if (found.proposta == null) {
      response.erro = found.erro;
      return;
    }
    Quote proposal = found.proposta;
    identify(response, proposal);
    Id wanted = itemIdOf(parts.visto2);
    if (wanted == null) {
      response.erro = String.format(
        System.Label.LOBA_PR_Decidir_JaDecidida,
        new List<String>{ proposal.QuoteNumber }
      );
      return;
    }
    LOBA_PR_AprovacaoPlataforma.Item item = assignedToMe(
      response,
      proposal,
      wanted
    );
    if (item == null) {
      return;
    }
    LOBA_PR_Resultado.Foto before = LOBA_PR_Resultado.fotografar(
      proposal.OpportunityId
    );
    LOBA_PR_AprovacaoPlataforma.Resultado result = LOBA_PR_AprovacaoPlataforma.agir(
      item.id,
      decision == DECISION_APPROVE
        ? LOBA_PR_AprovacaoPlataforma.APROVAR
        : LOBA_PR_AprovacaoPlataforma.REJEITAR,
      comment
    );
    if (!result.sucesso) {
      response.erro = LOBA_PR_DecidirTexto.refusalOfPlatform(proposal, result);
      return;
    }
    finish(response, proposal, before, decision);
  }

  /** The Id a token carries as text; null when it is not an Id. */
  private static Id itemIdOf(String text) {
    try {
      return Id.valueOf(text);
    } catch (Exception e) {
      return null;
    }
  }

  /** The decision went through: who decided, what the org did, and who decides next. */
  private static void finish(
    Response response,
    Quote proposal,
    LOBA_PR_Resultado.Foto before,
    String decision
  ) {
    LOBA_PR_Resultado.Foto after = LOBA_PR_Resultado.fotografar(
      proposal.OpportunityId
    );
    List<String> lines = new List<String>{
      String.format(
        decision == DECISION_APPROVE
          ? System.Label.LOBA_PR_Decidir_Aprovada
          : System.Label.LOBA_PR_Decidir_Rejeitada,
        new List<String>{ proposal.QuoteNumber, UserInfo.getName() }
      )
    };
    lines.addAll(LOBA_PR_Resultado.relatar(before, after, proposal.Id));
    List<LOBA_PR_AprovacaoPlataforma.Item> next = LOBA_PR_AprovacaoPlataforma.itensDe(
      new Set<Id>{ proposal.Id }
    );
    if (!next.isEmpty()) {
      if (next[0].paraMim) {
        lines.add(System.Label.LOBA_PR_Decidir_OutroPassoParaTi);
      } else if (String.isNotBlank(next[0].atorNome)) {
        lines.add(
          String.format(
            System.Label.LOBA_PR_Decidir_OutroPasso,
            new List<String>{ next[0].atorNome }
          )
        );
      }
    }
    response.sucesso = true;
    response.resumo = String.join(lines, '\n');
    for (LOBA_PR_Resultado.PropostaFoto row : after.propostas) {
      if (row.id == proposal.Id) {
        response.estado = LOBA_AC_PicklistLabels.labelOf(
          Quote.Status,
          row.estado
        ) ?? '';
        response.registos = new List<Quote>{
          LOBA_PR_Aprovacao.card(proposal, row.estado)
        };
      }
    }
  }

  // ─── Shared ──────────────────────────────────────────────────────────

  private static void identify(Response response, Quote proposal) {
    response.propostaId = proposal.Id;
    response.propostaNumero = proposal.QuoteNumber;
    response.oportunidadeId = proposal.OpportunityId;
    response.oportunidadeNome = proposal.Opportunity?.Name;
    response.estado = LOBA_AC_PicklistLabels.labelOf(
      Quote.Status,
      proposal.Status
    ) ?? '';
    response.registos = new List<Quote>{
      LOBA_PR_Aprovacao.card(proposal, null)
    };
  }

  /**
   * The pending work item the running user is asked to decide, or null with the refusal in response.erro: nothing
   * waits on the proposal (or the work item named is no longer pending), or the step is assigned to someone else. The
   * platform lets an administrator decide another person's step, so this is checked here.
   * @param response Receives the refusal
   * @param proposal The proposal
   * @param wanted The work item the token names; null to take the first one assigned to the user
   * @return The work item; null when none may be decided by the user
   */
  private static LOBA_PR_AprovacaoPlataforma.Item assignedToMe(
    Response response,
    Quote proposal,
    Id wanted
  ) {
    List<String> numbers = new List<String>{ proposal.QuoteNumber };
    List<LOBA_PR_AprovacaoPlataforma.Item> items = LOBA_PR_AprovacaoPlataforma.itensDe(
      new Set<Id>{ proposal.Id }
    );
    LOBA_PR_AprovacaoPlataforma.Item chosen;
    for (LOBA_PR_AprovacaoPlataforma.Item item : items) {
      if (wanted != null ? item.id == wanted : item.paraMim) {
        chosen = item;
        break;
      }
    }
    if (wanted != null && chosen == null) {
      response.erro = String.format(
        System.Label.LOBA_PR_Decidir_JaDecidida,
        numbers
      );
      return null;
    }
    if (items.isEmpty()) {
      response.erro = String.format(
        System.Label.LOBA_PR_Aprovacao_NaoEstaEmAprovacao,
        numbers
      );
      return null;
    }
    if (chosen == null || !chosen.paraMim) {
      LOBA_PR_AprovacaoPlataforma.Item other = chosen ?? items[0];
      response.erro = String.isBlank(other.atorNome)
        ? String.format(
            System.Label.LOBA_PR_Decidir_EsperaPorOutroSemNome,
            numbers
          )
        : String.format(
            System.Label.LOBA_PR_Decidir_EsperaPorOutro,
            new List<String>{ proposal.QuoteNumber, other.atorNome }
          );
      return null;
    }
    return chosen;
  }
}
