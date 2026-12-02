/**
 * Shared set-up of the week planner's source tests: a fixed window (a Wednesday), a rep user, a source row, a made-up Id
 * of a given object. Test code only.
 */
@IsTest
public class LOBA_AC_PlanoTestApoio {
  /** A Wednesday: the plan's week runs from Monday 30/11 to Friday 04/12 (Sunday 06/12). */
  public static final Date TODAY = Date.newInstance(2026, 12, 2);
  /** Monday of the plan's week. */
  public static final Date MONDAY = Date.newInstance(2026, 11, 30);
  public static final Date FRIDAY = Date.newInstance(2026, 12, 4);
  public static final Date SUNDAY = Date.newInstance(2026, 12, 6);

  /** This week, seen on Wednesday morning (GMT). */
  public static LOBA_AC_PlanoJanela janela() {
    return LOBA_AC_PlanoJanela.de(
      null,
      false,
      TODAY,
      Datetime.newInstanceGmt(2026, 12, 2, 9, 0, 0)
    );
  }

  /** Next week, seen on the same Wednesday. */
  public static LOBA_AC_PlanoJanela proximaSemana() {
    return LOBA_AC_PlanoJanela.de(
      null,
      true,
      TODAY,
      Datetime.newInstanceGmt(2026, 12, 2, 9, 0, 0)
    );
  }

  /** An active row with an action and no date. */
  public static LOBA_AC_FontePlano fonte(
    String id,
    String objeto,
    String filtro,
    String acao
  ) {
    LOBA_AC_FontePlano source = new LOBA_AC_FontePlano();
    source.id = id;
    source.nome = 'Fonte ' + id;
    source.ativa = true;
    source.objeto = objeto;
    source.filtro = filtro;
    source.acao = acao;
    return source;
  }

  /** The test rep made in the test set-up (a Standard User with the package's permission set and activities). */
  public static User rep() {
    return [
      SELECT Id
      FROM User
      WHERE Email LIKE 'loba%@example.com'
      ORDER BY CreatedDate DESC
      LIMIT 1
    ];
  }

  /** Makes the rep; call it from a @TestSetup method. */
  public static void criarRep() {
    User rep = LOBA_AC_TestData.createUser(
      'Standard User',
      'LOBA_Assistente_Comercial'
    );
    LOBA_AC_TestData.grantActivities(rep.Id);
  }

  /** A well-formed Id (15 characters) with the key prefix of an object. */
  public static String fakeId(Schema.SObjectType type) {
    return type.getDescribe().getKeyPrefix() + '000000000001';
  }

  /** Another rep: his records must never reach the running rep's plan. */
  public static User outro() {
    return LOBA_AC_TestData.createUser(
      'Standard User',
      'LOBA_Assistente_Comercial'
    );
  }

  /** An account of an owner (inserted). */
  public static Account conta(String name, String city, Id owner) {
    Account account = new Account(
      Name = name,
      BillingCity = city,
      OwnerId = owner
    );
    insert account;
    return account;
  }

  /** An account with coordinates (inserted). */
  public static Account contaComCoordenadas(
    String name,
    String city,
    Id owner,
    Decimal latitude,
    Decimal longitude
  ) {
    Account account = new Account(
      Name = name,
      BillingCity = city,
      BillingLatitude = latitude,
      BillingLongitude = longitude,
      OwnerId = owner
    );
    insert account;
    return account;
  }

  /** An open opportunity of an owner (inserted). */
  public static Opportunity oportunidade(
    String name,
    Date close,
    Id accountId,
    Id owner
  ) {
    Opportunity deal = new Opportunity(
      Name = name,
      StageName = 'Prospecting',
      CloseDate = close,
      AccountId = accountId,
      OwnerId = owner
    );
    insert deal;
    return deal;
  }

  /** A task of an owner linked to a record (inserted); open unless status says otherwise. */
  public static Task tarefa(
    String subject,
    Id what,
    Id who,
    Id owner,
    String status
  ) {
    Task task = new Task(
      Subject = subject,
      WhatId = what,
      WhoId = who,
      OwnerId = owner,
      Status = status,
      ActivityDate = TODAY.addDays(1)
    );
    insert task;
    return task;
  }

  /** An event of an owner linked to a record (inserted). */
  public static Event evento(
    String subject,
    Datetime start,
    Id what,
    Id who,
    Id owner
  ) {
    Event meeting = new Event(
      Subject = subject,
      StartDateTime = start,
      DurationInMinutes = 60,
      WhatId = what,
      WhoId = who,
      OwnerId = owner
    );
    insert meeting;
    return meeting;
  }

  /** The items of a result for one linked record, in order. */
  public static List<LOBA_AC_PlanoSemana.Item> itensDe(
    List<LOBA_AC_PlanoSemana.Item> items,
    Id linked
  ) {
    List<LOBA_AC_PlanoSemana.Item> found = new List<LOBA_AC_PlanoSemana.Item>();
    for (LOBA_AC_PlanoSemana.Item item : items) {
      if (item.whatId == linked || item.whoId == linked) {
        found.add(item);
      }
    }
    return found;
  }
}
