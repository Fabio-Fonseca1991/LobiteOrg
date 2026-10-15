/**
 * Days until an establishment's next high season, from its high-season months (LOBA_Meses_Epoca_Alta__c,
 * values of the LOBA_Meses value set). Used by the context service for the "Época alta a chegar" risk signal.
 *
 * @example
 * Integer days = LOBA_HighSeason.daysUntil('Junho;Julho;Agosto', Date.today());
 */
public with sharing class LOBA_HighSeason {
  /** LOBA_Meses API values, January first. */
  private static final List<String> MONTH_NAMES = new List<String>{
    'Janeiro',
    'Fevereiro',
    'Marco',
    'Abril',
    'Maio',
    'Junho',
    'Julho',
    'Agosto',
    'Setembro',
    'Outubro',
    'Novembro',
    'Dezembro'
  };

  private LOBA_HighSeason() {
    // Static methods only.
  }

  /**
   * Days from today to the first day of the next high season: the next month that is in season and follows
   * a month that is not. Inside a season it counts to the start of the next one.
   * @param months LOBA_Meses_Epoca_Alta__c value, e.g. "Junho;Julho;Agosto"
   * @param today Reference day
   * @return Days, or null when there are no high-season months, all twelve are, or today is null
   */
  public static Integer daysUntil(String months, Date today) {
    if (String.isBlank(months) || today == null) {
      return null;
    }
    Set<Integer> seasonMonths = new Set<Integer>();
    for (String month : months.split(';')) {
      Integer index = MONTH_NAMES.indexOf(month.trim());
      if (index >= 0) {
        seasonMonths.add(index + 1);
      }
    }
    if (seasonMonths.isEmpty() || seasonMonths.size() == MONTH_NAMES.size()) {
      return null;
    }
    Date monthStart = today.toStartOfMonth();
    for (Integer ahead = 1; ahead <= MONTH_NAMES.size(); ahead++) {
      Date seasonStart = monthStart.addMonths(ahead);
      if (
        seasonMonths.contains(seasonStart.month()) &&
        !seasonMonths.contains(seasonStart.addMonths(-1).month())
      ) {
        return today.daysBetween(seasonStart);
      }
    }
    return null;
  }
}
