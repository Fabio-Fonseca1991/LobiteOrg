/**
 * What an opportunity context is missing (roadmap 1.5), in pt-PT, so the agents say "sem dados" instead of
 * guessing: account profile, the fields its record type needs, the decision-maker, activity, a proposal once the
 * deal has reached that stage, and similar closed deals.
 *
 * @example
 * List<String> missing = LOBA_OpportunityContextGaps.listMissing(context); // e.g. ["decisor", "proposta"]
 */
public with sharing class LOBA_OpportunityContextGaps {
  private static String RT_REPLACEMENT {
    get {
      return LOBA_Config.replacementRecordType();
    }
  }
  private static String RT_PROJECT {
    get {
      return LOBA_Config.projectRecordType();
    }
  }
  private static String RT_CONTRACT {
    get {
      return LOBA_Config.contractRecordType();
    }
  }
  /** Stages at which the deal must already have a proposal (Quote). */
  private static Set<String> PROPOSAL_STAGES {
    get {
      return LOBA_Config.proposalStages();
    }
  }

  private LOBA_OpportunityContextGaps() {
    // Static methods only.
  }

  /**
   * Lists what is missing from a context.
   * @param context A built opportunity context
   * @return Missing facts in pt-PT; empty when nothing is missing
   */
  public static List<String> listMissing(LOBA_OpportunityContext context) {
    List<String> missing = new List<String>();
    if (context.accountId == null) {
      missing.add('conta');
    } else {
      addIfMissing(missing, context.accountProfile, 'perfil da conta');
      addIfMissing(missing, context.accountPotential, 'potencial da conta');
    }
    addIfMissing(missing, context.amount, 'valor');
    if (context.recordTypeName == RT_REPLACEMENT) {
      addIfMissing(missing, context.clientBudget, 'orçamento indicado');
      addIfMissing(
        missing,
        context.equipmentToReplace,
        'equipamento a substituir'
      );
      addIfMissing(missing, context.equipmentFamily, 'família do equipamento');
    } else if (context.recordTypeName == RT_PROJECT) {
      addIfMissing(missing, context.clientBudget, 'orçamento indicado');
      addIfMissing(missing, context.openingDate, 'data de abertura');
      addIfMissing(missing, context.energy, 'energia');
      addIfMissing(
        missing,
        context.plannedMealsPerDay,
        'refeições por dia previstas'
      );
    } else if (context.recordTypeName == RT_CONTRACT) {
      addIfMissing(missing, context.contractType, 'tipo de contrato');
      addIfMissing(
        missing,
        context.currentContractEnd,
        'fim do contrato atual'
      );
    }
    if (context.decisionMaker == null) {
      missing.add('decisor');
    } else {
      addIfMissing(
        missing,
        context.decisionMaker.preferredChannel,
        'canal preferido do decisor'
      );
    }
    addIfMissing(missing, context.lastActivityDate, 'atividades');
    if (context.proposal == null && PROPOSAL_STAGES.contains(context.stage)) {
      missing.add('proposta');
    }
    if (context.similarDeals == null || context.similarDeals.closedCount == 0) {
      missing.add('oportunidades semelhantes fechadas');
    }
    return missing;
  }

  private static void addIfMissing(
    List<String> missing,
    Object value,
    String label
  ) {
    if (
      value == null ||
      (value instanceof String && String.isBlank((String) value))
    ) {
      missing.add(label);
    }
  }
}
