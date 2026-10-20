/**
 * What "LOBA Resumo da conta" (LOBA_ResumoConta) reads in one call: the accounts, their establishments, open deals
 * with probability and risk, last interactions and purchases in the last 12 months. User mode, through
 * LOBA_AgentSelector.
 */
public with sharing class LOBA_ResumoContaFactos {
  private static final Integer WINDOW_DAYS = 365;

  public List<Account> accounts;
  public Map<Id, List<Account>> childrenByParent = new Map<Id, List<Account>>();
  public Map<Id, List<Id>> openDealIdsByAccount = new Map<Id, List<Id>>();
  public Map<Id, String> dealLineById = new Map<Id, String>();
  public Map<Id, Opportunity> dealCardById = new Map<Id, Opportunity>();
  public Map<Id, Date> lastInteractionByAccount;
  public Map<Id, List<Opportunity>> wonByAccount = new Map<Id, List<Opportunity>>();

  /**
   * Loads everything for these accounts.
   * @param accountIds The accounts asked about
   * @param today Today
   */
  public LOBA_ResumoContaFactos(Set<Id> accountIds, Date today) {
    accounts = LOBA_AgentSelector.selectAccounts(accountIds);
    Set<Id> scope = new Set<Id>(accountIds);
    for (Account child : LOBA_AgentSelector.selectChildAccounts(accountIds)) {
      if (!childrenByParent.containsKey(child.ParentId)) {
        childrenByParent.put(child.ParentId, new List<Account>());
      }
      childrenByParent.get(child.ParentId).add(child);
      scope.add(child.Id);
    }
    loadDeals(scope);
    lastInteractionByAccount = LOBA_AgentSelector.selectLastInteractionDates(
      scope,
      today
    );
    for (
      Opportunity won : LOBA_AgentSelector.selectWonSince(
        scope,
        today.addDays(-WINDOW_DAYS)
      )
    ) {
      if (!wonByAccount.containsKey(won.AccountId)) {
        wonByAccount.put(won.AccountId, new List<Opportunity>());
      }
      wonByAccount.get(won.AccountId).add(won);
    }
  }

  private void loadDeals(Set<Id> scope) {
    Set<Id> dealIds = new Set<Id>();
    for (Opportunity open : LOBA_AgentSelector.selectOpenOpportunities(scope)) {
      if (!openDealIdsByAccount.containsKey(open.AccountId)) {
        openDealIdsByAccount.put(open.AccountId, new List<Id>());
      }
      openDealIdsByAccount.get(open.AccountId).add(open.Id);
      dealIds.add(open.Id);
    }
    if (dealIds.isEmpty()) {
      return;
    }
    LOBA_RiskRules rules = LOBA_RiskRules.load();
    Map<String, Decimal> stages = LOBA_Probabilidade.stageProbabilities();
    for (
      LOBA_OpportunityContext context : LOBA_OpportunityContextService.getContexts(
          dealIds
        )
        .values()
    ) {
      LOBA_RiskScoringService.Result risk = LOBA_RiskScoringService.score(
        context,
        rules
      );
      dealCardById.put(
        context.opportunityId,
        LOBA_Cartoes.opportunity(context)
      );
      dealLineById.put(
        context.opportunityId,
        LOBA_ResumoContaTexto.joined(
          new List<String>{
            context.name,
            context.stage,
            LOBA_OpportunityContextFormatter.formatMoney(context.amount),
            'prob. ' +
            LOBA_Probabilidade.estimate(context, risk, stages).percent +
            ' %',
            'risco ' +
            LOBA_PicklistLabels.labelOf(
              Opportunity.LOBA_Risco_Nivel__c,
              risk.level
            ) +
            ' ' +
            risk.score
          }
        )
      );
    }
  }
}
