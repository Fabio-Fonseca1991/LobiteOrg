/**
 * The org's own words for the Assistente Comercial (LOBA_Config_Org__mdt): stage names, record types, the
 * decision-maker's contact role, the field that holds a deal's value, the company's Business Hours, the client
 * contacts' record type. Each key has a default (blank for the optional ones: no record-type filter, the org's default Business Hours), so a missing record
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

  /**
   * Optional: extra Opportunity fields (API names, ";" between them) the deal summary adds as «Label: value» lines.
   * A value holds 255 characters at most, so a long list continues in the keys with the suffix _2, _3 ... (up to
   * EXTRA_PARTS parts: getLongList joins them). Fields that don't exist or the user can't read are left out.
   */
  public static final String EXTRA_FIELDS_OPPORTUNITY = 'Campos_Extra_Oportunidade';
  /** Optional: extra Quote fields for the proposal readings; same format and continuation as the Opportunity key. */
  public static final String EXTRA_FIELDS_QUOTE = 'Campos_Extra_Proposta';
  /** How many parts a long list may have: the key itself, then _2 to _5. */
  public static final Integer EXTRA_PARTS = 5;

  // ─── Proposal writing: what each quote status is called in the org ───
  // Every key of this block is optional: the default is the standard Salesforce value, so an org with standard quotes
  // needs no record. A role names the org's Quote.Status API value (not its label).

  /** Quote.Status value of a proposal being written (the role «Rascunho»). */
  public static final String QUOTE_STATUS_DRAFT = 'Estado_Proposta_Rascunho';
  /** Quote.Status value of a proposal waiting for an approval. */
  public static final String QUOTE_STATUS_IN_REVIEW = 'Estado_Proposta_Em_Aprovacao';
  /** Quote.Status value of a proposal whose approval was refused (sent back to be changed). */
  public static final String QUOTE_STATUS_REJECTED = 'Estado_Proposta_Nao_Aprovada';
  /** Quote.Status value of a proposal shown to the client. */
  public static final String QUOTE_STATUS_PRESENTED = 'Estado_Proposta_Apresentada';
  /** Quote.Status value of a proposal the client accepted. */
  public static final String QUOTE_STATUS_ACCEPTED = 'Estado_Proposta_Aceite';
  /** Quote.Status value of a proposal the client refused. */
  public static final String QUOTE_STATUS_DENIED = 'Estado_Proposta_Recusada';

  // ─── Proposal writing: lists (";" between values) ───

  /** Quote.Status values in which lines and conditions may change. Default: the Draft and Rejected values above. */
  public static final String QUOTE_EDITABLE_STATUSES = 'Estados_Proposta_Editavel';
  /** Opportunity record types (name or DeveloperName) whose deals take proposals. Blank: any record type. */
  public static final String QUOTE_RECORD_TYPES = 'Tipos_Registo_Com_Proposta';
  /** Open stages in which a deal takes a proposal. Blank: any open stage. */
  public static final String QUOTE_STAGES = 'Etapas_Com_Proposta';
  /**
   * Quote fields (API names) read and written as the proposal's conditions (modality, term, validity). Default
   * ExpirationDate, the standard validity. A long list: it continues in the keys with the suffix _2 to _5.
   */
  public static final String QUOTE_CONDITION_FIELDS = 'Campos_Condicoes_Proposta';
  /** Quote fields the rep may still write once the proposal is Presented (for example a bank approval flag). Blank: none. */
  public static final String QUOTE_FIELDS_AFTER_PRESENTING = 'Campos_Proposta_Apos_Apresentar';
  /** Quote fields that record why the client refused (reason, the client's words). Blank: none. */
  public static final String QUOTE_REFUSAL_FIELDS = 'Campos_Recusa_Proposta';
  /** Quote.Status values whose proposal has a PDF worth showing. Default: the Presented and Accepted values above. */
  public static final String PDF_STATUSES = 'Estados_Com_Pdf';
  /** Opportunity fields the rep must fill when a deal is lost (reason, competitor). Blank: none. */
  public static final String LOSS_FIELDS = 'Campos_Perda';
  /** Opportunity fields the agent may write besides the stage (delivery date, deposit). Long list, continues in _2 to _5. */
  public static final String DEAL_WRITE_FIELDS = 'Campos_Negocio_Escrita';
  /** Extra Asset fields shown with a deal's vehicles or assets. Long list, continues in _2 to _5. */
  public static final String ASSET_EXTRA_FIELDS = 'Campos_Extra_Ativo';

  // ─── Proposal writing: single values ───

  /** Quote field that holds the proposal-level discount (percent). Blank: the org has no such field. */
  public static final String QUOTE_DISCOUNT_FIELD = 'Campo_Desconto_Proposta';
  /** Checkbox or formula on the Quote that says the proposal needs an approval. Blank: the org has none. */
  public static final String QUOTE_NEEDS_APPROVAL_FIELD = 'Campo_Precisa_Aprovacao';
  /** Text formula on the Quote that says what is missing before it can be presented. Blank: the org has none. */
  public static final String QUOTE_MISSING_FIELD = 'Campo_Falta_Proposta';
  /** Product2 field that holds the units in stock. Blank: the org does not keep stock on products. */
  public static final String PRODUCT_STOCK_FIELD = 'Campo_Stock_Produto';
  /** A sentence shown when a new proposal replaces the deal's others. Blank: no sentence. */
  public static final String NEW_QUOTE_WARNING = 'Aviso_Nova_Proposta';
  /** Name of the Visualforce page that renders the proposal's PDF. Blank: the org has no page for it. */
  public static final String QUOTE_PDF_PAGE = 'Pagina_Pdf_Proposta';
  /** Opportunity stage of a won deal. Default Closed Won. */
  public static final String STAGE_WON = 'Etapa_Ganha';
  /** Opportunity stage of a lost deal. Default Closed Lost. */
  public static final String STAGE_LOST = 'Etapa_Perdida';
  /** Lookup to Asset on the deal's line (OpportunityLineItem), the vehicle or asset sold on that line. Blank: none. */
  public static final String LINE_ASSET_FIELD = 'Campo_Ativo_Linha';
  /** Asset field that holds the asset's state (in stock, reserved, sold). Blank: none. */
  public static final String ASSET_STATE_FIELD = 'Campo_Estado_Ativo';
  /** Switch, off by default: «sim» lets the agent rehearse an update in a savepoint to preview totals. Read it with isOn. */
  public static final String REHEARSAL = 'Previsao_Com_Ensaio';
  /** Switch, off by default: «sim» writes multi-line answers as a list, for a panel that joins lines. Read it with isOn. */
  public static final String SUMMARY_AS_LIST = 'Resumo_Em_Lista';

  // ─── Deleting a task or a meeting ───

  /**
   * Switch, ON by default (the default is «sim»; every other switch is off by default): the agent may delete one task or
   * meeting after the rep's OK. Write «não» in the org's record to turn it off. Read it with isOn.
   */
  public static final String CAPABILITY_DELETE_ACTIVITY = 'Capacidade_Apagar_Atividade';
  /** How many days back (and ahead) from today a task or meeting may be deleted. Default 31; not a positive whole number means 31. */
  public static final String DELETE_WINDOW_DAYS = 'Apagar_Janela_Dias';
  /** Subjects (";" between them, words contained in the subject, without case or accents) of items the agent never deletes. Blank: none. */
  public static final String DELETE_PROTECTED_SUBJECTS = 'Apagar_Assuntos_Protegidos';
  /** Switch, off by default: «sim» lets the agent delete a meeting that has guests besides the rep. Read it with isOn. */
  public static final String DELETE_MEETING_WITH_GUESTS = 'Apagar_Reuniao_Com_Convidados';
  /** Time zone id (e.g. Europe/Lisbon) for the days and hours the newer actions read and write. Blank: the user's own time zone. */
  public static final String TIME_ZONE = 'Fuso_Horario';
  /** What the delete window is when its key is blank or not a positive whole number. */
  public static final Integer DELETE_WINDOW_DEFAULT = 31;

  // ─── The week planner (read through LOBA_AC_PlanoConfig, which validates every value and falls back) ───

  /** Switch, OFF by default (blank = off): «sim» switches the week planner on; off, its three actions read nothing. Read it with isOn. */
  public static final String CAPABILITY_PLANNER = 'Capacidade_Planeador';
  /** ISO weekdays worked (1 Monday to 7 Sunday, ";" between, ascending). Blank: 1;2;3;4;5. Not taken from Business Hours. */
  public static final String PLAN_DAYS = 'Plano_Dias';
  /** From this ISO weekday on, an empty request plans next week (1 to 8; 8 = never). Blank: 5. */
  public static final String PLAN_NEXT_WEEK_DAY = 'Plano_Dia_Proxima_Semana';
  /** Visit start times, HH:mm in the time zone (";" between, ascending, at most 10). Blank: 10:00;11:30;14:30;16:30. */
  public static final String PLAN_VISIT_SLOTS = 'Plano_Horas_Visita';
  /** Minutes per visit (1 to 480). Blank: 60. */
  public static final String PLAN_VISIT_MINUTES = 'Plano_Duracao_Visita';
  /** Visits a day, normal (1 to 10). Blank: 3. */
  public static final String PLAN_VISITS_PER_DAY = 'Plano_Visitas_Dia';
  /** Visits a day, maximum (never below the normal number). Blank: 4, or the normal number when that is higher. */
  public static final String PLAN_VISITS_PER_DAY_MAX = 'Plano_Visitas_Dia_Max';
  /** Tasks a day (1 to 50). Blank: 6. */
  public static final String PLAN_TASKS_PER_DAY = 'Plano_Tarefas_Dia';
  /** Switch, ON by default: a day holds the visits of one place only; «não» lets a day take several. Read it with isOn. */
  public static final String PLAN_ONE_PLACE_PER_DAY = 'Plano_Um_Local_Por_Dia';
  /** Default place path of a source without its own «Local»; «a|b» takes the first non-blank. Blank: Account.BillingCity. */
  public static final String PLAN_PLACE = 'Plano_Local';
  /** Places (";" between) whose visits become calls. Blank: none. */
  public static final String PLAN_NO_VISIT_PLACES = 'Plano_Sem_Visita';
  /** Farthest two visits of a day may be, in km (used only when both have coordinates). Blank: 50. */
  public static final String PLAN_MAX_KM = 'Plano_Km_Max';
  /** Contact field that holds the preferred channel (how the action «Auto» decides). Blank: LOBA_Canal_Preferido__c. */
  public static final String PLAN_CHANNEL_FIELD = 'Plano_Campo_Canal';
  /** Value of that field that means a visit. Blank: Presencial. */
  public static final String PLAN_CHANNEL_VISIT = 'Plano_Canal_Visita';
  /** Value of that field that means a message. Blank: WhatsApp. */
  public static final String PLAN_CHANNEL_MESSAGE = 'Plano_Canal_Mensagem';
  /** Switch, ON by default: leave out a record that already has an open task or a meeting in the week. Read it with isOn. */
  public static final String PLAN_SKIP_PLANNED = 'Plano_Saltar_Ja_Marcados';

  private static final Map<String, String> DEFAULTS = new Map<String, String>{
    STAGE_QUALIFY => 'Discovery',
    STAGE_DEMO => 'Demonstration',
    STAGE_PROPOSAL => 'Proposal',
    STAGE_NEGOTIATE => 'Closing',
    RECORD_TYPES => '',
    DECISION_MAKER_ROLE => 'Decisão final',
    VALUE_FIELD => 'Amount',
    CLIENT_TYPE => 'Customer',
    BUSINESS_HOURS => '',
    EXTRA_FIELDS_OPPORTUNITY => '',
    EXTRA_FIELDS_QUOTE => '',
    QUOTE_STATUS_DRAFT => 'Draft',
    QUOTE_STATUS_IN_REVIEW => 'In Review',
    QUOTE_STATUS_REJECTED => 'Rejected',
    QUOTE_STATUS_PRESENTED => 'Presented',
    QUOTE_STATUS_ACCEPTED => 'Accepted',
    QUOTE_STATUS_DENIED => 'Denied',
    QUOTE_RECORD_TYPES => '',
    QUOTE_STAGES => '',
    QUOTE_CONDITION_FIELDS => 'ExpirationDate',
    QUOTE_FIELDS_AFTER_PRESENTING => '',
    QUOTE_REFUSAL_FIELDS => '',
    LOSS_FIELDS => '',
    DEAL_WRITE_FIELDS => '',
    ASSET_EXTRA_FIELDS => '',
    QUOTE_DISCOUNT_FIELD => '',
    QUOTE_NEEDS_APPROVAL_FIELD => '',
    QUOTE_MISSING_FIELD => '',
    PRODUCT_STOCK_FIELD => '',
    NEW_QUOTE_WARNING => '',
    QUOTE_PDF_PAGE => '',
    STAGE_WON => 'Closed Won',
    STAGE_LOST => 'Closed Lost',
    LINE_ASSET_FIELD => '',
    ASSET_STATE_FIELD => '',
    REHEARSAL => '',
    SUMMARY_AS_LIST => '',
    CAPABILITY_DELETE_ACTIVITY => 'sim',
    DELETE_WINDOW_DAYS => '31',
    DELETE_PROTECTED_SUBJECTS => '',
    DELETE_MEETING_WITH_GUESTS => '',
    TIME_ZONE => '',
    CAPABILITY_PLANNER => '',
    PLAN_DAYS => '1;2;3;4;5',
    PLAN_NEXT_WEEK_DAY => '5',
    PLAN_VISIT_SLOTS => '10:00;11:30;14:30;16:30',
    PLAN_VISIT_MINUTES => '60',
    PLAN_VISITS_PER_DAY => '3',
    PLAN_VISITS_PER_DAY_MAX => '',
    PLAN_TASKS_PER_DAY => '6',
    PLAN_ONE_PLACE_PER_DAY => 'sim',
    PLAN_PLACE => 'Account.BillingCity',
    PLAN_NO_VISIT_PLACES => '',
    PLAN_MAX_KM => '50',
    PLAN_CHANNEL_FIELD => 'LOBA_Canal_Preferido__c',
    PLAN_CHANNEL_VISIT => 'Presencial',
    PLAN_CHANNEL_MESSAGE => 'WhatsApp',
    PLAN_SKIP_PLANNED => 'sim'
  };

  /** What a switch says when on, as LOBA_AC_Pesquisa.plain writes it. */
  private static final Set<String> ON_VALUES = new Set<String>{
    'sim',
    's',
    'true',
    '1',
    'yes'
  };

  @TestVisible
  private static Map<String, String> overrides = new Map<String, String>();
  private static Map<String, String> cache;

  /**
   * Whether get reads the org's records. Off under test: a test cannot insert custom metadata, so a package test that
   * read a client org's records would give a different result in each org; it sees the defaults and its overrides.
   * A test that proves the reading turns it on before the first get.
   */
  @TestVisible
  private static Boolean useOrgRecords = !Test.isRunningTest();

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
      Map<String, LOBA_Config_Org__mdt> rows = useOrgRecords
        ? LOBA_Config_Org__mdt.getAll()
        : new Map<String, LOBA_Config_Org__mdt>();
      for (LOBA_Config_Org__mdt row : rows.values()) {
        if (String.isNotBlank(row.LOBA_Valor__c)) {
          cache.put(row.DeveloperName, row.LOBA_Valor__c.trim());
        }
      }
    }
    return cache.containsKey(key) ? cache.get(key) : defaultOf(key);
  }

  /**
   * What a key says when its record is missing or blank (never the org's record nor a test override): for the readers
   * that validate a value and fall back to it, such as LOBA_AC_PlanoConfig.
   * @param key One of the constants above
   * @return The default; null for an unknown key
   */
  public static String defaultValue(String key) {
    return defaultOf(key);
  }

  /** The default of a key: fixed, except the two lists that follow the status roles above. */
  private static String defaultOf(String key) {
    if (key == QUOTE_EDITABLE_STATUSES) {
      return get(QUOTE_STATUS_DRAFT) + ';' + get(QUOTE_STATUS_REJECTED);
    }
    if (key == PDF_STATUSES) {
      return get(QUOTE_STATUS_PRESENTED) + ';' + get(QUOTE_STATUS_ACCEPTED);
    }
    return DEFAULTS.get(key);
  }

  /**
   * Whether a switch key is on: its value is sim, s, true, 1 or yes, without case or accents. Blank, anything else and
   * an unknown key are off.
   * @param key A switch key, e.g. REHEARSAL
   * @return True when on
   */
  public static Boolean isOn(String key) {
    String value = get(key);
    return value != null &&
      ON_VALUES.contains(LOBA_AC_Pesquisa.plain(value).trim());
  }

  /**
   * A whole-number key: its value when it is a positive whole number, else the fallback.
   * @param key A key whose value is a number, e.g. DELETE_WINDOW_DAYS
   * @param fallback What to give when the value is blank, not a number, zero or negative
   * @return The number
   */
  public static Integer getPositiveInteger(String key, Integer fallback) {
    String raw = get(key);
    if (String.isBlank(raw) || !raw.trim().isNumeric()) {
      return fallback;
    }
    Integer parsed;
    try {
      parsed = Integer.valueOf(raw.trim());
    } catch (Exception e) {
      // Too many digits for an Integer.
      return fallback;
    }
    return parsed > 0 ? parsed : fallback;
  }

  /**
   * The Quote.Status values in which a proposal's lines and conditions may change (QUOTE_EDITABLE_STATUSES; by default
   * the Draft and Rejected values).
   * @return The API values
   */
  public static Set<String> editableStatuses() {
    return new Set<String>(getList(QUOTE_EDITABLE_STATUSES));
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

  /**
   * A list key that may continue in the keys key_2 ... key_5 (a CMDT value holds 255 characters): the values of every
   * part, in order, as getList reads them.
   * @param key A key with a continuation, e.g. EXTRA_FIELDS_QUOTE
   * @return The values, trimmed, without blanks and repeats; empty when none
   */
  public static List<String> getLongList(String key) {
    List<String> values = new List<String>();
    Set<String> seen = new Set<String>();
    for (Integer part = 1; part <= EXTRA_PARTS; part++) {
      for (String value : getList(part == 1 ? key : key + '_' + part)) {
        if (seen.add(value.toLowerCase())) {
          values.add(value);
        }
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
