/**
 * The hidden token («pedido») of «LOBA Apagar tarefa ou reunião»: what the rep was shown is what is deleted, once, by
 * the same person, on a record that has not changed since. It carries the record Id, what it is (tarefa or reunião),
 * the stamp seen on it (SystemModstamp, in milliseconds) and the Id of the user who asked for the summary, as JSON in
 * URL-safe base64, a dot and a short SHA-256 digest. The digest only catches a token that was cut, invented or edited
 * by the model on its way; the token is NOT a security boundary. What keeps the delete safe is that the confirm reads
 * the record again in user mode and checks every refusal again (LOBA_ApagarAtividade).
 */
public with sharing class LOBA_ApagarPedido {
  private static final String ACTION = 'apagar';
  private static final String SEPARATOR = '.';
  private static final String SALT = 'LOBA_ApagarPedido';
  private static final Integer DIGEST_LENGTH = 16;

  /** What a token carries once read back, or why it was refused. */
  public class Partes {
    /** The record to delete; null when the token was refused. */
    public Id registo;
    /** KIND_TASK or KIND_MEETING of LOBA_ApagarRegras. */
    public String tipo;
    /** The stamp seen on the record; null when none was recorded. */
    public Datetime visto;
    /** The user who asked for the summary. */
    public Id utilizador;
    /** What the token is for. */
    public String acao;
    /** The sentence to say when the token was refused; null when it is sound. */
    public String erro;
  }

  private LOBA_ApagarPedido() {
    // Static methods only.
  }

  /**
   * The token of a summary, for the running user.
   * @param registo The task or meeting shown
   * @param tipo LOBA_ApagarRegras.KIND_TASK or KIND_MEETING
   * @param visto The record's SystemModstamp as seen
   * @return The opaque token
   */
  public static String build(Id registo, String tipo, Datetime visto) {
    return build(registo, tipo, visto, UserInfo.getUserId(), ACTION);
  }

  /** A token with the user and the action chosen: the tests use it to forge the ones a person could not get. */
  @TestVisible
  private static String build(
    Id registo,
    String tipo,
    Datetime visto,
    Id utilizador,
    String acao
  ) {
    String text = JSON.serialize(
      new Map<String, Object>{
        'a' => acao,
        'r' => registo == null ? null : String.valueOf(registo),
        't' => tipo,
        's' => visto == null ? null : (Object) visto.getTime(),
        'u' => String.valueOf(utilizador)
      }
    );
    return encode(text) + SEPARATOR + digest(text);
  }

  /**
   * Reads a token back. A missing, empty, cut, invented or edited token comes back with erro filled.
   * @param token What the confirm received
   * @return The parts, or the sentence to say
   */
  public static Partes parse(String token) {
    Partes parts = new Partes();
    String bare = token == null
      ? null
      : token.trim().replaceAll('^[`"\'\\s]+|[`"\'\\s]+$', '');
    if (String.isBlank(bare)) {
      parts.erro = LOBA_ApagarTextos.TOKEN_NONE;
      return parts;
    }
    List<String> pieces = bare.split('\\' + SEPARATOR);
    if (pieces.size() != 2) {
      parts.erro = LOBA_ApagarTextos.TOKEN_INVALID;
      return parts;
    }
    try {
      String text = decode(pieces[0]);
      // equals, not ==: Apex compares strings with == ignoring case, and a digest in capitals was edited.
      if (!digest(text).equals(pieces[1])) {
        parts.erro = LOBA_ApagarTextos.TOKEN_INVALID;
        return parts;
      }
      Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(
        text
      );
      parts.acao = (String) body.get('a');
      parts.registo = Id.valueOf((String) body.get('r'));
      parts.tipo = (String) body.get('t');
      parts.visto = body.get('s') == null
        ? null
        : Datetime.newInstance(((Decimal) body.get('s')).longValue());
      parts.utilizador = Id.valueOf((String) body.get('u'));
    } catch (Exception e) {
      Partes broken = new Partes();
      broken.erro = LOBA_ApagarTextos.TOKEN_INVALID;
      return broken;
    }
    return parts;
  }

  /**
   * Whether a read token is for this action, this user and the record as it is now.
   * @param parts The token read by parse
   * @param current The record read again in user mode; null when it is gone or out of reach
   * @return The sentence to say; null when the token may be carried out
   */
  public static String check(Partes parts, SObject current) {
    if (parts.erro != null) {
      return parts.erro;
    }
    if (parts.acao != ACTION) {
      return LOBA_ApagarTextos.TOKEN_OTHER_KIND;
    }
    if (parts.utilizador != UserInfo.getUserId()) {
      return LOBA_ApagarTextos.TOKEN_OTHER_USER;
    }
    if (
      parts.visto != null &&
      (current == null ||
      ((Datetime) current.get('SystemModstamp')).getTime() !=
      parts.visto.getTime())
    ) {
      return LOBA_ApagarTextos.REFUSE_CHANGED;
    }
    return null;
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

  /** The text behind encode. */
  private static String decode(String encoded) {
    String standard = encoded.replace('-', '+').replace('_', '/');
    while (Math.mod(standard.length(), 4) != 0) {
      standard += '=';
    }
    return EncodingUtil.base64Decode(standard).toString();
  }
}
