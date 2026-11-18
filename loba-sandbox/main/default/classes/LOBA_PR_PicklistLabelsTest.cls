/**
 * Tests for LOBA_PR_PicklistLabels against the LOBA picklists (ASCII API names, pt-PT labels).
 * Clone of LOBA_PicklistLabelsTest (Quotation Manager v28), 2026-11-18.
 */
@IsTest
private class LOBA_PR_PicklistLabelsTest {
  @IsTest
  static void shouldReturnLabel_WhenValueExists() {
    Assert.areEqual(
      'Elétrica',
      LOBA_PR_PicklistLabels.labelOf(Opportunity.LOBA_Energia__c, 'Eletrica'),
      'pt-PT label of an ASCII value'
    );
  }

  @IsTest
  static void shouldReturnValue_WhenValueIsUnknown() {
    Assert.areEqual(
      'Inexistente',
      LOBA_PR_PicklistLabels.labelOf(Opportunity.StageName, 'Inexistente'),
      'Unknown value as is'
    );
  }

  @IsTest
  static void shouldReturnNull_WhenValueIsBlank() {
    Assert.isNull(
      LOBA_PR_PicklistLabels.labelOf(Opportunity.StageName, ' '),
      'Blank gives null'
    );
  }

  @IsTest
  static void shouldReturnLabelsInOrder_WhenMultiSelect() {
    Assert.areEqual(
      new List<String>{ 'Pequeno-almoço buffet', 'À la carte' },
      LOBA_PR_PicklistLabels.labelsOf(
        Opportunity.LOBA_Tipo_Servico__c,
        'Pequeno-almoco buffet;A la carte'
      ),
      'Multi-select labels'
    );
  }

  @IsTest
  static void shouldReturnEmptyList_WhenMultiSelectIsBlank() {
    Assert.isTrue(
      LOBA_PR_PicklistLabels.labelsOf(Opportunity.LOBA_Tipo_Servico__c, null)
        .isEmpty(),
      'No values'
    );
  }
}
