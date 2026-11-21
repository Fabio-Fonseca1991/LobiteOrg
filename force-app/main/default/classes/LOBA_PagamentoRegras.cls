/**
 * Payment plan rules of a proposal (Passo 7): the instalments of a condition, the condition by default, when the
 * manager approves, what is refused and the rep's words for a condition. The conditions are the records of
 * LOBA_Condicao_Pagamento__mdt and the limits come from LOBA_Regra_Proposta__mdt.Padrao; no SOQL, no DML.
 * Totals come without VAT; instalments are written with IVA.
 */
public with sharing class LOBA_PagamentoRegras {
  /** The rep's words fit more than one condition: the message lists their labels. */
  public class AmbiguaException extends Exception {
  }

  private static final String MONTHLY_PREFIX = 'mensal:';
  private static final Integer DEFAULT_DAYS = 30;
  private static final Integer MONTH_DAYS = 30;
  private static final String FIRST_MOMENT = 'na adjudicação';
  private static final List<String> CREDIT_RANK = new List<String>{
    LOBA_ContaCorrente.OK,
    LOBA_ContaCorrente.ATENCAO,
    LOBA_ContaCorrente.BLOQUEADO
  };
  private static List<LOBA_Condicao_Pagamento__mdt> cached;

  /** One instalment. */
  public class Parcela {
    public Integer numero;
    /** Share of the total; null in a monthly plan. */
    public Decimal pct;
    public String momento;
    /** With IVA; null while the quote has no total. */
    public Decimal valor;
  }

  /** The payment plan of a quote. */
  public class Plano {
    /** The condition's DeveloperName and label. */
    public String condicao;
    public String rotulo;
    public Integer prazoDias;
    /** Nobody chose: the default applies. */
    public Boolean porOmissao = false;
    /** Why the client's credit moved the default, or null. */
    public String motivoOmissao;
    public Boolean mensal = false;
    public List<Parcela> parcelas = new List<Parcela>();
    /** Empty: the rep alone. */
    public List<String> motivosAprovacao = new List<String>();
    /** Refused: nothing else is filled. */
    public String erro;

    public Boolean exigeAprovacao() {
      return !motivosAprovacao.isEmpty();
    }

    /**
     * The plan in pt-PT, one line per instalment (a monthly plan in one line).
     * @return Text for the quote's field and the agent; the refusal when there is one
     */
    public String texto() {
      if (erro != null) {
        return erro;
      }
      Boolean amounts = !parcelas.isEmpty() && parcelas[0].valor != null;
      List<String> lines = new List<String>{
        'Condição: ' +
          rotulo +
          (porOmissao
            ? ' (por omissão' +
              (motivoOmissao == null ? '' : ', ' + motivoOmissao) +
              ')'
            : '') +
          ' · ' +
          (prazoDias == 0
            ? 'a pronto pagamento'
            : 'a ' + prazoDias + ' dias da data da fatura') +
          (amounts
            ? ' (valores com IVA a ' +
              LOBA_PropostaPdfController.IVA_PCT.format() +
              ' %)'
            : '')
      };
      if (mensal) {
        lines.add(monthlyLine(amounts));
      } else {
        for (Parcela part : parcelas) {
          lines.add(
            part.numero +
              '.ª ' +
              LOBA_PropostaContexto.num(part.pct) +
              ' % ' +
              part.momento +
              (part.valor == null ? '' : ': ' + euros(part.valor))
          );
        }
      }
      if (exigeAprovacao()) {
        lines.add(
          'Precisa de aprovação do gestor: ' +
            String.join(motivosAprovacao, '; ') +
            '.'
        );
      }
      return String.join(lines, '\n');
    }

    private String monthlyLine(Boolean amounts) {
      Integer count = parcelas.size();
      String rhythm =
        ', a primeira ' +
        FIRST_MOMENT +
        ' e as outras de ' +
        MONTH_DAYS +
        ' em ' +
        MONTH_DAYS +
        ' dias';
      if (!amounts) {
        return count + ' mensalidades iguais' + rhythm;
      }
      Decimal first = parcelas[0].valor;
      Decimal last = parcelas[count - 1].valor;
      return count +
        ' mensalidades de ' +
        euros(first) +
        rhythm +
        (last == first ? '' : ' (a última de ' + euros(last) + ')');
    }
  }

  /**
   * The payment plan of a quote.
   * @param condicao A condition's DeveloperName; blank = the default for this total, segment and credit
   * @param prazoDias Days from the invoice date; null = 30
   * @param total Quote total without VAT
   * @param potencial The account's Potencial (A, B or C)
   * @param credito The client's credit state, or null
   * @return The plan; erro set when the condition is refused
   */
  public static Plano plan(
    String condicao,
    Integer prazoDias,
    Decimal total,
    String potencial,
    LOBA_ContaCorrente.Estado credito
  ) {
    LOBA_RegrasProposta.Limites limits = LOBA_RegrasProposta.get();
    Plano result = new Plano();
    Decimal amount = total ?? 0;
    result.prazoDias = prazoDias ?? DEFAULT_DAYS;
    LOBA_Condicao_Pagamento__mdt rule;
    if (String.isBlank(condicao)) {
      result.porOmissao = true;
      rule = defaultFor(result, amount, potencial, credito, limits);
      if (rule == null) {
        result.erro = 'Não há condição de pagamento por omissão.';
        return result;
      }
    } else {
      rule = byName(condicao.trim());
      if (rule == null) {
        result.erro = 'Não conheço a condição "' + condicao.trim() + '".';
        return result;
      }
      result.erro = refusal(rule, amount, potencial);
      if (result.erro != null) {
        return result;
      }
    }
    result.condicao = rule.DeveloperName;
    result.rotulo = rule.MasterLabel;
    fill(result, rule, amount);
    addReasons(result, rule, amount, credito, limits);
    return result;
  }

  /**
   * The condition a rep means.
   * @param palavras His words («em 3 prestações», «a pronto»), a label or a DeveloperName
   * @return The condition's DeveloperName; null when none fits
   * @throws AmbiguaException when more than one fits (the message lists their labels)
   */
  public static String ler(String palavras) {
    String text = ' ' + normal(palavras) + ' ';
    List<LOBA_Condicao_Pagamento__mdt> hits = new List<LOBA_Condicao_Pagamento__mdt>();
    for (LOBA_Condicao_Pagamento__mdt rule : conditions()) {
      List<String> phrases = new List<String>{
        rule.DeveloperName,
        rule.MasterLabel
      };
      phrases.addAll((rule.LOBA_Palavras__c ?? '').split(';'));
      for (String phrase : phrases) {
        String wanted = normal(phrase);
        if (wanted != '' && text.contains(' ' + wanted + ' ')) {
          hits.add(rule);
          break;
        }
      }
    }
    if (hits.size() > 1) {
      throw new AmbiguaException(String.join(labels(hits), ' ou '));
    }
    return hits.isEmpty() ? null : hits[0].DeveloperName;
  }

  /**
   * The conditions a quote may have.
   * @param total Quote total without VAT
   * @param potencial The account's Potencial
   * @param credito The client's credit state, or null (not used to refuse: it only brings the manager in)
   * @return Labels, in the order of the conditions
   */
  public static List<String> possiveis(
    Decimal total,
    String potencial,
    LOBA_ContaCorrente.Estado credito
  ) {
    List<LOBA_Condicao_Pagamento__mdt> allowed = new List<LOBA_Condicao_Pagamento__mdt>();
    for (LOBA_Condicao_Pagamento__mdt rule : conditions()) {
      if (refusal(rule, total ?? 0, potencial) == null) {
        allowed.add(rule);
      }
    }
    return labels(allowed);
  }

  // ─── Rules ───────────────────────────────────────────────────────────

  /** The standard for the total, moved to the first condition the client's credit allows the rep alone. */
  private static LOBA_Condicao_Pagamento__mdt defaultFor(
    Plano result,
    Decimal amount,
    String potencial,
    LOBA_ContaCorrente.Estado credito,
    LOBA_RegrasProposta.Limites limits
  ) {
    LOBA_Condicao_Pagamento__mdt standard = byName(
      amount < limits.pagamentoLimitePequeno
        ? limits.pagamentoPequeno
        : limits.pagamentoPadrao
    );
    String need = needed(amount, credito);
    if (standard != null && allows(standard, need)) {
      return standard;
    }
    for (LOBA_Condicao_Pagamento__mdt rule : conditions()) {
      if (
        allows(rule, need) &&
        rule.LOBA_Exige_Aprovacao__c != true &&
        refusal(rule, amount, potencial) == null
      ) {
        result.motivoOmissao = whyMoved(amount, credito);
        return rule;
      }
    }
    return standard;
  }

  private static String refusal(
    LOBA_Condicao_Pagamento__mdt rule,
    Decimal amount,
    String potencial
  ) {
    if (String.isNotBlank(rule.LOBA_Segmentos__c)) {
      List<String> segments = rule.LOBA_Segmentos__c.split(';');
      if (!segments.contains(potencial)) {
        return rule.MasterLabel +
          ' só para clientes de Potencial ' +
          String.join(segments, ' ou ') +
          '.';
      }
    }
    if (
      rule.LOBA_Total_Minimo__c != null &&
      amount < rule.LOBA_Total_Minimo__c
    ) {
      return rule.MasterLabel +
        ' só a partir de ' +
        money(rule.LOBA_Total_Minimo__c) +
        '.';
    }
    return null;
  }

  private static void fill(
    Plano result,
    LOBA_Condicao_Pagamento__mdt rule,
    Decimal amount
  ) {
    String spec = (rule.LOBA_Parcelas__c ?? '').trim();
    Decimal withVat = amount > 0
      ? (amount * (1 + LOBA_PropostaPdfController.IVA_PCT / 100))
          .setScale(2, System.RoundingMode.HALF_UP)
      : null;
    Decimal used = 0;
    if (spec.toLowerCase().startsWith(MONTHLY_PREFIX)) {
      result.mensal = true;
      Integer count = Integer.valueOf(spec.substringAfter(':').trim());
      Decimal each = withVat == null
        ? null
        : (withVat / count).setScale(2, System.RoundingMode.HALF_UP);
      for (Integer i = 1; i <= count; i++) {
        Parcela part = new Parcela();
        part.numero = i;
        part.momento = i == 1
          ? FIRST_MOMENT
          : ((i - 1) * MONTH_DAYS) + ' dias depois';
        part.valor = withVat == null ? null : (i < count ? each : withVat - used);
        used += part.valor ?? 0;
        result.parcelas.add(part);
      }
      return;
    }
    List<String> parts = spec.split(';');
    for (Integer i = 0; i < parts.size(); i++) {
      Parcela part = new Parcela();
      part.numero = i + 1;
      part.pct = Decimal.valueOf(parts[i].substringBefore(':').trim());
      part.momento = parts[i].substringAfter(':').trim();
      if (withVat != null) {
        // The last instalment takes the rounding difference: the plan always adds up to the total with IVA.
        part.valor = i < parts.size() - 1
          ? (withVat * part.pct / 100).setScale(2, System.RoundingMode.HALF_UP)
          : withVat - used;
        used += part.valor;
      }
      result.parcelas.add(part);
    }
  }

  private static void addReasons(
    Plano result,
    LOBA_Condicao_Pagamento__mdt rule,
    Decimal amount,
    LOBA_ContaCorrente.Estado credito,
    LOBA_RegrasProposta.Limites limits
  ) {
    if (rule.LOBA_Exige_Aprovacao__c == true) {
      result.motivosAprovacao.add(rule.MasterLabel + ' exige aprovação');
    }
    if (result.prazoDias >= limits.prazoDiasAprovacao) {
      result.motivosAprovacao.add('pagamento a ' + result.prazoDias + ' dias');
    }
    String need = needed(amount, credito);
    if (allows(rule, need)) {
      return;
    }
    List<LOBA_Condicao_Pagamento__mdt> alone = new List<LOBA_Condicao_Pagamento__mdt>();
    for (LOBA_Condicao_Pagamento__mdt other : conditions()) {
      if (allows(other, need)) {
        alone.add(other);
      }
    }
    String only = ': sozinho, só ' + String.join(labels(alone), ' ou ');
    String overdue = credito.vencidoTexto();
    String inBrackets = overdue == '' ? '' : ' (' + overdue + ')';
    if (credito.nivel == LOBA_ContaCorrente.BLOQUEADO) {
      result.motivosAprovacao.add(
        'cliente com crédito Bloqueado' + inBrackets + only
      );
    } else if (over(amount, credito)) {
      result.motivosAprovacao.add(
        'proposta de ' +
          money(amount) +
          ' acima do crédito disponível de ' +
          money(credito.disponivel) +
          only
      );
    } else {
      result.motivosAprovacao.add('cliente em Atenção' + inBrackets + only);
    }
  }

  private static String whyMoved(
    Decimal amount,
    LOBA_ContaCorrente.Estado credito
  ) {
    String overdue = credito.vencidoTexto();
    String detail = overdue == '' ? '' : ': ' + overdue;
    if (credito.nivel == LOBA_ContaCorrente.BLOQUEADO) {
      return 'porque o cliente tem o crédito Bloqueado' + detail;
    }
    if (over(amount, credito)) {
      return 'porque a proposta de ' +
        money(amount) +
        ' passa o crédito disponível de ' +
        money(credito.disponivel);
    }
    return 'porque o cliente está em Atenção' + detail;
  }

  /** The credit state a condition must allow for the rep to use it alone on this quote. */
  private static String needed(
    Decimal amount,
    LOBA_ContaCorrente.Estado credito
  ) {
    if (credito?.nivel == null) {
      return LOBA_ContaCorrente.OK;
    }
    return over(amount, credito) ? LOBA_ContaCorrente.BLOQUEADO : credito.nivel;
  }

  private static Boolean over(
    Decimal amount,
    LOBA_ContaCorrente.Estado credito
  ) {
    return credito?.nivel != null &&
      credito.disponivel != null &&
      amount > credito.disponivel;
  }

  private static Boolean allows(
    LOBA_Condicao_Pagamento__mdt rule,
    String need
  ) {
    return Math.max(CREDIT_RANK.indexOf(rule.LOBA_Estado_Credito_Max__c), 0) >=
      CREDIT_RANK.indexOf(need);
  }

  // ─── Conditions and text ─────────────────────────────────────────────

  /** The conditions by LOBA_Ordem__c, read once per transaction. */
  private static List<LOBA_Condicao_Pagamento__mdt> conditions() {
    if (cached == null) {
      cached = new List<LOBA_Condicao_Pagamento__mdt>();
      for (
        LOBA_Condicao_Pagamento__mdt rule : LOBA_Condicao_Pagamento__mdt.getAll()
          .values()
      ) {
        Integer at = 0;
        while (
          at < cached.size() &&
          (cached[at].LOBA_Ordem__c ?? 0) <= (rule.LOBA_Ordem__c ?? 0)
        ) {
          at++;
        }
        if (at == cached.size()) {
          cached.add(rule);
        } else {
          cached.add(at, rule);
        }
      }
    }
    return cached;
  }

  private static LOBA_Condicao_Pagamento__mdt byName(String name) {
    for (LOBA_Condicao_Pagamento__mdt rule : conditions()) {
      if (rule.DeveloperName == name) {
        return rule;
      }
    }
    return null;
  }

  private static List<String> labels(List<LOBA_Condicao_Pagamento__mdt> rules) {
    List<String> names = new List<String>();
    for (LOBA_Condicao_Pagamento__mdt rule : rules) {
      names.add(rule.MasterLabel);
    }
    return names;
  }

  /** Lower case, no accents, only letters, digits, «/» and «_», one space between words («100%» is «100»). */
  private static String normal(String text) {
    return LOBA_Pesquisa.plain(text)
      .replaceAll('[^a-z0-9/_]+', ' ')
      .normalizeSpace();
  }

  private static String money(Decimal value) {
    return LOBA_OpportunityContextFormatter.formatMoney(value);
  }

  private static String euros(Decimal value) {
    return LOBA_PropostaPdfController.euros(value);
  }
}
