/**
 * «Rótulo: valor; Rótulo: valor» (what the model extracted from the user's words) turned into typed field values of one
 * object. The org decides which fields may be filled this way: a config key lists their API names (a list continued in
 * _2 ... _5, as LOBA_AC_Config.getLongList reads it), so no field is named in code.
 *
 * A label is matched without case or accents against the field's label and API name; a unique partial match counts, an
 * ambiguous one is an error that names the candidates. Values follow the field's type: picklist (the label or the API
 * value, a unique part counts), number, currency and percent in Portuguese forms («1 200,50», «20 000», «8 %»),
 * integer, checkbox (sim / não), date (ISO, dd/mm/yyyy or the user's words, through LOBA_AC_DataHora), moment (day and
 * time) and text. Each field must be createable or updateable for the running user, as the caller asks. Other types
 * (lookups, multi-select picklists, rich text) are not filled by words: they are refused with a clear
 * sentence.
 *
 * The result carries the typed values by API name, «Rótulo: valor» lines for a preview (formatted as
 * LOBA_AC_CamposExtra.format does) and pt-PT errors. The values survive a round trip through a LOBA_PR_Pedido payload
 * (toPayload, JSON, fromPayload). Nothing here writes a record; apply puts the values on an SObject the caller saves
 * as the user.
 *
 * @example
 * LOBA_PR_CamposEscrita.Result result = LOBA_PR_CamposEscrita.parse('Quote', LOBA_AC_Config.QUOTE_CONDITION_FIELDS,
 *   'Validade: 15 de dezembro; Desconto: 8 %', false);
 * if (result.errors.isEmpty()) {
 *   LOBA_PR_CamposEscrita.apply(quote, result.values);
 * }
 */
public with sharing class LOBA_PR_CamposEscrita {
  /** A listed field and the keys its label and API name are compared by. */
  private class Candidate {
    Schema.DescribeFieldResult field;
    String labelKey;
    String apiKey;
  }

  /** What a text gave: the typed values, how to show them and what could not be read. */
  public class Result {
    /** The typed values by field API name (Date, Datetime, Decimal, Integer, Long, Boolean or String). */
    public Map<String, Object> values = new Map<String, Object>();
    /** The API names of the values, in the order of the text. */
    public List<String> order = new List<String>();
    /** «Rótulo: valor» for each value, in the same order, for a preview. */
    public List<String> lines = new List<String>();
    /** pt-PT sentences, one for each part of the text that could not be used. */
    public List<String> errors = new List<String>();

    /** @return True when nothing went wrong */
    public Boolean ok() {
      return errors.isEmpty();
    }

    /** @return The errors as one text, in the order of the text, each once */
    public String errorText() {
      List<String> once = new List<String>();
      for (String error : errors) {
        if (!once.contains(error)) {
          once.add(error);
        }
      }
      return String.join(once, ' ');
    }
  }

  private LOBA_PR_CamposEscrita() {
    // Static methods only.
  }

  /**
   * Reads «Rótulo: valor; Rótulo: valor». A part that cannot be used is an error and the others are still read, so
   * the caller can show everything at once. A blank text gives an empty result without errors.
   * @param objectName API name of the object, e.g. "Quote"
   * @param configKey The config key that lists the field API names that may be filled
   * @param text What the model extracted; parts are separated by ";" or a new line
   * @param forCreate True to require createable fields, false to require updateable ones
   * @return The typed values, their preview lines and the errors
   */
  public static Result parse(
    String objectName,
    String configKey,
    String text,
    Boolean forCreate
  ) {
    Result result = new Result();
    if (String.isBlank(text)) {
      return result;
    }
    List<Candidate> candidates = candidates(objectName, configKey);
    if (candidates.isEmpty()) {
      result.errors.add('Não há campos configurados para preencher.');
      return result;
    }
    for (String part : text.replace('\n', ';').split(';')) {
      if (String.isNotBlank(part)) {
        readPart(part, candidates, forCreate == true, result);
      }
    }
    return result;
  }

  /**
   * Puts typed values on a record (an Integer or Long on its field, a Decimal on a Double field too).
   * @param record The record; null does nothing
   * @param values The typed values by API name, as parse or fromPayload return them
   */
  public static void apply(SObject record, Map<String, Object> values) {
    if (record == null || values == null) {
      return;
    }
    for (String name : values.keySet()) {
      Object value = values.get(name);
      try {
        record.put(name, value);
      } catch (SObjectException e) {
        if (!(value instanceof Decimal)) {
          throw e;
        }
        record.put(name, ((Decimal) value).doubleValue());
      }
    }
  }

  /**
   * The values as plain text and Booleans, so a JSON round trip gives them back exactly (a Decimal or a Date would come
   * back as another type).
   * @param values The typed values by API name
   * @return A map for a LOBA_PR_Pedido payload; empty for null
   */
  public static Map<String, Object> toPayload(Map<String, Object> values) {
    Map<String, Object> payload = new Map<String, Object>();
    for (String name : (values ?? new Map<String, Object>()).keySet()) {
      Object value = values.get(name);
      if (value instanceof Datetime) {
        payload.put(name, String.valueOfGmt((Datetime) value));
      } else if (value instanceof Decimal) {
        payload.put(name, ((Decimal) value).toPlainString());
      } else if (value instanceof Boolean) {
        payload.put(name, value);
      } else {
        payload.put(name, value == null ? null : String.valueOf(value));
      }
    }
    return payload;
  }

  /**
   * The typed values back from a payload (after JSON). It does not check access: the save does, as the user. The order
   * of the values is that of the field names, sorted.
   * @param objectName API name of the object the values were read for
   * @param payload What toPayload gave, possibly through JSON
   * @return The typed values, their lines and an error for each field that is gone or each value that is broken
   */
  public static Result fromPayload(
    String objectName,
    Map<String, Object> payload
  ) {
    Result result = new Result();
    if (payload == null) {
      return result;
    }
    Map<String, Schema.SObjectField> fields = fieldsOf(objectName);
    List<String> names = new List<String>(payload.keySet());
    names.sort();
    for (String name : names) {
      Schema.SObjectField token = fields.get(name);
      if (token == null) {
        result.errors.add('O campo «' + name + '» já não existe.');
        continue;
      }
      Schema.DescribeFieldResult field = token.getDescribe();
      try {
        add(
          result,
          field,
          LOBA_PR_CamposValor.fromWire(field, payload.get(name))
        );
      } catch (Exception e) {
        result.errors.add(
          'O valor guardado de «' + field.getLabel() + '» não é válido.'
        );
      }
    }
    return result;
  }

  // ─── Reading the text ────────────────────────────────────────────────

  private static void readPart(
    String part,
    List<Candidate> candidates,
    Boolean forCreate,
    Result result
  ) {
    Integer colon = part.indexOf(':');
    if (colon < 1) {
      result.errors.add(
        'Não percebi «' + part.trim() + '». Escreve «Campo: valor».'
      );
      return;
    }
    String typed = part.substring(0, colon).trim();
    String raw = part.substring(colon + 1).trim();
    try {
      Candidate match = match(typed, candidates, forCreate);
      Schema.DescribeFieldResult field = match.field;
      if (!(forCreate ? field.isCreateable() : field.isUpdateable())) {
        throw new LOBA_PR_CamposValor.ValueException(
          'Não podes preencher «' + field.getLabel() + '».'
        );
      }
      if (String.isBlank(raw)) {
        throw new LOBA_PR_CamposValor.ValueException(
          'Falta o valor de «' + field.getLabel() + '».'
        );
      }
      add(result, field, LOBA_PR_CamposValor.convert(field, raw));
    } catch (LOBA_PR_CamposValor.ValueException e) {
      result.errors.add(e.getMessage());
    }
  }

  private static void add(
    Result result,
    Schema.DescribeFieldResult field,
    Object value
  ) {
    String name = field.getName();
    if (!result.values.containsKey(name)) {
      result.order.add(name);
      result.lines.add(null);
    }
    result.values.put(name, value);
    // The line of a field repeated in the text is that of its last value.
    result.lines.set(
      result.order.indexOf(name),
      field.getLabel() + ': ' + LOBA_AC_CamposExtra.format(field, value)
    );
  }

  private static List<Candidate> candidates(
    String objectName,
    String configKey
  ) {
    Map<String, Schema.SObjectField> fields = fieldsOf(objectName);
    List<Candidate> candidates = new List<Candidate>();
    Set<String> seen = new Set<String>();
    for (String configured : LOBA_AC_Config.getLongList(configKey)) {
      Schema.SObjectField token = fields.get(configured);
      if (token == null) {
        continue;
      }
      Candidate candidate = new Candidate();
      candidate.field = token.getDescribe();
      if (!seen.add(candidate.field.getName())) {
        continue;
      }
      candidate.labelKey = key(candidate.field.getLabel());
      candidate.apiKey = key(candidate.field.getName().removeEnd('__c'));
      candidates.add(candidate);
    }
    return candidates;
  }

  private static Map<String, Schema.SObjectField> fieldsOf(String objectName) {
    try {
      return Schema.describeSObjects(new List<String>{ objectName })[0]
        .fields.getMap();
    } catch (Exception e) {
      // An unknown object: no field can be filled.
      return new Map<String, Schema.SObjectField>();
    }
  }

  /** Letters and digits in lower case without accents, one space between words: «Data_de Entrega» is «data de entrega». */
  private static String key(String text) {
    return LOBA_AC_Pesquisa.plain(text).replaceAll('[^a-z0-9]+', ' ').trim();
  }

  private static Candidate match(
    String typed,
    List<Candidate> candidates,
    Boolean forCreate
  ) {
    String wanted = key(typed.replaceAll('(?i)__c$', ''));
    List<Candidate> hits = new List<Candidate>();
    for (Candidate candidate : candidates) {
      if (candidate.labelKey == wanted || candidate.apiKey == wanted) {
        hits.add(candidate);
      }
    }
    if (hits.isEmpty() && wanted.length() >= 3) {
      for (Candidate candidate : candidates) {
        if (
          candidate.labelKey.contains(wanted) ||
          candidate.apiKey.contains(wanted)
        ) {
          hits.add(candidate);
        }
      }
    }
    if (hits.size() == 1) {
      return hits[0];
    }
    List<String> labels = new List<String>();
    for (Candidate candidate : hits.isEmpty() ? candidates : hits) {
      // When nothing was found, only fields the user may write are offered.
      if (
        !hits.isEmpty() ||
        (forCreate
          ? candidate.field.isCreateable()
          : candidate.field.isUpdateable())
      ) {
        labels.add(candidate.field.getLabel());
      }
    }
    throw new LOBA_PR_CamposValor.ValueException(
      hits.isEmpty()
        ? 'Não encontrei o campo «' +
          typed +
          '».' +
          (labels.isEmpty()
            ? ''
            : ' Podes indicar: ' + LOBA_PR_CamposValor.named(labels) + '.')
        : '«' +
          typed +
          '» pode ser vários campos: ' +
          LOBA_PR_CamposValor.named(labels) +
          '. Indica o nome completo.'
    );
  }
}
