/**
 * Extra client fields for the agents' answers: the org lists, in LOBA_Config_Org__mdt, fields of an object (Opportunity,
 * Quote) its reps want to see next to the standard ones (keys Campos_Extra_Oportunidade and Campos_Extra_Proposta, a
 * list continued in _2 ... _5). The helper keeps only the fields that exist and that the running user can read (describe
 * + isAccessible, so a query that selects them never fails whole), names what a query must select for them, and renders
 * a record as lines "Label: value" with the field's own label. Empty values are skipped. No field is named in code: the
 * config decides, and no configured text ever reaches SOQL, only the names the schema returns.
 *
 * @example
 * List<LOBA_AC_CamposExtra.Extra> extras = LOBA_AC_CamposExtra.resolve('Quote', LOBA_AC_Config.EXTRA_FIELDS_QUOTE);
 * // add LOBA_AC_CamposExtra.selectFields(extras) to the query, then:
 * List<String> lines = LOBA_AC_CamposExtra.lines(quote, extras);
 */
public with sharing class LOBA_AC_CamposExtra {
  /** Longest text shown for a long text field. */
  @TestVisible
  private static final Integer MAX_TEXT = 200;

  /** Types that render as a plain text. */
  private static final Set<Schema.DisplayType> TEXT_TYPES = new Set<Schema.DisplayType>{
    Schema.DisplayType.STRING,
    Schema.DisplayType.TEXTAREA,
    Schema.DisplayType.EMAIL,
    Schema.DisplayType.PHONE,
    Schema.DisplayType.URL,
    Schema.DisplayType.COMBOBOX
  };
  private static final Set<Schema.DisplayType> NUMBER_TYPES = new Set<Schema.DisplayType>{
    Schema.DisplayType.DOUBLE,
    Schema.DisplayType.INTEGER,
    Schema.DisplayType.LONG
  };

  /** One extra field the user can read: its describe, and where a query finds its value. */
  public class Extra {
    /** The field as the schema spells it. */
    public Schema.DescribeFieldResult field { get; private set; }
    /** The relationship whose Name is shown, for a lookup; null for any other type. */
    public String relationship { get; private set; }

    Extra(Schema.DescribeFieldResult field, String relationship) {
      this.field = field;
      this.relationship = relationship;
    }

    /** What a query selects: the field, or the lookup's Name through its relationship. */
    public String path() {
      return relationship == null ? field.getName() : relationship + '.Name';
    }
  }

  private LOBA_AC_CamposExtra() {
    // Static methods only.
  }

  /**
   * The configured fields that exist on the object, that the user can read and that this helper can show.
   * @param objectName API name of the object, e.g. "Opportunity"
   * @param configKey The config key that lists the fields (continuations included)
   * @return The usable fields in the configured order; empty when none is configured or the object is unknown
   */
  public static List<Extra> resolve(String objectName, String configKey) {
    List<Extra> extras = new List<Extra>();
    Map<String, Schema.SObjectField> fields = fieldsOf(objectName);
    Set<String> seen = new Set<String>();
    for (String configured : LOBA_AC_Config.getLongList(configKey)) {
      Schema.SObjectField token = fields.get(configured);
      if (token == null) {
        continue;
      }
      Schema.DescribeFieldResult field = token.getDescribe();
      if (!field.isAccessible() || !seen.add(field.getName())) {
        continue;
      }
      Extra extra = extraOf(field);
      if (extra != null) {
        extras.add(extra);
      }
    }
    return extras;
  }

  /**
   * The API names of the usable configured fields.
   * @param objectName API name of the object
   * @param configKey The config key that lists the fields
   * @return The names as the schema spells them
   */
  public static List<String> names(String objectName, String configKey) {
    List<String> names = new List<String>();
    for (Extra extra : resolve(objectName, configKey)) {
      names.add(extra.field.getName());
    }
    return names;
  }

  /**
   * What a query selects to read the extras.
   * @param extras The usable fields
   * @return Field paths, e.g. "Description", "Owner.Name" for a lookup
   */
  public static List<String> selectFields(List<Extra> extras) {
    List<String> paths = new List<String>();
    for (Extra extra : extras ?? new List<Extra>()) {
      paths.add(extra.path());
    }
    return paths;
  }

  /**
   * Adds the extras to a query's fields, each field once (SOQL refuses a field selected twice).
   * @param fields The query's own fields
   * @param extras The usable fields
   * @return A new list: the query's fields, then the extras it doesn't select yet
   */
  public static List<String> withExtras(
    List<String> fields,
    List<Extra> extras
  ) {
    List<String> result = new List<String>(fields);
    Set<String> seen = new Set<String>();
    for (String field : fields) {
      seen.add(field.toLowerCase());
    }
    for (String path : selectFields(extras)) {
      if (seen.add(path.toLowerCase())) {
        result.add(path);
      }
    }
    return result;
  }

  /**
   * A record's extras as lines "Label: value", in the configured order.
   * @param record A record queried with the extras (a value the query did not read is skipped)
   * @param extras The usable fields
   * @return One line for each field with a value
   */
  public static List<String> lines(SObject record, List<Extra> extras) {
    List<String> lines = new List<String>();
    if (record == null) {
      return lines;
    }
    Map<String, Object> populated = record.getPopulatedFieldsAsMap();
    for (Extra extra : extras ?? new List<Extra>()) {
      String text = render(extra, populated);
      if (String.isNotBlank(text)) {
        lines.add(extra.field.getLabel() + ': ' + text);
      }
    }
    return lines;
  }

  /**
   * One value as the rep reads it.
   * @param field The field
   * @param value The value read from the record; null or blank gives null
   * @return The text; null for an empty value or a type that isn't shown
   */
  public static String format(Schema.DescribeFieldResult field, Object value) {
    if (
      value == null ||
      (value instanceof String && String.isBlank((String) value))
    ) {
      return null;
    }
    Schema.DisplayType type = field.getType();
    if (TEXT_TYPES.contains(type)) {
      String text = String.valueOf(value).normalizeSpace();
      return text.length() > MAX_TEXT ? text.left(MAX_TEXT) + '…' : text;
    }
    if (type == Schema.DisplayType.BOOLEAN) {
      return (Boolean) value ? 'Sim' : 'Não';
    }
    if (type == Schema.DisplayType.PICKLIST) {
      return LOBA_AC_PicklistLabels.labelOf(
        field.getSObjectField(),
        String.valueOf(value)
      );
    }
    if (type == Schema.DisplayType.MULTIPICKLIST) {
      List<String> labels = new List<String>();
      for (String part : String.valueOf(value).split(';')) {
        labels.add(
          LOBA_AC_PicklistLabels.labelOf(field.getSObjectField(), part)
        );
      }
      return String.join(labels, ', ');
    }
    return formatNumberOrDate(type, value);
  }

  private static String formatNumberOrDate(
    Schema.DisplayType type,
    Object value
  ) {
    if (type == Schema.DisplayType.DATE) {
      return LOBA_AC_OpportunityContextFormatter.formatDate((Date) value);
    }
    if (type == Schema.DisplayType.DATETIME) {
      Datetime moment = (Datetime) value;
      return LOBA_AC_OpportunityContextFormatter.formatDate(
          LOBA_AC_DataHora.lisbonDay(moment)
        ) +
        ' ' +
        LOBA_AC_DataHora.lisbonTime(moment);
    }
    Decimal amount = toDecimal(value);
    if (amount == null) {
      return null;
    }
    if (type == Schema.DisplayType.CURRENCY) {
      String currencyCode = UserInfo.getDefaultCurrency();
      // The neighbours write money in euros; any other org currency is named by its ISO code.
      return currencyCode == 'EUR'
        ? LOBA_AC_OpportunityContextFormatter.formatMoney(amount)
        : amount.setScale(0, System.RoundingMode.HALF_UP) + ' ' + currencyCode;
    }
    String plain = amount.stripTrailingZeros().toPlainString();
    if (type == Schema.DisplayType.PERCENT) {
      return plain + ' %';
    }
    return NUMBER_TYPES.contains(type) ? plain : null;
  }

  // ─── Internals ───────────────────────────────────────────────────────

  private static Map<String, Schema.SObjectField> fieldsOf(String objectName) {
    try {
      return Schema.describeSObjects(new List<String>{ objectName })[0]
        .fields.getMap();
    } catch (Exception e) {
      // An unknown object: no field is usable.
      return new Map<String, Schema.SObjectField>();
    }
  }

  /** The field as an Extra; null for a type that isn't shown or a lookup whose record has no readable Name. */
  private static Extra extraOf(Schema.DescribeFieldResult field) {
    Schema.DisplayType type = field.getType();
    if (type == Schema.DisplayType.REFERENCE) {
      List<Schema.SObjectType> targets = field.getReferenceTo();
      if (targets.size() != 1 || field.getRelationshipName() == null) {
        return null;
      }
      Schema.SObjectField name = targets[0]
        .getDescribe()
        .fields.getMap()
        .get('Name');
      return name != null && name.getDescribe().isAccessible()
        ? new Extra(field, field.getRelationshipName())
        : null;
    }
    Boolean shown =
      TEXT_TYPES.contains(type) ||
      NUMBER_TYPES.contains(type) ||
      type == Schema.DisplayType.CURRENCY ||
      type == Schema.DisplayType.PERCENT ||
      type == Schema.DisplayType.DATE ||
      type == Schema.DisplayType.DATETIME ||
      type == Schema.DisplayType.BOOLEAN ||
      type == Schema.DisplayType.PICKLIST ||
      type == Schema.DisplayType.MULTIPICKLIST;
    return shown ? new Extra(field, null) : null;
  }

  private static String render(Extra extra, Map<String, Object> populated) {
    if (extra.relationship != null) {
      Object related = populated.get(extra.relationship);
      Object name = related instanceof SObject
        ? ((SObject) related).get('Name')
        : null;
      return name == null || String.isBlank(String.valueOf(name))
        ? null
        : String.valueOf(name).normalizeSpace();
    }
    return format(extra.field, populated.get(extra.field.getName()));
  }

  private static Decimal toDecimal(Object value) {
    if (value instanceof Decimal) {
      return (Decimal) value;
    }
    if (value instanceof Double) {
      return Decimal.valueOf((Double) value);
    }
    if (value instanceof Long) {
      return Decimal.valueOf((Long) value);
    }
    if (value instanceof Integer) {
      return Decimal.valueOf((Integer) value);
    }
    return null;
  }
}
