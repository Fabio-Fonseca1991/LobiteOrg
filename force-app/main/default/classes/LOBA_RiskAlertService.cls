/**
 * Daily risk alerts (roadmap Fase 2.3), run after the 06:30 risk batch by LOBA_RiskAlertJob:
 * 1. marks the open alerts the sales rep already treated (LOBA_RiskAlertCheck);
 * 2. closes (Encerrado) open alerts whose opportunity closed or is no longer Alto;
 * 3. opens an alert for each open Alto opportunity at or above its segment's "Valor mínimo alerta", unless it
 *    already has one Por tratar or one treated in the last "Alerta repetir (dias)", and sends the bell
 *    notification LOBA_Oportunidade_Em_Risco to the owner. The Flow LOBA_Escada_Alertas takes it from there.
 *
 * The alert log is written by automation only (users read it), so its DML runs in system mode.
 *
 * @example
 * LOBA_RiskAlertService.Summary summary = LOBA_RiskAlertService.run();
 */
public with sharing class LOBA_RiskAlertService {
  /** Developer name of the bell notification type. */
  public static final String NOTIFICATION_TYPE = 'LOBA_Oportunidade_Em_Risco';

  private static final Set<String> RECORD_TYPES = new Set<String>{
    'LOBA_Projeto_Cozinha',
    'LOBA_Substituicao_Equipamento',
    'LOBA_Contrato'
  };
  private static final Set<String> SEGMENTS = new Set<String>{ 'A', 'B', 'C' };
  private static final String DEFAULT_SEGMENT = 'B';
  private static final Decimal DEFAULT_EMAIL_MINUTES = 360;
  private static final Decimal DEFAULT_ESCALATE_MINUTES = 1440;
  private static final Decimal DEFAULT_REPEAT_DAYS = 7;

  /**
   * What one run did.
   */
  public class Summary {
    /** Open alerts marked Tratado. */
    public Integer treated { get; set; }
    /** Open alerts closed because the opportunity left Alto or closed. */
    public Integer closed { get; set; }
    /** New alerts. */
    public Integer created { get; set; }

    /**
     * Creates an empty summary.
     */
    public Summary() {
      this.treated = 0;
      this.closed = 0;
      this.created = 0;
    }
  }

  /**
   * Runs the daily alert step.
   * @return What it did
   */
  public static Summary run() {
    Summary summary = new Summary();
    summary.treated = LOBA_RiskAlertCheck.markTreated(openAlerts());
    summary.closed = closeStaleAlerts();
    summary.created = createAlerts();
    return summary;
  }

  // ─── Steps ───────────────────────────────────────────────────────────

  private static List<LOBA_Alerta__c> openAlerts() {
    return [
      SELECT
        Id,
        CreatedDate,
        LOBA_Estado__c,
        LOBA_Oportunidade__c,
        LOBA_Fase_No_Alerta__c,
        LOBA_Fecho_No_Alerta__c,
        LOBA_Oportunidade__r.IsClosed,
        LOBA_Oportunidade__r.LOBA_Risco_Nivel__c
      FROM LOBA_Alerta__c
      WHERE LOBA_Estado__c = :LOBA_RiskAlertCheck.STATE_OPEN
      WITH SYSTEM_MODE
    ];
  }

  private static Integer closeStaleAlerts() {
    List<LOBA_Alerta__c> stale = new List<LOBA_Alerta__c>();
    for (LOBA_Alerta__c alert : openAlerts()) {
      if (
        alert.LOBA_Oportunidade__r.IsClosed ||
        alert.LOBA_Oportunidade__r.LOBA_Risco_Nivel__c !=
        LOBA_RiskScoringService.LEVEL_HIGH
      ) {
        stale.add(
          new LOBA_Alerta__c(
            Id = alert.Id,
            LOBA_Estado__c = LOBA_RiskAlertCheck.STATE_CLOSED
          )
        );
      }
    }
    update as system stale;
    return stale.size();
  }

  private static Integer createAlerts() {
    LOBA_RiskRules rules = LOBA_RiskRules.load();
    Map<Id, Opportunity> candidates = alertCandidates(rules);
    if (candidates.isEmpty()) {
      return 0;
    }
    Datetime now = Datetime.now();
    Integer emailMinutes = rules.setting(
        LOBA_RiskRules.SETTING_ALERT_EMAIL_MINUTES,
        null,
        DEFAULT_EMAIL_MINUTES
      )
      .intValue();
    Integer escalateMinutes = rules.setting(
        LOBA_RiskRules.SETTING_ALERT_ESCALATE_MINUTES,
        null,
        DEFAULT_ESCALATE_MINUTES
      )
      .intValue();
    Map<Id, LOBA_OpportunityContext> contexts = LOBA_OpportunityContextService.getContexts(
      candidates.keySet()
    );
    List<LOBA_Alerta__c> alerts = new List<LOBA_Alerta__c>();
    Map<Id, LOBA_RiskAlertText.Message> messages = new Map<Id, LOBA_RiskAlertText.Message>();
    for (LOBA_OpportunityContext context : contexts.values()) {
      LOBA_RiskScoringService.Result risk = LOBA_RiskScoringService.score(
        context,
        rules
      );
      if (risk.level != LOBA_RiskScoringService.LEVEL_HIGH) {
        continue;
      }
      Opportunity record = candidates.get(context.opportunityId);
      LOBA_RiskAlertText.Message message = LOBA_RiskAlertText.build(
        context,
        risk,
        now.date()
      );
      messages.put(record.Id, message);
      alerts.add(
        new LOBA_Alerta__c(
          LOBA_Oportunidade__c = record.Id,
          LOBA_Estado__c = LOBA_RiskAlertCheck.STATE_OPEN,
          LOBA_Comercial__c = record.OwnerId,
          LOBA_Gestor__c = record.Owner.ManagerId,
          LOBA_Score__c = risk.score,
          LOBA_Motivos__c = risk.reasonsText(),
          LOBA_Texto__c = message.title + '\n' + message.body,
          LOBA_Fase_No_Alerta__c = record.StageName,
          LOBA_Fecho_No_Alerta__c = record.CloseDate,
          LOBA_Email_Em__c = now.addMinutes(emailMinutes),
          LOBA_Escalar_Em__c = now.addMinutes(escalateMinutes)
        )
      );
    }
    insert as system alerts;
    List<Opportunity> stamped = new List<Opportunity>();
    List<LOBA_FalhasTecnicas.Falha> failures = new List<LOBA_FalhasTecnicas.Falha>();
    for (LOBA_Alerta__c alert : alerts) {
      Opportunity record = candidates.get(alert.LOBA_Oportunidade__c);
      if (!notifyOwner(record, messages.get(record.Id))) {
        failures.add(
          new LOBA_FalhasTecnicas.Falha(
            LOBA_FalhasTecnicas.ALERTA_AVISO,
            alert.Id,
            StatusCode.UNKNOWN_EXCEPTION
          )
        );
      }
      stamped.add(new Opportunity(Id = record.Id, LOBA_Ultimo_Alerta__c = now));
    }
    Database.update(stamped, false, AccessLevel.SYSTEM_MODE);
    LOBA_FalhasTecnicas.registar(failures);
    return alerts.size();
  }

  /** Open Alto opportunities at or above the alert minimum, without an open or recently treated alert. */
  private static Map<Id, Opportunity> alertCandidates(LOBA_RiskRules rules) {
    Map<Id, Opportunity> candidates = new Map<Id, Opportunity>();
    for (Opportunity record : [
      SELECT
        Id,
        Amount,
        StageName,
        CloseDate,
        OwnerId,
        Owner.ManagerId,
        Owner.IsActive,
        Account.LOBA_Potencial__c
      FROM Opportunity
      WHERE
        IsClosed = FALSE
        AND LOBA_Risco_Nivel__c = :LOBA_RiskScoringService.LEVEL_HIGH
        AND RecordType.DeveloperName IN :RECORD_TYPES
      WITH SYSTEM_MODE
    ]) {
      String segment = SEGMENTS.contains(record.Account?.LOBA_Potencial__c)
        ? record.Account.LOBA_Potencial__c
        : DEFAULT_SEGMENT;
      Decimal minimum = rules.setting(
        LOBA_RiskRules.SETTING_ALERT_MINIMUM,
        segment,
        0
      );
      if (record.Amount != null && record.Amount >= minimum) {
        candidates.put(record.Id, record);
      }
    }
    if (candidates.isEmpty()) {
      return candidates;
    }
    Integer repeatDays = rules.setting(
        LOBA_RiskRules.SETTING_ALERT_REPEAT_DAYS,
        null,
        DEFAULT_REPEAT_DAYS
      )
      .intValue();
    Datetime treatedSince = Datetime.now().addDays(-repeatDays);
    for (LOBA_Alerta__c existing : [
      SELECT LOBA_Oportunidade__c
      FROM LOBA_Alerta__c
      WHERE
        LOBA_Oportunidade__c IN :candidates.keySet()
        AND (LOBA_Estado__c = :LOBA_RiskAlertCheck.STATE_OPEN
        OR (LOBA_Estado__c = :LOBA_RiskAlertCheck.STATE_TREATED
        AND LOBA_Tratado_Em__c >= :treatedSince))
      WITH SYSTEM_MODE
    ]) {
      candidates.remove(existing.LOBA_Oportunidade__c);
    }
    return candidates;
  }

  /**
   * Bell notification to the owner; a failure doesn't stop the other alerts.
   * @return False when Salesforce refused it (an inactive owner gets none and that is no failure)
   */
  private static Boolean notifyOwner(
    Opportunity record,
    LOBA_RiskAlertText.Message message
  ) {
    if (record.Owner?.IsActive != true) {
      return true;
    }
    try {
      Messaging.CustomNotification notification = new Messaging.CustomNotification();
      notification.setNotificationTypeId(notificationTypeId());
      notification.setTitle(message.title);
      notification.setBody(message.body);
      notification.setTargetId(record.Id);
      notification.send(new Set<String>{ record.OwnerId });
      return true;
    } catch (Exception e) {
      System.debug(
        LoggingLevel.WARN,
        'LOBA alerta: notificação não enviada para ' +
          record.Id +
          ': ' +
          e.getMessage()
      );
      return false;
    }
  }

  private static Id notificationTypeIdCache;

  /**
   * Id of the LOBA_Oportunidade_Em_Risco notification type.
   * @return The Id
   */
  public static Id notificationTypeId() {
    if (notificationTypeIdCache == null) {
      notificationTypeIdCache = [
        SELECT Id
        FROM CustomNotificationType
        WHERE DeveloperName = :NOTIFICATION_TYPE
        WITH SYSTEM_MODE
        LIMIT 1
      ]
      .Id;
    }
    return notificationTypeIdCache;
  }
}
