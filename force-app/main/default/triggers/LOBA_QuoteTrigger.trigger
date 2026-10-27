/**
 * Quote lifecycle (Passo 7): who validated and when, answer date, validity, validation cleared on a discount change,
 * denied summaries. Logic in LOBA_QuoteHandler.
 */
trigger LOBA_QuoteTrigger on Quote(
  before insert,
  before update,
  after insert,
  after update,
  after delete
) {
  LOBA_QuoteHandler.onQuotes(
    Trigger.new,
    Trigger.oldMap,
    Trigger.operationType
  );
}
