/**
 * Runs the daily risk alerts (LOBA_RiskAlertService) once the risk batch has saved the new scores.
 * Queued by LOBA_RiskScoringBatch.finish.
 *
 * @example
 * System.enqueueJob(new LOBA_RiskAlertJob());
 */
public with sharing class LOBA_RiskAlertJob implements Queueable {
  /**
   * Runs the alerts.
   * @param context Queueable context
   */
  public void execute(QueueableContext context) {
    LOBA_RiskAlertService.run();
  }
}
