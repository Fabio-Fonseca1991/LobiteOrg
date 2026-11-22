/**
 * Checks this org's configuration (LOBA_Config) against the org itself and lists what is wrong, in plain pt-PT: a
 * stage, a contact role or an account type that is not a value of its picklist, a Business Hours name that does not
 * exist, a time zone the platform doesn't know. A wrong record never breaks an action (the readers fall back), so
 * without this check it would only show as answers that quietly miss something.
 *
 * Run it after changing the configuration records and before the first demo in a new org:
 *   sf apex run --file scripts/config/verificar.apex
 *
 * @example
 * for (String problem : LOBA_ConfigVerificar.problems()) { System.debug(problem); }
 */
public with sharing class LOBA_ConfigVerificar {
  private LOBA_ConfigVerificar() {
    // Static methods only.
  }

  /**
   * Everything that is wrong with the configuration of this org.
   * @return One sentence per problem; empty when the configuration matches the org
   */
  public static List<String> problems() {
    List<String> found = new List<String>();
    Set<String> stages = values(Opportunity.StageName);
    checkEach(
      found,
      LOBA_Config.KEY_STAGES,
      LOBA_Config.keyStages(),
      stages,
      'fase de oportunidade'
    );
    checkEach(
      found,
      LOBA_Config.PROPOSAL_STAGES,
      LOBA_Config.proposalStages(),
      stages,
      'fase de oportunidade'
    );
    checkEach(
      found,
      LOBA_Config.QUALIFICATION_STAGE,
      new Set<String>{ LOBA_Config.qualificationStage() },
      stages,
      'fase de oportunidade'
    );
    checkEach(
      found,
      LOBA_Config.SURVEY_STAGE,
      new Set<String>{ LOBA_Config.surveyStage() },
      stages,
      'fase de oportunidade'
    );
    checkEach(
      found,
      LOBA_Config.PROPOSAL_STAGE,
      new Set<String>{ LOBA_Config.proposalStage() },
      stages,
      'fase de oportunidade'
    );
    checkEach(
      found,
      LOBA_Config.NEGOTIATION_STAGE,
      new Set<String>{ LOBA_Config.negotiationStage() },
      stages,
      'fase de oportunidade'
    );
    checkEach(
      found,
      LOBA_Config.RENEWAL_STAGE,
      new Set<String>{ LOBA_Config.renewalStage() },
      stages,
      'fase de oportunidade'
    );
    checkEach(
      found,
      LOBA_Config.WON_STAGE,
      new Set<String>{ LOBA_Config.wonStage() },
      stages,
      'fase de oportunidade'
    );
    checkEach(
      found,
      LOBA_Config.LOST_STAGE,
      new Set<String>{ LOBA_Config.lostStage() },
      stages,
      'fase de oportunidade'
    );
    checkEach(
      found,
      LOBA_Config.DECISION_MAKER_ROLE,
      new Set<String>{ LOBA_Config.decisionMakerRole() },
      values(OpportunityContactRole.Role),
      'papel de contacto'
    );
    checkEach(
      found,
      LOBA_Config.CLIENT_TYPE,
      new Set<String>{ LOBA_Config.clientType() },
      values(Account.Type),
      'tipo de conta'
    );
    Set<String> dealTypes = Schema.SObjectType.Opportunity.getRecordTypeInfosByDeveloperName()
      .keySet();
    Set<String> accountTypes = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName()
      .keySet();
    String dealType = 'tipo de registo de oportunidade';
    String accountType = 'tipo de registo de conta';
    checkEach(
      found,
      LOBA_Config.OPPORTUNITY_RECORD_TYPES,
      LOBA_Config.opportunityRecordTypes(),
      dealTypes,
      dealType
    );
    checkEach(
      found,
      LOBA_Config.PROJECT_RECORD_TYPE,
      new Set<String>{ LOBA_Config.projectRecordType() },
      dealTypes,
      dealType
    );
    checkEach(
      found,
      LOBA_Config.REPLACEMENT_RECORD_TYPE,
      new Set<String>{ LOBA_Config.replacementRecordType() },
      dealTypes,
      dealType
    );
    checkEach(
      found,
      LOBA_Config.CONTRACT_RECORD_TYPE,
      new Set<String>{ LOBA_Config.contractRecordType() },
      dealTypes,
      dealType
    );
    checkEach(
      found,
      LOBA_Config.ACCOUNT_RECORD_TYPES,
      LOBA_Config.accountRecordTypes(),
      accountTypes,
      accountType
    );
    checkEach(
      found,
      LOBA_Config.SITE_RECORD_TYPE,
      new Set<String>{ LOBA_Config.siteRecordType() },
      accountTypes,
      accountType
    );
    checkEach(
      found,
      LOBA_Config.GROUP_RECORD_TYPE,
      new Set<String>{ LOBA_Config.groupRecordType() },
      accountTypes,
      accountType
    );
    checkBusinessHours(found);
    checkTimeZone(found);
    checkQuoteWords(found);
    checkStepTexts(found);
    checkCapabilities(found);
    return found;
  }

  /**
   * The quote side: the six statuses the lifecycle runs on exist in the org, the statuses the rep's words point to
   * exist, the refusal reasons are values of the reason picklist and the payment terms are numbers.
   */
  private static void checkQuoteWords(List<String> found) {
    Set<String> statuses = values(Quote.Status);
    for (String status : LOBA_QuoteStatus.path()) {
      if (!statuses.contains(status)) {
        found.add(
          LOBA_QuoteStatus.keyOf(status) +
            ': o estado «' +
            status +
            '» não é um valor ativo de estado de proposta nesta organização; a proposta não pode passar por ele.'
        );
      }
    }
    Map<String, String> none = new Map<String, String>();
    for (
      String key : new List<String>{
        LOBA_Config.ANSWER_WORDS,
        LOBA_Config.STATUS_FILTER_WORDS
      }
    ) {
      checkEach(
        found,
        key,
        new Set<String>(LOBA_Config.mapOf(key, none).values()),
        statuses,
        'estado de proposta'
      );
    }
    Schema.SObjectField reasonField = Schema.SObjectType.Quote.fields.getMap()
      .get('LOBA_Motivo_Recusa__c');
    if (reasonField != null) {
      checkEach(
        found,
        LOBA_Config.REFUSAL_REASONS,
        new Set<String>(
          LOBA_Config.listOf(LOBA_Config.REFUSAL_REASONS, new List<String>())
        ),
        values(reasonField),
        'motivo de recusa'
      );
    }
    for (
      String term : LOBA_Config.listOf(
        LOBA_Config.PAYMENT_TERMS,
        new List<String>()
      )
    ) {
      if (!term.isNumeric()) {
        found.add(
          LOBA_Config.PAYMENT_TERMS +
            ': «' +
            term +
            '» não é um número de dias; o prazo seria ignorado.'
        );
      }
    }
    checkPairs(found, LOBA_Config.ANSWER_WORDS, false);
    checkPairs(found, LOBA_Config.STATUS_FILTER_WORDS, false);
    checkPairs(found, LOBA_Config.NUMBER_WORDS, true);
    if (reasonField != null) {
      checkReasonWords(found, values(reasonField));
    }
  }

  /**
   * The proposal step texts (LOBA_EtapaProposta): two steps with the same text can't be told apart by the rep, and a
   * record for something that is not a step is never read (a text is one value, so there are no continuation keys).
   */
  private static void checkStepTexts(List<String> found) {
    Map<String, String> firstWith = new Map<String, String>();
    for (String code : LOBA_EtapaProposta.codes()) {
      String text = LOBA_EtapaProposta.label(code);
      String folded = LOBA_Config.fold(text);
      if (firstWith.containsKey(folded)) {
        found.add(
          LOBA_EtapaProposta.keyOf(code) +
            ': o texto «' +
            text +
            '» é igual ao do passo ' +
            firstWith.get(folded) +
            '; o comercial não os distinguiria.'
        );
      } else {
        firstWith.put(folded, code);
      }
    }
    Set<String> known = new Set<String>();
    for (String code : LOBA_EtapaProposta.codes()) {
      known.add(LOBA_EtapaProposta.keyOf(code).toLowerCase());
    }
    for (
      String key : LOBA_Config.keysStartingWith(LOBA_EtapaProposta.keyOf(''))
    ) {
      if (!known.contains(key)) {
        found.add(
          key +
          ': não há um passo da proposta com este nome (1 a 7, 8A e 8R); este texto nunca seria lido.'
        );
      }
    }
  }

  /** A capability record that names no capability switches nothing: the part it meant to turn off stays on. */
  private static void checkCapabilities(List<String> found) {
    // Products are proposed from validated needs: with the needs off nothing can be saved to propose them from.
    if (
      !LOBA_Capacidades.isOn(LOBA_Capacidades.NEEDS) &&
      LOBA_Capacidades.isOn(LOBA_Capacidades.PRODUCTS)
    ) {
      found.add(
        LOBA_Capacidades.NEEDS +
          ': com as necessidades desligadas não há necessidades validadas, e sem elas não se propõem produtos; desliga também ' +
          LOBA_Capacidades.PRODUCTS +
          '.'
      );
    }
    for (String name : LOBA_Config.switchKeys()) {
      if (!LOBA_Capacidades.isKnown(name)) {
        found.add(
          name +
            ': não há uma capacidade com este nome (' +
            String.join(LOBA_Capacidades.names(), ', ') +
            '); este registo não desliga nada.'
        );
      }
    }
  }

  /** Every pair of a word map is word=meaning (an empty meaning takes the default word away); numbers mean whole numbers. */
  private static void checkPairs(
    List<String> found,
    String key,
    Boolean numbers
  ) {
    for (String part : (LOBA_Config.joined(key) ?? '').split(';')) {
      if (String.isBlank(part)) {
        continue;
      }
      Integer at = part.indexOf('=');
      String meaning = at < 0 ? '' : part.substring(at + 1).trim();
      if (at < 1 || String.isBlank(part.left(at))) {
        found.add(
          key + ': «' + part.trim() + '» não é um par palavra=significado.'
        );
      } else if (numbers && meaning != '' && !meaning.isNumeric()) {
        found.add(
          key +
            ': «' +
            part.trim() +
            '» o significado tem de ser um número inteiro.'
        );
      }
    }
  }

  /** A record of words for something that is not a refusal reason is never read. */
  private static void checkReasonWords(
    List<String> found,
    Set<String> reasons
  ) {
    Set<String> known = new Set<String>();
    for (String reason : reasons) {
      known.add(
        (LOBA_Config.REASON_WORDS_PREFIX +
          reason.replaceAll('[^A-Za-z0-9]+', '_'))
          .toLowerCase()
      );
    }
    for (
      String key : LOBA_Config.keysStartingWith(LOBA_Config.REASON_WORDS_PREFIX)
    ) {
      Boolean read = false;
      for (String name : known) {
        // The words of a reason, or the continuation of a long list of them (<name>_2).
        if (
          key == name ||
          (key.startsWith(name + '_') &&
          key.removeStart(name + '_').isNumeric())
        ) {
          read = true;
        }
      }
      if (!read) {
        found.add(
          key +
          ': não há um motivo de recusa com este nome; estas palavras nunca seriam lidas.'
        );
      }
    }
  }

  private static void checkEach(
    List<String> found,
    String key,
    Set<String> configured,
    Set<String> existing,
    String what
  ) {
    // Compared without case: the platform matches record type names and picklist values that way too.
    Set<String> known = new Set<String>();
    for (String value : existing) {
      known.add(value.toLowerCase());
    }
    for (String value : configured) {
      if (!known.contains(value.toLowerCase())) {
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

  private static void checkBusinessHours(List<String> found) {
    String name = LOBA_Config.businessHoursName();
    List<BusinessHours> rows = [
      SELECT Id
      FROM BusinessHours
      WHERE Name = :name AND IsActive = TRUE
      WITH SYSTEM_MODE
      LIMIT 1
    ];
    if (rows.isEmpty()) {
      found.add(
        LOBA_Config.BUSINESS_HOURS +
          ': não há um Horário de expediente ativo chamado «' +
          name +
          '»; os feriados não seriam reconhecidos.'
      );
    }
  }

  private static void checkTimeZone(List<String> found) {
    String zone = LOBA_Config.timeZoneId();
    // An id the platform doesn't know comes back as GMT.
    if (TimeZone.getTimeZone(zone).getID() != zone) {
      found.add(
        LOBA_Config.TIME_ZONE +
          ': «' +
          zone +
          '» não é um fuso horário conhecido (exemplo: Europe/Lisbon); as horas seriam lidas em GMT.'
      );
    }
  }

  /** The active values (API names) of a picklist field. */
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
