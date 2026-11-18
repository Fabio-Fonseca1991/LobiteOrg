/**
 * Access denial, sanitized diagnostics and explicit manual recovery.
 * Clone of LOBA_FalhasTecnicasTest (Quotation Manager v28), 2026-11-18.
 * On purpose, the manual recovery it runs is the original LOBA_ReconciliarResumos: org automation is not cloned. Only
 * the logging (LOBA_PR_FalhasTecnicas.registar) is the clone's, so these tests cover the clone through the failures
 * they log and the original through their recovery, and they only compile where the original is deployed (Lobite).
 */
@IsTest
private class LOBA_PR_FalhasTecnicasTest {
  @TestSetup
  static void setup() {
    LOBA_PR_TestDataPropostas.createRuralProject(
      LOBA_PR_TestDataPropostas.createCatalogue()
    );
  }

  @IsTest
  static void shouldPersistDiagnosticWithoutGivingSalesAccessOrRecovery() {
    User rep = LOBA_PR_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    Id dealId = deal().Id;
    Boolean denied = false;
    System.runAs(rep) {
      Assert.isFalse(
        LOBA_Falha_Tecnica__c.SObjectType.getDescribe().isAccessible(),
        'Sales has no access to technical records'
      );
      LOBA_PR_FalhasTecnicas.registar(
        new List<LOBA_PR_FalhasTecnicas.Falha>{
          new LOBA_PR_FalhasTecnicas.Falha(
            LOBA_PR_FalhasTecnicas.REUNIOES,
            dealId,
            StatusCode.FIELD_CUSTOM_VALIDATION_EXCEPTION
          )
        }
      );
      try {
        LOBA_ReconciliarResumos.reconciliar(new List<Id>());
      } catch (LOBA_ReconciliarResumos.RecoveryException expected) {
        denied = true;
      }
    }
    Assert.isTrue(
      denied,
      'The entry point checks authorization even when called directly'
    );
    LOBA_Falha_Tecnica__c failure = [
      SELECT
        LOBA_Operacao__c,
        LOBA_Registo_Id__c,
        LOBA_Codigo__c,
        LOBA_Estado__c
      FROM LOBA_Falha_Tecnica__c
      WITH SYSTEM_MODE
    ];
    Assert.areEqual(
      'FIELD_CUSTOM_VALIDATION_EXCEPTION',
      failure.LOBA_Codigo__c,
      'Only the typed error code is stored'
    );
    Assert.areEqual(
      String.valueOf(dealId),
      failure.LOBA_Registo_Id__c,
      'The failure is correlated'
    );
    Assert.areEqual(
      'Aberta',
      failure.LOBA_Estado__c,
      'Nothing is retried automatically'
    );
  }

  @IsTest
  static void shouldRecalculateCurrentFactsAndResolveOnceWithExplicitAuthorization() {
    User operator = LOBA_PR_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Administrar_Falhas'
    );
    Opportunity current = deal();
    update as system new Opportunity(
      Id = current.Id,
      LOBA_Reunioes_Realizadas__c = 99
    );
    LOBA_PR_FalhasTecnicas.registar(
      new List<LOBA_PR_FalhasTecnicas.Falha>{
        new LOBA_PR_FalhasTecnicas.Falha(
          LOBA_PR_FalhasTecnicas.REUNIOES,
          current.Id,
          StatusCode.FIELD_CUSTOM_VALIDATION_EXCEPTION
        )
      }
    );
    Id failureId = [SELECT Id FROM LOBA_Falha_Tecnica__c WITH SYSTEM_MODE].Id;
    List<LOBA_ReconciliarResumos.Resultado> results;
    System.runAs(operator) {
      results = LOBA_ReconciliarResumos.reconciliar(
        new List<Id>{ failureId, failureId }
      );
    }
    Assert.areEqual(1, results.size(), 'Duplicate requests are deduplicated');
    Assert.isTrue(results[0].resolvida, results[0].mensagem);
    Assert.areEqual(
      2,
      deal().LOBA_Reunioes_Realizadas__c,
      'Current facts replace the stale derivative'
    );
    LOBA_Falha_Tecnica__c after = [
      SELECT LOBA_Estado__c, LOBA_Resolvida_Em__c, LOBA_Ultima_Tentativa__c
      FROM LOBA_Falha_Tecnica__c
      WHERE Id = :failureId
      WITH SYSTEM_MODE
    ];
    Assert.areEqual(
      'Resolvida',
      after.LOBA_Estado__c,
      'Resolution is recorded after success'
    );
    Assert.isNotNull(after.LOBA_Resolvida_Em__c, 'Resolution is timestamped');
    System.runAs(operator) {
      results = LOBA_ReconciliarResumos.reconciliar(new List<Id>{ failureId });
    }
    Assert.isTrue(
      results[0].mensagem.contains('não foi repetida'),
      'Resolved failures are not replayed'
    );
  }

  @IsTest
  static void shouldRecoverAnAccountAndRefuseUnrelatedOperations() {
    User operator = LOBA_PR_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Administrar_Falhas'
    );
    Opportunity current = deal();
    update as system new Account(
      Id = current.AccountId,
      LOBA_Propostas_Recusadas__c = 99
    );
    LOBA_PR_FalhasTecnicas.registar(
      new List<LOBA_PR_FalhasTecnicas.Falha>{
        new LOBA_PR_FalhasTecnicas.Falha(
          LOBA_PR_FalhasTecnicas.PROPOSTAS_CONTA,
          current.AccountId,
          StatusCode.FIELD_CUSTOM_VALIDATION_EXCEPTION
        ),
        new LOBA_PR_FalhasTecnicas.Falha(
          LOBA_PR_FalhasTecnicas.ALERTA_EMAIL,
          current.Id,
          StatusCode.UNKNOWN_EXCEPTION
        )
      }
    );
    List<Id> ids = new List<Id>(
      new Map<Id, LOBA_Falha_Tecnica__c>(
          [SELECT Id FROM LOBA_Falha_Tecnica__c WITH SYSTEM_MODE]
        )
        .keySet()
    );
    List<LOBA_ReconciliarResumos.Resultado> results;
    System.runAs(operator) {
      results = LOBA_ReconciliarResumos.reconciliar(ids);
    }
    Integer resolved = 0;
    for (LOBA_ReconciliarResumos.Resultado result : results) {
      resolved += result.resolvida ? 1 : 0;
    }
    Assert.areEqual(
      1,
      resolved,
      'Only supported summary operations can be recovered'
    );
    Assert.areEqual(
      3,
      [
        SELECT LOBA_Propostas_Recusadas__c
        FROM Account
        WHERE Id = :current.AccountId
        WITH SYSTEM_MODE
      ]
      .LOBA_Propostas_Recusadas__c,
      'Account derives from all current quotes'
    );
    Assert.areEqual(
      0,
      Limits.getEmailInvocations(),
      'Summary recovery never sends email'
    );
  }

  @IsTest
  static void shouldRefuseInvalidTargetsAndIgnoreUnrecognizedOperationText() {
    User operator = LOBA_PR_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Administrar_Falhas'
    );
    Opportunity current = deal();
    LOBA_PR_FalhasTecnicas.registar(
      new List<LOBA_PR_FalhasTecnicas.Falha>{
        new LOBA_PR_FalhasTecnicas.Falha(
          'Private customer note',
          current.Id,
          StatusCode.UNKNOWN_EXCEPTION
        ),
        new LOBA_PR_FalhasTecnicas.Falha(
          LOBA_PR_FalhasTecnicas.REUNIOES,
          current.AccountId,
          null
        )
      }
    );
    List<LOBA_Falha_Tecnica__c> failures = [
      SELECT Id
      FROM LOBA_Falha_Tecnica__c
      WITH SYSTEM_MODE
    ];
    Assert.areEqual(
      1,
      failures.size(),
      'Unrecognized operation text is never persisted'
    );
    System.runAs(operator) {
      List<LOBA_ReconciliarResumos.Resultado> results = LOBA_ReconciliarResumos.reconciliar(
        new List<Id>{ failures[0].Id }
      );
      Assert.isFalse(
        results[0].resolvida,
        'A meeting summary cannot update an Account target'
      );
    }
    Assert.areEqual(
      'Aberta',
      [
        SELECT LOBA_Estado__c
        FROM LOBA_Falha_Tecnica__c
        WHERE Id = :failures[0].Id
        WITH SYSTEM_MODE
      ]
      .LOBA_Estado__c,
      'Unresolved failures remain visible'
    );
  }

  @IsTest
  static void shouldRecoverTwentyTargetsWithAFixedQueryBudget() {
    User operator = LOBA_PR_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Administrar_Falhas'
    );
    Id accountId = deal().AccountId;
    List<Opportunity> targets = new List<Opportunity>();
    for (Integer i = 0; i < 20; i++) {
      Opportunity target = LOBA_PR_TestDataFactory.newOpportunity(
        'Recuperação ' + i,
        accountId,
        LOBA_PR_TestDataFactory.RT_PROJECT,
        'Levantamento técnico',
        Date.today().addDays(60)
      );
      target.LOBA_Reunioes_Realizadas__c = 99;
      targets.add(target);
    }
    insert as system targets;
    List<LOBA_PR_FalhasTecnicas.Falha> failures = new List<LOBA_PR_FalhasTecnicas.Falha>();
    for (Opportunity target : targets) {
      failures.add(
        new LOBA_PR_FalhasTecnicas.Falha(
          LOBA_PR_FalhasTecnicas.REUNIOES,
          target.Id,
          StatusCode.UNKNOWN_EXCEPTION
        )
      );
    }
    LOBA_PR_FalhasTecnicas.registar(failures);
    List<Id> ids = new List<Id>(
      new Map<Id, LOBA_Falha_Tecnica__c>(
          [SELECT Id FROM LOBA_Falha_Tecnica__c WITH SYSTEM_MODE]
        )
        .keySet()
    );
    List<LOBA_ReconciliarResumos.Resultado> results;
    Test.startTest();
    System.runAs(operator) {
      results = LOBA_ReconciliarResumos.reconciliar(ids);
    }
    Integer queryCount = Limits.getQueries();
    Test.stopTest();
    Assert.isTrue(
      queryCount <= 10,
      'Twenty targets must be processed together, rather than querying per failure: ' +
      queryCount
    );
    Assert.areEqual(
      20,
      results.size(),
      'A result is returned for every selected failure'
    );
    for (LOBA_ReconciliarResumos.Resultado result : results) {
      Assert.isTrue(result.resolvida, result.mensagem);
    }
    Set<Id> targetIds = new Map<Id, Opportunity>(targets).keySet();
    Assert.areEqual(
      0,
      [
        SELECT COUNT()
        FROM Opportunity
        WHERE Id IN :targetIds AND LOBA_Reunioes_Realizadas__c != 0
        WITH SYSTEM_MODE
      ],
      'All stale counts were corrected'
    );
  }

  @IsTest
  static void shouldKeepTheWholeRecoveryGroupOpenIfAnyTargetFails() {
    User operator = LOBA_PR_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Administrar_Falhas'
    );
    Opportunity current = deal();
    Opportunity removed = LOBA_PR_TestDataFactory.newOpportunity(
      'Eliminada na recuperação',
      current.AccountId,
      LOBA_PR_TestDataFactory.RT_PROJECT,
      'Levantamento técnico',
      Date.today().addDays(60)
    );
    insert as system removed;
    delete as system removed;
    LOBA_PR_FalhasTecnicas.registar(
      new List<LOBA_PR_FalhasTecnicas.Falha>{
        new LOBA_PR_FalhasTecnicas.Falha(
          LOBA_PR_FalhasTecnicas.REUNIOES,
          current.Id,
          StatusCode.UNKNOWN_EXCEPTION
        ),
        new LOBA_PR_FalhasTecnicas.Falha(
          LOBA_PR_FalhasTecnicas.REUNIOES,
          removed.Id,
          StatusCode.UNKNOWN_EXCEPTION
        )
      }
    );
    List<Id> ids = new List<Id>(
      new Map<Id, LOBA_Falha_Tecnica__c>(
          [SELECT Id FROM LOBA_Falha_Tecnica__c WITH SYSTEM_MODE]
        )
        .keySet()
    );
    List<LOBA_ReconciliarResumos.Resultado> results;
    System.runAs(operator) {
      results = LOBA_ReconciliarResumos.reconciliar(ids);
    }
    for (LOBA_ReconciliarResumos.Resultado result : results) {
      Assert.isFalse(
        result.resolvida,
        'No selected diagnosis in the failed group claims complete recovery'
      );
    }
    Assert.areEqual(
      2,
      deal().LOBA_Reunioes_Realizadas__c,
      'The healthy target was still recomputed by partial DML'
    );
    Assert.areEqual(
      0,
      [
        SELECT COUNT()
        FROM LOBA_Falha_Tecnica__c
        WHERE Id IN :ids AND LOBA_Estado__c = 'Resolvida'
        WITH SYSTEM_MODE
      ],
      'Both selected diagnoses remain open'
    );
  }

  private static Opportunity deal() {
    return [
      SELECT Id, AccountId, LOBA_Reunioes_Realizadas__c
      FROM Opportunity
      WHERE Name = :LOBA_PR_TestDataPropostas.OPP_RURAL
      WITH SYSTEM_MODE
    ];
  }
}
