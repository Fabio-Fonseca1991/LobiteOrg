/**
 * Keeps the deal's meeting numbers (Passo 7): meetings held, last contact, next meeting. Logic in LOBA_ResumoReunioes.
 */
trigger LOBA_EventTrigger on Event(
  after insert,
  after update,
  after delete,
  after undelete
) {
  LOBA_ResumoReunioes.onActivities(
    Trigger.isDelete ? Trigger.old : Trigger.new,
    Trigger.oldMap
  );
}
