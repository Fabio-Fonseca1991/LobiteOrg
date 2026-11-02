/**
 * A changed quote line clears its quote's validation and approval and sends an Approved or Presented quote back to
 * Draft (Passo 7); an answered quote's lines are frozen. Logic in LOBA_QuoteHandler and LOBA_QuoteGuard.
 */
trigger LOBA_QuoteLineItemTrigger on QuoteLineItem(
  before insert,
  before update,
  before delete,
  after insert,
  after update,
  after delete,
  after undelete
) {
  if (Trigger.isBefore || Trigger.isUndelete) {
    LOBA_QuoteGuard.beforeLines(
      Trigger.isDelete ? Trigger.old : Trigger.new,
      Trigger.oldMap,
      Trigger.operationType
    );
  }
  if (Trigger.isAfter) {
    LOBA_OfertaValidator.afterLines(
      Trigger.isDelete ? Trigger.old : Trigger.new,
      Trigger.oldMap,
      Trigger.operationType
    );
    LOBA_QuoteHandler.onLines(
      Trigger.isDelete ? Trigger.old : Trigger.new,
      Trigger.oldMap,
      Trigger.operationType
    );
  }
}
