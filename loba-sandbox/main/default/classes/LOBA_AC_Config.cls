/**
 * The org's own words for the Assistente Comercial (LOBA_Config_Org__mdt): stage names, record types, the
 * decision-maker's contact role, the field that holds a deal's value, the company's Business Hours, the client
 * contacts' record type. Each key has a default (LOBA's sandbox; blank for the optional ones), so a missing record
 * never breaks an action.
 *
 * @example
 * String proposal = LOBA_AC_Config.get(LOBA_AC_Config.STAGE_PROPOSAL);
 * Decimal value = LOBA_AC_Config.value(opportunity);
 */
public with sharing class LOBA_AC_Config {
  public static final String STAGE_QUALIFY = 'Etapa_Qualificar';
  public static final String STAGE_DEMO = 'Etapa_Demo';
  public static final String STAGE_PROPOSAL = 'Etapa_Proposta';
  public static final String STAGE_NEGOTIATE = 'Etapa_Negociar';
  public static final String RECORD_TYPES = 'Tipos_Registo';
  public static final String DECISION_MAKER_ROLE = 'Papel_Decisor';
  public static final String VALUE_FIELD = 'Campo_Valor';
  public static final String CLIENT_TYPE = 'Tipo_Cliente';
  /** Name of the company's Business Hours; blank means the org's default Business Hours. */
  public static final String BUSINESS_HOURS = 'Horario_Empresa';
  /**
   * Optional: the DeveloperName of the client contacts' record type (";" between several), for an org that also
   * keeps other people (its own staff) as contacts. No default: blank means the org has no such split. For now it only
   * sets the record type of the contacts the tests and the demo loader create; the contact queries do not filter by it.
   */
  public static final String CONTACT_RECORD_TYPE = 'Tipo_Registo_Contacto_Cliente';

  private static final Map<String, String> DEFAULTS = new Map<String, String>{
    STAGE_QUALIFY => 'Discovery',
    STAGE_DEMO => 'Demonstration',
    STAGE_PROPOSAL => 'Proposal',
    STAGE_NEGOTIATE => 'Closing',
    RECORD_TYPES => 'Greenfield;Brownfield;Outros',
    DECISION_MAKER_ROLE => 'Decisão final',
    VALUE_FIELD => 'Amount',
    CLIENT_TYPE => 'Customer',
    BUSINESS_HOURS => ''
  };

  @TestVisible
  private static Map<String, String> overrides = new Map<String, String>();
  private static Map<String, String> cache;

  private LOBA_AC_Config() {
    // Static methods only.
  }

  /**
   * A key's value: the test override, else the CMDT record, else the default.
   * @param key One of the constants above
   * @return The value; null for an unknown key without a record
   */
  public static String get(String key) {
    if (overrides.containsKey(key)) {
      return overrides.get(key);
    }
    if (cache == null) {
      cache = new Map<String, String>();
      for (LOBA_Config_Org__mdt row : LOBA_Config_Org__mdt.getAll().values()) {
        if (String.isNotBlank(row.LOBA_Valor__c)) {
          cache.put(row.DeveloperName, row.LOBA_Valor__c.trim());
        }
      }
    }
    return cache.containsKey(key) ? cache.get(key) : DEFAULTS.get(key);
  }

  /**
   * A list key's values (separated by ";").
   * @param key One of the constants above
   * @return The values, trimmed; empty when none
   */
  public static List<String> getList(String key) {
    List<String> values = new List<String>();
    String raw = get(key);
    if (String.isBlank(raw)) {
      return values;
    }
    for (String part : raw.split(';')) {
      if (String.isNotBlank(part)) {
        values.add(part.trim());
      }
    }
    return values;
  }

  /** The stages where a client's email can't wait: proposal and negotiation. */
  public static Set<String> keyStages() {
    return new Set<String>{ get(STAGE_PROPOSAL), get(STAGE_NEGOTIATE) };
  }

  /**
   * A deal's value: the configured field (as LOBA_AC_CampoValor checks it against the schema, so the queries and this
   * read name the same field) when the record carries it and it isn't 0, else Amount.
   * @param record An Opportunity (or any record with Amount)
   * @return The value; null when neither is filled
   */
  public static Decimal value(SObject record) {
    if (record == null) {
      return null;
    }
    Map<String, Object> fields = record.getPopulatedFieldsAsMap();
    Decimal configured = toDecimal(fields.get(LOBA_AC_CampoValor.name()));
    Decimal amount = toDecimal(fields.get('Amount'));
    // A formula value field is 0 on a deal without its inputs (hours, rate): Amount, when filled, says more.
    if (configured == null || (configured == 0 && amount != null)) {
      return amount;
    }
    return configured;
  }

  private static Decimal toDecimal(Object value) {
    if (value == null) {
      return null;
    }
    if (value instanceof Decimal) {
      return (Decimal) value;
    }
    if (value instanceof Double) {
      return Decimal.valueOf((Double) value);
    }
    if (value instanceof Integer) {
      return Decimal.valueOf((Integer) value);
    }
    return null;
  }
}
