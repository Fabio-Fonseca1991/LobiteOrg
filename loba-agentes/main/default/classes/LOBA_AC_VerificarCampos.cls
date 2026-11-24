/**
 * The field part of the settings self-check (LOBA_AC_VerificarConfig): every configured field must exist on its object,
 * be readable by the person running the check (the keys the agents only read) or editable by him (the keys the agents
 * write). Access is the platform's describe for the running user. Split out of LOBA_AC_VerificarConfig to keep both
 * classes small; it is not an agent action.
 */
public with sharing class LOBA_AC_VerificarCampos {
  private static final Set<String> NUMERIC_TYPES = new Set<String>{
    'CURRENCY',
    'DOUBLE',
    'INTEGER',
    'LONG',
    'PERCENT'
  };

  /** Field maps already described in this transaction, by object name. */
  private static Map<String, Map<String, Schema.SObjectField>> fieldMaps = new Map<String, Map<String, Schema.SObjectField>>();

  private LOBA_AC_VerificarCampos() {
    // Static methods only.
  }

  /**
   * Adds one sentence per problem found in the field keys: a field that does not exist, that cannot be read (read keys)
   * or edited (write keys) by the running user, a value field that is not a number, an asset field that is not a lookup
   * to Asset. A long list is checked part by part so the sentence names the part (key_2 ...).
   * @param found The list the sentences are added to; each starts with «Chave: »
   */
  public static void check(List<String> found) {
    Boolean read = false;
    Boolean edit = true;
    // Read by the readers (summaries, lists).
    longList(
      found,
      LOBA_AC_Config.EXTRA_FIELDS_OPPORTUNITY,
      'Opportunity',
      read
    );
    longList(found, LOBA_AC_Config.EXTRA_FIELDS_QUOTE, 'Quote', read);
    longList(found, LOBA_AC_Config.ASSET_EXTRA_FIELDS, 'Asset', read);
    single(found, LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD, 'Quote', read);
    single(found, LOBA_AC_Config.QUOTE_MISSING_FIELD, 'Quote', read);
    single(found, LOBA_AC_Config.PRODUCT_STOCK_FIELD, 'Product2', read);
    single(found, LOBA_AC_Config.ASSET_STATE_FIELD, 'Asset', read);
    // Written by the agents.
    longList(found, LOBA_AC_Config.QUOTE_CONDITION_FIELDS, 'Quote', edit);
    longList(found, LOBA_AC_Config.DEAL_WRITE_FIELDS, 'Opportunity', edit);
    plainList(found, LOBA_AC_Config.QUOTE_FIELDS_AFTER_PRESENTING, 'Quote');
    plainList(found, LOBA_AC_Config.QUOTE_REFUSAL_FIELDS, 'Quote');
    plainList(found, LOBA_AC_Config.LOSS_FIELDS, 'Opportunity');
    single(found, LOBA_AC_Config.QUOTE_DISCOUNT_FIELD, 'Quote', edit);
    single(found, LOBA_AC_Config.LINE_ASSET_FIELD, 'OpportunityLineItem', edit);
    checkValueField(found);
    checkLineAssetType(found);
  }

  private static void longList(
    List<String> found,
    String key,
    String objectName,
    Boolean edit
  ) {
    for (Integer part = 1; part <= LOBA_AC_Config.EXTRA_PARTS; part++) {
      String partKey = part == 1 ? key : key + '_' + part;
      checkField(
        found,
        partKey,
        LOBA_AC_Config.getList(partKey),
        objectName,
        edit
      );
    }
  }

  /** A list that is written (the rep fills it in), so the user must be able to edit each field. */
  private static void plainList(
    List<String> found,
    String key,
    String objectName
  ) {
    checkField(found, key, LOBA_AC_Config.getList(key), objectName, true);
  }

  private static void single(
    List<String> found,
    String key,
    String objectName,
    Boolean edit
  ) {
    String value = LOBA_AC_Config.get(key);
    List<String> names = new List<String>();
    if (String.isNotBlank(value)) {
      names.add(value.trim());
    }
    checkField(found, key, names, objectName, edit);
  }

  private static void checkField(
    List<String> found,
    String key,
    List<String> names,
    String objectName,
    Boolean edit
  ) {
    Map<String, Schema.SObjectField> fields = fieldsOf(objectName);
    for (String name : names) {
      Schema.SObjectField token = fields.get(name);
      if (token == null) {
        found.add(
          key + ': o campo «' + name + '» não existe em ' + objectName + '.'
        );
        continue;
      }
      Schema.DescribeFieldResult field = token.getDescribe();
      if (edit && !field.isUpdateable()) {
        found.add(
          key +
            ': o campo «' +
            name +
            '» de ' +
            objectName +
            ' não é editável por ti (fórmula, só de leitura ou sem permissão); o agente não o conseguiria escrever.'
        );
      } else if (!edit && !field.isAccessible()) {
        found.add(
          key +
            ': não tens acesso de leitura ao campo «' +
            name +
            '» de ' +
            objectName +
            '; ficaria de fora das respostas.'
        );
      }
    }
  }

  /** The deal's value field must exist and hold a number, or the totals and the ranking would be wrong. */
  private static void checkValueField(List<String> found) {
    String name = LOBA_AC_Config.get(LOBA_AC_Config.VALUE_FIELD);
    if (String.isBlank(name)) {
      return;
    }
    String key = LOBA_AC_Config.VALUE_FIELD;
    Schema.SObjectField token = fieldsOf('Opportunity').get(name.trim());
    if (token == null) {
      found.add(key + ': o campo «' + name + '» não existe em Opportunity.');
    } else if (
      !NUMERIC_TYPES.contains(
        String.valueOf(token.getDescribe().getType()).toUpperCase()
      )
    ) {
      found.add(
        key +
          ': o campo «' +
          name +
          '» de Opportunity não é um número nem uma moeda; o valor dos negócios não se podia somar.'
      );
    } else if (!token.getDescribe().isAccessible()) {
      found.add(
        key +
          ': não tens acesso de leitura ao campo «' +
          name +
          '» de Opportunity; os negócios apareceriam sem valor.'
      );
    }
  }

  /** The line's asset field must point to an Asset, or a vehicle swap could not be written. */
  private static void checkLineAssetType(List<String> found) {
    String name = LOBA_AC_Config.get(LOBA_AC_Config.LINE_ASSET_FIELD);
    if (String.isBlank(name)) {
      return;
    }
    Schema.SObjectField token = fieldsOf('OpportunityLineItem')
      .get(name.trim());
    if (token == null) {
      return; // Already reported as missing.
    }
    Boolean toAsset = false;
    for (Schema.SObjectType target : token.getDescribe().getReferenceTo()) {
      toAsset = toAsset || target == Asset.SObjectType;
    }
    if (!toAsset) {
      found.add(
        LOBA_AC_Config.LINE_ASSET_FIELD +
          ': o campo «' +
          name +
          '» de OpportunityLineItem não é uma relação com Asset.'
      );
    }
  }

  /** An object's fields by name (the platform ignores case); empty when the object does not exist. */
  private static Map<String, Schema.SObjectField> fieldsOf(String objectName) {
    if (!fieldMaps.containsKey(objectName)) {
      Schema.SObjectType type = Schema.getGlobalDescribe().get(objectName);
      fieldMaps.put(
        objectName,
        type == null
          ? new Map<String, Schema.SObjectField>()
          : type.getDescribe().fields.getMap()
      );
    }
    return fieldMaps.get(objectName);
  }
}
