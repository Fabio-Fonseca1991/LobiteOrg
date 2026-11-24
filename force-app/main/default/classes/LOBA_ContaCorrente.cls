/**
 * The client's conta corrente (Passo 7): the balance the «ERP» copies to the account and the credit state the
 * payment rules read. The legal entity owes the money: the Conta-mãe when the account has one, otherwise the
 * account itself. No SOQL: callers read FIELDS. The formula Account.LOBA_Estado_Credito__c shows the same state to
 * people; the thresholds of both come from LOBA_Regra_Proposta__mdt.Padrao. With the capability Conta_Corrente off
 * (LOBA_Capacidades) `of` returns a state without data and `linhas` returns no line.
 */
public with sharing class LOBA_ContaCorrente {
  public static final String OK = 'OK';
  public static final String ATENCAO = 'Atencao';
  public static final String BLOQUEADO = 'Bloqueado';
  private static final List<String> RANK = new List<String>{
    OK,
    ATENCAO,
    BLOQUEADO
  };
  private static final Map<String, String> LABELS = new Map<String, String>{
    OK => 'OK',
    ATENCAO => 'Atenção',
    BLOQUEADO => 'Bloqueado'
  };
  private static final List<String> OWN = new List<String>{
    'Name',
    'LOBA_Limite_Credito__c',
    'LOBA_Saldo_Aberto__c',
    'LOBA_Valor_Vencido__c',
    'LOBA_Dias_Atraso_Max__c',
    'LOBA_Saldo_Atualizado_Em__c'
  };

  /** Account fields a selector must read: the account's own and the same through Parent. */
  public static List<String> FIELDS {
    get {
      if (FIELDS == null) {
        FIELDS = new List<String>{ 'ParentId' };
        FIELDS.addAll(OWN);
        for (String name : OWN) {
          FIELDS.add('Parent.' + name);
        }
      }
      return FIELDS;
    }
    private set;
  }

  /** The credit state of the entity that pays. */
  public class Estado {
    /** OK, Atencao or Bloqueado; null when the balance was never copied. */
    public String nivel;
    /** The legal entity's name. */
    public String entidade;
    public Decimal limite;
    public Decimal saldo = 0;
    public Decimal vencido = 0;
    /** Limit minus the open balance; null without a limit. */
    public Decimal disponivel;
    public Integer diasAtraso = 0;

    /**
     * Whether the rep may use, alone, a condition allowed up to this credit state.
     * @param estadoCreditoMax OK, Atencao or Bloqueado (LOBA_Condicao_Pagamento__mdt)
     * @return True when the client's state is no worse; no data counts as OK
     */
    public Boolean permite(String estadoCreditoMax) {
      return Math.max(RANK.indexOf(nivel), 0) <=
        Math.max(RANK.indexOf(estadoCreditoMax), 0);
    }

    /**
     * The overdue amount in words.
     * @return E.g. «3 200 € vencidos há 75 dias»; empty when nothing is overdue
     */
    public String vencidoTexto() {
      return vencido > 0
        ? money(vencido) + ' vencidos há ' + diasAtraso + ' dias'
        : '';
    }

    /**
     * The state as people read it.
     * @return OK, Atenção or Bloqueado; empty without data
     */
    public String rotulo() {
      return LABELS.get(nivel) ?? '';
    }
  }

  /**
   * The credit state of an account.
   * @param account Account read with FIELDS (may be null)
   * @param limits The thresholds
   * @return The state; nivel null when there is no balance data
   */
  public static Estado of(Account account, LOBA_RegrasProposta.Limites limits) {
    Estado state = new Estado();
    if (!LOBA_Capacidades.isOn(LOBA_Capacidades.CURRENT_ACCOUNT)) {
      // This organisation has no conta corrente: no state, which the payment rules read as OK.
      return state;
    }
    Account entity = account?.ParentId != null &&
      account.Parent != null
      ? account.Parent
      : account;
    state.entidade = entity?.Name;
    if (entity?.LOBA_Saldo_Atualizado_Em__c == null) {
      return state;
    }
    state.limite = entity.LOBA_Limite_Credito__c;
    state.saldo = entity.LOBA_Saldo_Aberto__c ?? 0;
    state.vencido = entity.LOBA_Valor_Vencido__c ?? 0;
    state.diasAtraso = (entity.LOBA_Dias_Atraso_Max__c ?? 0).intValue();
    state.disponivel = state.limite == null ? null : state.limite - state.saldo;
    if (
      state.diasAtraso > limits.creditoDiasBloqueio ||
      (state.limite != null &&
      state.saldo > state.limite)
    ) {
      state.nivel = BLOQUEADO;
    } else if (
      state.vencido > 0 ||
      state.diasAtraso > limits.creditoDiasAtencao
    ) {
      state.nivel = ATENCAO;
    } else {
      state.nivel = OK;
    }
    return state;
  }

  /**
   * The line the agents read. Never shown to the client.
   * @param state Credit state
   * @return «CONTA CORRENTE A Brasileira: 3 200 € vencidos há 75 dias (Atenção) · saldo 3 200 € · crédito disponível 16 800 € de 20 000 €»
   */
  public static String linha(Estado state) {
    if (state?.nivel == null) {
      return 'CONTA CORRENTE sem dados de conta corrente';
    }
    List<String> parts = new List<String>{
      (state.vencido > 0 ? state.vencidoTexto() : 'sem valores vencidos') +
      ' (' +
      state.rotulo() +
      ')',
      'saldo ' + money(state.saldo)
    };
    if (state.disponivel != null && state.disponivel < 0) {
      parts.add(
        'limite de ' +
          money(state.limite) +
          ' ultrapassado em ' +
          money(-state.disponivel)
      );
    } else if (state.disponivel != null) {
      parts.add(
        'crédito disponível ' +
          money(state.disponivel) +
          ' de ' +
          money(state.limite)
      );
    }
    return 'CONTA CORRENTE ' +
      state.entidade +
      ': ' +
      String.join(parts, ' · ');
  }

  /**
   * The line as a list, for callers that add it to a text: empty when the organisation has no conta corrente, so no
   * line says «sem dados» about something it never uses.
   * @param account Account read with FIELDS (may be null)
   * @param limits The thresholds
   * @return One line, or none
   */
  public static List<String> linhas(
    Account account,
    LOBA_RegrasProposta.Limites limits
  ) {
    return LOBA_Capacidades.isOn(LOBA_Capacidades.CURRENT_ACCOUNT)
      ? new List<String>{ linha(of(account, limits)) }
      : new List<String>();
  }

  private static String money(Decimal value) {
    return LOBA_OpportunityContextFormatter.formatMoney(value);
  }
}
