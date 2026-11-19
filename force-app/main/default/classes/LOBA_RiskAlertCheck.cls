/**
 * Whether a risk alert was treated (roadmap Fase 2.3): the first thing the sales rep did on the opportunity
 * after the alert, read from what Salesforce already records — a completed call, meeting or email; a task or
 * meeting due within "Próximo passo (dias)"; a stage change or close; the close date moved when it had
 * passed; a Decisor contact role added. "Marcar como tratado" is handled by LOBA_MarcarAlertaTratado.
 *
 * Runs from the alert Flow's scheduled paths as the Automated Process user, which has no object permissions,
 * so it reads and writes in system mode; it only touches the alerts it is given and their opportunities.
 *
 * @example
 * Integer treated = LOBA_RiskAlertCheck.markTreated(alerts);
 */
public inherited sharing class LOBA_RiskAlertCheck {
  /** LOBA_Estado__c values. */
  public static final String STATE_OPEN = 'Por tratar';
  public static final String STATE_TREATED = 'Tratado';
  public static final String STATE_CLOSED = 'Encerrado';
  /** LOBA_Como_Tratado__c values. */
  public static final String HOW_ACTIVITY = 'Atividade registada';
  public static final String HOW_NEXT_STEP = 'Proximo passo agendado';
  public static final String HOW_STAGE = 'Fase alterada';
  public static final String HOW_CLOSED = 'Oportunidade fechada';
  public static final String HOW_CLOSE_DATE = 'Data de fecho corrigida';
  public static final String HOW_DECISION_MAKER = 'Decisor adicionado';
  public static final String HOW_MARKED = 'Marcado como tratado';

  private static String ROLE_DECISION_MAKER {
    get {
      return LOBA_Config.decisionMakerRole();
    }
  }
  private static final Decimal DEFAULT_NEXT_STEP_DAYS = 7;

  /**
   * How and when an alert was treated.
   */
  public class Treatment {
    /** Time of the first action after the alert. */
    public Datetime treatedAt { get; set; }
    /** LOBA_Como_Tratado__c value. */
    public String how { get; set; }
  }

  /**
   * Finds the first action after each alert.
   * @param alerts Alerts with Id, CreatedDate, LOBA_Oportunidade__c, LOBA_Fase_No_Alerta__c, LOBA_Fecho_No_Alerta__c
   * @return Treatment by alert Id, only for the treated ones
   */
  public static Map<Id, Treatment> findTreatments(List<LOBA_Alerta__c> alerts) {
    Map<Id, Treatment> treatments = new Map<Id, Treatment>();
    if (alerts == null || alerts.isEmpty()) {
      return treatments;
    }
    Map<Id, List<LOBA_Alerta__c>> alertsByOpportunity = new Map<Id, List<LOBA_Alerta__c>>();
    Datetime since;
    for (LOBA_Alerta__c alert : alerts) {
      if (!alertsByOpportunity.containsKey(alert.LOBA_Oportunidade__c)) {
        alertsByOpportunity.put(
          alert.LOBA_Oportunidade__c,
          new List<LOBA_Alerta__c>()
        );
      }
      alertsByOpportunity.get(alert.LOBA_Oportunidade__c).add(alert);
      since = since == null ||
        alert.CreatedDate < since
        ? alert.CreatedDate
        : since;
    }
    Set<Id> opportunityIds = alertsByOpportunity.keySet();
    Integer nextStepDays = nextStepDays();

    for (Task task : [
      SELECT WhatId, CreatedDate, IsClosed, ActivityDate
      FROM Task
      WHERE
        WhatId IN :opportunityIds
        AND CreatedDate >= :since
        AND Id NOT IN (
          SELECT ActivityId
          FROM EmailMessage
          WHERE Incoming = TRUE
        )
      WITH SYSTEM_MODE
    ]) {
      String how = task.IsClosed
        ? HOW_ACTIVITY
        : (isNextStep(task.ActivityDate, task.CreatedDate, nextStepDays)
            ? HOW_NEXT_STEP
            : null);
      record(
        treatments,
        alertsByOpportunity.get(task.WhatId),
        task.CreatedDate,
        how
      );
    }
    for (Event meeting : [
      SELECT WhatId, CreatedDate, StartDateTime, ActivityDate
      FROM Event
      WHERE WhatId IN :opportunityIds AND CreatedDate >= :since
      WITH SYSTEM_MODE
    ]) {
      String how = meeting.StartDateTime <= Datetime.now()
        ? HOW_ACTIVITY
        : (isNextStep(meeting.ActivityDate, meeting.CreatedDate, nextStepDays)
            ? HOW_NEXT_STEP
            : null);
      record(
        treatments,
        alertsByOpportunity.get(meeting.WhatId),
        meeting.CreatedDate,
        how
      );
    }
    addHistoryTreatments(treatments, alertsByOpportunity, since);
    for (OpportunityContactRole role : [
      SELECT OpportunityId, CreatedDate
      FROM OpportunityContactRole
      WHERE
        OpportunityId IN :opportunityIds
        AND Role = :ROLE_DECISION_MAKER
        AND CreatedDate >= :since
      WITH SYSTEM_MODE
    ]) {
      record(
        treatments,
        alertsByOpportunity.get(role.OpportunityId),
        role.CreatedDate,
        HOW_DECISION_MAKER
      );
    }
    return treatments;
  }

  /**
   * Marks the treated alerts among those still Por tratar.
   * @param alerts Alerts with the fields findTreatments needs and LOBA_Estado__c
   * @return Number of alerts marked Tratado
   */
  public static Integer markTreated(List<LOBA_Alerta__c> alerts) {
    List<LOBA_Alerta__c> open = new List<LOBA_Alerta__c>();
    for (LOBA_Alerta__c alert : alerts ?? new List<LOBA_Alerta__c>()) {
      if (alert.LOBA_Estado__c == STATE_OPEN) {
        open.add(alert);
      }
    }
    List<LOBA_Alerta__c> treated = new List<LOBA_Alerta__c>();
    Map<Id, Treatment> treatments = findTreatments(open);
    for (Id alertId : treatments.keySet()) {
      Treatment treatment = treatments.get(alertId);
      treated.add(
        new LOBA_Alerta__c(
          Id = alertId,
          LOBA_Estado__c = STATE_TREATED,
          LOBA_Tratado_Em__c = treatment.treatedAt,
          LOBA_Como_Tratado__c = treatment.how
        )
      );
    }
    Integer saved = 0;
    for (
      Database.SaveResult result : Database.update(
        treated,
        false,
        AccessLevel.SYSTEM_MODE
      )
    ) {
      saved += result.isSuccess() ? 1 : 0;
    }
    return saved;
  }

  /** Stage changes, closes and close dates moved forward when they had passed. */
  private static void addHistoryTreatments(
    Map<Id, Treatment> treatments,
    Map<Id, List<LOBA_Alerta__c>> alertsByOpportunity,
    Datetime since
  ) {
    Set<String> closedStages = new Set<String>();
    for (OpportunityStage stage : [
      SELECT ApiName
      FROM OpportunityStage
      WHERE IsClosed = TRUE
      WITH SYSTEM_MODE
    ]) {
      closedStages.add(stage.ApiName);
    }
    Set<Id> opportunityIds = alertsByOpportunity.keySet();
    // Stage history gives the exact time of each change.
    for (OpportunityHistory change : [
      SELECT OpportunityId, CreatedDate, StageName, CloseDate
      FROM OpportunityHistory
      WHERE OpportunityId IN :opportunityIds AND CreatedDate >= :since
      WITH SYSTEM_MODE
    ]) {
      for (
        LOBA_Alerta__c alert : alertsByOpportunity.get(change.OpportunityId)
      ) {
        record(
          treatments,
          new List<LOBA_Alerta__c>{ alert },
          change.CreatedDate,
          howChanged(alert, change.StageName, change.CloseDate, closedStages)
        );
      }
    }
    // The current values catch what the history misses (it is not written in Apex tests).
    for (Opportunity current : [
      SELECT Id, StageName, CloseDate, LastStageChangeDate, LastModifiedDate
      FROM Opportunity
      WHERE Id IN :opportunityIds
      WITH SYSTEM_MODE
    ]) {
      for (LOBA_Alerta__c alert : alertsByOpportunity.get(current.Id)) {
        String how = howChanged(
          alert,
          current.StageName,
          current.CloseDate,
          closedStages
        );
        Datetime changedAt = how != HOW_CLOSE_DATE &&
          current.LastStageChangeDate != null &&
          current.LastStageChangeDate > alert.CreatedDate
          ? current.LastStageChangeDate
          : current.LastModifiedDate;
        record(treatments, new List<LOBA_Alerta__c>{ alert }, changedAt, how);
      }
    }
  }

  /** What changed against the alert's snapshot: stage, close, or a passed close date moved forward. */
  private static String howChanged(
    LOBA_Alerta__c alert,
    String stageName,
    Date closeDate,
    Set<String> closedStages
  ) {
    if (stageName != alert.LOBA_Fase_No_Alerta__c) {
      return closedStages.contains(stageName) ? HOW_CLOSED : HOW_STAGE;
    }
    if (
      alert.LOBA_Fecho_No_Alerta__c != null &&
      alert.LOBA_Fecho_No_Alerta__c < alert.CreatedDate.date() &&
      closeDate > alert.LOBA_Fecho_No_Alerta__c
    ) {
      return HOW_CLOSE_DATE;
    }
    return null;
  }

  /** Keeps the earliest action after each alert. */
  private static void record(
    Map<Id, Treatment> treatments,
    List<LOBA_Alerta__c> alerts,
    Datetime actionTime,
    String how
  ) {
    if (how == null || alerts == null) {
      return;
    }
    for (LOBA_Alerta__c alert : alerts) {
      if (actionTime <= alert.CreatedDate) {
        continue;
      }
      Treatment current = treatments.get(alert.Id);
      if (current == null || actionTime < current.treatedAt) {
        Treatment treatment = new Treatment();
        treatment.treatedAt = actionTime;
        treatment.how = how;
        treatments.put(alert.Id, treatment);
      }
    }
  }

  /**
   * How far ahead a new task or meeting may be due and still treat an alert as its next step.
   * @return «Próximo passo (dias)» from LOBA_Regra_Risco__mdt, 7 by default
   */
  public static Integer nextStepDays() {
    return LOBA_RiskRules.load()
      .setting(
        LOBA_RiskRules.SETTING_NEXT_STEP_DAYS,
        null,
        DEFAULT_NEXT_STEP_DAYS
      )
      .intValue();
  }

  private static Boolean isNextStep(
    Date due,
    Datetime created,
    Integer nextStepDays
  ) {
    return due != null && due <= created.date().addDays(nextStepDays);
  }
}
