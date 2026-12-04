/**
 * Agent action "LOBA Alterar proposta": changes a proposal (Quote) that can still change: its lines (add, remove, a new
 * quantity, a discount on a line), its conditions and its discount. Step 3 of the proposals writing engine, built on the
 * pattern of LOBA_PR_CriarProposta: a review that writes nothing, a token, a save that reads only the token, and a
 * read-back of what the org did.
 *
 * Review («rever»): finds the proposal (LOBA_PR_PropostaLeitura: its number, its Id, the deal's or the client's name, or the
 * record open on the page), refuses with the reason when its deal is closed or its status is not one of
 * LOBA_AC_Config.editableStatuses() (a new proposal is the way then), matches the user's words to the proposal's lines
 * (LOBA_PR_AlterarPropostaLeitura: a word that fits several lines or none is a question, with no token), reads the new
 * lines (LOBA_PR_LinhasPedido), the conditions (LOBA_PR_CamposEscrita) and the discount, and shows what changes and how the
 * proposal will be (LOBA_PR_AlterarPropostaPrev). When the org allows a rehearsal and the change only updates records that
 * exist, the total and the org's own fields are the org's real ones; otherwise the total is an estimate and says so.
 * Nothing is written.
 *
 * Save («gravar»): reads only the token, in the order of the create action: the token's kind and user, then the refusals
 * again (a deal closed since, a status that no longer allows changes; they come before «the proposal changed», because
 * both are changes), then the stamp. Then LOBA_PR_AlterarPropostaGravar writes as the user inside a savepoint (any failure
 * rolls back and answers with the org's own message) and the answer says what the org's automation did
 * (LOBA_PR_Resultado). One request per call.
 *
 * The discount goes into the org's proposal-level discount field (LOBA_AC_Config.QUOTE_DISCOUNT_FIELD) when it names one;
 * otherwise it becomes the discount of every line that did not get one of its own in this request. A discount of 0 removes it.
 *
 * @example
 * "Muda a proposta 17: 5 Sprinter em vez de 3, tira o Atego, 2 Vito, prazo 48" → modo rever, proposta "17",
 * quantidades "Sprinter: 5", tirar "Atego", acrescentar "2 Vito", condicoes "Prazo: 48"; after the OK → modo gravar
 */
public with sharing class LOBA_PR_AlterarProposta {
  public static final String MODE_REVIEW = 'rever';
  public static final String MODE_SAVE = 'gravar';

  /** What the user asked for. */
  public class Request {
    @InvocableVariable(
      label='Modo'
      required=true
      description='«rever» mostra o que seria alterado e não grava nada; «gravar» altera o que uma revisão devolveu (usa só o pedido)'
    )
    public String modo;
    @InvocableVariable(
      label='Pedido'
      description='O pedido que a revisão devolveu, tal e qual; só é lido com o modo «gravar» e é a única coisa que esse modo lê'
    )
    public String pedido;
    @InvocableVariable(
      label='Proposta'
      description='O número ou o Id da proposta, ou o nome da oportunidade ou do cliente; vazio quando o comercial tem a proposta aberta no ecrã'
    )
    public String proposta;
    @InvocableVariable(
      label='Registo aberto'
      description='O Id do registo aberto no ecrã do comercial (proposta, oportunidade ou conta), quando existe; usado quando «proposta» está vazia ou não encontra nada'
    )
    public String registoAberto;
    @InvocableVariable(
      label='Acrescentar'
      description='Linhas a acrescentar, com as palavras do comercial: quantidade e produto, separados por «;», por exemplo «2 produto A; 1 produto B»; um desconto da linha escreve-se «@ 5 %» no fim'
    )
    public String acrescentar;
    @InvocableVariable(
      label='Tirar'
      description='Linhas a tirar: as palavras do produto, separadas por «;», por exemplo «produto A; produto B»'
    )
    public String tirar;
    @InvocableVariable(
      label='Quantidades'
      description='Novas quantidades de linhas que já lá estão, como «produto: quantidade» separados por «;», por exemplo «produto A: 5; produto B: 1»'
    )
    public String quantidades;
    @InvocableVariable(
      label='Descontos das linhas'
      description='Um desconto em linhas que já lá estão, como «produto: percentagem» separados por «;», por exemplo «produto A: 5 %»; «0» tira o desconto'
    )
    public String descontosLinhas;
    @InvocableVariable(
      label='Condições'
      description='As condições a mudar como «Rótulo: valor; Rótulo: valor», só dos campos que a organização permite; vazio quando o comercial não pediu nenhuma'
    )
    public String condicoes;
    @InvocableVariable(
      label='Desconto'
      description='A percentagem de desconto para a proposta toda, por exemplo «4 %» ou «4»; «0» tira o desconto; vazio quando o comercial não pediu desconto'
    )
    public String desconto;
  }

  /** The preview, the proposal changed, or why neither. */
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
      description='A pré-visualização do que seria alterado (modo «rever»), ou o que foi alterado e o que a organização fez (modo «gravar»); com linhas por resolver, as linhas e a pergunta'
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
      description='O estado da proposta, como a organização o escreve'
    )
    public String estado;
    @InvocableVariable(
      label='Proposta alterada'
      description='A proposta alterada, que o painel mostra como cartão'
    )
    public List<Quote> registos;
  }

  /**
   * Reviews or changes the proposal of each request (one per call).
   * @param requests The requests; a second one in the same call is refused
   * @return One response per request, in order
   */
  @InvocableMethod(
    label='LOBA Alterar proposta'
    description='Altera uma proposta que ainda pode mudar: acrescenta ou tira produtos, muda quantidades, põe um desconto numa linha ou na proposta, muda condições. Com o modo «rever» mostra o que mudaria e devolve um pedido, sem gravar nada; com «gravar» e esse pedido altera a proposta e diz o que a organização fez.'
    category='LOBA'
  )
  public static List<Response> alterar(List<Request> requests) {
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
    response.erro = System.Label.LOBA_PR_CriarProposta_ModoInvalido;
    return response;
  }

  // ─── Review ──────────────────────────────────────────────────────────

  private static Response review(Request request) {
    Response response = new Response();
    LOBA_PR_PropostaLeitura.Encontrada found = LOBA_PR_PropostaLeitura.find(
      request.proposta,
      LOBA_AC_Pesquisa.recordId(request.registoAberto)
    );
    if (found.proposta == null) {
      response.erro = found.erro;
      response.candidatos = found.candidatos;
      return response;
    }
    LOBA_PR_CamposEscrita.Result conditions = LOBA_PR_CamposEscrita.parse(
      'Quote',
      LOBA_AC_Config.QUOTE_CONDITION_FIELDS,
      request.condicoes,
      false
    );
    String configured = LOBA_PR_CriarPropostaRegras.campoDescontoConfigurado();
    String discountField = LOBA_PR_AlterarPropostaLeitura.campoAtualizavel(
      configured
    );
    List<String> toRead = new List<String>(conditions.values.keySet());
    if (discountField != null) {
      toRead.add(discountField);
    }
    Quote quote = LOBA_PR_AlterarPropostaLeitura.quote(
      found.proposta.Id,
      toRead
    );
    if (quote == null) {
      response.erro = System.Label.LOBA_PR_AlterarProposta_NaoEncontrada;
      return response;
    }
    fillQuote(response, quote);
    response.erro = LOBA_PR_AlterarPropostaLeitura.recusa(quote);
    if (response.erro != null) {
      return response;
    }
    if (nothingAsked(request)) {
      response.erro = String.format(
        System.Label.LOBA_PR_AlterarProposta_NadaPedido,
        new List<String>{ quote.QuoteNumber }
      );
      return response;
    }
    LOBA_PR_AlterarPropostaLeitura.Mudanca change = LOBA_PR_AlterarPropostaPalavras.ler(
      quote,
      LOBA_PR_AlterarPropostaLeitura.linhas(quote.Id),
      request.tirar,
      request.quantidades,
      request.descontosLinhas
    );
    response.erro = change.erro ??
      completeChange(
        change,
        request,
        conditions,
        configured,
        discountField,
        response
      );
    if (response.erro != null) {
      return response;
    }
    LOBA_PR_AlterarPropostaPrev.Ensaio rehearsal;
    if (LOBA_PR_AlterarPropostaPrev.ensaiavel(change)) {
      rehearsal = LOBA_PR_AlterarPropostaPrev.ensaiar(change);
      if (rehearsal.erro != null) {
        response.erro = rehearsal.erro;
        return response;
      }
    }
    response.sucesso = true;
    response.resumo = LOBA_PR_AlterarPropostaPrev.texto(
      change,
      rehearsal,
      found.regra
    );
    response.pedido = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.ALTERAR,
      quote.Id,
      quote.SystemModstamp,
      LOBA_PR_AlterarPropostaGravar.payload(change)
    );
    return response;
  }

  /**
   * Adds the new lines, the conditions and the discount to a change whose words about the lines were understood, and
   * closes it. Returns the sentence that stops the review (a line to resolve, a bad condition, a bad discount, a change that
   * changes nothing, a proposal left without lines), or null.
   */
  private static String completeChange(
    LOBA_PR_AlterarPropostaLeitura.Mudanca change,
    Request request,
    LOBA_PR_CamposEscrita.Result conditions,
    String configured,
    String discountField,
    Response response
  ) {
    Quote quote = change.proposta;
    List<LOBA_PR_LinhasPedido.Linha> added = LOBA_PR_LinhasPedido.match(
      LOBA_PR_LinhasPedido.parse(request.acrescentar),
      quote.Pricebook2Id
    );
    for (LOBA_PR_LinhasPedido.Linha line : added) {
      if (!line.resolvida()) {
        response.resumo = LOBA_PR_LinhasPedido.texto(added);
        return System.Label.LOBA_PR_CriarProposta_LinhasPorResolver;
      }
    }
    if (!conditions.ok()) {
      return conditions.errorText();
    }
    change.novas = added;
    change.condicoes = conditions;
    try {
      change.descontoGeral = LOBA_PR_CriarPropostaRegras.lerDesconto(
        request.desconto
      );
    } catch (IllegalArgumentException e) {
      return String.format(
        System.Label.LOBA_PR_CriarProposta_DescontoInvalido,
        new List<String>{ request.desconto.trim() }
      );
    }
    if (change.descontoGeral == null && String.isNotBlank(request.desconto)) {
      change.descontoGeral = 0;
    }
    if (change.descontoGeral != null && configured != '') {
      if (discountField == null) {
        return String.format(
          System.Label.LOBA_PR_CriarProposta_CampoDescontoInvalido,
          new List<String>{ configured }
        );
      }
      change.campoDesconto = discountField;
    }
    LOBA_PR_AlterarPropostaLeitura.fechar(change);
    if (!change.temMudanca()) {
      return String.format(
        System.Label.LOBA_PR_AlterarProposta_JaEAssim,
        new List<String>{ quote.QuoteNumber }
      );
    }
    if (LOBA_PR_AlterarPropostaLeitura.finais(change).isEmpty()) {
      return String.format(
        System.Label.LOBA_PR_AlterarProposta_TirarTudo,
        new List<String>{ quote.QuoteNumber }
      );
    }
    return null;
  }

  private static Boolean nothingAsked(Request request) {
    for (
      String words : new List<String>{
        request.acrescentar,
        request.tirar,
        request.quantidades,
        request.descontosLinhas,
        request.condicoes,
        request.desconto
      }
    ) {
      if (String.isNotBlank(words)) {
        return false;
      }
    }
    return true;
  }

  // ─── Save ────────────────────────────────────────────────────────────

  private static Response save(Request request) {
    Response response = new Response();
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(request.pedido);
    // The stamp is compared later, once the proposal is read: a deal closed since the review is told as closed.
    response.erro = LOBA_PR_Pedido.check(
      parts,
      LOBA_PR_Pedido.ALTERAR,
      UserInfo.getUserId(),
      parts.visto
    );
    if (response.erro != null) {
      return response;
    }
    Quote quote = LOBA_PR_AlterarPropostaLeitura.quote(parts.registo, null);
    if (quote == null) {
      response.erro = LOBA_PR_Pedido.ERROR_CHANGED;
      return response;
    }
    fillQuote(response, quote);
    response.erro = LOBA_PR_AlterarPropostaLeitura.recusa(quote);
    if (response.erro == null) {
      response.erro = LOBA_PR_Pedido.check(
        parts,
        LOBA_PR_Pedido.ALTERAR,
        UserInfo.getUserId(),
        quote.SystemModstamp
      );
    }
    if (response.erro != null) {
      return response;
    }
    LOBA_PR_AlterarPropostaGravar.Aplicada done = LOBA_PR_AlterarPropostaGravar.aplicar(
      quote,
      parts.carga
    );
    if (done.erro != null) {
      response.erro = done.erro;
      return response;
    }
    return report(response, quote, done.antes);
  }

  /** What was changed and what the org did, read back as the user. */
  private static Response report(
    Response response,
    Quote quote,
    LOBA_PR_Resultado.Foto before
  ) {
    Quote changed = LOBA_PR_AlterarPropostaLeitura.quote(quote.Id, null) ??
      quote;
    List<String> sentences = new List<String>{
      String.format(
        System.Label.LOBA_PR_AlterarProposta_Alterada,
        new List<String>{ quote.QuoteNumber, quote.Opportunity?.Name ?? '' }
      )
    };
    sentences.addAll(
      LOBA_PR_Resultado.relatarDepois(before, quote.OpportunityId, quote.Id)
    );
    response.sucesso = true;
    response.resumo = String.join(sentences, '\n');
    fillQuote(response, changed);
    response.registos = new List<Quote>{ changed };
    return response;
  }

  private static void fillQuote(Response response, Quote quote) {
    response.propostaId = String.valueOf(quote.Id);
    response.propostaNumero = quote.QuoteNumber;
    response.oportunidadeId = quote.OpportunityId == null
      ? null
      : String.valueOf(quote.OpportunityId);
    response.oportunidadeNome = quote.Opportunity?.Name;
    response.estado = LOBA_AC_PicklistLabels.labelOf(
      Schema.Quote.Status,
      quote.Status
    );
  }
}
