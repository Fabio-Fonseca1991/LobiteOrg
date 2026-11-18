/**
 * Picklist API values to their labels. LOBA picklists use ASCII API names and pt-PT labels
 * ("Confecao" → "Confeção"), so anything shown to a user or a prompt goes through here.
 * Each field is described once per transaction.
 *
 * @example
 * String stage = LOBA_PR_PicklistLabels.labelOf(Opportunity.StageName, 'Levantamento técnico'); // "Levantamento técnico"
 * Clone of LOBA_PicklistLabels (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_PicklistLabels {
  private static final Map<Schema.SObjectField, Map<String, String>> LABELS_BY_FIELD = new Map<Schema.SObjectField, Map<String, String>>();

  private LOBA_PR_PicklistLabels() {
    // Static methods only.
  }

  /**
   * Label of one picklist value.
   * @param field Picklist field token, e.g. Opportunity.StageName
   * @param value API value
   * @return The label; the value itself when it isn't in the picklist; null for a blank value
   */
  public static String labelOf(Schema.SObjectField field, String value) {
    if (String.isBlank(value)) {
      return null;
    }
    return labels(field).get(value) ?? value;
  }

  /**
   * Labels of a multi-select picklist value.
   * @param field Multi-select picklist field token
   * @param values API values separated by ';'
   * @return The labels in the same order; empty for a blank value
   */
  public static List<String> labelsOf(
    Schema.SObjectField field,
    String values
  ) {
    List<String> result = new List<String>();
    if (String.isBlank(values)) {
      return result;
    }
    for (String value : values.split(';')) {
      result.add(labelOf(field, value));
    }
    return result;
  }

  private static Map<String, String> labels(Schema.SObjectField field) {
    Map<String, String> labelsByValue = LABELS_BY_FIELD.get(field);
    if (labelsByValue == null) {
      labelsByValue = new Map<String, String>();
      for (
        Schema.PicklistEntry entry : field.getDescribe().getPicklistValues()
      ) {
        labelsByValue.put(entry.getValue(), entry.getLabel());
      }
      LABELS_BY_FIELD.put(field, labelsByValue);
    }
    return labelsByValue;
  }
}
