/**
 * Tests for "LOBA AC Resumo do negócio": the deal in a few lines and what is missing.
 */
@IsTest
private class LOBA_AC_ResumoNegocioTest {
  @TestSetup
  static void setup() {
    LOBA_AC_TestData.createDealWithDecisionMaker();
  }

  private static LOBA_AC_ResumoNegocio.Response summarise(String term) {
    LOBA_AC_TestData.useAmount();
    LOBA_AC_ResumoNegocio.Request request = new LOBA_AC_ResumoNegocio.Request();
    request.oportunidade = term;
    return LOBA_AC_ResumoNegocio.resumir(
      new List<LOBA_AC_ResumoNegocio.Request>{ request }
    )[0];
  }

  private static Opportunity deal() {
    return [SELECT Id, AccountId FROM Opportunity LIMIT 1];
  }

  @IsTest
  static void shouldSummariseByName_WithTheDecisionMaker() {
    Test.startTest();
    LOBA_AC_ResumoNegocio.Response response = summarise('Sales Cloud Teste');
    Test.stopTest();

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.isTrue(
      response.resumo.startsWith(LOBA_AC_TestData.DEAL),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains(
        'Fase ' + LOBA_AC_Config.get(LOBA_AC_Config.STAGE_PROPOSAL)
      ),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains('Decisor: Ana Lopes (Diretor de TI)'),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains('Último contacto: nenhum registado'),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains('Falta: próximo passo'),
      response.resumo
    );
    Assert.areEqual(1, response.registos.size(), 'One card');
  }

  @IsTest
  static void shouldFindTheDeal_FromItsAccountPage() {
    LOBA_AC_ResumoNegocio.Response response = summarise(deal().AccountId);

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
  }

  @IsTest
  static void shouldShowTheLastAndNextContact() {
    Opportunity record = deal();
    record.NextStep = 'Enviar a proposta revista';
    update record;
    insert (Task) LOBA_AC_TestData.fillRequired(
      new Task(
        WhatId = record.Id,
        Subject = 'Chamada com a Ana',
        ActivityDate = Date.today().addDays(-2),
        Status = 'Completed'
      )
    );
    insert LOBA_AC_TestData.newMeeting(
      record.Id,
      'Demo ao cliente',
      Datetime.now().addDays(3)
    );

    LOBA_AC_ResumoNegocio.Response response = summarise(record.Id);

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.isTrue(
      response.resumo.contains('Próximo passo: Enviar a proposta revista'),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains('Último contacto: Chamada com a Ana'),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains('Próximo contacto: Demo ao cliente'),
      response.resumo
    );
    Assert.isFalse(response.resumo.contains('Falta:'), response.resumo);
  }

  @IsTest
  static void shouldShowTheLastClientEmail() {
    Opportunity record = deal();
    Contact sender = [SELECT FirstName, LastName, Email FROM Contact LIMIT 1];
    insert LOBA_AC_TestData.newReceivedEmail(
      record.Id,
      sender,
      'Dúvida sobre o âmbito',
      'Podem incluir a integração com o ERP?',
      Datetime.now().addHours(-5)
    );

    LOBA_AC_ResumoNegocio.Response response = summarise(record.Id);

    Assert.isTrue(
      response.resumo.contains(
        'Último email do cliente: «Dúvida sobre o âmbito», de Ana Lopes'
      ),
      response.resumo
    );
    Assert.isTrue(response.resumo.contains('(por responder)'), response.resumo);
  }

  @IsTest
  static void shouldSayWhenNothingMatches() {
    LOBA_AC_ResumoNegocio.Response response = summarise('Não existe');

    Assert.isFalse(response.sucesso, 'Nothing found');
    Assert.isTrue(response.erro.startsWith('Não encontrei'), response.erro);
  }

  @IsTest
  static void shouldOfferCandidates_WhenTheNameIsShared() {
    Opportunity record = deal();
    insert LOBA_AC_TestData.newOpportunity(
      record.AccountId,
      LOBA_AC_TestData.DEAL + ' Fase 2',
      LOBA_AC_Config.STAGE_QUALIFY,
      5000,
      Date.today().addDays(60)
    );

    LOBA_AC_ResumoNegocio.Response response = summarise('Sales Cloud Teste');

    Assert.isFalse(response.sucesso, 'Two deals');
    Assert.isTrue(String.isNotBlank(response.candidatas), 'Candidates');
  }

  @IsTest
  static void shouldAddTheConfiguredExtraFields_WithStandardFields() {
    Opportunity record = deal();
    record.Description = 'Cliente quer entrega em duas fases';
    record.TotalOpportunityQuantity = 3;
    update record;
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.EXTRA_FIELDS_OPPORTUNITY,
      'Description;TotalOpportunityQuantity;NaoExiste__c;NextStep'
    );

    LOBA_AC_ResumoNegocio.Response response = summarise(record.Id);

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.isTrue(
      response.resumo.contains(
        Opportunity.Description.getDescribe().getLabel() +
        ': Cliente quer entrega em duas fases'
      ),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains(
        Opportunity.TotalOpportunityQuantity.getDescribe().getLabel() + ': 3'
      ),
      response.resumo
    );
    Assert.isFalse(
      response.resumo.contains('NaoExiste'),
      'A field that does not exist is left out: ' + response.resumo
    );
  }

  @IsTest
  static void shouldNotChangeTheSummary_WhenNoExtraFieldIsConfigured() {
    Opportunity record = deal();
    record.Description = 'Não deve aparecer';
    update record;

    LOBA_AC_ResumoNegocio.Response response = summarise(record.Id);

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.isFalse(
      response.resumo.contains('Não deve aparecer'),
      response.resumo
    );
  }
}
