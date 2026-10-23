/**
 * Keeps the deal's last contact (Passo 7): a completed call counts. Logic in LOBA_ResumoReunioes.
 */
trigger LOBA_TaskTrigger on Task(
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
