/**
 * Tests for LOBA_AC_CamposExtra: the configured extra fields, kept when they exist and the user can read them, and shown
 * as «Label: value» lines. Standard Opportunity fields stand for the org's own custom ones, so no org is assumed.
 */
@IsTest
private class LOBA_AC_CamposExtraTest {
  private static final String KEY = LOBA_AC_Config.EXTRA_FIELDS_OPPORTUNITY;

  private static List<LOBA_AC_CamposExtra.Extra> resolve(String configured) {
    LOBA_AC_Config.overrides.put(KEY, configured);
    return LOBA_AC_CamposExtra.resolve('Opportunity', KEY);
  }

  @IsTest
  static void shouldKeepOnlyExistingReadableFields_OnceEach() {
    LOBA_AC_Config.overrides.put(
      KEY,
      'description; NaoExiste__c;Amount;DESCRIPTION;Id'
    );

    List<String> names = LOBA_AC_CamposExtra.names('Opportunity', KEY);

    Assert.areEqual(
      new List<String>{ 'Description', 'Amount' },
      names,
      'The schema spells the names; a missing field and a repeat are left out; an Id is not shown'
    );
  }

  @IsTest
  static void shouldGiveNothing_WhenNothingIsConfiguredOrTheObjectIsUnknown() {
    Assert.isTrue(resolve('').isEmpty(), 'Nothing configured');
    Assert.isTrue(
      LOBA_AC_CamposExtra.resolve('NaoExiste__c', KEY).isEmpty(),
      'Unknown object'
    );
    Assert.isTrue(
      LOBA_AC_CamposExtra.selectFields(null).isEmpty(),
      'No extras'
    );
    Assert.isTrue(LOBA_AC_CamposExtra.lines(null, null).isEmpty(), 'No record');
  }

  @IsTest
  static void shouldSelectALookupThroughItsName() {
    List<LOBA_AC_CamposExtra.Extra> extras = resolve('OwnerId;Description');

    Assert.areEqual(
      new List<String>{ 'Owner.Name', 'Description' },
      LOBA_AC_CamposExtra.selectFields(extras),
      'The lookup is read by the related record Name'
    );
  }

  @IsTest
  static void shouldNotSelectAFieldTwice() {
    List<LOBA_AC_CamposExtra.Extra> extras = resolve('Description;NextStep');

    List<String> fields = LOBA_AC_CamposExtra.withExtras(
      new List<String>{ 'Id', 'NEXTSTEP' },
      extras
    );

    Assert.areEqual(
      new List<String>{ 'Id', 'NEXTSTEP', 'Description' },
      fields,
      'SOQL refuses a field selected twice'
    );
  }

  @IsTest
  static void shouldRenderLinesWithTheFieldsOwnLabel_SkippingEmptyValues() {
    List<LOBA_AC_CamposExtra.Extra> extras = resolve(
      'Description;TotalOpportunityQuantity;IsPrivate;CloseDate;NextStep'
    );
    Opportunity record = new Opportunity(
      Description = 'Entrega em   duas fases',
      TotalOpportunityQuantity = 3.50,
      IsPrivate = false,
      CloseDate = Date.newInstance(2026, 12, 5),
      NextStep = '   '
    );

    List<String> lines = LOBA_AC_CamposExtra.lines(record, extras);

    Assert.areEqual(
      new List<String>{
        Opportunity.Description.getDescribe().getLabel() +
        ': Entrega em duas fases',
        Opportunity.TotalOpportunityQuantity.getDescribe().getLabel() + ': 3.5',
        Opportunity.IsPrivate.getDescribe().getLabel() + ': Não',
        Opportunity.CloseDate.getDescribe().getLabel() + ': 05/12/2026'
      },
      lines,
      'Blank values are skipped; false still shows'
    );
  }

  @IsTest
  static void shouldFormatMoneyPercentAndPicklist() {
    Schema.DescribeFieldResult amount = Opportunity.Amount.getDescribe();
    String currencyCode = UserInfo.getDefaultCurrency();

    Assert.areEqual(
      currencyCode == 'EUR' ? '1 234 €' : '1234 ' + currencyCode,
      LOBA_AC_CamposExtra.format(amount, 1234),
      'Money in the org currency'
    );
    Assert.areEqual(
      '40 %',
      LOBA_AC_CamposExtra.format(Opportunity.Probability.getDescribe(), 40.00),
      'Percent'
    );
    String stage = Opportunity.StageName.getDescribe().getPicklistValues()[0]
      .getValue();
    Assert.areEqual(
      LOBA_AC_PicklistLabels.labelOf(Opportunity.StageName, stage),
      LOBA_AC_CamposExtra.format(Opportunity.StageName.getDescribe(), stage),
      'A picklist shows its label'
    );
    Assert.isNull(LOBA_AC_CamposExtra.format(amount, null), 'Null');
  }

  @IsTest
  static void shouldFormatADatetimeAndShortenALongText() {
    // Shown in the configured zone (Lisbon is on GMT in December), whatever the zone of whoever runs the tests.
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.TIME_ZONE, 'Europe/Lisbon');
    Datetime moment = Datetime.newInstanceGmt(2026, 12, 5, 10, 30, 0);

    String formatted = LOBA_AC_CamposExtra.format(
      Opportunity.CreatedDate.getDescribe(),
      moment
    );
    String longText = LOBA_AC_CamposExtra.format(
      Opportunity.Description.getDescribe(),
      'x'.repeat(LOBA_AC_CamposExtra.MAX_TEXT + 50)
    );

    Assert.isTrue(formatted.startsWith('05/12/2026 10:30'), formatted);
    Assert.areEqual(
      LOBA_AC_CamposExtra.MAX_TEXT + 1,
      longText.length(),
      'Cut with an ellipsis'
    );
  }

  @IsTest
  static void shouldRenderALookupByItsRelatedName() {
    List<LOBA_AC_CamposExtra.Extra> extras = resolve('OwnerId');
    Opportunity record = (Opportunity) JSON.deserialize(
      '{"attributes":{"type":"Opportunity"},"Owner":{"attributes":{"type":"User"},"Name":"Ana Teste"}}',
      Opportunity.class
    );

    List<String> lines = LOBA_AC_CamposExtra.lines(record, extras);

    Assert.areEqual(
      new List<String>{
        Opportunity.OwnerId.getDescribe().getLabel() + ': Ana Teste'
      },
      lines,
      'The related Name'
    );
  }
}
