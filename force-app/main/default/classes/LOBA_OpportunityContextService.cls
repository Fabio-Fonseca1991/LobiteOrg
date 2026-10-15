/**
 * Gathers everything the LOBA agents need about one or many opportunities (roadmap 1.5): the opportunity and
 * its account, recent activity, the decision-maker and their last emails, the account's purchases and how
 * similar deals closed in the last 12 months. Read-only: it never writes a record.
 *
 * Both agents and the Fase 2 risk engine use it, so every number is computed once and the same way; prompts
 * only read the result. Queries run in user mode (LOBA_OpportunityContextSelector), so the context only holds
 * what the running user may see. The bulk method runs a fixed number of queries for any number of
 * opportunities.
 *
 * "Similar" means the same record type and establishment type (tipo); with fewer than MIN_SIMILAR_DEALS
 * closed it widens to the same categoria, and to the whole record type when the account has neither.
 *
 * @example
 * LOBA_OpportunityContext context = LOBA_OpportunityContextService.getContext(opportunityId);
 * String promptText = LOBA_OpportunityContextService.getContextText(opportunityId);
 * Map<Id, LOBA_OpportunityContext> contexts = LOBA_OpportunityContextService.getContexts(openOpportunityIds);
 */
public with sharing class LOBA_OpportunityContextService {
  // ─── Constants ───────────────────────────────────────────────────────

  @TestVisible
  private static final Integer WINDOW_DAYS = 365;
  @TestVisible
  private static final Integer MIN_SIMILAR_DEALS = 5;
  @TestVisible
  private static final Integer MAX_PURCHASES = 5;
  private static final Integer MAX_LOSS_REASONS = 3;
  private static final Integer LAST_EMAILS = 2;
  private static final String ROLE_DECISION_MAKER = 'Decisor';
  private static final String SUBTYPE_EMAIL = 'Email';
  private static final String RT_REPLACEMENT = 'LOBA_Substituicao_Equipamento';
  private static final String RT_PROJECT = 'LOBA_Projeto_Cozinha';
  private static final String RT_CONTRACT = 'LOBA_Contrato';
  private static final String KEY_TYPE = 'T';
  private static final String KEY_CATEGORY = 'C';
  private static final String KEY_ALL = '*';
  private static final String SCOPE_IN = ' em ';
  private static final String SCOPE_ALL_TYPES = ' (todos os tipos)';
  private static final String DEFAULT_RECORD_TYPE_LABEL = 'Oportunidade';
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
   * LOBA_OpportunityContext context = LOBA_OpportunityContextService.getContext(opportunityId);
   */
  public static LOBA_OpportunityContext getContext(Id opportunityId) {
    if (opportunityId == null) {
      throw new ContextException(ERROR_NO_ID);
    }
    LOBA_OpportunityContext context = getContexts(new Set<Id>{ opportunityId })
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
    return LOBA_OpportunityContextFormatter.format(getContext(opportunityId));
  }

  /**
   * Builds the contexts of many opportunities with a fixed number of queries.
   * @param opportunityIds Opportunity Ids; nulls are ignored
   * @return Context by opportunity Id, for the opportunities the user can see (empty for empty input)
   * @throws ContextException when the data can't be read in user mode
   */
  public static Map<Id, LOBA_OpportunityContext> getContexts(
    Set<Id> opportunityIds
  ) {
    Map<Id, LOBA_OpportunityContext> contextsById = new Map<Id, LOBA_OpportunityContext>();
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
      data.opportunities = LOBA_OpportunityContextSelector.selectOpportunities(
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
        LOBA_OpportunityContextSelector.selectContactRoles(
          ids,
          ROLE_DECISION_MAKER
        )
      );
      groupTasks(
        data,
        LOBA_OpportunityContextSelector.selectCompletedTasks(ids, today)
      );
      groupEvents(
        data,
        LOBA_OpportunityContextSelector.selectPastEvents(ids, today)
      );
      groupWon(
        data,
        LOBA_OpportunityContextSelector.selectWonOpportunities(
          accountIds,
          ids,
          windowStart,
          today
        )
      );
      groupClosed(
        data,
        LOBA_OpportunityContextSelector.selectClosedOpportunities(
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

  private static void groupClosed(
    RelatedData data,
    List<Opportunity> closedDeals
  ) {
    for (Opportunity closed : closedDeals) {
      addClosed(data, scopeKey(closed.RecordTypeId, KEY_ALL, ''), closed);
      String establishmentType = closed.Account?.LOBA_Tipo_Estabelecimento__c;
      String category = closed.Account?.LOBA_Categoria__c;
      if (establishmentType != null) {
        addClosed(
          data,
          scopeKey(closed.RecordTypeId, KEY_TYPE, establishmentType),
          closed
        );
      }
      if (category != null) {
        addClosed(
          data,
          scopeKey(closed.RecordTypeId, KEY_CATEGORY, category),
          closed
        );
      }
    }
  }

  private static void addClosed(
    RelatedData data,
    String key,
    Opportunity closed
  ) {
    if (!data.closedByScopeKey.containsKey(key)) {
      data.closedByScopeKey.put(key, new List<Opportunity>());
    }
    data.closedByScopeKey.get(key).add(closed);
  }

  // ─── Building ────────────────────────────────────────────────────────

  private static LOBA_OpportunityContext buildContext(
    Opportunity record,
    RelatedData data,
    Date today
  ) {
    LOBA_OpportunityContext context = new LOBA_OpportunityContext();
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
    context.similarDeals = getSimilarDeals(record, data);
    context.missingData = listMissingData(context);
    return context;
  }

  private static void setOpportunityFacts(
    LOBA_OpportunityContext context,
    Opportunity record,
    Date today
  ) {
    context.opportunityId = record.Id;
    context.name = record.Name;
    context.recordTypeName = record.RecordType?.DeveloperName;
    context.recordTypeLabel = record.RecordType?.Name;
    context.stage = LOBA_PicklistLabels.labelOf(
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
    context.equipmentFamily = LOBA_PicklistLabels.labelOf(
      Opportunity.LOBA_Familia_Substituir__c,
      record.LOBA_Familia_Substituir__c
    );
    context.openingDate = record.LOBA_Data_Abertura__c;
    context.energy = LOBA_PicklistLabels.labelOf(
      Opportunity.LOBA_Energia__c,
      record.LOBA_Energia__c
    );
    context.plannedMealsPerDay = record.LOBA_Refeicoes_Dia_Previstas__c;
    context.serviceTypes = LOBA_PicklistLabels.labelsOf(
      Opportunity.LOBA_Tipo_Servico__c,
      record.LOBA_Tipo_Servico__c
    );
    context.availablePowerKw = record.LOBA_Potencia_Disponivel_kW__c;
    context.kitchenAreaM2 = record.LOBA_Area_Cozinha_m2__c;
    context.contractType = LOBA_PicklistLabels.labelOf(
      Opportunity.LOBA_Tipo_Contrato__c,
      record.LOBA_Tipo_Contrato__c
    );
    context.currentContractEnd = record.LOBA_Fim_Contrato_Atual__c;
  }

  private static void setAccountFacts(
    LOBA_OpportunityContext context,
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
    context.customerType = LOBA_PicklistLabels.labelOf(
      Account.Type,
      record.Account?.Type
    );
    context.currentCompetitor = record.Account?.LOBA_Fornecedor_Atual__c;
    context.lastOrderDate = record.Account?.LOBA_Ultima_Encomenda__c;
    context.highSeasonMonths = record.Account?.LOBA_Meses_Epoca_Alta__c;
    context.daysToHighSeason = LOBA_HighSeason.daysUntil(
      record.Account?.LOBA_Meses_Epoca_Alta__c,
      today
    );
  }

  private static void setActivity(
    LOBA_OpportunityContext context,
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
    LOBA_OpportunityContext context,
    OpportunityContactRole role,
    List<Task> tasks
  ) {
    if (role == null) {
      return;
    }
    LOBA_OpportunityContext.Person person = new LOBA_OpportunityContext.Person();
    person.contactId = role.ContactId;
    person.name = role.Contact?.Name;
    person.title = role.Contact?.Title;
    person.preferredChannel = LOBA_PicklistLabels.labelOf(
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
    LOBA_OpportunityContext context,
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

  private static LOBA_OpportunityContext.Purchase toPurchase(
    Opportunity won,
    String replacementFamily
  ) {
    LOBA_OpportunityContext.Purchase purchase = new LOBA_OpportunityContext.Purchase();
    purchase.opportunityId = won.Id;
    purchase.closeDate = won.CloseDate;
    purchase.recordTypeLabel = won.RecordType?.Name;
    purchase.amount = won.Amount;
    Set<String> familyValues = new Set<String>();
    for (OpportunityLineItem line : won.OpportunityLineItems) {
      String family = line.Product2?.Family;
      if (String.isNotBlank(family) && familyValues.add(family)) {
        purchase.families.add(
          LOBA_PicklistLabels.labelOf(Product2.Family, family)
        );
      }
    }
    purchase.sameFamily =
      replacementFamily != null && familyValues.contains(replacementFamily);
    return purchase;
  }

  // ─── Similar deals ───────────────────────────────────────────────────

  private static LOBA_OpportunityContext.SimilarDeals getSimilarDeals(
    Opportunity record,
    RelatedData data
  ) {
    String establishmentType = record.Account?.LOBA_Tipo_Estabelecimento__c;
    String category = record.Account?.LOBA_Categoria__c;
    String recordTypeLabel = record.RecordType?.Name ??
      DEFAULT_RECORD_TYPE_LABEL;
    String key;
    String scope;
    if (establishmentType != null) {
      key = scopeKey(record.RecordTypeId, KEY_TYPE, establishmentType);
      scope =
        recordTypeLabel +
        SCOPE_IN +
        LOBA_PicklistLabels.labelOf(
          Account.LOBA_Tipo_Estabelecimento__c,
          establishmentType
        );
    }
    if (
      category != null &&
      (key == null ||
      countClosed(data, key) < MIN_SIMILAR_DEALS)
    ) {
      key = scopeKey(record.RecordTypeId, KEY_CATEGORY, category);
      scope =
        recordTypeLabel +
        SCOPE_IN +
        LOBA_PicklistLabels.labelOf(Account.LOBA_Categoria__c, category);
    }
    if (key == null) {
      key = scopeKey(record.RecordTypeId, KEY_ALL, '');
      scope = recordTypeLabel + SCOPE_ALL_TYPES;
    }
    LOBA_OpportunityContext.SimilarDeals summary = data.similarByScopeKey.get(
      key
    );
    if (summary == null) {
      summary = summarize(
        scope,
        data.closedByScopeKey.get(key) ?? new List<Opportunity>()
      );
      data.similarByScopeKey.put(key, summary);
    }
    return summary;
  }

  private static Integer countClosed(RelatedData data, String key) {
    return data.closedByScopeKey.get(key)?.size() ?? 0;
  }

  private static LOBA_OpportunityContext.SimilarDeals summarize(
    String scope,
    List<Opportunity> deals
  ) {
    LOBA_OpportunityContext.SimilarDeals summary = new LOBA_OpportunityContext.SimilarDeals();
    summary.scope = scope;
    summary.closedCount = deals.size();
    Integer cycleDays = 0;
    Map<String, Integer> lossesByReason = new Map<String, Integer>();
    for (Opportunity deal : deals) {
      if (deal.IsWon) {
        summary.wonCount++;
        cycleDays += Math.max(
          0,
          deal.CreatedDate.date().daysBetween(deal.CloseDate)
        );
      } else if (deal.LOBA_Motivo_Perda__c != null) {
        lossesByReason.put(
          deal.LOBA_Motivo_Perda__c,
          (lossesByReason.get(deal.LOBA_Motivo_Perda__c) ?? 0) + 1
        );
      }
    }
    if (summary.closedCount > 0) {
      summary.winRatePercent = Math.round(
        summary.wonCount * 100.0 / summary.closedCount
      );
    }
    if (summary.wonCount > 0) {
      summary.averageCycleDays = Math.round(cycleDays * 1.0 / summary.wonCount);
    }
    summary.lossReasons = topLossReasons(lossesByReason);
    return summary;
  }

  private static List<String> topLossReasons(
    Map<String, Integer> lossesByReason
  ) {
    List<LossReason> reasons = new List<LossReason>();
    for (String value : lossesByReason.keySet()) {
      reasons.add(
        new LossReason(
          LOBA_PicklistLabels.labelOf(Opportunity.LOBA_Motivo_Perda__c, value),
          lossesByReason.get(value)
        )
      );
    }
    reasons.sort();
    List<String> top = new List<String>();
    for (LossReason reason : reasons) {
      if (top.size() == MAX_LOSS_REASONS) {
        break;
      }
      top.add(reason.label + ' ' + reason.count);
    }
    return top;
  }

  private static String scopeKey(Id recordTypeId, String kind, String value) {
    return String.valueOf(recordTypeId) + '|' + kind + '|' + value;
  }

  // ─── Missing data ────────────────────────────────────────────────────

  private static List<String> listMissingData(LOBA_OpportunityContext context) {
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
    if (context.similarDeals.closedCount == 0) {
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

  // ─── Inner types ─────────────────────────────────────────────────────

  /**
   * Everything loaded for one call, grouped by opportunity, account or similarity scope.
   */
  private class RelatedData {
    List<Opportunity> opportunities = new List<Opportunity>();
    Map<Id, OpportunityContactRole> decisionMakerByOpportunityId = new Map<Id, OpportunityContactRole>();
    Map<Id, List<Task>> tasksByOpportunityId = new Map<Id, List<Task>>();
    Map<Id, Date> lastEventDateByOpportunityId = new Map<Id, Date>();
    Map<Id, List<Opportunity>> wonByAccountId = new Map<Id, List<Opportunity>>();
    Map<String, List<Opportunity>> closedByScopeKey = new Map<String, List<Opportunity>>();
    Map<String, LOBA_OpportunityContext.SimilarDeals> similarByScopeKey = new Map<String, LOBA_OpportunityContext.SimilarDeals>();
  }

  /**
   * A loss reason and how often it happened, sorted most frequent first, then by label.
   */
  private class LossReason implements Comparable {
    String label;
    Integer count;

    LossReason(String label, Integer count) {
      this.label = label;
      this.count = count;
    }

    /**
     * Orders by count (highest first), then by label.
     * @param other Another LossReason
     * @return Negative when this one comes first, positive when the other does, 0 when equal
     */
    public Integer compareTo(Object other) {
      LossReason that = (LossReason) other;
      if (this.count != that.count) {
        return that.count - this.count;
      }
      return this.label.compareTo(that.label);
    }
  }

  /**
   * Raised when the context can't be built: no Id, no access, or the data can't be read in user mode.
   */
  public class ContextException extends Exception {
  }
}
