/**
 * This org's configuration: the words, lists, numbers and switches that differ from client to client, read from
 * Custom Metadata without a query.
 *
 * - LOBA_Config_Org__mdt, one record per key: LOBA_Valor__c holds a word or a list (";" between the values),
 *   LOBA_Numero__c a number.
 * - LOBA_Capacidade__mdt, one record per capability a client switches off (LOBA_Ativa__c).
 *
 * Every read names its default, which is Lobite's value: an org without records behaves as Lobite does, and a
 * missing or blank record never breaks an action. Tests never read the org's records (they would make a test pass in
 * one org and fail in another): they get the defaults, or what they set with setText, setNumber and setSwitch.
 *
 * Configured text never reaches SOQL as it was typed: stage, role and type values are bound, and field or record
 * type names are checked against the schema first (LOBA_CampoValor, LOBA_ConfigVerificar).
 *
 * @example
 * String role = LOBA_Config.decisionMakerRole();
 * Integer days = LOBA_Config.integerOf('Emails_Janela_Dias', 30);
 * if (!LOBA_Config.isOn('Emails')) { ... }
 */
public with sharing class LOBA_Config {
  /** Contact role of the person who decides a deal. */
  public static final String DECISION_MAKER_ROLE = 'Papel_Decisor';
  /** Stages where a client's email can't wait. */
  public static final String KEY_STAGES = 'Etapas_Chave';
  /** Stages where the client is expected to have a proposal. */
  public static final String PROPOSAL_STAGES = 'Etapas_Com_Proposta';
  /** Account Type of a current client. */
  public static final String CLIENT_TYPE = 'Tipo_Cliente';
  /** Name of the company's Business Hours (working days and holidays). */
  public static final String BUSINESS_HOURS = 'Horario_Empresa';
  /** Time zone the company works in (an id such as Europe/Lisbon). */
  public static final String TIME_ZONE = 'Fuso_Horario';
  /** Currency symbol written after an amount. */
  public static final String CURRENCY_SYMBOL = 'Moeda_Simbolo';
  /** Stage where the need is being qualified. */
  public static final String QUALIFICATION_STAGE = 'Etapa_Qualificacao';
  /** Stage of the on-site survey, which always gets a visit. */
  public static final String SURVEY_STAGE = 'Etapa_Levantamento';
  /** Stage where the client has the proposal: the pitch comes with the analysis. */
  public static final String PROPOSAL_STAGE = 'Etapa_Proposta';
  /** Stage of the negotiation. */
  public static final String NEGOTIATION_STAGE = 'Etapa_Negociacao';
  /** Stage of a contract renewal. */
  public static final String RENEWAL_STAGE = 'Etapa_Renovacao';
  /** Stage of a deal won. */
  public static final String WON_STAGE = 'Etapa_Ganha';
  /** Stage of a deal lost. */
  public static final String LOST_STAGE = 'Etapa_Perdida';
  /** Words (word=Status pairs) that name the answer the client gave a quote; the status word itself is always understood. */
  public static final String ANSWER_WORDS = 'Palavras_Estado_Proposta';
  /** The refusal reasons (Quote.LOBA_Motivo_Recusa__c values) the rep's words are read into, in the order they are tried. */
  public static final String REFUSAL_REASONS = 'Motivos_Recusa';
  /** Prefix of the key that holds the words of one refusal reason (Palavras_Motivo_<reason>, spaces as _). */
  public static final String REASON_WORDS_PREFIX = 'Palavras_Motivo_';
  /** Words (word=Status pairs) found inside a request to list proposals that name a status. */
  public static final String STATUS_FILTER_WORDS = 'Palavras_Filtro_Estado';
  /** Words that ask for every proposal. */
  public static final String ALL_PROPOSALS_WORDS = 'Palavras_Todas_Propostas';
  /** How many proposals a list shows when the rep doesn't say. */
  public static final String LIST_LIMIT = 'Limite_Lista_Propostas';
  /** The most proposals a list shows. */
  public static final String LIST_MAX = 'Limite_Maximo_Lista_Propostas';
  /** Number words (word=number pairs) the rep says a percentage in. */
  public static final String NUMBER_WORDS = 'Numeros_Por_Extenso';
  /** The word that follows a percentage said in words («oito por cento»). */
  public static final String PERCENT_WORD = 'Palavra_Por_Cento';
  /** The payment terms in days a quote may have, separated by ";" (the validation rule on Quote repeats them). */
  public static final String PAYMENT_TERMS = 'Prazos_Pagamento_Dias';
  /** The word that says «pay now» (term 0). */
  public static final String CASH_WORD = 'Palavra_Pronto_Pagamento';
  /** The word that follows the number of days of a payment term («60 dias»). */
  public static final String DAYS_WORD = 'Palavra_Dias';
  /** Opportunity field that holds a deal's value. */
  public static final String VALUE_FIELD = 'Campo_Valor';
  /** Opportunity record types (DeveloperName) the agents work with. */
  public static final String OPPORTUNITY_RECORD_TYPES = 'Tipos_Oportunidade';
  /** Opportunity record type of a project sale (a new installation). */
  public static final String PROJECT_RECORD_TYPE = 'Tipo_Oportunidade_Projeto';
  /** Opportunity record type of a replacement sale. */
  public static final String REPLACEMENT_RECORD_TYPE = 'Tipo_Oportunidade_Substituicao';
  /** Opportunity record type of a service contract. */
  public static final String CONTRACT_RECORD_TYPE = 'Tipo_Oportunidade_Contrato';
  /** Account record types (DeveloperName) the agents find by name. */
  public static final String ACCOUNT_RECORD_TYPES = 'Tipos_Conta';
  /** Account record type of a site: the place that is visited and buys. */
  public static final String SITE_RECORD_TYPE = 'Tipo_Conta_Local';
  /** Account record type of a group: the legal entity above its sites. */
  public static final String GROUP_RECORD_TYPE = 'Tipo_Conta_Grupo';

  private static final String SEPARATOR = ';';

  /** Replaces the Custom Metadata records in tests, which can't insert them. */
  @TestVisible
  private static List<LOBA_Config_Org__mdt> recordsOverride;
  private static Map<String, String> texts;
  private static Map<String, Decimal> numbers;
  private static Map<String, Boolean> switches;

  private LOBA_Config() {
    // Static methods only.
  }

  /**
   * A word.
   * @param key The record's DeveloperName (any case)
   * @param fallback Lobite's value, used when the record is missing or blank
   * @return The configured word, trimmed, or the fallback
   */
  public static String textOf(String key, String fallback) {
    load();
    String value = texts.get(key.toLowerCase());
    return value == null ? fallback : value;
  }

  /**
   * A list of words, in the order written.
   * @param key The record's DeveloperName
   * @param fallback Lobite's values, used when the record is missing or blank
   * @return The configured values, trimmed and without blanks, or the fallback
   */
  public static List<String> listOf(String key, List<String> fallback) {
    String raw = textOf(key, null);
    if (raw == null) {
      return new List<String>(fallback);
    }
    List<String> values = new List<String>();
    for (String part : raw.split(SEPARATOR)) {
      if (String.isNotBlank(part)) {
        values.add(part.trim());
      }
    }
    return values.isEmpty() ? new List<String>(fallback) : values;
  }

  /**
   * A list of words as a set, for "is this value one of them".
   * @param key The record's DeveloperName
   * @param fallback Lobite's values
   * @return The configured values, or the fallback
   */
  public static Set<String> setOf(String key, Set<String> fallback) {
    return new Set<String>(listOf(key, new List<String>(fallback)));
  }

  /**
   * A number.
   * @param key The record's DeveloperName
   * @param fallback Lobite's value, used when the record is missing or has no number
   * @return The configured number, or the fallback
   */
  public static Decimal decimalOf(String key, Decimal fallback) {
    load();
    Decimal value = numbers.get(key.toLowerCase());
    return value == null ? fallback : value;
  }

  /**
   * A whole number (a configured 2,7 reads as 2).
   * @param key The record's DeveloperName
   * @param fallback Lobite's value
   * @return The configured number, or the fallback
   */
  public static Integer integerOf(String key, Integer fallback) {
    load();
    Decimal value = numbers.get(key.toLowerCase());
    return value == null ? fallback : value.intValue();
  }

  /**
   * Whether a capability of the agent is switched on in this org. Everything is on unless a LOBA_Capacidade__mdt
   * record switches it off.
   * @param capability The record's DeveloperName, e.g. Emails
   * @return False only when a record says so
   */
  public static Boolean isOn(String capability) {
    load();
    return switches.get(capability.toLowerCase()) != false;
  }

  /** Contact role of the person who decides a deal (Lobite: Decisor). */
  public static String decisionMakerRole() {
    return textOf(DECISION_MAKER_ROLE, 'Decisor');
  }

  /** Stages where a client's email can't wait (Lobite: Proposta, Negociação, Renovação). */
  public static Set<String> keyStages() {
    return setOf(
      KEY_STAGES,
      new Set<String>{ 'Proposta', 'Negociação', 'Renovação' }
    );
  }

  /** Stages where the client is expected to have a proposal (Lobite: Proposta, Negociação, Renovação). */
  public static Set<String> proposalStages() {
    return setOf(
      PROPOSAL_STAGES,
      new Set<String>{ 'Proposta', 'Negociação', 'Renovação' }
    );
  }

  /** Account Type of a current client (Lobite: Cliente). */
  public static String clientType() {
    return textOf(CLIENT_TYPE, 'Cliente');
  }

  /** Name of the company's Business Hours (Lobite: LOBA Portugal). */
  public static String businessHoursName() {
    return textOf(BUSINESS_HOURS, 'LOBA Portugal');
  }

  /** Id of the time zone the company works in (Lobite: Europe/Lisbon). */
  public static String timeZoneId() {
    return textOf(TIME_ZONE, 'Europe/Lisbon');
  }

  /** The time zone the company works in. An id the platform doesn't know reads as GMT (LOBA_ConfigVerificar says so). */
  public static TimeZone timeZone() {
    return TimeZone.getTimeZone(timeZoneId());
  }

  /** Currency symbol written after an amount (Lobite: €). */
  public static String currencySymbol() {
    return textOf(CURRENCY_SYMBOL, '€');
  }

  /** Opportunity record types the agents work with (Lobite: project, replacement and contract). */
  public static Set<String> opportunityRecordTypes() {
    return setOf(
      OPPORTUNITY_RECORD_TYPES,
      new Set<String>{
        'LOBA_Projeto_Cozinha',
        'LOBA_Substituicao_Equipamento',
        'LOBA_Contrato'
      }
    );
  }

  /** Opportunity record type of a project sale (Lobite: LOBA_Projeto_Cozinha). */
  public static String projectRecordType() {
    return textOf(PROJECT_RECORD_TYPE, 'LOBA_Projeto_Cozinha');
  }

  /** Opportunity record type of a replacement sale (Lobite: LOBA_Substituicao_Equipamento). */
  public static String replacementRecordType() {
    return textOf(REPLACEMENT_RECORD_TYPE, 'LOBA_Substituicao_Equipamento');
  }

  /** Opportunity record type of a service contract (Lobite: LOBA_Contrato). */
  public static String contractRecordType() {
    return textOf(CONTRACT_RECORD_TYPE, 'LOBA_Contrato');
  }

  /** Account record types the agents find by name (Lobite: LOBA_Estabelecimento and LOBA_Entidade). */
  public static Set<String> accountRecordTypes() {
    return setOf(
      ACCOUNT_RECORD_TYPES,
      new Set<String>{ 'LOBA_Estabelecimento', 'LOBA_Entidade' }
    );
  }

  /** Account record type of a site (Lobite: LOBA_Estabelecimento). */
  public static String siteRecordType() {
    return textOf(SITE_RECORD_TYPE, 'LOBA_Estabelecimento');
  }

  /** Account record type of a group (Lobite: LOBA_Entidade). */
  public static String groupRecordType() {
    return textOf(GROUP_RECORD_TYPE, 'LOBA_Entidade');
  }

  /** Stage where the need is being qualified (Lobite: Qualificação). */
  public static String qualificationStage() {
    return textOf(QUALIFICATION_STAGE, 'Qualificação');
  }

  /** Stage of the on-site survey, which always gets a visit (Lobite: Levantamento técnico). */
  public static String surveyStage() {
    return textOf(SURVEY_STAGE, 'Levantamento técnico');
  }

  /** Stage where the client has the proposal: the pitch comes with the analysis (Lobite: Proposta). */
  public static String proposalStage() {
    return textOf(PROPOSAL_STAGE, 'Proposta');
  }

  /** Stage of the negotiation (Lobite: Negociação). */
  public static String negotiationStage() {
    return textOf(NEGOTIATION_STAGE, 'Negociação');
  }

  /** Stage of a contract renewal (Lobite: Renovação). */
  public static String renewalStage() {
    return textOf(RENEWAL_STAGE, 'Renovação');
  }

  /** Stage of a deal won (Lobite: Ganha). */
  public static String wonStage() {
    return textOf(WON_STAGE, 'Ganha');
  }

  /** Stage of a deal lost (Lobite: Perdida). */
  public static String lostStage() {
    return textOf(LOST_STAGE, 'Perdida');
  }

  /**
   * Words that mean something: "word=meaning" pairs separated by ";" (e.g. "oito=8;dez=10"). A pair without "=" or
   * with a blank side is dropped.
   * @param key The record's DeveloperName
   * @param fallback Lobite's pairs, used when the record is missing or has no valid pair
   * @return The configured pairs (words trimmed, case kept), or a copy of the fallback
   */
  public static Map<String, String> mapOf(
    String key,
    Map<String, String> fallback
  ) {
    String raw = textOf(key, null);
    Map<String, String> pairs = new Map<String, String>();
    if (raw != null) {
      for (String part : raw.split(SEPARATOR)) {
        Integer at = part.indexOf('=');
        if (at < 1) {
          continue;
        }
        String word = part.left(at).trim();
        String meaning = part.substring(at + 1).trim();
        if (String.isNotBlank(word) && String.isNotBlank(meaning)) {
          pairs.put(word, meaning);
        }
      }
    }
    return pairs.isEmpty() ? new Map<String, String>(fallback) : pairs;
  }

  /** Sets a word or a list for the running test. */
  @TestVisible
  private static void setText(String key, String value) {
    load();
    texts.put(key.toLowerCase(), value);
  }

  /** Sets a number for the running test. */
  @TestVisible
  private static void setNumber(String key, Decimal value) {
    load();
    numbers.put(key.toLowerCase(), value);
  }

  /** Switches a capability on or off for the running test. */
  @TestVisible
  private static void setSwitch(String capability, Boolean active) {
    load();
    switches.put(capability.toLowerCase(), active);
  }

  /** Forgets what was read, so the next read loads again (after a test replaces the records). */
  @TestVisible
  private static void reset() {
    texts = null;
    numbers = null;
    switches = null;
  }

  private static void load() {
    if (texts != null) {
      return;
    }
    texts = new Map<String, String>();
    numbers = new Map<String, Decimal>();
    switches = new Map<String, Boolean>();
    Boolean testing = Test.isRunningTest();
    List<LOBA_Config_Org__mdt> rows = recordsOverride ??
      (testing
        ? new List<LOBA_Config_Org__mdt>()
        : LOBA_Config_Org__mdt.getAll().values());
    for (LOBA_Config_Org__mdt row : rows) {
      String key = row.DeveloperName.toLowerCase();
      if (String.isNotBlank(row.LOBA_Valor__c)) {
        texts.put(key, row.LOBA_Valor__c.trim());
      }
      if (row.LOBA_Numero__c != null) {
        numbers.put(key, row.LOBA_Numero__c);
      }
    }
    if (!testing) {
      for (LOBA_Capacidade__mdt row : LOBA_Capacidade__mdt.getAll().values()) {
        switches.put(row.DeveloperName.toLowerCase(), row.LOBA_Ativa__c);
      }
    }
  }
}
