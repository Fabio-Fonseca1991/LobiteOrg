/**
 * Tests for the rows of the week plan as items (LOBA_AC_PlanoFontes.carregar): what each row reads from standard
 * objects (Opportunity by CloseDate, Lead by Status, Contact, Quote by ExpirationDate, Event as a reminder, Task), that a
 * rep only ever gets his own records, the day rules of a source date (R5), the link and what is read from the record
 * (R7), the reminders and the source records. «No next step», de-duplication and the safety of a row are in
 * LOBA_AC_PlanoFontesRegrasTest. Rows are given through LOBA_AC_FontePlano.recordsOverride.
 */
@IsTest
private class LOBA_AC_PlanoFontesTest {
  @TestSetup
  static void setup() {
    LOBA_AC_PlanoTestApoio.criarRep();
  }

  private static LOBA_AC_FontePlano source(
    String id,
    Integer order,
    String objeto,
    String filtro,
    String acao
  ) {
    LOBA_AC_FontePlano row = LOBA_AC_PlanoTestApoio.fonte(
      id,
      objeto,
      filtro,
      acao
    );
    row.ordem = order;
    return row;
  }

  private static LOBA_AC_FontePlano dated(
    String id,
    String acao,
    String filtro
  ) {
    LOBA_AC_FontePlano row = source(id, 1, 'Opportunity', filtro, acao);
    row.campoData = 'CloseDate';
    return row;
  }

  private static List<Date> days(List<LOBA_AC_PlanoSemana.Item> items) {
    List<Date> found = new List<Date>();
    for (LOBA_AC_PlanoSemana.Item item : items) {
      found.add(item.dia);
    }
    return found;
  }

  private static LOBA_AC_PlanoFontes.Resultado run(
    LOBA_AC_FontePlano row,
    LOBA_AC_PlanoJanela window
  ) {
    LOBA_AC_FontePlano.recordsOverride = new List<LOBA_AC_FontePlano>{ row };
    return LOBA_AC_PlanoFontes.carregar(window);
  }

  @IsTest
  static void shouldReadOnlyTheRepsOwnOpportunities_InTheWeekOfTheDate() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    User other = LOBA_AC_PlanoTestApoio.outro();
    Account account = LOBA_AC_PlanoTestApoio.conta(
      'Cliente A',
      'Porto',
      rep.Id
    );
    Opportunity today = LOBA_AC_PlanoTestApoio.oportunidade(
      'Hoje',
      LOBA_AC_PlanoTestApoio.TODAY,
      account.Id,
      rep.Id
    );
    Opportunity friday = LOBA_AC_PlanoTestApoio.oportunidade(
      'Sexta',
      LOBA_AC_PlanoTestApoio.FRIDAY,
      account.Id,
      rep.Id
    );
    LOBA_AC_PlanoTestApoio.oportunidade(
      'Passada',
      LOBA_AC_PlanoTestApoio.MONDAY,
      account.Id,
      rep.Id
    );
    LOBA_AC_PlanoTestApoio.oportunidade(
      'Depois',
      LOBA_AC_PlanoTestApoio.SUNDAY.addDays(1),
      account.Id,
      rep.Id
    );
    LOBA_AC_PlanoTestApoio.oportunidade(
      'De outro',
      LOBA_AC_PlanoTestApoio.TODAY.addDays(1),
      account.Id,
      other.Id
    );

    System.runAs(rep) {
      Integer before = Limits.getQueries();
      LOBA_AC_PlanoFontes.Resultado found = run(
        dated('Fx', 'Visita', 'IsClosed = não'),
        LOBA_AC_PlanoTestApoio.janela()
      );

      Assert.areEqual(1, Limits.getQueries() - before, 'One query for one row');
      Assert.areEqual(
        2,
        found.candidatos.size(),
        'Today and Friday: ' + found.avisos
      );
      Assert.areEqual(today.Id, found.candidatos[0].whatId, 'In date order');
      Assert.areEqual(friday.Id, found.candidatos[1].whatId);
      Assert.isTrue(found.lembretes.isEmpty(), 'No reminders');
      Assert.isTrue(found.avisos.isEmpty(), 'Nothing skipped');
      Assert.isTrue(
        found.registosFonte.isEmpty(),
        'Opportunities are not activities'
      );
      LOBA_AC_PlanoSemana.Item item = found.candidatos[0];
      Assert.areEqual('Fx', item.fonte, 'The row id');
      Assert.areEqual(1, item.ordem, 'The row order');
      Assert.areEqual(LOBA_AC_FontePlano.VISITA, item.acao, 'The action');
      Assert.areEqual(LOBA_AC_PlanoSemana.TYPE_VISIT, item.tipo, 'The type');
      Assert.areEqual(LOBA_AC_PlanoTestApoio.TODAY, item.dia, 'Its day');
      Assert.isTrue(item.fixo, 'Dated by its source');
      Assert.isNull(item.diaAlvo, 'No target day for a dated item');
      Assert.isNull(item.hora, 'The planner picks the hour');
      Assert.areEqual('Hoje', item.cliente, 'The linked record name');
      Assert.areEqual(account.Id, item.contaId, 'The account');
      Assert.areEqual('Cliente A', item.conta, 'Its name');
      Assert.isNull(item.whoId, 'No person');
      Assert.areEqual('Porto', item.local, 'The default place');
    }
  }

  @IsTest
  static void shouldMoveAWeekendDate_ToTheLastWorkingDay() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    LOBA_AC_PlanoTestApoio.oportunidade(
      'Sabado',
      Date.newInstance(2026, 12, 5),
      null,
      rep.Id
    );
    LOBA_AC_PlanoTestApoio.oportunidade(
      'Domingo',
      Date.newInstance(2026, 12, 6),
      null,
      rep.Id
    );
    LOBA_AC_PlanoTestApoio.oportunidade(
      'Quinta',
      Date.newInstance(2026, 12, 3),
      null,
      rep.Id
    );

    System.runAs(rep) {
      LOBA_AC_PlanoFontes.Resultado found = run(
        dated('Fx', 'Tarefa', ''),
        LOBA_AC_PlanoTestApoio.janela()
      );

      Assert.areEqual(
        new List<Date>{
          Date.newInstance(2026, 12, 3),
          LOBA_AC_PlanoTestApoio.FRIDAY,
          LOBA_AC_PlanoTestApoio.FRIDAY
        },
        days(found.candidatos),
        'Saturday and Sunday fall on the last working day (R5 c and e)'
      );
      for (LOBA_AC_PlanoSemana.Item item : found.candidatos) {
        Assert.isTrue(item.fixo, 'Fixed: ' + item.cliente);
      }
    }
  }

  @IsTest
  static void shouldMoveEarlyDatesToTheFirstWorkingDay_InNextWeek() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    for (
      Date close : new List<Date>{
        Date.newInstance(2026, 12, 1),
        Date.newInstance(2026, 12, 2),
        Date.newInstance(2026, 12, 4),
        Date.newInstance(2026, 12, 9),
        Date.newInstance(2026, 12, 12),
        Date.newInstance(2026, 12, 13),
        Date.newInstance(2026, 12, 14)
      }
    ) {
      LOBA_AC_PlanoTestApoio.oportunidade(
        'Fecha ' + close,
        close,
        null,
        rep.Id
      );
    }

    System.runAs(rep) {
      LOBA_AC_PlanoFontes.Resultado found = run(
        dated('Fx', 'Tarefa', ''),
        LOBA_AC_PlanoTestApoio.proximaSemana()
      );

      Assert.areEqual(
        new List<Date>{
          Date.newInstance(2026, 12, 7),
          Date.newInstance(2026, 12, 7),
          Date.newInstance(2026, 12, 9),
          Date.newInstance(2026, 12, 11),
          Date.newInstance(2026, 12, 11)
        },
        days(found.candidatos),
        'Before today and after Sunday: dropped (R5 a, d); from today to the Monday: the first working day (R5 b)'
      );
    }
  }

  @IsTest
  static void shouldFollowTheConfiguredWorkingDays() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    LOBA_AC_PlanoTestApoio.oportunidade(
      'Quinta',
      Date.newInstance(2026, 12, 3),
      null,
      rep.Id
    );
    LOBA_AC_PlanoTestApoio.oportunidade(
      'Sexta',
      Date.newInstance(2026, 12, 4),
      null,
      rep.Id
    );
    LOBA_AC_PlanoTestApoio.oportunidade(
      'Sabado',
      Date.newInstance(2026, 12, 5),
      null,
      rep.Id
    );

    System.runAs(rep) {
      LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_DAYS, '1;3;5');
      LOBA_AC_PlanoFontes.Resultado found = run(
        dated('Fx', 'Tarefa', ''),
        LOBA_AC_PlanoTestApoio.janela()
      );
      Assert.areEqual(
        new List<Date>{
          LOBA_AC_PlanoTestApoio.TODAY,
          LOBA_AC_PlanoTestApoio.FRIDAY,
          LOBA_AC_PlanoTestApoio.FRIDAY
        },
        days(found.candidatos),
        'Thursday is no working day: the Wednesday before; the Saturday: the last working day'
      );

      LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_DAYS, '1;2;3;4');
      found = run(dated('Fx', 'Tarefa', ''), LOBA_AC_PlanoTestApoio.janela());
      Assert.areEqual(
        new List<Date>{
          Date.newInstance(2026, 12, 3),
          Date.newInstance(2026, 12, 3),
          Date.newInstance(2026, 12, 3)
        },
        days(found.candidatos),
        'Friday on is after the last working day: Thursday'
      );
    }
  }

  @IsTest
  static void shouldTakeTheFirstWorkingDay_WhenTheDateIsOnADayBeforeIt() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    LOBA_AC_PlanoTestApoio.oportunidade(
      'Quinta',
      Date.newInstance(2026, 12, 3),
      null,
      rep.Id
    );
    LOBA_AC_PlanoTestApoio.oportunidade(
      'Terca',
      Date.newInstance(2026, 12, 8),
      null,
      rep.Id
    );

    System.runAs(rep) {
      LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_DAYS, '1;3;5');
      LOBA_AC_PlanoJanela thursday = LOBA_AC_PlanoJanela.de(
        null,
        false,
        Date.newInstance(2026, 12, 3),
        Datetime.newInstanceGmt(2026, 12, 3, 9, 0, 0)
      );
      Assert.areEqual(
        new List<Date>{ Date.newInstance(2026, 12, 4) },
        days(run(dated('Fx', 'Tarefa', ''), thursday).candidatos),
        'Thursday is no working day and the Wednesday is past: the next working day (Friday)'
      );

      LOBA_AC_PlanoFontes.Resultado next = run(
        dated('Fx', 'Tarefa', ''),
        LOBA_AC_PlanoTestApoio.proximaSemana()
      );
      Assert.areEqual(
        new List<Date>{
          Date.newInstance(2026, 12, 7),
          Date.newInstance(2026, 12, 7)
        },
        days(next.candidatos),
        'The Thursday before next week: the first working day; Tuesday next week: the Monday before it'
      );
    }
  }

  @IsTest
  static void shouldDropEveryDatedItem_WhenTheWeekIsOver() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    LOBA_AC_PlanoTestApoio.oportunidade(
      'Sabado',
      Date.newInstance(2026, 12, 5),
      null,
      rep.Id
    );

    System.runAs(rep) {
      LOBA_AC_PlanoJanela over = LOBA_AC_PlanoJanela.de(
        Date.newInstance(2026, 12, 2),
        false,
        Date.newInstance(2026, 12, 5),
        Datetime.newInstanceGmt(2026, 12, 5, 9, 0, 0)
      );
      Assert.isNotNull(over.erro, 'The week is over');
      Assert.isTrue(
        run(dated('Fx', 'Tarefa', ''), over).candidatos.isEmpty(),
        'No working day is left'
      );
    }
  }

  @IsTest
  static void shouldGiveReminders_TheirRealDayAndLocalTime() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    User other = LOBA_AC_PlanoTestApoio.outro();
    Account account = LOBA_AC_PlanoTestApoio.conta(
      'Cliente A',
      'Porto',
      rep.Id
    );
    Opportunity deal = LOBA_AC_PlanoTestApoio.oportunidade(
      'Negócio A',
      LOBA_AC_PlanoTestApoio.FRIDAY,
      account.Id,
      rep.Id
    );
    Contact person = new Contact(
      LastName = 'Maria',
      AccountId = account.Id,
      OwnerId = rep.Id
    );
    insert person;
    Event first = LOBA_AC_PlanoTestApoio.evento(
      'Reunião A',
      Datetime.newInstanceGmt(2026, 12, 3, 15, 0, 0),
      deal.Id,
      person.Id,
      rep.Id
    );
    Event second = LOBA_AC_PlanoTestApoio.evento(
      'Reunião A',
      Datetime.newInstanceGmt(2026, 12, 3, 16, 0, 0),
      deal.Id,
      null,
      rep.Id
    );
    Event saturday = LOBA_AC_PlanoTestApoio.evento(
      'Reunião A',
      Datetime.newInstanceGmt(2026, 12, 5, 11, 0, 0),
      null,
      null,
      rep.Id
    );
    LOBA_AC_PlanoTestApoio.evento(
      'Outro assunto',
      Datetime.newInstanceGmt(2026, 12, 3, 10, 0, 0),
      deal.Id,
      null,
      rep.Id
    );
    LOBA_AC_PlanoTestApoio.evento(
      'Reunião A',
      Datetime.newInstanceGmt(2026, 12, 3, 10, 0, 0),
      null,
      null,
      other.Id
    );
    LOBA_AC_PlanoTestApoio.evento(
      'Reunião A',
      Datetime.newInstanceGmt(2026, 12, 1, 9, 0, 0),
      null,
      null,
      rep.Id
    );
    LOBA_AC_PlanoTestApoio.evento(
      'Reunião A',
      Datetime.newInstanceGmt(2026, 12, 7, 10, 0, 0),
      null,
      null,
      rep.Id
    );

    System.runAs(rep) {
      LOBA_AC_Config.overrides.put(LOBA_AC_Config.TIME_ZONE, 'Europe/Lisbon');
      LOBA_AC_FontePlano row = source(
        'Lembra',
        3,
        'Event',
        'Subject = Reunião A',
        LOBA_AC_FontePlano.LEMBRETE
      );
      row.campoData = 'StartDateTime';
      row.assunto = '{Subject} · {What.Name}';
      LOBA_AC_PlanoFontes.Resultado found = run(
        row,
        LOBA_AC_PlanoTestApoio.janela()
      );

      Assert.isTrue(
        found.candidatos.isEmpty(),
        'A reminder is not a candidate'
      );
      Assert.areEqual(
        3,
        found.lembretes.size(),
        'Two on the same record are both kept: ' + found.avisos
      );
      Assert.isTrue(
        found.registosFonte.isEmpty(),
        'A reminder row’s events are already in the calendar: not source records'
      );
      LOBA_AC_PlanoSemana.Item item = found.lembretes[0];
      Assert.areEqual(LOBA_AC_PlanoSemana.TYPE_REMINDER, item.tipo);
      Assert.areEqual(LOBA_AC_FontePlano.LEMBRETE, item.acao);
      Assert.areEqual(Date.newInstance(2026, 12, 3), item.dia);
      Assert.areEqual('15:00', item.hora, 'Local time');
      Assert.isTrue(item.fixo, 'Dated by its source');
      Assert.areEqual(deal.Id, item.whatId, 'An event links to its own WhatId');
      Assert.areEqual(person.Id, item.whoId, 'and its WhoId');
      Assert.areEqual('Negócio A', item.cliente, 'The linked record');
      Assert.areEqual('Maria', item.contacto, 'The person');
      Assert.areEqual('Reunião A · Negócio A', item.assunto, 'The template');
      Assert.areEqual('16:00', found.lembretes[1].hora);
      Assert.areEqual(
        Date.newInstance(2026, 12, 5),
        found.lembretes[2].dia,
        'A weekend day stays'
      );
      Assert.areEqual('11:00', found.lembretes[2].hora);
      Assert.isNull(found.lembretes[2].whatId, 'Nothing linked');
      Assert.areEqual(
        'Reunião A ·',
        found.lembretes[2].assunto,
        'A blank placeholder is nothing, the text is trimmed'
      );
    }
  }

  @IsTest
  static void shouldReadAnAllDayEventOnItsOwnDay_WithNoHour_InAZoneWestOfGreenwich() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    // Stored at 00:00 GMT of its day, which is the evening before in Sao Paulo.
    Event allDay = new Event(
      Subject = 'Feira',
      IsAllDayEvent = true,
      ActivityDate = Date.newInstance(2026, 12, 4),
      StartDateTime = Datetime.newInstanceGmt(2026, 12, 4, 0, 0, 0),
      EndDateTime = Datetime.newInstanceGmt(2026, 12, 4, 23, 59, 0),
      OwnerId = rep.Id
    );
    insert allDay;

    System.runAs(rep) {
      LOBA_AC_Config.overrides.put(
        LOBA_AC_Config.TIME_ZONE,
        'America/Sao_Paulo'
      );
      LOBA_AC_FontePlano row = source(
        'Dia todo',
        3,
        'Event',
        'Subject = Feira',
        LOBA_AC_FontePlano.LEMBRETE
      );
      row.campoData = 'StartDateTime';
      LOBA_AC_PlanoFontes.Resultado found = run(
        row,
        LOBA_AC_PlanoTestApoio.janela()
      );

      Assert.areEqual(1, found.lembretes.size(), 'Read: ' + found.avisos);
      Assert.areEqual(
        Date.newInstance(2026, 12, 4),
        found.lembretes[0].dia,
        'Its own day, not the evening before'
      );
      Assert.isNull(found.lembretes[0].hora, 'An all-day event has no hour');
    }
  }

  @IsTest
  static void shouldKeepOnlyTheRecordsOfActionRows_AsSourceRecords() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    Event remindedOnly = LOBA_AC_PlanoTestApoio.evento(
      'Lembrar',
      Datetime.newInstanceGmt(2026, 12, 3, 9, 0, 0),
      null,
      null,
      rep.Id
    );
    Event actedOn = LOBA_AC_PlanoTestApoio.evento(
      'Agir',
      Datetime.newInstanceGmt(2026, 12, 3, 11, 0, 0),
      null,
      null,
      rep.Id
    );
    Event both = LOBA_AC_PlanoTestApoio.evento(
      'Ambos',
      Datetime.newInstanceGmt(2026, 12, 3, 13, 0, 0),
      null,
      null,
      rep.Id
    );
    Task openTask = LOBA_AC_PlanoTestApoio.tarefa(
      'Fazer',
      null,
      null,
      rep.Id,
      'Not Started'
    );

    System.runAs(rep) {
      LOBA_AC_FontePlano reminders = source(
        'Lembretes',
        1,
        'Event',
        'Subject em Lembrar|Ambos',
        LOBA_AC_FontePlano.LEMBRETE
      );
      reminders.campoData = 'StartDateTime';
      LOBA_AC_FontePlano acts = source(
        'Agir',
        2,
        'Event',
        'Subject em Agir|Ambos',
        LOBA_AC_FontePlano.VISITA
      );
      LOBA_AC_FontePlano calls = source(
        'Tarefas',
        3,
        'Task',
        'Subject = Fazer',
        LOBA_AC_FontePlano.CHAMADA
      );
      LOBA_AC_FontePlano.recordsOverride = new List<LOBA_AC_FontePlano>{
        reminders,
        acts,
        calls
      };
      LOBA_AC_PlanoFontes.Resultado found = LOBA_AC_PlanoFontes.carregar(
        LOBA_AC_PlanoTestApoio.janela()
      );

      Assert.isTrue(found.avisos.isEmpty(), found.avisos.toString());
      Assert.areEqual(
        new Set<Id>{ actedOn.Id, both.Id, openTask.Id },
        found.registosFonte,
        'Only what an action row reads; the one read by both kinds stays'
      );
      Assert.isFalse(
        found.registosFonte.contains(remindedOnly.Id),
        'Read only by a reminder row'
      );
    }
  }

  @IsTest
  static void shouldTakeTheLocalDayOfAReminder_NotTheUtcOne() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    Event late = LOBA_AC_PlanoTestApoio.evento(
      'Reunião A',
      Datetime.newInstanceGmt(2026, 12, 3, 22, 0, 0),
      null,
      null,
      rep.Id
    );

    System.runAs(rep) {
      LOBA_AC_Config.overrides.put(LOBA_AC_Config.TIME_ZONE, 'Asia/Tokyo');
      LOBA_AC_FontePlano row = source(
        'Lembra',
        1,
        'Event',
        'Subject = Reunião A',
        LOBA_AC_FontePlano.LEMBRETE
      );
      row.campoData = 'StartDateTime';
      LOBA_AC_PlanoFontes.Resultado found = run(
        row,
        LOBA_AC_PlanoTestApoio.janela()
      );

      Assert.areEqual(1, found.lembretes.size(), found.avisos.toString());
      Assert.areEqual(
        Date.newInstance(2026, 12, 4),
        found.lembretes[0].dia,
        'Friday in Tokyo'
      );
      Assert.areEqual('07:00', found.lembretes[0].hora);
      Assert.isFalse(found.registosFonte.contains(late.Id));
    }
  }

  @IsTest
  static void shouldShiftAReminderByItsOffset() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    LOBA_AC_PlanoTestApoio.evento(
      'Reunião A',
      Datetime.newInstanceGmt(2026, 12, 4, 15, 0, 0),
      null,
      null,
      rep.Id
    );

    System.runAs(rep) {
      LOBA_AC_Config.overrides.put(LOBA_AC_Config.TIME_ZONE, 'Europe/Lisbon');
      LOBA_AC_FontePlano row = source(
        'Lembra',
        1,
        'Event',
        '',
        LOBA_AC_FontePlano.LEMBRETE
      );
      row.campoData = 'StartDateTime';
      row.desvioDias = -1;
      LOBA_AC_PlanoFontes.Resultado found = run(
        row,
        LOBA_AC_PlanoTestApoio.janela()
      );

      Assert.areEqual(1, found.lembretes.size(), found.avisos.toString());
      Assert.areEqual(
        Date.newInstance(2026, 12, 3),
        found.lembretes[0].dia,
        'The day before the event'
      );
    }
  }

  @IsTest
  static void shouldLinkALeadByWhoIdOnly_AndKeepTheTargetDay() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    User other = LOBA_AC_PlanoTestApoio.outro();
    Lead first = new Lead(
      LastName = 'Ana',
      Company = 'Empresa A',
      Status = 'Open - Not Contacted',
      OwnerId = rep.Id,
      Latitude = 41.15,
      Longitude = -8.61
    );
    Lead second = new Lead(
      LastName = 'Bruno',
      Company = 'Empresa B',
      Status = 'Open - Not Contacted',
      OwnerId = rep.Id
    );
    insert new List<Lead>{
      first,
      second,
      new Lead(
        LastName = 'Carla',
        Company = 'Empresa C',
        Status = 'Working - Contacted',
        OwnerId = rep.Id
      ),
      new Lead(
        LastName = 'Duarte',
        Company = 'Empresa D',
        Status = 'Open - Not Contacted',
        OwnerId = other.Id
      )
    };

    System.runAs(rep) {
      LOBA_AC_FontePlano row = source(
        'Leads',
        2,
        'Lead',
        'Status = open - not contacted',
        LOBA_AC_FontePlano.CHAMADA
      );
      row.diaAlvo = 2;
      row.assunto = 'Ligar a {Name} ({Company})';
      row.motivo = 'Sem contacto';
      row.prioridadeAlta = true;
      LOBA_AC_PlanoFontes.Resultado found = run(
        row,
        LOBA_AC_PlanoTestApoio.janela()
      );

      Assert.areEqual(
        2,
        found.candidatos.size(),
        'Only the rep’s open leads: ' + found.avisos
      );
      LOBA_AC_PlanoSemana.Item item = found.candidatos[0];
      Assert.areEqual(first.Id, item.whoId, 'A lead goes to whoId');
      Assert.isNull(item.whatId, 'and never to whatId');
      Assert.areEqual(second.Id, found.candidatos[1].whoId, 'In Id order');
      Assert.areEqual('Ana', item.cliente);
      Assert.areEqual('Ana', item.contacto);
      Assert.isNull(item.contaId, 'A lead has no account');
      Assert.isNull(item.dia, 'Undated');
      Assert.areEqual(2, item.diaAlvo, 'The target day of the row');
      Assert.isFalse(item.fixo);
      Assert.areEqual(
        LOBA_AC_PlanoSemana.TYPE_CALL,
        item.tipo,
        'Chamada is a call'
      );
      Assert.areEqual('Ligar a Ana (Empresa A)', item.assunto);
      Assert.areEqual('Sem contacto', item.motivo);
      Assert.isTrue(item.alta, 'High priority');
      Assert.areEqual(41.15, item.lat, 'Coordinates of the lead');
      Assert.areEqual(-8.61, item.lon);
      Assert.isNull(found.candidatos[1].lat, 'Without coordinates');
    }
  }

  @IsTest
  static void shouldLinkAContactByWhoIdOnly_WithTheAccountAndItsCoordinates() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    Account account = LOBA_AC_PlanoTestApoio.contaComCoordenadas(
      'Cliente A',
      'Porto',
      rep.Id,
      41.15,
      -8.61
    );
    Contact person = new Contact(
      LastName = 'Maria',
      AccountId = account.Id,
      OwnerId = rep.Id
    );
    insert person;

    System.runAs(rep) {
      LOBA_AC_PlanoFontes.Resultado found = run(
        source('Pessoas', 1, 'Contact', '', LOBA_AC_FontePlano.MENSAGEM),
        LOBA_AC_PlanoTestApoio.janela()
      );

      Assert.areEqual(1, found.candidatos.size(), found.avisos.toString());
      LOBA_AC_PlanoSemana.Item item = found.candidatos[0];
      Assert.areEqual(person.Id, item.whoId);
      Assert.isNull(item.whatId, 'Never together with a whatId');
      Assert.areEqual(account.Id, item.contaId);
      Assert.areEqual('Cliente A', item.conta);
      Assert.areEqual('Maria', item.cliente);
      Assert.areEqual(41.15, item.lat);
      Assert.areEqual(-8.61, item.lon);
      Assert.areEqual('Porto', item.local);
      Assert.areEqual(LOBA_AC_PlanoSemana.TYPE_MESSAGE, item.tipo);
      Assert.areEqual(
        'Fonte Pessoas',
        item.assunto,
        'The row label when there is no template'
      );
      Assert.isNull(item.motivo, 'No reason');
    }
  }

  @IsTest
  static void shouldLinkAQuoteToItsOpportunity_ByTheLinkOfTheRow() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    Opportunity deal = LOBA_AC_PlanoTestApoio.oportunidade(
      'Negócio A',
      LOBA_AC_PlanoTestApoio.FRIDAY,
      null,
      rep.Id
    );
    Quote today = new Quote(
      Name = 'Proposta 1',
      OpportunityId = deal.Id,
      ExpirationDate = Date.newInstance(2026, 12, 3),
      OwnerId = rep.Id
    );
    Quote friday = new Quote(
      Name = 'Proposta 2',
      OpportunityId = deal.Id,
      ExpirationDate = Date.newInstance(2026, 12, 4),
      OwnerId = rep.Id
    );
    Quote past = new Quote(
      Name = 'Proposta 3',
      OpportunityId = deal.Id,
      ExpirationDate = Date.newInstance(2026, 12, 2),
      OwnerId = rep.Id
    );
    insert new List<Quote>{ today, friday, past };

    System.runAs(rep) {
      LOBA_AC_FontePlano row = source(
        'Propostas',
        1,
        'Quote',
        'Status = draft',
        LOBA_AC_FontePlano.TAREFA
      );
      row.campoData = 'ExpirationDate';
      row.desvioDias = -1;
      row.ligacao = 'OpportunityId';
      row.assunto = 'Rever {Name}';
      row.motivo = 'Caduca a {ExpirationDate}';
      LOBA_AC_PlanoFontes.Resultado found = run(
        row,
        LOBA_AC_PlanoTestApoio.janela()
      );

      Assert.areEqual(
        1,
        found.candidatos.size(),
        'Both quotes are for one deal: ' + found.avisos
      );
      LOBA_AC_PlanoSemana.Item item = found.candidatos[0];
      Assert.areEqual(deal.Id, item.whatId, 'Linked to the opportunity');
      Assert.areEqual('Negócio A', item.cliente, 'By its name');
      Assert.areEqual(
        LOBA_AC_PlanoTestApoio.TODAY,
        item.dia,
        'The day before the expiry, the first quote'
      );
      Assert.areEqual('Rever Proposta 1', item.assunto);
      Assert.areEqual(
        'Caduca a 03/12 · Caduca a 04/12',
        item.motivo,
        'The second quote of the deal adds its reason (R10)'
      );
    }
  }

  @IsTest
  static void shouldReadTasksOfTheRep_AndKeepTheirIdsAsSourceRecords() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    User other = LOBA_AC_PlanoTestApoio.outro();
    Opportunity deal = LOBA_AC_PlanoTestApoio.oportunidade(
      'Negócio A',
      LOBA_AC_PlanoTestApoio.FRIDAY,
      null,
      rep.Id
    );
    Contact person = new Contact(LastName = 'Maria', OwnerId = rep.Id);
    insert person;
    Task onDeal = LOBA_AC_PlanoTestApoio.tarefa(
      'Seguimento',
      deal.Id,
      null,
      rep.Id,
      'Not Started'
    );
    Task onPerson = LOBA_AC_PlanoTestApoio.tarefa(
      'Seguimento',
      null,
      person.Id,
      rep.Id,
      'Not Started'
    );
    LOBA_AC_PlanoTestApoio.tarefa(
      'Seguimento',
      deal.Id,
      null,
      rep.Id,
      'Completed'
    );
    LOBA_AC_PlanoTestApoio.tarefa(
      'Seguimento',
      deal.Id,
      null,
      other.Id,
      'Not Started'
    );

    System.runAs(rep) {
      LOBA_AC_PlanoFontes.Resultado found = run(
        source(
          'Tarefas',
          1,
          'Task',
          'Subject = Seguimento; IsClosed = não',
          LOBA_AC_FontePlano.CHAMADA
        ),
        LOBA_AC_PlanoTestApoio.janela()
      );

      Assert.areEqual(2, found.candidatos.size(), found.avisos.toString());
      Assert.areEqual(
        new Set<Id>{ onDeal.Id, onPerson.Id },
        found.registosFonte,
        'The open tasks of the rep are the source records'
      );
      Assert.areEqual(deal.Id, found.candidatos[0].whatId, 'Its own WhatId');
      Assert.areEqual(person.Id, found.candidatos[1].whoId, 'Its own WhoId');
      Assert.isNull(found.candidatos[1].whatId);
    }
  }

  @IsTest
  static void shouldFallBackToTheRowLabel_AndTheLastOrder_WhenTheRowHasNoneOfThem() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    LOBA_AC_PlanoTestApoio.oportunidade(
      'Negócio A',
      LOBA_AC_PlanoTestApoio.FRIDAY,
      null,
      rep.Id
    );

    System.runAs(rep) {
      LOBA_AC_FontePlano row = source(
        'Sem',
        null,
        'Opportunity',
        '',
        LOBA_AC_FontePlano.AUTO
      );
      row.nome = null;
      LOBA_AC_PlanoFontes.Resultado found = run(
        row,
        LOBA_AC_PlanoTestApoio.janela()
      );

      LOBA_AC_PlanoSemana.Item item = found.candidatos[0];
      Assert.areEqual(999999, item.ordem, 'A row with no order counts as last');
      Assert.areEqual(
        'Sem',
        item.assunto,
        'The id when there is no label either'
      );
      Assert.areEqual(
        LOBA_AC_FontePlano.AUTO,
        item.acao,
        'Auto is for the planner to resolve'
      );
      Assert.isNull(item.tipo, 'No type yet');
      Assert.isFalse(item.alta, 'Normal priority');
      Assert.isNull(item.local, 'No account: no place');
    }
  }
}
