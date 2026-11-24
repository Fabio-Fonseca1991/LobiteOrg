/**
 * Tests for LOBA_AC_Config: the org's words from LOBA_Config_Org__mdt, with defaults and test overrides.
 */
@IsTest
private class LOBA_AC_ConfigTest {
  @IsTest
  static void shouldReadEveryKey() {
    for (
      String key : new List<String>{
        LOBA_AC_Config.STAGE_QUALIFY,
        LOBA_AC_Config.STAGE_DEMO,
        LOBA_AC_Config.STAGE_PROPOSAL,
        LOBA_AC_Config.STAGE_NEGOTIATE,
        LOBA_AC_Config.DECISION_MAKER_ROLE,
        LOBA_AC_Config.VALUE_FIELD,
        LOBA_AC_Config.CLIENT_TYPE
      }
    ) {
      Assert.isTrue(String.isNotBlank(LOBA_AC_Config.get(key)), key);
    }
  }

  @IsTest
  static void shouldNeverReturnNull_ForTheOptionalKeys() {
    // Optional keys default to blank (the org's default Business Hours, no record-type filter); an org's own record
    // may fill them, so the test only asks that a missing record never gives null.
    Assert.isNotNull(
      LOBA_AC_Config.get(LOBA_AC_Config.BUSINESS_HOURS),
      'Business Hours'
    );
    Assert.isNotNull(
      LOBA_AC_Config.get(LOBA_AC_Config.RECORD_TYPES),
      'Record types'
    );
  }

  @IsTest
  static void shouldSplitLists() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.RECORD_TYPES,
      ' Greenfield ; Brownfield;;Outros'
    );

    Assert.areEqual(
      new List<String>{ 'Greenfield', 'Brownfield', 'Outros' },
      LOBA_AC_Config.getList(LOBA_AC_Config.RECORD_TYPES),
      'Trimmed, without blanks'
    );
  }

  @IsTest
  static void shouldGiveAnEmptyList_WhenBlank() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.RECORD_TYPES, '');

    Assert.isTrue(
      LOBA_AC_Config.getList(LOBA_AC_Config.RECORD_TYPES).isEmpty(),
      'No record types'
    );
  }

  @IsTest
  static void shouldNameTheKeyStages() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.STAGE_PROPOSAL, 'P');
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.STAGE_NEGOTIATE, 'N');

    Assert.areEqual(
      new Set<String>{ 'P', 'N' },
      LOBA_AC_Config.keyStages(),
      'Proposal and negotiation'
    );
  }

  @IsTest
  static void shouldReadTheValueField_ElseAmount() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.VALUE_FIELD, 'ExpectedRevenue');
    Opportunity withAmountOnly = new Opportunity(Amount = 100);

    Assert.areEqual(100, LOBA_AC_Config.value(withAmountOnly), 'Falls back');
    Assert.isNull(LOBA_AC_Config.value(null), 'No record');

    LOBA_AC_Config.overrides.put(LOBA_AC_Config.VALUE_FIELD, 'Amount');
    Assert.areEqual(100, LOBA_AC_Config.value(withAmountOnly), 'Amount');

    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.VALUE_FIELD,
      'TotalOpportunityQuantity'
    );
    Assert.areEqual(
      50,
      LOBA_AC_Config.value(
        new Opportunity(Amount = 100, TotalOpportunityQuantity = 50)
      ),
      'The configured field'
    );
    Assert.areEqual(
      100,
      LOBA_AC_Config.value(
        new Opportunity(Amount = 100, TotalOpportunityQuantity = 0)
      ),
      'A zero formula falls back to Amount'
    );
  }

  @IsTest
  static void shouldHaveNoExtraFieldsByDefault() {
    Assert.isTrue(
      LOBA_AC_Config.getLongList(LOBA_AC_Config.EXTRA_FIELDS_OPPORTUNITY)
        .isEmpty(),
      'No extra Opportunity fields'
    );
    Assert.isTrue(
      LOBA_AC_Config.getLongList(LOBA_AC_Config.EXTRA_FIELDS_QUOTE).isEmpty(),
      'No extra Quote fields'
    );
  }

  @IsTest
  static void shouldJoinALongList_FromItsContinuationKeys() {
    String key = LOBA_AC_Config.EXTRA_FIELDS_QUOTE;
    LOBA_AC_Config.overrides.put(key, 'Description; Tax');
    LOBA_AC_Config.overrides.put(key + '_2', 'Phone;description');
    LOBA_AC_Config.overrides.put(key + '_4', 'Email');

    Assert.areEqual(
      new List<String>{ 'Description', 'Tax', 'Phone', 'Email' },
      LOBA_AC_Config.getLongList(key),
      'Parts in order, a repeat (any case) once, a missing part skipped'
    );
  }
}
