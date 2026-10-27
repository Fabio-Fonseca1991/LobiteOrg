/**
 * Daily meeting numbers of the open deals (Passo 7): the Event and Task triggers keep them when an activity changes,
 * but a booked meeting whose day goes by changes nothing, so «Próxima reunião» stays in the past and the meeting isn't
 * counted as held. This job recounts the open deals whose next meeting has passed (LOBA_ResumoReunioes). Scheduled
 * at 06:15, after «LOBA Época diária» and before «LOBA Risco diário».
 *
 * @example
 * LOBA_ReunioesBatch.schedule();                          // daily at 06:15
 * Database.executeBatch(new LOBA_ReunioesBatch(), 200);   // run now
 */
public with sharing class LOBA_ReunioesBatch implements Database.Batchable<SObject>, Schedulable {
  /** Name of the scheduled job. */
  public static final String JOB_NAME = 'LOBA Reuniões diária';
  /** Every day at 06:15. */
  public static final String CRON_DAILY = '0 15 6 * * ?';
  private static final Integer BATCH_SIZE = 200;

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
    return System.schedule(jobName, CRON_DAILY, new LOBA_ReunioesBatch());
  }

  /**
   * Starts the batch from the scheduler.
   * @param context Schedulable context
   */
  public void execute(SchedulableContext context) {
    Database.executeBatch(new LOBA_ReunioesBatch(), BATCH_SIZE);
  }

  /**
   * The open deals whose next meeting has passed.
   * @param context Batch context
   * @return Query locator
   */
  public Database.QueryLocator start(Database.BatchableContext context) {
    return Database.getQueryLocator(
      [
        SELECT Id
        FROM Opportunity
        WHERE IsClosed = FALSE AND LOBA_Proxima_Reuniao__c < TODAY
      ]
    );
  }

  /**
   * Recounts their meetings.
   * @param context Batch context
   * @param deals Deals
   */
  public void execute(
    Database.BatchableContext context,
    List<Opportunity> deals
  ) {
    LOBA_ResumoReunioes.refresh(
      new Map<Id, Opportunity>(deals).keySet(),
      Datetime.now()
    );
  }

  /**
   * Nothing follows.
   * @param context Batch context
   */
  public void finish(Database.BatchableContext context) {
    return;
  }
}
