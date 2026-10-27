/**
 * Tests for the meeting numbers on the deal (LOBA_ResumoReunioes, kept by the Event and Task triggers) and the
 * agent's written summary of the notes ("LOBA Resumir reuniões").
 */
@IsTest
private class LOBA_ResumoReunioesTest {
  @TestSetup
  static void setup() {
    LOBA_TestDataPropostas.createRuralProject(
      LOBA_TestDataPropostas.createCatalogue()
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
    Event notHeld = LOBA_TestDataFactory.newMeeting(deal.Id, null, 3);
    notHeld.LOBA_Resultado__c = 'Nao realizada';
    Event moved = LOBA_TestDataFactory.newMeeting(deal.Id, null, 2);
    moved.LOBA_Resultado__c = 'Reagendada';
    Event next = LOBA_TestDataFactory.newMeeting(deal.Id, null, -4);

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
    LOBA_ResumirReunioes.Response response = summarise(
      LOBA_TestDataPropostas.OPP_RURAL,
      'x'.repeat(3000)
    );

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Opportunity deal = rural();
    Assert.isTrue(
      deal.LOBA_Resumo_Reunioes__c.startsWith(LOBA_ResumirReunioes.LABEL),
      deal.LOBA_Resumo_Reunioes__c.left(80)
    );
    Assert.areEqual(
      LOBA_ResumirReunioes.MAX_LENGTH,
      deal.LOBA_Resumo_Reunioes__c.length(),
      'Trimmed'
    );
    Assert.isNotNull(deal.LOBA_Resumo_Reunioes_Em__c, 'When');
  }

  @IsTest
  static void shouldShowTheSummaryAsSaved_WithoutSaving_WhenReviewing() {
    LOBA_ResumirReunioes.Request request = new LOBA_ResumirReunioes.Request();
    request.oportunidade = LOBA_TestDataPropostas.OPP_RURAL;
    request.resumo = '  Cozinha de 48 m², sem gás.  ';
    request.modo = 'rever';

    LOBA_ResumirReunioes.Response reviewed = LOBA_ResumirReunioes.resumir(
      new List<LOBA_ResumirReunioes.Request>{ request }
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
    LOBA_ResumirReunioes.Response response = summarise(
      LOBA_TestDataPropostas.OPP_RURAL,
      ' '
    );

    Assert.isFalse(response.sucesso, 'Blank');
    Assert.areEqual(LOBA_ResumirReunioes.ERROR_BLANK, response.erro, 'Message');
  }

  @IsTest
  static void shouldWriteAsRep_WhenMinimumAccessUserWithPermissionSet() {
    User rep = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    LOBA_ResumirReunioes.Response response;

    System.runAs(rep) {
      response = summarise(
        LOBA_TestDataPropostas.OPP_RURAL,
        'Querem cozinha só elétrica; sem gás no edifício.'
      );
    }

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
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
      WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
    ];
  }

  private static LOBA_ResumirReunioes.Response summarise(
    String deal,
    String text
  ) {
    LOBA_ResumirReunioes.Request request = new LOBA_ResumirReunioes.Request();
    request.oportunidade = deal;
    request.resumo = text;
    return LOBA_ResumirReunioes.resumir(
      new List<LOBA_ResumirReunioes.Request>{ request }
    )[0];
  }
}
