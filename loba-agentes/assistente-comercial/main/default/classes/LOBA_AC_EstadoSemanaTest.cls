/**
 * Tests for the agent action "LOBA Estado da semana": the counts of the week, the items to talk about first, and the
 * detail cards. A fixed week (Wednesday 21/10/2026 at noon, through LOBA_AC_EstadoSemana.nowOverride) so the result
 * doesn't depend on the day the tests run.
 */
@IsTest
private class LOBA_AC_EstadoSemanaTest {
  private static final Datetime WEDNESDAY_NOON = Datetime.newInstanceGmt(
    2026,
    10,
    21,
    11,
    0,
    0
  );
  private static final Date TUESDAY = Date.newInstance(2026, 10, 20);
  private static final String MEETING = 'Visita de teste';
  private static final String MISSED_TASK = 'Ligar de teste';

  @TestSetup
  static void setup() {
    Account client = LOBA_AC_TestData.newEstablishment(
      'Hotel Semana',
      'Empreendimento turistico',
      'Hotel'
    );
    insert client;
    Contact person = LOBA_AC_TestData.newContact(
      client.Id,
      'Rita Semana',
      'Email'
    );
    person.Email = 'rita.semana@exemplo.invalid';
    insert person;
    insert new List<Task>{
      (Task) LOBA_AC_TestData.fillRequired(
        new Task(
          Subject = 'Feita de teste',
          ActivityDate = TUESDAY,
          Status = 'Completed',
          WhatId = client.Id
        )
      ),
      (Task) LOBA_AC_TestData.fillRequired(
        new Task(
          Subject = MISSED_TASK,
          ActivityDate = TUESDAY,
          WhatId = client.Id
        )
      ),
      (Task) LOBA_AC_TestData.fillRequired(
        new Task(
          Subject = 'Sexta de teste',
          ActivityDate = TUESDAY.addDays(3),
          WhatId = client.Id
        )
      )
    };
    Datetime tuesdayMorning = Datetime.newInstanceGmt(2026, 10, 20, 10, 0, 0);
    insert (Event) LOBA_AC_TestData.fillRequired(
      new Event(
        Subject = MEETING,
        StartDateTime = tuesdayMorning,
        EndDateTime = tuesdayMorning.addHours(1),
        WhatId = client.Id
      )
    );
    EmailMessage answered = LOBA_AC_TestData.newReceivedEmail(
      null,
      'Respondido',
      'Obrigado.',
      0
    );
    answered.Status = '2';
    answered.MessageDate = tuesdayMorning;
    EmailMessage waiting = LOBA_AC_TestData.newReceivedEmail(
      null,
      'Por responder',
      'Podem ligar?',
      0
    );
    waiting.MessageDate = tuesdayMorning.addHours(2);
    EmailMessage older = LOBA_AC_TestData.newReceivedEmail(
      null,
      'Antigo',
      'Ainda sem resposta.',
      0
    );
    older.MessageDate = tuesdayMorning.addDays(-6);
    LOBA_AC_TestData.insertEmails(
      new List<EmailMessage>{ answered, waiting, older },
      new List<Id>{ person.Id, person.Id, person.Id },
      UserInfo.getUserId()
    );
  }

  @IsTest
  static void shouldCountTheWeek() {
    String resumo = ask(null).resumo;

    Assert.isTrue(
      resumo.startsWith('SEMANA 43 · 19/10 a 25/10 (até agora)'),
      resumo
    );
    Assert.isTrue(
      resumo.contains('\nTAREFAS feitas 1 · falhadas 1 · por fazer 1\n'),
      resumo
    );
    Assert.isTrue(
      resumo.contains(
        '\nREUNIÕES realizadas 0 · não realizadas 0 · reagendadas 0 · por confirmar 1 · por fazer 0\n'
      ),
      resumo
    );
    Assert.isTrue(
      resumo.contains(
        '\nEMAILS respondidos 1 · por responder 1 (e mais 1 de semanas anteriores)'
      ),
      resumo
    );
  }

  @IsTest
  static void shouldListMeetingsToConfirmFirst() {
    LOBA_AC_EstadoSemana.Response response = ask(null);

    Assert.isTrue(
      response.resumo.contains('\n1. REUNIÃO POR CONFIRMAR ' + MEETING + ' · '),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains('\n2. TAREFA FALHADA ' + MISSED_TASK + ' · '),
      response.resumo
    );
    List<LOBA_AC_EstadoSemanaRegras.Item> items = (List<LOBA_AC_EstadoSemanaRegras.Item>) JSON.deserialize(
      response.estado,
      List<LOBA_AC_EstadoSemanaRegras.Item>.class
    );
    Assert.areEqual(
      [SELECT Id FROM Event WHERE Subject = :MEETING].Id,
      items[0].recordId,
      'Item 1 is the meeting to confirm'
    );
  }

  @IsTest
  static void shouldGiveCards_ForTheDetailOfTasks() {
    LOBA_AC_EstadoSemana.Response response = ask('tarefas');

    Assert.isTrue(response.sucesso, 'Detail: ' + response.erro);
    Assert.areEqual(3, response.registos.size(), 'The week\'s three tasks');
    Assert.areEqual(
      MISSED_TASK,
      response.registos[0].get('Subject'),
      'The missed one first'
    );
  }

  @IsTest
  static void shouldRefuseAnUnknownDetail() {
    LOBA_AC_EstadoSemana.Response response = ask('contas');

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.areEqual(
      'Diz tarefas, reuniões ou emails.',
      response.erro,
      'Message'
    );
  }

  /** The rep's real profile hides Event.Location, which only the permission set gives. */
  @IsTest
  static void shouldAnswerARepWithThePermissionSet() {
    User rep = LOBA_AC_TestData.createUser(
      'Standard User',
      'LOBA_Assistente_Comercial'
    );
    LOBA_AC_EstadoSemana.Response response;

    System.runAs(rep) {
      response = ask(null);
    }

    Assert.isTrue(response.sucesso, 'Read as the rep: ' + response.erro);
    Assert.isTrue(
      response.resumo.contains('REUNIÕES realizadas 0'),
      response.resumo
    );
  }

  private static LOBA_AC_EstadoSemana.Response ask(String detail) {
    // Noon in Lisbon, whatever the zone of whoever runs the tests.
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.TIME_ZONE, 'Europe/Lisbon');
    LOBA_AC_EstadoSemana.nowOverride = WEDNESDAY_NOON;
    LOBA_AC_EstadoSemana.Request request = new LOBA_AC_EstadoSemana.Request();
    request.detalhe = detail;
    return LOBA_AC_EstadoSemana.obter(
      new List<LOBA_AC_EstadoSemana.Request>{ request }
    )[0];
  }
}
