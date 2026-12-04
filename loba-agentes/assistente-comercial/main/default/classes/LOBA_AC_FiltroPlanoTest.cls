/**
 * Tests for the filter grammar of a planner source (LOBA_AC_FiltroPlano and LOBA_AC_PlanoCondicao): every operator on the
 * field types that allow it and its refusal on the others, the date tokens, the day rules of a datetime, value typing
 * from describe, and the conditions that make a row invalid. Standard objects and fields only; compiled as a rep.
 */
@IsTest
private class LOBA_AC_FiltroPlanoTest {
  @TestSetup
  static void setup() {
    LOBA_AC_PlanoTestApoio.criarRep();
  }

  private static LOBA_AC_FiltroPlano.Consulta compile(
    String objeto,
    String filtro
  ) {
    return LOBA_AC_FiltroPlano.compilar(
      LOBA_AC_PlanoTestApoio.fonte('Fx', objeto, filtro, 'Tarefa'),
      LOBA_AC_PlanoTestApoio.janela(),
      UserInfo.getUserId()
    );
  }

  private static LOBA_AC_FiltroPlano.Consulta valid(
    String objeto,
    String filtro
  ) {
    LOBA_AC_FiltroPlano.Consulta query = compile(objeto, filtro);
    Assert.isTrue(query.valida, filtro + ' should compile: ' + query.erro);
    Assert.isNull(query.erro, 'No error on a valid row');
    return query;
  }

  private static void invalid(String objeto, String filtro) {
    LOBA_AC_FiltroPlano.Consulta query = compile(objeto, filtro);
    Assert.isFalse(query.valida, filtro + ' should be refused');
    Assert.isNull(query.soql, 'An invalid row has no SOQL: ' + filtro);
    Assert.isTrue(String.isNotBlank(query.erro), 'Reason given: ' + filtro);
  }

  private static Datetime start(Date day) {
    return LOBA_AC_DataHora.inZone(day, Time.newInstance(0, 0, 0, 0));
  }

  @IsTest
  static void shouldCompileEveryOperator_OnText() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Assert.isTrue(
        valid('Opportunity', 'Name = ab').soql.contains('(Name = :b0)'),
        '='
      );
      Assert.isTrue(
        valid('Opportunity', 'Name != ab').soql.contains('(Name != :b0)'),
        '!='
      );
      LOBA_AC_FiltroPlano.Consulta inList = valid(
        'Opportunity',
        'Name em a b|c'
      );
      Assert.isTrue(inList.soql.contains('(Name IN :b0)'), 'em');
      Assert.areEqual(
        new List<String>{ 'a b', 'c' },
        (List<String>) inList.binds.get('b0'),
        'em takes the values split on |'
      );
      LOBA_AC_FiltroPlano.Consulta outList = valid(
        'Opportunity',
        'Name fora de (a|b)'
      );
      Assert.isTrue(outList.soql.contains('(Name NOT IN :b0)'), 'fora de');
      Assert.areEqual(
        new List<String>{ 'a', 'b' },
        (List<String>) outList.binds.get('b0'),
        'Parentheses are removed'
      );
      Assert.isTrue(
        valid('Opportunity', 'Name vazio').soql.contains('(Name = null)'),
        'vazio'
      );
      Assert.isTrue(
        valid('Opportunity', 'Name preenchido').soql.contains('(Name != null)'),
        'preenchido'
      );
      Assert.isTrue(
        valid('Opportunity', 'Name = ab ou vazio')
          .soql.contains('(Name = :b0 OR Name = null)'),
        'ou vazio'
      );
      Assert.isTrue(
        valid('Opportunity', 'NAME FORA  DE a|b').soql.contains('NOT IN :b0'),
        'Operators and fields in any case, spaces collapsed'
      );
    }
  }

  @IsTest
  static void shouldRefuseOrderedOperators_OnTextPicklistBooleanAndReference() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      for (String operator : new List<String>{ '<', '<=', '>', '>=' }) {
        invalid('Opportunity', 'Name ' + operator + ' a');
        invalid('Opportunity', 'StageName ' + operator + ' Prospecting');
        invalid('Opportunity', 'IsClosed ' + operator + ' sim');
        invalid('Opportunity', 'OwnerId ' + operator + ' $EU');
      }
    }
  }

  @IsTest
  static void shouldCompileEveryOperator_OnNumbers() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Map<String, String> expected = new Map<String, String>{
        '<' => '(Amount < :b0)',
        '<=' => '(Amount <= :b0)',
        '>' => '(Amount > :b0)',
        '>=' => '(Amount >= :b0)',
        '=' => '(Amount = :b0)',
        '!=' => '(Amount != :b0)'
      };
      for (String operator : expected.keySet()) {
        LOBA_AC_FiltroPlano.Consulta query = valid(
          'Opportunity',
          'Amount ' + operator + ' 1500.5'
        );
        Assert.isTrue(query.soql.contains(expected.get(operator)), operator);
        Assert.areEqual(1500.5, (Decimal) query.binds.get('b0'), 'Decimal');
      }
      Assert.isTrue(
        valid('Opportunity', 'Amount <= 10 ou vazio')
          .soql.contains('(Amount <= :b0 OR Amount = null)'),
        'ou vazio after <='
      );
      LOBA_AC_FiltroPlano.Consulta inList = valid(
        'Opportunity',
        'Amount em 1|2.5|-3'
      );
      Assert.areEqual(
        new List<Decimal>{ 1, 2.5, -3 },
        (List<Decimal>) inList.binds.get('b0'),
        'Numbers in a list'
      );
      invalid('Opportunity', 'Amount = 12abc');
      invalid('Opportunity', 'Amount = 1,5');
      invalid('Opportunity', 'Amount em 1|x');
    }
  }

  @IsTest
  static void shouldCompileEveryOperator_OnDates() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Map<String, String> expected = new Map<String, String>{
        '<' => '(CloseDate < :b0)',
        '<=' => '(CloseDate <= :b0)',
        '>' => '(CloseDate > :b0)',
        '>=' => '(CloseDate >= :b0)',
        '=' => '(CloseDate = :b0)',
        '!=' => '(CloseDate != :b0)'
      };
      for (String operator : expected.keySet()) {
        LOBA_AC_FiltroPlano.Consulta query = valid(
          'Opportunity',
          'CloseDate ' + operator + ' 2026-12-10'
        );
        Assert.isTrue(query.soql.contains(expected.get(operator)), operator);
        Assert.areEqual(
          Date.newInstance(2026, 12, 10),
          (Date) query.binds.get('b0'),
          'Date bind'
        );
      }
      LOBA_AC_FiltroPlano.Consulta inList = valid(
        'Opportunity',
        'CloseDate em 2026-12-01|HOJE'
      );
      Assert.areEqual(
        new List<Date>{
          Date.newInstance(2026, 12, 1),
          LOBA_AC_PlanoTestApoio.TODAY
        },
        (List<Date>) inList.binds.get('b0'),
        'Dates in a list'
      );
      invalid('Opportunity', 'CloseDate = 2026-13-45');
      invalid('Opportunity', 'CloseDate = 10/12/2026');
      invalid('Opportunity', 'CloseDate = amanhã');
    }
  }

  @IsTest
  static void shouldTurnTokensIntoDays_OnDateFields() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Map<String, Date> expected = new Map<String, Date>{
        'HOJE' => LOBA_AC_PlanoTestApoio.TODAY,
        'HOJE+3' => LOBA_AC_PlanoTestApoio.TODAY.addDays(3),
        'HOJE-2' => LOBA_AC_PlanoTestApoio.TODAY.addDays(-2),
        'INICIO' => LOBA_AC_PlanoTestApoio.MONDAY,
        'INICIO+1' => LOBA_AC_PlanoTestApoio.MONDAY.addDays(1),
        'INICIO-7' => LOBA_AC_PlanoTestApoio.MONDAY.addDays(-7),
        'FIM' => LOBA_AC_PlanoTestApoio.FRIDAY,
        'FIM+14' => LOBA_AC_PlanoTestApoio.FRIDAY.addDays(14),
        'FIM-1' => LOBA_AC_PlanoTestApoio.FRIDAY.addDays(-1)
      };
      for (String token : expected.keySet()) {
        LOBA_AC_FiltroPlano.Consulta query = valid(
          'Opportunity',
          'CloseDate <= ' + token
        );
        Assert.areEqual(
          expected.get(token),
          (Date) query.binds.get('b0'),
          token
        );
      }
      invalid('Opportunity', 'CloseDate = hoje');
      invalid('Opportunity', 'CloseDate = HOJE+');
      invalid('Opportunity', 'CloseDate = HOJE*2');
    }
  }

  @IsTest
  static void shouldUseTheLastConfiguredWorkingDay_ForTheFimToken() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      LOBA_AC_Config.overrides.put(LOBA_AC_Config.PLAN_DAYS, '1;2;3');
      LOBA_AC_PlanoJanela window = LOBA_AC_PlanoTestApoio.janela();
      LOBA_AC_FiltroPlano.Consulta query = LOBA_AC_FiltroPlano.compilar(
        LOBA_AC_PlanoTestApoio.fonte(
          'Fx',
          'Opportunity',
          'CloseDate <= FIM',
          'Tarefa'
        ),
        window,
        UserInfo.getUserId()
      );

      Assert.areEqual(
        LOBA_AC_PlanoTestApoio.MONDAY.addDays(2),
        (Date) query.binds.get('b0'),
        'FIM is the Wednesday when the days worked are Monday to Wednesday'
      );
    }
  }

  @IsTest
  static void shouldRefuseTokens_OnFieldsThatAreNotDates() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      invalid('Opportunity', 'Name = HOJE');
      invalid('Opportunity', 'Amount > FIM-1');
      invalid('Opportunity', 'StageName = INICIO');
      invalid('Opportunity', 'IsClosed = HOJE');
      invalid('Opportunity', 'OwnerId = HOJE+1');
      invalid('Opportunity', 'Name em a|HOJE');
    }
  }

  @IsTest
  static void shouldCompareDatetimesWithLocalDays_InTheRepsZone() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      LOBA_AC_Config.overrides.put(
        LOBA_AC_Config.TIME_ZONE,
        'America/New_York'
      );
      Datetime first = Datetime.newInstanceGmt(2026, 12, 3, 5, 0, 0);
      Datetime next = Datetime.newInstanceGmt(2026, 12, 4, 5, 0, 0);

      LOBA_AC_FiltroPlano.Consulta equal = valid(
        'Event',
        'StartDateTime = 2026-12-03'
      );
      Assert.isTrue(
        equal.soql.contains('(StartDateTime >= :b0 AND StartDateTime < :b1)'),
        'The whole day: ' + equal.soql
      );
      Assert.areEqual(first, (Datetime) equal.binds.get('b0'), '= from');
      Assert.areEqual(next, (Datetime) equal.binds.get('b1'), '= to');

      LOBA_AC_FiltroPlano.Consulta different = valid(
        'Event',
        'StartDateTime != 2026-12-03'
      );
      Assert.isTrue(
        different.soql.contains(
          '(StartDateTime < :b0 OR StartDateTime >= :b1 OR StartDateTime = null)'
        ),
        'Outside the day, blanks included: ' + different.soql
      );

      Map<String, String> expected = new Map<String, String>{
        '>=' => '(StartDateTime >= :b0)',
        '<' => '(StartDateTime < :b0)',
        '<=' => '(StartDateTime < :b0)',
        '>' => '(StartDateTime >= :b0)'
      };
      for (String operator : expected.keySet()) {
        LOBA_AC_FiltroPlano.Consulta query = valid(
          'Event',
          'StartDateTime ' + operator + ' 2026-12-03'
        );
        Assert.isTrue(
          query.soql.contains(expected.get(operator)),
          operator + ': ' + query.soql
        );
        Datetime wanted = operator == '>=' || operator == '<' ? first : next;
        Assert.areEqual(
          wanted,
          (Datetime) query.binds.get('b0'),
          operator + ' compares with ' + wanted
        );
      }
      Assert.isTrue(
        valid('Event', 'StartDateTime <= HOJE+1 ou vazio')
          .soql.contains('(StartDateTime < :b0 OR StartDateTime = null)'),
        'ou vazio on a datetime'
      );
      invalid('Event', 'StartDateTime em 2026-12-03');
      invalid('Event', 'StartDateTime = 2026-12-03T10:00');
    }
  }

  @IsTest
  static void shouldTypeValuesFromDescribe_Picklists() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      LOBA_AC_FiltroPlano.Consulta query = valid(
        'Opportunity',
        'StageName = prospecting'
      );
      Assert.areEqual(
        'Prospecting',
        (String) query.binds.get('b0'),
        'A case-insensitive match becomes the API value'
      );
      LOBA_AC_FiltroPlano.Consulta inList = valid(
        'Opportunity',
        'StageName em PROSPECTING|closed won'
      );
      Assert.areEqual(
        new List<String>{ 'Prospecting', 'Closed Won' },
        (List<String>) inList.binds.get('b0'),
        'API values in a list'
      );
      invalid('Opportunity', 'StageName = NaoExiste');
      invalid('Opportunity', 'StageName em Prospecting|NaoExiste');
    }
  }

  @IsTest
  static void shouldTypeValuesFromDescribe_Booleans() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Map<String, Boolean> words = new Map<String, Boolean>{
        'true' => true,
        'TRUE' => true,
        'sim' => true,
        'Sim' => true,
        'false' => false,
        'não' => false,
        'NAO' => false,
        'nao' => false
      };
      for (String word : words.keySet()) {
        Assert.areEqual(
          words.get(word),
          (Boolean) valid('Opportunity', 'IsClosed = ' + word).binds.get('b0'),
          word
        );
      }
      Assert.areEqual(
        new List<Boolean>{ true, false },
        (List<Boolean>) valid('Opportunity', 'IsClosed em sim|não')
          .binds.get('b0'),
        'Booleans in a list'
      );
      invalid('Opportunity', 'IsClosed = talvez');
      invalid('Opportunity', 'IsClosed = 1');
    }
  }

  @IsTest
  static void shouldTypeValuesFromDescribe_References() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      String account15 = LOBA_AC_PlanoTestApoio.fakeId(Account.SObjectType);
      Id account18 = Id.valueOf(account15);
      Assert.areEqual(
        account18,
        (Id) valid('Opportunity', 'AccountId = ' + account15).binds.get('b0'),
        '15 characters'
      );
      Assert.areEqual(
        account18,
        (Id) valid('Opportunity', 'AccountId = ' + account18).binds.get('b0'),
        '18 characters'
      );
      Assert.areEqual(
        new List<Id>{ account18 },
        (List<Id>) valid('Opportunity', 'AccountId em ' + account15)
          .binds.get('b0'),
        'Ids in a list'
      );
      Assert.areEqual(
        UserInfo.getUserId(),
        (Id) valid('Opportunity', 'OwnerId = $EU').binds.get('b0'),
        '$EU is the running user'
      );
      Assert.isTrue(
        valid('Opportunity', 'OwnerId != $EU')
          .soql.contains('(OwnerId != :b0)'),
        '$EU with !='
      );
      Assert.isTrue(
        valid(
            'Event',
            'WhatId = ' + LOBA_AC_PlanoTestApoio.fakeId(Opportunity.SObjectType)
          )
          .valida,
        'A polymorphic reference takes an Id of any of its objects'
      );
      Assert.areEqual(
        Id.valueOf(LOBA_AC_PlanoTestApoio.fakeId(Opportunity.SObjectType)),
        (Id) valid(
            'Opportunity',
            'Id = ' + LOBA_AC_PlanoTestApoio.fakeId(Opportunity.SObjectType)
          )
          .binds.get('b0'),
        'The Id field takes an Id of its own object'
      );
      invalid(
        'Opportunity',
        'AccountId = ' + LOBA_AC_PlanoTestApoio.fakeId(Opportunity.SObjectType)
      );
      invalid('Opportunity', 'AccountId = $EU');
      invalid('Opportunity', 'AccountId = 001');
      invalid('Opportunity', 'AccountId = Acme');
      invalid(
        'Opportunity',
        'Id = ' + LOBA_AC_PlanoTestApoio.fakeId(Account.SObjectType)
      );
      invalid('Opportunity', 'OwnerId em $EU|001');
    }
  }

  @IsTest
  static void shouldNumberBindsAcrossConditions_AndAddTheOwnerCondition() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      LOBA_AC_FiltroPlano.Consulta query = valid(
        'Opportunity',
        'IsClosed = não; StageName em Prospecting|Closed Won; CloseDate <= FIM+14 ou vazio'
      );

      Assert.isTrue(
        query.soql.contains(
          ' WHERE OwnerId = :me AND (IsClosed = :b0) AND (StageName IN :b1) AND (CloseDate <= :b2 OR CloseDate = null) ORDER BY Id LIMIT 200'
        ),
        query.soql
      );
      Assert.areEqual(
        UserInfo.getUserId(),
        (Id) query.binds.get('me'),
        'The owner bind'
      );
      Assert.areEqual(4, query.binds.size(), 'me and three conditions');
    }
  }

  @IsTest
  static void shouldCompileABlankFilter_ToTheOwnerConditionOnly() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      LOBA_AC_FiltroPlano.Consulta query = valid('Opportunity', '');
      Assert.isTrue(
        query.soql.contains(' WHERE OwnerId = :me ORDER BY Id LIMIT 200'),
        query.soql
      );
      Assert.isTrue(
        valid('Opportunity', ' ; ; ')
          .soql.contains(' WHERE OwnerId = :me ORDER'),
        'Empty pieces are ignored'
      );
    }
  }

  @IsTest
  static void shouldReadTheRunningUser_WhenNoUserIsGiven() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      LOBA_AC_FiltroPlano.Consulta query = LOBA_AC_FiltroPlano.compilar(
        LOBA_AC_PlanoTestApoio.fonte('Fx', 'Opportunity', '', 'Tarefa'),
        LOBA_AC_PlanoTestApoio.janela(),
        null
      );

      Assert.areEqual(
        UserInfo.getUserId(),
        (Id) query.binds.get('me'),
        'Falls back to UserInfo'
      );
    }
  }

  @IsTest
  static void shouldBindWholeNumberFieldsAsIntegers_AndRunTheQuery() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      for (
        String filter : new List<String>{
          'NumberOfEmployees > 10',
          'NumberOfEmployees em 10|20',
          'NumberOfEmployees = 10'
        }
      ) {
        LOBA_AC_FiltroPlano.Consulta query = valid('Account', filter);
        List<SObject> rows = Database.queryWithBinds(
          query.soql,
          query.binds,
          AccessLevel.USER_MODE
        );
        Assert.isNotNull(rows, 'The query runs: ' + filter);
      }
      Assert.isTrue(
        valid('Account', 'NumberOfEmployees em 10|20')
          .binds.get('b0') instanceof List<Integer>,
        'A list of Integer'
      );
      invalid('Account', 'NumberOfEmployees > 10.5');
      invalid('Account', 'NumberOfEmployees > 99999999999');
    }
  }

  @IsTest
  static void shouldRefuseARow_WhoseTextLimitIsAbsurd_WithoutThrowing() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      LOBA_AC_FontePlano place = LOBA_AC_PlanoTestApoio.fonte(
        'Fx',
        'Opportunity',
        '',
        'Visita'
      );
      place.local = 'Account.BillingCity:99999999999';
      LOBA_AC_FontePlano template = LOBA_AC_PlanoTestApoio.fonte(
        'Fy',
        'Opportunity',
        '',
        'Tarefa'
      );
      template.assunto = 'X {Name:99999999999}';
      for (
        LOBA_AC_FontePlano source : new List<LOBA_AC_FontePlano>{
          place,
          template
        }
      ) {
        LOBA_AC_FiltroPlano.Consulta query = LOBA_AC_FiltroPlano.compilar(
          source,
          LOBA_AC_PlanoTestApoio.janela(),
          UserInfo.getUserId()
        );
        Assert.isFalse(query.valida, 'Refused: ' + source.id);
        Assert.isTrue(
          LOBA_AC_FiltroPlano.problemas(source).size() > 0,
          'The self-check names it: ' + source.id
        );
      }
    }
  }
}
