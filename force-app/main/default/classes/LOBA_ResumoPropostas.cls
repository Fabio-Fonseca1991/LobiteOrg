/**
 * The denied-quote summaries (Passo 7): on each deal, one line per denied quote; on its establishment, how many, their
 * value and the lines of all its deals. Versions replaced by a newer one are left out; newest first, at most 10 lines.
 * Opportunity → Quote has standard roll-ups for the numbers; Account → Quote has none, so these are written here.
 *
 * Without sharing, by design: the summaries are derived from every quote of the establishment and written as system
 * (reps read them, never edit them). Records another rule refuses are skipped (non-atomic), so a quote save never
 * fails because of an old deal.
 */
public without sharing class LOBA_ResumoPropostas {
  public static final Integer MAX_LINES = 10;
  private static final String STATUS_DENIED = LOBA_QuoteStatus.DENIED;

  /**
   * Recomputes the summaries of these deals and their establishments.
   * @param opportunityIds Deals whose quotes changed
   */
  public static Boolean refresh(Set<Id> opportunityIds) {
    opportunityIds = opportunityIds == null
      ? new Set<Id>()
      : opportunityIds.clone();
    opportunityIds.remove(null);
    if (opportunityIds.isEmpty()) {
      return true;
    }
    Set<Id> accountIds = new Set<Id>();
    for (Opportunity deal : [
      SELECT AccountId
      FROM Opportunity
      WHERE Id IN :opportunityIds
      WITH SYSTEM_MODE
    ]) {
      if (deal.AccountId != null) {
        accountIds.add(deal.AccountId);
      }
    }
    return refresh(opportunityIds, accountIds);
  }

  /** Recomputes only account-derived fields; used for a reviewed, administrator-authorized recovery. */
  public static Boolean refreshAccounts(Set<Id> accountIds) {
    accountIds = accountIds == null ? new Set<Id>() : accountIds.clone();
    accountIds.remove(null);
    return refresh(new Set<Id>(), accountIds);
  }

  private static Boolean refresh(Set<Id> opportunityIds, Set<Id> accountIds) {
    Map<Id, List<String>> linesByDeal = new Map<Id, List<String>>();
    Map<Id, List<String>> linesByAccount = new Map<Id, List<String>>();
    Map<Id, Integer> countByAccount = new Map<Id, Integer>();
    Map<Id, Decimal> valueByAccount = new Map<Id, Decimal>();
    for (Quote denied : [
      SELECT
        QuoteNumber,
        TotalPrice,
        CreatedDate,
        OpportunityId,
        Opportunity.AccountId,
        LOBA_Data_Resposta__c,
        LOBA_Motivo_Recusa__c,
        LOBA_Palavras_Cliente__c
      FROM Quote
      WHERE
        Opportunity.AccountId IN :accountIds
        AND Status = :STATUS_DENIED
        AND LOBA_Substituida__c = FALSE
      WITH SYSTEM_MODE
      ORDER BY LOBA_Data_Resposta__c DESC NULLS LAST, CreatedDate DESC
    ]) {
      String line = line(denied);
      Id accountId = denied.Opportunity.AccountId;
      add(linesByDeal, denied.OpportunityId, line);
      add(linesByAccount, accountId, line);
      countByAccount.put(accountId, (countByAccount.get(accountId) ?? 0) + 1);
      valueByAccount.put(
        accountId,
        (valueByAccount.get(accountId) ?? 0) + (denied.TotalPrice ?? 0)
      );
    }
    List<Opportunity> deals = new List<Opportunity>();
    for (Id dealId : opportunityIds) {
      deals.add(
        new Opportunity(
          Id = dealId,
          LOBA_Resumo_Recusas__c = text(linesByDeal.get(dealId))
        )
      );
    }
    List<Account> accounts = new List<Account>();
    for (Id accountId : accountIds) {
      accounts.add(
        new Account(
          Id = accountId,
          LOBA_Propostas_Recusadas__c = countByAccount.get(accountId) ?? 0,
          LOBA_Valor_Recusado__c = valueByAccount.get(accountId) ?? 0,
          LOBA_Resumo_Recusas__c = text(linesByAccount.get(accountId))
        )
      );
    }
    Boolean dealsSaved = LOBA_FalhasTecnicas.verificarResultados(
      LOBA_FalhasTecnicas.PROPOSTAS_OPORTUNIDADE,
      deals,
      Database.update(deals, false, AccessLevel.SYSTEM_MODE)
    );
    Boolean accountsSaved = LOBA_FalhasTecnicas.verificarResultados(
      LOBA_FalhasTecnicas.PROPOSTAS_CONTA,
      accounts,
      Database.update(accounts, false, AccessLevel.SYSTEM_MODE)
    );
    return dealsSaved && accountsSaved;
  }

  /** «nº 00000045 · 18/03/2026 · 23 700 € · Projeto adiado · «(simulado) …»» */
  private static String line(Quote denied) {
    List<String> parts = new List<String>{
      'nº ' + denied.QuoteNumber,
      LOBA_OpportunityContextFormatter.formatDate(
        denied.LOBA_Data_Resposta__c ?? denied.CreatedDate.date()
      ),
      LOBA_OpportunityContextFormatter.formatMoney(denied.TotalPrice ?? 0)
    };
    if (denied.LOBA_Motivo_Recusa__c != null) {
      parts.add(
        LOBA_PicklistLabels.labelOf(
          Quote.LOBA_Motivo_Recusa__c,
          denied.LOBA_Motivo_Recusa__c
        )
      );
    }
    if (String.isNotBlank(denied.LOBA_Palavras_Cliente__c)) {
      parts.add('«' + denied.LOBA_Palavras_Cliente__c + '»');
    }
    return String.join(parts, ' · ');
  }

  private static void add(Map<Id, List<String>> byId, Id key, String line) {
    List<String> lines = byId.get(key) ?? new List<String>();
    if (lines.size() < MAX_LINES) {
      lines.add(line);
    }
    byId.put(key, lines);
  }

  private static String text(List<String> lines) {
    return lines == null || lines.isEmpty() ? null : String.join(lines, '\n');
  }
}
