/**
 * Daily risk scoring (roadmap Fase 2.2): every open opportunity of a LOBA record type gets its score, level
 * and reasons from LOBA_RiskScoringService; opportunities closed since the last run have them cleared.
 * Scheduled at 06:30; when it finishes it queues the daily alerts (LOBA_RiskAlertJob).
 *
 * @example
 * LOBA_RiskScoringBatch.schedule();                          // daily at 06:30
 * Database.executeBatch(new LOBA_RiskScoringBatch(), 200);   // run now
 */
public with sharing class LOBA_RiskScoringBatch implements Database.Batchable<SObject>, Schedulable {
  /** Name of the scheduled job. */
  public static final String JOB_NAME = 'LOBA Risco diário';
  /** Every day at 06:30. */
  public static final String CRON_DAILY = '0 30 6 * * ?';
  @TestVisible
  private static final Integer BATCH_SIZE = 200;
  private static final Set<String> RECORD_TYPES = new Set<String>{
    'LOBA_Projeto_Cozinha',
    'LOBA_Substituicao_Equipamento',
    'LOBA_Contrato'
  };

  /**
   * Schedules the daily run.
   * @return Id of the scheduled job
   */
  public static String schedule() {
    return schedule(JOB_NAME);
  }

  /**
   * Schedules the daily run under a given name (tests use their own, since the real job may already exist).
   * @param jobName Name of the scheduled job
   * @return Id of the scheduled job
   */
  @TestVisible
  private static String schedule(String jobName) {
    return System.schedule(jobName, CRON_DAILY, new LOBA_RiskScoringBatch());
  }

  /**
   * Starts the batch from the scheduler.
   * @param context Schedulable context
   */
  public void execute(SchedulableContext context) {
    Database.executeBatch(new LOBA_RiskScoringBatch(), BATCH_SIZE);
  }

  /**
   * Open LOBA opportunities, plus closed ones that still carry a score.
   * @param context Batch context
   * @return Query locator
   */
  public Database.QueryLocator start(Database.BatchableContext context) {
    return Database.getQueryLocator(
      [
        SELECT Id
        FROM Opportunity
        WHERE
          RecordType.DeveloperName IN :RECORD_TYPES
          AND (IsClosed = FALSE
          OR LOBA_Risco_Score__c != NULL)
        WITH USER_MODE
      ]
    );
  }

  /**
   * Scores one chunk and saves what changed.
   * @param context Batch context
   * @param scope Opportunities
   */
  public void execute(
    Database.BatchableContext context,
    List<Opportunity> scope
  ) {
    LOBA_RiskScoringService.scoreAndSave(
      new Map<Id, Opportunity>(scope).keySet()
    );
  }

  /**
   * Queues the daily alerts, which read the scores just saved.
   * @param context Batch context
   */
  public void finish(Database.BatchableContext context) {
    System.enqueueJob(new LOBA_RiskAlertJob());
  }
}
