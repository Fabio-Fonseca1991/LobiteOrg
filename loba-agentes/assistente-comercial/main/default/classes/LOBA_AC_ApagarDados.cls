/**
 * Test data and helpers shared by the tests of «LOBA AC Apagar tarefa ou reunião»: a rep (Standard User with
 * LOBA_Assistente_Comercial and Edit Tasks/Events) who owns a client, three tasks and two meetings, and the calls to the
 * action. Each test class has its own @TestSetup that calls setup().
 */
@IsTest
public class LOBA_AC_ApagarDados {
  public static final String CLIENT = 'Hotel Sol';
  public static final String CALL_SUN = 'Ligar ao Hotel Sol';
  public static final String CALL_SEA = 'Ligar ao Hotel Mar';
  public static final String CATALOGUE = 'Enviar catálogo';
  public static final String VISIT = 'Visita Hotel Sol';
  public static final String INTERNAL = 'Reunião interna';

  public static void setup() {
    User rep = LOBA_AC_TestData.createUser(
      'Standard User',
      'LOBA_Assistente_Comercial'
    );
    LOBA_AC_TestData.grantActivities(rep.Id);
    System.runAs(rep) {
      Account client = LOBA_AC_TestData.newAccount(CLIENT);
      insert client;
      Date tomorrow = today().addDays(1);
      insert new List<SObject>{
        task(CALL_SUN, today().addDays(2), client.Id, tomorrowWeek()),
        task(CALL_SEA, today().addDays(2), null, null),
        task(CATALOGUE, null, null, null),
        meeting(VISIT, tomorrow, 10, client.Id),
        meeting(INTERNAL, tomorrow, 15, null)
      };
    }
  }

  /** The rep of the setup: the owner of its tasks. */
  public static User rep() {
    Id ownerId = [SELECT OwnerId FROM Task WHERE Subject = :CATALOGUE LIMIT 1]
    .OwnerId;
    return [SELECT Id FROM User WHERE Id = :ownerId];
  }

  public static Date today() {
    return LOBA_AC_DataHora.localDay(Datetime.now());
  }

  public static String tomorrowWeek() {
    return LOBA_AC_PlanoSemana.isoWeek(today().addDays(1));
  }

  public static Task task(String subject, Date due, Id whatId, String plan) {
    return (Task) LOBA_AC_TestData.fillRequired(
      new Task(
        Subject = subject,
        ActivityDate = due,
        WhatId = whatId,
        LOBA_Plano_Semana__c = plan
      )
    );
  }

  public static Event meeting(
    String subject,
    Date day,
    Integer hour,
    Id whatId
  ) {
    return LOBA_AC_TestData.newMeeting(
      whatId,
      subject,
      LOBA_AC_DataHora.inZone(day, Time.newInstance(hour, 0, 0, 0))
    );
  }

  /**
   * A new account with a deal whose name does not hold the account's name, then an open task and a meeting on that
   * deal (no contact), for the rep in System.runAs. Salesforce fills the task's and the meeting's AccountId from the deal.
   * @param accountName The account
   * @param dealName The deal
   * @param taskSubject The task's subject
   * @param meetingSubject The meeting's subject
   */
  public static void onDeal(
    String accountName,
    String dealName,
    String taskSubject,
    String meetingSubject
  ) {
    Account account = LOBA_AC_TestData.newAccount(accountName);
    insert account;
    Opportunity deal = LOBA_AC_TestData.newOpportunity(
      account.Id,
      dealName,
      LOBA_AC_Config.STAGE_QUALIFY,
      1000,
      today().addDays(40)
    );
    insert deal;
    insert new List<SObject>{
      task(taskSubject, today().addDays(3), deal.Id, null),
      meeting(meetingSubject, today().addDays(1), 12, deal.Id)
    };
  }

  public static Id taskId(String subject) {
    return [SELECT Id FROM Task WHERE Subject = :subject LIMIT 1].Id;
  }

  public static LOBA_AC_ApagarAtividade.Request request(
    String tipo,
    String dia,
    String hora,
    String palavras
  ) {
    LOBA_AC_ApagarAtividade.Request request = new LOBA_AC_ApagarAtividade.Request();
    request.tipo = tipo;
    request.dia = dia;
    request.hora = hora;
    request.palavras = palavras;
    return request;
  }

  public static LOBA_AC_ApagarAtividade.Response ask(
    String tipo,
    String dia,
    String hora,
    String palavras
  ) {
    return LOBA_AC_ApagarAtividade.apagar(
      new List<LOBA_AC_ApagarAtividade.Request>{
        request(tipo, dia, hora, palavras)
      }
    )[0];
  }

  public static LOBA_AC_ApagarAtividade.Response pick(
    String itens,
    Integer numero
  ) {
    LOBA_AC_ApagarAtividade.Request request = new LOBA_AC_ApagarAtividade.Request();
    request.itens = itens;
    request.numero = numero;
    return LOBA_AC_ApagarAtividade.apagar(
      new List<LOBA_AC_ApagarAtividade.Request>{ request }
    )[0];
  }

  public static LOBA_AC_ApagarAtividade.Response confirm(String token) {
    LOBA_AC_ApagarAtividade.Request request = new LOBA_AC_ApagarAtividade.Request();
    request.confirmar = true;
    request.pedido = token;
    return LOBA_AC_ApagarAtividade.apagar(
      new List<LOBA_AC_ApagarAtividade.Request>{ request }
    )[0];
  }

  /** A token as the action would make it, but with the stamp and kind the test chooses. */
  public static String forgedToken(Id recordId, Datetime stamp, String kind) {
    return LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.APAGAR,
      recordId,
      stamp,
      new Map<String, Object>{ 't' => kind }
    );
  }

  /** The JSON of a numbered list with one item, as the week status returns it. */
  public static String listOf(
    Id recordId,
    String kind,
    String subject,
    Integer count
  ) {
    LOBA_AC_EstadoSemanaRegras.Item item = new LOBA_AC_EstadoSemanaRegras.Item();
    item.numero = count;
    item.tipo = kind;
    item.estado = LOBA_AC_EstadoSemanaRegras.POR_FAZER;
    item.recordId = recordId;
    item.assunto = subject;
    return JSON.serialize(new List<LOBA_AC_EstadoSemanaRegras.Item>{ item });
  }

  public static void assertNoNulls(LOBA_AC_ApagarAtividade.Response response) {
    Assert.isNotNull(response.sucesso);
    Assert.isNotNull(response.erro);
    Assert.isNotNull(response.resumo);
    Assert.isNotNull(response.pedido);
    Assert.isNotNull(response.lista);
  }
}
