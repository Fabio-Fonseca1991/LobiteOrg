/**
 * Tests for LOBA_AC_VerificarCapacidades: what the proposals agent can do, read from the settings and from the running
 * user's permissions. The sentences are compared with the labels, formatted with the test's own values.
 */
@IsTest
private class LOBA_AC_VerificarCapacidadesTest {
  private static String yesBy(String name, String key, String setting) {
    return String.format(
      System.Label.LOBA_AC_Capacidades_SimPor,
      new List<String>{ name, key, setting }
    );
  }

  private static String offByKey(String name, String key) {
    return String.format(
      System.Label.LOBA_AC_Capacidades_NaoChave,
      new List<String>{ name, key }
    );
  }

  @IsTest
  static void shouldStartWithTheTitleAndListEveryCapability() {
    List<String> lines = LOBA_AC_VerificarCapacidades.lines();

    Assert.areEqual(System.Label.LOBA_AC_Capacidades_Titulo, lines[0]);
    Assert.areEqual(27, lines.size());
  }

  @IsTest
  static void shouldSayNoAndNameTheKey_WhenAKeyIsBlank() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_PDF_PAGE, '');
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.LINE_ASSET_FIELD, '');

    List<String> lines = LOBA_AC_VerificarCapacidades.lines();

    Assert.isTrue(
      lines.contains(
        offByKey(
          System.Label.LOBA_AC_Capacidades_PdfGerar,
          LOBA_AC_Config.QUOTE_PDF_PAGE
        )
      ),
      String.join(lines, '\n')
    );
    Assert.isTrue(
      lines.contains(
        offByKey(
          System.Label.LOBA_AC_Capacidades_Ativos,
          LOBA_AC_Config.LINE_ASSET_FIELD
        )
      )
    );
  }

  @IsTest
  static void shouldSayYesWithTheValue_WhenAKeyIsFilled() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_PDF_PAGE, ' PaginaX ');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.PRODUCT_STOCK_FIELD,
      'Stock__c'
    );

    List<String> lines = LOBA_AC_VerificarCapacidades.lines();

    Assert.isTrue(
      lines.contains(
        yesBy(
          System.Label.LOBA_AC_Capacidades_PdfGerar,
          LOBA_AC_Config.QUOTE_PDF_PAGE,
          'PaginaX'
        )
      ),
      String.join(lines, '\n')
    );
    Assert.isTrue(
      lines.contains(
        yesBy(
          System.Label.LOBA_AC_Capacidades_Stock,
          LOBA_AC_Config.PRODUCT_STOCK_FIELD,
          'Stock__c'
        )
      )
    );
  }

  @IsTest
  static void shouldFollowTheSwitch_WhenTheRehearsalIsOnOrOff() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.REHEARSAL, 'Sim');
    Assert.isTrue(
      LOBA_AC_VerificarCapacidades.lines()
        .contains(
          yesBy(
            System.Label.LOBA_AC_Capacidades_Ensaio,
            LOBA_AC_Config.REHEARSAL,
            'Sim'
          )
        )
    );

    LOBA_AC_Config.overrides.put(LOBA_AC_Config.REHEARSAL, 'Não');
    Assert.isTrue(
      LOBA_AC_VerificarCapacidades.lines()
        .contains(
          String.format(
            System.Label.LOBA_AC_Capacidades_NaoInterruptor,
            new List<String>{
              System.Label.LOBA_AC_Capacidades_Ensaio,
              LOBA_AC_Config.REHEARSAL
            }
          )
        )
    );
  }

  @IsTest
  static void shouldSayWhatABlankRuleMeans_WhenNoRecordTypeOrStageIsListed() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.QUOTE_RECORD_TYPES, '');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_STAGES,
      'Etapa A;Etapa B'
    );

    List<String> lines = LOBA_AC_VerificarCapacidades.lines();

    Assert.isTrue(
      lines.contains(
        String.format(
          System.Label.LOBA_AC_Capacidades_Valor,
          new List<String>{
            System.Label.LOBA_AC_Capacidades_Tipos,
            System.Label.LOBA_AC_Capacidades_Todos
          }
        )
      ),
      String.join(lines, '\n')
    );
    Assert.isTrue(
      lines.contains(
        String.format(
          System.Label.LOBA_AC_Capacidades_Valor,
          new List<String>{
            System.Label.LOBA_AC_Capacidades_Etapas,
            'Etapa A;Etapa B'
          }
        )
      )
    );
  }

  @IsTest
  static void shouldSayNoAndNameTheObject_WhenTheUserCannotCreateProposals() {
    User reader = LOBA_PR_TestData.createRep();
    List<String> lines;

    System.runAs(reader) {
      lines = LOBA_AC_VerificarCapacidades.lines();
    }

    Boolean canCreate;
    System.runAs(reader) {
      canCreate =
        Schema.SObjectType.Quote.isCreateable() &&
        Schema.SObjectType.QuoteLineItem.isCreateable();
    }
    String yes = String.format(
      System.Label.LOBA_AC_Capacidades_Sim,
      new List<String>{ System.Label.LOBA_AC_Capacidades_Criar }
    );
    Assert.areEqual(canCreate, lines.contains(yes), String.join(lines, '\n'));
  }

  @IsTest
  static void shouldAddTheCapabilitiesToTheSelfCheck_WhenNoKeyIsAsked() {
    LOBA_AC_VerificarConfig.Request all = new LOBA_AC_VerificarConfig.Request();
    LOBA_AC_VerificarConfig.Request one = new LOBA_AC_VerificarConfig.Request();
    one.chave = LOBA_AC_Config.VALUE_FIELD;

    List<LOBA_AC_VerificarConfig.Response> responses = LOBA_AC_VerificarConfig.verify(
      new List<LOBA_AC_VerificarConfig.Request>{ all, one }
    );

    Assert.isTrue(
      responses[0]
        .capacidades.startsWith(System.Label.LOBA_AC_Capacidades_Titulo)
    );
    Assert.areEqual('', responses[1].capacidades);
  }

  @IsTest
  static void shouldSayYes_WhenTheSwitchIsOnAndTheUserCanEditTasksAndEvents() {
    User rep = LOBA_AC_TestData.createUser(
      'Standard User',
      'LOBA_Assistente_Comercial'
    );
    LOBA_AC_TestData.grantActivities(rep.Id);
    List<String> lines;

    System.runAs(rep) {
      lines = LOBA_AC_VerificarCapacidades.lines();
    }

    Assert.isTrue(
      lines.contains(
        yesBy(
          System.Label.LOBA_AC_Capacidades_Apagar,
          LOBA_AC_Config.CAPABILITY_DELETE_ACTIVITY,
          'sim'
        )
      ),
      String.join(lines, '\n')
    );
  }

  @IsTest
  static void shouldSayNoAndNameTheKey_WhenTheDeleteSwitchIsOff() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.CAPABILITY_DELETE_ACTIVITY,
      'não'
    );

    Assert.isTrue(
      LOBA_AC_VerificarCapacidades.lines()
        .contains(
          String.format(
            System.Label.LOBA_AC_Capacidades_NaoInterruptor,
            new List<String>{
              System.Label.LOBA_AC_Capacidades_Apagar,
              LOBA_AC_Config.CAPABILITY_DELETE_ACTIVITY
            }
          )
        )
    );
  }

  @IsTest
  static void shouldSayNoAndNameTheMissingObject_WhenTheUserCannotEditTasksOrEvents() {
    User none = LOBA_AC_TestData.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Assistente_Comercial'
    );
    User tasksOnly = LOBA_AC_TestData.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Assistente_Comercial'
    );
    System.runAs(new User(Id = UserInfo.getUserId())) {
      PermissionSet onlyTasks = new PermissionSet(
        Name = 'LOBA_AC_Teste_Tarefas',
        Label = 'LOBA AC Teste Tarefas',
        PermissionsEditTask = true
      );
      insert onlyTasks;
      insert new PermissionSetAssignment(
        AssigneeId = tasksOnly.Id,
        PermissionSetId = onlyTasks.Id
      );
    }
    List<String> withoutBoth;
    List<String> withoutEvents;

    System.runAs(none) {
      withoutBoth = LOBA_AC_VerificarCapacidades.lines();
    }
    System.runAs(tasksOnly) {
      withoutEvents = LOBA_AC_VerificarCapacidades.lines();
    }

    String name = System.Label.LOBA_AC_Capacidades_Apagar;
    Assert.isTrue(
      withoutBoth.contains(
        String.format(
          System.Label.LOBA_AC_Capacidades_NaoAcesso,
          new List<String>{ name, Schema.SObjectType.Task.getLabel() }
        )
      ),
      String.join(withoutBoth, '\n')
    );
    Assert.isTrue(
      withoutEvents.contains(
        String.format(
          System.Label.LOBA_AC_Capacidades_NaoAcesso,
          new List<String>{ name, Schema.SObjectType.Event.getLabel() }
        )
      ),
      String.join(withoutEvents, '\n')
    );
  }

  @IsTest
  static void shouldEndWithThePlannerLines() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.CAPABILITY_PLANNER, 'sim');
    LOBA_AC_FontePlano.recordsOverride = new List<LOBA_AC_FontePlano>();

    List<String> lines = LOBA_AC_VerificarCapacidades.lines();

    Assert.areEqual(
      LOBA_AC_VerificarPlano.capabilityLines(),
      new List<String>{ lines[lines.size() - 2], lines[lines.size() - 1] }
    );
    Assert.isTrue(
      lines[lines.size() - 2].startsWith('Planear a semana: sim'),
      lines[lines.size() - 2]
    );
  }
}
