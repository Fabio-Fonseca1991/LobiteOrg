/**
 * Tests for a whole planner source row in LOBA_AC_FiltroPlano: the query it compiles to (columns, window bounds, order),
 * every reason that makes a row invalid, each reported with its «Fonte_<id>: » line, and the place paths of a row.
 * Standard objects and fields only; compiled as a rep.
 */
@IsTest
private class LOBA_AC_FiltroPlanoLinhasTest {
  @TestSetup
  static void setup() {
    LOBA_AC_PlanoTestApoio.criarRep();
  }

  private static LOBA_AC_FontePlano row(String objeto, String filtro) {
    return LOBA_AC_PlanoTestApoio.fonte('Fx', objeto, filtro, 'Tarefa');
  }

  private static LOBA_AC_FiltroPlano.Consulta compile(
    LOBA_AC_FontePlano fonte
  ) {
    return LOBA_AC_FiltroPlano.compilar(
      fonte,
      LOBA_AC_PlanoTestApoio.janela(),
      UserInfo.getUserId()
    );
  }

  /** The row is refused: one «Fonte_Fx: » line at least, the first one is the reason compilar gives, and it names the value. */
  private static void refused(LOBA_AC_FontePlano fonte, String named) {
    List<String> lines = LOBA_AC_FiltroPlano.problemas(fonte);
    Assert.isFalse(lines.isEmpty(), 'A problem is reported: ' + named);
    Assert.isTrue(
      lines[0].startsWith('Fonte_Fx: '),
      'The row id leads the line: ' + lines[0]
    );
    Assert.isTrue(
      lines[0].contains(named),
      'It names ' + named + ': ' + lines[0]
    );
    LOBA_AC_FiltroPlano.Consulta query = compile(fonte);
    Assert.isFalse(query.valida, 'Not compiled: ' + named);
    Assert.isNull(query.soql, 'No SOQL: ' + named);
    Assert.areEqual(
      lines[0],
      String.format(
        System.Label.LOBA_AC_Plano_FontePrefixo,
        new List<String>{ 'Fx', query.erro }
      ),
      'compilar gives the first reason, problemas the same text with the prefix'
    );
  }

  @IsTest
  static void shouldCompileAFullRow_ToOneQueryOfTheRepsOwnRecords() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      LOBA_AC_FontePlano source = row('Opportunity', 'IsClosed = não');
      source.campoData = 'CloseDate';
      source.desvioDias = -1;
      source.assunto = 'Visita · {Account.Name}';
      source.motivo = 'Fecha a {CloseDate} · {Account.Industry|Account.Rating}';
      LOBA_AC_FiltroPlano.Consulta query = compile(source);

      Assert.isTrue(query.valida, 'Valid: ' + query.erro);
      Assert.isTrue(
        query.soql.startsWith(
          'SELECT Id, OwnerId, CloseDate, Name, AccountId, Account.Name, Account.BillingLatitude, Account.BillingLongitude'
        ),
        query.soql
      );
      Assert.isTrue(
        query.soql.endsWith(
          ' FROM Opportunity WHERE OwnerId = :me AND (IsClosed = :b0) AND (CloseDate >= :dFrom AND CloseDate <= :dTo) ORDER BY CloseDate ASC NULLS LAST, Id LIMIT 200'
        ),
        query.soql
      );
      Assert.isTrue(
        query.soql.contains('Account.BillingCity'),
        'The default place'
      );
      Assert.isTrue(query.soql.contains('Account.Industry'), 'A template path');
      Assert.isTrue(query.soql.contains('Account.Rating'), 'Another');
      Assert.areEqual(
        LOBA_AC_PlanoTestApoio.TODAY.addDays(1),
        (Date) query.binds.get('dFrom'),
        'Today minus the offset: the source dates that land from today'
      );
      Assert.areEqual(
        LOBA_AC_PlanoTestApoio.SUNDAY.addDays(1),
        (Date) query.binds.get('dTo'),
        'Sunday minus the offset'
      );
      Assert.areEqual(
        UserInfo.getUserId(),
        (Id) query.binds.get('me'),
        'Owner'
      );
      Set<String> seen = new Set<String>();
      for (String path : query.caminhos) {
        Assert.isTrue(seen.add(path.toLowerCase()), 'No path twice: ' + path);
        Assert.isFalse(
          new Set<String>{ 'id', 'ownerid', 'closedate' }
            .contains(path.toLowerCase()),
          'Id, OwnerId and the date are not repeated: ' + path
        );
      }
      Assert.isTrue(
        query.caminhos.contains('Account.Name'),
        'Paths as describe spells them'
      );
    }
  }

  @IsTest
  static void shouldBoundADatetimeByLocalDayStarts() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      LOBA_AC_Config.overrides.put(
        LOBA_AC_Config.TIME_ZONE,
        'America/New_York'
      );
      LOBA_AC_FontePlano source = row('Event', '');
      source.campoData = 'StartDateTime';
      LOBA_AC_FiltroPlano.Consulta query = compile(source);

      Assert.isTrue(query.valida, 'Valid: ' + query.erro);
      Assert.isTrue(
        query.soql.contains(
          '(StartDateTime >= :dFrom AND StartDateTime < :dTo) OR (IsAllDayEvent = true AND ActivityDate >= :dFromDay AND ActivityDate <= :dToDay)) ORDER BY StartDateTime ASC NULLS LAST, Id LIMIT 200'
        ),
        'Exclusive upper bound for a datetime: ' + query.soql
      );
      Assert.areEqual(
        Datetime.newInstanceGmt(2026, 12, 2, 5, 0, 0),
        (Datetime) query.binds.get('dFrom'),
        'Today 00:00 in the rep zone'
      );
      Assert.areEqual(
        Datetime.newInstanceGmt(2026, 12, 7, 5, 0, 0),
        (Datetime) query.binds.get('dTo'),
        'The Monday after, 00:00'
      );
      Assert.isTrue(
        query.soql.contains('WhatId, What.Name, WhoId, Who.Name'),
        'Its links'
      );
    }
  }

  @IsTest
  static void shouldOrderByIdOnly_WhenTheRowHasNoDate() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      LOBA_AC_FiltroPlano.Consulta query = compile(
        row('Lead', 'Status = Open - Not Contacted')
      );
      Assert.isTrue(query.valida, 'Valid: ' + query.erro);
      Assert.isTrue(query.soql.endsWith(' ORDER BY Id LIMIT 200'), query.soql);
      Assert.isFalse(
        query.binds.containsKey('dFrom'),
        'No window without a date'
      );
      Assert.isTrue(
        query.soql.contains('Latitude, Longitude'),
        'Lead coordinates'
      );
      Assert.isFalse(
        query.soql.contains('Account.Name'),
        'A Lead has no account'
      );
    }
  }

  @IsTest
  static void shouldTreatNoOffsetAndAZeroOffsetAlike() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      LOBA_AC_FontePlano source = row('Opportunity', '');
      source.campoData = 'CloseDate';
      LOBA_AC_FiltroPlano.Consulta none = compile(source);
      source.desvioDias = 0;
      LOBA_AC_FiltroPlano.Consulta zero = compile(source);
      Assert.areEqual(none.binds.get('dFrom'), zero.binds.get('dFrom'));
      Assert.areEqual(
        LOBA_AC_PlanoTestApoio.TODAY,
        (Date) zero.binds.get('dFrom')
      );
      Assert.areEqual(
        LOBA_AC_PlanoTestApoio.SUNDAY,
        (Date) zero.binds.get('dTo')
      );
      source.campoData = null;
      Assert.isTrue(
        compile(source).valida,
        'A zero offset with no date is harmless'
      );
    }
  }

  @IsTest
  static void shouldReportNothing_ForASoundRow() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      LOBA_AC_FontePlano source = row(
        'Opportunity',
        'StageName em Prospecting|Closed Won'
      );
      source.campoData = 'CloseDate';
      source.ligacao = 'AccountId';
      source.local = 'Account.BillingCity|Account.Name:5';
      source.assunto = '{Account.Name}';
      Assert.isTrue(LOBA_AC_FiltroPlano.problemas(source).isEmpty(), 'Sound');
      Assert.isTrue(compile(source).valida, 'Compiled');
    }
  }

  @IsTest
  static void shouldRefuseARow_WhoseObjectCannotBeRead() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      refused(row('Nao_Existe__c', ''), 'Nao_Existe__c');
      refused(row('Opportunity WHERE Id != null', ''), 'Opportunity WHERE');
      refused(row('Product2', ''), 'Product2');
      refused(row('', ''), '');
    }
  }

  @IsTest
  static void shouldRefuseARow_WhoseFilterIsWrong() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      refused(row('Opportunity', 'Name'), 'Name');
      refused(
        row('Opportunity', 'Campo_Que_Nao_Existe__c = x'),
        'Campo_Que_Nao_Existe__c'
      );
      refused(
        row('Opportunity', 'Account.Parent.Parent.Name = x'),
        'Account.Parent.Parent.Name'
      );
      refused(row('Opportunity', 'Description = x'), 'Description');
      refused(row('Opportunity', 'StageName = NaoExiste'), 'NaoExiste');
      refused(row('Opportunity', 'Name > a'), '>');
      refused(row('Opportunity', 'Name = HOJE'), 'HOJE');
      refused(row('Opportunity', 'Name != a ou vazio'), '!=');
      refused(row('Opportunity', 'Name = {Chave}'), '{Chave}');
      List<String> eleven = new List<String>();
      for (Integer i = 0; i < 11; i++) {
        eleven.add('Name != x' + i);
      }
      refused(row('Opportunity', String.join(eleven, ';')), '10');
    }
  }

  @IsTest
  static void shouldRefuseARow_WhoseDateFieldIsWrong() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      for (
        String field : new List<String>{
          'Name',
          'Nao_Existe__c',
          'Account.CreatedDate',
          'CloseDate OR Id != null'
        }
      ) {
        LOBA_AC_FontePlano source = row('Opportunity', '');
        source.campoData = field;
        refused(source, field);
      }
      LOBA_AC_FontePlano offset = row('Opportunity', '');
      offset.desvioDias = 3;
      Assert.areEqual(
        1,
        LOBA_AC_FiltroPlano.problemas(offset).size(),
        'An offset without a date'
      );
      refused(offset, System.Label.LOBA_AC_Plano_FonteDesvio);

      LOBA_AC_FontePlano both = row('Opportunity', '');
      both.campoData = 'CloseDate';
      both.diaAlvo = 2;
      refused(both, System.Label.LOBA_AC_Plano_FonteDataEDia);
    }
  }

  @IsTest
  static void shouldRefuseARow_WhoseActionOrReminderIsWrong() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      refused(
        LOBA_AC_PlanoTestApoio.fonte('Fx', 'Opportunity', '', 'Voar'),
        'Voar'
      );
      refused(
        LOBA_AC_PlanoTestApoio.fonte('Fx', 'Opportunity', '', null),
        'null'
      );
      refused(
        LOBA_AC_PlanoTestApoio.fonte('Fx', 'Opportunity', '', 'visita'),
        'visita'
      );
      refused(
        LOBA_AC_PlanoTestApoio.fonte(
          'Fx',
          'Event',
          '',
          LOBA_AC_FontePlano.LEMBRETE
        ),
        System.Label.LOBA_AC_Plano_FonteLembrete
      );
      LOBA_AC_FontePlano reminder = LOBA_AC_PlanoTestApoio.fonte(
        'Fx',
        'Event',
        '',
        LOBA_AC_FontePlano.LEMBRETE
      );
      reminder.campoData = 'StartDateTime';
      Assert.isTrue(
        LOBA_AC_FiltroPlano.problemas(reminder).isEmpty(),
        'With a date'
      );
      for (
        String action : new List<String>{
          LOBA_AC_FontePlano.VISITA,
          LOBA_AC_FontePlano.CHAMADA,
          LOBA_AC_FontePlano.MENSAGEM,
          LOBA_AC_FontePlano.TAREFA,
          LOBA_AC_FontePlano.AUTO
        }
      ) {
        Assert.isTrue(
          LOBA_AC_FiltroPlano.problemas(
              LOBA_AC_PlanoTestApoio.fonte('Fx', 'Opportunity', '', action)
            )
            .isEmpty(),
          action
        );
      }
    }
  }

  @IsTest
  static void shouldRefuseARow_WhoseLinkPlaceOrTemplateDoNotResolve() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      LOBA_AC_FontePlano link = row('Opportunity', '');
      link.ligacao = 'Campo_Que_Nao_Existe__c';
      refused(link, 'Campo_Que_Nao_Existe__c');

      LOBA_AC_FontePlano place = row('Opportunity', '');
      place.local = 'Account.BillingCity|Nao_Existe__c';
      refused(place, 'Account.BillingCity|Nao_Existe__c');

      LOBA_AC_FontePlano badPlace = row('Opportunity', '');
      badPlace.local = 'Account.Name:0';
      refused(badPlace, 'Account.Name:0');

      LOBA_AC_FontePlano subject = row('Opportunity', '');
      subject.assunto = 'Visita {Nao_Existe__c}';
      refused(subject, 'Nao_Existe__c');

      LOBA_AC_FontePlano reason = row('Opportunity', '');
      reason.motivo = 'Porque {Account.Campo_Que_Nao_Existe__c}';
      refused(reason, 'Account.Campo_Que_Nao_Existe__c');

      LOBA_AC_FontePlano deep = row('Opportunity', '');
      deep.assunto = '{Account.Parent.Parent.Name}';
      refused(deep, 'Account.Parent.Parent.Name');
    }
  }

  @IsTest
  static void shouldRefuseARow_WithAnExtensionClass() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      LOBA_AC_FontePlano source = row('Opportunity', '');
      source.classe = 'MinhaClasseDoCliente';
      refused(source, 'MinhaClasseDoCliente');
    }
  }

  @IsTest
  static void shouldListEveryProblemOfARow_AndGiveTheFirstToTheCompiler() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      LOBA_AC_FontePlano source = row(
        'Opportunity',
        'Name = HOJE; Nao_Existe__c = x'
      );
      source.acao = 'Voar';
      source.classe = 'X';
      source.assunto = '{Nao_Existe__c}';
      List<String> lines = LOBA_AC_FiltroPlano.problemas(source);
      Assert.isTrue(lines.size() >= 5, 'Every problem has its line: ' + lines);
      for (String line : lines) {
        Assert.isTrue(line.startsWith('Fonte_Fx: '), line);
      }
      Assert.areEqual(
        lines[0],
        'Fonte_Fx: ' + compile(source).erro,
        'The compiler reports the first'
      );
    }
  }

  @IsTest
  static void shouldChooseThePlace_FromTheRowThenTheSettings() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      LOBA_AC_FontePlano source = row('Opportunity', '');
      Assert.areEqual(
        'Account.BillingCity',
        LOBA_AC_FiltroPlano.expressaoLocal(source),
        'The default place path'
      );
      Assert.areEqual(
        'BillingCity',
        LOBA_AC_FiltroPlano.expressaoLocal(row('Account', '')),
        'On an Account the Account. prefix goes'
      );
      source.local = 'Account.Name:3';
      Assert.areEqual(
        'Account.Name:3',
        LOBA_AC_FiltroPlano.expressaoLocal(source),
        'The row wins'
      );
      source.local = null;
      LOBA_AC_Config.overrides.put(
        LOBA_AC_Config.PLAN_PLACE,
        'Account.BillingState|Nao_Existe__c|Account.Name'
      );
      Assert.areEqual(
        'Account.BillingState|Account.Name',
        LOBA_AC_FiltroPlano.expressaoLocal(source),
        'Paths the object cannot read are left out'
      );
      LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_PLACE, 'Nao_Existe__c');
      Assert.areEqual(
        '',
        LOBA_AC_FiltroPlano.expressaoLocal(source),
        'None usable'
      );
      Assert.isTrue(compile(source).valida, 'No place is no problem');
      Assert.areEqual(
        '',
        LOBA_AC_FiltroPlano.expressaoLocal(row('Nao_Existe__c', '')),
        'Unknown object'
      );
    }
  }
}
