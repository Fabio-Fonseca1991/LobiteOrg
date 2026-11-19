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
    checkBusinessHours(found);
    checkTimeZone(found);
    return found;
  }

  private static void checkEach(
    List<String> found,
    String key,
    Set<String> configured,
    Set<String> existing,
    String what
  ) {
    for (String value : configured) {
      if (!existing.contains(value)) {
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
