/**
 * Days until an establishment's next high season, from its high-season months (LOBA_Meses_Epoca_Alta__c,
 * values of the LOBA_Meses value set). Used by the context service for the "Época alta a chegar" risk signal.
 *
 * @example
 * Integer days = LOBA_PR_HighSeason.daysUntil('Junho;Julho;Agosto', Date.today());
 * Clone of LOBA_HighSeason (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_HighSeason {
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

  private LOBA_PR_HighSeason() {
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
    if (today == null) {
      return null;
    }
    Set<Integer> seasonMonths = monthNumbers(months);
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

  /**
   * Value of the account field LOBA_Dias_Ate_Epoca__c: 0 inside the high season, else the days to its next start.
   * @param months LOBA_Meses_Epoca_Alta__c value
   * @param today Reference day
   * @return Days; null when there are no high-season months or all twelve are
   */
  public static Integer daysToSeasonField(String months, Date today) {
    Set<Integer> seasonMonths = monthNumbers(months);
    if (
      today == null ||
      seasonMonths.isEmpty() ||
      seasonMonths.size() == MONTH_NAMES.size()
    ) {
      return null;
    }
    return isInSeason(months, today) ? 0 : daysUntil(months, today);
  }

  /**
   * Whether a day falls in the high season.
   * @param months LOBA_Meses_Epoca_Alta__c value, e.g. "Junho;Julho;Agosto"
   * @param day Day to check
   * @return True inside the high season; false outside it, without months or without a day
   */
  public static Boolean isInSeason(String months, Date day) {
    return day != null && monthNumbers(months).contains(day.month());
  }

  /** Month numbers (1-12) of a LOBA_Meses value; empty when blank. */
  private static Set<Integer> monthNumbers(String months) {
    Set<Integer> numbers = new Set<Integer>();
    if (String.isBlank(months)) {
      return numbers;
    }
    for (String month : months.split(';')) {
      Integer index = MONTH_NAMES.indexOf(month.trim());
      if (index >= 0) {
        numbers.add(index + 1);
      }
    }
    return numbers;
  }
}
