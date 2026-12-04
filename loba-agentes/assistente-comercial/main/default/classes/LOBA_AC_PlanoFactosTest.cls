/**
 * Tests for LOBA_AC_PlanoFactos: what the week planner reads besides the source rows (holidays, busy periods, the
 * decision-maker and channel of the people behind a candidate, what is already planned). Run as a rep with records;
 * holidays are dictated through LOBA_AC_Feriados.fixedHolidays. Week: Monday 4 March 2030, asked for on the Friday before.
 */
@IsTest
private class LOBA_AC_PlanoFactosTest {
  private static final Date MONDAY = Date.newInstance(2030, 3, 4);
  private static final Date TODAY = MONDAY.addDays(-3);
  private static final Datetime NOW = LOBA_AC_DataHora.inZone(
    TODAY,
    Time.newInstance(9, 0, 0, 0)
  );

  // ─── Holidays and busy periods ───────────────────────────────────────

  @IsTest
  static void shouldReadTheHolidaysOfTheWeek_ThroughTheCompanyCalendar() {
    LOBA_AC_Feriados.fixedHolidays = new Map<Date, String>{
      MONDAY.addDays(1) => 'Feriado de teste',
      MONDAY.addDays(5) => 'Sábado: nunca um dia de trabalho',
      MONDAY.addDays(-7) => 'Semana anterior'
    };

    LOBA_AC_PlanoFactos.Entrada input = load(
      rep(),
      new List<LOBA_AC_PlanoSemana.Item>()
    );

    Assert.areEqual(
      new Set<Date>{ MONDAY.addDays(1) },
      input.feriados.keySet(),
      'Only the weekday inside the window'
    );
    Assert.areEqual(
      'Feriado de teste',
      input.feriados.get(MONDAY.addDays(1)),
      'Holiday name'
    );
  }

  @IsTest
  static void shouldCountOnlyTimedBusyEvents_AsBusy() {
    User rep = rep();
    System.runAs(rep) {
      Account client = account();
      insert new List<Event>{
        meeting(client.Id, 'Ocupado', MONDAY, 10, 'Busy'),
        meeting(client.Id, 'Fora', MONDAY, 14, 'OutOfOffice'),
        meeting(client.Id, 'Livre', MONDAY, 15, 'Free'),
        allDay(client.Id, 'Dia inteiro', MONDAY.addDays(1)),
        meeting(client.Id, 'Semana seguinte', MONDAY.addDays(8), 10, 'Busy')
      };
    }

    LOBA_AC_PlanoFactos.Entrada input = load(
      rep,
      new List<LOBA_AC_PlanoSemana.Item>()
    );

    Assert.areEqual(2, input.ocupados.size(), 'Busy and out of office only');
    Datetime ten = at(MONDAY, 10);
    Assert.areEqual(ten, input.ocupados[0].inicio, 'Start of the first');
    Assert.areEqual(ten.addHours(1), input.ocupados[0].fim, 'End of the first');
    Assert.areEqual(
      at(MONDAY, 14),
      input.ocupados[1].inicio,
      'Out of office second'
    );
  }

  @IsTest
  static void shouldIgnoreAnEventThatEndedBeforeTheFirstDayToPlan() {
    User rep = rep();
    System.runAs(rep) {
      Account client = account();
      insert new List<Event>{
        meeting(client.Id, 'Antes', MONDAY, 9, 'Busy'),
        meeting(client.Id, 'Depois', MONDAY.addDays(2), 9, 'Busy')
      };
    }
    // Wednesday: today is the first day that can still be planned.
    LOBA_AC_PlanoFactos.Entrada input;
    System.runAs(rep) {
      input = LOBA_AC_PlanoFactos.carregar(
        LOBA_AC_PlanoJanela.de(
          MONDAY.addDays(2),
          false,
          MONDAY.addDays(2),
          at(MONDAY.addDays(2), 8)
        ),
        new LOBA_AC_PlanoFontes.Resultado()
      );
    }

    Assert.areEqual(
      1,
      input.ocupados.size(),
      'Monday is past; Wednesday counts'
    );
    Assert.areEqual(
      at(MONDAY.addDays(2), 9),
      input.ocupados[0].inicio,
      'Start'
    );
  }

  // ─── Decision-maker (R8) ─────────────────────────────────────────────

  @IsTest
  static void shouldFillTheDecisionMakerOfADeal_PrimaryFirst() {
    User rep = rep();
    LOBA_AC_PlanoSemana.Item item;
    Contact primary;
    System.runAs(rep) {
      Account client = account();
      Contact other = contact(client.Id, 'Bruno Costa', 'Email');
      primary = contact(client.Id, 'Ana Lopes', 'Presencial');
      Opportunity deal = deal(client.Id);
      role(deal.Id, other.Id, false);
      role(deal.Id, primary.Id, true);
      item = candidate(deal.Id, null, client.Id, LOBA_AC_FontePlano.AUTO);
    }

    LOBA_AC_PlanoFactos.Entrada input = load(
      rep,
      new List<LOBA_AC_PlanoSemana.Item>{ item }
    );

    Assert.areEqual(primary.Id, input.candidatos[0].whoId, 'The primary one');
    Assert.areEqual('Ana Lopes', input.candidatos[0].contacto, 'Name');
    Assert.areEqual(
      LOBA_AC_FontePlano.VISITA,
      input.candidatos[0].acao,
      'Auto: the visit channel'
    );
  }

  @IsTest
  static void shouldKeepAPersonTheSourceAlreadyGave_AndNeverTouchOtherRoles() {
    User rep = rep();
    LOBA_AC_PlanoSemana.Item item;
    Contact given;
    System.runAs(rep) {
      Account client = account();
      given = contact(client.Id, 'Carla Dias', 'WhatsApp');
      Contact maker = contact(client.Id, 'Ana Lopes', 'Presencial');
      Opportunity deal = deal(client.Id);
      role(deal.Id, maker.Id, true);
      item = candidate(deal.Id, given.Id, client.Id, LOBA_AC_FontePlano.TAREFA);
    }

    LOBA_AC_PlanoFactos.Entrada input = load(
      rep,
      new List<LOBA_AC_PlanoSemana.Item>{ item }
    );

    Assert.areEqual(given.Id, input.candidatos[0].whoId, 'Kept');
    Assert.areEqual('Carla Dias', input.candidatos[0].contacto, 'Name read');
    Assert.areEqual(
      LOBA_AC_FontePlano.TAREFA,
      input.candidatos[0].acao,
      'A task stays a task: only Auto is resolved'
    );
  }

  // ─── Channel and Auto (R8) ───────────────────────────────────────────

  @IsTest
  static void shouldResolveAuto_ByTheContactsChannelApiValue() {
    User rep = rep();
    List<LOBA_AC_PlanoSemana.Item> items = new List<LOBA_AC_PlanoSemana.Item>();
    System.runAs(rep) {
      Account client = account();
      for (
        String channel : new List<String>{
          'Presencial',
          'WhatsApp',
          'Email',
          'Telefone',
          null
        }
      ) {
        Contact person = contact(client.Id, 'Pessoa ' + channel, channel);
        LOBA_AC_PlanoSemana.Item item = candidate(
          client.Id,
          person.Id,
          client.Id,
          LOBA_AC_FontePlano.AUTO
        );
        item.cliente = String.valueOf(channel);
        items.add(item);
      }
    }

    LOBA_AC_PlanoFactos.Entrada input = load(rep, items);

    Assert.areEqual(
      new List<String>{
        LOBA_AC_FontePlano.VISITA,
        LOBA_AC_FontePlano.MENSAGEM,
        LOBA_AC_FontePlano.CHAMADA,
        LOBA_AC_FontePlano.CHAMADA,
        LOBA_AC_FontePlano.CHAMADA
      },
      actions(input.candidatos),
      'Visit, message, then a call for any other channel and for none'
    );
  }

  @IsTest
  static void shouldTakeTheChannelValuesFromTheSettings() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_CHANNEL_VISIT, 'telefone');
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_CHANNEL_MESSAGE, 'EMAIL');
    User rep = rep();
    List<LOBA_AC_PlanoSemana.Item> items = new List<LOBA_AC_PlanoSemana.Item>();
    System.runAs(rep) {
      Account client = account();
      for (
        String channel : new List<String>{ 'Telefone', 'Email', 'WhatsApp' }
      ) {
        items.add(
          candidate(
            client.Id,
            contact(client.Id, 'Pessoa ' + channel, channel).Id,
            client.Id,
            LOBA_AC_FontePlano.AUTO
          )
        );
      }
    }

    LOBA_AC_PlanoFactos.Entrada input = load(rep, items);

    Assert.areEqual(
      new List<String>{
        LOBA_AC_FontePlano.VISITA,
        LOBA_AC_FontePlano.MENSAGEM,
        LOBA_AC_FontePlano.CHAMADA
      },
      actions(input.candidatos),
      'Compared without case, whatever the words'
    );
  }

  @IsTest
  static void shouldMakeACall_WhenThereIsNoContact_OrTheContactIsALead() {
    User rep = rep();
    LOBA_AC_PlanoSemana.Item noPerson;
    LOBA_AC_PlanoSemana.Item aLead;
    System.runAs(rep) {
      Account client = account();
      noPerson = candidate(client.Id, null, client.Id, LOBA_AC_FontePlano.AUTO);
      aLead = candidate(
        null,
        fakeId(Lead.SObjectType),
        null,
        LOBA_AC_FontePlano.AUTO
      );
    }

    LOBA_AC_PlanoFactos.Entrada input = load(
      rep,
      new List<LOBA_AC_PlanoSemana.Item>{ noPerson, aLead }
    );

    Assert.areEqual(
      new List<String>{
        LOBA_AC_FontePlano.CHAMADA,
        LOBA_AC_FontePlano.CHAMADA
      },
      actions(input.candidatos),
      'No contact, no channel: a call'
    );
  }

  @IsTest
  static void shouldMakeACall_WhenTheChannelFieldCannotBeRead() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.PLAN_CHANNEL_FIELD,
      'Campo_Que_Nao_Existe__c'
    );
    User rep = rep();
    LOBA_AC_PlanoSemana.Item item;
    System.runAs(rep) {
      Account client = account();
      item = candidate(
        client.Id,
        contact(client.Id, 'Ana Lopes', 'Presencial').Id,
        client.Id,
        LOBA_AC_FontePlano.AUTO
      );
    }

    LOBA_AC_PlanoFactos.Entrada input = load(
      rep,
      new List<LOBA_AC_PlanoSemana.Item>{ item }
    );

    Assert.areEqual(
      LOBA_AC_FontePlano.CHAMADA,
      input.candidatos[0].acao,
      'No error, no channel: a call'
    );
    Assert.areEqual(
      'Ana Lopes',
      input.candidatos[0].contacto,
      'Name still read'
    );
  }

  @IsTest
  static void shouldResolveTheChannel_OfAnyReadableContactField() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_CHANNEL_FIELD, 'Title');
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.PLAN_CHANNEL_VISIT,
      'Diretor de TI'
    );
    User rep = rep();
    LOBA_AC_PlanoSemana.Item item;
    System.runAs(rep) {
      Account client = account();
      item = candidate(
        client.Id,
        contact(client.Id, 'Ana Lopes', null).Id,
        client.Id,
        LOBA_AC_FontePlano.AUTO
      );
    }

    LOBA_AC_PlanoFactos.Entrada input = load(
      rep,
      new List<LOBA_AC_PlanoSemana.Item>{ item }
    );

    Assert.areEqual(
      LOBA_AC_FontePlano.VISITA,
      input.candidatos[0].acao,
      'The field comes from the setting, not from the package'
    );
  }

  // ─── Already planned (R11) ───────────────────────────────────────────

  @IsTest
  static void shouldFindWhatAlreadyHasATaskOrAMeetingInTheWeek() {
    User rep = rep();
    Account byTask;
    Account byEvent;
    Account byClosedTask;
    Account nextWeek;
    Contact byPerson;
    System.runAs(rep) {
      byTask = account();
      byEvent = account();
      byClosedTask = account();
      nextWeek = account();
      byPerson = contact(byTask.Id, 'Ana Lopes', null);
      insert new List<Task>{
        task(byTask.Id, null, MONDAY.addDays(1), false),
        task(byClosedTask.Id, null, MONDAY.addDays(1), true),
        task(nextWeek.Id, null, MONDAY.addDays(8), false),
        task(null, byPerson.Id, MONDAY.addDays(4), false)
      };
      insert meeting(byEvent.Id, 'Reunião', MONDAY.addDays(2), 10, 'Busy');
    }

    LOBA_AC_PlanoFactos.Entrada input = load(
      rep,
      new List<LOBA_AC_PlanoSemana.Item>()
    );

    Assert.isTrue(input.jaMarcados.contains(byTask.Id), 'Open task');
    Assert.isTrue(input.jaMarcados.contains(byEvent.Id), 'Meeting');
    Assert.isTrue(input.jaMarcados.contains(byPerson.Id), 'Task of a person');
    Assert.isFalse(input.jaMarcados.contains(byClosedTask.Id), 'Done: no');
    Assert.isFalse(input.jaMarcados.contains(nextWeek.Id), 'Next week: no');
  }

  @IsTest
  static void shouldNotFlagTheAccountOfAContactsTask_NorWhatIsOutsideMondayToTheLastDay() {
    User rep = rep();
    Account ofContact;
    Account weekend;
    Account before;
    Account afterByEvent;
    Contact person;
    System.runAs(rep) {
      ofContact = account();
      weekend = account();
      before = account();
      afterByEvent = account();
      person = contact(ofContact.Id, 'Rui Matos', null);
      insert new List<Task>{
        task(null, person.Id, MONDAY.addDays(1), false),
        task(weekend.Id, null, MONDAY.addDays(5), false),
        task(before.Id, null, MONDAY.addDays(-1), false)
      };
      // The first instant after the plan's last day (Friday): Saturday 00:00 local.
      insert meeting(afterByEvent.Id, 'Sábado', MONDAY.addDays(5), 0, 'Busy');
    }

    LOBA_AC_PlanoFactos.Entrada input = load(
      rep,
      new List<LOBA_AC_PlanoSemana.Item>()
    );

    Assert.isTrue(
      input.jaMarcados.contains(person.Id),
      'The contact is flagged'
    );
    Assert.isFalse(
      input.jaMarcados.contains(ofContact.Id),
      'A task on a contact does not flag the contact’s account'
    );
    Assert.isFalse(
      input.jaMarcados.contains(weekend.Id),
      'Due after the last day'
    );
    Assert.isFalse(input.jaMarcados.contains(before.Id), 'Due before Monday');
    Assert.isFalse(
      input.jaMarcados.contains(afterByEvent.Id),
      'A meeting starting after the last day'
    );
  }

  @IsTest
  static void shouldIgnoreTheRecordsThatAreSourceRows() {
    User rep = rep();
    Event sourceEvent;
    Task sourceTask;
    Account ofSource;
    Account other;
    System.runAs(rep) {
      ofSource = account();
      other = account();
      sourceEvent = meeting(ofSource.Id, 'Fonte', MONDAY, 10, 'Busy');
      sourceTask = task(ofSource.Id, null, MONDAY, false);
      insert sourceEvent;
      insert sourceTask;
      insert task(other.Id, null, MONDAY, false);
    }
    LOBA_AC_PlanoFontes.Resultado sources = new LOBA_AC_PlanoFontes.Resultado();
    sources.registosFonte = new Set<Id>{ sourceEvent.Id, sourceTask.Id };

    LOBA_AC_PlanoFactos.Entrada input;
    System.runAs(rep) {
      input = LOBA_AC_PlanoFactos.carregar(window(), sources);
    }

    Assert.isFalse(
      input.jaMarcados.contains(ofSource.Id),
      'What a source row reads is not «already planned»'
    );
    Assert.isTrue(input.jaMarcados.contains(other.Id), 'A task of its own');
    Assert.areEqual(
      1,
      input.ocupados.size(),
      'A source event still blocks the hour'
    );
  }

  @IsTest
  static void shouldReadNothingAboutPlannedItems_WhenSkippingIsOff() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_SKIP_PLANNED, 'não');
    User rep = rep();
    System.runAs(rep) {
      Account client = account();
      insert task(client.Id, null, MONDAY, false);
      insert meeting(client.Id, 'Reunião', MONDAY, 10, 'Busy');
    }

    LOBA_AC_PlanoFactos.Entrada input = load(
      rep,
      new List<LOBA_AC_PlanoSemana.Item>()
    );

    Assert.isTrue(input.jaMarcados.isEmpty(), 'Nothing tracked');
    Assert.areEqual(1, input.ocupados.size(), 'The hour is still busy');
  }

  @IsTest
  static void shouldNotSeeAnotherUsersCalendar() {
    User rep = rep();
    User colleague = LOBA_AC_TestData.createUser(
      'Standard User',
      'LOBA_Assistente_Comercial'
    );
    LOBA_AC_TestData.grantActivities(colleague.Id);
    System.runAs(colleague) {
      Account client = account();
      insert meeting(client.Id, 'Do colega', MONDAY, 10, 'Busy');
      insert task(client.Id, null, MONDAY, false);
    }

    LOBA_AC_PlanoFactos.Entrada input = load(
      rep,
      new List<LOBA_AC_PlanoSemana.Item>()
    );

    Assert.isTrue(input.ocupados.isEmpty(), 'His events are not busy time');
    Assert.isTrue(input.jaMarcados.isEmpty(), 'His tasks are not planned');
  }

  // ─── Queries ─────────────────────────────────────────────────────────

  @IsTest
  static void shouldRunAtMostSixQueries_WhateverTheNumberOfCandidates() {
    User rep = rep();
    List<LOBA_AC_PlanoSemana.Item> items = new List<LOBA_AC_PlanoSemana.Item>();
    System.runAs(rep) {
      Account client = account();
      for (Integer i = 0; i < 6; i++) {
        Contact maker = contact(client.Id, 'Pessoa ' + i, 'Presencial');
        Opportunity deal = deal(client.Id);
        role(deal.Id, maker.Id, true);
        items.add(candidate(deal.Id, null, client.Id, LOBA_AC_FontePlano.AUTO));
        items.add(
          candidate(
            client.Id,
            contact(client.Id, 'Outra ' + i, 'WhatsApp').Id,
            client.Id,
            LOBA_AC_FontePlano.AUTO
          )
        );
      }
    }

    Integer before = Limits.getQueries();
    LOBA_AC_PlanoFactos.Entrada input = load(rep, items);
    Integer used = Limits.getQueries() - before;

    Assert.isTrue(used <= 6, 'Queries used: ' + used);
    Assert.areEqual(12, input.candidatos.size(), 'Everything came through');
    Assert.areEqual(
      LOBA_AC_FontePlano.VISITA,
      input.candidatos[0].acao,
      'The deals got their decision-maker and channel'
    );
  }

  @IsTest
  static void shouldPassTheSourceListsOnAsTheyAre() {
    User rep = rep();
    LOBA_AC_PlanoFontes.Resultado sources = new LOBA_AC_PlanoFontes.Resultado();
    sources.candidatos.add(
      candidate(null, null, null, LOBA_AC_FontePlano.TAREFA)
    );
    LOBA_AC_PlanoSemana.Item reminder = candidate(
      null,
      null,
      null,
      LOBA_AC_FontePlano.LEMBRETE
    );
    sources.lembretes.add(reminder);
    LOBA_AC_PlanoJanela window = window();

    LOBA_AC_PlanoFactos.Entrada input;
    System.runAs(rep) {
      input = LOBA_AC_PlanoFactos.carregar(window, sources);
    }

    Assert.areEqual(window, input.janela, 'The window');
    Assert.areEqual(1, input.candidatos.size(), 'Candidates');
    Assert.areEqual(1, input.lembretes.size(), 'Reminders');
    Assert.areEqual(
      LOBA_AC_FontePlano.LEMBRETE,
      input.lembretes[0].acao,
      'A reminder stays one'
    );
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static User rep() {
    User rep = LOBA_AC_TestData.createUser(
      'Standard User',
      'LOBA_Assistente_Comercial'
    );
    LOBA_AC_TestData.grantActivities(rep.Id);
    return rep;
  }

  private static LOBA_AC_PlanoJanela window() {
    return LOBA_AC_PlanoJanela.de(MONDAY, false, TODAY, NOW);
  }

  /** carregar, as the rep, for the test week and these candidates. */
  private static LOBA_AC_PlanoFactos.Entrada load(
    User rep,
    List<LOBA_AC_PlanoSemana.Item> candidates
  ) {
    LOBA_AC_PlanoFontes.Resultado sources = new LOBA_AC_PlanoFontes.Resultado();
    sources.candidatos = candidates;
    LOBA_AC_PlanoFactos.Entrada input;
    System.runAs(rep) {
      input = LOBA_AC_PlanoFactos.carregar(window(), sources);
    }
    return input;
  }

  private static Datetime at(Date day, Integer hour) {
    return LOBA_AC_DataHora.inZone(day, Time.newInstance(hour, 0, 0, 0));
  }

  private static Account account() {
    Account client = LOBA_AC_TestData.newAccount(
      'Cliente ' + Crypto.getRandomInteger()
    );
    insert client;
    return client;
  }

  private static Contact contact(Id accountId, String name, String channel) {
    Contact person = LOBA_AC_TestData.newContact(accountId, name, channel);
    insert person;
    return person;
  }

  private static Opportunity deal(Id accountId) {
    Opportunity record = LOBA_AC_TestData.newOpportunity(
      accountId,
      'Negócio ' + Crypto.getRandomInteger(),
      LOBA_AC_Config.STAGE_PROPOSAL,
      1000,
      MONDAY.addDays(30)
    );
    insert record;
    return record;
  }

  private static void role(Id dealId, Id contactId, Boolean primary) {
    insert LOBA_AC_TestData.fillRequired(
      new OpportunityContactRole(
        OpportunityId = dealId,
        ContactId = contactId,
        Role = LOBA_AC_Config.get(LOBA_AC_Config.DECISION_MAKER_ROLE),
        IsPrimary = primary
      )
    );
  }

  private static Event meeting(
    Id whatId,
    String subject,
    Date day,
    Integer hour,
    String showAs
  ) {
    Event record = LOBA_AC_TestData.newMeeting(whatId, subject, at(day, hour));
    record.ShowAs = showAs;
    return record;
  }

  private static Event allDay(Id whatId, String subject, Date day) {
    Event record = new Event(
      WhatId = whatId,
      Subject = subject,
      IsAllDayEvent = true,
      ActivityDate = day,
      DurationInMinutes = 1440
    );
    return (Event) LOBA_AC_TestData.fillRequired(record);
  }

  private static Task task(Id whatId, Id whoId, Date due, Boolean done) {
    return (Task) LOBA_AC_TestData.fillRequired(
      new Task(
        WhatId = whatId,
        WhoId = whoId,
        Subject = 'Tarefa de teste',
        ActivityDate = due,
        Status = done ? 'Completed' : 'Not Started'
      )
    );
  }

  /** A candidate with an action; the linked records are the given ones. */
  private static LOBA_AC_PlanoSemana.Item candidate(
    Id whatId,
    Id whoId,
    Id accountId,
    String action
  ) {
    LOBA_AC_PlanoSemana.Item item = new LOBA_AC_PlanoSemana.Item();
    item.acao = action;
    item.whatId = whatId;
    item.whoId = whoId;
    item.contaId = accountId;
    item.assunto = 'Assunto';
    return item;
  }

  private static List<String> actions(List<LOBA_AC_PlanoSemana.Item> items) {
    List<String> result = new List<String>();
    for (LOBA_AC_PlanoSemana.Item item : items) {
      result.add(item.acao);
    }
    return result;
  }

  private static Id fakeId(Schema.SObjectType type) {
    return Id.valueOf(type.getDescribe().getKeyPrefix() + '000000000001');
  }
}
