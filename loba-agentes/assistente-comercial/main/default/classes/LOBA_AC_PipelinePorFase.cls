/**
 * The count and the total of a list of open deals per stage, in the stage picklist's order: the «Por fase» line of
 * "LOBA Listar oportunidades". The agent reads these numbers instead of adding the list's lines up itself (it answered
 * 114 050 € for 117 950 €, review of 2026-11-11).
 */
public with sharing class LOBA_AC_PipelinePorFase {
  private static final String NO_STAGE = 'sem fase';
  private final Map<String, Integer> counts = new Map<String, Integer>();
  private final Map<String, Decimal> totals = new Map<String, Decimal>();

  /**
   * Counts one deal.
   * @param stage The deal's stage
   * @param amount The deal's amount, or null
   */
  public void add(String stage, Decimal amount) {
    String key = stage ?? NO_STAGE;
    counts.put(key, (counts.get(key) ?? 0) + 1);
    totals.put(key, (totals.get(key) ?? 0) + (amount ?? 0));
  }

  /**
   * @return E.g. "Por fase: Qualificação 8 · 93 000 €; Proposta 12 · 117 950 €"
   */
  public String line() {
    List<String> parts = new List<String>();
    Set<String> written = new Set<String>();
    for (
      Schema.PicklistEntry entry : Opportunity.StageName.getDescribe()
        .getPicklistValues()
    ) {
      if (counts.containsKey(entry.getValue())) {
        parts.add(part(entry.getValue()));
        written.add(entry.getValue());
      }
    }
    for (String stage : counts.keySet()) {
      if (!written.contains(stage)) {
        parts.add(part(stage));
      }
    }
    return 'Por fase: ' + String.join(parts, '; ');
  }

  private String part(String stage) {
    // The configured proposal stage is tagged, so the model need not guess which stage holds the proposals.
    String tag = stage == LOBA_AC_Config.get(LOBA_AC_Config.STAGE_PROPOSAL)
      ? ' (fase de proposta)'
      : '';
    return stage +
      tag +
      ' ' +
      counts.get(stage) +
      ' · ' +
      LOBA_AC_OpportunityContextFormatter.formatMoney(totals.get(stage));
  }
}
