/**
 * Gathers everything the LOBA agents need about one or many opportunities (roadmap 1.5): the opportunity and
 * its account, recent activity, the decision-maker and their last emails, the proposal (Quote), the account's
 * purchases and how similar deals closed in the last 12 months (LOBA_PR_SimilarDeals), plus what is missing
 * (LOBA_PR_OpportunityContextGaps). Read-only: it never writes a record.
 *
 * Both agents and the Fase 2 risk engine use it, so every number is computed once and the same way; prompts
 * only read the result. Queries run in user mode (LOBA_PR_OpportunityContextSelector), so the context only holds
 * what the running user may see. The bulk method runs a fixed number of queries for any number of
 * opportunities.
 *
 * @example
 * LOBA_PR_OpportunityContext context = LOBA_PR_OpportunityContextService.getContext(opportunityId);
 * String promptText = LOBA_PR_OpportunityContextService.getContextText(opportunityId);
 * Map<Id, LOBA_PR_OpportunityContext> contexts = LOBA_PR_OpportunityContextService.getContexts(openOpportunityIds);
 * Clone of LOBA_OpportunityContextService (Quotation Manager v28), 2026-11-18.
 * Kept for fidelity: as in the original, no tool of the proposals agent calls it and, in the clone, only its two
 * tests do (LOBA_PR_OpportunityContextServiceTest, LOBA_PR_OpportunityContextProposalTest). The clone's tools reach
 * LOBA_PR_OpportunityContextSelector and LOBA_PR_SimilarDeals through LOBA_PR_PropostaResumo and
 * LOBA_PR_AceitacaoPropostas; LOBA_PR_OpportunityContextGaps is used only from here.
 */
public with sharing class LOBA_PR_OpportunityContextService {
  // ─── Constants ───────────────────────────────────────────────────────

  @TestVisible
  private static final Integer WINDOW_DAYS = 365;
  @TestVisible
  private static final Integer MAX_PURCHASES = 5;
  private static final Integer LAST_EMAILS = 2;
  private static final String ROLE_DECISION_MAKER = 'Decisor';
  private static final String SUBTYPE_EMAIL = 'Email';
  private static final String REPLACED = ', substituída';
  private static final String ERROR_NO_ID = 'Indica a oportunidade.';
  private static final String ERROR_NOT_FOUND = 'Oportunidade não encontrada ou sem acesso: ';
  private static final String ERROR_QUERY = 'Não foi possível ler os dados da oportunidade: ';

  // ─── Public API ──────────────────────────────────────────────────────

  /**
   * Builds the context of one opportunity.
   * @param opportunityId Opportunity Id
   * @return The context
   * @throws ContextException when the Id is null, the opportunity doesn't exist or the user can't see it
   * @example
   * LOBA_PR_OpportunityContext context = LOBA_PR_OpportunityContextService.getContext(opportunityId);
   */
  public static LOBA_PR_OpportunityContext getContext(Id opportunityId) {
    if (opportunityId == null) {
      throw new ContextException(ERROR_NO_ID);
    }
    LOBA_PR_OpportunityContext context = getContexts(
        new Set<Id>{ opportunityId }
      )
      .get(opportunityId);
    if (context == null) {
      throw new ContextException(ERROR_NOT_FOUND + opportunityId);
    }
    return context;
  }

  /**
   * Builds the context of one opportunity as the compact pt-PT text the prompt templates read.
   * @param opportunityId Opportunity Id
   * @return The context text, one block per line
   * @throws ContextException when the Id is null, the opportunity doesn't exist or the user can't see it
   */
  public static String getContextText(Id opportunityId) {
    return LOBA_PR_OpportunityContextFormatter.format(
      getContext(opportunityId)
    );
  }

  /**
   * Builds the contexts of many opportunities with a fixed number of queries.
   * @param opportunityIds Opportunity Ids; nulls are ignored
   * @return Context by opportunity Id, for the opportunities the user can see (empty for empty input)
   * @throws ContextException when the data can't be read in user mode
   */
  public static Map<Id, LOBA_PR_OpportunityContext> getContexts(
    Set<Id> opportunityIds
  ) {
    Map<Id, LOBA_PR_OpportunityContext> contextsById = new Map<Id, LOBA_PR_OpportunityContext>();
    Set<Id> ids = new Set<Id>();
    if (opportunityIds != null) {
      ids.addAll(opportunityIds);
      ids.remove(null);
    }
    if (ids.isEmpty()) {
      return contextsById;
    }
    Date today = Date.today();
    RelatedData data = loadRelatedData(ids, today);
    for (Opportunity record : data.opportunities) {
      contextsById.put(record.Id, buildContext(record, data, today));
    }
    return contextsById;
  }

  // ─── Loading ─────────────────────────────────────────────────────────

  private static RelatedData loadRelatedData(Set<Id> ids, Date today) {
    RelatedData data = new RelatedData();
    Date windowStart = today.addDays(-WINDOW_DAYS);
    try {
      data.opportunities = LOBA_PR_OpportunityContextSelector.selectOpportunities(
        ids
      );
      if (data.opportunities.isEmpty()) {
        return data;
      }
      Set<Id> accountIds = new Set<Id>();
      Set<Id> recordTypeIds = new Set<Id>();
      for (Opportunity record : data.opportunities) {
        accountIds.add(record.AccountId);
        recordTypeIds.add(record.RecordTypeId);
      }
      accountIds.remove(null);
      recordTypeIds.remove(null);
      groupDecisionMakers(
        data,
        LOBA_PR_OpportunityContextSelector.selectContactRoles(
          ids,
          ROLE_DECISION_MAKER
        )
      );
      groupTasks(
        data,
        LOBA_PR_OpportunityContextSelector.selectCompletedTasks(ids, today)
      );
      groupEvents(
        data,
        LOBA_PR_OpportunityContextSelector.selectPastEvents(ids, today)
      );
      groupWon(
        data,
        LOBA_PR_OpportunityContextSelector.selectWonOpportunities(
          accountIds,
          ids,
          windowStart,
          today
        )
      );
      groupQuotes(data, LOBA_PR_OpportunityContextSelector.selectQuotes(ids));
      data.similar = new LOBA_PR_SimilarDeals(
        LOBA_PR_OpportunityContextSelector.selectClosedOpportunities(
          recordTypeIds,
          ids,
          windowStart,
          today
        )
      );
    } catch (QueryException e) {
      throw new ContextException(ERROR_QUERY + e.getMessage(), e);
    }
    return data;
  }

  private static void groupDecisionMakers(
    RelatedData data,
    List<OpportunityContactRole> roles
  ) {
    for (OpportunityContactRole role : roles) {
      if (!data.decisionMakerByOpportunityId.containsKey(role.OpportunityId)) {
        data.decisionMakerByOpportunityId.put(role.OpportunityId, role);
      }
    }
  }

  private static void groupTasks(RelatedData data, List<Task> tasks) {
    for (Task activity : tasks) {
      if (!data.tasksByOpportunityId.containsKey(activity.WhatId)) {
        data.tasksByOpportunityId.put(activity.WhatId, new List<Task>());
      }
      data.tasksByOpportunityId.get(activity.WhatId).add(activity);
    }
  }

  private static void groupEvents(RelatedData data, List<Event> meetings) {
    for (Event meeting : meetings) {
      if (!data.lastEventDateByOpportunityId.containsKey(meeting.WhatId)) {
        data.lastEventDateByOpportunityId.put(
          meeting.WhatId,
          meeting.ActivityDate
        );
      }
    }
  }

  private static void groupWon(RelatedData data, List<Opportunity> wonDeals) {
    for (Opportunity won : wonDeals) {
      if (!data.wonByAccountId.containsKey(won.AccountId)) {
        data.wonByAccountId.put(won.AccountId, new List<Opportunity>());
      }
      data.wonByAccountId.get(won.AccountId).add(won);
    }
  }

  private static void groupQuotes(RelatedData data, List<Quote> quotes) {
    for (Quote proposal : quotes) {
      if (!data.quotesByOpportunityId.containsKey(proposal.OpportunityId)) {
        data.quotesByOpportunityId.put(
          proposal.OpportunityId,
          new List<Quote>()
        );
      }
      data.quotesByOpportunityId.get(proposal.OpportunityId).add(proposal);
    }
  }

  // ─── Building ────────────────────────────────────────────────────────

  private static LOBA_PR_OpportunityContext buildContext(
    Opportunity record,
    RelatedData data,
    Date today
  ) {
    LOBA_PR_OpportunityContext context = new LOBA_PR_OpportunityContext();
    List<Task> tasks = data.tasksByOpportunityId.get(record.Id) ??
      new List<Task>();
    setOpportunityFacts(context, record, today);
    setAccountFacts(context, record, today);
    setActivity(
      context,
      record,
      tasks,
      data.lastEventDateByOpportunityId.get(record.Id),
      today
    );
    setDecisionMaker(
      context,
      data.decisionMakerByOpportunityId.get(record.Id),
      tasks
    );
    setPurchases(context, record, data.wonByAccountId.get(record.AccountId));
    setProposal(context, data.quotesByOpportunityId.get(record.Id), today);
    context.similarDeals = data.similar.forOpportunity(record);
    context.missingData = LOBA_PR_OpportunityContextGaps.listMissing(context);
    return context;
  }

  private static void setOpportunityFacts(
    LOBA_PR_OpportunityContext context,
    Opportunity record,
    Date today
  ) {
    context.opportunityId = record.Id;
    context.name = record.Name;
    context.recordTypeName = record.RecordType?.DeveloperName;
    context.recordTypeLabel = record.RecordType?.Name;
    context.stage = LOBA_PR_PicklistLabels.labelOf(
      Opportunity.StageName,
      record.StageName
    );
    context.isClosed = record.IsClosed;
    context.amount = record.Amount;
    context.closeDate = record.CloseDate;
    context.daysToClose = record.CloseDate == null
      ? null
      : today.daysBetween(record.CloseDate);
    context.closeDatePassed =
      !record.IsClosed &&
      record.CloseDate != null &&
      record.CloseDate < today;
    context.clientBudget = record.LOBA_Orcamento_Indicado__c;
    context.competitor = record.LOBA_Concorrente__c;
    context.equipmentToReplace = record.LOBA_Equipamento_Substituir__c;
    context.equipmentFamily = LOBA_PR_PicklistLabels.labelOf(
      Opportunity.LOBA_Familia_Substituir__c,
      record.LOBA_Familia_Substituir__c
    );
    context.openingDate = record.LOBA_Data_Abertura__c;
    context.energy = LOBA_PR_PicklistLabels.labelOf(
      Opportunity.LOBA_Energia__c,
      record.LOBA_Energia__c
    );
    context.plannedMealsPerDay = record.LOBA_Refeicoes_Dia_Previstas__c;
    context.serviceTypes = LOBA_PR_PicklistLabels.labelsOf(
      Opportunity.LOBA_Tipo_Servico__c,
      record.LOBA_Tipo_Servico__c
    );
    context.availablePowerKw = record.LOBA_Potencia_Disponivel_kW__c;
    context.kitchenAreaM2 = record.LOBA_Area_Cozinha_m2__c;
    context.contractType = LOBA_PR_PicklistLabels.labelOf(
      Opportunity.LOBA_Tipo_Contrato__c,
      record.LOBA_Tipo_Contrato__c
    );
    context.currentContractEnd = record.LOBA_Fim_Contrato_Atual__c;
  }

  private static void setAccountFacts(
    LOBA_PR_OpportunityContext context,
    Opportunity record,
    Date today
  ) {
    if (record.AccountId == null) {
      return;
    }
    context.accountId = record.AccountId;
    context.accountName = record.Account?.Name;
    context.accountProfile = record.Account?.LOBA_Perfil__c;
    context.accountPotential = record.Account?.LOBA_Potencial__c;
    context.customerType = LOBA_PR_PicklistLabels.labelOf(
      Account.Type,
      record.Account?.Type
    );
    context.currentCompetitor = record.Account?.LOBA_Fornecedor_Atual__c;
    context.lastOrderDate = record.Account?.LOBA_Ultima_Encomenda__c;
    context.highSeasonMonths = record.Account?.LOBA_Meses_Epoca_Alta__c;
    context.daysToHighSeason = LOBA_PR_HighSeason.daysUntil(
      record.Account?.LOBA_Meses_Epoca_Alta__c,
      today
    );
  }

  private static void setActivity(
    LOBA_PR_OpportunityContext context,
    Opportunity record,
    List<Task> tasks,
    Date lastEventDate,
    Date today
  ) {
    Date lastActivity = tasks.isEmpty() ? null : tasks[0].ActivityDate;
    if (
      lastEventDate != null &&
      (lastActivity == null ||
      lastEventDate > lastActivity)
    ) {
      lastActivity = lastEventDate;
    }
    context.lastActivityDate = lastActivity;
    context.daysSinceLastActivity = lastActivity?.daysBetween(today);
    // Loaded or imported deals have no stage change date: count from creation and say so.
    context.stageSinceCreation = record.LastStageChangeDate == null;
    Datetime stageStart = record.LastStageChangeDate ?? record.CreatedDate;
    context.daysInStage = stageStart?.date().daysBetween(today);
    context.daysSinceCreated = record.CreatedDate?.date().daysBetween(today);
  }

  private static void setDecisionMaker(
    LOBA_PR_OpportunityContext context,
    OpportunityContactRole role,
    List<Task> tasks
  ) {
    if (role == null) {
      return;
    }
    LOBA_PR_OpportunityContext.Person person = new LOBA_PR_OpportunityContext.Person();
    person.contactId = role.ContactId;
    person.name = role.Contact?.Name;
    person.title = role.Contact?.Title;
    person.preferredChannel = LOBA_PR_PicklistLabels.labelOf(
      Contact.LOBA_Canal_Preferido__c,
      role.Contact?.LOBA_Canal_Preferido__c
    );
    context.decisionMaker = person;
    for (Task activity : tasks) {
      if (
        activity.TaskSubtype != SUBTYPE_EMAIL ||
        activity.WhoId != role.ContactId
      ) {
        continue;
      }
      context.lastEmailDates.add(activity.ActivityDate);
      if (activity.LOBA_Email_Aberto__c != true) {
        context.unopenedEmails++;
      }
      if (context.lastEmailDates.size() == LAST_EMAILS) {
        break;
      }
    }
    context.lastEmailsUnopened =
      context.lastEmailDates.size() == LAST_EMAILS &&
      context.unopenedEmails == LAST_EMAILS;
  }

  private static void setPurchases(
    LOBA_PR_OpportunityContext context,
    Opportunity record,
    List<Opportunity> wonDeals
  ) {
    if (wonDeals == null) {
      return;
    }
    context.purchaseCount = wonDeals.size();
    for (Opportunity won : wonDeals) {
      if (context.purchases.size() == MAX_PURCHASES) {
        break;
      }
      context.purchases.add(toPurchase(won, record.LOBA_Familia_Substituir__c));
    }
  }

  private static LOBA_PR_OpportunityContext.Purchase toPurchase(
    Opportunity won,
    String replacementFamily
  ) {
    LOBA_PR_OpportunityContext.Purchase purchase = new LOBA_PR_OpportunityContext.Purchase();
    purchase.opportunityId = won.Id;
    purchase.closeDate = won.CloseDate;
    purchase.recordTypeLabel = won.RecordType?.Name;
    purchase.amount = won.Amount;
    Set<String> familyValues = new Set<String>();
    for (OpportunityLineItem line : won.OpportunityLineItems) {
      String family = line.Product2?.Family;
      if (String.isNotBlank(family) && familyValues.add(family)) {
        purchase.families.add(
          LOBA_PR_PicklistLabels.labelOf(Product2.Family, family)
        );
      }
    }
    purchase.sameFamily =
      replacementFamily != null && familyValues.contains(replacementFamily);
    return purchase;
  }

  /**
   * The synced proposal, else the latest (the selector sorts them that way), skipping versions the Quotation Manager
   * replaced; when every version was replaced, the first one, saying so. Statuses read as in the Quotation Manager.
   */
  private static void setProposal(
    LOBA_PR_OpportunityContext context,
    List<Quote> quotes,
    Date today
  ) {
    if (quotes == null || quotes.isEmpty()) {
      return;
    }
    Quote current = quotes[0];
    for (Quote version : quotes) {
      if (version.LOBA_Substituida__c != true) {
        current = version;
        break;
      }
    }
    LOBA_PR_OpportunityContext.Proposal proposal = new LOBA_PR_OpportunityContext.Proposal();
    proposal.quoteId = current.Id;
    proposal.quoteNumber = current.QuoteNumber;
    proposal.statusValue = current.Status;
    proposal.status =
      (LOBA_PR_PropostaContexto.ESTADO.get(current.Status) ?? current.Status) +
      (current.LOBA_Substituida__c == true ? REPLACED : '');
    proposal.sentDate = proposal.notYetSent()
      ? null
      : current.CreatedDate?.date();
    proposal.expirationDate = current.ExpirationDate;
    proposal.daysToExpiry = current.ExpirationDate == null
      ? null
      : today.daysBetween(current.ExpirationDate);
    proposal.total = current.GrandTotal;
    proposal.synced = current.IsSyncing;
    context.proposal = proposal;
    context.proposalCount = quotes.size();
  }

  // ─── Inner types ─────────────────────────────────────────────────────

  /**
   * Everything loaded for one call, grouped by opportunity or account.
   */
  private class RelatedData {
    List<Opportunity> opportunities = new List<Opportunity>();
    Map<Id, OpportunityContactRole> decisionMakerByOpportunityId = new Map<Id, OpportunityContactRole>();
    Map<Id, List<Task>> tasksByOpportunityId = new Map<Id, List<Task>>();
    Map<Id, Date> lastEventDateByOpportunityId = new Map<Id, Date>();
    Map<Id, List<Opportunity>> wonByAccountId = new Map<Id, List<Opportunity>>();
    Map<Id, List<Quote>> quotesByOpportunityId = new Map<Id, List<Quote>>();
    LOBA_PR_SimilarDeals similar = new LOBA_PR_SimilarDeals(null);
  }

  /**
   * Raised when the context can't be built: no Id, no access, or the data can't be read in user mode.
   */
  public class ContextException extends Exception {
  }
}
