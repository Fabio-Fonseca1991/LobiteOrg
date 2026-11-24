/**
 * Agent action "LOBA Definir pagamento" (Passo 7): the payment condition and term of a quote, in the rep's words.
 * In «rever» it reads them, shows the plan they give (LOBA_PagamentoRegras) and whether the manager must approve,
 * and returns the request; it writes nothing. The save takes only that request, after the rep's OK, and updates the
 * quote as the rep: the Quote trigger then writes the plan and sends an Approved or Presented quote back to Draft.
 * Custom because Salesforce has no payment terms on Quote (Payment Schedules belong to Revenue Cloud Billing).
 */
public with sharing class LOBA_DefinirPagamento {
  public static final String ERROR_FIXED =
    'Esta proposta já foi respondida ou está com o gestor: as condições de pagamento não mudam. ' +
    'Para outras condições, prepara uma nova versão.';
  public static final String ERROR_NOTHING = 'Diz a condição de pagamento ou o prazo que o cliente quer.';
  public static String ERROR_TERM {
    get {
      List<String> days = new List<String>();
      List<Integer> sorted = new List<Integer>(terms());
      sorted.sort();
      for (Integer term : sorted) {
        days.add(String.valueOf(term));
      }
      String last = days.remove(days.size() - 1);
      return 'Prazo de pagamento: ' +
        (days.isEmpty() ? '' : String.join(days, ', ') + ' ou ') +
        last +
        ' dias.';
    }
  }
  public static final String ERROR_PREVIEW_FIRST = 'Mostra primeiro o resumo ao comercial (modo rever) e regista só depois do OK dele.';
  public static final String ERROR_TWICE = 'Esta proposta já vai noutro pedido desta chamada.';
  public static final String ERROR_OTHER_QUOTE = 'O resumo que mostraste era de outra proposta: mostra primeiro o plano desta (modo rever).';
  public static String WILL_GO_BACK {
    get {
      return '\nA proposta volta a ' +
        LOBA_QuoteStatus.rotulo(DRAFT) +
        ': tens de a validar outra vez.';
    }
  }
  public static String WENT_BACK {
    get {
      return '\nA proposta voltou a ' +
        LOBA_QuoteStatus.rotulo(DRAFT) +
        ': valida-a outra vez.';
    }
  }
  private static final String REVIEW = 'rever';
  private static final String DRAFT = LOBA_QuoteStatus.DRAFT;
  private static final String SEPARATOR = '|';
  private static final Pattern NUMBER_IN_WORDS = Pattern.compile('(\\d{1,3})');

  /** The quote and what the client wants. */
  public class Request {
    @InvocableVariable(
      label='Proposta'
      description='Id ou número da proposta, ou o nome da oportunidade'
      required=true
    )
    public String proposta;
    @InvocableVariable(
      label='Condição'
      description='A rever: a condição nas palavras do comercial («em 3 prestações», «50/50», «a pronto»); vazio se só muda o prazo'
    )
    public String condicao;
    @InvocableVariable(
      label='Prazo'
      description='A rever: o prazo nas palavras do comercial («a 60 dias», «pronto pagamento»); vazio se não muda'
    )
    public String prazo;
    @InvocableVariable(
      label='Modo'
      description='rever: mostra o plano e devolve o pedido, sem registar; vazio: regista o pedido'
    )
    public String modo;
    @InvocableVariable(
      label='Pedido'
      description='Só para registar: o pedido devolvido pelo modo rever, sem mudar'
    )
    public String pedido;
  }

  /** What was read, or what was saved. */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso = false;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(
      label='Resumo'
      description='O plano de pagamento, com os valores e se precisa do gestor'
    )
    public String resumo;
    @InvocableVariable(
      label='Pedido'
      description='A rever: o pedido que o agente passa, sem mudar, para registar depois do OK'
    )
    public String pedido = '';
  }

  /** One request, read. */
  private class Change {
    Quote stored;
    String condition;
    Integer days;
    Boolean leavesDraft;
  }

  /**
   * Previews or saves each quote's payment condition and term.
   * @param requests Quotes and what the client wants
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA Definir pagamento'
    description='Condição e prazo de pagamento de uma proposta: em modo rever mostra o plano (parcelas com IVA, se precisa do gestor) sem registar; regista só o pedido que o modo rever devolveu, depois do OK do comercial.'
    category='LOBA'
  )
  public static List<Response> definir(List<Request> requests) {
    String off = LOBA_Capacidades.refusal(LOBA_Capacidades.PAYMENT);
    if (off != null) {
      return refused(requests.size(), off);
    }
    List<String> terms = new List<String>();
    for (Request request : requests) {
      terms.add(request.proposta);
    }
    List<LOBA_PropostaPesquisa.Encontrada> found = LOBA_PropostaPesquisa.findAll(
      terms
    );
    Set<Id> quoteIds = new Set<Id>();
    for (LOBA_PropostaPesquisa.Encontrada one : found) {
      if (one.proposta != null) {
        quoteIds.add(one.proposta.Id);
      }
    }
    Map<Id, Quote> stored = read(quoteIds);
    List<Response> responses = new List<Response>();
    Map<Id, Quote> updates = new Map<Id, Quote>();
    Map<Integer, Change> saving = new Map<Integer, Change>();
    for (Integer i = 0; i < requests.size(); i++) {
      Response response = new Response();
      responses.add(response);
      Boolean review = LOBA_Pesquisa.plain(requests[i].modo) == REVIEW;
      Change change = readRequest(
        requests[i],
        found[i],
        stored,
        review,
        response
      );
      if (change == null) {
        continue;
      }
      LOBA_PagamentoRegras.Plano plan = planOf(change);
      if (plan.erro != null) {
        response.erro = plan.erro;
        continue;
      }
      if (review) {
        response.sucesso = true;
        response.pedido =
          change.stored.Id +
          SEPARATOR +
          (change.condition ?? '') +
          SEPARATOR +
          plan.prazoDias;
        response.resumo =
          'Vou registar na proposta nº ' +
          change.stored.QuoteNumber +
          ':\n' +
          plan.texto() +
          (change.leavesDraft ? WILL_GO_BACK : '');
        continue;
      }
      if (updates.containsKey(change.stored.Id)) {
        response.erro = ERROR_TWICE;
        continue;
      }
      updates.put(
        change.stored.Id,
        new Quote(
          Id = change.stored.Id,
          LOBA_Condicao_Pagamento__c = change.condition,
          LOBA_Prazo_Pagamento_Dias__c = change.days
        )
      );
      saving.put(i, change);
    }
    save(updates, saving, responses);
    return responses;
  }

  /** The refusal, once per request: the capability is off, so nothing is read or written. */
  private static List<Response> refused(Integer count, String reason) {
    List<Response> responses = new List<Response>();
    while (responses.size() < count) {
      Response response = new Response();
      response.sucesso = false;
      response.erro = reason;
      responses.add(response);
    }
    return responses;
  }

  /** Who asks for what: the quote, the condition and the term, or the reason it can't be done in response.erro. */
  private static Change readRequest(
    Request request,
    LOBA_PropostaPesquisa.Encontrada found,
    Map<Id, Quote> stored,
    Boolean review,
    Response response
  ) {
    Quote q = found.proposta == null ? null : stored.get(found.proposta.Id);
    if (q == null) {
      response.erro =
        (found.erro ?? LOBA_PropostaPesquisa.ERROR_NOT_FOUND) +
        (found.candidatos == null ? '' : '\n' + found.candidatos);
      return null;
    }
    if (LOBA_PagamentoQuote.isFixed(q.Status)) {
      response.erro = ERROR_FIXED;
      return null;
    }
    Change change = new Change();
    change.stored = q;
    change.leavesDraft = q.Status != DRAFT;
    change.condition = q.LOBA_Condicao_Pagamento__c;
    change.days = q.LOBA_Prazo_Pagamento_Dias__c?.intValue();
    if (!review) {
      // Only what the preview returned is saved: the rep said OK to that plan.
      List<String> parts = (request.pedido ?? '').split('\\|', -1);
      if (parts.size() != 3) {
        return fail(response, ERROR_PREVIEW_FIRST);
      }
      // The rep changed deal between the preview and his OK: nothing is saved on this one.
      if (parts[0].trim() != String.valueOf(q.Id)) {
        return fail(response, ERROR_OTHER_QUOTE);
      }
      change.condition = parts[1].trim() == '' ? null : parts[1].trim();
      String days = parts[2].trim();
      change.days = days.isNumeric() ? Integer.valueOf(days) : change.days;
      return acceptsTerm(change.days) ? change : fail(response, ERROR_TERM);
    }
    if (String.isBlank(request.condicao) && String.isBlank(request.prazo)) {
      return fail(response, ERROR_NOTHING);
    }
    // A term said with the condition («50/50 a 60 dias»), or alone in the condition's place («pagamento a 60 dias»).
    Integer said = String.isBlank(request.prazo)
      ? embeddedDays(request.condicao)
      : null;
    if (String.isNotBlank(request.condicao)) {
      String read;
      try {
        read = LOBA_PagamentoRegras.ler(request.condicao);
      } catch (LOBA_PagamentoRegras.AmbiguaException e) {
        return fail(response, 'Diz-me qual: ' + e.getMessage() + '.');
      }
      if (read != null) {
        change.condition = read;
      } else if (said == null) {
        return fail(
          response,
          'Não percebi a condição de pagamento. Para esta proposta pode ser: ' +
            String.join(
              LOBA_PagamentoRegras.possiveis(
                q.TotalPrice,
                q.Account?.LOBA_Potencial__c,
                creditOf(q)
              ),
              ', '
            ) +
            '.'
        );
      }
    }
    if (said != null) {
      if (said < 0) {
        return fail(response, ERROR_TERM);
      }
      change.days = said;
    }
    if (String.isNotBlank(request.prazo)) {
      change.days = daysOf(request.prazo);
      if (change.days == null) {
        return fail(response, ERROR_TERM);
      }
    }
    return change;
  }

  /** The terms (Lobite: 0, 30 and 60 days). */
  private static Set<Integer> terms() {
    Set<Integer> days = new Set<Integer>();
    for (
      String term : LOBA_Config.listOf(
        LOBA_Config.PAYMENT_TERMS,
        new List<String>{ '0', '30', '60' }
      )
    ) {
      if (term.isNumeric()) {
        days.add(Integer.valueOf(term));
      }
    }
    return days.isEmpty() ? new Set<Integer>{ 0, 30, 60 } : days;
  }

  /** Whether a term is allowed; no days said is the default term (Lobite: 30). */
  @TestVisible
  private static Boolean acceptsTerm(Integer days) {
    return terms().contains(days ?? LOBA_Config.defaultPaymentTerm());
  }

  /**
   * A configured word as the rep's words are read: without case, accents or anything but letters and digits. A word
   * with nothing left (it would be found in any text) is replaced by Lobite's.
   */
  private static String wordOf(String key, String fallback) {
    String word = LOBA_Pesquisa.plain(LOBA_Config.textOf(key, fallback))
      .replaceAll('[^a-z0-9 ]', '')
      .trim();
    return word == '' ? fallback : word;
  }

  /** The days said among other words («… a 60 dias»): null when none are said, -1 when they are not a term. */
  @TestVisible
  private static Integer embeddedDays(String words) {
    Matcher said = Pattern.compile(
        '(\\d{1,3})\\s*' + wordOf(LOBA_Config.DAYS_WORD, 'dias')
      )
      .matcher(LOBA_Pesquisa.plain(words));
    if (!said.find()) {
      return null;
    }
    Integer days = Integer.valueOf(said.group(1));
    return terms().contains(days) ? days : -1;
  }

  /** «a 60 dias» → 60; «pronto pagamento» → 0; anything that is not a term → null. */
  @TestVisible
  private static Integer daysOf(String words) {
    String plain = LOBA_Pesquisa.plain(words);
    Matcher digits = NUMBER_IN_WORDS.matcher(plain);
    Integer days = digits.find()
      ? Integer.valueOf(digits.group(1))
      : (plain.contains(wordOf(LOBA_Config.CASH_WORD, 'pronto')) ? 0 : null);
    return terms().contains(days) ? days : null;
  }

  private static LOBA_PagamentoRegras.Plano planOf(Change change) {
    return LOBA_PagamentoRegras.plan(
      change.condition,
      change.days,
      change.stored.TotalPrice,
      change.stored.Account?.LOBA_Potencial__c,
      creditOf(change.stored)
    );
  }

  private static LOBA_ContaCorrente.Estado creditOf(Quote q) {
    return LOBA_ContaCorrente.of(q.Account, LOBA_RegrasProposta.get());
  }

  private static void save(
    Map<Id, Quote> updates,
    Map<Integer, Change> saving,
    List<Response> responses
  ) {
    if (updates.isEmpty()) {
      return;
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
    Map<Id, Quote> after = read(updates.keySet());
    for (Integer i : saving.keySet()) {
      Change change = saving.get(i);
      Id quoteId = change.stored.Id;
      if (failed.containsKey(quoteId)) {
        responses[i].erro = failed.get(quoteId);
        continue;
      }
      Quote now = after.get(quoteId);
      responses[i].sucesso = true;
      responses[i].resumo =
        'Registei na proposta nº ' +
        now.QuoteNumber +
        ':\n' +
        now.LOBA_Plano_Pagamento__c +
        (change.leavesDraft && now.Status == DRAFT ? WENT_BACK : '');
    }
  }

  private static Map<Id, Quote> read(Set<Id> quoteIds) {
    if (quoteIds.isEmpty()) {
      return new Map<Id, Quote>();
    }
    return new Map<Id, Quote>(
      (List<Quote>) Database.queryWithBinds(
        'SELECT QuoteNumber, ' +
          String.join(LOBA_PagamentoQuote.FIELDS, ', ') +
          ' FROM Quote WHERE Id IN :quoteIds',
        new Map<String, Object>{ 'quoteIds' => quoteIds },
        AccessLevel.USER_MODE
      )
    );
  }

  private static Change fail(Response response, String message) {
    response.erro = message;
    return null;
  }
}
