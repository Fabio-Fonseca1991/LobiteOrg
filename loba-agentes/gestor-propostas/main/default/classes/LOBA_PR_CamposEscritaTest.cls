/**
 * Tests for LOBA_PR_CamposEscrita: «Rótulo: valor» turned into typed field values. Only standard fields of an empty org
 * are used (Opportunity, Quote, Account, Event), listed through an overridden config key; the text names fields by API
 * name wherever the label depends on the user's language.
 */
@IsTest
private class LOBA_PR_CamposEscritaTest {
  private static final String KEY = 'Teste_Campos_Escrita';

  private static LOBA_PR_CamposEscrita.Result parse(
    String objectName,
    String fields,
    String text
  ) {
    LOBA_AC_Config.overrides.put(KEY, fields);
    return LOBA_PR_CamposEscrita.parse(objectName, KEY, text, false);
  }

  private static Schema.DescribeFieldResult describe(
    String objectName,
    String field
  ) {
    return Schema.describeSObjects(new List<String>{ objectName })[0]
      .fields.getMap()
      .get(field)
      .getDescribe();
  }

  private static String errorsOf(LOBA_PR_CamposEscrita.Result result) {
    return String.join(result.errors, ' | ');
  }

  @IsTest
  static void shouldTypeEveryKindOfField_WhenTheTextNamesThem() {
    String label = describe('Opportunity', 'LeadSource').getPicklistValues()[0]
      .getLabel();

    LOBA_PR_CamposEscrita.Result result = parse(
      'Opportunity',
      'CloseDate;Probability;Amount;IsPrivate;LeadSource;Name',
      'CloseDate: 15/12/2030; Probability: 8 %; Amount: 1 200,50; IsPrivate: sim; LeadSource: ' +
        label.toUpperCase() +
        '; Name: Frota da Maria'
    );

    Assert.areEqual('', errorsOf(result), 'No error');
    Assert.areEqual(
      Date.newInstance(2030, 12, 15),
      result.values.get('CloseDate')
    );
    Assert.areEqual(8, result.values.get('Probability'));
    Assert.areEqual(1200.50, result.values.get('Amount'));
    Assert.areEqual(true, result.values.get('IsPrivate'));
    Assert.areEqual(
      describe('Opportunity', 'LeadSource').getPicklistValues()[0].getValue(),
      result.values.get('LeadSource'),
      'A picklist is stored by its API value'
    );
    Assert.areEqual('Frota da Maria', result.values.get('Name'));
    Assert.areEqual(
      new List<String>{
        'CloseDate',
        'Probability',
        'Amount',
        'IsPrivate',
        'LeadSource',
        'Name'
      },
      result.order,
      'The order of the text'
    );
  }

  @IsTest
  static void shouldReadNumbersInPortugueseForms() {
    Map<String, Decimal> wanted = new Map<String, Decimal>{
      '1 200,50' => 1200.50,
      '20 000' => 20000,
      '20.000' => 20000,
      '48' => 48,
      '1.5' => 1.5,
      '1.200,5' => 1200.5,
      '12 €' => 12,
      '1 200,50 euros' => 1200.50,
      '-5' => -5,
      '1 200' => 1200
    };
    for (String input : wanted.keySet()) {
      LOBA_PR_CamposEscrita.Result result = parse(
        'Opportunity',
        'Amount',
        'Amount: ' + input
      );
      Assert.areEqual('', errorsOf(result), 'No error for ' + input);
      Assert.areEqual(
        wanted.get(input),
        result.values.get('Amount'),
        'Value of ' + input
      );
    }
  }

  @IsTest
  static void shouldRefuseANumber_WhenItIsNotOneOrHasTooManyDecimals() {
    Assert.isTrue(
      errorsOf(parse('Opportunity', 'Amount', 'Amount: muito'))
        .contains('número'),
      'Words are not a number'
    );
    Assert.isTrue(
      errorsOf(parse('Opportunity', 'Amount', 'Amount: 1,234'))
        .contains('casas'),
      'A currency keeps two decimals'
    );
    Assert.isTrue(
      parse('Opportunity', 'Amount', 'Amount: 1,234').values.isEmpty(),
      'Nothing is kept'
    );
  }

  @IsTest
  static void shouldKeepAWholeNumberAsInteger_AndRefuseADecimal() {
    LOBA_PR_CamposEscrita.Result ok = parse(
      'Account',
      'NumberOfEmployees',
      'NumberOfEmployees: 48'
    );
    Assert.areEqual(48, ok.values.get('NumberOfEmployees'));
    Assert.isTrue(ok.values.get('NumberOfEmployees') instanceof Integer);

    Assert.isTrue(
      errorsOf(parse('Account', 'NumberOfEmployees', 'NumberOfEmployees: 4,5'))
        .contains('inteiro'),
      'A whole number is needed'
    );
  }

  @IsTest
  static void shouldReadYesAndNo_ForACheckbox() {
    for (String yes : new List<String>{ 'sim', 'Sim', 'S', 'true', '1' }) {
      Assert.areEqual(
        true,
        parse('Opportunity', 'IsPrivate', 'IsPrivate: ' + yes)
          .values.get('IsPrivate'),
        yes
      );
    }
    for (String no : new List<String>{ 'não', 'nao', 'Não', 'false', '0' }) {
      Assert.areEqual(
        false,
        parse('Opportunity', 'IsPrivate', 'IsPrivate: ' + no)
          .values.get('IsPrivate'),
        no
      );
    }
    Assert.isTrue(
      errorsOf(parse('Opportunity', 'IsPrivate', 'IsPrivate: talvez'))
        .contains('sim ou não'),
      'Anything else is refused'
    );
  }

  @IsTest
  static void shouldReadDates_InIsoNumericAndWordForms() {
    Date tomorrow = LOBA_AC_DataHora.lisbonDay(Datetime.now()).addDays(1);
    Map<String, Date> wanted = new Map<String, Date>{
      '2030-12-15' => Date.newInstance(2030, 12, 15),
      '15/12/2030' => Date.newInstance(2030, 12, 15),
      '15 de dezembro de 2030' => Date.newInstance(2030, 12, 15)
    };
    for (String input : wanted.keySet()) {
      Assert.areEqual(
        wanted.get(input),
        parse('Opportunity', 'CloseDate', 'CloseDate: ' + input)
          .values.get('CloseDate'),
        input
      );
    }
    Assert.areEqual(
      tomorrow,
      parse('Opportunity', 'CloseDate', 'CloseDate: amanhã')
        .values.get('CloseDate'),
      'The user\'s words'
    );
    Assert.isTrue(
      errorsOf(parse('Opportunity', 'CloseDate', 'CloseDate: 31/02/2030'))
        .contains('data'),
      'A day that does not exist'
    );
  }

  @IsTest
  static void shouldReadADatetime_WithItsTime() {
    Datetime expected = LOBA_AC_DataHora.lisbon(
      Date.newInstance(2030, 12, 15),
      Time.newInstance(10, 30, 0, 0)
    );

    Assert.areEqual(
      expected,
      parse('Event', 'StartDateTime', 'StartDateTime: 15/12/2030 às 10h30')
        .values.get('StartDateTime')
    );
    Assert.areEqual(
      expected,
      parse('Event', 'StartDateTime', 'StartDateTime: 2030-12-15 10:30')
        .values.get('StartDateTime')
    );
    Assert.isTrue(
      errorsOf(parse('Event', 'StartDateTime', 'StartDateTime: 15/12/2030'))
        .contains('hora'),
      'A moment needs its time'
    );
  }

  @IsTest
  static void shouldMatchAPicklist_WithoutCaseOrAccents_AndListTheAllowedOnes() {
    Schema.PicklistEntry first = describe('Opportunity', 'LeadSource')
      .getPicklistValues()[0];

    Assert.areEqual(
      first.getValue(),
      parse(
          'Opportunity',
          'LeadSource',
          'LeadSource: ' + first.getValue().toLowerCase()
        )
        .values.get('LeadSource'),
      'By the API value'
    );
    LOBA_PR_CamposEscrita.Result refused = parse(
      'Opportunity',
      'LeadSource',
      'LeadSource: zzzz'
    );
    Assert.isTrue(refused.values.isEmpty());
    Assert.isTrue(
      errorsOf(refused).contains(first.getLabel()),
      'The allowed labels are listed: ' + errorsOf(refused)
    );
  }

  @IsTest
  static void shouldMatchAPicklistByAUniquePartOfItsLabel_AndNameTheCandidatesWhenSeveralFit() {
    List<Schema.PicklistEntry> entries = describe('Opportunity', 'LeadSource')
      .getPicklistValues();
    List<String> plains = new List<String>();
    for (Schema.PicklistEntry entry : entries) {
      plains.add(LOBA_AC_Pesquisa.plain(entry.getLabel()));
    }
    // Windows of three letters inside a label: one only that label has, and one that several labels have.
    String uniquePart;
    Integer uniqueIndex;
    String sharedPart;
    for (Integer n = 0; n < plains.size(); n++) {
      for (Integer i = 0; i + 3 <= plains[n].length(); i++) {
        String part = plains[n].substring(i, i + 3);
        Integer hits = 0;
        for (String plain : plains) {
          hits += plain.contains(part) ? 1 : 0;
        }
        if (part.contains(' ') || part == plains[n]) {
          continue;
        }
        if (uniquePart == null && hits == 1) {
          uniquePart = part;
          uniqueIndex = n;
        }
        sharedPart = sharedPart == null && hits > 1 ? part : sharedPart;
      }
    }

    Assert.areEqual(
      entries[uniqueIndex].getValue(),
      parse('Opportunity', 'LeadSource', 'LeadSource: ' + uniquePart)
        .values.get('LeadSource'),
      'The part ' + uniquePart + ' points to one label'
    );
    if (sharedPart != null) {
      LOBA_PR_CamposEscrita.Result several = parse(
        'Opportunity',
        'LeadSource',
        'LeadSource: ' + sharedPart
      );
      Assert.isTrue(several.values.isEmpty());
      Assert.isTrue(
        errorsOf(several).contains('vários valores'),
        errorsOf(several)
      );
    }
  }

  @IsTest
  static void shouldNameTheCandidates_WhenAPartFitsSeveralPicklistValues() {
    // Closed Won and Closed Lost, in the standard stages of any org.
    LOBA_PR_CamposEscrita.Result several = parse(
      'Opportunity',
      'StageName',
      'StageName: closed'
    );

    Assert.isTrue(several.values.isEmpty());
    Assert.isTrue(
      errorsOf(several).contains('vários valores'),
      errorsOf(several)
    );
  }

  @IsTest
  static void shouldRefuseATextThatIsTooLong() {
    LOBA_PR_CamposEscrita.Result result = parse(
      'Opportunity',
      'Name',
      'Name: ' + 'x'.repeat(describe('Opportunity', 'Name').getLength() + 1)
    );

    Assert.isTrue(result.values.isEmpty());
    Assert.isTrue(errorsOf(result).contains('máximo'), errorsOf(result));
  }

  @IsTest
  static void shouldMatchALabel_ByLabelApiNameAndPartWithoutCaseOrAccents() {
    String closeLabel = describe('Opportunity', 'CloseDate').getLabel();
    String createdLabel = describe('Opportunity', 'CreatedDate').getLabel();
    String fields = 'CloseDate;CreatedDate';
    Date day = Date.newInstance(2030, 12, 15);

    Assert.areEqual(
      day,
      parse('Opportunity', fields, closeLabel.toUpperCase() + ': 15/12/2030')
        .values.get('CloseDate'),
      'By label, upper case'
    );
    Assert.areEqual(
      day,
      parse('Opportunity', fields, 'closedate: 15/12/2030')
        .values.get('CloseDate'),
      'By API name'
    );
    Assert.areEqual(
      day,
      parse('Opportunity', fields, 'CloseDate__c: 15/12/2030')
        .values.get('CloseDate'),
      'A custom field is typed with its __c'
    );
    // A word that only one of the two labels has.
    Set<String> createdWords = new Set<String>(
      LOBA_AC_Pesquisa.plain(createdLabel).split(' ')
    );
    String onlyClose;
    String shared;
    for (String word : LOBA_AC_Pesquisa.plain(closeLabel).split(' ')) {
      if (createdWords.contains(word)) {
        shared = word;
      } else if (onlyClose == null && word.length() >= 3) {
        onlyClose = word;
      }
    }
    Assert.areEqual(
      day,
      parse('Opportunity', fields, onlyClose + ': 15/12/2030')
        .values.get('CloseDate'),
      'A unique part of the label'
    );
    LOBA_PR_CamposEscrita.Result ambiguous = parse(
      'Opportunity',
      fields,
      shared + ': 15/12/2030'
    );
    Assert.isTrue(ambiguous.values.isEmpty());
    Assert.isTrue(
      errorsOf(ambiguous).contains(closeLabel) &&
      errorsOf(ambiguous).contains(createdLabel),
      'The candidates are named: ' + errorsOf(ambiguous)
    );
  }

  @IsTest
  static void shouldRefuseAnUnknownOrUnlistedField_AndNameTheOnesAllowed() {
    LOBA_PR_CamposEscrita.Result result = parse(
      'Opportunity',
      'CloseDate',
      'Amount: 10; Inexistente: 3'
    );

    Assert.isTrue(result.values.isEmpty());
    Assert.areEqual(2, result.errors.size(), 'One error for each');
    Assert.isTrue(
      result.errors[0]
        .contains(describe('Opportunity', 'CloseDate').getLabel()),
      'The allowed labels are listed'
    );
  }

  @IsTest
  static void shouldKeepTheGoodFields_AndReportTheBadOnes() {
    LOBA_PR_CamposEscrita.Result result = parse(
      'Opportunity',
      'CloseDate;Amount',
      'CloseDate: 15/12/2030; Amount: muito; sem dois pontos; Amount:'
    );

    Assert.areEqual(
      Date.newInstance(2030, 12, 15),
      result.values.get('CloseDate')
    );
    Assert.isFalse(result.values.containsKey('Amount'));
    Assert.areEqual(3, result.errors.size(), errorsOf(result));
  }

  @IsTest
  static void shouldGiveNothing_WhenTheTextIsBlank_AndAnErrorWhenNoFieldIsConfigured() {
    LOBA_PR_CamposEscrita.Result blank = parse('Opportunity', 'Amount', '  ');
    Assert.isTrue(blank.values.isEmpty() && blank.errors.isEmpty());

    LOBA_PR_CamposEscrita.Result none = parse('Opportunity', '', 'Amount: 10');
    Assert.areEqual(1, none.errors.size());
    Assert.isTrue(none.errors[0].contains('configurados'), none.errors[0]);

    LOBA_PR_CamposEscrita.Result unknownObject = parse(
      'NaoExiste__c',
      'Amount',
      'Amount: 10'
    );
    Assert.areEqual(1, unknownObject.errors.size());
  }

  @IsTest
  static void shouldRefuseAFieldTheUserCannotWrite() {
    LOBA_AC_Config.overrides.put(KEY, 'ExpectedRevenue;Amount');

    LOBA_PR_CamposEscrita.Result result = LOBA_PR_CamposEscrita.parse(
      'Opportunity',
      KEY,
      'ExpectedRevenue: 10; Amount: 5',
      true
    );

    Assert.isFalse(result.values.containsKey('ExpectedRevenue'));
    Assert.areEqual(5, result.values.get('Amount'));
    Assert.areEqual(1, result.errors.size());
    Assert.isTrue(
      result.errors[0].contains('podes preencher'),
      result.errors[0]
    );
  }

  @IsTest
  static void shouldCheckEditAccessOfTheRunningUser() {
    // A simple field of Quote that the administrator edits and a standard user does not, when the org has one.
    Map<String, Schema.SObjectField> fields = Schema.SObjectType.Quote.fields.getMap();
    Set<String> adminEdits = new Set<String>();
    for (String name : fields.keySet()) {
      Schema.DescribeFieldResult field = fields.get(name).getDescribe();
      if (field.isUpdateable() && isSimple(field.getType())) {
        adminEdits.add(field.getName());
      }
    }
    User rep = LOBA_PR_TestData.createRep();

    System.runAs(rep) {
      String denied;
      for (String name : adminEdits) {
        if (!fields.get(name).getDescribe().isUpdateable()) {
          denied = name;
          break;
        }
      }
      if (denied == null) {
        // An empty org gives a standard user every field the administrator edits: the unwritable-field branch is
        // covered by shouldRefuseAFieldTheUserCannotWrite.
        return;
      }
      LOBA_AC_Config.overrides.put(KEY, denied);
      LOBA_PR_CamposEscrita.Result result = LOBA_PR_CamposEscrita.parse(
        'Quote',
        KEY,
        denied + ': 5',
        false
      );
      Assert.isTrue(result.values.isEmpty());
      Assert.isTrue(
        errorsOf(result).contains('podes preencher'),
        errorsOf(result)
      );
    }
  }

  private static Boolean isSimple(Schema.DisplayType type) {
    return type == Schema.DisplayType.CURRENCY ||
      type == Schema.DisplayType.DOUBLE ||
      type == Schema.DisplayType.PERCENT ||
      type == Schema.DisplayType.STRING;
  }

  @IsTest
  static void shouldShowTheValuesAsLabelValueLines() {
    LOBA_PR_CamposEscrita.Result result = parse(
      'Opportunity',
      'Amount;CloseDate;IsPrivate',
      'Amount: 1 200,50; CloseDate: 15/12/2030; IsPrivate: sim'
    );

    Assert.areEqual(
      new List<String>{
        describe('Opportunity', 'Amount').getLabel() +
        ': ' +
        LOBA_AC_CamposExtra.format(describe('Opportunity', 'Amount'), 1200.50),
        describe('Opportunity', 'CloseDate').getLabel() +
        ': ' +
        LOBA_AC_CamposExtra.format(
          describe('Opportunity', 'CloseDate'),
          Date.newInstance(2030, 12, 15)
        ),
        describe('Opportunity', 'IsPrivate').getLabel() + ': Sim'
      },
      result.lines
    );
  }

  @IsTest
  static void shouldApplyTheValuesToARecord() {
    LOBA_PR_CamposEscrita.Result result = parse(
      'Opportunity',
      'Amount;CloseDate;IsPrivate;Name',
      'Amount: 99; CloseDate: 15/12/2030; IsPrivate: sim; Name: Teste'
    );
    Opportunity deal = new Opportunity();

    LOBA_PR_CamposEscrita.apply(deal, result.values);

    Assert.areEqual(99, deal.Amount);
    Assert.areEqual(Date.newInstance(2030, 12, 15), deal.CloseDate);
    Assert.areEqual(true, deal.IsPrivate);
    Assert.areEqual('Teste', deal.Name);

    Account account = new Account();
    LOBA_PR_CamposEscrita.apply(
      account,
      parse('Account', 'NumberOfEmployees', 'NumberOfEmployees: 7').values
    );
    Assert.areEqual(7, account.NumberOfEmployees);
    LOBA_PR_CamposEscrita.apply(null, result.values);
    LOBA_PR_CamposEscrita.apply(account, null);

    Opportunity withProbability = new Opportunity();
    LOBA_PR_CamposEscrita.apply(
      withProbability,
      parse('Opportunity', 'Probability', 'Probability: 8 %').values
    );
    Assert.areEqual(8, withProbability.Probability);
  }

  @IsTest
  static void shouldRefuseAValueOfAnotherType_WhenAppliedToAField() {
    try {
      LOBA_PR_CamposEscrita.apply(
        new Opportunity(),
        new Map<String, Object>{ 'CloseDate' => 'texto' }
      );
      Assert.fail('A text does not go into a date');
    } catch (SObjectException e) {
      Assert.isNotNull(e.getMessage());
    }
  }

  @IsTest
  static void shouldRefuseAFieldTypeWordsCannotFill() {
    LOBA_PR_CamposEscrita.Result result = parse(
      'Opportunity',
      'AccountId',
      'AccountId: Frota da Maria'
    );
    Assert.isTrue(result.values.isEmpty());
    Assert.isTrue(
      result.errorText().contains('não se preenche'),
      result.errorText()
    );
    Assert.isFalse(result.ok());
  }

  @IsTest
  static void shouldSurviveAJsonRoundTrip_ThroughAPayload() {
    for (
      String[] sample : new List<List<String>>{
        new List<String>{
          'Opportunity',
          'CloseDate;Probability;Amount;IsPrivate;Name',
          'CloseDate: 15/12/2030; Probability: 8 %; Amount: 1 200,50; IsPrivate: não; Name: Ação n.º 1'
        },
        new List<String>{
          'Account',
          'NumberOfEmployees',
          'NumberOfEmployees: 48'
        },
        new List<String>{
          'Event',
          'StartDateTime',
          'StartDateTime: 15/12/2030 às 10h30'
        }
      }
    ) {
      LOBA_PR_CamposEscrita.Result before = parse(
        sample[0],
        sample[1],
        sample[2]
      );
      Assert.areEqual('', errorsOf(before), sample[0]);

      String wire = JSON.serialize(
        LOBA_PR_CamposEscrita.toPayload(before.values)
      );
      Map<String, Object> payload = (Map<String, Object>) JSON.deserializeUntyped(
        wire
      );
      LOBA_PR_CamposEscrita.Result after = LOBA_PR_CamposEscrita.fromPayload(
        sample[0],
        payload
      );

      Assert.areEqual('', errorsOf(after), sample[0]);
      Assert.areEqual(before.values, after.values, sample[0]);
      before.lines.sort();
      after.lines.sort();
      Assert.areEqual(before.lines, after.lines, 'Same lines: ' + sample[0]);
    }
  }

  @IsTest
  static void shouldRefuseAPayload_WhenAFieldIsUnknownOrAValueIsBroken() {
    LOBA_PR_CamposEscrita.Result unknown = LOBA_PR_CamposEscrita.fromPayload(
      'Opportunity',
      new Map<String, Object>{ 'Inexistente__c' => 'x' }
    );
    Assert.areEqual(1, unknown.errors.size());

    LOBA_PR_CamposEscrita.Result broken = LOBA_PR_CamposEscrita.fromPayload(
      'Opportunity',
      new Map<String, Object>{ 'CloseDate' => 'ontem', 'Amount' => 'abc' }
    );
    Assert.areEqual(2, broken.errors.size(), errorsOf(broken));
    Assert.isTrue(broken.values.isEmpty());

    Assert.isTrue(
      LOBA_PR_CamposEscrita.fromPayload('Opportunity', null).values.isEmpty()
    );
    Assert.isTrue(LOBA_PR_CamposEscrita.toPayload(null).isEmpty());
  }

  // ─── Review: hostile and edge inputs ─────────────────────────────────

  @IsTest
  static void shouldKeepTheErrorsInTheOrderOfTheText_EachOnce() {
    LOBA_PR_CamposEscrita.Result result = parse(
      'Opportunity',
      'Amount',
      'Zzz: 1; Yyy: 2; Xxx: 3; Zzz: 4'
    );
    String text = result.errorText();

    Assert.isTrue(text.indexOf('«Zzz»') >= 0);
    Assert.isTrue(text.indexOf('«Zzz»') < text.indexOf('«Yyy»'), text);
    Assert.isTrue(text.indexOf('«Yyy»') < text.indexOf('«Xxx»'), text);
    Assert.areEqual(
      text.indexOf('«Zzz»'),
      text.lastIndexOf('«Zzz»'),
      'A repeated error is said once'
    );
  }

  @IsTest
  static void shouldRefuseANumberBeyondTheDigitsOfTheField_WithoutThrowing() {
    LOBA_PR_CamposEscrita.Result whole = parse(
      'Account',
      'NumberOfEmployees',
      'NumberOfEmployees: 99999999999'
    );
    Assert.isTrue(whole.values.isEmpty());
    Assert.isTrue(errorsOf(whole).contains('dígitos'), errorsOf(whole));

    LOBA_PR_CamposEscrita.Result money = parse(
      'Opportunity',
      'Amount',
      'Amount: 1 000 000 000 000 000 000'
    );
    Assert.isTrue(money.values.isEmpty());
    Assert.isTrue(errorsOf(money).contains('dígitos'), errorsOf(money));
  }

  @IsTest
  static void shouldReadTheLastSeparatorAsTheDecimalOne_AndALeadingZeroAsDecimal() {
    Map<String, Decimal> wanted = new Map<String, Decimal>{
      '1,200.50' => 1200.50,
      '1.200.000,50' => 1200000.50,
      '0.5' => 0.5,
      '0.50' => 0.5,
      '-5 %' => -5
    };
    for (String input : wanted.keySet()) {
      LOBA_PR_CamposEscrita.Result result = parse(
        'Opportunity',
        'Amount',
        'Amount: ' + input
      );
      Assert.areEqual('', errorsOf(result), 'No error for ' + input);
      Assert.areEqual(
        wanted.get(input),
        result.values.get('Amount'),
        'Value of ' + input
      );
    }
    for (String bad : new List<String>{ '1.2.3', '1,2,3', '.', ',', '1e3' }) {
      Assert.isFalse(
        parse('Opportunity', 'Amount', 'Amount: ' + bad).ok(),
        'Not a number: ' + bad
      );
    }
  }

  @IsTest
  static void shouldReadADatetime_WhenOnlyASpaceSeparatesDayAndTime() {
    Datetime expected = LOBA_AC_DataHora.lisbon(
      Date.newInstance(2030, 12, 15),
      Time.newInstance(10, 30, 0, 0)
    );
    for (
      String input : new List<String>{
        '15/12/2030 10:30',
        '15/12/2030 10h30',
        '15/12/2030 às 10:30',
        '15/12/2030 - 10h30'
      }
    ) {
      LOBA_PR_CamposEscrita.Result result = parse(
        'Event',
        'StartDateTime',
        'StartDateTime: ' + input
      );
      Assert.areEqual('', errorsOf(result), input);
      Assert.areEqual(expected, result.values.get('StartDateTime'), input);
    }
    Assert.isFalse(
      parse('Event', 'StartDateTime', 'StartDateTime: 15/12/2030 25h').ok()
    );
    Assert.isFalse(
      parse('Event', 'StartDateTime', 'StartDateTime: 31/02/2030 10h').ok()
    );
  }

  @IsTest
  static void shouldNameOnlyTheFieldsTheUserCanWrite_WhenALabelIsNotFound() {
    LOBA_AC_Config.overrides.put(KEY, 'ExpectedRevenue;Amount');

    LOBA_PR_CamposEscrita.Result result = LOBA_PR_CamposEscrita.parse(
      'Opportunity',
      KEY,
      'Zzzz: 1',
      true
    );

    Assert.isFalse(
      errorsOf(result)
        .contains(describe('Opportunity', 'ExpectedRevenue').getLabel()),
      errorsOf(result)
    );
    Assert.isTrue(
      errorsOf(result).contains(describe('Opportunity', 'Amount').getLabel()),
      errorsOf(result)
    );
  }

  @IsTest
  static void shouldReadACheckboxWithPunctuation_AndLineBreaksOfAnyKind() {
    Assert.areEqual(
      true,
      parse('Opportunity', 'IsPrivate', 'IsPrivate: Sim.')
        .values.get('IsPrivate')
    );
    LOBA_PR_CamposEscrita.Result result = parse(
      'Opportunity',
      'CloseDate;Amount',
      'CloseDate: 15/12/2030\r\nAmount: 5\r\nAmount: 7'
    );
    Assert.areEqual('', errorsOf(result));
    Assert.areEqual(7, result.values.get('Amount'), 'The last value wins');
    Assert.areEqual(2, result.lines.size(), 'One line for a repeated field');
  }

  @IsTest
  static void shouldRefuseAPayloadBoolean_ThatIsNotTrueOrFalse() {
    LOBA_PR_CamposEscrita.Result result = LOBA_PR_CamposEscrita.fromPayload(
      'Opportunity',
      new Map<String, Object>{ 'IsPrivate' => 'talvez' }
    );

    Assert.isTrue(result.values.isEmpty());
    Assert.areEqual(1, result.errors.size());
  }
}
