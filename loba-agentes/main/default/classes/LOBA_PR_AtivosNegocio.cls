/**
 * Agent action "LOBA Ativos do negócio": which asset (for example which vehicle) sits on each line of a deal, and swapping
 * one for another. It works only in an org that keeps an asset on each line of a deal: LOBA_AC_Config.LINE_ASSET_FIELD names a
 * lookup to Asset on the deal's lines (LOBA_AC_Config.ASSET_STATE_FIELD names the asset's state and
 * LOBA_AC_Config.ASSET_EXTRA_FIELDS further fields to show). Without that, every mode answers in one sentence that the
 * organisation keeps no assets on deal lines.
 *
 * See («ver», the default; read only, also on a closed deal opened by its Id or on the page): one numbered line per deal line
 * with its product, its quantity and its asset (name, state and the extra fields), «sem ativo» when empty; a count by state;
 * the deal's orders when the org has them (LOBA_PR_Resultado.fotografar).
 *
 * Review («rever», writes nothing): the deal must be open. Finds the line (a number, or words that fit exactly one line) and
 * the asset (words of its name or serial number, among the assets of the line's product that the user can read; at most five
 * candidates), and shows the line, the asset it holds now, the asset it gets and the ask. Token: LOBA_PR_Pedido.VIATURA, with
 * the line and the new asset in the payload and, as the second seen value, the line with the asset it holds now.
 *
 * Save («gravar», reads only the token): the token's checks, the deal still open, the line still holding the asset the
 * preview saw, a picture before, a savepoint, one update of the line's lookup as the user. The product copies none of the
 * client's rules (an asset of another product, one already sold or on another open deal): when the org refuses, the answer
 * is the org's own message (LOBA_PR_Erros) and nothing is left written. One request per call.
 *
 * @example
 * "Que ativos tem o negócio Frota Norte?" → modo ver; "Troca o ativo da linha 2 por BC-54-QM" → modo rever, linha "2",
 * ativo "BC-54-QM"; after the user's OK → modo gravar, pedido = the review's pedido
 */
public with sharing class LOBA_PR_AtivosNegocio {
  public static final String MODE_SEE = 'ver';
  public static final String MODE_REVIEW = 'rever';
  public static final String MODE_SAVE = 'gravar';
  /** Token payload: the Id of the line. */
  public static final String KEY_LINE = 'l';
  /** Token payload: the Id of the asset the line gets. */
  public static final String KEY_ASSET = 'a';
  private static final String SEPARATOR = '|';

  /** What the user asked for. */
  public class Request {
    @InvocableVariable(
      label='Modo'
      description='«ver» (por omissão) mostra o ativo de cada linha do negócio; «rever» mostra a troca de um ativo e não grava nada; «gravar» faz a troca que uma revisão devolveu (usa só o pedido)'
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
      label='Linha'
      description='Qual linha do negócio: o número dela na lista, ou palavras do produto; vazio quando o negócio só tem uma linha'
    )
    public String linha;
    @InvocableVariable(
      label='Ativo'
      description='Qual ativo fica na linha: palavras do nome ou do número de série dele, como o comercial as disse'
    )
    public String ativo;
  }

  /** The assets of the deal's lines, the preview of a swap, what was swapped, or why not. */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso = false;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(
      label='Candidatos'
      description='Quando as palavras servem a vários negócios, linhas ou ativos: um por linha, para o comercial escolher'
    )
    public String candidatos = '';
    @InvocableVariable(
      label='Resumo'
      description='Os ativos das linhas (modo «ver»), a pré-visualização da troca (modo «rever»), ou o que foi trocado e o que a organização fez (modo «gravar»)'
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
      label='Ativos (cartões)'
      description='Os primeiros ativos da resposta, que o painel mostra como cartões'
    )
    public List<Asset> registos;
  }

  /**
   * Shows, reviews or saves the assets on the lines of a deal (one request per call).
   * @param requests The requests; a second one in the same call is refused
   * @return One response per request, in order
   */
  @InvocableMethod(
    label='LOBA Ativos do negócio'
    description='Mostra que ativo (por exemplo, que viatura) está em cada linha de um negócio, e troca o ativo de uma linha. Com o modo «ver» lê; com «rever» mostra a troca e devolve um pedido, sem gravar nada; com «gravar» e esse pedido faz a troca e diz o que a organização fez. Só funciona numa organização que guarda um ativo em cada linha do negócio.'
    category='LOBA'
  )
  public static List<Response> ativos(List<Request> requests) {
    List<Response> responses = new List<Response>();
    for (Integer i = 0; i < requests.size(); i++) {
      if (i > 0) {
        Response extra = new Response();
        extra.erro = System.Label.LOBA_PR_Geral_UmaDeCadaVez;
        responses.add(extra);
      } else {
        responses.add(
          semNulos(run(requests[0], LOBA_PR_AtivosNegocioLeitura.carregar()))
        );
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
    return response;
  }

  /**
   * One request with the org's settings given: the action's own path, which a test can also take with settings built by
   * hand (an empty org has no lookup from its deal lines to an asset).
   */
  @TestVisible
  private static Response run(
    Request request,
    LOBA_PR_AtivosNegocioLeitura.Config config
  ) {
    Response response = new Response();
    String mode = String.isBlank(request.modo)
      ? MODE_SEE
      : request.modo.trim().toLowerCase();
    if (mode != MODE_SEE && mode != MODE_REVIEW && mode != MODE_SAVE) {
      response.erro = System.Label.LOBA_PR_AtivosNegocio_ModoInvalido;
      return response;
    }
    if (config == null) {
      response.erro = System.Label.LOBA_PR_AtivosNegocio_SemAtivos;
      return response;
    }
    if (mode == MODE_SAVE) {
      return save(request, config);
    }
    LOBA_PR_NegocioAlvo.Alvo alvo = LOBA_PR_NegocioAlvo.find(
      request.oportunidade,
      LOBA_AC_Pesquisa.recordId(request.registoAberto)
    );
    if (alvo.negocio == null) {
      response.erro = alvo.erro;
      response.candidatos = alvo.candidatos;
      return response;
    }
    fillDeal(response, alvo.negocio);
    return mode == MODE_SEE
      ? see(response, alvo.negocio, config)
      : review(response, alvo.negocio, request, config);
  }

  // ─── See ─────────────────────────────────────────────────────────────

  private static Response see(
    Response response,
    Opportunity deal,
    LOBA_PR_AtivosNegocioLeitura.Config config
  ) {
    List<LOBA_PR_AtivosNegocioLeitura.Linha> lines = LOBA_PR_AtivosNegocioLeitura.ler(
      deal.Id,
      config
    );
    List<String> text = new List<String>{ dealSentence(deal) };
    if (lines.isEmpty()) {
      text.add(
        String.format(
          System.Label.LOBA_PR_AtivosNegocio_SemLinhas,
          new List<String>{ deal.Name }
        )
      );
    } else {
      text.add(LOBA_PR_AtivosNegocioLeitura.textos(lines));
      text.add(
        String.format(
          System.Label.LOBA_PR_AtivosNegocio_VerContagem,
          new List<String>{
            LOBA_PR_AtivosNegocioLeitura.contagem(lines, config)
          }
        )
      );
    }
    String orders = LOBA_PR_AtivosNegocioLeitura.encomendas(deal.Id);
    if (orders != null) {
      text.add(orders);
    }
    response.sucesso = true;
    response.resumo = String.join(text, '\n');
    response.registos = cards(lines);
    return response;
  }

  // ─── Review ──────────────────────────────────────────────────────────

  private static Response review(
    Response response,
    Opportunity deal,
    Request request,
    LOBA_PR_AtivosNegocioLeitura.Config config
  ) {
    response.erro = LOBA_PR_NegocioAlvo.closedReason(deal);
    if (response.erro == null && !config.editavel) {
      response.erro = System.Label.LOBA_PR_AtivosNegocio_NaoPodesMudar;
    }
    if (response.erro != null) {
      return response;
    }
    List<LOBA_PR_AtivosNegocioLeitura.Linha> lines = LOBA_PR_AtivosNegocioLeitura.ler(
      deal.Id,
      config
    );
    if (lines.isEmpty()) {
      response.erro = String.format(
        System.Label.LOBA_PR_AtivosNegocio_SemLinhas,
        new List<String>{ deal.Name }
      );
      return response;
    }
    LOBA_PR_AtivosNegocioPesquisa.EscolhaLinha lineChoice = LOBA_PR_AtivosNegocioPesquisa.linha(
      lines,
      request.linha
    );
    if (lineChoice.linha == null) {
      response.erro = lineChoice.erro;
      return response;
    }
    LOBA_PR_AtivosNegocioLeitura.Linha line = lineChoice.linha;
    LOBA_PR_AtivosNegocioPesquisa.EscolhaAtivo assetChoice = LOBA_PR_AtivosNegocioPesquisa.ativo(
      LOBA_PR_AtivosNegocioPesquisa.ativosDoProduto(line.produtoId, config),
      request.ativo,
      line.produto
    );
    if (assetChoice.ativo == null) {
      response.erro = assetChoice.erro;
      response.registos = new List<Asset>();
      for (
        LOBA_PR_AtivosNegocioPesquisa.Opcao option : assetChoice.candidatos
      ) {
        response.candidatos +=
          (response.candidatos == '' ? '' : '\n') + option.texto();
        addCard(response.registos, option.id, option.nome);
      }
      return response;
    }
    LOBA_PR_AtivosNegocioPesquisa.Opcao chosen = assetChoice.ativo;
    if (chosen.id == line.ativoId) {
      response.erro = String.format(
        System.Label.LOBA_PR_AtivosNegocio_MesmoAtivo,
        new List<String>{ String.valueOf(line.numero), chosen.texto() }
      );
      return response;
    }
    response.sucesso = true;
    response.resumo = preview(deal, line, chosen);
    response.registos = new List<Asset>();
    addCard(response.registos, chosen.id, chosen.nome);
    if (line.ativoId != null) {
      addCard(response.registos, line.ativoId, line.ativoNome);
    }
    response.pedido = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.VIATURA,
      deal.Id,
      deal.SystemModstamp,
      null,
      new Map<String, Object>{
        KEY_LINE => String.valueOf(line.id),
        KEY_ASSET => String.valueOf(chosen.id)
      },
      seenOf(line.id, line.ativoId)
    );
    return response;
  }

  /** The preview, in order: deal and client, owner, the line, the asset now, the asset it gets, the ask. */
  private static String preview(
    Opportunity deal,
    LOBA_PR_AtivosNegocioLeitura.Linha line,
    LOBA_PR_AtivosNegocioPesquisa.Opcao chosen
  ) {
    List<String> text = new List<String>{ dealSentence(deal) };
    String owner = LOBA_PR_NegocioAlvo.ownerNote(deal);
    if (owner != null) {
      text.add(owner);
    }
    text.add(
      String.format(
        System.Label.LOBA_PR_AtivosNegocio_PrevLinha,
        new List<String>{
          String.valueOf(line.numero),
          line.produto ?? '',
          LOBA_PR_LinhasPedido.qty(line.quantidade)
        }
      )
    );
    text.add(
      line.ativoId == null
        ? System.Label.LOBA_PR_AtivosNegocio_PrevAgoraNenhum
        : String.format(
            System.Label.LOBA_PR_AtivosNegocio_PrevAgora,
            new List<String>{ LOBA_PR_AtivosNegocioLeitura.ativo(line) }
          )
    );
    text.add(
      String.format(
        System.Label.LOBA_PR_AtivosNegocio_PrevNovo,
        new List<String>{ chosen.texto() }
      )
    );
    text.add(System.Label.LOBA_PR_AtivosNegocio_PrevOk);
    return String.join(text, '\n');
  }

  // ─── Save ────────────────────────────────────────────────────────────

  private static Response save(
    Request request,
    LOBA_PR_AtivosNegocioLeitura.Config config
  ) {
    Response response = new Response();
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(request.pedido);
    // The stamp is compared later, once the deal is read: a deal closed since the review is told as closed.
    response.erro = LOBA_PR_Pedido.check(
      parts,
      LOBA_PR_Pedido.VIATURA,
      UserInfo.getUserId(),
      parts.visto
    );
    if (response.erro != null) {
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
    if (response.erro == null) {
      response.erro = LOBA_PR_Pedido.check(
        parts,
        LOBA_PR_Pedido.VIATURA,
        UserInfo.getUserId(),
        deal.SystemModstamp
      );
    }
    if (response.erro != null) {
      return response;
    }
    Id lineId = Id.valueOf((String) parts.carga.get(KEY_LINE));
    Id assetId = Id.valueOf((String) parts.carga.get(KEY_ASSET));
    LOBA_PR_AtivosNegocioLeitura.Linha line = lineOf(
      LOBA_PR_AtivosNegocioLeitura.ler(deal.Id, config),
      lineId
    );
    if (line == null || !seenOf(line.id, line.ativoId).equals(parts.visto2)) {
      response.erro = System.Label.LOBA_PR_AtivosNegocio_LinhaMudou;
      return response;
    }
    LOBA_PR_Resultado.Foto before = LOBA_PR_Resultado.fotografar(deal.Id);
    Savepoint point = Database.setSavepoint();
    try {
      OpportunityLineItem change = new OpportunityLineItem(Id = lineId);
      change.put(config.campo, assetId);
      update as user change;
    } catch (Exception e) {
      Database.rollback(point);
      response.erro = LOBA_PR_Erros.fromException(e);
      return response;
    }
    return report(response, deal, lineId, before, config);
  }

  /** What was swapped and what the org did, read back as the user. */
  private static Response report(
    Response response,
    Opportunity deal,
    Id lineId,
    LOBA_PR_Resultado.Foto before,
    LOBA_PR_AtivosNegocioLeitura.Config config
  ) {
    LOBA_PR_AtivosNegocioLeitura.Linha now = lineOf(
      LOBA_PR_AtivosNegocioLeitura.ler(deal.Id, config),
      lineId
    );
    List<String> sentences = new List<String>();
    if (now != null) {
      sentences.add(
        String.format(
          System.Label.LOBA_PR_AtivosNegocio_Gravado,
          new List<String>{
            String.valueOf(now.numero),
            now.produto ?? '',
            LOBA_PR_AtivosNegocioLeitura.ativo(now)
          }
        )
      );
      response.registos = cards(
        new List<LOBA_PR_AtivosNegocioLeitura.Linha>{ now }
      );
    }
    sentences.addAll(LOBA_PR_Resultado.relatarDepois(before, deal.Id, null));
    response.sucesso = true;
    response.resumo = String.join(sentences, '\n');
    return response;
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static void fillDeal(Response response, Opportunity deal) {
    response.oportunidadeId = String.valueOf(deal.Id);
    response.oportunidadeNome = deal.Name;
  }

  private static String dealSentence(Opportunity deal) {
    return String.format(
      System.Label.LOBA_PR_AtivosNegocio_Negocio,
      new List<String>{ deal.Name, deal.Account?.Name ?? '' }
    );
  }

  /** The line with the asset it holds: the second value a token sees, to know the line did not change. */
  private static String seenOf(Id lineId, Id assetId) {
    return String.valueOf(lineId) +
      SEPARATOR +
      (assetId == null ? '' : String.valueOf(assetId));
  }

  private static LOBA_PR_AtivosNegocioLeitura.Linha lineOf(
    List<LOBA_PR_AtivosNegocioLeitura.Linha> lines,
    Id lineId
  ) {
    for (LOBA_PR_AtivosNegocioLeitura.Linha line : lines) {
      if (line.id == lineId) {
        return line;
      }
    }
    return null;
  }

  /** The assets on the lines, as records for their cards (at most five, each once). */
  private static List<Asset> cards(
    List<LOBA_PR_AtivosNegocioLeitura.Linha> lines
  ) {
    List<Asset> cards = new List<Asset>();
    Set<Id> seen = new Set<Id>();
    for (LOBA_PR_AtivosNegocioLeitura.Linha line : lines) {
      if (cards.size() == LOBA_PR_AtivosNegocioPesquisa.MAX_OPTIONS) {
        break;
      }
      if (line.ativoId != null && seen.add(line.ativoId)) {
        addCard(cards, line.ativoId, line.ativoNome);
      }
    }
    return cards;
  }

  private static void addCard(List<Asset> cards, Id assetId, String name) {
    Asset card = card(assetId, name);
    if (card != null) {
      cards.add(card);
    }
  }

  /** The asset as a record for its card; null for an Id that is not an asset's. */
  private static Asset card(Id assetId, String name) {
    return assetId.getSobjectType() == Schema.Asset.SObjectType
      ? new Asset(Id = assetId, Name = name)
      : null;
  }
}
