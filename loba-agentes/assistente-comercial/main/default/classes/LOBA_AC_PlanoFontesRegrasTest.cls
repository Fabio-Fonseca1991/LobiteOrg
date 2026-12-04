/**
 * Tests for the rules that act on the items of the rows (LOBA_AC_PlanoFontes.carregar): «no next step» (R9, two queries
 * in all), de-duplication by linked record (R10), the number of queries, rows that are skipped and why, inactive rows,
 * more than twenty active rows, and the safety of a row: a hostile text is only ever a value, and an invalid row never
 * runs. Rows are given through LOBA_AC_FontePlano.recordsOverride; standard objects only.
 */
@IsTest
private class LOBA_AC_PlanoFontesRegrasTest {
  @TestSetup
  static void setup() {
    LOBA_AC_PlanoTestApoio.criarRep();
  }

  private static LOBA_AC_FontePlano source(
    String id,
    Integer order,
    String objeto,
    String filtro
  ) {
    LOBA_AC_FontePlano row = LOBA_AC_PlanoTestApoio.fonte(
      id,
      objeto,
      filtro,
      LOBA_AC_FontePlano.VISITA
    );
    row.ordem = order;
    return row;
  }

  private static LOBA_AC_PlanoFontes.Resultado run(
    List<LOBA_AC_FontePlano> rows
  ) {
    LOBA_AC_FontePlano.recordsOverride = rows;
    return LOBA_AC_PlanoFontes.carregar(LOBA_AC_PlanoTestApoio.janela());
  }

  @IsTest
  static void shouldDropTheRecordsThatHaveANextStep_WhenTheRowAsksForIt() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    Date friday = LOBA_AC_PlanoTestApoio.FRIDAY;
    Datetime now = Datetime.newInstanceGmt(2026, 12, 2, 9, 0, 0);
    Opportunity withTask = LOBA_AC_PlanoTestApoio.oportunidade(
      'Com tarefa',
      friday,
      null,
      rep.Id
    );
    Opportunity withMeeting = LOBA_AC_PlanoTestApoio.oportunidade(
      'Com reunião',
      friday,
      null,
      rep.Id
    );
    Opportunity withPastMeeting = LOBA_AC_PlanoTestApoio.oportunidade(
      'Reunião passada',
      friday,
      null,
      rep.Id
    );
    Opportunity withDoneTask = LOBA_AC_PlanoTestApoio.oportunidade(
      'Tarefa feita',
      friday,
      null,
      rep.Id
    );
    Opportunity withNothing = LOBA_AC_PlanoTestApoio.oportunidade(
      'Nada',
      friday,
      null,
      rep.Id
    );
    Opportunity ofContact = LOBA_AC_PlanoTestApoio.oportunidade(
      'Com pessoa',
      friday,
      null,
      rep.Id
    );
    Contact person = new Contact(LastName = 'Maria', OwnerId = rep.Id);
    insert person;
    LOBA_AC_PlanoTestApoio.tarefa(
      'Aberta',
      withTask.Id,
      null,
      rep.Id,
      'Not Started'
    );
    LOBA_AC_PlanoTestApoio.evento(
      'Futura',
      now.addDays(1),
      withMeeting.Id,
      null,
      rep.Id
    );
    LOBA_AC_PlanoTestApoio.evento(
      'Passada',
      now.addDays(-1),
      withPastMeeting.Id,
      null,
      rep.Id
    );
    LOBA_AC_PlanoTestApoio.tarefa(
      'Feita',
      withDoneTask.Id,
      null,
      rep.Id,
      'Completed'
    );
    LOBA_AC_PlanoTestApoio.tarefa(
      'Da pessoa',
      null,
      person.Id,
      rep.Id,
      'Not Started'
    );
    Lead busyLead = new Lead(LastName = 'Ana', Company = 'A', OwnerId = rep.Id);
    Lead freeLead = new Lead(
      LastName = 'Bruno',
      Company = 'B',
      OwnerId = rep.Id
    );
    insert new List<Lead>{ busyLead, freeLead };
    LOBA_AC_PlanoTestApoio.tarefa(
      'Do lead',
      null,
      busyLead.Id,
      rep.Id,
      'Not Started'
    );

    System.runAs(rep) {
      LOBA_AC_FontePlano deals = source(
        'Negocios',
        1,
        'Opportunity',
        'IsClosed = não'
      );
      deals.semProximoPasso = true;
      LOBA_AC_FontePlano leads = source('Leads', 2, 'Lead', '');
      leads.semProximoPasso = true;
      Integer before = Limits.getQueries();
      LOBA_AC_PlanoFontes.Resultado found = run(
        new List<LOBA_AC_FontePlano>{ deals, leads }
      );

      Assert.areEqual(
        4,
        Limits.getQueries() - before,
        'Two rows, plus two queries in all for «no next step»'
      );
      Set<Id> kept = new Set<Id>();
      for (LOBA_AC_PlanoSemana.Item item : found.candidatos) {
        kept.add(item.whatId != null ? item.whatId : item.whoId);
      }
      Assert.areEqual(
        new Set<Id>{
          withPastMeeting.Id,
          withDoneTask.Id,
          withNothing.Id,
          ofContact.Id,
          freeLead.Id
        },
        kept,
        'An open task or a meeting still to come takes the record out (by whatId or whoId); a past meeting or a done task does not'
      );
    }
  }

  @IsTest
  static void shouldKeepEverything_WhenNoRowAsksForNoNextStep() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    Opportunity busy = LOBA_AC_PlanoTestApoio.oportunidade(
      'Com tarefa',
      LOBA_AC_PlanoTestApoio.FRIDAY,
      null,
      rep.Id
    );
    LOBA_AC_PlanoTestApoio.tarefa(
      'Aberta',
      busy.Id,
      null,
      rep.Id,
      'Not Started'
    );

    System.runAs(rep) {
      Integer before = Limits.getQueries();
      LOBA_AC_PlanoFontes.Resultado found = run(
        new List<LOBA_AC_FontePlano>{ source('Negocios', 1, 'Opportunity', '') }
      );
      Assert.areEqual(1, Limits.getQueries() - before, 'No extra query');
      Assert.areEqual(1, found.candidatos.size(), 'The busy record stays');
    }
  }

  @IsTest
  static void shouldNotQueryTheNextSteps_WhenTheFlaggedRowGaveNothing() {
    User rep = LOBA_AC_PlanoTestApoio.rep();

    System.runAs(rep) {
      LOBA_AC_FontePlano row = source(
        'Negocios',
        1,
        'Opportunity',
        'IsClosed = não'
      );
      row.semProximoPasso = true;
      Integer before = Limits.getQueries();
      LOBA_AC_PlanoFontes.Resultado found = run(
        new List<LOBA_AC_FontePlano>{ row }
      );
      Assert.areEqual(
        1,
        Limits.getQueries() - before,
        'Only the row’s own query'
      );
      Assert.isTrue(found.candidatos.isEmpty());
    }
  }

  @IsTest
  static void shouldApplyNoNextStep_OnlyToTheRowThatAsksForIt() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    Opportunity busy = LOBA_AC_PlanoTestApoio.oportunidade(
      'Com tarefa',
      LOBA_AC_PlanoTestApoio.FRIDAY,
      null,
      rep.Id
    );
    LOBA_AC_PlanoTestApoio.tarefa(
      'Aberta',
      busy.Id,
      null,
      rep.Id,
      'Not Started'
    );

    System.runAs(rep) {
      LOBA_AC_FontePlano flagged = source('Com', 1, 'Opportunity', '');
      flagged.semProximoPasso = true;
      LOBA_AC_FontePlano plain = source('Sem', 2, 'Opportunity', '');
      LOBA_AC_PlanoFontes.Resultado found = run(
        new List<LOBA_AC_FontePlano>{ flagged, plain }
      );
      Assert.areEqual(
        1,
        found.candidatos.size(),
        'The other row still reads it'
      );
      Assert.areEqual('Sem', found.candidatos[0].fonte);
    }
  }

  @IsTest
  static void shouldKeepOneCandidatePerLinkedRecord_TheLowestOrderWinsAndTheNextReasonIsAdded() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    Opportunity both = LOBA_AC_PlanoTestApoio.oportunidade(
      'Em todas',
      LOBA_AC_PlanoTestApoio.FRIDAY,
      null,
      rep.Id
    );
    Opportunity onlySecond = LOBA_AC_PlanoTestApoio.oportunidade(
      'Só na segunda',
      Date.newInstance(2026, 12, 7),
      null,
      rep.Id
    );

    System.runAs(rep) {
      LOBA_AC_FontePlano third = source('C3', 3, 'Opportunity', '');
      third.motivo = 'Terceiro';
      LOBA_AC_FontePlano first = source(
        'A1',
        1,
        'Opportunity',
        'Name = Em todas'
      );
      first.motivo = 'Primeiro';
      LOBA_AC_FontePlano second = source('B2', 2, 'Opportunity', '');
      second.motivo = 'Segundo';
      LOBA_AC_PlanoFontes.Resultado found = run(
        new List<LOBA_AC_FontePlano>{ third, first, second }
      );

      Assert.areEqual(
        2,
        found.candidatos.size(),
        'One per deal: ' + found.avisos
      );
      List<LOBA_AC_PlanoSemana.Item> items = LOBA_AC_PlanoTestApoio.itensDe(
        found.candidatos,
        both.Id
      );
      Assert.areEqual(1, items.size());
      Assert.areEqual('A1', items[0].fonte, 'The lowest order wins');
      Assert.areEqual(1, items[0].ordem);
      Assert.areEqual(
        'Primeiro · Segundo',
        items[0].motivo,
        'The next-lowest reason, once; not the third'
      );
      Assert.areEqual(
        'B2',
        LOBA_AC_PlanoTestApoio.itensDe(found.candidatos, onlySecond.Id)[0]
          .fonte,
        'The deal only the second row reads'
      );
    }
  }

  @IsTest
  static void shouldAddNoReason_WhenItIsTheSameOrBlank_AndTakeItWhenTheWinnerHasNone() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    Opportunity same = LOBA_AC_PlanoTestApoio.oportunidade(
      'Igual',
      LOBA_AC_PlanoTestApoio.FRIDAY,
      null,
      rep.Id
    );

    System.runAs(rep) {
      LOBA_AC_FontePlano first = source('A1', 1, 'Opportunity', '');
      first.motivo = 'Mesmo motivo';
      LOBA_AC_FontePlano second = source('B2', 2, 'Opportunity', '');
      second.motivo = 'Mesmo motivo';
      LOBA_AC_PlanoFontes.Resultado found = run(
        new List<LOBA_AC_FontePlano>{ first, second }
      );
      Assert.areEqual(
        'Mesmo motivo',
        found.candidatos[0].motivo,
        'Not repeated'
      );

      second.motivo = null;
      found = run(new List<LOBA_AC_FontePlano>{ first, second });
      Assert.areEqual(
        'Mesmo motivo',
        found.candidatos[0].motivo,
        'A blank reason adds nothing'
      );

      first.motivo = null;
      second.motivo = 'Do segundo';
      found = run(new List<LOBA_AC_FontePlano>{ first, second });
      Assert.areEqual(1, found.candidatos.size());
      Assert.areEqual(
        'Do segundo',
        found.candidatos[0].motivo,
        'The winner takes it'
      );
      Assert.areEqual('A1', found.candidatos[0].fonte);
      Assert.areEqual(same.Id, found.candidatos[0].whatId);
    }
  }

  @IsTest
  static void shouldLetARowWithAnOrderWinOverOneWithout() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    LOBA_AC_PlanoTestApoio.oportunidade(
      'Um',
      LOBA_AC_PlanoTestApoio.FRIDAY,
      null,
      rep.Id
    );

    System.runAs(rep) {
      LOBA_AC_FontePlano without = source('A1', null, 'Opportunity', '');
      LOBA_AC_FontePlano with50 = source('Z9', 50, 'Opportunity', '');
      LOBA_AC_PlanoFontes.Resultado found = run(
        new List<LOBA_AC_FontePlano>{ without, with50 }
      );
      Assert.areEqual(1, found.candidatos.size());
      Assert.areEqual(
        'Z9',
        found.candidatos[0].fonte,
        'No order counts as last'
      );
    }
  }

  @IsTest
  static void shouldNeverMergeCandidates_WithNoLinkedRecord_OrReminders() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    Account noParent = LOBA_AC_PlanoTestApoio.conta('Sem mãe', 'Porto', rep.Id);
    LOBA_AC_PlanoTestApoio.oportunidade(
      'Um',
      LOBA_AC_PlanoTestApoio.FRIDAY,
      noParent.Id,
      rep.Id
    );
    LOBA_AC_PlanoTestApoio.oportunidade(
      'Dois',
      LOBA_AC_PlanoTestApoio.FRIDAY,
      noParent.Id,
      rep.Id
    );
    LOBA_AC_PlanoTestApoio.evento(
      'Lembrar',
      Datetime.newInstanceGmt(2026, 12, 3, 9, 0, 0),
      null,
      null,
      rep.Id
    );
    LOBA_AC_PlanoTestApoio.evento(
      'Lembrar',
      Datetime.newInstanceGmt(2026, 12, 3, 10, 0, 0),
      null,
      null,
      rep.Id
    );

    System.runAs(rep) {
      LOBA_AC_FontePlano unlinked = source('Sem', 1, 'Opportunity', '');
      unlinked.ligacao = 'Account.Parent';
      LOBA_AC_FontePlano reminders = source(
        'Lembra',
        2,
        'Event',
        'Subject = Lembrar'
      );
      reminders.acao = LOBA_AC_FontePlano.LEMBRETE;
      reminders.campoData = 'StartDateTime';
      LOBA_AC_PlanoFontes.Resultado found = run(
        new List<LOBA_AC_FontePlano>{ unlinked, reminders }
      );

      Assert.areEqual(
        2,
        found.candidatos.size(),
        'Two with no linked record stay two: ' + found.avisos
      );
      Assert.isNull(found.candidatos[0].whatId);
      Assert.areEqual(2, found.lembretes.size(), 'Reminders are never merged');
    }
  }

  @IsTest
  static void shouldSkipAnInvalidRow_ReportItWithItsId_AndRunTheOthers() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    LOBA_AC_PlanoTestApoio.oportunidade(
      'Um',
      LOBA_AC_PlanoTestApoio.FRIDAY,
      null,
      rep.Id
    );

    System.runAs(rep) {
      LOBA_AC_FontePlano broken = source(
        'Mau',
        1,
        'Opportunity',
        'Campo_Que_Nao_Existe__c = x'
      );
      LOBA_AC_FontePlano unknown = source('Objeto', 2, 'Nao_Existe__c', '');
      LOBA_AC_FontePlano good = source('Bom', 3, 'Opportunity', '');
      Integer before = Limits.getQueries();
      LOBA_AC_PlanoFontes.Resultado found = run(
        new List<LOBA_AC_FontePlano>{ broken, unknown, good }
      );

      Assert.areEqual(
        1,
        Limits.getQueries() - before,
        'Only the valid row queries'
      );
      Assert.areEqual(1, found.candidatos.size(), 'The good row still ran');
      Assert.areEqual('Bom', found.candidatos[0].fonte);
      Assert.areEqual(
        2,
        found.avisos.size(),
        'Each skipped row has its reason: ' + found.avisos
      );
      Assert.isTrue(found.avisos[0].startsWith('Fonte_Mau: '), found.avisos[0]);
      Assert.isTrue(
        found.avisos[0].contains('Campo_Que_Nao_Existe__c'),
        found.avisos[0]
      );
      Assert.isTrue(
        found.avisos[1].startsWith('Fonte_Objeto: '),
        found.avisos[1]
      );
      Assert.areEqual(
        LOBA_AC_FiltroPlano.problemas(broken)[0],
        found.avisos[0],
        'The same text the self-check prints'
      );
    }
  }

  @IsTest
  static void shouldNotRunAnInactiveRow() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    LOBA_AC_PlanoTestApoio.oportunidade(
      'Um',
      LOBA_AC_PlanoTestApoio.FRIDAY,
      null,
      rep.Id
    );

    System.runAs(rep) {
      LOBA_AC_FontePlano off = source('Off', 1, 'Opportunity', '');
      off.ativa = false;
      Integer before = Limits.getQueries();
      LOBA_AC_PlanoFontes.Resultado found = run(
        new List<LOBA_AC_FontePlano>{ off }
      );
      Assert.areEqual(0, Limits.getQueries() - before, 'Nothing is read');
      Assert.isTrue(found.candidatos.isEmpty());
      Assert.isTrue(found.avisos.isEmpty(), 'An inactive row is not a problem');
    }
  }

  @IsTest
  static void shouldReadTheFirstTwentyActiveRows_AndSayWhichWereIgnored() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    LOBA_AC_PlanoTestApoio.oportunidade(
      'Um',
      LOBA_AC_PlanoTestApoio.FRIDAY,
      null,
      rep.Id
    );

    System.runAs(rep) {
      List<LOBA_AC_FontePlano> rows = new List<LOBA_AC_FontePlano>();
      for (Integer i = 22; i >= 1; i--) {
        rows.add(
          source('R' + String.valueOf(i).leftPad(2, '0'), i, 'Opportunity', '')
        );
      }
      Integer before = Limits.getQueries();
      LOBA_AC_PlanoFontes.Resultado found = run(rows);

      Assert.areEqual(
        20,
        Limits.getQueries() - before,
        'One query for each of the twenty'
      );
      Assert.areEqual(1, found.candidatos.size());
      Assert.areEqual(
        'R01',
        found.candidatos[0].fonte,
        'The lowest order wins'
      );
      Assert.areEqual(
        2,
        found.avisos.size(),
        'The two extra rows are named: ' + found.avisos
      );
      Assert.isTrue(found.avisos[0].startsWith('Fonte_R21: '), found.avisos[0]);
      Assert.isTrue(found.avisos[0].contains('20'), 'It says the limit');
      Assert.isTrue(found.avisos[1].startsWith('Fonte_R22: '), found.avisos[1]);
    }
  }

  @IsTest
  static void shouldGiveBackNothing_WhenThereAreNoRows() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Integer before = Limits.getQueries();
      LOBA_AC_PlanoFontes.Resultado found = run(new List<LOBA_AC_FontePlano>());
      Assert.areEqual(0, Limits.getQueries() - before, 'Nothing read');
      Assert.isTrue(found.candidatos.isEmpty());
      Assert.isTrue(found.lembretes.isEmpty());
      Assert.isTrue(found.registosFonte.isEmpty());
      Assert.isTrue(found.avisos.isEmpty());
    }
  }

  @IsTest
  static void shouldReturnOnlyTheRepsRecords_WhateverTheFilterSays() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    User other = LOBA_AC_PlanoTestApoio.outro();
    Opportunity mine = LOBA_AC_PlanoTestApoio.oportunidade(
      'x\' OR Id != null',
      LOBA_AC_PlanoTestApoio.FRIDAY,
      null,
      rep.Id
    );
    LOBA_AC_PlanoTestApoio.oportunidade(
      'x\' OR Id != null',
      LOBA_AC_PlanoTestApoio.FRIDAY,
      null,
      other.Id
    );
    LOBA_AC_PlanoTestApoio.oportunidade(
      'Outro nome',
      LOBA_AC_PlanoTestApoio.FRIDAY,
      null,
      rep.Id
    );
    LOBA_AC_PlanoTestApoio.oportunidade(
      'Do outro',
      LOBA_AC_PlanoTestApoio.FRIDAY,
      null,
      other.Id
    );

    System.runAs(rep) {
      LOBA_AC_PlanoFontes.Resultado found = run(
        new List<LOBA_AC_FontePlano>{
          source('Texto', 1, 'Opportunity', 'Name = x\' OR Id != null')
        }
      );
      Assert.areEqual(
        1,
        found.candidatos.size(),
        'The text is a value: only the deal with that name, only the rep’s: ' +
        found.avisos
      );
      Assert.areEqual(mine.Id, found.candidatos[0].whatId);

      found = run(
        new List<LOBA_AC_FontePlano>{
          source('Dono', 1, 'Opportunity', 'OwnerId preenchido')
        }
      );
      Assert.areEqual(
        2,
        found.candidatos.size(),
        'Both of the rep’s, none of the other’s'
      );
      found = run(
        new List<LOBA_AC_FontePlano>{
          source('Pedido', 1, 'Opportunity', 'Name = a; OwnerId preenchido')
        }
      );
      Assert.isTrue(
        found.candidatos.isEmpty(),
        'Two conditions, ANDed with the owner'
      );
      found = run(
        new List<LOBA_AC_FontePlano>{
          source('Outro', 1, 'Opportunity', 'OwnerId = ' + other.Id)
        }
      );
      Assert.isTrue(
        found.candidatos.isEmpty(),
        'Asking for another owner finds nothing of his'
      );
      found = run(
        new List<LOBA_AC_FontePlano>{
          source('Outro', 1, 'Opportunity', 'OwnerId != ' + rep.Id)
        }
      );
      Assert.isTrue(found.candidatos.isEmpty(), 'Nor does excluding the rep');
    }
  }

  @IsTest
  static void shouldNeverRunAHostileRow_AndReportIt() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    LOBA_AC_PlanoTestApoio.oportunidade(
      'Um',
      LOBA_AC_PlanoTestApoio.FRIDAY,
      null,
      rep.Id
    );

    System.runAs(rep) {
      List<LOBA_AC_FontePlano> rows = new List<LOBA_AC_FontePlano>();
      rows.add(source('H1', 1, 'Opportunity', 'Id != null) OR ('));
      rows.add(
        source(
          'H2',
          2,
          'Opportunity',
          'Account.Name FROM Account WHERE Id != null --'
        )
      );
      rows.add(source('H3', 3, 'Opportunity', 'StageName = x\' OR Id != null'));
      LOBA_AC_FontePlano hostile = source('H4', 4, 'Opportunity', '');
      hostile.campoData = 'CloseDate FROM Opportunity --';
      rows.add(hostile);
      LOBA_AC_FontePlano link = source('H5', 5, 'Opportunity', '');
      link.ligacao = 'AccountId, Name FROM Account --';
      rows.add(link);
      LOBA_AC_FontePlano place = source('H6', 6, 'Opportunity', '');
      place.local = 'Name FROM Account --';
      rows.add(place);
      LOBA_AC_FontePlano template = source('H7', 7, 'Opportunity', '');
      template.assunto = '{Name FROM Account --}';
      rows.add(template);
      rows.add(source('H8', 8, 'Opportunity WHERE Id != null', ''));
      Integer before = Limits.getQueries();
      LOBA_AC_PlanoFontes.Resultado found = run(rows);

      Assert.areEqual(0, Limits.getQueries() - before, 'Not one query ran');
      Assert.isTrue(found.candidatos.isEmpty());
      Assert.areEqual(
        8,
        found.avisos.size(),
        'Each row is reported: ' + found.avisos
      );
      for (Integer i = 0; i < 8; i++) {
        Assert.isTrue(
          found.avisos[i].startsWith('Fonte_H' + (i + 1) + ': '),
          found.avisos[i]
        );
      }
    }
  }
}
