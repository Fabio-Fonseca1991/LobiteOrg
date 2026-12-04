/**
 * Tests for the conditions of a planner source's filter (LOBA_AC_PlanoCondicao through LOBA_AC_FiltroPlano): the
 * malformed ones, the limits, the refusals, and the safety of a filter: text a row holds never reaches the SOQL except as
 * a bind, and a hostile filter is refused or harmless. Standard objects and fields only; compiled as a rep.
 */
@IsTest
private class LOBA_AC_PlanoCondicaoTest {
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

  @IsTest
  static void shouldRefuseMalformedConditions() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      invalid('Opportunity', 'Name');
      invalid('Opportunity', 'Name =');
      invalid('Opportunity', '= x');
      invalid('Opportunity', '1Name = x');
      invalid('Opportunity', 'Name ~ x');
      invalid('Opportunity', 'Name vazio x');
      invalid('Opportunity', 'Name preenchido x');
      invalid('Opportunity', 'Name preenchido ou vazio');
      invalid('Opportunity', 'Name ou vazio');
      invalid('Opportunity', 'Name em');
      invalid('Opportunity', 'Name emx a');
      invalid('Opportunity', 'Name em a||b');
    }
  }

  @IsTest
  static void shouldRefuseOuVazio_AfterNotEqualAndForaDe() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      invalid('Opportunity', 'Name != a ou vazio');
      invalid('Opportunity', 'Name fora de a|b ou vazio');
      invalid('Opportunity', 'CloseDate != 2026-12-01 ou vazio');
      Assert.isTrue(
        valid('Opportunity', 'Name em a|b ou vazio')
          .soql.contains('(Name IN :b0 OR Name = null)'),
        'ou vazio is allowed after em'
      );
      Assert.isTrue(
        valid('Opportunity', 'CloseDate >= HOJE ou vazio').valida,
        'and after >='
      );
    }
  }

  @IsTest
  static void shouldRefuseTooManyConditionsAndTooLongValues() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      List<String> eleven = new List<String>();
      for (Integer i = 0; i < 11; i++) {
        eleven.add('Name != x' + i);
      }
      invalid('Opportunity', String.join(eleven, ';'));
      eleven.remove(10);
      Assert.isTrue(
        valid('Opportunity', String.join(eleven, ';')).valida,
        'Ten conditions are the limit'
      );
      invalid('Opportunity', 'Name = ' + 'a'.repeat(256));
      Assert.isTrue(
        valid('Opportunity', 'Name = ' + 'a'.repeat(255)).valida,
        '255 characters are allowed'
      );
    }
  }

  @IsTest
  static void shouldRefuseABrace_BecauseTheKeyTokenIsNotSupported() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      invalid('Opportunity', 'Name = {Chave}');
      invalid('Opportunity', 'Name = a{b');
      invalid('Opportunity', 'Name em a|{Chave}');
      invalid('Opportunity', '{Chave} = x');
    }
  }

  @IsTest
  static void shouldRefuseFieldsTheGrammarCannotFilter() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      invalid('Opportunity', 'Description = x');
      invalid('Account', 'BillingAddress vazio');
      invalid('Opportunity', 'Campo_Que_Nao_Existe__c = x');
      invalid('Opportunity', 'Account.Campo_Que_Nao_Existe__c = x');
    }
  }

  @IsTest
  static void shouldKeepHostileTextOutOfTheSoql_WhenItIsAValue() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      List<String> hostile = new List<String>{
        'x\' OR Id != null',
        'a\') OR (Name != \'',
        'x\\\' OR Id != null --',
        'a OR OwnerId != null',
        '1 UNION SELECT Id FROM User'
      };
      for (String text : hostile) {
        LOBA_AC_FiltroPlano.Consulta query = valid(
          'Opportunity',
          'Name = ' + text
        );
        Assert.areEqual(
          ' WHERE OwnerId = :me AND (Name = :b0) ORDER BY Id LIMIT 200',
          query.soql.substringAfter(' FROM Opportunity'),
          'Only the bind in the query: ' + text
        );
        Assert.isFalse(query.soql.contains(text), 'Raw text never in the SOQL');
        Assert.areEqual(text, (String) query.binds.get('b0'), 'It is the bind');
        LOBA_AC_FiltroPlano.Consulta inList = valid(
          'Opportunity',
          'Name em ' + text.replace('|', '') + '|b'
        );
        Assert.isFalse(inList.soql.contains(text), 'Nor in a list');
      }
    }
  }

  @IsTest
  static void shouldSplitOnSemicolon_AndStillAddTheOwnerCondition() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      invalid('Opportunity', 'Name = a; OwnerId != null');
      LOBA_AC_FiltroPlano.Consulta query = valid(
        'Opportunity',
        'Name = a; OwnerId preenchido'
      );
      Assert.isTrue(
        query.soql.contains(
          ' WHERE OwnerId = :me AND (Name = :b0) AND (OwnerId != null) ORDER BY'
        ),
        'The second piece is a condition of its own, ANDed: ' + query.soql
      );
      Assert.isFalse(query.soql.contains('a;'), 'The text is not in the SOQL');
    }
  }

  @IsTest
  static void shouldRefuseHostileFilters_AndSayWhy() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      invalid('Opportunity', 'Id != null) OR (');
      invalid('Opportunity', 'Id != null) OR (Name != \'');
      invalid('Opportunity', 'AccountId = x\' OR Id != null');
      invalid('Opportunity', 'StageName = x\' OR Id != null');
      invalid('Opportunity', 'IsClosed = false) OR (Id != null');
      invalid('Opportunity', 'Amount = 1 OR Id != null');
      invalid('Opportunity', 'CloseDate = 2026-12-01\' OR Id != null');
      invalid('Opportunity', 'Account.Name FROM Account WHERE Id != null --');
      invalid('Opportunity', 'Name) OR (Id = x');
      invalid('Opportunity', '(Name = x) OR (Id != null)');
      LOBA_AC_FiltroPlano.Consulta query = compile(
        'Opportunity',
        'StageName = x\' OR Id != null'
      );
      Assert.isTrue(
        query.erro.contains('x\' OR Id != null'),
        'The reason names the value: ' + query.erro
      );
    }
  }

  @IsTest
  static void shouldRefuseTheObjectAndTheDateField_WhenTheyCarrySoql() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      for (
        String object1 : new List<String>{
          'Opportunity WHERE Id != null',
          'Opportunity; DELETE',
          'Opportunity, Account',
          'Nao_Existe__c',
          '',
          null
        }
      ) {
        invalid(object1, '');
      }
      for (
        String dateField : new List<String>{
          'CloseDate FROM Opportunity --',
          'CloseDate, Id',
          'CloseDate OR Id != null',
          'Account.CreatedDate',
          'Name'
        }
      ) {
        LOBA_AC_FontePlano source = LOBA_AC_PlanoTestApoio.fonte(
          'Fx',
          'Opportunity',
          '',
          'Tarefa'
        );
        source.campoData = dateField;
        LOBA_AC_FiltroPlano.Consulta query = LOBA_AC_FiltroPlano.compilar(
          source,
          LOBA_AC_PlanoTestApoio.janela(),
          UserInfo.getUserId()
        );
        Assert.isFalse(query.valida, dateField);
        Assert.isNull(query.soql, dateField);
      }
    }
  }

  @IsTest
  static void shouldKeepLiteralTemplateTextOutOfTheSoql() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      LOBA_AC_FontePlano source = LOBA_AC_PlanoTestApoio.fonte(
        'Fx',
        'Opportunity',
        '',
        'Tarefa'
      );
      source.assunto = 'Ver x\' OR Id != null {Name}';
      source.motivo = 'Porque \') OR (Id != null';
      source.local = 'Account.BillingCity:5';
      LOBA_AC_FiltroPlano.Consulta query = LOBA_AC_FiltroPlano.compilar(
        source,
        LOBA_AC_PlanoTestApoio.janela(),
        UserInfo.getUserId()
      );
      Assert.isTrue(query.valida, 'Valid: ' + query.erro);
      Assert.isFalse(
        query.soql.contains('OR Id'),
        'No template text: ' + query.soql
      );
      Assert.isFalse(
        query.soql.contains('Porque'),
        'Nor the reason: ' + query.soql
      );
      Assert.isFalse(
        query.soql.contains(':5'),
        'Nor the place limit: ' + query.soql
      );
      Assert.isTrue(
        query.soql.contains('Account.BillingCity'),
        'Only its path'
      );
    }
  }
}
