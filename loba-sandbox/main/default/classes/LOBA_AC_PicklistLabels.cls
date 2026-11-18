/**
 * Picklist API values to their labels. An org's picklists may carry API names that differ from what users see (ASCII
 * names with pt-PT labels, "Nao realizada" → "Não realizada"), so anything shown to a user or a prompt goes through
 * here. Each field is described once per transaction.
 *
 * @example
 * String stage = LOBA_AC_PicklistLabels.labelOf(Opportunity.StageName, deal.StageName);
 */
public with sharing class LOBA_AC_PicklistLabels {
  private static final Map<Schema.SObjectField, Map<String, String>> LABELS_BY_FIELD = new Map<Schema.SObjectField, Map<String, String>>();

  private LOBA_AC_PicklistLabels() {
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
