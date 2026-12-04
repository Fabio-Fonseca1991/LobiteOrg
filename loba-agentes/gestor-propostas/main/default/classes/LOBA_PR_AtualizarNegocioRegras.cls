/**
 * The rules of LOBA_PR_AtualizarNegocio that are not the action itself: which stage the user's words mean, which of the
 * words are deal fields (and, for a lost deal, loss fields), what the org says about the deal and whether a stage is the
 * one that closes it. Split from the action to keep each class under 500 lines. Read only, in user mode; no client's stage
 * or field is named here: the stages come from the org's picklist, the closing stages and the writable fields from
 * LOBA_AC_Config (STAGE_WON, STAGE_LOST, DEAL_WRITE_FIELDS, LOSS_FIELDS, EXTRA_FIELDS_OPPORTUNITY).
 */
public with sharing class LOBA_PR_AtualizarNegocioRegras {
  private static final Integer MIN_PARTIAL = 3;

  /** An active stage of the deal's picklist. */
  public class Etapa {
    /** The API value, as the deal stores it. */
    public String valor;
    /** The label the user reads. */
    public String rotulo;
  }

  /** The stage the words meant, or why none. */
  public class Escolha {
    /** The stage; null when the words did not settle on one. */
    public Etapa etapa;
    /** Why there is no stage (none fits, or several do), in pt-PT; null when there is one. */
    public String erro;
  }

  private LOBA_PR_AtualizarNegocioRegras() {
    // Static methods only.
  }

  /**
   * The active stages of the deal, in the picklist's order.
   * @return One entry per active stage
   */
  public static List<Etapa> etapas() {
    List<Etapa> stages = new List<Etapa>();
    for (
      Schema.PicklistEntry entry : Opportunity.StageName.getDescribe()
        .getPicklistValues()
    ) {
      if (entry.isActive()) {
        Etapa stage = new Etapa();
        stage.valor = entry.getValue();
        stage.rotulo = entry.getLabel();
        stages.add(stage);
      }
    }
    return stages;
  }

  /**
   * The stage the user's words mean: a label or a value, without case or accents, whole; failing that, a unique stage
   * that contains the words (three letters at least). Several fit: they are listed for the user to choose. None fits: the
   * stages that exist are listed.
   * @param palavras What the user named
   * @return The stage, or the sentence that says why not
   */
  public static Escolha escolher(String palavras) {
    Escolha choice = new Escolha();
    String wanted = key(palavras);
    List<Etapa> all = etapas();
    List<Etapa> hits = new List<Etapa>();
    for (Etapa stage : all) {
      if (key(stage.rotulo) == wanted || key(stage.valor) == wanted) {
        hits.add(stage);
      }
    }
    if (hits.isEmpty() && wanted.length() >= MIN_PARTIAL) {
      for (Etapa stage : all) {
        if (
          key(stage.rotulo).contains(wanted) ||
          key(stage.valor).contains(wanted)
        ) {
          hits.add(stage);
        }
      }
    }
    if (hits.size() == 1) {
      choice.etapa = hits[0];
    } else if (hits.isEmpty()) {
      choice.erro = String.format(
        System.Label.LOBA_PR_AtualizarNegocio_EtapaNaoExiste,
        new List<String>{ palavras.trim(), rotulos(all) }
      );
    } else {
      choice.erro = String.format(
        System.Label.LOBA_PR_AtualizarNegocio_EtapaVarias,
        new List<String>{ palavras.trim(), rotulos(hits) }
      );
    }
    return choice;
  }

  /**
   * Whether a stage is the org's won stage (LOBA_AC_Config.STAGE_WON), by value or label.
   * @param stage A stage
   * @return True when it is the won one
   */
  public static Boolean ehGanha(Etapa stage) {
    return isRole(stage, LOBA_AC_Config.STAGE_WON);
  }

  /**
   * Whether a stage is the org's lost stage (LOBA_AC_Config.STAGE_LOST), by value or label.
   * @param stage A stage
   * @return True when it is the lost one
   */
  public static Boolean ehPerdida(Etapa stage) {
    return isRole(stage, LOBA_AC_Config.STAGE_LOST);
  }

  /**
   * The deal fields in the user's words. Each part («Rótulo: valor») is read against the fields the org lets the agent
   * write (DEAL_WRITE_FIELDS); for a lost deal a part that is not one of them is read against the loss fields
   * (LOSS_FIELDS). Only updateable fields are accepted.
   * @param texto «Rótulo: valor; Rótulo: valor»
   * @param perdida True when the stage asked for is the lost one
   * @return The typed values, their preview lines and the errors
   */
  public static LOBA_PR_CamposEscrita.Result lerCampos(
    String texto,
    Boolean perdida
  ) {
    LOBA_PR_CamposEscrita.Result merged = new LOBA_PR_CamposEscrita.Result();
    if (String.isBlank(texto)) {
      return merged;
    }
    for (String part : texto.replace('\n', ';').split(';')) {
      if (String.isBlank(part)) {
        continue;
      }
      LOBA_PR_CamposEscrita.Result read = LOBA_PR_CamposEscrita.parse(
        'Opportunity',
        LOBA_AC_Config.DEAL_WRITE_FIELDS,
        part,
        false
      );
      if (!read.ok() && perdida == true) {
        LOBA_PR_CamposEscrita.Result loss = LOBA_PR_CamposEscrita.parse(
          'Opportunity',
          LOBA_AC_Config.LOSS_FIELDS,
          part,
          false
        );
        read = loss.ok() ? loss : read;
      }
      combine(merged, read);
    }
    return merged;
  }

  /**
   * The labels of the loss fields the org lists that the user did not give.
   * @param dados What lerCampos read
   * @return Labels, in the configured order; empty when the org lists none or all came
   */
  public static List<String> perdaEmFalta(LOBA_PR_CamposEscrita.Result dados) {
    List<String> missing = new List<String>();
    Map<String, Schema.SObjectField> fields = Schema.SObjectType.Opportunity.fields.getMap();
    for (
      String configured : LOBA_AC_Config.getLongList(LOBA_AC_Config.LOSS_FIELDS)
    ) {
      Schema.SObjectField token = fields.get(configured);
      if (token == null || !token.getDescribe().isUpdateable()) {
        continue;
      }
      Schema.DescribeFieldResult field = token.getDescribe();
      if (!dados.values.containsKey(field.getName())) {
        missing.add(field.getLabel());
      }
    }
    return missing;
  }

  /**
   * The deal read again with what a card needs and the org's own statements about it (LOBA_AC_Config
   * EXTRA_FIELDS_OPPORTUNITY), in user mode.
   * @param dealId The deal
   * @return The deal with Id, StageName, CloseDate, its value and the extras; null when it cannot be read
   */
  public static Opportunity lerComExtras(Id dealId) {
    List<String> fields = LOBA_AC_CamposExtra.withExtras(
      LOBA_AC_CampoValor.selectFields(
        new List<String>{ 'Id', 'Name', 'StageName', 'CloseDate' }
      ),
      extras()
    );
    try {
      List<Opportunity> rows = (List<Opportunity>) Database.queryWithBinds(
        'SELECT ' +
          String.join(fields, ', ') +
          ' FROM Opportunity WHERE Id = :dealId LIMIT 1',
        new Map<String, Object>{ 'dealId' => dealId },
        AccessLevel.USER_MODE
      );
      return rows.isEmpty() ? null : rows[0];
    } catch (QueryException e) {
      return null;
    }
  }

  /**
   * The org's own statements about the deal, «Rótulo: valor», for a preview.
   * @param deal A deal read by lerComExtras
   * @return One line per extra field that has a value
   */
  public static List<String> linhasDaOrganizacao(Opportunity deal) {
    return LOBA_AC_CamposExtra.lines(deal, extras());
  }

  private static List<LOBA_AC_CamposExtra.Extra> extras() {
    return LOBA_AC_CamposExtra.resolve(
      'Opportunity',
      LOBA_AC_Config.EXTRA_FIELDS_OPPORTUNITY
    );
  }

  // ─── Internals ───────────────────────────────────────────────────────

  private static Boolean isRole(Etapa stage, String configKey) {
    String role = key(LOBA_AC_Config.get(configKey));
    return stage != null &&
      role != '' &&
      (role == key(stage.valor) ||
      role == key(stage.rotulo));
  }

  private static String rotulos(List<Etapa> stages) {
    List<String> labels = new List<String>();
    for (Etapa stage : stages) {
      labels.add(stage.rotulo);
    }
    return String.join(labels, ', ');
  }

  private static void combine(
    LOBA_PR_CamposEscrita.Result target,
    LOBA_PR_CamposEscrita.Result source
  ) {
    for (Integer i = 0; i < source.order.size(); i++) {
      String name = source.order[i];
      if (target.values.containsKey(name)) {
        target.lines.set(target.order.indexOf(name), source.lines[i]);
      } else {
        target.order.add(name);
        target.lines.add(source.lines[i]);
      }
      target.values.put(name, source.values.get(name));
    }
    target.errors.addAll(source.errors);
  }

  /** Letters and digits in lower case without accents, one space between words. */
  private static String key(String text) {
    return LOBA_AC_Pesquisa.plain(text).replaceAll('[^a-z0-9]+', ' ').trim();
  }
}
