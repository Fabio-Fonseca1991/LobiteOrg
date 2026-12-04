/**
 * Smoke tests for the actions whose Lobite tests need the showcase records: "LOBA AC Criar tarefa" (prepare, then
 * create after the OK: a call, a meeting, a logged call; what it asks when the words aren't enough) and "LOBA AC
 * Emails por responder" (the decision-maker's email first; an email stops waiting once the rep reached its sender).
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
    LOBA_AC_CriarTarefa.Response prepared = criar(
      words('tarefa', 'telefone', 'amanhã', null, 'Ana')
    );

    Assert.isTrue(prepared.sucesso, 'Erro: ' + prepared.erro);
    Assert.isTrue(String.isNotBlank(prepared.pedido), 'Request to confirm');
    Assert.areEqual(0, [SELECT COUNT() FROM Task], 'Nothing created yet');

    Test.startTest();
    LOBA_AC_CriarTarefa.Response created = criar(confirmation(prepared));
    Test.stopTest();

    Assert.isTrue(created.sucesso, 'Erro: ' + created.erro);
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
  static void shouldCreateAMeeting_WhenTheRepConfirmsWhatWasPrepared() {
    Date tomorrow = Date.today().addDays(1);
    Opportunity deal = [SELECT Id, AccountId FROM Opportunity LIMIT 1];

    LOBA_AC_CriarTarefa.Response prepared = criar(
      words('reunião', null, 'amanhã', '15h', null)
    );

    Assert.isTrue(prepared.sucesso, 'Erro: ' + prepared.erro);
    Assert.isTrue(
      prepared.resumo.startsWith(
        'Vou marcar «Reunião com Ana Lopes · ' +
          LOBA_AC_TestData.ACCOUNT +
          '» amanhã ('
      ),
      prepared.resumo
    );
    Assert.isTrue(
      prepared.resumo.contains(', das 15:00 às 16:00'),
      prepared.resumo
    );
    Assert.isTrue(
      prepared.resumo.contains(
        ', ligada à oportunidade ' + LOBA_AC_TestData.DEAL
      ),
      prepared.resumo
    );
    Assert.isTrue(prepared.resumo.endsWith(' Confirmas?'), prepared.resumo);
    Assert.areEqual(0, [SELECT COUNT() FROM Event], 'Nothing created yet');

    Test.startTest();
    LOBA_AC_CriarTarefa.Response created = criar(confirmation(prepared));
    Test.stopTest();

    Assert.isTrue(created.sucesso, 'Erro: ' + created.erro);
    Assert.isTrue(
      created.resumo.startsWith('Marquei «Reunião com Ana Lopes · '),
      created.resumo
    );
    Assert.isTrue(
      created.resumo.endsWith(' às 15:00: está no teu Calendário.'),
      created.resumo
    );
    Event meeting = [
      SELECT
        Id,
        Subject,
        WhatId,
        WhoId,
        OwnerId,
        StartDateTime,
        DurationInMinutes,
        Location
      FROM Event
    ];
    Assert.areEqual(meeting.Id, created.registoId, 'Created Id');
    Assert.areEqual(
      'Reunião com Ana Lopes · ' + LOBA_AC_TestData.ACCOUNT,
      meeting.Subject,
      'Subject'
    );
    Assert.areEqual(deal.Id, meeting.WhatId, 'On the deal');
    Assert.areEqual(
      [SELECT Id FROM Contact LIMIT 1].Id,
      meeting.WhoId,
      'With the decision-maker: no contact was named'
    );
    Assert.areEqual(UserInfo.getUserId(), meeting.OwnerId, 'In his calendar');
    Assert.areEqual(
      LOBA_AC_DataHora.lisbon(tomorrow, Time.newInstance(15, 0, 0, 0)),
      meeting.StartDateTime,
      '15h in Lisbon'
    );
    Assert.areEqual(
      LOBA_AC_PedidoRegisto.MEETING_MINUTES,
      meeting.DurationInMinutes,
      'One hour'
    );
    Assert.areEqual(
      LOBA_AC_CalendarSelector.addressOf(
        [
          SELECT BillingStreet, BillingPostalCode, BillingCity
          FROM Account
          WHERE Id = :deal.AccountId
        ]
      ),
      meeting.Location,
      'At the client\'s address'
    );
  }

  @IsTest
  static void shouldWarnOfAClash_WhenTheCalendarIsBusyAtThatHour() {
    Datetime busyFrom = LOBA_AC_DataHora.lisbon(
      Date.today().addDays(1),
      Time.newInstance(15, 30, 0, 0)
    );
    insert LOBA_AC_TestData.newMeeting(null, 'Reunião interna', busyFrom);

    LOBA_AC_CriarTarefa.Response prepared = criar(
      words('reunião', null, 'amanhã', '15h', 'Ana')
    );

    Assert.isTrue(prepared.sucesso, 'A clash only warns: ' + prepared.erro);
    Assert.isTrue(
      prepared.resumo.contains(
        ' Atenção: nessa hora já tens «Reunião interna» (15:30–16:30).'
      ),
      prepared.resumo
    );
    Assert.areEqual(
      1,
      [SELECT COUNT() FROM Event],
      'Only the meeting he already had'
    );
  }

  @IsTest
  static void shouldLogAPastCall_WhenTheRepConfirmsWhatWasPrepared() {
    Date yesterday = Date.today().addDays(-1);
    LOBA_AC_CriarTarefa.Request request = words(
      'registo',
      'telefone',
      'ontem',
      null,
      'Ana'
    );
    request.nota = 'Aceitou rever a proposta';

    LOBA_AC_CriarTarefa.Response prepared = criar(request);

    Assert.isTrue(prepared.sucesso, 'Erro: ' + prepared.erro);
    Assert.isTrue(
      prepared.resumo.startsWith(
        'Vou registar «Chamada com Ana Lopes · ' +
          LOBA_AC_TestData.ACCOUNT +
          '» como feita ontem ('
      ),
      prepared.resumo
    );
    Assert.isTrue(
      prepared.resumo.contains(', com a nota «Aceitou rever a proposta»'),
      prepared.resumo
    );
    Assert.areEqual(0, [SELECT COUNT() FROM Task], 'Nothing created yet');

    Test.startTest();
    LOBA_AC_CriarTarefa.Response created = criar(confirmation(prepared));
    Test.stopTest();

    Assert.isTrue(created.sucesso, 'Erro: ' + created.erro);
    Assert.isTrue(
      created.resumo.startsWith('Registei «Chamada com Ana Lopes · '),
      created.resumo
    );
    Assert.isTrue(
      created.resumo.endsWith(
        ': fica no histórico da oportunidade ' +
          LOBA_AC_TestData.DEAL +
          ' e conta como atividade.'
      ),
      created.resumo
    );
    Task call = [
      SELECT Id, WhatId, WhoId, IsClosed, ActivityDate, TaskSubtype, Description
      FROM Task
    ];
    Assert.areEqual(call.Id, created.registoId, 'Created Id');
    Assert.isTrue(call.IsClosed, 'Done: it counts as activity');
    Assert.areEqual(yesterday, call.ActivityDate, 'The day it happened');
    Assert.areEqual('Call', call.TaskSubtype, 'A logged call');
    Assert.areEqual('Aceitou rever a proposta', call.Description, 'His note');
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
  }

  @IsTest
  static void shouldRefuseToLogACall_WhenTheDayIsStillToCome() {
    LOBA_AC_CriarTarefa.Response response = criar(
      words('registo', 'telefone', 'amanhã', null, 'Ana')
    );

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.areEqual(
      'Um registo é de algo que já aconteceu: diz hoje ou um dia que já passou.',
      response.erro,
      'Message'
    );
    Assert.areEqual(0, [SELECT COUNT() FROM Task], 'Nothing created');
  }

  @IsTest
  static void shouldSayWhatIsMissing_WhenTheWordsAreNotEnough() {
    LOBA_AC_CriarTarefa.Request elsewhere = words(
      'tarefa',
      null,
      null,
      null,
      null
    );
    elsewhere.relacionado = 'Cliente Que Não Existe';

    Assert.areEqual(
      'Diz se é uma tarefa, uma reunião ou o registo de algo que já fizeste.',
      criar(words(null, null, 'amanhã', '15h', 'Ana')).erro,
      'No kind'
    );
    Assert.areEqual(
      'Para marcar a reunião preciso da hora.',
      criar(words('reunião', null, 'amanhã', null, 'Ana')).erro,
      'A meeting without an hour'
    );
    Assert.areEqual(
      'Não percebi o dia «xpto»: diz por exemplo amanhã, quinta ou 22/10.',
      criar(words('tarefa', null, 'xpto', null, 'Ana')).erro,
      'Not a day'
    );
    Assert.areEqual(
      'Não percebi a hora «às tantas»: diz por exemplo 15h ou 15:30.',
      criar(words('reunião', null, 'amanhã', 'às tantas', 'Ana')).erro,
      'Not an hour'
    );
    Assert.areEqual(
      'Esse dia já passou: escolhe hoje ou um dia à frente.',
      criar(words('tarefa', null, 'ontem', null, 'Ana')).erro,
      'A task due yesterday'
    );
    Assert.areEqual(
      'Não encontrei «Cliente Que Não Existe» nas tuas oportunidades abertas nem nas tuas contas.',
      criar(elsewhere).erro,
      'An unknown client'
    );
    LOBA_AC_CriarTarefa.Response stranger = criar(
      words('tarefa', null, null, null, 'Zacarias')
    );
    Assert.areEqual(
      'Não encontrei «Zacarias» nos contactos de ' +
        LOBA_AC_TestData.ACCOUNT +
        ': diz qual é.',
      stranger.erro,
      'An unknown contact'
    );
    Assert.areEqual('Ana Lopes', stranger.candidatos, 'Whom he can name');
    Assert.areEqual(0, [SELECT COUNT() FROM Task], 'Nothing created');
  }

  /** The rep's words about the deal of the setup, to prepare. */
  private static LOBA_AC_CriarTarefa.Request words(
    String kind,
    String channel,
    String day,
    String hour,
    String contact
  ) {
    LOBA_AC_CriarTarefa.Request request = new LOBA_AC_CriarTarefa.Request();
    request.confirmar = false;
    request.tipo = kind;
    request.canal = channel;
    request.data = day;
    request.hora = hour;
    request.relacionado = 'Sales Cloud Teste';
    request.contacto = contact;
    return request;
  }

  /** The rep's OK: the request the action prepared, to create. */
  private static LOBA_AC_CriarTarefa.Request confirmation(
    LOBA_AC_CriarTarefa.Response prepared
  ) {
    LOBA_AC_CriarTarefa.Request confirm = new LOBA_AC_CriarTarefa.Request();
    confirm.confirmar = true;
    confirm.pedido = prepared.pedido;
    return confirm;
  }

  @IsTest
  static void shouldPutTheDecisionMakersEmailFirst() {
    receiveFromAna('Proposta revista', 3);

    Test.startTest();
    LOBA_AC_EmailsPorResponder.Response response = emailsToAnswer(null);
    Test.stopTest();

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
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
    Assert.areEqual(1, response.registos.size(), 'The deal as a card');
    Assert.areEqual(
      [SELECT Id FROM Opportunity LIMIT 1].Id,
      response.registos[0].Id,
      'The email\'s deal'
    );
  }

  @IsTest
  static void shouldCutTheList_WhenALimitIsGiven() {
    receiveFromAna('Proposta revista', 3);
    receiveFromAna('Datas do arranque', 5);

    Test.startTest();
    LOBA_AC_EmailsPorResponder.Response response = emailsToAnswer(1);
    Test.stopTest();

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(2, response.total, response.lista);
    List<String> lines = response.lista.split('\n');
    Assert.areEqual(
      3,
      lines.size(),
      'Header, one email, the rest: ' + response.lista
    );
    Assert.areEqual('… e mais 1', lines[2], 'The rest');
  }

  @IsTest
  static void shouldDropAnEmail_WhenTheRepLoggedACallToTheSenderAfterwards() {
    receiveFromAna('Proposta revista', 3);
    LOBA_AC_CriarTarefa.Response logged = criar(
      confirmation(criar(words('registo', 'telefone', 'hoje', null, 'Ana')))
    );
    Assert.isTrue(logged.sucesso, 'Call logged: ' + logged.erro);

    Test.startTest();
    LOBA_AC_EmailsPorResponder.Response response = emailsToAnswer(null);
    Test.stopTest();

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(0, response.total, 'Answered by phone: ' + response.lista);
    Assert.isTrue(
      response.lista.startsWith('EMAILS POR RESPONDER nenhum nos últimos '),
      response.lista
    );
    Assert.isTrue(response.registos.isEmpty(), 'No cards');
  }

  @IsTest
  static void shouldDropAnEmail_WhenTheRepEmailedTheSenderAfterwards() {
    receiveFromAna('Proposta revista', 3);
    EmailMessage reply = LOBA_AC_TestData.newReceivedEmail(
      [SELECT Id FROM Opportunity LIMIT 1].Id,
      'RE: Proposta revista',
      'Segue a proposta revista.',
      1
    );
    reply.Incoming = false;
    reply.Status = '3';
    LOBA_AC_TestData.insertEmails(
      new List<EmailMessage>{ reply },
      new List<Id>{ [SELECT Id FROM Contact LIMIT 1].Id },
      UserInfo.getUserId()
    );

    Test.startTest();
    LOBA_AC_EmailsPorResponder.Response response = emailsToAnswer(null);
    Test.stopTest();

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(0, response.total, 'Answered by email: ' + response.lista);
  }

  @IsTest
  static void shouldDropAnEmail_WhenTheRepMetTheSenderAfterwards() {
    receiveFromAna('Proposta revista', 3);
    insert meetingWithAna(Datetime.now().addMinutes(-90));

    Test.startTest();
    LOBA_AC_EmailsPorResponder.Response response = emailsToAnswer(null);
    Test.stopTest();

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(
      0,
      response.total,
      'Answered in a meeting: ' + response.lista
    );
  }

  @IsTest
  static void shouldKeepAnEmail_WhenTheMeetingWithTheSenderDidNotHappen() {
    receiveFromAna('Proposta revista', 3);
    Event meeting = meetingWithAna(Datetime.now().addMinutes(-90));
    meeting.LOBA_Resultado__c = 'Nao realizada';
    insert meeting;

    Test.startTest();
    LOBA_AC_EmailsPorResponder.Response response = emailsToAnswer(null);
    Test.stopTest();

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(
      1,
      response.total,
      'A meeting that did not happen answers nothing: ' + response.lista
    );
  }

  @IsTest
  static void shouldKeepTheNewestEmails_WhenTheMailboxHasMoreThanTheSelectorReads() {
    // A busy mailbox has more unanswered emails than one query reads: the newest come, the oldest are left out.
    LOBA_AC_EmailSelector.maxRows = 1;
    receiveFromAna('Pedido antigo', 50);
    receiveFromAna('Pedido recente', 2);

    Test.startTest();
    LOBA_AC_EmailsPorResponder.Response response = emailsToAnswer(null);
    Test.stopTest();

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(1, response.total, response.lista);
    Assert.isTrue(
      response.lista.contains('Pedido recente'),
      'The newest: ' + response.lista
    );
    Assert.isFalse(
      response.lista.contains('Pedido antigo'),
      'Not the oldest: ' + response.lista
    );
  }

  /** An email from the decision-maker on the deal of the setup, still to answer. */
  private static void receiveFromAna(String subject, Integer hoursAgo) {
    LOBA_AC_TestData.insertEmails(
      new List<EmailMessage>{
        LOBA_AC_TestData.newReceivedEmail(
          [SELECT Id FROM Opportunity LIMIT 1].Id,
          subject,
          'Precisamos da proposta revista até sexta, é urgente.',
          hoursAgo
        )
      },
      new List<Id>{ [SELECT Id FROM Contact LIMIT 1].Id },
      UserInfo.getUserId()
    );
  }

  /** A meeting with the decision-maker on the deal of the setup (not inserted). */
  private static Event meetingWithAna(Datetime starts) {
    Event meeting = LOBA_AC_TestData.newMeeting(
      [SELECT Id FROM Opportunity LIMIT 1].Id,
      'Reunião de teste',
      starts
    );
    meeting.WhoId = [SELECT Id FROM Contact LIMIT 1].Id;
    return meeting;
  }

  private static LOBA_AC_EmailsPorResponder.Response emailsToAnswer(
    Integer maxLines
  ) {
    LOBA_AC_EmailsPorResponder.Request request = new LOBA_AC_EmailsPorResponder.Request();
    request.limite = maxLines;
    return LOBA_AC_EmailsPorResponder.listar(
      new List<LOBA_AC_EmailsPorResponder.Request>{ request }
    )[0];
  }
}
