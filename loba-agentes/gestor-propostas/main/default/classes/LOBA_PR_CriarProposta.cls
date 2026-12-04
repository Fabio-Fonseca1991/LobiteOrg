/**
 * Agent action "LOBA Criar proposta": creates a proposal (Quote) with its lines on a deal. The first write action of the
 * proposals writing engine, and the pattern the others copy: a review that writes nothing, a token, a save that reads only
 * the token, and a read-back of what the org did.
 *
 * Review («rever»): finds the deal (name, Id, or the record open on the user's page), refuses with the reason when it is
 * closed, does not take proposals, has no price book or already has a proposal waiting for approval, reads the lines the
 * user asked for (LOBA_PR_LinhasPedido), the conditions (LOBA_PR_CamposEscrita) and the discount, and returns a short
 * preview and a token (LOBA_PR_Pedido). Nothing is written. A line that is not resolved gives the lines text with the
 * question and no token.
 *
 * Save («gravar»): reads only the token, checks it, reads the deal again and repeats the refusals (the deal may have been
 * closed since; those refusals come before «the deal changed», because closing a deal is also a change), reads the lines
 * and the conditions back from the token, takes a picture of the deal, sets a savepoint and inserts the quote and its
 * lines as the user. The status is never set: the org's own default applies. Any failure rolls back to the savepoint and
 * answers with the org's own message (LOBA_PR_Erros), so nothing is left written. The answer says that the proposal was
 * created and what the org's automation did (LOBA_PR_Resultado).
 *
 * With «linhas» blank the lines are the deal's own products (LOBA_PR_CriarPropostaNegocio).
 * The discount goes into the org's proposal-level discount field (LOBA_AC_Config.QUOTE_DISCOUNT_FIELD) when it names one;
 * otherwise it becomes the discount of every line that has none of its own. One request per call.
 *
 * @example
 * "Faz uma proposta para a Frota Norte com 3 Sprinter e 2 Vito, 4 % de desconto" → modo rever, oportunidade "Frota Norte",
 * linhas "3 Sprinter; 2 Vito", desconto "4 %"; after the user's OK → modo gravar, pedido = the review's pedido
 */
public with sharing class LOBA_PR_CriarProposta {
  public static final String MODE_REVIEW = 'rever';
  public static final String MODE_SAVE = 'gravar';
  /** Token payload: the resolved lines (LOBA_PR_LinhasPedido.toPayload). */
  public static final String KEY_LINES = 'l';
  /** Token payload: the field values of the conditions (LOBA_PR_CamposEscrita.toPayload). */
  public static final String KEY_FIELDS = 'f';
  /** Token payload: the proposal discount in percent, as text; absent when none. */
  public static final String KEY_DISCOUNT = 'd';
  /** Token payload: the API name of the proposal-level discount field in use; absent when the lines carry it. */
  public static final String KEY_DISCOUNT_FIELD = 'df';
  /** Token payload: the proposal's name as asked; absent for the default. */
  public static final String KEY_NAME = 'n';

  /** What the user asked for. */
  public class Request {
    @InvocableVariable(
      label='Modo'
      required=true
      description='«rever» mostra o que seria criado e não grava nada; «gravar» cria o que uma revisão devolveu (usa só o pedido)'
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
      label='Linhas'
      description='O que o comercial pediu, com as palavras dele: quantidade e produto, separados por «;», por exemplo «3 produto A; 2 produto B»; um desconto da linha escreve-se «@ 5 %» no fim. Sem produtos, usam-se os que a oportunidade já tem'
    )
    public String linhas;
    @InvocableVariable(
      label='Condições'
      description='As condições da proposta como «Rótulo: valor; Rótulo: valor», só dos campos que a organização permite; vazio quando o comercial não disse nenhuma'
    )
    public String condicoes;
    @InvocableVariable(
      label='Desconto'
      description='A percentagem de desconto para a proposta toda, por exemplo «4 %» ou «4»; vazio quando o comercial não pediu desconto'
    )
    public String desconto;
    @InvocableVariable(
      label='Nome'
      description='O nome da proposta, só quando o comercial o disse; vazio dá um nome a partir da oportunidade'
    )
    public String nome;
  }

  /** The preview, the proposal created, or why neither. */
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
      description='A pré-visualização do que seria criado (modo «rever»), ou o que foi criado e o que a organização fez (modo «gravar»); com linhas por resolver, as linhas e a pergunta'
    )
    public String resumo;
    @InvocableVariable(
      label='Pedido'
      description='Só quando a revisão pode ser gravada: o texto que o modo «gravar» recebe, sem lhe mexer'
    )
    public String pedido;
    @InvocableVariable(
      label='Etapa sugerida'
      description='A etapa a propor quando a etapa é a única coisa que impede a proposta; vazio nos outros casos'
    )
    public String etapaSugerida;
    @InvocableVariable(label='Id da proposta')
    public String propostaId;
    @InvocableVariable(label='Número da proposta')
    public String propostaNumero;
    @InvocableVariable(label='Id da oportunidade')
    public String oportunidadeId;
    @InvocableVariable(label='Nome da oportunidade')
    public String oportunidadeNome;
    @InvocableVariable(
      label='Proposta'
      description='A proposta criada, que o painel mostra como cartão'
    )
    public List<Quote> registos;
  }

  /**
   * Reviews or creates the proposal of each request (one per call).
   * @param requests The requests; a second one in the same call is refused
   * @return One response per request, in order
   */
  @InvocableMethod(
    label='LOBA Criar proposta'
    description='Cria uma proposta (Quote) com as suas linhas numa oportunidade, ao preço do catálogo. Com o modo «rever» mostra o que seria criado e devolve um pedido, sem gravar nada; com «gravar» e esse pedido cria a proposta em rascunho e diz o que a organização fez. Usa o desconto e as condições que o comercial disse. Sem produtos nas «linhas», usa os produtos que a oportunidade já tem, com os preços, quantidades e descontos dela.'
    category='LOBA'
  )
  public static List<Response> criar(List<Request> requests) {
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
    response.erro = System.Label.LOBA_PR_CriarProposta_ModoInvalido;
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
    LOBA_PR_CriarPropostaRegras.Verificacao check = LOBA_PR_CriarPropostaRegras.verificar(
      deal
    );
    fillDeal(response, deal);
    if (check.erro != null) {
      response.erro = check.erro;
      response.etapaSugerida = check.etapaSugerida;
      return response;
    }
    // Products named: matched to the price book. None named: the deal's own, as Salesforce's «New Quote» does.
    LOBA_PR_CriarPropostaNegocio.Leitura own = LOBA_PR_CriarPropostaNegocio.ler(
      deal,
      request.linhas
    );
    if (own.erro != null) {
      response.erro = own.erro;
      return response;
    }
    List<LOBA_PR_LinhasPedido.Linha> lines = own.linhas;
    if (lines.isEmpty()) {
      response.erro = System.Label.LOBA_PR_CriarProposta_SemLinhas;
      return response;
    }
    for (LOBA_PR_LinhasPedido.Linha line : lines) {
      if (!line.resolvida()) {
        response.resumo = LOBA_PR_LinhasPedido.texto(lines);
        response.erro = System.Label.LOBA_PR_CriarProposta_LinhasPorResolver;
        return response;
      }
    }
    LOBA_PR_CamposEscrita.Result conditions = LOBA_PR_CamposEscrita.parse(
      'Quote',
      LOBA_AC_Config.QUOTE_CONDITION_FIELDS,
      request.condicoes,
      true
    );
    if (!conditions.ok()) {
      response.erro = conditions.errorText();
      return response;
    }
    Decimal discount;
    String discountField;
    try {
      discount = LOBA_PR_CriarPropostaRegras.lerDesconto(request.desconto);
    } catch (IllegalArgumentException e) {
      response.erro = String.format(
        System.Label.LOBA_PR_CriarProposta_DescontoInvalido,
        new List<String>{ request.desconto.trim() }
      );
      return response;
    }
    if (discount != null) {
      String configured = LOBA_PR_CriarPropostaRegras.campoDescontoConfigurado();
      if (configured == '') {
        for (LOBA_PR_LinhasPedido.Linha line : lines) {
          line.desconto = line.desconto ?? discount;
        }
      } else {
        discountField = LOBA_PR_CriarPropostaRegras.campoUtilizavel(configured);
        if (discountField == null) {
          response.erro = String.format(
            System.Label.LOBA_PR_CriarProposta_CampoDescontoInvalido,
            new List<String>{ configured }
          );
          return response;
        }
      }
    }
    response.sucesso = true;
    response.resumo = preview(
      deal,
      own.texto(),
      conditions,
      discount,
      discountField,
      check
    );
    response.pedido = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.CRIAR,
      deal.Id,
      deal.SystemModstamp,
      payload(own.toPayload(), conditions, discount, discountField, request.nome)
    );
    return response;
  }

  private static Map<String, Object> payload(
    List<Object> lines,
    LOBA_PR_CamposEscrita.Result conditions,
    Decimal discount,
    String discountField,
    String name
  ) {
    return new Map<String, Object>{
      KEY_LINES => lines,
      KEY_FIELDS => LOBA_PR_CamposEscrita.toPayload(conditions.values),
      KEY_DISCOUNT => discount?.toPlainString(),
      KEY_DISCOUNT_FIELD => discountField,
      KEY_NAME => String.isBlank(name) ? null : name.trim()
    };
  }

  /** The preview, in order: deal and client, owner note, lines and total, conditions, discount, other proposals, warning, ask. */
  private static String preview(
    Opportunity deal,
    String linesText,
    LOBA_PR_CamposEscrita.Result conditions,
    Decimal discount,
    String discountField,
    LOBA_PR_CriarPropostaRegras.Verificacao check
  ) {
    List<String> text = new List<String>{
      String.format(
        System.Label.LOBA_PR_CriarProposta_PrevNegocio,
        new List<String>{ deal.Name, deal.Account?.Name ?? '' }
      )
    };
    String owner = LOBA_PR_NegocioAlvo.ownerNote(deal);
    if (owner != null) {
      text.add(owner);
      text.add(System.Label.LOBA_PR_CriarProposta_PrevEmTeuNome);
    }
    text.add(linesText);
    text.addAll(conditions.lines);
    if (discount != null) {
      text.add(
        String.format(
          discountField == null
            ? System.Label.LOBA_PR_CriarProposta_PrevDescontoLinhas
            : System.Label.LOBA_PR_CriarProposta_PrevDescontoCampo,
          new List<String>{ LOBA_PR_LinhasPedido.qty(discount) }
        )
      );
    }
    for (Quote alive : check.vivas) {
      text.add(
        String.format(
          System.Label.LOBA_PR_CriarProposta_PrevOutra,
          new List<String>{
            alive.QuoteNumber,
            LOBA_AC_PicklistLabels.labelOf(Quote.Status, alive.Status),
            LOBA_PR_LinhasPedido.money(alive.TotalPrice ?? 0)
          }
        )
      );
    }
    String warning = LOBA_AC_Config.get(LOBA_AC_Config.NEW_QUOTE_WARNING);
    if (!check.vivas.isEmpty() && String.isNotBlank(warning)) {
      text.add(warning.trim());
    }
    text.add(System.Label.LOBA_PR_CriarProposta_PrevOk);
    return String.join(text, '\n');
  }

  // ─── Save ────────────────────────────────────────────────────────────

  private static Response save(Request request) {
    Response response = new Response();
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(request.pedido);
    // The stamp is compared later, once the deal is read: a deal closed since the review is told as closed.
    String refused = LOBA_PR_Pedido.check(
      parts,
      LOBA_PR_Pedido.CRIAR,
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
    LOBA_PR_CriarPropostaRegras.Verificacao check = LOBA_PR_CriarPropostaRegras.verificar(
      deal
    );
    if (check.erro != null) {
      response.erro = check.erro;
      response.etapaSugerida = check.etapaSugerida;
      return response;
    }
    response.erro = LOBA_PR_Pedido.check(
      parts,
      LOBA_PR_Pedido.CRIAR,
      UserInfo.getUserId(),
      deal.SystemModstamp
    );
    if (response.erro != null) {
      return response;
    }
    return insertQuote(response, deal, parts.carga);
  }

  private static Response insertQuote(
    Response response,
    Opportunity deal,
    Map<String, Object> carga
  ) {
    List<Object> rows = (List<Object>) carga.get(KEY_LINES);
    LOBA_PR_LinhasPedido.Leitura lines = LOBA_PR_LinhasPedido.fromPayload(
      rows,
      deal.Pricebook2Id
    );
    if (lines.erro != null || lines.linhas.isEmpty()) {
      response.erro = lines.erro ??
        System.Label.LOBA_PR_CriarProposta_SemLinhas;
      return response;
    }
    LOBA_PR_CamposEscrita.Result fields = LOBA_PR_CamposEscrita.fromPayload(
      'Quote',
      (Map<String, Object>) carga.get(KEY_FIELDS)
    );
    if (!fields.ok()) {
      response.erro = fields.errorText();
      return response;
    }
    Quote quote = new Quote(
      Name = quoteName(carga, deal),
      OpportunityId = deal.Id,
      Pricebook2Id = deal.Pricebook2Id
    );
    LOBA_PR_CamposEscrita.apply(quote, fields.values);
    String discountField = (String) carga.get(KEY_DISCOUNT_FIELD);
    if (carga.get(KEY_DISCOUNT) != null && discountField != null) {
      if (LOBA_PR_CriarPropostaRegras.campoUtilizavel(discountField) == null) {
        response.erro = String.format(
          System.Label.LOBA_PR_CriarProposta_CampoDescontoInvalido,
          new List<String>{ discountField }
        );
        return response;
      }
      LOBA_PR_CamposEscrita.apply(
        quote,
        new Map<String, Object>{
          discountField => Decimal.valueOf((String) carga.get(KEY_DISCOUNT))
        }
      );
    }
    LOBA_PR_Resultado.Foto before = LOBA_PR_Resultado.fotografar(deal.Id);
    Savepoint point = Database.setSavepoint();
    try {
      insert as user quote;
      insert as user LOBA_PR_CriarPropostaNegocio.toQuoteLines(
        lines.linhas,
        rows,
        quote.Id
      );
    } catch (Exception e) {
      Database.rollback(point);
      response.erro = LOBA_PR_Erros.fromException(e);
      return response;
    }
    return report(response, deal, quote.Id, before);
  }

  /** What was created and what the org did, read back as the user. */
  private static Response report(
    Response response,
    Opportunity deal,
    Id quoteId,
    LOBA_PR_Resultado.Foto before
  ) {
    Quote created = [
      SELECT Id, Name, QuoteNumber, Status, OpportunityId, ExpirationDate
      FROM Quote
      WHERE Id = :quoteId
      WITH USER_MODE
    ];
    List<String> sentences = new List<String>{
      String.format(
        System.Label.LOBA_PR_CriarProposta_Criada,
        new List<String>{ created.QuoteNumber, deal.Name }
      )
    };
    sentences.addAll(LOBA_PR_Resultado.relatarDepois(before, deal.Id, quoteId));
    response.sucesso = true;
    response.resumo = String.join(sentences, '\n');
    response.propostaId = String.valueOf(created.Id);
    response.propostaNumero = created.QuoteNumber;
    response.registos = new List<Quote>{ created };
    return response;
  }

  private static String quoteName(Map<String, Object> carga, Opportunity deal) {
    String asked = (String) carga.get(KEY_NAME);
    return String.isNotBlank(asked)
      ? asked
      : String.format(
          System.Label.LOBA_PR_CriarProposta_NomePadrao,
          new List<String>{ deal.Name }
        );
  }

  private static void fillDeal(Response response, Opportunity deal) {
    response.oportunidadeId = String.valueOf(deal.Id);
    response.oportunidadeNome = deal.Name;
  }
}
