/**
 * Agent action "LOBA Aprovação da proposta": sends a proposal for approval, or takes it back from the approval. The rep
 * asked for exactly that in so many words, so the request is the confirmation: the agent offers the tool only in a turn
 * after the proposal was shown, and there is no token.
 *
 * The proposal is found as every proposal action finds it (LOBA_PR_PropostaLeitura: number, Id, deal or client name, or
 * the record open on the page). Before the platform is asked, the product refuses in plain words what can never work:
 * the deal is closed, the proposal already waits for an approval (and for whom), its status is not one in which a
 * proposal changes, or the org's own field says it needs no approval. Then it submits as the user through
 * LOBA_PR_AprovacaoPlataforma, which lets the platform pick the org's approval process: the product never names one and
 * never writes a status to imitate an approval. What the platform refuses is explained from its status code. The
 * platform answers «no applicable process» both when the proposal is outside what the approval takes and when the user
 * may not send it, and does not say which: the answer says so and names the owners.
 *
 * After a save, the action says what the org did (LOBA_PR_Resultado, with a picture of the deal taken before).
 *
 * @example
 * "Envia a proposta da Frota Atlântico para aprovação" → proposta "Frota Atlântico", modo "enviar"
 * "Retira-a da aprovação, vou mudar o desconto" (on a proposal's page) → registoAberto, modo "retirar", comentario
 */
public with sharing class LOBA_PR_Aprovacao {
  public static final String MODE_SEND = 'enviar';
  public static final String MODE_RECALL = 'retirar';

  /** Which proposal and what to do with it. */
  public class Request {
    @InvocableVariable(
      label='Proposta'
      description='A proposta: o número, o Id, ou o nome da oportunidade ou do cliente; vazio quando o comercial tem a proposta ou a oportunidade aberta no ecrã'
    )
    public String proposta;
    @InvocableVariable(
      label='Registo aberto'
      description='O Id do registo aberto no ecrã do comercial (proposta, oportunidade ou conta), quando existe; usado quando «proposta» está vazia ou não encontra nada'
    )
    public String registoAberto;
    @InvocableVariable(
      label='Modo'
      required=true
      description='«enviar» para enviar a proposta para aprovação, «retirar» para a retirar da aprovação (só quem a enviou, ou um administrador)'
    )
    public String modo;
    @InvocableVariable(
      label='Comentário'
      description='Um comentário opcional, que fica no histórico da aprovação'
    )
    public String comentario;
  }

  /** What happened, or why nothing did. */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso = false;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(
      label='Candidatos'
      description='Quando as palavras servem a várias oportunidades: uma por linha, para o comercial escolher'
    )
    public String candidatos = '';
    @InvocableVariable(
      label='Resumo'
      description='O que foi feito e, depois, o que a organização fez a seguir (estado, passo de aprovação, outras propostas)'
    )
    public String resumo;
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
      description='O estado da proposta depois da ação, com o nome que a organização lhe dá'
    )
    public String estado = '';
    @InvocableVariable(
      label='Proposta'
      description='A proposta, que o painel mostra como cartão'
    )
    public List<Quote> registos;
  }

  private LOBA_PR_Aprovacao() {
    // Static methods only.
  }

  /**
   * Sends or takes back each proposal asked for (one request per call).
   * @param requests The proposal and the mode
   * @return One response per request, in order; a second request is refused
   */
  @InvocableMethod(
    label='LOBA Aprovação da proposta'
    description='Envia uma proposta para aprovação, ou retira-a da aprovação. O pedido do comercial é a confirmação: usa-a só depois de a proposta ter sido mostrada. A organização escolhe o processo de aprovação e diz quem decide.'
    category='LOBA'
  )
  public static List<Response> tratar(List<Request> requests) {
    List<Response> responses = new List<Response>();
    for (Integer i = 0; i < requests.size(); i++) {
      if (i > 0) {
        Response extra = new Response();
        extra.erro = System.Label.LOBA_PR_Geral_UmaDeCadaVez;
        responses.add(extra);
      } else {
        responses.add(layout(handle(requests[0])));
      }
    }
    return responses;
  }

  /** The answer's lines as the host's panel needs them (LOBA_PR_Texto). */
  private static Response layout(Response response) {
    response.resumo = LOBA_PR_Texto.paraPainel(response.resumo, false);
    return response;
  }

  /**
   * The proposal as a card: only what the panel shows.
   * @param proposal A proposal read with its deal
   * @param status The Quote.Status API value to show; null keeps the proposal's own
   * @return A new Quote with Id, Name, Status, OpportunityId and ExpirationDate
   */
  public static Quote card(Quote proposal, String status) {
    return new Quote(
      Id = proposal.Id,
      Name = proposal.Name,
      Status = status ?? proposal.Status,
      OpportunityId = proposal.OpportunityId,
      ExpirationDate = proposal.ExpirationDate
    );
  }

  private static Response handle(Request request) {
    Response response = new Response();
    String mode = modeOf(request.modo);
    if (mode == null) {
      response.erro = System.Label.LOBA_PR_Aprovacao_ModoInvalido;
      return response;
    }
    LOBA_PR_PropostaLeitura.Encontrada found = LOBA_PR_PropostaLeitura.find(
      request.proposta,
      LOBA_AC_Pesquisa.recordId(request.registoAberto)
    );
    if (found.proposta == null) {
      response.erro = found.erro;
      response.candidatos = found.candidatos;
      return response;
    }
    Quote proposal = found.proposta;
    response.propostaId = proposal.Id;
    response.propostaNumero = proposal.QuoteNumber;
    response.oportunidadeId = proposal.OpportunityId;
    response.oportunidadeNome = proposal.Opportunity?.Name;
    response.estado = LOBA_AC_PicklistLabels.labelOf(
      Quote.Status,
      proposal.Status
    ) ?? '';
    response.registos = new List<Quote>{ card(proposal, null) };
    List<LOBA_PR_AprovacaoPlataforma.Item> items = LOBA_PR_AprovacaoPlataforma.itensDe(
      new Set<Id>{ proposal.Id }
    );
    if (mode == MODE_SEND) {
      send(response, proposal, items, request.comentario);
    } else {
      recall(response, proposal, items, request.comentario);
    }
    return response;
  }

  /** enviar or retirar, whatever the case and accents; null for anything else. */
  private static String modeOf(String said) {
    String word = LOBA_AC_Pesquisa.plain(said).trim();
    if (word == 'enviar' || word == 'submeter') {
      return MODE_SEND;
    }
    return word == 'retirar' || word == 'recolher' ? MODE_RECALL : null;
  }

  // ─── Sending ─────────────────────────────────────────────────────────

  private static void send(
    Response response,
    Quote proposal,
    List<LOBA_PR_AprovacaoPlataforma.Item> items,
    String comment
  ) {
    LOBA_PR_Resultado.Foto before = LOBA_PR_Resultado.fotografar(
      proposal.OpportunityId
    );
    LOBA_PR_Resultado.PropostaFoto seen = proposalIn(before, proposal.Id);
    response.erro = refusalBeforeSending(proposal, items, seen);
    if (response.erro != null) {
      return;
    }
    LOBA_PR_AprovacaoPlataforma.Resultado result = LOBA_PR_AprovacaoPlataforma.submeter(
      proposal.Id,
      comment,
      null
    );
    if (!result.sucesso) {
      response.erro = LOBA_PR_AprovacaoFrases.refusalOfSending(
        proposal,
        result,
        seen
      );
      return;
    }
    finish(
      response,
      proposal,
      before,
      LOBA_PR_AprovacaoFrases.sentenceSent(
        proposal,
        LOBA_PR_AprovacaoPlataforma.itensDe(new Set<Id>{ proposal.Id })
      )
    );
  }

  /** The sentence for a proposal that cannot be sent whatever the platform says; null when it may be sent. */
  private static String refusalBeforeSending(
    Quote proposal,
    List<LOBA_PR_AprovacaoPlataforma.Item> items,
    LOBA_PR_Resultado.PropostaFoto seen
  ) {
    if (proposal.Opportunity?.IsClosed == true) {
      return String.format(
        System.Label.LOBA_PR_Geral_NegocioFechado,
        new List<String>{
          proposal.Opportunity.Name,
          LOBA_AC_PicklistLabels.labelOf(
            Opportunity.StageName,
            proposal.Opportunity.StageName
          )
        }
      );
    }
    if (
      !items.isEmpty() ||
      proposal.Status ==
      LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_IN_REVIEW)
    ) {
      String who = items.isEmpty() ? null : items[0].atorNome;
      return String.isBlank(who)
        ? String.format(
            System.Label.LOBA_PR_Aprovacao_JaEmAprovacao,
            new List<String>{ proposal.QuoteNumber }
          )
        : String.format(
            System.Label.LOBA_PR_Aprovacao_JaEmAprovacaoPara,
            new List<String>{ proposal.QuoteNumber, who }
          );
    }
    if (!LOBA_AC_Config.editableStatuses().contains(proposal.Status)) {
      return String.format(
        System.Label.LOBA_PR_Aprovacao_EstadoNaoPermite,
        new List<String>{
          proposal.QuoteNumber,
          LOBA_AC_PicklistLabels.labelOf(Quote.Status, proposal.Status)
        }
      );
    }
    if (needsFieldIsUsable() && seen != null && seen.precisaAprovacao != true) {
      return String.format(
        System.Label.LOBA_PR_Aprovacao_NaoPrecisa,
        new List<String>{ proposal.QuoteNumber }
      );
    }
    return null;
  }

  /** The org keeps a field that says whether a proposal needs approval, and the user can read it. */
  private static Boolean needsFieldIsUsable() {
    String name = (LOBA_AC_Config.get(
        LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD
      ) ?? '')
      .trim();
    if (name == '') {
      return false;
    }
    Schema.SObjectField field = Schema.SObjectType.Quote.fields.getMap()
      .get(name.toLowerCase());
    return field != null && field.getDescribe().isAccessible();
  }

  // ─── Taking back ─────────────────────────────────────────────────────

  private static void recall(
    Response response,
    Quote proposal,
    List<LOBA_PR_AprovacaoPlataforma.Item> items,
    String comment
  ) {
    List<String> numbers = new List<String>{ proposal.QuoteNumber };
    if (items.isEmpty()) {
      response.erro = String.format(
        System.Label.LOBA_PR_Aprovacao_NaoEstaEmAprovacao,
        numbers
      );
      return;
    }
    LOBA_PR_AprovacaoPlataforma.Item waiting = items[0];
    LOBA_PR_Resultado.Foto before = LOBA_PR_Resultado.fotografar(
      proposal.OpportunityId
    );
    LOBA_PR_AprovacaoPlataforma.Resultado result = LOBA_PR_AprovacaoPlataforma.agir(
      waiting.id,
      LOBA_PR_AprovacaoPlataforma.RETIRAR,
      comment
    );
    if (!result.sucesso) {
      response.erro = LOBA_PR_AprovacaoFrases.refusalOfRecall(
        proposal,
        waiting,
        result
      );
      return;
    }
    finish(
      response,
      proposal,
      before,
      String.format(System.Label.LOBA_PR_Aprovacao_Retirada, numbers)
    );
  }

  // ─── The result ──────────────────────────────────────────────────────

  /** A save went through: the sentence, then what the org did, and the proposal as it is now. */
  private static void finish(
    Response response,
    Quote proposal,
    LOBA_PR_Resultado.Foto before,
    String sentence
  ) {
    LOBA_PR_Resultado.Foto after = LOBA_PR_Resultado.fotografar(
      proposal.OpportunityId
    );
    List<String> lines = new List<String>{ sentence };
    lines.addAll(LOBA_PR_Resultado.relatar(before, after, proposal.Id));
    response.sucesso = true;
    response.resumo = String.join(lines, '\n');
    LOBA_PR_Resultado.PropostaFoto now = proposalIn(after, proposal.Id);
    if (now != null) {
      response.estado = LOBA_AC_PicklistLabels.labelOf(
        Quote.Status,
        now.estado
      ) ?? '';
      response.registos = new List<Quote>{ card(proposal, now.estado) };
    }
  }

  private static LOBA_PR_Resultado.PropostaFoto proposalIn(
    LOBA_PR_Resultado.Foto picture,
    Id quoteId
  ) {
    for (LOBA_PR_Resultado.PropostaFoto row : picture.propostas) {
      if (row.id == quoteId) {
        return row;
      }
    }
    return null;
  }
}
