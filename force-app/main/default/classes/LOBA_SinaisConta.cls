/**
 * Signals that an record may be ready to buy (Passo 6, the "Alto potencial" and "Momento relevante" of the
 * Agente Comercial flow): its assistance contract ends soon, its high season or a works window is coming, its
 * kitchen is old, it has financial support with a deadline, or it stopped buying. Pure rules, no queries; the
 * phrases are in pt-PT and always in the same order.
 *
 * @example
 * List<String> signals = LOBA_SinaisConta.signals(record, Date.today());
 */
public with sharing class LOBA_SinaisConta {
  public static final Integer CONTRACT_DAYS = 90;
  public static final Integer HIGH_SEASON_DAYS = 120;
  public static final Integer WORKS_DAYS = 60;
  public static final Integer RENOVATION_YEARS = 10;
  public static final Integer SUPPORT_DAYS = 90;
  public static final Integer NO_PURCHASE_MONTHS = 18;

  private static final String NO_SUPPORT = 'Nenhum';
  private static String CLIENT {
    get {
      return LOBA_Config.clientType();
    }
  }
  private static final String EX_CLIENT = 'Ex-cliente';

  private LOBA_SinaisConta() {
    // Static methods only.
  }

  /**
   * The signals of one record.
   * @param record Account with LOBA_Fim_Contrato_Assistencia__c, LOBA_Meses_Epoca_Alta__c, LOBA_Meses_Fechado__c,
   *        LOBA_Ano_Ultima_Remodelacao__c, LOBA_Apoio_Financeiro__c, LOBA_Prazo_Apoio__c (also read from the
   *        Parent), Type and LOBA_Ultima_Encomenda__c
   * @param today Reference day
   * @return Signals in pt-PT; empty when there are none
   */
  public static List<String> signals(Account record, Date today) {
    List<String> result = new List<String>();
    addContractEnd(result, record.LOBA_Fim_Contrato_Assistencia__c, today);
    Integer daysToSeason = LOBA_HighSeason.daysUntil(
      record.LOBA_Meses_Epoca_Alta__c,
      today
    );
    if (daysToSeason != null && daysToSeason <= HIGH_SEASON_DAYS) {
      result.add('época alta começa daqui a ' + days(daysToSeason));
    }
    addWorksWindow(result, record.LOBA_Meses_Fechado__c, today);
    Decimal renovated = record.LOBA_Ano_Ultima_Remodelacao__c;
    if (renovated != null && today.year() - renovated >= RENOVATION_YEARS) {
      result.add(
        'cozinha remodelada em ' +
          renovated.intValue() +
          ', há ' +
          (today.year() - renovated.intValue()) +
          ' anos'
      );
    }
    addFinancialSupport(result, record, today);
    addClientStatus(result, record, today);
    return result;
  }

  private static void addContractEnd(
    List<String> result,
    Date contractEnd,
    Date today
  ) {
    if (
      contractEnd == null ||
      contractEnd < today ||
      today.daysBetween(contractEnd) > CONTRACT_DAYS
    ) {
      return;
    }
    result.add(
      'contrato de assistência acaba a ' +
        LOBA_OpportunityContextFormatter.formatDate(contractEnd) +
        ' (daqui a ' +
        days(today.daysBetween(contractEnd)) +
        ')'
    );
  }

  private static void addWorksWindow(
    List<String> result,
    String closedMonths,
    Date today
  ) {
    if (String.isBlank(closedMonths)) {
      return;
    }
    if (LOBA_HighSeason.isInSeason(closedMonths, today)) {
      result.add('está fechado agora: janela de obras');
      return;
    }
    Integer daysToClose = LOBA_HighSeason.daysUntil(closedMonths, today);
    if (daysToClose != null && daysToClose <= WORKS_DAYS) {
      result.add('fecha daqui a ' + days(daysToClose) + ': janela de obras');
    }
  }

  /** The establishment's own support, else its group's (support is often decided by the Conta-mãe). */
  private static void addFinancialSupport(
    List<String> result,
    Account record,
    Date today
  ) {
    String support = record.LOBA_Apoio_Financeiro__c;
    Date deadline = record.LOBA_Prazo_Apoio__c;
    if (
      (String.isBlank(support) || support == NO_SUPPORT) &&
      record.Parent != null
    ) {
      support = record.Parent.LOBA_Apoio_Financeiro__c;
      deadline = record.Parent.LOBA_Prazo_Apoio__c;
    }
    if (
      String.isBlank(support) ||
      support == NO_SUPPORT ||
      deadline == null ||
      deadline < today ||
      today.daysBetween(deadline) > SUPPORT_DAYS
    ) {
      return;
    }
    result.add(
      'apoio financeiro ' +
        LOBA_PicklistLabels.labelOf(Account.LOBA_Apoio_Financeiro__c, support) +
        ' com prazo a ' +
        LOBA_OpportunityContextFormatter.formatDate(deadline) +
        ' (daqui a ' +
        days(today.daysBetween(deadline)) +
        ')'
    );
  }

  private static void addClientStatus(
    List<String> result,
    Account record,
    Date today
  ) {
    if (record.Type == EX_CLIENT) {
      result.add('ex-cliente');
      return;
    }
    Date lastOrder = record.LOBA_Ultima_Encomenda__c;
    if (record.Type != CLIENT || lastOrder == null) {
      return;
    }
    Integer months = lastOrder.monthsBetween(today);
    if (lastOrder.addMonths(months) > today) {
      months--;
    }
    if (months >= NO_PURCHASE_MONTHS) {
      result.add('sem compras há ' + months + ' meses');
    }
  }

  private static String days(Integer count) {
    return count == 1 ? '1 dia' : count + ' dias';
  }
}
