/**
 * Smoke tests on LOBA's model for the actions ported from Lobite whose own tests need the Lobite showcase records:
 * "LOBA AC Criar tarefa" (prepare, then create after the OK) and "LOBA AC Emails por responder" (the decision-maker's
 * email on a deal in a key stage comes first).
 */
@IsTest
private class LOBA_AC_AcoesTest {
  @TestSetup
  static void setup() {
    LOBA_AC_TestData.createDealWithDecisionMaker();
  }

  private static LOBA_AC_CriarTarefa.Response criar(
    LOBA_AC_CriarTarefa.Request request
  ) {
    return LOBA_AC_CriarTarefa.criar(
      new List<LOBA_AC_CriarTarefa.Request>{ request }
    )[0];
  }

  @IsTest
  static void shouldPrepareThenCreateACall() {
    LOBA_AC_CriarTarefa.Request request = new LOBA_AC_CriarTarefa.Request();
    request.confirmar = false;
    request.tipo = 'tarefa';
    request.canal = 'telefone';
    request.data = 'amanhã';
    request.relacionado = 'Sales Cloud Teste';
    request.contacto = 'Ana';

    LOBA_AC_CriarTarefa.Response prepared = criar(request);

    Assert.isTrue(prepared.sucesso, prepared.erro);
    Assert.isTrue(String.isNotBlank(prepared.pedido), 'Request to confirm');
    Assert.areEqual(0, [SELECT COUNT() FROM Task], 'Nothing created yet');

    LOBA_AC_CriarTarefa.Request confirm = new LOBA_AC_CriarTarefa.Request();
    confirm.confirmar = true;
    confirm.pedido = prepared.pedido;
    Test.startTest();
    LOBA_AC_CriarTarefa.Response created = criar(confirm);
    Test.stopTest();

    Assert.isTrue(created.sucesso, created.erro);
    Task call = [SELECT Id, WhatId, WhoId FROM Task LIMIT 1];
    Assert.areEqual(
      [SELECT Id FROM Opportunity LIMIT 1].Id,
      call.WhatId,
      'On the deal'
    );
    Assert.areEqual(
      [SELECT Id FROM Contact LIMIT 1].Id,
      call.WhoId,
      'With Ana'
    );
    Assert.areEqual(call.Id, created.registoId, 'Created Id');
  }

  @IsTest
  static void shouldPutTheDecisionMakersEmailFirst() {
    Opportunity deal = [SELECT Id FROM Opportunity LIMIT 1];
    Contact ana = [SELECT Id FROM Contact LIMIT 1];
    EmailMessage fromAna = LOBA_AC_TestData.newReceivedEmail(
      deal.Id,
      'Proposta revista',
      'Precisamos da proposta revista até sexta, é urgente.',
      3
    );
    LOBA_AC_TestData.insertEmails(
      new List<EmailMessage>{ fromAna },
      new List<Id>{ ana.Id },
      UserInfo.getUserId()
    );
    LOBA_AC_EmailsPorResponder.Request request = new LOBA_AC_EmailsPorResponder.Request();

    Test.startTest();
    LOBA_AC_EmailsPorResponder.Response response = LOBA_AC_EmailsPorResponder.listar(
      new List<LOBA_AC_EmailsPorResponder.Request>{ request }
    )[0];
    Test.stopTest();

    Assert.isTrue(response.sucesso, response.erro);
    Assert.areEqual(1, response.total, response.lista);
    Assert.isTrue(
      response.lista.contains('quem escreve decide o negócio'),
      response.lista
    );
    Assert.isTrue(
      response.lista.contains(
        'negócio em ' + LOBA_AC_Config.get(LOBA_AC_Config.STAGE_PROPOSAL)
      ),
      response.lista
    );
  }
}
