/**
 * The token («pedido») a preview returns and a save takes back: what the user was shown is what is saved, once, by
 * the same person, on a record that has not changed since.
 *
 * A token carries the action kind (CRIAR, ALTERAR, ESTADO, NEGOCIO, VIATURA, DECISAO, APAGAR, ANULAR_PLANO), the Id of the record whose
 * state was seen (the proposal, or the deal for a creation) and the stamp seen on it (SystemModstamp), the Id of the
 * user who previewed, a small payload of what will be written (it must survive JSON: text, numbers, booleans, lists
 * and maps of them) and an optional second «seen» value (a decision token names its approval work item in the payload
 * and a vehicle swap the line and its current vehicle).
 *
 * It travels through an agent variable, so it is one compact string, not readable at a glance: the JSON, encoded in
 * URL-safe base64, a dot and a short digest. The digest only catches a token that was cut, invented or edited by the
 * model on its way. The token is NOT a security boundary: anyone could build a valid one. What keeps a save safe is
 * that every save re-checks access and the record's state in user mode, and this class only answers whether a
 * preview is for this action, this user and the state that was seen.
 */
public with sharing class LOBA_PR_Pedido {
  public static final String CRIAR = 'criar';
  public static final String ALTERAR = 'alterar';
  public static final String ESTADO = 'estado';
  public static final String NEGOCIO = 'negocio';
  public static final String VIATURA = 'viatura';
  public static final String DECISAO = 'decisao';
  public static final String APAGAR = 'apagar';
  public static final String ANULAR_PLANO = 'anularplano';

  public static final String ERROR_NONE = 'Não há nenhuma pré-visualização para guardar. Pede primeiro a pré-visualização.';
  public static final String ERROR_BROKEN = 'Essa pré-visualização está incompleta ou foi alterada. Pede-a de novo.';
  public static final String ERROR_OTHER_KIND = 'Essa pré-visualização era para outra coisa. Pede a pré-visualização desta ação.';
  public static final String ERROR_OTHER_USER = 'Essa pré-visualização foi pedida por outra pessoa. Pede a tua.';
  public static final String ERROR_CHANGED = 'O registo mudou desde a pré-visualização, ou já não está ao teu alcance. Lê-o outra vez e pede nova pré-visualização.';

  private static final Set<String> KINDS = new Set<String>{
    CRIAR,
    ALTERAR,
    ESTADO,
    NEGOCIO,
    VIATURA,
    DECISAO,
    APAGAR,
    ANULAR_PLANO
  };
  private static final String SEPARATOR = '.';
  private static final String SALT = 'LOBA_PR_Pedido';
  private static final Integer DIGEST_LENGTH = 16;

  /** What a token carries once read back, or why it was refused. */
  public class Partes {
    /** The action kind: one of the constants of the class. */
    public String acao;
    /** The record whose state was seen; null when none. */
    public Id registo;
    /** The stamp (SystemModstamp) seen on that record; null when none was recorded. */
    public Datetime visto;
    /** The user who previewed. */
    public Id utilizador;
    /** What will be written, as JSON gave it back; never null. */
    public Map<String, Object> carga = new Map<String, Object>();
    /** The optional second value seen (a line, a current vehicle); null when none. */
    public String visto2;
    /** Why the token was refused, in pt-PT; null when it is sound. */
    public String erro;

    /**
     * @return True when the token was read without a refusal
     */
    public Boolean ok() {
      return erro == null;
    }
  }

  /**
   * Builds the token of a preview.
   * @param acao One of the action constants
   * @param registo The record whose state the user was shown; may be null
   * @param visto The stamp seen on it; may be null
   * @param utilizador The user who previews; null means the running user
   * @param carga What will be written, JSON-safe; may be null
   * @param visto2 An optional second seen value; may be null
   * @return The opaque token
   */
  public static String build(
    String acao,
    Id registo,
    Datetime visto,
    Id utilizador,
    Map<String, Object> carga,
    String visto2
  ) {
    if (acao == null || !KINDS.contains(acao)) {
      throw new IllegalArgumentException(
        'Tipo de pedido desconhecido: ' + acao
      );
    }
    Map<String, Object> body = new Map<String, Object>{
      'a' => acao,
      'r' => registo == null ? null : String.valueOf(registo),
      's' => visto == null ? null : (Object) visto.getTime(),
      'u' => String.valueOf(
        utilizador == null ? UserInfo.getUserId() : utilizador
      ),
      'c' => carga == null ? new Map<String, Object>() : carga,
      'v' => visto2
    };
    String text = JSON.serialize(body);
    return encode(text) + SEPARATOR + digest(text);
  }

  /**
   * Builds the token of a preview made by the running user, with no second seen value.
   * @param acao One of the action constants
   * @param registo The record whose state the user was shown; may be null
   * @param visto The stamp seen on it; may be null
   * @param carga What will be written, JSON-safe; may be null
   * @return The opaque token
   */
  public static String build(
    String acao,
    Id registo,
    Datetime visto,
    Map<String, Object> carga
  ) {
    return build(acao, registo, visto, null, carga, null);
  }

  /**
   * Reads a token back. A missing, empty, cut, invented or edited token comes back with {@code erro} filled and the
   * other parts empty.
   * @param token What the save received
   * @return The parts, or the refusal
   */
  public static Partes parse(String token) {
    Partes parts = new Partes();
    String bare = unwrap(token);
    if (String.isBlank(bare)) {
      parts.erro = ERROR_NONE;
      return parts;
    }
    List<String> pieces = bare.split('\\' + SEPARATOR);
    if (pieces.size() != 2) {
      parts.erro = ERROR_BROKEN;
      return parts;
    }
    try {
      String text = decode(pieces[0]);
      // equals, not ==: Apex compares strings with == ignoring case, and a digest in capitals was edited.
      if (!digest(text).equals(pieces[1])) {
        parts.erro = ERROR_BROKEN;
        return parts;
      }
      Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(
        text
      );
      parts.acao = (String) body.get('a');
      parts.registo = body.get('r') == null
        ? null
        : Id.valueOf((String) body.get('r'));
      parts.visto = body.get('s') == null
        ? null
        : Datetime.newInstance(((Decimal) body.get('s')).longValue());
      parts.utilizador = Id.valueOf((String) body.get('u'));
      Object payload = body.get('c');
      if (payload instanceof Map<String, Object>) {
        parts.carga = (Map<String, Object>) payload;
      }
      parts.visto2 = (String) body.get('v');
      if (parts.acao == null || !KINDS.contains(parts.acao)) {
        throw new IllegalArgumentException('kind');
      }
    } catch (Exception e) {
      return brokenParts();
    }
    return parts;
  }

  /**
   * Checks a parsed token against what the save is about to do, with the record's state now given by the caller.
   * @param parts The token read by {@link #parse}
   * @param acao The action kind the save performs
   * @param utilizador The user who saves
   * @param atual The stamp the record carries now; null when it is gone or not visible
   * @return null when the preview is valid for this action, this user and this state; otherwise the reason in pt-PT
   */
  public static String check(
    Partes parts,
    String acao,
    Id utilizador,
    Datetime atual
  ) {
    if (parts == null) {
      return ERROR_NONE;
    }
    if (!parts.ok()) {
      return parts.erro;
    }
    if (parts.acao == null || !parts.acao.equals(acao)) {
      return ERROR_OTHER_KIND;
    }
    if (parts.utilizador != utilizador) {
      return ERROR_OTHER_USER;
    }
    if (
      parts.visto != null &&
      (atual == null ||
      atual.getTime() != parts.visto.getTime())
    ) {
      return ERROR_CHANGED;
    }
    return null;
  }

  /**
   * Checks a parsed token for the running user, reading the stamp the record carries now (in user mode: a record the
   * user can no longer see counts as changed). With no stamp in the token nothing is read.
   * @param parts The token read by {@link #parse}
   * @param acao The action kind the save performs
   * @return null when the preview is valid; otherwise the reason in pt-PT
   */
  public static String check(Partes parts, String acao) {
    Datetime now;
    if (
      parts != null &&
      parts.ok() &&
      parts.registo != null &&
      parts.visto != null
    ) {
      now = stampOf(parts.registo);
    }
    return check(parts, acao, UserInfo.getUserId(), now);
  }

  /** The stamp a record carries now, read in user mode; null when it is gone or not visible. */
  private static Datetime stampOf(Id record) {
    try {
      String query =
        'SELECT SystemModstamp FROM ' +
        record.getSobjectType() +
        ' WHERE Id = :record LIMIT 1';
      List<SObject> rows = Database.queryWithBinds(
        query,
        new Map<String, Object>{ 'record' => record },
        AccessLevel.USER_MODE
      );
      return rows.isEmpty() ? null : (Datetime) rows[0].get('SystemModstamp');
    } catch (Exception e) {
      // An Id of no object, of an object the user cannot read or one without the stamp: nothing to compare with.
      return null;
    }
  }

  /** The token without the quotes, backticks and white space a model may put around it; null stays null. */
  private static String unwrap(String token) {
    if (token == null) {
      return null;
    }
    return token.trim().replaceAll('^[`"\'\\s]+|[`"\'\\s]+$', '');
  }

  /** The parts of a refused (cut, edited or invented) token. */
  private static Partes brokenParts() {
    Partes parts = new Partes();
    parts.erro = ERROR_BROKEN;
    return parts;
  }

  /** The short digest of a body. */
  private static String digest(String text) {
    Blob hash = Crypto.generateDigest('SHA-256', Blob.valueOf(SALT + text));
    return EncodingUtil.convertToHex(hash).substring(0, DIGEST_LENGTH);
  }

  /** URL-safe base64 without padding. */
  private static String encode(String text) {
    return EncodingUtil.base64Encode(Blob.valueOf(text))
      .replace('+', '-')
      .replace('/', '_')
      .replace('=', '');
  }

  /** The text behind {@link #encode}. */
  private static String decode(String encoded) {
    String standard = encoded.replace('-', '+').replace('_', '/');
    while (Math.mod(standard.length(), 4) != 0) {
      standard += '=';
    }
    return EncodingUtil.base64Decode(standard).toString();
  }
}
