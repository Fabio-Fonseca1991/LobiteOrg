/**
 * A changed quote line clears its quote's validation and approval (Passo 7). Logic in LOBA_QuoteHandler.
 */
trigger LOBA_QuoteLineItemTrigger on QuoteLineItem(
  after insert,
  after update,
  after delete
) {
  LOBA_QuoteHandler.onLines(Trigger.isDelete ? Trigger.old : Trigger.new);
}
