/**
 * Rehearsal of an update: shows what an update to existing records would produce, without saving anything.
 *
 * The update runs as the user (field access and sharing apply, like the real save), inside a savepoint; the fields
 * asked for are read back in user mode, so formulas, roll-ups and what the org's triggers and flows changed show as
 * they will be; then the transaction is always rolled back, also when the update or the read throws. The answer is
 * either the values read, or "refused" with the org's own sentence (a validation rule, a locked record, a flow's
 * error, no access to a field), worded by LOBA_PR_Erros.
 *
 * Only updates: a record without an Id is refused, because a rolled-back insert still burns auto-numbers, and
 * nothing here deletes. Switch: the config key LOBA_AC_Config.REHEARSAL (off by default); isOn() says whether it is
 * on, the caller decides what to do when it is off. A rehearsal still counts against the transaction's limits (the
 * savepoint, the rollback and the update are DML statements) and cannot take back an email or a queued job's
 * limit usage: check the org's automation before switching it on. A rollback does not reset static variables
 * either (a trigger's "already ran" flag stays set in this transaction), so do not follow a rehearsal with the
 * real save in the same transaction. A record the user can no longer read after the update is missing from the
 * values, not refused.
 */
public with sharing class LOBA_PR_Ensaio {
  public static final String ERROR_EMPTY = 'Não há nada para ensaiar.';
  public static final String ERROR_NO_ID = 'O ensaio só serve para alterar registos que já existem.';
  public static final String ERROR_MIXED = 'O ensaio trata um tipo de registo de cada vez.';
  public static final String ERROR_FIELD = 'Indica campos válidos para ler no ensaio.';

  private static final Pattern FIELD_PATH = Pattern.compile(
    '^[A-Za-z][A-Za-z0-9_]*(\\.[A-Za-z][A-Za-z0-9_]*)*$'
  );

  /**
   * What a rehearsal answers. When refused is true, message holds the org's sentence and values is empty; otherwise
   * message is null and values holds, per record Id, the fields asked for (a related field by its dotted path).
   */
  public class Resultado {
    public Boolean refused = false;
    public String message;
    public Map<Id, Map<String, Object>> values = new Map<Id, Map<String, Object>>();
  }

  private LOBA_PR_Ensaio() {
    // Static methods only.
  }

  /**
   * Whether the rehearsal is switched on in this org.
   * @return true when the config key Previsao_Com_Ensaio says yes
   */
  public static Boolean isOn() {
    return LOBA_AC_Config.isOn(LOBA_AC_Config.REHEARSAL);
  }

  /**
   * Updates the records as the user inside a savepoint, reads the fields back in user mode and rolls back.
   * The records passed in keep the rehearsed values in memory: read them again from the org if needed.
   * @param changes Records to update, all of one object, each with an Id and the new values
   * @param fields Fields to read back (API names; a related field as Relation.Field)
   * @return The values read per record Id, or a refusal with the org's message; nothing is ever saved
   */
  public static Resultado run(List<SObject> changes, List<String> fields) {
    String invalid = check(changes, fields);
    if (invalid != null) {
      return refuse(invalid);
    }
    Resultado result = new Resultado();
    Savepoint point = Database.setSavepoint();
    try {
      Database.update(changes, true, AccessLevel.USER_MODE);
      result.values = read(changes, fields);
    } catch (Exception e) {
      result = refuse(LOBA_PR_Erros.fromException(e));
    } finally {
      Database.rollback(point);
    }
    return result;
  }

  private static String check(List<SObject> changes, List<String> fields) {
    if (changes == null || changes.isEmpty()) {
      return ERROR_EMPTY;
    }
    SObjectType type = changes[0].getSObjectType();
    for (SObject record : changes) {
      if (record == null || record.Id == null) {
        return ERROR_NO_ID;
      }
      if (record.getSObjectType() != type) {
        return ERROR_MIXED;
      }
    }
    if (fields == null || fields.isEmpty()) {
      return ERROR_FIELD;
    }
    for (String field : fields) {
      if (String.isBlank(field) || !FIELD_PATH.matcher(field).matches()) {
        return ERROR_FIELD;
      }
    }
    return null;
  }

  private static Map<Id, Map<String, Object>> read(
    List<SObject> changes,
    List<String> fields
  ) {
    Set<Id> ids = new Set<Id>();
    for (SObject record : changes) {
      ids.add(record.Id);
    }
    String objectName = changes[0].getSObjectType().getDescribe().getName();
    // SOQL refuses a field selected twice (Id, or the same name in another case), so each is selected once.
    Set<String> selected = new Set<String>{ 'id' };
    List<String> columns = new List<String>{ 'Id' };
    for (String field : fields) {
      if (selected.add(field.toLowerCase())) {
        columns.add(field);
      }
    }
    String soql =
      'SELECT ' +
      String.join(columns, ', ') +
      ' FROM ' +
      objectName +
      ' WHERE Id IN :ids';
    Map<Id, Map<String, Object>> values = new Map<Id, Map<String, Object>>();
    for (
      SObject row : Database.queryWithBinds(
        soql,
        new Map<String, Object>{ 'ids' => ids },
        AccessLevel.USER_MODE
      )
    ) {
      Map<String, Object> one = new Map<String, Object>();
      for (String field : fields) {
        one.put(field, valueOf(row, field));
      }
      values.put(row.Id, one);
    }
    return values;
  }

  /** The value of a field, following a dotted path through the related records (null when one is empty). */
  private static Object valueOf(SObject row, String path) {
    SObject current = row;
    List<String> parts = path.split('\\.');
    for (Integer i = 0; i < parts.size() - 1; i++) {
      current = current == null ? null : current.getSObject(parts[i]);
    }
    return current == null ? null : current.get(parts[parts.size() - 1]);
  }

  private static Resultado refuse(String text) {
    Resultado result = new Resultado();
    result.refused = true;
    result.message = text;
    return result;
  }
}
