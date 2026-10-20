/**
 * Tests for "LOBA Criar tarefa" on the showcase records: the Comercial deal (Teste Comercial on Hotel Teste,
 * decision-maker Rui Matos, prefers phone) and the Role-play deal (Teste Role-play on Restaurante Teste, Nuno
 * Valente). Prepare first, then create what was prepared.
 */
@IsTest
private class LOBA_CriarTarefaTest {
  private static final String COMERCIAL = LOBA_TestDataFactory.OPP_COMERCIAL;
  private static final String ROLEPLAY = LOBA_TestDataFactory.OPP_ROLEPLAY;
  private static final String QUOTATION = LOBA_TestDataFactory.OPP_QUOTATION;

  @TestSetup
  static void setup() {
    LOBA_TestDataFactory.createShowcases();
  }

  // ─── Tasks ───────────────────────────────────────────────────────────

  @IsTest
  static void shouldPrepareACallTask_WithTheDecisionMakerAndAReminder() {
    LOBA_CriarTarefa.Response response = prepare(
      'tarefa',
      'telefone',
      'amanhã',
      '10h',
      COMERCIAL,
      null,
      null
    );

    Assert.isTrue(response.sucesso, 'Prepared: ' + response.erro);
    Assert.isTrue(
      response.resumo.startsWith(
        'Vou criar a tarefa «Ligar a Rui Matos · Hotel Teste» para amanhã (' +
          day(Date.today().addDays(1)) +
          '), com lembrete às 10:00, ligada à oportunidade ' +
          COMERCIAL +
          '.'
      ),
      response.resumo
    );
    Assert.isTrue(response.resumo.endsWith('Confirmas?'), response.resumo);
    Assert.isNotNull(response.pedido, 'Request kept for the confirmation');
    Assert.areEqual(
      0,
      [
        SELECT COUNT()
        FROM Task
        WHERE Subject = 'Ligar a Rui Matos · Hotel Teste'
      ],
      'Nothing created yet'
    );
  }

  @IsTest
  static void shouldCreateExactlyWhatWasPrepared_WhenConfirmed() {
    String pedido = prepare(
        'tarefa',
        'telefone',
        'amanhã',
        '10h',
        COMERCIAL,
        null,
        null
      )
      .pedido;

    Test.startTest();
    LOBA_CriarTarefa.Response response = confirm(pedido);
    Test.stopTest();

    Assert.isTrue(response.sucesso, 'Created: ' + response.erro);
    Task call = [
      SELECT
        Subject,
        ActivityDate,
        WhatId,
        WhoId,
        TaskSubtype,
        IsReminderSet,
        ReminderDateTime,
        Status
      FROM Task
      WHERE Id = :response.registoId
    ];
    Assert.areEqual('Ligar a Rui Matos · Hotel Teste', call.Subject, 'Subject');
    Assert.areEqual(Date.today().addDays(1), call.ActivityDate, 'Tomorrow');
    Assert.areEqual(opportunityId(COMERCIAL), call.WhatId, 'On the deal');
    Assert.areEqual(contactId('Matos'), call.WhoId, 'With the decision-maker');
    Assert.areEqual('Call', call.TaskSubtype, 'A call');
    Assert.isTrue(call.IsReminderSet, 'Reminder');
    Assert.areEqual(
      LOBA_DataHora.lisbon(
        Date.today().addDays(1),
        Time.newInstance(10, 0, 0, 0)
      ),
      call.ReminderDateTime,
      'At 10:00 in Lisbon'
    );
    Assert.areEqual('Not Started', call.Status, 'Open');
    Assert.isTrue(
      response.resumo.startsWith(
        'Criei a tarefa «Ligar a Rui Matos · Hotel Teste»'
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldRefuseATaskInThePast() {
    LOBA_CriarTarefa.Response response = prepare(
      'tarefa',
      'telefone',
      'ontem',
      null,
      COMERCIAL,
      null,
      null
    );

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.isTrue(
      response.erro.startsWith('Esse dia já passou'),
      response.erro
    );
  }

  @IsTest
  static void shouldUseTheAccount_WhenItHasNoOpenDeal() {
    LOBA_CriarTarefa.Response response = prepare(
      'tarefa',
      'email',
      'amanhã',
      null,
      'Restaurante Semelhante Teste',
      null,
      null
    );

    Assert.isTrue(response.sucesso, 'Prepared: ' + response.erro);
    Assert.isTrue(
      response.resumo.startsWith(
        'Vou criar a tarefa «Email · Restaurante Semelhante Teste»'
      ),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains('ligada à conta Restaurante Semelhante Teste'),
      response.resumo
    );
  }

  // ─── Meetings ────────────────────────────────────────────────────────

  @IsTest
  static void shouldWarnOfAHolidayAndAClash_BeforeAMeeting() {
    Date holiday = futureWeekdayHoliday();
    insert new Event(
      Subject = 'Reunião interna',
      ActivityDateTime = LOBA_DataHora.lisbon(
        holiday,
        Time.newInstance(15, 0, 0, 0)
      ),
      DurationInMinutes = 60
    );

    LOBA_CriarTarefa.Response response = prepare(
      'reunião',
      null,
      LOBA_OpportunityContextFormatter.formatDate(holiday),
      '15h30',
      ROLEPLAY,
      'Nuno',
      null
    );

    Assert.isTrue(response.sucesso, 'Prepared: ' + response.erro);
    Assert.isTrue(
      response.resumo.startsWith(
        'Vou marcar «Reunião com Nuno Valente · Restaurante Teste» '
      ),
      'A meeting stays a meeting: ' + response.resumo
    );
    Assert.isTrue(
      response.resumo.contains('das 15:30 às 16:30'),
      response.resumo
    );
    Assert.isTrue(response.resumo.contains('é feriado ('), response.resumo);
    Assert.isTrue(
      response.resumo.contains(
        'nessa hora já tens «Reunião interna» (15:00–16:00)'
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldAskForTheHour_OfAMeeting() {
    LOBA_CriarTarefa.Response response = prepare(
      'reunião',
      null,
      'amanhã',
      null,
      ROLEPLAY,
      null,
      null
    );

    Assert.isFalse(response.sucesso, 'Needs the hour');
    Assert.areEqual(
      'Para marcar a reunião preciso da hora.',
      response.erro,
      'Question for the rep'
    );
  }

  @IsTest
  static void shouldCreateAMeeting_InTheRepsCalendar() {
    Date day = Date.today().addDays(10);
    String pedido = prepare(
        'visita',
        'presencial',
        LOBA_OpportunityContextFormatter.formatDate(day),
        '11h',
        COMERCIAL,
        null,
        null
      )
      .pedido;

    LOBA_CriarTarefa.Response response = confirm(pedido);

    Event meeting = [
      SELECT Subject, StartDateTime, DurationInMinutes, WhatId
      FROM Event
      WHERE Id = :response.registoId
    ];
    Assert.areEqual('Visita · Hotel Teste', meeting.Subject, 'Subject');
    Assert.areEqual(
      LOBA_DataHora.lisbon(day, Time.newInstance(11, 0, 0, 0)),
      meeting.StartDateTime,
      '11:00 in Lisbon'
    );
    Assert.areEqual(60, meeting.DurationInMinutes, 'One hour');
    Assert.isTrue(
      response.resumo.endsWith('às 11:00: está no teu Calendário.'),
      response.resumo
    );
  }

  // ─── Logs ────────────────────────────────────────────────────────────

  @IsTest
  static void shouldLogACallDoneToday_AsACompletedTask() {
    LOBA_CriarTarefa.Response prepared = prepare(
      'registo',
      'telefone',
      null,
      null,
      COMERCIAL,
      null,
      'aceitou rever a proposta'
    );
    Assert.areEqual(
      'Vou registar «Chamada com Rui Matos · Hotel Teste» como feita hoje (' +
        day(Date.today()) +
        '), ligada à oportunidade ' +
        COMERCIAL +
        ', com a nota «aceitou rever a proposta». Confirmas?',
      prepared.resumo,
      'What will be logged'
    );

    LOBA_CriarTarefa.Response response = confirm(prepared.pedido);

    Task logged = [
      SELECT Status, TaskSubtype, ActivityDate, Description
      FROM Task
      WHERE Id = :response.registoId
    ];
    Assert.areEqual('Completed', logged.Status, 'Done');
    Assert.areEqual('Call', logged.TaskSubtype, 'A call');
    Assert.areEqual(Date.today(), logged.ActivityDate, 'Today');
    Assert.areEqual('aceitou rever a proposta', logged.Description, 'The note');
    Assert.isTrue(
      response.resumo.endsWith('e conta como atividade.'),
      response.resumo
    );
  }

  @IsTest
  static void shouldRefuseALogInTheFuture() {
    LOBA_CriarTarefa.Response response = prepare(
      'registo',
      'telefone',
      'amanhã',
      null,
      COMERCIAL,
      null,
      null
    );

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.isTrue(
      response.erro.startsWith('Um registo é de algo que já aconteceu'),
      response.erro
    );
  }

  @IsTest
  static void shouldSayItDidNotUnderstandTheDay() {
    LOBA_CriarTarefa.Response response = prepare(
      'tarefa',
      'telefone',
      'em breve',
      null,
      COMERCIAL,
      null,
      null
    );

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.areEqual(
      'Não percebi o dia «em breve»: diz por exemplo amanhã, quinta ou 22/10.',
      response.erro,
      'Message'
    );
  }

  @IsTest
  static void shouldSayItDidNotUnderstandTheHour() {
    LOBA_CriarTarefa.Response response = prepare(
      'tarefa',
      'telefone',
      'amanhã',
      'cedo',
      COMERCIAL,
      null,
      null
    );

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.areEqual(
      'Não percebi a hora «cedo»: diz por exemplo 15h ou 15:30.',
      response.erro,
      'Message'
    );
  }

  // ─── Who and what ────────────────────────────────────────────────────

  @IsTest
  static void shouldSayWhoIsThere_WhenTheContactIsNotFound() {
    LOBA_CriarTarefa.Response response = prepare(
      'tarefa',
      'telefone',
      'amanhã',
      null,
      COMERCIAL,
      'Joaquim',
      null
    );

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.isTrue(
      response.erro.startsWith(
        'Não encontrei «Joaquim» nos contactos de Hotel Teste'
      ),
      response.erro
    );
    Assert.areEqual('Rui Matos', response.candidatos, 'The contacts there');
  }

  @IsTest
  static void shouldFindTheDealsBuyer_WhenHerContactIsOnTheGroup() {
    // Patrícia Monteiro buys for the group: her contact is on Entidade Teste, with a Compras role on the deal.
    LOBA_CriarTarefa.Response response = prepare(
      'tarefa',
      'telefone',
      'amanhã',
      null,
      QUOTATION,
      'Patrícia Monteiro',
      null
    );

    Assert.isTrue(response.sucesso, 'Prepared: ' + response.erro);
    Assert.areEqual(
      contactId('Monteiro'),
      LOBA_PedidoRegisto.fromJson(response.pedido).contactoId,
      'The deal\'s buyer'
    );
  }

  @IsTest
  static void shouldFindAContactOfTheContaMae() {
    Id entityId = [SELECT Id FROM Account WHERE Name = 'Entidade Teste'].Id;
    update new Account(
      Id = [SELECT Id FROM Account WHERE Name = 'Hotel Teste']
      .Id,
      ParentId = entityId
    );
    insert LOBA_TestDataFactory.newContact(entityId, 'Carla Sousa', 'Telefone');

    LOBA_CriarTarefa.Response response = prepare(
      'tarefa',
      'telefone',
      'amanhã',
      null,
      COMERCIAL,
      'Carla',
      null
    );

    Assert.isTrue(response.sucesso, 'Prepared: ' + response.erro);
    Assert.areEqual(
      contactId('Sousa'),
      LOBA_PedidoRegisto.fromJson(response.pedido).contactoId,
      'The group\'s contact'
    );
  }

  @IsTest
  static void shouldAskWhichOne_WhenTheNameFitsSomeoneAtTheGroupToo() {
    // With the group's contacts in, "Rui" is both the hotel's Rui Matos and the group's Rui Costa.
    Id entityId = [SELECT Id FROM Account WHERE Name = 'Entidade Teste'].Id;
    update new Account(
      Id = [SELECT Id FROM Account WHERE Name = 'Hotel Teste']
      .Id,
      ParentId = entityId
    );
    insert LOBA_TestDataFactory.newContact(entityId, 'Rui Costa', 'Telefone');

    LOBA_CriarTarefa.Response response = prepare(
      'tarefa',
      'telefone',
      'amanhã',
      null,
      COMERCIAL,
      'Rui',
      null
    );

    Assert.isFalse(response.sucesso, 'Needs a choice');
    Assert.areEqual(
      'Há mais do que um «Rui» em Hotel Teste: diz qual é.',
      response.erro,
      'Message'
    );
    Assert.areEqual(
      'Rui Matos\nRui Costa',
      response.candidatos,
      'The hotel\'s contact first, then the group\'s'
    );
  }

  @IsTest
  static void shouldSayItCannotFindTheClient() {
    LOBA_CriarTarefa.Response response = prepare(
      'tarefa',
      'telefone',
      'amanhã',
      null,
      'Cliente Inexistente',
      null,
      null
    );

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.isTrue(
      response.erro.startsWith('Não encontrei «Cliente Inexistente»'),
      response.erro
    );
  }

  @IsTest
  static void shouldAskWhatKind_WhenTheWordsSayNone() {
    LOBA_CriarTarefa.Response response = prepare(
      'coisa',
      null,
      'amanhã',
      null,
      COMERCIAL,
      null,
      null
    );

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.isTrue(
      response.erro.startsWith('Diz se é uma tarefa, uma reunião'),
      response.erro
    );
  }

  @IsTest
  static void shouldRefuseToCreate_WithoutAPreparedRequest() {
    LOBA_CriarTarefa.Response response = confirm(null);

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.isTrue(
      response.erro.startsWith('Não tenho nada preparado'),
      response.erro
    );
  }

  @IsTest
  static void shouldKeepTheCleanSubject_WhenTheWordsOnlyRestateTheAction() {
    LOBA_CriarTarefa.Request request = new LOBA_CriarTarefa.Request();
    request.confirmar = false;
    request.tipo = 'registo';
    request.canal = 'telefone';
    request.assunto = 'Ligação ao Rui Matos para rever a proposta';
    request.relacionado = COMERCIAL;

    LOBA_CriarTarefa.Response response = LOBA_CriarTarefa.criar(
      new List<LOBA_CriarTarefa.Request>{ request }
    )[0];

    Assert.isTrue(
      response.resumo.startsWith(
        'Vou registar «Chamada com Rui Matos · Hotel Teste»'
      ),
      response.resumo
    );
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static LOBA_CriarTarefa.Response prepare(
    String kind,
    String channel,
    String dayText,
    String hour,
    String client,
    String contact,
    String note
  ) {
    LOBA_CriarTarefa.Request request = new LOBA_CriarTarefa.Request();
    request.confirmar = false;
    request.tipo = kind;
    request.canal = channel;
    request.data = dayText;
    request.hora = hour;
    request.relacionado = client;
    request.contacto = contact;
    request.nota = note;
    return LOBA_CriarTarefa.criar(
      new List<LOBA_CriarTarefa.Request>{ request }
    )[0];
  }

  private static LOBA_CriarTarefa.Response confirm(String pedido) {
    LOBA_CriarTarefa.Request request = new LOBA_CriarTarefa.Request();
    request.confirmar = true;
    request.pedido = pedido;
    return LOBA_CriarTarefa.criar(
      new List<LOBA_CriarTarefa.Request>{ request }
    )[0];
  }

  /** The next yearly national holiday on a weekday, at least a week ahead. */
  private static Date futureWeekdayHoliday() {
    Date earliest = Date.today().addDays(7);
    for (Integer year = earliest.year(); year <= earliest.year() + 3; year++) {
      for (
        Date candidate : new List<Date>{
          Date.newInstance(year, 12, 1),
          Date.newInstance(year, 12, 8),
          Date.newInstance(year, 12, 25),
          Date.newInstance(year, 10, 5)
        }
      ) {
        if (
          candidate >= earliest &&
          LOBA_PlanoSemana.weekdayIndex(candidate) < 5
        ) {
          return candidate;
        }
      }
    }
    return null;
  }

  private static String day(Date value) {
    return LOBA_OpportunityContextFormatter.formatDate(value);
  }

  private static Id opportunityId(String name) {
    return [SELECT Id FROM Opportunity WHERE Name = :name].Id;
  }

  private static Id contactId(String lastName) {
    return [SELECT Id FROM Contact WHERE LastName = :lastName LIMIT 1].Id;
  }
}
