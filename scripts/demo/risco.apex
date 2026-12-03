// Scores the risk of every open opportunity now (the daily job does it at 06:30) and, when the batch ends, opens
// the alerts of the Alto deals. Run it after a demo reload.
// Usage: sf apex run --file scripts/demo/risco.apex --target-org <alias>
Id lote = Database.executeBatch(new LOBA_RiskScoringBatch(), 200);
System.debug(LoggingLevel.ERROR, 'RESULT lote de risco ' + lote);
