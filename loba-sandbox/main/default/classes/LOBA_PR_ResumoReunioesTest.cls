/**
 * Tests for the meeting numbers on the deal (LOBA_ResumoReunioes, kept by the Event and Task triggers) and the
 * agent's written summary of the notes ("LOBA Resumir reuniões").
 * Clone of LOBA_ResumoReunioesTest (Quotation Manager v28), 2026-11-18.
 * On purpose, the meeting numbers are the original LOBA_ResumoReunioes' (the org's Event and Task triggers, and one
 * direct call to its refresh): org automation is not cloned. The clone under test is the action
 * LOBA_PR_ResumirReunioes, so its coverage depends on the original being deployed (Lobite).
 */
@IsTest
private class LOBA_PR_ResumoReunioesTest {
  @TestSetup
  static void setup() {
    LOBA_PR_TestDataPropostas.createRuralProject(
      LOBA_PR_TestDataPropostas.createCatalogue()
    );
  }

  @IsTest
  static void shouldCountHeldMeetingsAndTheLastContact_FromTheSetup() {
    Opportunity deal = rural();

    Assert.areEqual(2, deal.LOBA_Reunioes_Realizadas__c, 'Two meetings held');
    Assert.areEqual(
      Date.today().addDays(-5),
      deal.LOBA_Ultimo_Contacto__c,
      'The call 5 days ago is the latest'
    );
    Assert.isNull(deal.LOBA_Proxima_Reuniao__c, 'Nothing booked');
  }

  @IsTest
  static void shouldLeaveOutMeetingsNotHeldOrRescheduled_AndGiveTheNextOne() {
    Opportunity deal = rural();
    Event notHeld = LOBA_PR_TestDataFactory.newMeeting(deal.Id, null, 3);
    notHeld.LOBA_Resultado__c = 'Nao realizada';
    Event moved = LOBA_PR_TestDataFactory.newMeeting(deal.Id, null, 2);
    moved.LOBA_Resultado__c = 'Reagendada';
    Event next = LOBA_PR_TestDataFactory.newMeeting(deal.Id, null, -4);

    insert new List<Event>{ notHeld, moved, next };

    Opportunity after = rural();
    Assert.areEqual(2, after.LOBA_Reunioes_Realizadas__c, 'Still two');
    Assert.areEqual(
      Date.today().addDays(4),
      after.LOBA_Proxima_Reuniao__c,
      'Next meeting in 4 days'
    );
  }

  @IsTest
  static void shouldRecount_WhenAMeetingIsDeleted() {
    delete [
      SELECT Id
      FROM Event
      WHERE WhatId = :rural().Id
      ORDER BY ActivityDateTime
      LIMIT 1
    ];

    Assert.areEqual(1, rural().LOBA_Reunioes_Realizadas__c, 'One left');
  }

  @IsTest
  static void shouldStoreTheSummaryWithItsLabel_AndTrimIt() {
    LOBA_PR_ResumirReunioes.Response response = summarise(
      LOBA_PR_TestDataPropostas.OPP_RURAL,
      'x'.repeat(3000)
    );

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Opportunity deal = rural();
    Assert.isTrue(
      deal.LOBA_Resumo_Reunioes__c.startsWith(LOBA_PR_ResumirReunioes.LABEL),
      deal.LOBA_Resumo_Reunioes__c.left(80)
    );
    Assert.areEqual(
      LOBA_PR_ResumirReunioes.MAX_LENGTH,
      deal.LOBA_Resumo_Reunioes__c.length(),
      'Trimmed'
    );
    Assert.isNotNull(deal.LOBA_Resumo_Reunioes_Em__c, 'When');
  }

  @IsTest
  static void shouldShowTheSummaryAsSaved_WithoutSaving_WhenReviewing() {
    LOBA_PR_ResumirReunioes.Request request = new LOBA_PR_ResumirReunioes.Request();
    request.oportunidade = LOBA_PR_TestDataPropostas.OPP_RURAL;
    request.resumo = '  Cozinha de 48 m², sem gás.  ';
    request.modo = 'rever';

    LOBA_PR_ResumirReunioes.Response reviewed = LOBA_PR_ResumirReunioes.resumir(
      new List<LOBA_PR_ResumirReunioes.Request>{ request }
    )[0];

    Assert.isTrue(reviewed.sucesso, 'Erro: ' + reviewed.erro);
    Assert.areEqual('Cozinha de 48 m², sem gás.', reviewed.texto, 'As saved');
    Assert.areEqual(
      'Resumo a gravar na oportunidade:\nCozinha de 48 m², sem gás.',
      reviewed.resumo,
      'Shown for the OK'
    );
    Assert.isNull(rural().LOBA_Resumo_Reunioes__c, 'Nothing saved');
  }

  @IsTest
  static void shouldRefuse_WhenTheSummaryIsBlank() {
    LOBA_PR_ResumirReunioes.Response response = summarise(
      LOBA_PR_TestDataPropostas.OPP_RURAL,
      ' '
    );

    Assert.isFalse(response.sucesso, 'Blank');
    Assert.areEqual(
      LOBA_PR_ResumirReunioes.ERROR_BLANK,
      response.erro,
      'Message'
    );
  }

  @IsTest
  static void shouldWriteAsRep_WhenMinimumAccessUserWithPermissionSet() {
    User rep = LOBA_PR_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    LOBA_PR_ResumirReunioes.Response response;

    System.runAs(rep) {
      response = summarise(
        LOBA_PR_TestDataPropostas.OPP_RURAL,
        'Querem cozinha só elétrica; sem gás no edifício.'
      );
    }

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
  }

  @IsTest
  static void shouldMaintainReadOnlyDerivativesThroughTheRepsActivities() {
    User rep = LOBA_PR_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    Id dealId = rural().Id;
    Event meeting;
    System.runAs(rep) {
      Assert.isFalse(
        Opportunity.LOBA_Reunioes_Realizadas__c.getDescribe().isUpdateable(),
        'Derived FLS remains read-only'
      );
      meeting = LOBA_PR_TestDataFactory.newMeeting(dealId, null, 1);
      insert as user meeting;
      Assert.areEqual(
        3,
        rural().LOBA_Reunioes_Realizadas__c,
        'Trigger counts the new meeting despite read-only FLS'
      );
      Assert.areEqual(
        Date.today().addDays(-1),
        rural().LOBA_Ultimo_Contacto__c,
        'Last contact is refreshed'
      );
      meeting.LOBA_Resultado__c = 'Nao realizada';
      update as user meeting;
      Assert.areEqual(
        2,
        rural().LOBA_Reunioes_Realizadas__c,
        'Changing the meeting recomputes the count'
      );
      Assert.areEqual(
        Date.today().addDays(-5),
        rural().LOBA_Ultimo_Contacto__c,
        'The previous completed call becomes the latest'
      );
      Task call = LOBA_PR_TestDataFactory.newTask(
        dealId,
        null,
        'Call',
        0,
        null
      );
      insert as user call;
      Assert.areEqual(
        Date.today(),
        rural().LOBA_Ultimo_Contacto__c,
        'A completed call also refreshes the protected last-contact field'
      );
      Event next = LOBA_PR_TestDataFactory.newMeeting(dealId, null, -4);
      insert as user next;
      Assert.areEqual(
        Date.today().addDays(4),
        rural().LOBA_Proxima_Reuniao__c,
        'A future meeting refreshes the protected next-meeting field'
      );
    }
    Assert.areEqual(
      0,
      [SELECT COUNT() FROM LOBA_Falha_Tecnica__c WITH SYSTEM_MODE],
      'No diagnostic is created for successful writes'
    );
  }

  @IsTest
  static void shouldKeepSuccessfulDerivativeAndLogAFailedRecord() {
    Opportunity removed = [
      SELECT Id, AccountId
      FROM Opportunity
      WHERE Name = :LOBA_PR_TestDataPropostas.OPP_RURAL
      WITH SYSTEM_MODE
    ];
    Id goodId = removed.Id;
    Opportunity other = LOBA_PR_TestDataFactory.newOpportunity(
      'Atividade eliminada',
      removed.AccountId,
      LOBA_PR_TestDataFactory.RT_PROJECT,
      'Levantamento técnico',
      Date.today().addDays(60)
    );
    insert as system other;
    delete as system other;

    Assert.isFalse(
      LOBA_ResumoReunioes.refresh(
        new Set<Id>{ goodId, other.Id },
        Datetime.now()
      ),
      'Partial failure is observable'
    );

    Assert.areEqual(
      2,
      rural().LOBA_Reunioes_Realizadas__c,
      'Successful record remains updated'
    );
    LOBA_Falha_Tecnica__c failure = [
      SELECT LOBA_Operacao__c, LOBA_Registo_Id__c, LOBA_Codigo__c
      FROM LOBA_Falha_Tecnica__c
      WITH SYSTEM_MODE
    ];
    Assert.areEqual(
      LOBA_PR_FalhasTecnicas.REUNIOES,
      failure.LOBA_Operacao__c,
      'Operation is recoverable'
    );
    Assert.areEqual(
      String.valueOf(other.Id),
      failure.LOBA_Registo_Id__c,
      'Failed target is correlated'
    );
    Assert.isNotNull(failure.LOBA_Codigo__c, 'Platform error code is recorded');
  }

  private static Opportunity rural() {
    return [
      SELECT
        Id,
        LOBA_Reunioes_Realizadas__c,
        LOBA_Ultimo_Contacto__c,
        LOBA_Proxima_Reuniao__c,
        LOBA_Resumo_Reunioes__c,
        LOBA_Resumo_Reunioes_Em__c
      FROM Opportunity
      WHERE Name = :LOBA_PR_TestDataPropostas.OPP_RURAL
    ];
  }

  private static LOBA_PR_ResumirReunioes.Response summarise(
    String deal,
    String text
  ) {
    LOBA_PR_ResumirReunioes.Request request = new LOBA_PR_ResumirReunioes.Request();
    request.oportunidade = deal;
    request.resumo = text;
    return LOBA_PR_ResumirReunioes.resumir(
      new List<LOBA_PR_ResumirReunioes.Request>{ request }
    )[0];
  }
}
