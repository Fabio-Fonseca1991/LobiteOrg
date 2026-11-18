/**
 * Tests for the week status queries (LOBA_AC_EstadoSemanaSelector): only the rep's own client meetings and tasks,
 * without the tasks Salesforce creates for emails.
 */
@IsTest
private class LOBA_AC_EstadoSemanaSelectorTest {
  @IsTest
  static void shouldLeaveOutOthersAndNonClientEvents() {
    Account client = LOBA_AC_TestData.newEstablishment(
      'Hotel Semana',
      'Empreendimento turistico',
      'Hotel'
    );
    insert client;
    User other = LOBA_AC_TestData.createUser(
      'Standard User',
      'LOBA_Assistente_Comercial'
    );
    Datetime starts = Datetime.now().addHours(-3);
    Event othersMeeting = meeting('Do outro', starts, client.Id);
    othersMeeting.OwnerId = other.Id;
    Event noClient = meeting('Almoço', starts, null);
    Event allDay = (Event) LOBA_AC_TestData.fillRequired(
      new Event(
        Subject = 'Dia inteiro',
        IsAllDayEvent = true,
        ActivityDate = Date.today(),
        WhatId = client.Id
      )
    );
    insert new List<Event>{
      meeting('Visita', starts, client.Id),
      othersMeeting,
      noClient,
      allDay
    };

    List<Event> found = LOBA_AC_EstadoSemanaSelector.selectClientEvents(
      UserInfo.getUserId(),
      starts.addDays(-1),
      starts.addDays(1)
    );

    Assert.areEqual(
      1,
      found.size(),
      'Only the rep\'s client meeting: ' + found
    );
    Assert.areEqual('Visita', found[0].Subject, 'The client meeting');
  }

  @IsTest
  static void shouldLeaveOutTheTasksOfEmails() {
    Account client = LOBA_AC_TestData.newEstablishment(
      'Hotel Semana',
      'Empreendimento turistico',
      'Hotel'
    );
    insert client;
    insert (Task) LOBA_AC_TestData.fillRequired(
      new Task(
        Subject = 'Ligar',
        ActivityDate = Date.today(),
        WhatId = client.Id
      )
    );
    EmailMessage email = (EmailMessage) LOBA_AC_TestData.fillRequired(
      new EmailMessage(
        Subject = 'Pedido',
        TextBody = 'Olá',
        Incoming = true,
        Status = '0',
        FromAddress = 'cliente@exemplo.invalid',
        ToAddress = 'comercial@exemplo.invalid',
        MessageDate = Datetime.now(),
        RelatedToId = client.Id
      )
    );
    insert email;

    List<Task> found = LOBA_AC_EstadoSemanaSelector.selectTasks(
      UserInfo.getUserId(),
      Date.today().addDays(-7),
      Date.today().addDays(7)
    );

    Assert.areEqual(1, found.size(), 'Only the rep\'s own task: ' + found);
    Assert.areEqual('Ligar', found[0].Subject, 'The call task');
  }

  private static Event meeting(String subject, Datetime starts, Id whatId) {
    return (Event) LOBA_AC_TestData.fillRequired(
      new Event(
        Subject = subject,
        StartDateTime = starts,
        EndDateTime = starts.addHours(1),
        WhatId = whatId
      )
    );
  }
}
