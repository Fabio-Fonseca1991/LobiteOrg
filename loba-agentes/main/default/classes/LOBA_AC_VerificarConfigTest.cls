/**
 * Tests for LOBA_AC_VerificarConfig: the settings checked against an empty org. Every test starts from settings that
 * match the org (the stages and statuses are the org's own first values), then breaks one key.
 */
@IsTest
private class LOBA_AC_VerificarConfigTest {
  /** Settings that match this org: the defaults name stages and roles an empty org does not have. */
  private static void useValidSettings() {
    String stage = first(Opportunity.StageName);
    for (
      String key : new List<String>{
        LOBA_AC_Config.STAGE_QUALIFY,
        LOBA_AC_Config.STAGE_DEMO,
        LOBA_AC_Config.STAGE_PROPOSAL,
        LOBA_AC_Config.STAGE_NEGOTIATE,
        LOBA_AC_Config.STAGE_WON,
        LOBA_AC_Config.STAGE_LOST
      }
    ) {
      LOBA_AC_Config.overrides.put(key, stage);
    }
    String status = first(Quote.Status);
    for (
      String key : new List<String>{
        LOBA_AC_Config.QUOTE_STATUS_DRAFT,
        LOBA_AC_Config.QUOTE_STATUS_IN_REVIEW,
        LOBA_AC_Config.QUOTE_STATUS_REJECTED,
        LOBA_AC_Config.QUOTE_STATUS_PRESENTED,
        LOBA_AC_Config.QUOTE_STATUS_ACCEPTED,
        LOBA_AC_Config.QUOTE_STATUS_DENIED
      }
    ) {
      LOBA_AC_Config.overrides.put(key, status);
    }
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.DECISION_MAKER_ROLE,
      first(OpportunityContactRole.Role)
    );
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.CLIENT_TYPE,
      first(Account.Type)
    );
  }

  private static String first(Schema.SObjectField picklist) {
    for (
      Schema.PicklistEntry entry : picklist.getDescribe().getPicklistValues()
    ) {
      if (entry.isActive()) {
        return entry.getValue();
      }
    }
    return null;
  }

  private static String joined(List<String> lines) {
    return String.join(lines, '\n');
  }

  @IsTest
  static void shouldReportNothing_WhenTheSettingsMatchTheOrg() {
    useValidSettings();

    List<String> found = LOBA_AC_VerificarConfig.problems(null);

    Assert.isTrue(found.isEmpty(), 'No problems: ' + joined(found));
  }

  @IsTest
  static void shouldNeverReportABlankOptionalKey() {
    useValidSettings();
    for (
      String key : new List<String>{
        LOBA_AC_Config.RECORD_TYPES,
        LOBA_AC_Config.BUSINESS_HOURS,
        LOBA_AC_Config.CONTACT_RECORD_TYPE,
        LOBA_AC_Config.QUOTE_RECORD_TYPES,
        LOBA_AC_Config.QUOTE_STAGES,
        LOBA_AC_Config.QUOTE_DISCOUNT_FIELD,
        LOBA_AC_Config.QUOTE_PDF_PAGE,
        LOBA_AC_Config.LINE_ASSET_FIELD,
        LOBA_AC_Config.REHEARSAL,
        LOBA_AC_Config.LOSS_FIELDS
      }
    ) {
      LOBA_AC_Config.overrides.put(key, '');
    }

    Assert.isTrue(
      LOBA_AC_VerificarConfig.problems(null).isEmpty(),
      'Blank is not a problem'
    );
  }

  @IsTest
  static void shouldReportAStage_WhenItIsNotInThePicklist() {
    useValidSettings();
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.STAGE_PROPOSAL, 'Nao Existe');

    List<String> found = LOBA_AC_VerificarConfig.problems(null);

    Assert.areEqual(1, found.size(), joined(found));
    Assert.isTrue(
      found[0].startsWith(LOBA_AC_Config.STAGE_PROPOSAL + ': «Nao Existe»'),
      found[0]
    );
    Assert.isTrue(found[0].contains('fase de oportunidade'), found[0]);
  }

  @IsTest
  static void shouldReportEachBadStage_OfAListOfStages() {
    useValidSettings();
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_STAGES,
      first(Opportunity.StageName) + ';Falsa A;Falsa B'
    );

    List<String> found = LOBA_AC_VerificarConfig.problems(null);

    Assert.areEqual(2, found.size(), joined(found));
    Assert.isTrue(joined(found).contains('«Falsa A»'), 'First bad one');
    Assert.isTrue(joined(found).contains('«Falsa B»'), 'Second bad one');
  }

  @IsTest
  static void shouldReportAQuoteStatus_WhenItIsNotInThePicklist() {
    useValidSettings();
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_STATUS_PRESENTED,
      'Apresentada'
    );

    List<String> found = LOBA_AC_VerificarConfig.problems(null);

    // The role itself and the PDF list that derives from it.
    Assert.areEqual(2, found.size(), joined(found));
    Assert.isTrue(joined(found).contains('estado de proposta'), joined(found));
    Assert.isTrue(
      joined(found).contains(LOBA_AC_Config.PDF_STATUSES),
      'The derived list is checked too'
    );
  }

  @IsTest
  static void shouldReportAStatusInTheEditableList() {
    useValidSettings();
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_EDITABLE_STATUSES,
      first(Quote.Status) + ';Em revisão'
    );

    List<String> found = LOBA_AC_VerificarConfig.problems(null);

    Assert.areEqual(1, found.size(), joined(found));
    Assert.isTrue(found[0].contains('«Em revisão»'), found[0]);
  }

  @IsTest
  static void shouldReportAContactRoleAndAnAccountType_WhenTheyDoNotExist() {
    useValidSettings();
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.DECISION_MAKER_ROLE,
      'Decisão final'
    );
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.CLIENT_TYPE, 'Cliente Falso');

    String text = joined(LOBA_AC_VerificarConfig.problems(null));

    Assert.isTrue(text.contains('papel de contacto'), text);
    Assert.isTrue(text.contains('tipo de conta'), text);
  }

  @IsTest
  static void shouldReportARecordType_WhenItDoesNotExist() {
    useValidSettings();
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.RECORD_TYPES, 'Tipo_Falso');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.CONTACT_RECORD_TYPE,
      'Contacto_Falso'
    );

    String text = joined(LOBA_AC_VerificarConfig.problems(null));

    Assert.isTrue(text.contains('tipo de registo de oportunidade'), text);
    Assert.isTrue(text.contains('tipo de registo de contacto'), text);
    Assert.isTrue(text.contains('«Contacto_Falso»'), text);
  }

  @IsTest
  static void shouldAcceptARecordType_ByNameOrByDeveloperName() {
    useValidSettings();
    Schema.RecordTypeInfo info = Opportunity.SObjectType.getDescribe()
      .getRecordTypeInfos()[0];
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.RECORD_TYPES,
      info.getName().toUpperCase() + ';' + info.getDeveloperName()
    );

    Assert.isTrue(
      LOBA_AC_VerificarConfig.problems(null).isEmpty(),
      'Name (any case) and DeveloperName both match'
    );
  }

  @IsTest
  static void shouldReportAField_WhenItDoesNotExist() {
    useValidSettings();
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_DISCOUNT_FIELD,
      'Campo_Falso__c'
    );

    List<String> found = LOBA_AC_VerificarConfig.problems(null);

    Assert.areEqual(1, found.size(), joined(found));
    Assert.isTrue(
      found[0].startsWith(LOBA_AC_Config.QUOTE_DISCOUNT_FIELD),
      found[0]
    );
    Assert.isTrue(
      found[0].contains('«Campo_Falso__c» não existe em Quote'),
      found[0]
    );
  }

  @IsTest
  static void shouldNameThePartOfALongList_WhenAFieldInItDoesNotExist() {
    useValidSettings();
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.DEAL_WRITE_FIELDS,
      'Description'
    );
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.DEAL_WRITE_FIELDS + '_2',
      'Falso__c'
    );

    List<String> found = LOBA_AC_VerificarConfig.problems(null);

    Assert.areEqual(1, found.size(), joined(found));
    Assert.isTrue(
      found[0].startsWith(LOBA_AC_Config.DEAL_WRITE_FIELDS + '_2: '),
      'It names the continuation key: ' + found[0]
    );
  }

  @IsTest
  static void shouldReportEveryFieldKey_WhenTheFieldDoesNotExist() {
    useValidSettings();
    List<String> keys = new List<String>{
      LOBA_AC_Config.EXTRA_FIELDS_OPPORTUNITY,
      LOBA_AC_Config.EXTRA_FIELDS_QUOTE,
      LOBA_AC_Config.ASSET_EXTRA_FIELDS,
      LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD,
      LOBA_AC_Config.QUOTE_MISSING_FIELD,
      LOBA_AC_Config.PRODUCT_STOCK_FIELD,
      LOBA_AC_Config.ASSET_STATE_FIELD,
      LOBA_AC_Config.QUOTE_CONDITION_FIELDS,
      LOBA_AC_Config.QUOTE_FIELDS_AFTER_PRESENTING,
      LOBA_AC_Config.QUOTE_REFUSAL_FIELDS,
      LOBA_AC_Config.LOSS_FIELDS,
      LOBA_AC_Config.QUOTE_DISCOUNT_FIELD,
      LOBA_AC_Config.LINE_ASSET_FIELD,
      LOBA_AC_Config.VALUE_FIELD
    };
    for (String key : keys) {
      LOBA_AC_Config.overrides.put(key, 'Falso__c');
    }

    String text = joined(LOBA_AC_VerificarConfig.problems(null));

    for (String key : keys) {
      Assert.isTrue(text.contains(key + ': '), key + ' is reported: ' + text);
    }
  }

  @IsTest
  static void shouldReportTheValueField_WhenItIsNotANumber() {
    useValidSettings();
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.VALUE_FIELD, 'Name');

    List<String> found = LOBA_AC_VerificarConfig.problems(null);

    Assert.areEqual(1, found.size(), joined(found));
    Assert.isTrue(found[0].contains('não é um número nem uma moeda'), found[0]);
  }

  @IsTest
  static void shouldAcceptTheValueField_WhenItIsANumber() {
    useValidSettings();
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.VALUE_FIELD, 'ExpectedRevenue');

    Assert.isTrue(
      LOBA_AC_VerificarConfig.problems(null).isEmpty(),
      'A currency field is a value'
    );
  }

  @IsTest
  static void shouldReportTheLineAssetField_WhenItIsNotALookupToAsset() {
    useValidSettings();
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.LINE_ASSET_FIELD,
      'Description'
    );

    List<String> found = LOBA_AC_VerificarConfig.problems(null);

    Assert.areEqual(1, found.size(), joined(found));
    Assert.isTrue(found[0].contains('não é uma relação com Asset'), found[0]);
  }

  @IsTest
  static void shouldReportAWriteField_WhenItCannotBeEdited() {
    useValidSettings();
    // Quote.Discount is calculated from the lines: nobody can write it, whoever runs the check.
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_DISCOUNT_FIELD,
      'Discount'
    );
    User rep = LOBA_PR_TestData.createRep();

    List<String> adminFound = LOBA_AC_VerificarConfig.problems(null);
    List<String> repFound;
    System.runAs(rep) {
      repFound = LOBA_AC_VerificarConfig.problems(null);
    }

    Assert.areEqual(1, adminFound.size(), joined(adminFound));
    Assert.isTrue(
      adminFound[0].contains('não é editável por ti'),
      adminFound[0]
    );
    Assert.areEqual(1, repFound.size(), joined(repFound));
  }

  @IsTest
  static void shouldNotAskForEdit_WhenTheKeyIsOnlyRead() {
    useValidSettings();
    // Quote.Discount is not editable for the rep, but reading it is all an extra field needs.
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.EXTRA_FIELDS_QUOTE, 'Discount');
    User rep = LOBA_PR_TestData.createRep();

    List<String> repFound;
    System.runAs(rep) {
      repFound = LOBA_AC_VerificarConfig.problems(null);
    }

    Assert.isTrue(repFound.isEmpty(), joined(repFound));
  }

  @IsTest
  static void shouldReportAPage_WhenItDoesNotExist() {
    useValidSettings();
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_PDF_PAGE,
      'Pagina_Que_Nao_Existe'
    );

    List<String> found = LOBA_AC_VerificarConfig.problems(null);

    Assert.areEqual(1, found.size(), joined(found));
    Assert.isTrue(found[0].contains('página Visualforce'), found[0]);
  }

  @IsTest
  static void shouldReportBusinessHours_WhenTheNameDoesNotExist() {
    useValidSettings();
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.BUSINESS_HOURS,
      'Horário Falso'
    );

    List<String> found = LOBA_AC_VerificarConfig.problems(null);

    Assert.areEqual(1, found.size(), joined(found));
    Assert.isTrue(found[0].contains('«Horário Falso»'), found[0]);
  }

  @IsTest
  static void shouldAcceptBusinessHours_WhenTheNameExists() {
    useValidSettings();
    BusinessHours hours = [
      SELECT Name
      FROM BusinessHours
      WHERE IsActive = TRUE
      LIMIT 1
    ];
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.BUSINESS_HOURS, hours.Name);

    Assert.isTrue(
      LOBA_AC_VerificarConfig.problems(null).isEmpty(),
      'It exists'
    );
  }

  @IsTest
  static void shouldReportASwitch_WhenItIsNeitherYesNorNo() {
    useValidSettings();
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.REHEARSAL, 'talvez');

    List<String> found = LOBA_AC_VerificarConfig.problems(null);

    Assert.areEqual(1, found.size(), joined(found));
    Assert.isTrue(found[0].contains('não é sim nem não'), found[0]);
  }

  @IsTest
  static void shouldAcceptASwitch_WhenItIsYesOrNo() {
    useValidSettings();
    for (String word : new List<String>{ 'Sim', 'não', 'NAO' }) {
      LOBA_AC_Config.overrides.put(LOBA_AC_Config.REHEARSAL, word);

      Assert.isTrue(LOBA_AC_VerificarConfig.problems(null).isEmpty(), word);
    }
  }

  @IsTest
  static void shouldKeepOnlyTheAskedKey_WhenOneIsGiven() {
    useValidSettings();
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.STAGE_PROPOSAL, 'Falsa');
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.CLIENT_TYPE, 'Falso');

    List<String> found = LOBA_AC_VerificarConfig.problems(' tipo_cliente ');

    Assert.areEqual(1, found.size(), joined(found));
    Assert.isTrue(found[0].startsWith(LOBA_AC_Config.CLIENT_TYPE), found[0]);
  }

  @IsTest
  static void shouldAnswerNoProblems_WhenTheActionFindsNone() {
    useValidSettings();

    List<LOBA_AC_VerificarConfig.Response> responses = LOBA_AC_VerificarConfig.verify(
      new List<LOBA_AC_VerificarConfig.Request>{
        new LOBA_AC_VerificarConfig.Request()
      }
    );

    Assert.areEqual(1, responses.size(), 'One answer per request');
    Assert.isTrue(responses[0].sucesso, 'It ran');
    Assert.areEqual(LOBA_AC_VerificarConfig.NO_PROBLEMS, responses[0].texto);
    Assert.areEqual(0, responses[0].quantidade, 'Count');
  }

  @IsTest
  static void shouldListOneLinePerProblem_WhenTheActionFindsSome() {
    useValidSettings();
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.STAGE_PROPOSAL, 'Falsa');
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.CLIENT_TYPE, 'Falso');

    List<LOBA_AC_VerificarConfig.Response> responses = LOBA_AC_VerificarConfig.verify(
      new List<LOBA_AC_VerificarConfig.Request>{
        new LOBA_AC_VerificarConfig.Request(),
        null
      }
    );

    Assert.areEqual(2, responses.size(), 'A null request still gets an answer');
    Assert.areEqual(2, responses[0].quantidade, 'Count');
    Assert.areEqual(
      2,
      responses[0].texto.split('\n').size(),
      responses[0].texto
    );
    Assert.isTrue(responses[0].sucesso, 'It ran');
  }

  @IsTest
  static void shouldNotKeepAnotherKey_WhenItsNameStartsWithTheAskedOne() {
    useValidSettings();
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.RECORD_TYPES, 'Falso_A');
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_RECORD_TYPES, 'Falso_B');

    List<String> found = LOBA_AC_VerificarConfig.problems(
      LOBA_AC_Config.RECORD_TYPES
    );

    Assert.areEqual(1, found.size(), joined(found));
    Assert.isTrue(found[0].contains('«Falso_A»'), found[0]);
  }

  @IsTest
  static void shouldKeepTheContinuations_WhenTheBaseKeyIsAsked() {
    useValidSettings();
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.DEAL_WRITE_FIELDS, 'Falso1__c');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.DEAL_WRITE_FIELDS + '_3',
      'Falso3__c'
    );

    Assert.areEqual(
      2,
      LOBA_AC_VerificarConfig.problems(LOBA_AC_Config.DEAL_WRITE_FIELDS).size(),
      'Base and part 3'
    );
    Assert.areEqual(
      1,
      LOBA_AC_VerificarConfig.problems(LOBA_AC_Config.DEAL_WRITE_FIELDS + '_3')
        .size(),
      'Only part 3'
    );
  }

  @IsTest
  static void shouldNotRepeatALine_WhenAValueIsListedTwice() {
    useValidSettings();
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_STAGES, 'Falsa;falsa');

    Assert.areEqual(
      1,
      LOBA_AC_VerificarConfig.problems(null).size(),
      'One line per distinct value'
    );
  }

  @IsTest
  static void shouldStayInTheQueryLimit_WhenManyRequestsComeTogether() {
    useValidSettings();
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_PDF_PAGE, 'Falsa');
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.BUSINESS_HOURS, 'Falso');
    List<LOBA_AC_VerificarConfig.Request> requests = new List<LOBA_AC_VerificarConfig.Request>();
    for (Integer i = 0; i < 120; i++) {
      requests.add(new LOBA_AC_VerificarConfig.Request());
    }

    List<LOBA_AC_VerificarConfig.Response> responses = LOBA_AC_VerificarConfig.verify(
      requests
    );

    Assert.areEqual(120, responses.size(), 'One answer each');
    Assert.areEqual(2, responses[119].quantidade, 'Same answer for all');
    Assert.isTrue(Limits.getQueries() < 10, 'Queries: ' + Limits.getQueries());
  }

  @IsTest
  static void shouldGiveAnEmptyList_WhenNoRequestComes() {
    Assert.isTrue(
      LOBA_AC_VerificarConfig.verify(null).isEmpty(),
      'No requests, no answers'
    );
  }

  private static LOBA_Modelo_Prompt__mdt template(
    String developerName,
    String usage,
    String inputs,
    Boolean active
  ) {
    return new LOBA_Modelo_Prompt__mdt(
      DeveloperName = developerName,
      MasterLabel = developerName,
      LOBA_Quando_Usar__c = usage,
      LOBA_Entradas__c = inputs,
      LOBA_Ativo__c = active
    );
  }

  @IsTest
  static void shouldReportNothing_WhenTheRegisteredPromptTemplatesAreUsable() {
    useValidSettings();
    LOBA_AC_ModelosPromptRegisto.registos = new List<LOBA_Modelo_Prompt__mdt>{
      template('Resumo', 'Depois de uma visita.', 'Notas=o que se disse', true)
    };

    List<String> found = LOBA_AC_VerificarConfig.problems(null);

    Assert.isTrue(found.isEmpty(), 'No problems: ' + joined(found));
  }

  @IsTest
  static void shouldReportAPromptTemplateWithoutWhenToUse_AndAcceptOneWithoutInputs() {
    useValidSettings();
    LOBA_AC_ModelosPromptRegisto.registos = new List<LOBA_Modelo_Prompt__mdt>{
      template('Vazio', ' ', null, true)
    };

    List<String> found = LOBA_AC_VerificarConfig.problems(null);

    Assert.areEqual(
      1,
      found.size(),
      'A template may have no inputs: only the missing «when to use» is a problem. ' +
      joined(found)
    );
    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Modelos_VerSemQuando,
        new List<String>{ 'Vazio' }
      ),
      found[0]
    );
  }

  @IsTest
  static void shouldReportAnInputLineWithoutEquals() {
    useValidSettings();
    LOBA_AC_ModelosPromptRegisto.registos = new List<LOBA_Modelo_Prompt__mdt>{
      template('Mau', 'Quando.', 'Notas=ok\nTom formal\n=sem nome', true)
    };

    List<String> found = LOBA_AC_VerificarConfig.problems('Mau');

    Assert.areEqual(2, found.size(), joined(found));
    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Modelos_VerLinha,
        new List<String>{ 'Mau', 'Tom formal' }
      ),
      found[0]
    );
  }

  @IsTest
  static void shouldReportAnInputNameThatCanNeverBeGivenOrIsRepeated() {
    useValidSettings();
    LOBA_AC_ModelosPromptRegisto.registos = new List<LOBA_Modelo_Prompt__mdt>{
      template(
        'Mau',
        'Quando.',
        'Notas do cliente=x\nNotas-2=y\nOk=z\nok=repetida\nInput:Bom=w',
        true
      )
    };

    List<String> found = LOBA_AC_VerificarConfig.problems('Mau');

    Assert.areEqual(3, found.size(), joined(found));
    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Modelos_VerLinha,
        new List<String>{ 'Mau', 'Notas do cliente=x' }
      ),
      found[0]
    );
    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Modelos_VerLinha,
        new List<String>{ 'Mau', 'ok=repetida' }
      ),
      found[2]
    );
  }

  @IsTest
  static void shouldNotCheckAnInactivePromptTemplate() {
    useValidSettings();
    LOBA_AC_ModelosPromptRegisto.registos = new List<LOBA_Modelo_Prompt__mdt>{
      template('Desligado', null, null, false)
    };

    Assert.isTrue(LOBA_AC_VerificarConfig.problems(null).isEmpty());
  }

  @IsTest
  static void shouldSayHowManyPromptTemplatesTheAgentCanUse() {
    useValidSettings();
    LOBA_AC_ModelosPromptRegisto.registos = new List<LOBA_Modelo_Prompt__mdt>{
      template('A', 'x', 'N=n', true),
      template('B', 'x', 'N=n', true),
      template('C', 'x', 'N=n', false)
    };

    List<LOBA_AC_VerificarConfig.Response> responses = LOBA_AC_VerificarConfig.verify(
      new List<LOBA_AC_VerificarConfig.Request>{
        new LOBA_AC_VerificarConfig.Request()
      }
    );

    Assert.isTrue(
      responses[0]
        .capacidades.split('\n')
        .contains(
          String.format(
            System.Label.LOBA_AC_Modelos_Capacidade,
            new List<String>{ '2' }
          )
        ),
      responses[0].capacidades
    );
  }

  @IsTest
  static void shouldReportTheDeleteSwitches_WhenTheyAreNeitherYesNorNo() {
    useValidSettings();
    for (
      String key : new List<String>{
        LOBA_AC_Config.CAPABILITY_DELETE_ACTIVITY,
        LOBA_AC_Config.DELETE_MEETING_WITH_GUESTS
      }
    ) {
      LOBA_AC_Config.overrides.put(key, 'talvez');

      List<String> found = LOBA_AC_VerificarConfig.problems(null);

      Assert.areEqual(1, found.size(), joined(found));
      Assert.isTrue(found[0].startsWith(key + ': «talvez»'), found[0]);
      LOBA_AC_Config.overrides.put(key, 'Não');
      Assert.isTrue(LOBA_AC_VerificarConfig.problems(null).isEmpty(), 'No');
      LOBA_AC_Config.overrides.put(key, 'Sim');
      Assert.isTrue(LOBA_AC_VerificarConfig.problems(null).isEmpty(), 'Yes');
      LOBA_AC_Config.overrides.put(key, '');
    }
  }

  @IsTest
  static void shouldReportTheDeleteWindow_WhenItIsNotAPositiveWholeNumber() {
    useValidSettings();
    for (String bad : new List<String>{ '0', '-2', 'muitos', '3,5' }) {
      LOBA_AC_Config.overrides.put(LOBA_AC_Config.DELETE_WINDOW_DAYS, bad);

      List<String> found = LOBA_AC_VerificarConfig.problems(null);

      Assert.areEqual(1, found.size(), bad + ': ' + joined(found));
      Assert.isTrue(
        found[0].startsWith(LOBA_AC_Config.DELETE_WINDOW_DAYS + ': «' + bad),
        found[0]
      );
    }
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.DELETE_WINDOW_DAYS, '14');
    Assert.isTrue(LOBA_AC_VerificarConfig.problems(null).isEmpty(), 'Good');
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.DELETE_WINDOW_DAYS, '');
    Assert.isTrue(LOBA_AC_VerificarConfig.problems(null).isEmpty(), 'Blank');
  }

  @IsTest
  static void shouldReportTheTimeZone_WhenItIsNotAKnownId() {
    useValidSettings();
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.TIME_ZONE, 'Lisboa');

    List<String> found = LOBA_AC_VerificarConfig.problems(null);

    Assert.areEqual(1, found.size(), joined(found));
    Assert.isTrue(
      found[0].startsWith(LOBA_AC_Config.TIME_ZONE + ': «Lisboa»'),
      found[0]
    );
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.TIME_ZONE, 'Europe/Lisbon');
    Assert.isTrue(LOBA_AC_VerificarConfig.problems(null).isEmpty(), 'Valid');
  }

  @IsTest
  static void shouldReportAPlannerKeyThatCannotBeRead_WithItsKey() {
    useValidSettings();
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_VISIT_MINUTES, 'abc');

    List<String> found = LOBA_AC_VerificarConfig.problems(null);

    Assert.areEqual(1, found.size(), joined(found));
    Assert.isTrue(
      found[0].startsWith(LOBA_AC_Config.PLAN_VISIT_MINUTES + ': '),
      found[0]
    );
    Assert.areEqual(
      found,
      LOBA_AC_VerificarConfig.problems(LOBA_AC_Config.PLAN_VISIT_MINUTES),
      'The check of one key finds it'
    );
  }

  @IsTest
  static void shouldReportTheProblemsOfAnActiveSourceRow_WithItsPrefix() {
    useValidSettings();
    LOBA_AC_FontePlano row = new LOBA_AC_FontePlano();
    row.id = 'Estragada';
    row.nome = 'Estragada';
    row.ativa = true;
    row.objeto = 'Objeto_Que_Nao_Existe__c';
    row.acao = LOBA_AC_FontePlano.TAREFA;
    row.diaAlvo = 1;
    LOBA_AC_FontePlano.recordsOverride = new List<LOBA_AC_FontePlano>{ row };

    List<String> found = LOBA_AC_VerificarConfig.problems(null);

    Assert.isFalse(found.isEmpty(), 'The invalid row is reported');
    Assert.isTrue(found[0].startsWith('Fonte_Estragada: '), found[0]);
  }
}
