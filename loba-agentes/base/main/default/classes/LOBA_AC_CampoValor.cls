/**
 * The Opportunity field that holds a deal's value in this org (LOBA_Config_Org__mdt Campo_Valor), checked against the
 * schema before any query names it: the field must exist on Opportunity, be readable by the running user and hold a
 * number or a currency. Anything else (blank, a typo, a text field, a field the user can't read) falls back to Amount,
 * so a wrong record never breaks an action. No configured text ever reaches SOQL: queries get the name the schema
 * returns, never the one typed in the record.
 *
 * @example
 * String query =
 *   'SELECT ' +
 *   String.join(LOBA_AC_CampoValor.selectFields(new List<String>{ 'Id', 'Name' }), ', ') +
 *   ' FROM Opportunity WHERE Id IN :dealIds ORDER BY ' +
 *   LOBA_AC_CampoValor.orderBy(null);
 */
public with sharing class LOBA_AC_CampoValor {
  /** The standard value field: always selected, and the value field when the configured one can't be used. */
  public static final String FALLBACK = 'Amount';

  private static final Set<Schema.DisplayType> VALUE_TYPES = new Set<Schema.DisplayType>{
    Schema.DisplayType.CURRENCY,
    Schema.DisplayType.DOUBLE,
    Schema.DisplayType.INTEGER,
    Schema.DisplayType.LONG
  };
  private static final String BIGGEST_FIRST = ' DESC NULLS LAST';

  /** The checked field by configured text: the describe runs once per transaction for each text. */
  private static Map<String, Schema.DescribeFieldResult> checked = new Map<String, Schema.DescribeFieldResult>();

  private LOBA_AC_CampoValor() {
    // Static methods only.
  }

  /**
   * The value field to name in a query.
   * @return The API name as the schema spells it; Amount when the configured field can't be used
   */
  public static String name() {
    Schema.DescribeFieldResult field = describe();
    return field == null ? FALLBACK : field.getName();
  }

  /**
   * The fields of an Opportunity query that reads the deal's value: the given ones, Amount and the value field,
   * each once.
   * @param fields The query's other fields (code constants, never user input); null for none
   * @return The fields to join into the SELECT, in the given order
   */
  public static List<String> selectFields(List<String> fields) {
    List<String> result = new List<String>();
    Set<String> seen = new Set<String>();
    List<String> wanted = new List<String>(fields ?? new List<String>());
    wanted.add(FALLBACK);
    wanted.add(name());
    for (String field : wanted) {
      if (String.isNotBlank(field) && seen.add(field.toLowerCase())) {
        result.add(field);
      }
    }
    return result;
  }

  /**
   * An ORDER BY list for the biggest deal first: the value field (when it can be sorted), then Amount.
   * @param relationship The path to the Opportunity from the queried object ("Opportunity" on a contact role); null
   * or blank when the query is on Opportunity itself. A code constant, never user input
   * @return E.g. "Opportunity.Valor__c DESC NULLS LAST, Opportunity.Amount DESC NULLS LAST"; only the Amount key
   * when the value field is Amount
   */
  public static String orderBy(String relationship) {
    String path = String.isBlank(relationship) ? '' : relationship + '.';
    List<String> keys = new List<String>();
    Schema.DescribeFieldResult field = describe();
    if (field != null && field.getName() != FALLBACK && field.isSortable()) {
      keys.add(path + field.getName() + BIGGEST_FIRST);
    }
    keys.add(path + FALLBACK + BIGGEST_FIRST);
    return String.join(keys, ', ');
  }

  /** The configured field's describe when it can hold the deal's value for this user; null otherwise. */
  private static Schema.DescribeFieldResult describe() {
    String configured = (LOBA_AC_Config.get(LOBA_AC_Config.VALUE_FIELD) ?? '')
      .trim();
    if (!checked.containsKey(configured)) {
      checked.put(configured, check(configured));
    }
    return checked.get(configured);
  }

  private static Schema.DescribeFieldResult check(String configured) {
    if (configured == '') {
      return null;
    }
    // The field map only knows field names (in any case): a relationship path, a list of fields or any other text
    // finds nothing.
    Schema.SObjectField token = Schema.SObjectType.Opportunity.fields.getMap()
      .get(configured);
    if (token == null) {
      return null;
    }
    Schema.DescribeFieldResult field = token.getDescribe();
    return field.isAccessible() && VALUE_TYPES.contains(field.getType())
      ? field
      : null;
  }
}
