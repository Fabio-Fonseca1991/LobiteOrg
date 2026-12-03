/**
 * Test data and helpers shared by the tests of «LOBA Apagar tarefa ou reunião»: a rep (Minimum Access profile with
 * LOBA_Agentes_Vendas, as Ricardo) who owns a client, three tasks and two meetings, and the calls to the
 * action. Each test class has its own @TestSetup that calls setup().
 */
@IsTest
public class LOBA_ApagarDados {
  public static final String CLIENT = 'Hotel Sol';
  public static final String CALL_SUN = 'Ligar ao Hotel Sol';
  public static final String CALL_SEA = 'Ligar ao Hotel Mar';
  public static final String CATALOGUE = 'Enviar catálogo';
  public static final String VISIT = 'Visita Hotel Sol';
  public static final String INTERNAL = 'Reunião interna';

  public static void setup() {
    User rep = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    Account client = LOBA_TestDataFactory.newEstablishment(
      CLIENT,
      'Empreendimento turistico',
      'Hotel'
    );
    client.OwnerId = rep.Id;
    insert client;
    System.runAs(rep) {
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
    return LOBA_DataHora.lisbonDay(Datetime.now());
  }

  public static String tomorrowWeek() {
    return LOBA_PlanoSemana.isoWeek(today().addDays(1));
  }

  public static Task task(String subject, Date due, Id whatId, String plan) {
    return new Task(
      Subject = subject,
      ActivityDate = due,
      WhatId = whatId,
      LOBA_Plano_Semana__c = plan
    );
  }

  public static Event meeting(
    String subject,
    Date day,
    Integer hour,
    Id whatId
  ) {
    Datetime starts = LOBA_DataHora.lisbon(
      day,
      Time.newInstance(hour, 0, 0, 0)
    );
    return new Event(
      Subject = subject,
      StartDateTime = starts,
      EndDateTime = starts.addMinutes(60),
      WhatId = whatId
    );
  }

  public static Id taskId(String subject) {
    return [SELECT Id FROM Task WHERE Subject = :subject LIMIT 1].Id;
  }

  public static LOBA_ApagarAtividade.Request request(
    String tipo,
    String dia,
    String hora,
    String palavras
  ) {
    LOBA_ApagarAtividade.Request request = new LOBA_ApagarAtividade.Request();
    request.tipo = tipo;
    request.dia = dia;
    request.hora = hora;
    request.palavras = palavras;
    return request;
  }

  public static LOBA_ApagarAtividade.Response ask(
    String tipo,
    String dia,
    String hora,
    String palavras
  ) {
    return LOBA_ApagarAtividade.apagar(
      new List<LOBA_ApagarAtividade.Request>{
        request(tipo, dia, hora, palavras)
      }
    )[0];
  }

  public static LOBA_ApagarAtividade.Response pick(
    String itens,
    Integer numero
  ) {
    LOBA_ApagarAtividade.Request request = new LOBA_ApagarAtividade.Request();
    request.itens = itens;
    request.numero = numero;
    return LOBA_ApagarAtividade.apagar(
      new List<LOBA_ApagarAtividade.Request>{ request }
    )[0];
  }

  public static LOBA_ApagarAtividade.Response confirm(String token) {
    LOBA_ApagarAtividade.Request request = new LOBA_ApagarAtividade.Request();
    request.confirmar = true;
    request.pedido = token;
    return LOBA_ApagarAtividade.apagar(
      new List<LOBA_ApagarAtividade.Request>{ request }
    )[0];
  }

  /** A token as the action would make it, but with the stamp and kind the test chooses. */
  public static String forgedToken(Id recordId, Datetime stamp, String kind) {
    return LOBA_ApagarPedido.build(
      recordId,
      kind,
      stamp,
      UserInfo.getUserId(),
      'apagar'
    );
  }

  /** The JSON of a numbered list with one item, as the week status returns it. */
  public static String listOf(
    Id recordId,
    String kind,
    String subject,
    Integer count
  ) {
    LOBA_EstadoSemanaRegras.Item item = new LOBA_EstadoSemanaRegras.Item();
    item.numero = count;
    item.tipo = kind;
    item.estado = LOBA_EstadoSemanaRegras.POR_FAZER;
    item.recordId = recordId;
    item.assunto = subject;
    return JSON.serialize(new List<LOBA_EstadoSemanaRegras.Item>{ item });
  }

  public static void assertNoNulls(LOBA_ApagarAtividade.Response response) {
    Assert.isNotNull(response.sucesso);
    Assert.isNotNull(response.erro);
    Assert.isNotNull(response.resumo);
    Assert.isNotNull(response.pedido);
    Assert.isNotNull(response.lista);
  }
}
