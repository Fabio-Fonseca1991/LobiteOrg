/**
 * Agent action "LOBA Atualizar negócio": moves a deal to another stage, writes the deal fields the org lets the agent write
 * and closes it as won or lost. The write on the deal in the proposals writing engine, built as LOBA_PR_CriarProposta is:
 * a review that writes nothing, a token, a save that reads only the token, and a read-back of what the org did.
 *
 * Review («rever»): finds the deal (name, Id, or the record open on the user's page) and refuses with the reason when it is
 * closed (nothing is written on a closed deal: no reopening, no change), when nothing was asked, when the stage is not one
 * of the org's active stages (the words are matched with the labels and values, without accents; several fit: they are
 * listed; none: the stages that exist are told) or when the deal is already in the stage and no field changes. The fields
 * are read by label (LOBA_PR_CamposEscrita) from LOBA_AC_Config.DEAL_WRITE_FIELDS, plus LOBA_AC_Config.LOSS_FIELDS when the
 * stage asked for is the lost one. The preview shows the deal and its client, whose it is when it is not the user's, the
 * stage change, the fields, the org's own statements about the deal (LOBA_AC_Config.EXTRA_FIELDS_OPPORTUNITY), a hint with
 * the loss fields that did not come, a line saying that the deal will be closed when the stage is the won or the lost one,
 * and the ask. The token (LOBA_PR_Pedido.NEGOCIO) carries the stage and the field values.
 *
 * Save («gravar»): reads only the token, checks it, reads the deal again and repeats the refusals (a deal closed since the
 * review is told as closed), takes a picture of the deal, sets a savepoint and updates the deal once, as the user. The
 * product copies no rule of the client (which stage may follow which, what a won deal needs): when the org refuses, the
 * answer is the org's own message (LOBA_PR_Erros) and nothing is left written. The answer says what was written and what
 * the org's automation did (LOBA_PR_Resultado): the stage, the close date, the assets reserved or sold.
 *
 * @example
 * "Passa o negócio Frota Norte para Negociação" → modo rever, oportunidade "Frota Norte", etapa "Negociação"; after the
 * user's OK → modo gravar, pedido = the review's pedido
 */
public with sharing class LOBA_PR_AtualizarNegocio {
  public static final String MODE_REVIEW = 'rever';
  public static final String MODE_SAVE = 'gravar';
  /** Token payload: the stage's API value; absent when only fields change. */
  public static final String KEY_STAGE = 'e';
  /** Token payload: the field values (LOBA_PR_CamposEscrita.toPayload). */
  public static final String KEY_FIELDS = 'f';

  /** What the user asked for. */
  public class Request {
    @InvocableVariable(
      label='Modo'
      required=true
      description='«rever» mostra o que seria alterado e não grava nada; «gravar» grava o que uma revisão devolveu (usa só o pedido)'
    )
    public String modo;
    @InvocableVariable(
      label='Pedido'
      description='O pedido que a revisão devolveu, tal e qual; só é lido com o modo «gravar» e é a única coisa que esse modo lê'
    )
    public String pedido;
    @InvocableVariable(
      label='Oportunidade'
      description='O nome da oportunidade (negócio) ou do cliente, ou o seu Id; vazio quando o comercial tem a oportunidade aberta no ecrã'
    )
    public String oportunidade;
    @InvocableVariable(
      label='Registo aberto'
      description='O Id do registo aberto no ecrã do comercial (oportunidade, proposta ou conta), quando existe; usado quando «oportunidade» está vazia ou não encontra nada'
    )
    public String registoAberto;
    @InvocableVariable(
      label='Etapa'
      description='A etapa para onde passa o negócio, como o comercial a disse (o nome ou o valor); vazio quando só mudam campos'
    )
    public String etapa;
    @InvocableVariable(
      label='Campos'
      description='Os campos do negócio a mudar como «Rótulo: valor; Rótulo: valor», só dos que a organização permite; para perder o negócio, também os campos da perda; vazio quando só muda a etapa'
    )
    public String campos;
  }

  /** The preview, what was written, or why neither. */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso = false;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(
      label='Candidatos'
      description='Quando as palavras servem a vários negócios: um por linha, para o comercial escolher'
    )
    public String candidatos = '';
    @InvocableVariable(
      label='Resumo'
      description='A pré-visualização do que seria alterado (modo «rever»), ou o que foi gravado e o que a organização fez (modo «gravar»)'
    )
    public String resumo;
    @InvocableVariable(
      label='Pedido'
      description='Só quando a revisão pode ser gravada: o texto que o modo «gravar» recebe, sem lhe mexer'
    )
    public String pedido;
    @InvocableVariable(label='Id da oportunidade')
    public String oportunidadeId;
    @InvocableVariable(label='Nome da oportunidade')
    public String oportunidadeNome;
    @InvocableVariable(
      label='Etapa'
      description='A etapa do negócio (a que ficaria, na revisão; a que tem agora, depois de gravar)'
    )
    public String etapa;
    @InvocableVariable(
      label='Oportunidade (cartão)'
      description='O negócio, que o painel mostra como cartão'
    )
    public List<Opportunity> registos;
  }

  /**
   * Reviews or saves the deal update of each request (one per call).
   * @param requests The requests; a second one in the same call is refused
   * @return One response per request, in order
   */
  @InvocableMethod(
    label='LOBA Atualizar negócio'
    description='Passa um negócio (oportunidade) para outra etapa, muda os campos que a organização permite e fecha-o como ganho ou perdido. Com o modo «rever» mostra o que seria alterado e devolve um pedido, sem gravar nada; com «gravar» e esse pedido grava e diz o que a organização fez. Não altera um negócio já fechado.'
    category='LOBA'
  )
  public static List<Response> atualizar(List<Request> requests) {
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
    String mode = (request.modo ?? '').trim().toLowerCase();
    if (mode == MODE_REVIEW) {
      return review(request);
    }
    if (mode == MODE_SAVE) {
      return save(request);
    }
    Response response = new Response();
    response.erro = System.Label.LOBA_PR_AtualizarNegocio_ModoInvalido;
    return response;
  }

  // ─── Review ──────────────────────────────────────────────────────────

  private static Response review(Request request) {
    Response response = new Response();
    LOBA_PR_NegocioAlvo.Alvo alvo = LOBA_PR_NegocioAlvo.find(
      request.oportunidade,
      LOBA_AC_Pesquisa.recordId(request.registoAberto)
    );
    if (alvo.negocio == null) {
      response.erro = alvo.erro;
      response.candidatos = alvo.candidatos;
      return response;
    }
    Opportunity deal = alvo.negocio;
    fillDeal(response, deal);
    String closed = LOBA_PR_NegocioAlvo.closedReason(deal);
    if (closed != null) {
      response.erro = closed;
      return response;
    }
    Boolean askedStage = String.isNotBlank(request.etapa);
    if (!askedStage && String.isBlank(request.campos)) {
      response.erro = System.Label.LOBA_PR_AtualizarNegocio_SemPedido;
      return response;
    }
    LOBA_PR_AtualizarNegocioRegras.Etapa target;
    if (askedStage) {
      LOBA_PR_AtualizarNegocioRegras.Escolha choice = LOBA_PR_AtualizarNegocioRegras.escolher(
        request.etapa
      );
      if (choice.etapa == null) {
        response.erro = choice.erro;
        return response;
      }
      target = choice.etapa;
    }
    Boolean sameStage = target != null && target.valor == deal.StageName;
    if (sameStage && String.isBlank(request.campos)) {
      response.erro = String.format(
        System.Label.LOBA_PR_AtualizarNegocio_MesmaEtapa,
        new List<String>{ deal.Name, target.rotulo }
      );
      return response;
    }
    LOBA_PR_AtualizarNegocioRegras.Etapa change = sameStage ? null : target;
    Boolean lost = LOBA_PR_AtualizarNegocioRegras.ehPerdida(change);
    LOBA_PR_CamposEscrita.Result fields = LOBA_PR_AtualizarNegocioRegras.lerCampos(
      request.campos,
      lost
    );
    if (!fields.ok()) {
      response.erro = fields.errorText();
      return response;
    }
    if (change == null && fields.values.isEmpty()) {
      response.erro = System.Label.LOBA_PR_AtualizarNegocio_SemPedido;
      return response;
    }
    response.erro = rehearse(deal, change?.valor, fields);
    if (response.erro != null) {
      return response;
    }
    Opportunity card = LOBA_PR_AtualizarNegocioRegras.lerComExtras(deal.Id);
    response.sucesso = true;
    response.resumo = preview(deal, change, fields, lost, card);
    response.etapa = change?.rotulo ?? stageLabel(deal.StageName);
    response.registos = LOBA_AC_Cartoes.fromRecords(
      new List<Opportunity>{ card ?? deal }
    );
    response.pedido = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.NEGOCIO,
      deal.Id,
      deal.SystemModstamp,
      payload(change?.valor, fields.values)
    );
    return response;
  }

  /**
   * With the rehearsal on (LOBA_PR_Ensaio), the org's own refusal of this update, so the user hears it in the review
   * and is not asked for an OK the org would refuse; null when the org takes it or the rehearsal is off.
   */
  private static String rehearse(
    Opportunity deal,
    String stage,
    LOBA_PR_CamposEscrita.Result fields
  ) {
    if (!LOBA_PR_Ensaio.isOn()) {
      return null;
    }
    LOBA_PR_Ensaio.Resultado result = LOBA_PR_Ensaio.run(
      new List<SObject>{ change(deal.Id, stage, fields) },
      new List<String>{ 'StageName' }
    );
    return result.refused
      ? String.format(
          System.Label.LOBA_PR_AtualizarNegocio_EnsaioRecusado,
          new List<String>{ deal.Name, result.message }
        )
      : null;
  }

  /** The update: the stage when one was asked, and the fields the user gave. */
  private static Opportunity change(
    Id dealId,
    String stage,
    LOBA_PR_CamposEscrita.Result fields
  ) {
    Opportunity change = new Opportunity(Id = dealId);
    if (stage != null) {
      change.StageName = stage;
    }
    LOBA_PR_CamposEscrita.apply(change, fields.values);
    return change;
  }

  /** The preview, in order: deal and client, owner, stage, fields, the org's statements, loss hint, closing, ask. */
  private static String preview(
    Opportunity deal,
    LOBA_PR_AtualizarNegocioRegras.Etapa change,
    LOBA_PR_CamposEscrita.Result fields,
    Boolean lost,
    Opportunity withExtras
  ) {
    List<String> text = new List<String>{
      String.format(
        System.Label.LOBA_PR_AtualizarNegocio_PrevNegocio,
        new List<String>{ deal.Name, deal.Account?.Name ?? '' }
      )
    };
    String owner = LOBA_PR_NegocioAlvo.ownerNote(deal);
    if (owner != null) {
      text.add(owner);
    }
    if (change != null) {
      text.add(
        String.format(
          System.Label.LOBA_PR_AtualizarNegocio_PrevEtapa,
          new List<String>{ stageLabel(deal.StageName), change.rotulo }
        )
      );
    }
    text.addAll(fields.lines);
    List<String> statements = LOBA_PR_AtualizarNegocioRegras.linhasDaOrganizacao(
      withExtras
    );
    if (!statements.isEmpty()) {
      text.add(System.Label.LOBA_PR_AtualizarNegocio_PrevOrganizacao);
      text.addAll(statements);
    }
    List<String> missing = lost
      ? LOBA_PR_AtualizarNegocioRegras.perdaEmFalta(fields)
      : new List<String>();
    if (!missing.isEmpty()) {
      text.add(
        String.format(
          System.Label.LOBA_PR_AtualizarNegocio_PrevPerda,
          new List<String>{ String.join(missing, ', ') }
        )
      );
    }
    if (
      LOBA_PR_AtualizarNegocioRegras.ehGanha(change) ||
      LOBA_PR_AtualizarNegocioRegras.ehPerdida(change)
    ) {
      text.add(
        String.format(
          System.Label.LOBA_PR_AtualizarNegocio_PrevFecha,
          new List<String>{ deal.Name, change.rotulo }
        )
      );
    }
    text.add(System.Label.LOBA_PR_AtualizarNegocio_PrevOk);
    return String.join(text, '\n');
  }

  private static Map<String, Object> payload(
    String stageValue,
    Map<String, Object> values
  ) {
    return new Map<String, Object>{
      KEY_STAGE => stageValue,
      KEY_FIELDS => LOBA_PR_CamposEscrita.toPayload(values)
    };
  }

  // ─── Save ────────────────────────────────────────────────────────────

  private static Response save(Request request) {
    Response response = new Response();
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(request.pedido);
    // The stamp is compared later, once the deal is read: a deal closed since the review is told as closed.
    String refused = LOBA_PR_Pedido.check(
      parts,
      LOBA_PR_Pedido.NEGOCIO,
      UserInfo.getUserId(),
      parts.visto
    );
    if (refused != null) {
      response.erro = refused;
      return response;
    }
    LOBA_PR_NegocioAlvo.Alvo alvo = LOBA_PR_NegocioAlvo.find(
      String.valueOf(parts.registo),
      null
    );
    if (alvo.negocio == null) {
      response.erro = alvo.erro;
      return response;
    }
    Opportunity deal = alvo.negocio;
    fillDeal(response, deal);
    response.erro = LOBA_PR_NegocioAlvo.closedReason(deal);
    if (response.erro != null) {
      return response;
    }
    response.erro = LOBA_PR_Pedido.check(
      parts,
      LOBA_PR_Pedido.NEGOCIO,
      UserInfo.getUserId(),
      deal.SystemModstamp
    );
    if (response.erro != null) {
      return response;
    }
    return writeDeal(response, deal, parts.carga);
  }

  private static Response writeDeal(
    Response response,
    Opportunity deal,
    Map<String, Object> carga
  ) {
    LOBA_PR_CamposEscrita.Result fields = LOBA_PR_CamposEscrita.fromPayload(
      'Opportunity',
      (Map<String, Object>) carga.get(KEY_FIELDS)
    );
    if (!fields.ok()) {
      response.erro = fields.errorText();
      return response;
    }
    Opportunity change = change(deal.Id, (String) carga.get(KEY_STAGE), fields);
    LOBA_PR_Resultado.Foto before = LOBA_PR_Resultado.fotografar(deal.Id);
    Savepoint point = Database.setSavepoint();
    try {
      update as user change;
    } catch (Exception e) {
      Database.rollback(point);
      response.erro = LOBA_PR_Erros.fromException(e);
      return response;
    }
    return report(response, deal, before, fields);
  }

  /** What was written and what the org did, read back as the user. */
  private static Response report(
    Response response,
    Opportunity deal,
    LOBA_PR_Resultado.Foto before,
    LOBA_PR_CamposEscrita.Result fields
  ) {
    LOBA_PR_Resultado.Foto after = LOBA_PR_Resultado.fotografar(deal.Id);
    List<String> sentences = new List<String>{
      String.format(
        System.Label.LOBA_PR_AtualizarNegocio_Gravado,
        new List<String>{ deal.Name }
      )
    };
    if (!fields.lines.isEmpty()) {
      sentences.add(
        String.format(
          System.Label.LOBA_PR_AtualizarNegocio_GravadoCampos,
          new List<String>{ String.join(fields.lines, '; ') }
        )
      );
    }
    sentences.addAll(LOBA_PR_Resultado.relatar(before, after, null));
    response.sucesso = true;
    response.resumo = String.join(sentences, '\n');
    response.etapa = stageLabel(
      after.negocioVisivel ? after.etapa : deal.StageName
    );
    response.registos = LOBA_AC_Cartoes.fromRecords(
      new List<Opportunity>{
        new Opportunity(
          Id = deal.Id,
          Name = deal.Name,
          StageName = after.negocioVisivel ? after.etapa : deal.StageName,
          Amount = after.valor,
          CloseDate = after.fecho
        )
      }
    );
    return response;
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static void fillDeal(Response response, Opportunity deal) {
    response.oportunidadeId = String.valueOf(deal.Id);
    response.oportunidadeNome = deal.Name;
  }

  private static String stageLabel(String value) {
    return LOBA_AC_PicklistLabels.labelOf(Opportunity.StageName, value);
  }
}
