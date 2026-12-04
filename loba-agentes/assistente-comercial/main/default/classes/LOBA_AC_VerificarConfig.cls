/**
 * Agent action "LOBA Verificar configuração": the self-check of the settings (LOBA_Config_Org__mdt, read through
 * LOBA_AC_Config). It reads the org and lists, in plain pt-PT, what a setting names that the org does not have or that
 * the person running it cannot use: a stage or a quote status that is not a value of its picklist, a record type that
 * does not exist, a field that does not exist, that he cannot read or (for the keys the agents write) cannot edit, a
 * Visualforce page or a Business Hours name that does not exist.
 *
 * A wrong setting never breaks an action (the readers leave the field out or fall back), so without this check it only
 * shows as answers that quietly miss something. A blank optional key is never a problem: it means «this org does not
 * have it». Every line names the key and the value, so the administrator knows which record to open. A check of all the
 * keys also answers what the proposals agent can do with them (LOBA_AC_VerificarCapacidades).
 *
 * Access is checked for the user who runs it (describe), because that is the user whose actions would fail; the
 * existence of a Visualforce page or of Business Hours is read in system mode, since it is setup metadata that is the
 * same for everyone and says nothing about the records.
 *
 * @example
 * "Verifica a configuração" → sucesso = true, texto = "Configuração sem problemas.", quantidade = 0
 * "Verifica a configuração" → texto = "Etapa_Proposta: «Proposal» não é um valor ativo de fase de oportunidade nesta organização.", quantidade = 1
 */
public with sharing class LOBA_AC_VerificarConfig {
  public static final String NO_PROBLEMS = 'Configuração sem problemas.';

  /** What a switch says when off, as LOBA_AC_Pesquisa.plain writes it (the on words are LOBA_AC_Config's). */
  private static final Set<String> OFF_VALUES = new Set<String>{
    'nao',
    'n',
    'false',
    '0',
    'no'
  };

  /** Optionally one key to check. */
  public class Request {
    @InvocableVariable(
      label='Chave'
      description='Opcional: o nome de uma chave da configuração (por exemplo Campo_Valor) para verificar só essa; vazio verifica tudo'
    )
    public String chave;
  }

  /** What is wrong, or that nothing is. */
  public class Response {
    @InvocableVariable(
      label='Sucesso'
      description='Verdadeiro quando a verificação correu; os problemas encontrados estão no texto e na quantidade'
    )
    public Boolean sucesso = false;
    @InvocableVariable(
      label='Texto'
      description='«Configuração sem problemas.» ou uma linha por problema, com a chave e o valor'
    )
    public String texto;
    @InvocableVariable(
      label='Quantidade'
      description='Quantos problemas foram encontrados'
    )
    public Integer quantidade = 0;
    @InvocableVariable(
      label='Capacidades'
      description='O que o agente de propostas faz nesta organização com a configuração que tem: uma linha por capacidade, sim ou não, com a chave ou a permissão que decide; vazio quando se pediu uma só chave'
    )
    public String capacidades = '';
  }

  private LOBA_AC_VerificarConfig() {
    // Static methods only.
  }

  /**
   * The action: checks the settings and answers in a few lines. One answer per request, in order.
   * @param requests At least one; the key is optional
   * @return The answers
   */
  @InvocableMethod(
    label='LOBA Verificar configuração'
    description='Confere a configuração da organização com a própria organização e diz o que está errado: campos, estados, tipos de registo, páginas ou horários que não existem, ou campos que o comercial não pode ler ou editar. Usar quando o administrador pede para verificar a configuração.'
  )
  public static List<Response> verify(List<Request> requests) {
    List<Response> responses = new List<Response>();
    // The settings are read once for the whole call, however many requests come; the prompt templates are read twice (one query each).
    List<LOBA_AC_ModelosPromptRegisto.Modelo> templates = LOBA_AC_ModelosPromptRegisto.ativos();
    List<String> all = requests == null || requests.isEmpty()
      ? new List<String>()
      : problems(null);
    for (Request request : requests ?? new List<Request>()) {
      List<String> found = keep(all, request?.chave);
      Response response = new Response();
      response.sucesso = true;
      response.quantidade = found.size();
      response.texto = found.isEmpty() ? NO_PROBLEMS : String.join(found, '\n');
      if (String.isBlank(request?.chave)) {
        List<String> capabilities = LOBA_AC_VerificarCapacidades.lines();
        capabilities.add(
          String.format(
            System.Label.LOBA_AC_Modelos_Capacidade,
            new List<String>{ String.valueOf(templates.size()) }
          )
        );
        response.capacidades = String.join(capabilities, '\n');
      }
      responses.add(response);
    }
    return responses;
  }

  /**
   * Everything that is wrong with the settings of this org.
   * @param onlyKey Optional: one key, without case or surrounding spaces, and its continuation keys (key_2 to key_5);
   * a key that merely starts with the same letters is not included; null or blank keeps every key
   * @return One sentence per problem; empty when the settings match the org
   */
  public static List<String> problems(String onlyKey) {
    List<String> found = new List<String>();
    checkStages(found);
    checkQuoteStatuses(found);
    checkRecordTypes(found);
    checkPicklistsOfOthers(found);
    LOBA_AC_VerificarCampos.check(found);
    checkSwitch(found);
    checkDeleteSettings(found);
    checkPage(found);
    checkBusinessHours(found);
    checkPromptTemplates(found);
    found.addAll(LOBA_AC_PlanoConfig.problems());
    LOBA_AC_VerificarPlano.check(found);
    return keep(found, onlyKey);
  }

  /** The lines of one key (and its parts _2 to _5): every line starts with «Chave: ». */
  private static List<String> keep(List<String> lines, String onlyKey) {
    if (String.isBlank(onlyKey)) {
      return lines;
    }
    String wanted = onlyKey.trim().toLowerCase();
    List<String> kept = new List<String>();
    for (String line : lines) {
      String lineKey = line.substringBefore(': ').toLowerCase();
      Boolean isPart =
        lineKey.startsWith(wanted + '_') &&
        lineKey.substringAfter(wanted + '_').isNumeric();
      if (lineKey == wanted || isPart) {
        kept.add(line);
      }
    }
    return kept;
  }

  // ─── Picklist values ───

  private static void checkStages(List<String> found) {
    Set<String> stages = values(Opportunity.StageName);
    String what = 'fase de oportunidade';
    for (
      String key : new List<String>{
        LOBA_AC_Config.STAGE_QUALIFY,
        LOBA_AC_Config.STAGE_DEMO,
        LOBA_AC_Config.STAGE_PROPOSAL,
        LOBA_AC_Config.STAGE_NEGOTIATE,
        LOBA_AC_Config.STAGE_WON,
        LOBA_AC_Config.STAGE_LOST,
        LOBA_AC_Config.QUOTE_STAGES
      }
    ) {
      checkValues(found, key, LOBA_AC_Config.getList(key), stages, what);
    }
  }

  private static void checkQuoteStatuses(List<String> found) {
    Set<String> statuses = values(Quote.Status);
    String what = 'estado de proposta';
    for (
      String key : new List<String>{
        LOBA_AC_Config.QUOTE_STATUS_DRAFT,
        LOBA_AC_Config.QUOTE_STATUS_IN_REVIEW,
        LOBA_AC_Config.QUOTE_STATUS_REJECTED,
        LOBA_AC_Config.QUOTE_STATUS_PRESENTED,
        LOBA_AC_Config.QUOTE_STATUS_ACCEPTED,
        LOBA_AC_Config.QUOTE_STATUS_DENIED,
        LOBA_AC_Config.QUOTE_EDITABLE_STATUSES,
        LOBA_AC_Config.PDF_STATUSES
      }
    ) {
      checkValues(found, key, LOBA_AC_Config.getList(key), statuses, what);
    }
  }

  private static void checkPicklistsOfOthers(List<String> found) {
    checkValues(
      found,
      LOBA_AC_Config.DECISION_MAKER_ROLE,
      LOBA_AC_Config.getList(LOBA_AC_Config.DECISION_MAKER_ROLE),
      values(OpportunityContactRole.Role),
      'papel de contacto'
    );
    checkValues(
      found,
      LOBA_AC_Config.CLIENT_TYPE,
      LOBA_AC_Config.getList(LOBA_AC_Config.CLIENT_TYPE),
      values(Account.Type),
      'tipo de conta'
    );
  }

  /** Each configured value must be one of the existing ones; case is ignored, as the platform ignores it. */
  private static void checkValues(
    List<String> found,
    String key,
    List<String> configured,
    Set<String> existing,
    String what
  ) {
    Set<String> known = new Set<String>();
    for (String value : existing) {
      known.add(value.toLowerCase());
    }
    Set<String> reported = new Set<String>();
    for (String value : configured) {
      if (
        !known.contains(value.toLowerCase()) &&
        reported.add(value.toLowerCase())
      ) {
        found.add(
          key +
            ': «' +
            value +
            '» não é um valor ativo de ' +
            what +
            ' nesta organização.'
        );
      }
    }
  }

  // ─── Record types ───

  private static void checkRecordTypes(List<String> found) {
    Set<String> deals = recordTypeNames(Opportunity.SObjectType);
    for (
      String key : new List<String>{
        LOBA_AC_Config.RECORD_TYPES,
        LOBA_AC_Config.QUOTE_RECORD_TYPES
      }
    ) {
      checkValues(
        found,
        key,
        LOBA_AC_Config.getList(key),
        deals,
        'tipo de registo de oportunidade'
      );
    }
    checkValues(
      found,
      LOBA_AC_Config.CONTACT_RECORD_TYPE,
      LOBA_AC_Config.getList(LOBA_AC_Config.CONTACT_RECORD_TYPE),
      recordTypeNames(Contact.SObjectType),
      'tipo de registo de contacto'
    );
  }

  /** The names and the DeveloperNames of an object's record types: the config accepts either. */
  private static Set<String> recordTypeNames(Schema.SObjectType type) {
    Set<String> names = new Set<String>();
    for (Schema.RecordTypeInfo info : type.getDescribe().getRecordTypeInfos()) {
      names.add(info.getName());
      names.add(info.getDeveloperName());
    }
    return names;
  }

  // ─── The switch, the page, the Business Hours ───

  /** A switch holds sim or não: anything else is read as off, which is not what the person who typed it meant. */
  private static void checkSwitch(List<String> found) {
    String value = LOBA_AC_Config.get(LOBA_AC_Config.REHEARSAL);
    if (
      String.isBlank(value) ||
      LOBA_AC_Config.isOn(LOBA_AC_Config.REHEARSAL) ||
      OFF_VALUES.contains(LOBA_AC_Pesquisa.plain(value).trim())
    ) {
      return;
    }
    found.add(
      LOBA_AC_Config.REHEARSAL +
        ': «' +
        value +
        '» não é sim nem não; a previsão com ensaio fica desligada.'
    );
  }

  /** The switches, the number and the time zone of the deleting action (labels: the newer sentences). */
  private static void checkDeleteSettings(List<String> found) {
    for (
      String key : new List<String>{
        LOBA_AC_Config.CAPABILITY_DELETE_ACTIVITY,
        LOBA_AC_Config.DELETE_MEETING_WITH_GUESTS
      }
    ) {
      String value = LOBA_AC_Config.get(key);
      if (
        String.isNotBlank(value) &&
        !LOBA_AC_Config.isOn(key) &&
        !OFF_VALUES.contains(LOBA_AC_Pesquisa.plain(value).trim())
      ) {
        found.add(
          String.format(
            System.Label.LOBA_AC_Verificar_InterrutorInvalido,
            new List<String>{ key, value }
          )
        );
      }
    }
    String days = LOBA_AC_Config.get(LOBA_AC_Config.DELETE_WINDOW_DAYS);
    if (
      String.isNotBlank(days) &&
      LOBA_AC_Config.getPositiveInteger(LOBA_AC_Config.DELETE_WINDOW_DAYS, -1) <
      0
    ) {
      found.add(
        String.format(
          System.Label.LOBA_AC_Verificar_JanelaInvalida,
          new List<String>{
            LOBA_AC_Config.DELETE_WINDOW_DAYS,
            days,
            String.valueOf(LOBA_AC_Config.DELETE_WINDOW_DEFAULT)
          }
        )
      );
    }
    String zone = LOBA_AC_Config.get(LOBA_AC_Config.TIME_ZONE);
    if (String.isNotBlank(zone) && !LOBA_AC_DataHora.isValidZone(zone.trim())) {
      found.add(
        String.format(
          System.Label.LOBA_AC_Verificar_FusoInvalido,
          new List<String>{ LOBA_AC_Config.TIME_ZONE, zone }
        )
      );
    }
  }

  private static void checkPage(List<String> found) {
    String name = LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_PDF_PAGE);
    if (String.isBlank(name)) {
      return;
    }
    String pageName = name.trim();
    // Setup metadata, the same for everyone: read in system mode (see the class header).
    List<ApexPage> pages = [
      SELECT Id
      FROM ApexPage
      WHERE Name = :pageName AND NamespacePrefix = NULL
      WITH SYSTEM_MODE
      LIMIT 1
    ];
    if (pages.isEmpty()) {
      found.add(
        LOBA_AC_Config.QUOTE_PDF_PAGE +
          ': «' +
          name +
          '» não é uma página Visualforce desta organização; o PDF da proposta não se geraria.'
      );
    }
  }

  private static void checkBusinessHours(List<String> found) {
    String name = LOBA_AC_Config.get(LOBA_AC_Config.BUSINESS_HOURS);
    if (String.isBlank(name)) {
      return; // Blank: the org's default Business Hours.
    }
    String hoursName = name.trim();
    List<BusinessHours> rows = [
      SELECT Id
      FROM BusinessHours
      WHERE Name = :hoursName AND IsActive = TRUE
      WITH SYSTEM_MODE
      LIMIT 1
    ];
    if (rows.isEmpty()) {
      found.add(
        LOBA_AC_Config.BUSINESS_HOURS +
          ': não há um Horário de expediente ativo chamado «' +
          name +
          '»; os feriados e as horas de trabalho não seriam reconhecidos.'
      );
    }
  }

  // ─── Prompt templates ───

  /**
   * Each active registered prompt template must say when to use it, and each input line it has must read
   * Name=description (a template with no inputs has no lines, and that is fine). Whether
   * the template exists in the org is not checked here (the platform has no cheap way to ask): see modelos-prompt.md.
   */
  private static void checkPromptTemplates(List<String> found) {
    for (
      LOBA_AC_ModelosPromptRegisto.Modelo model : LOBA_AC_ModelosPromptRegisto.ativos()
    ) {
      List<String> who = new List<String>{ model.chave };
      if (String.isBlank(model.quando)) {
        found.add(
          String.format(System.Label.LOBA_AC_Modelos_VerSemQuando, who)
        );
      }
      for (String line : model.linhasInvalidas) {
        found.add(
          String.format(
            System.Label.LOBA_AC_Modelos_VerLinha,
            new List<String>{ model.chave, line }
          )
        );
      }
    }
  }

  // ─── Schema helpers ───

  /** The active values (API values) of a picklist field. */
  private static Set<String> values(Schema.SObjectField field) {
    Set<String> result = new Set<String>();
    for (Schema.PicklistEntry entry : field.getDescribe().getPicklistValues()) {
      if (entry.isActive()) {
        result.add(entry.getValue());
      }
    }
    return result;
  }
}
