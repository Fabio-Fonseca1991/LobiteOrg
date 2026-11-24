/**
 * The org's own message out of a failed write, for the agent to say to the user: from an Exception, from the
 * Database.Error lists and from Database.SaveResult, DeleteResult and Approval.ProcessResult.
 *
 * A validation rule's text, and the text of a flow's Custom Error, come back exactly as the client wrote them, without
 * the platform's wrapping («Update failed. First exception on row 0 … first error: CODE, … : []»); the platform
 * cannot tell a rule from a flow error and neither does this class. The platform's own texts are mapped, by status code
 * and by what the text says, to short pt-PT sentences: record locked (an approval), no applicable approval process,
 * already in approval, no access to the record, the field or the object, required field missing, value too long, row
 * lock, record gone. A flow that failed without handling its fault comes back with its name and the cause, without the
 * HTML link the platform adds. Anything else is a safe generic sentence that still shows the platform's text. Several
 * messages are joined once each. A field is named by its API name: this class does not know the object.
 *
 * The texts it unwraps are the ones the platform returned in the scratch org (see docs/produto/propostas-escrita.md).
 */
public with sharing class LOBA_PR_Erros {
  public static final String GENERIC = 'Não foi possível concluir a operação.';
  public static final String PREFIX_GENERIC = 'Não foi possível concluir: ';
  public static final String LOCKED = 'O registo está bloqueado, por exemplo por estar em aprovação. Só quem o aprova ou um administrador o pode alterar.';
  public static final String NO_PROCESS = 'Não há nenhum processo de aprovação que se aplique a este registo.';
  public static final String ALREADY_IN_APPROVAL = 'Este registo já está em aprovação.';
  public static final String NO_ACCESS_RECORD = 'Não tens acesso a este registo.';
  public static final String ROW_LOCK = 'O registo está a ser usado por outra operação. Tenta outra vez daqui a pouco.';
  public static final String GONE = 'O registo já não existe ou o pedido já foi tratado.';

  private static final Pattern FIRST_ERROR = Pattern.compile(
    '(?s)first error: ([A-Z][A-Z0-9_]+), (.*)$'
  );
  private static final Pattern HTML = Pattern.compile('(?i)</?a\\b[^>]*>');
  private static final Pattern TRAILING_LIST = Pattern.compile(
    ':\\s*\\[([^\\]]*)\\]\\s*$'
  );
  private static final Pattern LOOK_UP = Pattern.compile(
    '(?s)\\s*You can look up ExceptionCode values in the.*$'
  );
  private static final Pattern FLOW_NAME = Pattern.compile(
    'the [“”"]([^“”"]+)[“”"] process failed'
  );
  private static final Pattern ENTITY = Pattern.compile('entity \'(\\w+)\'');
  private static final Pattern COLUMN = Pattern.compile(
    'No such column \'(\\w+)\''
  );
  private static final Pattern FIELD_NAMES = Pattern.compile(
    'fieldNames:\\s*(.+)$'
  );
  private static final Pattern BRACKETS = Pattern.compile('\\[([^\\]]+)\\]');

  /**
   * The message of a failure that was thrown.
   * @param e Any exception: a DmlException (one message per failed row), a security or query exception from user
   *   mode, a wrapped flow or approval error, anything else
   * @return The client's sentence or a pt-PT one; never blank
   */
  public static String fromException(Exception e) {
    if (e == null) {
      return GENERIC;
    }
    List<String> messages = new List<String>();
    if (e instanceof DmlException) {
      DmlException failure = (DmlException) e;
      for (Integer i = 0; i < failure.getNumDml(); i++) {
        messages.add(
          fromText(
            failure.getDmlStatusCode(i),
            failure.getDmlMessage(i),
            failure.getDmlFieldNames(i)
          )
        );
      }
    }
    if (messages.isEmpty()) {
      messages.add(fromWrappedMessage(e.getMessage()));
    }
    String joined = join(messages);
    return joined == null ? GENERIC : joined;
  }

  /**
   * The message of a list of errors a Database call returned.
   * @param errors The errors of a result; may be null
   * @return The messages joined once each; null when there are none
   */
  public static String fromErrors(List<Database.Error> errors) {
    if (errors == null || errors.isEmpty()) {
      return null;
    }
    List<String> messages = new List<String>();
    for (Database.Error error : errors) {
      messages.add(
        fromText(
          String.valueOf(error.getStatusCode()),
          error.getMessage(),
          error.getFields()
        )
      );
    }
    return join(messages);
  }

  /**
   * @param result A Database.insert / update result
   * @return The message of its errors; null when it succeeded or is null
   */
  public static String fromSave(Database.SaveResult result) {
    return result == null || result.isSuccess()
      ? null
      : fromErrors(result.getErrors());
  }

  /**
   * @param result A Database.delete result
   * @return The message of its errors; null when it succeeded or is null
   */
  public static String fromDelete(Database.DeleteResult result) {
    return result == null || result.isSuccess()
      ? null
      : fromErrors(result.getErrors());
  }

  /**
   * @param result An Approval.process result (submit, approve, reject or recall)
   * @return The message of its errors; null when it succeeded or is null
   */
  public static String fromApproval(Approval.ProcessResult result) {
    return result == null || result.isSuccess()
      ? null
      : fromErrors(result.getErrors());
  }

  /**
   * The message of one error given as its parts: the status code, the text the platform gave (with or without the
   * wrapping of a list or an HTML link) and the fields it names.
   * @param code The status code, e.g. ENTITY_IS_LOCKED; may be blank
   * @param text The error's text
   * @param fields The API names of the fields it names; may be null
   * @return The client's sentence or a pt-PT one; never blank
   */
  public static String fromText(String code, String text, List<String> fields) {
    String raw = text == null ? '' : text;
    String shown = clean(raw);
    String status = code == null ? '' : code.toUpperCase();
    if (
      shown.contains('CANNOT_EXECUTE_FLOW_TRIGGER') ||
      status == 'CANNOT_EXECUTE_FLOW_TRIGGER'
    ) {
      return flowFault(shown);
    }
    if (status == 'FIELD_CUSTOM_VALIDATION_EXCEPTION') {
      // The client's own sentence: never read for the platform's words.
      return String.isBlank(shown) ? GENERIC : shown;
    }
    Matcher entity = ENTITY.matcher(shown);
    if (shown.contains('Access to entity') && entity.find()) {
      return 'Não tens acesso a este tipo de registo (' +
        entity.group(1) +
        ').';
    }
    Matcher column = COLUMN.matcher(shown);
    if (column.find()) {
      return 'Não tens acesso ao campo ' +
        column.group(1) +
        ', ou ele não existe.';
    }
    if (shown.contains('fields being inaccessible')) {
      return noAccessToFields(fields, raw);
    }
    return byStatus(status, shown, raw, fields);
  }

  /**
   * Joins messages, each once and in order, with a full stop where it is missing; one message stays as it is.
   * @param messages The messages; blanks are skipped
   * @return One text; null when there is nothing to say
   */
  public static String join(List<String> messages) {
    List<String> distinct = new List<String>();
    Set<String> seen = new Set<String>();
    for (String message : messages == null ? new List<String>() : messages) {
      if (String.isNotBlank(message) && seen.add(message.trim())) {
        distinct.add(message.trim());
      }
    }
    if (distinct.isEmpty()) {
      return null;
    }
    if (distinct.size() == 1) {
      return distinct[0];
    }
    for (Integer i = 0; i < distinct.size(); i++) {
      if (!isTerminated(distinct[i])) {
        distinct[i] += '.';
      }
    }
    return String.join(distinct, ' ');
  }

  /** The message of an exception that is not a DmlException with parts, or whose parts are missing. */
  private static String fromWrappedMessage(String message) {
    String text = message == null ? '' : message;
    Matcher wrapped = FIRST_ERROR.matcher(text);
    if (wrapped.find()) {
      String cause = wrapped.group(2);
      // The platform ends its wrapping with «: [Field, Field]» (often empty): that list is the fields, not the text.
      List<String> fields = new List<String>();
      Matcher listed = TRAILING_LIST.matcher(cause);
      if (listed.find()) {
        for (String name : listed.group(1).split(',')) {
          if (String.isNotBlank(name)) {
            fields.add(name.trim());
          }
        }
        cause = listed.replaceFirst('').trim();
      }
      return fromText(wrapped.group(1), cause, fields);
    }
    return fromText('', text, null);
  }

  /** The sentence for a status code, when the text did not say more. */
  private static String byStatus(
    String status,
    String shown,
    String raw,
    List<String> fields
  ) {
    if (status == 'ENTITY_IS_LOCKED') {
      return LOCKED;
    }
    if (status == 'NO_APPLICABLE_PROCESS') {
      return NO_PROCESS;
    }
    if (status == 'ALREADY_IN_PROCESS') {
      return ALREADY_IN_APPROVAL;
    }
    if (
      status == 'INSUFFICIENT_ACCESS_ON_CROSS_REFERENCE_ENTITY' ||
      status == 'INSUFFICIENT_ACCESS_OR_READONLY' ||
      status == 'INSUFFICIENT_ACCESS'
    ) {
      return NO_ACCESS_RECORD;
    }
    if (
      status == 'INVALID_CROSS_REFERENCE_KEY' ||
      status == 'ENTITY_IS_DELETED'
    ) {
      return GONE;
    }
    if (status == 'UNABLE_TO_LOCK_ROW') {
      return ROW_LOCK;
    }
    if (status == 'REQUIRED_FIELD_MISSING') {
      String names = fieldNames(fields, raw);
      return names == null
        ? 'Falta um campo obrigatório.'
        : 'Falta um campo obrigatório: ' + names + '.';
    }
    if (status == 'STRING_TOO_LONG') {
      String names = fieldNames(fields, null);
      return names == null
        ? 'O valor de um campo é demasiado comprido.'
        : 'O valor do campo ' + names + ' é demasiado comprido.';
    }
    return String.isBlank(shown)
      ? GENERIC
      : (status == 'FIELD_CUSTOM_VALIDATION_EXCEPTION'
          ? shown
          : PREFIX_GENERIC + shown);
  }

  /** A flow that failed without handling its fault: its name and the cause, without the platform's link. */
  private static String flowFault(String shown) {
    Matcher name = FLOW_NAME.matcher(shown);
    String detail = shown.contains('CANNOT_EXECUTE_FLOW_TRIGGER:')
      ? shown.substringAfter('CANNOT_EXECUTE_FLOW_TRIGGER:').trim()
      : shown;
    String start = name.find()
      ? 'A automatização «' + name.group(1) + '» falhou.'
      : 'Uma automatização do registo falhou.';
    return String.isBlank(detail)
      ? start + ' Avisa o administrador.'
      : start + ' Avisa o administrador. Detalhe: ' + detail;
  }

  /** The sentence for fields the user cannot reach. */
  private static String noAccessToFields(List<String> fields, String raw) {
    List<String> names = fields;
    if (names == null || names.isEmpty()) {
      Matcher listed = FIELD_NAMES.matcher(raw.trim());
      names = listed.find()
        ? listed.group(1).trim().split(',\\s*')
        : new List<String>();
    }
    if (names.isEmpty()) {
      return 'Não tens acesso a um dos campos.';
    }
    return (names.size() == 1
        ? 'Não tens acesso ao campo '
        : 'Não tens acesso aos campos ') +
      String.join(names, ', ') +
      '.';
  }

  /** The fields an error names: its list, else the first bracketed list in the text; null when none. */
  private static String fieldNames(List<String> fields, String raw) {
    if (fields != null && !fields.isEmpty()) {
      return String.join(fields, ', ');
    }
    if (raw != null) {
      Matcher listed = BRACKETS.matcher(raw);
      if (listed.find()) {
        return listed.group(1).trim();
      }
    }
    return null;
  }

  /**
   * A platform text without its links (only anchors: «<5 %» in a client's sentence is theirs) and its pointer to the
   * documentation. The trailing field list is not cut here: it belongs to the wrapped exception message only.
   */
  private static String clean(String text) {
    String result = HTML.matcher(text).replaceAll('').trim();
    result = LOOK_UP.matcher(result).replaceFirst('').trim();
    return result;
  }

  private static Boolean isTerminated(String text) {
    return text.endsWith('.') ||
      text.endsWith('!') ||
      text.endsWith('?') ||
      text.endsWith('»');
  }
}
