/**
 * Daily season fields of the establishments (Passo 1 batch fields, built in Passo 6): LOBA_Dias_Ate_Epoca__c
 * (0 in high season, else the days to its next start; empty when the establishment works all year) and
 * LOBA_Em_Janela_Obras__c (true while it is closed, i.e. the current month is one of LOBA_Meses_Fechado__c).
 * Only records whose values change are updated. Scheduled at 06:00, before the 06:30 risk run.
 *
 * @example
 * LOBA_AccountSeasonBatch.schedule();                          // daily at 06:00
 * Database.executeBatch(new LOBA_AccountSeasonBatch(), 200);   // run now
 */
public with sharing class LOBA_AccountSeasonBatch implements Database.Batchable<SObject>, Schedulable {
  /** Name of the scheduled job. */
  public static final String JOB_NAME = 'LOBA Época diária';
  /** Every day at 06:00. */
  public static final String CRON_DAILY = '0 0 6 * * ?';
  @TestVisible
  private static final Integer BATCH_SIZE = 200;
  private static String ESTABLISHMENT {
    get {
      return LOBA_Config.siteRecordType();
    }
  }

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
    return System.schedule(jobName, CRON_DAILY, new LOBA_AccountSeasonBatch());
  }

  /**
   * Starts the batch from the scheduler.
   * @param context Schedulable context
   */
  public void execute(SchedulableContext context) {
    Database.executeBatch(new LOBA_AccountSeasonBatch(), BATCH_SIZE);
  }

  /**
   * Every establishment.
   * @param context Batch context
   * @return Query locator
   */
  public Database.QueryLocator start(Database.BatchableContext context) {
    return Database.getQueryLocator(
      [
        SELECT
          Id,
          LOBA_Meses_Epoca_Alta__c,
          LOBA_Meses_Fechado__c,
          LOBA_Dias_Ate_Epoca__c,
          LOBA_Em_Janela_Obras__c
        FROM Account
        WHERE RecordType.DeveloperName = :ESTABLISHMENT
        WITH USER_MODE
      ]
    );
  }

  /**
   * Computes both fields and saves the establishments whose values changed; one failure doesn't stop the others.
   * @param context Batch context
   * @param scope Establishments
   */
  public void execute(Database.BatchableContext context, List<Account> scope) {
    Date today = Date.today();
    List<Account> changed = new List<Account>();
    for (Account record : scope) {
      Integer days = LOBA_HighSeason.daysToSeasonField(
        record.LOBA_Meses_Epoca_Alta__c,
        today
      );
      Boolean closed = LOBA_HighSeason.isInSeason(
        record.LOBA_Meses_Fechado__c,
        today
      );
      if (
        record.LOBA_Dias_Ate_Epoca__c != days ||
        record.LOBA_Em_Janela_Obras__c != closed
      ) {
        changed.add(
          new Account(
            Id = record.Id,
            LOBA_Dias_Ate_Epoca__c = days,
            LOBA_Em_Janela_Obras__c = closed
          )
        );
      }
    }
    // An account a rule blocks would keep old season fields without a trace: log it for the admin.
    LOBA_FalhasTecnicas.verificarResultados(
      LOBA_FalhasTecnicas.EPOCA,
      changed,
      Database.update(changed, false, AccessLevel.USER_MODE)
    );
  }

  /**
   * Nothing to do at the end.
   * @param context Batch context
   */
  @SuppressWarnings('PMD.EmptyStatementBlock')
  public void finish(Database.BatchableContext context) {
  }
}
