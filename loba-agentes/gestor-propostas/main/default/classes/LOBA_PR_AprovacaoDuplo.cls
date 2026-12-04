/**
 * A double of the approval engine for the tests of LOBA_PR_Aprovacao and LOBA_PR_DecidirAprovacao, so every success and
 * refusal path runs in an org that has no approval process (the org a package version is built in). A test sets the
 * answers and the pending work items, installs it with {@link #install} and reads what was called.
 */
@IsTest
public class LOBA_PR_AprovacaoDuplo implements LOBA_PR_AprovacaoPlataforma.Duplo {
  /** What a submit answers; a success in status Pending unless the test changes it. */
  public LOBA_PR_AprovacaoPlataforma.Resultado respostaAoEnvio = ok('Pending');
  /** What an approve, reject or take-back answers; a success unless the test changes it. */
  public LOBA_PR_AprovacaoPlataforma.Resultado respostaAAcao = ok('Approved');
  /** The work items pending now. */
  public List<LOBA_PR_AprovacaoPlataforma.Item> itens = new List<LOBA_PR_AprovacaoPlataforma.Item>();
  /** What is pending after a successful submit. */
  public List<LOBA_PR_AprovacaoPlataforma.Item> itensDepoisDoEnvio = new List<LOBA_PR_AprovacaoPlataforma.Item>();
  /** What is pending after a successful action; empty by default (the decision settled it). */
  public List<LOBA_PR_AprovacaoPlataforma.Item> itensDepoisDaAcao = new List<LOBA_PR_AprovacaoPlataforma.Item>();
  /** When set, a successful submit puts the proposal in this status, as an org's own automation would. */
  public String estadoDepoisDoEnvio;
  /** When set, a successful action puts the proposal in this status, as an org's own automation would. */
  public String estadoDepoisDaAcao;
  /** How many submits reached the platform. */
  public Integer envios = 0;
  /** How many actions reached the platform. */
  public Integer acoes = 0;
  public Id registoEnviado;
  public String comentarioEnviado;
  public Id itemAfetado;
  public String acaoPedida;
  public String comentarioDaAcao;

  /**
   * Puts this double in the place of the platform.
   * @return This double
   */
  public LOBA_PR_AprovacaoDuplo install() {
    LOBA_PR_AprovacaoPlataforma.duplo = this;
    return this;
  }

  /**
   * A success.
   * @param estado The approval's status afterwards
   * @return The result
   */
  public static LOBA_PR_AprovacaoPlataforma.Resultado ok(String estado) {
    LOBA_PR_AprovacaoPlataforma.Resultado result = new LOBA_PR_AprovacaoPlataforma.Resultado();
    result.sucesso = true;
    result.estado = estado;
    return result;
  }

  /**
   * A refusal as the platform words it.
   * @param codigo The status code
   * @param mensagem The text
   * @return The result
   */
  public static LOBA_PR_AprovacaoPlataforma.Resultado recusa(
    String codigo,
    String mensagem
  ) {
    LOBA_PR_AprovacaoPlataforma.Resultado result = new LOBA_PR_AprovacaoPlataforma.Resultado();
    result.codigo = codigo;
    result.mensagem = mensagem;
    return result;
  }

  /**
   * A pending work item.
   * @param alvo The proposal in approval
   * @param atorNome Who is asked to decide
   * @param paraMim True when the running user is that actor
   * @param enviadoPor Who sent it
   * @param passo The step's name; may be null
   * @return The item, created now
   */
  public static LOBA_PR_AprovacaoPlataforma.Item item(
    Id alvo,
    String atorNome,
    Boolean paraMim,
    String enviadoPor,
    String passo
  ) {
    LOBA_PR_AprovacaoPlataforma.Item item = new LOBA_PR_AprovacaoPlataforma.Item();
    item.id =
      '04i' +
      String.valueOf(Math.abs(Crypto.getRandomInteger())).leftPad(12, '0') +
      'AAA';
    item.alvoId = alvo;
    item.atorId = paraMim ? UserInfo.getUserId() : null;
    item.atorNome = atorNome;
    item.enviadoPorNome = enviadoPor;
    item.criado = Datetime.now();
    item.passo = passo;
    item.paraMim = paraMim;
    return item;
  }

  public LOBA_PR_AprovacaoPlataforma.Resultado submeter(
    Id registo,
    String comentario,
    List<Id> aprovadores
  ) {
    envios++;
    registoEnviado = registo;
    comentarioEnviado = comentario;
    if (respostaAoEnvio.sucesso) {
      itens = itensDepoisDoEnvio;
      if (estadoDepoisDoEnvio != null) {
        update new Quote(Id = registo, Status = estadoDepoisDoEnvio);
      }
    }
    return respostaAoEnvio;
  }

  public LOBA_PR_AprovacaoPlataforma.Resultado agir(
    Id item,
    String acao,
    String comentario
  ) {
    acoes++;
    itemAfetado = item;
    acaoPedida = acao;
    comentarioDaAcao = comentario;
    if (respostaAAcao.sucesso) {
      Id quoteId;
      for (LOBA_PR_AprovacaoPlataforma.Item pending : itens) {
        if (pending.id == item) {
          quoteId = pending.alvoId;
        }
      }
      itens = itensDepoisDaAcao;
      if (estadoDepoisDaAcao != null && quoteId != null) {
        update new Quote(Id = quoteId, Status = estadoDepoisDaAcao);
      }
    }
    return respostaAAcao;
  }

  public List<LOBA_PR_AprovacaoPlataforma.Item> itensDe(Set<Id> registos) {
    List<LOBA_PR_AprovacaoPlataforma.Item> found = new List<LOBA_PR_AprovacaoPlataforma.Item>();
    for (LOBA_PR_AprovacaoPlataforma.Item item : itens) {
      if (registos.contains(item.alvoId)) {
        found.add(item);
      }
    }
    return found;
  }

  public List<LOBA_PR_AprovacaoPlataforma.Item> itensDoUtilizador() {
    List<LOBA_PR_AprovacaoPlataforma.Item> mine = new List<LOBA_PR_AprovacaoPlataforma.Item>();
    for (LOBA_PR_AprovacaoPlataforma.Item item : itens) {
      if (item.paraMim) {
        mine.add(item);
      }
    }
    return mine;
  }
}
