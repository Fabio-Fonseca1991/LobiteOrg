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

  /** Every key of the proposal-writing side: each must read as a string, never null, without any record. */
  private static List<String> writingKeys() {
    return new List<String>{
      LOBA_AC_Config.QUOTE_STATUS_DRAFT,
      LOBA_AC_Config.QUOTE_STATUS_IN_REVIEW,
      LOBA_AC_Config.QUOTE_STATUS_REJECTED,
      LOBA_AC_Config.QUOTE_STATUS_PRESENTED,
      LOBA_AC_Config.QUOTE_STATUS_ACCEPTED,
      LOBA_AC_Config.QUOTE_STATUS_DENIED,
      LOBA_AC_Config.QUOTE_EDITABLE_STATUSES,
      LOBA_AC_Config.QUOTE_RECORD_TYPES,
      LOBA_AC_Config.QUOTE_STAGES,
      LOBA_AC_Config.QUOTE_CONDITION_FIELDS,
      LOBA_AC_Config.QUOTE_FIELDS_AFTER_PRESENTING,
      LOBA_AC_Config.QUOTE_REFUSAL_FIELDS,
      LOBA_AC_Config.PDF_STATUSES,
      LOBA_AC_Config.LOSS_FIELDS,
      LOBA_AC_Config.DEAL_WRITE_FIELDS,
      LOBA_AC_Config.ASSET_EXTRA_FIELDS,
      LOBA_AC_Config.QUOTE_DISCOUNT_FIELD,
      LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD,
      LOBA_AC_Config.QUOTE_MISSING_FIELD,
      LOBA_AC_Config.PRODUCT_STOCK_FIELD,
      LOBA_AC_Config.NEW_QUOTE_WARNING,
      LOBA_AC_Config.QUOTE_PDF_PAGE,
      LOBA_AC_Config.STAGE_WON,
      LOBA_AC_Config.STAGE_LOST,
      LOBA_AC_Config.LINE_ASSET_FIELD,
      LOBA_AC_Config.ASSET_STATE_FIELD,
      LOBA_AC_Config.REHEARSAL
    };
  }

  @IsTest
  static void shouldGiveEveryWritingKeyAValue_WithoutAnyRecord() {
    for (String key : writingKeys()) {
      LOBA_AC_Config.overrides.remove(key);
      Assert.isNotNull(LOBA_AC_Config.get(key), key);
    }
  }

  @IsTest
  static void shouldDefaultTheStatusRolesAndStagesToTheStandardValues() {
    Assert.areEqual(
      'Draft',
      LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_DRAFT)
    );
    Assert.areEqual(
      'In Review',
      LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_IN_REVIEW)
    );
    Assert.areEqual(
      'Rejected',
      LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_REJECTED)
    );
    Assert.areEqual(
      'Presented',
      LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_PRESENTED)
    );
    Assert.areEqual(
      'Accepted',
      LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_ACCEPTED)
    );
    Assert.areEqual(
      'Denied',
      LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_DENIED)
    );
    Assert.areEqual('Closed Won', LOBA_AC_Config.get(LOBA_AC_Config.STAGE_WON));
    Assert.areEqual(
      'Closed Lost',
      LOBA_AC_Config.get(LOBA_AC_Config.STAGE_LOST)
    );
    Assert.areEqual(
      new List<String>{ 'ExpirationDate' },
      LOBA_AC_Config.getLongList(LOBA_AC_Config.QUOTE_CONDITION_FIELDS),
      'The only standard condition'
    );
  }

  @IsTest
  static void shouldDefaultTheOptionalWritingKeysToBlank() {
    for (
      String key : new List<String>{
        LOBA_AC_Config.QUOTE_RECORD_TYPES,
        LOBA_AC_Config.QUOTE_STAGES,
        LOBA_AC_Config.QUOTE_FIELDS_AFTER_PRESENTING,
        LOBA_AC_Config.QUOTE_REFUSAL_FIELDS,
        LOBA_AC_Config.LOSS_FIELDS,
        LOBA_AC_Config.DEAL_WRITE_FIELDS,
        LOBA_AC_Config.ASSET_EXTRA_FIELDS,
        LOBA_AC_Config.QUOTE_DISCOUNT_FIELD,
        LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD,
        LOBA_AC_Config.QUOTE_MISSING_FIELD,
        LOBA_AC_Config.PRODUCT_STOCK_FIELD,
        LOBA_AC_Config.NEW_QUOTE_WARNING,
        LOBA_AC_Config.QUOTE_PDF_PAGE,
        LOBA_AC_Config.LINE_ASSET_FIELD,
        LOBA_AC_Config.ASSET_STATE_FIELD,
        LOBA_AC_Config.REHEARSAL
      }
    ) {
      Assert.areEqual('', LOBA_AC_Config.get(key), key);
    }
  }

  @IsTest
  static void shouldMakeTheEditableStatusesFollowDraftAndRejected() {
    Assert.areEqual(
      new Set<String>{ 'Draft', 'Rejected' },
      LOBA_AC_Config.editableStatuses(),
      'Standard values'
    );

    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_STATUS_DRAFT, 'Rascunho');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_STATUS_REJECTED,
      'Não Aprovada'
    );

    Assert.areEqual(
      new Set<String>{ 'Rascunho', 'Não Aprovada' },
      LOBA_AC_Config.editableStatuses(),
      'The derived default follows the two roles'
    );
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_EDITABLE_STATUSES,
      'Rascunho'
    );
    Assert.areEqual(
      new Set<String>{ 'Rascunho' },
      LOBA_AC_Config.editableStatuses(),
      'An own list wins'
    );
  }

  @IsTest
  static void shouldMakeTheStatusesWithPdfFollowPresentedAndAccepted() {
    Assert.areEqual(
      new List<String>{ 'Presented', 'Accepted' },
      LOBA_AC_Config.getList(LOBA_AC_Config.PDF_STATUSES),
      'Standard values'
    );

    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_STATUS_PRESENTED, 'Ap');
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_STATUS_ACCEPTED, 'Ac');

    Assert.areEqual(
      new List<String>{ 'Ap', 'Ac' },
      LOBA_AC_Config.getList(LOBA_AC_Config.PDF_STATUSES),
      'Follows the two roles'
    );
  }

  @IsTest
  static void shouldJoinTheLongWritingLists_FromTheirContinuationKeys() {
    String key = LOBA_AC_Config.QUOTE_CONDITION_FIELDS;
    LOBA_AC_Config.overrides.put(key, 'ExpirationDate;Tax');
    LOBA_AC_Config.overrides.put(key + '_2', 'Phone');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.DEAL_WRITE_FIELDS + '_5',
      'NextStep'
    );

    Assert.areEqual(
      new List<String>{ 'ExpirationDate', 'Tax', 'Phone' },
      LOBA_AC_Config.getLongList(key)
    );
    Assert.areEqual(
      new List<String>{ 'NextStep' },
      LOBA_AC_Config.getLongList(LOBA_AC_Config.DEAL_WRITE_FIELDS),
      'A continuation counts even when the first part is blank'
    );
  }

  @IsTest
  static void shouldReadASwitch_WithoutCaseOrAccents() {
    for (
      String yes : new List<String>{
        'Sim',
        'sim',
        'S',
        's',
        'SÍM',
        'true',
        'TRUE',
        '1',
        'Yes',
        ' sim '
      }
    ) {
      LOBA_AC_Config.overrides.put(LOBA_AC_Config.REHEARSAL, yes);
      Assert.isTrue(LOBA_AC_Config.isOn(LOBA_AC_Config.REHEARSAL), yes);
    }
    for (
      String no : new List<String>{
        'Não',
        'nao',
        'false',
        '0',
        'no',
        '',
        'talvez'
      }
    ) {
      LOBA_AC_Config.overrides.put(LOBA_AC_Config.REHEARSAL, no);
      Assert.isFalse(LOBA_AC_Config.isOn(LOBA_AC_Config.REHEARSAL), no);
    }
    Assert.isFalse(LOBA_AC_Config.isOn('Chave_Desconhecida'), 'Unknown key');
  }

  @IsTest
  static void shouldBeOff_ByDefault() {
    Assert.isFalse(LOBA_AC_Config.isOn(LOBA_AC_Config.REHEARSAL), 'Off');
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

  @IsTest
  static void shouldDefaultTheDeleteKeys() {
    Assert.isTrue(
      LOBA_AC_Config.isOn(LOBA_AC_Config.CAPABILITY_DELETE_ACTIVITY),
      'Deleting is on by default'
    );
    Assert.areEqual(
      '31',
      LOBA_AC_Config.get(LOBA_AC_Config.DELETE_WINDOW_DAYS)
    );
    Assert.areEqual(
      '',
      LOBA_AC_Config.get(LOBA_AC_Config.DELETE_PROTECTED_SUBJECTS)
    );
    Assert.isFalse(
      LOBA_AC_Config.isOn(LOBA_AC_Config.DELETE_MEETING_WITH_GUESTS),
      'Guests: off'
    );
    Assert.areEqual('', LOBA_AC_Config.get(LOBA_AC_Config.TIME_ZONE));
  }

  @IsTest
  static void shouldTurnDeletingOff_WhenTheSwitchSaysNo() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.CAPABILITY_DELETE_ACTIVITY,
      'não'
    );

    Assert.isFalse(
      LOBA_AC_Config.isOn(LOBA_AC_Config.CAPABILITY_DELETE_ACTIVITY)
    );
  }

  @IsTest
  static void shouldReadAPositiveInteger_ElseTheFallback() {
    String key = LOBA_AC_Config.DELETE_WINDOW_DAYS;
    Assert.areEqual(31, LOBA_AC_Config.getPositiveInteger(key, 31), 'Default');
    LOBA_AC_Config.overrides.put(key, ' 7 ');
    Assert.areEqual(7, LOBA_AC_Config.getPositiveInteger(key, 31), 'Trimmed');
    for (
      String bad : new List<String>{
        '',
        '0',
        '-3',
        'abc',
        '1.5',
        '99999999999999999999'
      }
    ) {
      LOBA_AC_Config.overrides.put(key, bad);
      Assert.areEqual(
        20,
        LOBA_AC_Config.getPositiveInteger(key, 20),
        'Fallback for «' + bad + '»'
      );
    }
    Assert.areEqual(
      20,
      LOBA_AC_Config.getPositiveInteger('Chave_Desconhecida', 20),
      'Unknown key'
    );
  }

  @IsTest
  static void shouldKeepThePlannerSwitchedOffAndTheOtherPlannerKeysOn_ByDefault() {
    Assert.isFalse(
      LOBA_AC_Config.isOn(LOBA_AC_Config.CAPABILITY_PLANNER),
      'The planner is off without a record'
    );
    Assert.isTrue(
      LOBA_AC_Config.isOn(LOBA_AC_Config.PLAN_ONE_PLACE_PER_DAY),
      'One place a day is on'
    );
    Assert.isTrue(
      LOBA_AC_Config.isOn(LOBA_AC_Config.PLAN_SKIP_PLANNED),
      'Skip planned is on'
    );
    Assert.areEqual(
      '1;2;3;4;5',
      LOBA_AC_Config.get(LOBA_AC_Config.PLAN_DAYS),
      'Working days'
    );
    Assert.areEqual(
      new List<String>{ '10:00', '11:30', '14:30', '16:30' },
      LOBA_AC_Config.getList(LOBA_AC_Config.PLAN_VISIT_SLOTS),
      'Visit times'
    );
    Assert.areEqual(
      6,
      LOBA_AC_Config.getPositiveInteger(LOBA_AC_Config.PLAN_TASKS_PER_DAY, 1),
      'Tasks a day'
    );
    Assert.areEqual(
      '',
      LOBA_AC_Config.get(LOBA_AC_Config.PLAN_NO_VISIT_PLACES),
      'No place without visits'
    );
  }

  @IsTest
  static void shouldGiveTheDefaultOfAKey_EvenWhenAnOverrideIsSet() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_MAX_KM, '999');

    Assert.areEqual(
      '50',
      LOBA_AC_Config.defaultValue(LOBA_AC_Config.PLAN_MAX_KM),
      'The default, not the override'
    );
    Assert.areEqual(
      '999',
      LOBA_AC_Config.get(LOBA_AC_Config.PLAN_MAX_KM),
      'get() still reads the override'
    );
    Assert.areEqual(
      'Draft;Rejected',
      LOBA_AC_Config.defaultValue(LOBA_AC_Config.QUOTE_EDITABLE_STATUSES),
      'The derived defaults too'
    );
    Assert.isNull(LOBA_AC_Config.defaultValue('Chave_Desconhecida'), 'Unknown');
  }

  @IsTest
  static void shouldIgnoreTheOrgsRecords_UnderTestByDefault() {
    // A client org has its own records (Etapa_Proposta and the rest); a package test must not depend on them.
    for (
      String key : new List<String>{
        LOBA_AC_Config.STAGE_PROPOSAL,
        LOBA_AC_Config.DECISION_MAKER_ROLE,
        LOBA_AC_Config.TIME_ZONE,
        LOBA_AC_Config.PDF_STATUSES
      }
    ) {
      Assert.areEqual(
        LOBA_AC_Config.defaultValue(key),
        LOBA_AC_Config.get(key),
        'The default, whatever the org says: ' + key
      );
    }
  }

  @IsTest
  static void shouldReadTheOrgsRecords_WhenATestTurnsTheReadingOn() {
    LOBA_AC_Config.useOrgRecords = true;
    Map<String, LOBA_Config_Org__mdt> rows = LOBA_Config_Org__mdt.getAll();

    for (LOBA_Config_Org__mdt row : rows.values()) {
      if (String.isNotBlank(row.LOBA_Valor__c)) {
        Assert.areEqual(
          row.LOBA_Valor__c.trim(),
          LOBA_AC_Config.get(row.DeveloperName),
          'The org\'s record: ' + row.DeveloperName
        );
      }
    }
    if (!rows.containsKey(LOBA_AC_Config.PLAN_MAX_KM)) {
      Assert.areEqual(
        '50',
        LOBA_AC_Config.get(LOBA_AC_Config.PLAN_MAX_KM),
        'No record: the default'
      );
    }
  }
}
