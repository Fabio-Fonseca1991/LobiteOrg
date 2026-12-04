/**
 * Agent action "LOBA Estado da proposta": presents a proposal to the client, and records that the client accepted or
 * refused it. A write with a preview, built as LOBA_PR_CriarProposta: a review that writes nothing, a token
 * (LOBA_PR_Pedido) and a save that reads only the token.
 *
 * The statuses are the org's own, through the roles of LOBA_AC_Config: presenting writes QUOTE_STATUS_PRESENTED, accepting
 * QUOTE_STATUS_ACCEPTED, refusing QUOTE_STATUS_DENIED. The product copies no client rule: it refuses only what its own
 * guards say (a closed deal, a proposal already in the status, presenting while an approval is pending or needed,
 * answering for a proposal that was not presented; see LOBA_PR_EstadoPropostaRegras), shows what the org says is
 * missing as the org's own words, and tries the save as the user. When the org refuses, the answer is the org's message
 * (LOBA_PR_Erros) and nothing is left written.
 *
 * Review («rever»): finds the proposal, repeats the refusals, reads the fields the org lists for the step
 * (QUOTE_FIELDS_AFTER_PRESENTING when accepting, QUOTE_REFUSAL_FIELDS when refusing; none when presenting), writes nothing
 * and returns the preview and the token. A refusal without fields still gives a preview, with one line naming the fields
 * that can be filled.
 *
 * Save («gravar»): reads only the token, checks its kind and user, reads the proposal again and repeats the refusals
 * (they come before «the proposal changed», because a status that moved is also a change), then checks the stamp, takes
 * a picture of the deal, sets a savepoint and updates the status and the fields together as the user. The answer says
 * what the org's automation did (LOBA_PR_Resultado: after an acceptance a client's automation may rebuild the deal's
 * lines, reserve assets or create an order) and, after an acceptance, the stage worth proposing next.
 *
 * One request per call.
 *
 * @example
 * "O cliente aceitou a proposta da Frota Norte" → modo rever, proposta "Frota Norte", passo aceitar; after the user's
 * OK → modo gravar, pedido = the review's pedido
 */
public with sharing class LOBA_PR_EstadoProposta {
  public static final String MODE_REVIEW = 'rever';
  public static final String MODE_SAVE = 'gravar';
  /** Token payload: the step (apresentar, aceitar or recusar). */
  public static final String KEY_STEP = 'p';
  /** Token payload: the field values (LOBA_PR_CamposEscrita.toPayload). */
  public static final String KEY_FIELDS = 'f';

  /** What the user asked for. */
  public class Request {
    @InvocableVariable(
      label='Modo'
      required=true
      description='«rever» mostra o que seria gravado e não grava nada; «gravar» grava o que uma revisão devolveu (usa só o pedido)'
    )
    public String modo;
    @InvocableVariable(
      label='Pedido'
      description='O pedido que a revisão devolveu, tal e qual; só é lido com o modo «gravar» e é a única coisa que esse modo lê'
    )
    public String pedido;
    @InvocableVariable(
      label='Proposta'
      description='O número da proposta, o nome da oportunidade ou do cliente, ou o Id da proposta, da oportunidade ou da conta; vazio quando o comercial tem a proposta aberta no ecrã'
    )
    public String proposta;
    @InvocableVariable(
      label='Registo aberto'
      description='O Id do registo aberto no ecrã do comercial (proposta, oportunidade ou conta), quando existe; usado quando «proposta» está vazia ou não encontra nada'
    )
    public String registoAberto;
    @InvocableVariable(
      label='Passo'
      description='«apresentar» quando a proposta foi mostrada ao cliente, «aceitar» quando o cliente a aceitou, «recusar» quando o cliente a recusou'
    )
    public String passo;
    @InvocableVariable(
      label='Campos'
      description='Só ao aceitar ou recusar: «Rótulo: valor; Rótulo: valor» dos campos que a organização permite (por exemplo o motivo da recusa); vazio quando o comercial não disse nenhum, e sempre vazio ao apresentar'
    )
    public String campos;
  }

  /** The preview, the status written, or why neither. */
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
      description='A pré-visualização do que seria gravado (modo «rever»), ou o que foi gravado e o que a organização fez (modo «gravar»)'
    )
    public String resumo;
    @InvocableVariable(
      label='Pedido'
      description='Só quando a revisão pode ser gravada: o texto que o modo «gravar» recebe, sem lhe mexer'
    )
    public String pedido;
    @InvocableVariable(label='Id da proposta')
    public String propostaId;
    @InvocableVariable(label='Número da proposta')
    public String propostaNumero;
    @InvocableVariable(label='Id da oportunidade')
    public String oportunidadeId;
    @InvocableVariable(label='Nome da oportunidade')
    public String oportunidadeNome;
    @InvocableVariable(
      label='Estado'
      description='O estado da proposta, com o nome que a organização lhe dá, depois de gravar (ou o de agora, numa revisão)'
    )
    public String estado;
    @InvocableVariable(
      label='Etapa sugerida'
      description='Depois de uma aceitação, a etapa a propor a seguir para a oportunidade, quando está aberta e ainda não lá está; vazio nos outros casos'
    )
    public String etapaSugerida;
    @InvocableVariable(
      label='Proposta'
      description='A proposta, que o painel mostra como cartão'
    )
    public List<Quote> registos;
  }

  /** The proposal, its deal's picture and its pending approval items: what the refusals and the token read. */
  private class Leitura {
    LOBA_PR_Resultado.Foto foto;
    LOBA_PR_Resultado.PropostaFoto vista;
    List<LOBA_PR_AprovacaoPlataforma.Item> itens;
  }

  /**
   * Reviews or saves the status of each proposal asked for (one per call).
   * @param requests The requests; a second one in the same call is refused
   * @return One response per request, in order
   */
  @InvocableMethod(
    label='LOBA Estado da proposta'
    description='Apresenta uma proposta ao cliente, ou regista que o cliente a aceitou ou a recusou. Com o modo «rever» mostra o que seria gravado e devolve um pedido, sem gravar nada; com «gravar» e esse pedido muda o estado e diz o que a organização fez. Só mexe no estado da proposta e nos campos que a organização indica para cada passo.'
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
    response.etapaSugerida = response.etapaSugerida ?? '';
    return response;
  }

  private static Response handle(Request request) {
    String mode = (request.modo ?? '').trim().toLowerCase();
    if (mode == MODE_REVIEW) {
      return review(request);
    }
    if (mode == MODE_SAVE) {
      return save(request);
    }
    Response response = new Response();
    response.erro = System.Label.LOBA_PR_EstadoProposta_ModoInvalido;
    return response;
  }

  // ─── Review ──────────────────────────────────────────────────────────

  private static Response review(Request request) {
    Response response = new Response();
    LOBA_PR_EstadoPropostaRegras.Passo step = LOBA_PR_EstadoPropostaRegras.passoDe(
      request.passo
    );
    if (step == null) {
      response.erro = System.Label.LOBA_PR_EstadoProposta_PassoInvalido;
      return response;
    }
    if (String.isBlank(step.estadoAlvo)) {
      response.erro = String.format(
        System.Label.LOBA_PR_EstadoProposta_SemEstadoConfigurado,
        new List<String>{ step.codigo }
      );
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
    fill(response, proposal, proposal.Status);
    Leitura read = read(proposal);
    response.erro = LOBA_PR_EstadoPropostaRegras.recusa(
      step,
      proposal,
      read.vista,
      read.itens
    );
    if (response.erro != null) {
      return response;
    }
    if (step.chaveCampos == null && String.isNotBlank(request.campos)) {
      response.erro = System.Label.LOBA_PR_EstadoProposta_ApresentarSemCampos;
      return response;
    }
    LOBA_PR_CamposEscrita.Result fields = LOBA_PR_CamposEscrita.parse(
      'Quote',
      step.chaveCampos,
      request.campos,
      false
    );
    if (!fields.ok()) {
      response.erro = fields.errorText();
      return response;
    }
    response.erro = rehearse(step, proposal, fields);
    if (response.erro != null) {
      return response;
    }
    Datetime stamp = LOBA_PR_Resultado.carimboProposta(read.foto, proposal.Id);
    if (stamp == null) {
      response.erro = LOBA_PR_Pedido.ERROR_CHANGED;
      return response;
    }
    response.sucesso = true;
    response.resumo = LOBA_PR_EstadoPropostaRegras.previsao(
      step,
      proposal,
      read.vista,
      fields,
      request.campos
    );
    response.pedido = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.ESTADO,
      proposal.Id,
      stamp,
      new Map<String, Object>{
        KEY_STEP => step.codigo,
        KEY_FIELDS => LOBA_PR_CamposEscrita.toPayload(fields.values)
      }
    );
    return response;
  }

  /**
   * With the rehearsal on (LOBA_PR_Ensaio), the org's own refusal of this status change, so the user hears it in the
   * review and is not asked for an OK the org would refuse; null when the org takes it or the rehearsal is off.
   */
  private static String rehearse(
    LOBA_PR_EstadoPropostaRegras.Passo step,
    Quote proposal,
    LOBA_PR_CamposEscrita.Result fields
  ) {
    if (!LOBA_PR_Ensaio.isOn()) {
      return null;
    }
    LOBA_PR_Ensaio.Resultado result = LOBA_PR_Ensaio.run(
      new List<SObject>{ change(step, proposal, fields) },
      new List<String>{ 'Status' }
    );
    return result.refused
      ? String.format(
          System.Label.LOBA_PR_EstadoProposta_EnsaioRecusado,
          new List<String>{
            proposal.QuoteNumber,
            LOBA_AC_PicklistLabels.labelOf(Quote.Status, step.estadoAlvo),
            result.message
          }
        )
      : null;
  }

  /** The update a step makes: the status and the fields the user gave. */
  private static Quote change(
    LOBA_PR_EstadoPropostaRegras.Passo step,
    Quote proposal,
    LOBA_PR_CamposEscrita.Result fields
  ) {
    Quote change = new Quote(Id = proposal.Id, Status = step.estadoAlvo);
    LOBA_PR_CamposEscrita.apply(change, fields.values);
    return change;
  }

  // ─── Save ────────────────────────────────────────────────────────────

  private static Response save(Request request) {
    Response response = new Response();
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(request.pedido);
    // The stamp is compared later, once the proposal is read: a status that moved is told as such, not as «changed».
    response.erro = LOBA_PR_Pedido.check(
      parts,
      LOBA_PR_Pedido.ESTADO,
      UserInfo.getUserId(),
      parts.visto
    );
    LOBA_PR_EstadoPropostaRegras.Passo step = response.erro == null
      ? LOBA_PR_EstadoPropostaRegras.passoDe((String) parts.carga.get(KEY_STEP))
      : null;
    if (
      response.erro == null && (step == null || String.isBlank(step.estadoAlvo))
    ) {
      response.erro = LOBA_PR_Pedido.ERROR_BROKEN;
    }
    if (response.erro != null) {
      return response;
    }
    LOBA_PR_PropostaLeitura.Encontrada found = LOBA_PR_PropostaLeitura.find(
      String.valueOf(parts.registo),
      null
    );
    if (found.proposta == null) {
      response.erro = LOBA_PR_Pedido.ERROR_CHANGED;
      return response;
    }
    Quote proposal = found.proposta;
    fill(response, proposal, proposal.Status);
    Leitura read = read(proposal);
    response.erro = LOBA_PR_EstadoPropostaRegras.recusa(
      step,
      proposal,
      read.vista,
      read.itens
    );
    if (response.erro == null) {
      response.erro = LOBA_PR_Pedido.check(
        parts,
        LOBA_PR_Pedido.ESTADO,
        UserInfo.getUserId(),
        LOBA_PR_Resultado.carimboProposta(read.foto, proposal.Id)
      );
    }
    return response.erro == null
      ? persist(response, step, proposal, read.foto, parts.carga)
      : response;
  }

  private static Response persist(
    Response response,
    LOBA_PR_EstadoPropostaRegras.Passo step,
    Quote proposal,
    LOBA_PR_Resultado.Foto before,
    Map<String, Object> carga
  ) {
    LOBA_PR_CamposEscrita.Result fields = LOBA_PR_CamposEscrita.fromPayload(
      'Quote',
      (Map<String, Object>) carga.get(KEY_FIELDS)
    );
    if (!fields.ok()) {
      response.erro = fields.errorText();
      return response;
    }
    Savepoint point = Database.setSavepoint();
    try {
      update as user change(step, proposal, fields);
    } catch (Exception e) {
      Database.rollback(point);
      response.erro = String.format(
        System.Label.LOBA_PR_EstadoProposta_NaoGravada,
        new List<String>{
          proposal.QuoteNumber,
          LOBA_AC_PicklistLabels.labelOf(Quote.Status, step.estadoAlvo),
          LOBA_PR_Erros.fromException(e)
        }
      );
      return response;
    }
    return report(response, step, proposal, before);
  }

  /** What was written and what the org did, read back as the user; after an acceptance, the stage to offer. */
  private static Response report(
    Response response,
    LOBA_PR_EstadoPropostaRegras.Passo step,
    Quote proposal,
    LOBA_PR_Resultado.Foto before
  ) {
    LOBA_PR_Resultado.Foto after = LOBA_PR_Resultado.fotografar(
      proposal.OpportunityId
    );
    List<String> sentences = new List<String>{
      String.format(
        System.Label.LOBA_PR_EstadoProposta_Gravada,
        new List<String>{
          proposal.QuoteNumber,
          LOBA_AC_PicklistLabels.labelOf(Quote.Status, step.estadoAlvo)
        }
      )
    };
    sentences.addAll(LOBA_PR_Resultado.relatar(before, after, proposal.Id));
    response.sucesso = true;
    response.resumo = String.join(sentences, '\n');
    response.etapaSugerida = step.codigo == LOBA_PR_EstadoPropostaRegras.ACCEPT
      ? stageToOffer(after)
      : null;
    LOBA_PR_PropostaLeitura.Encontrada now = LOBA_PR_PropostaLeitura.find(
      String.valueOf(proposal.Id),
      null
    );
    Quote written = now.proposta ??
      new Quote(
        Id = proposal.Id,
        Name = proposal.Name,
        Status = step.estadoAlvo,
        OpportunityId = proposal.OpportunityId
      );
    fill(response, written, written.Status);
    response.registos = new List<Quote>{ card(written) };
    return response;
  }

  /** The negotiation stage when the deal is still open and not in it; null otherwise. */
  private static String stageToOffer(LOBA_PR_Resultado.Foto after) {
    String wanted = LOBA_AC_Config.get(LOBA_AC_Config.STAGE_NEGOTIATE);
    if (
      after == null ||
      after.negocioVisivel != true ||
      after.fechado == true ||
      String.isBlank(wanted)
    ) {
      return null;
    }
    String target = LOBA_AC_Pesquisa.plain(wanted);
    return LOBA_AC_Pesquisa.plain(after.etapa) == target ||
      LOBA_AC_Pesquisa.plain(
        LOBA_AC_PicklistLabels.labelOf(Opportunity.StageName, after.etapa)
      ) == target
      ? null
      : wanted;
  }

  // ─── Shared ──────────────────────────────────────────────────────────

  private static Leitura read(Quote proposal) {
    Leitura read = new Leitura();
    read.foto = LOBA_PR_Resultado.fotografar(proposal.OpportunityId);
    for (LOBA_PR_Resultado.PropostaFoto candidate : read.foto.propostas) {
      if (candidate.id == proposal.Id) {
        read.vista = candidate;
      }
    }
    read.itens = LOBA_PR_AprovacaoPlataforma.itensDe(
      new Set<Id>{ proposal.Id }
    );
    return read;
  }

  private static Quote card(Quote proposal) {
    return new Quote(
      Id = proposal.Id,
      Name = proposal.Name,
      Status = proposal.Status,
      OpportunityId = proposal.OpportunityId,
      ExpirationDate = proposal.ExpirationDate
    );
  }

  private static void fill(Response response, Quote proposal, String status) {
    response.propostaId = String.valueOf(proposal.Id);
    response.propostaNumero = proposal.QuoteNumber;
    response.oportunidadeId = String.valueOf(proposal.OpportunityId);
    response.oportunidadeNome = proposal.Opportunity?.Name;
    response.estado = LOBA_AC_PicklistLabels.labelOf(Quote.Status, status) ??
      '';
    response.registos = new List<Quote>{ card(proposal) };
  }
}
