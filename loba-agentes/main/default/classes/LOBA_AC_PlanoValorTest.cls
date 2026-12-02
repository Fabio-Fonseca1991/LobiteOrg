/**
 * Tests for how a planner source shows a record's values (LOBA_AC_PlanoValor, through the templates and place paths of
 * LOBA_AC_FiltroPlano): paths read on a record, dates and times in the rep's zone, picklist labels, booleans, numbers,
 * the alternatives «a|b:N», the 255-character limit. Records are built in memory; standard fields only.
 */
@IsTest
private class LOBA_AC_PlanoValorTest {
  @TestSetup
  static void setup() {
    LOBA_AC_PlanoTestApoio.criarRep();
  }

  private static Opportunity deal() {
    return new Opportunity(
      Name = 'Grande negócio',
      StageName = 'Prospecting',
      CloseDate = Date.newInstance(2026, 12, 9),
      Amount = 1500.50,
      Account = new Account(
        Name = 'Cliente A',
        BillingCity = 'Porto',
        BillingPostalCode = '4000-123'
      )
    );
  }

  @IsTest
  static void shouldReadAPathOnARecord_AndGiveNullWhenARelationshipIsEmpty() {
    Opportunity record = deal();
    Assert.areEqual('Grande negócio', LOBA_AC_PlanoValor.ler(record, 'Name'));
    Assert.areEqual(
      'Cliente A',
      LOBA_AC_PlanoValor.ler(record, 'Account.Name')
    );
    Assert.areEqual(
      'Cliente A',
      LOBA_AC_PlanoValor.ler(record, ' Account.Name '),
      'Trimmed'
    );
    Assert.isNull(
      LOBA_AC_PlanoValor.ler(new Opportunity(Name = 'x'), 'Account.Name'),
      'No account queried'
    );
    Assert.isNull(
      LOBA_AC_PlanoValor.ler(record, 'Campo_Que_Nao_Existe__c'),
      'A field that was not queried'
    );
    Assert.isNull(LOBA_AC_PlanoValor.ler(record, null), 'No path');
  }

  @IsTest
  static void shouldShowDatesAsDayAndMonth() {
    Assert.areEqual('09/12', LOBA_AC_PlanoValor.texto(deal(), 'CloseDate'));
    Assert.areEqual(
      '05/01',
      LOBA_AC_PlanoValor.texto(
        new Opportunity(CloseDate = Date.newInstance(2027, 1, 5)),
        'CloseDate'
      ),
      'Two digits each'
    );
  }

  @IsTest
  static void shouldShowDatetimesInTheRepsZone() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Event meeting = new Event(
        StartDateTime = Datetime.newInstanceGmt(2026, 12, 9, 14, 30, 0)
      );
      LOBA_AC_Config.overrides.put(LOBA_AC_Config.TIME_ZONE, 'Europe/Lisbon');
      Assert.areEqual(
        '09/12 14:30',
        LOBA_AC_PlanoValor.texto(meeting, 'StartDateTime')
      );
      LOBA_AC_Config.overrides.put(
        LOBA_AC_Config.TIME_ZONE,
        'America/New_York'
      );
      Assert.areEqual(
        '09/12 09:30',
        LOBA_AC_PlanoValor.texto(meeting, 'StartDateTime'),
        'The zone of the settings'
      );
      LOBA_AC_Config.overrides.put(
        LOBA_AC_Config.TIME_ZONE,
        'Pacific/Auckland'
      );
      Assert.areEqual(
        '10/12 03:30',
        LOBA_AC_PlanoValor.texto(meeting, 'StartDateTime'),
        'The local day, not the UTC one'
      );
    }
  }

  @IsTest
  static void shouldShowPicklistsByLabel() {
    User lisbon = new User(TimeZoneSidKey = 'Europe/Lisbon');
    String shown = LOBA_AC_PlanoValor.texto(lisbon, 'TimeZoneSidKey');
    Assert.areNotEqual('Europe/Lisbon', shown, 'The label, not the API value');
    Assert.isTrue(shown.contains('Lisbon'), shown);
    Assert.areEqual(
      'Prospecting',
      LOBA_AC_PlanoValor.texto(deal(), 'StageName'),
      'A value whose label is the same'
    );
  }

  @IsTest
  static void shouldShowBooleansNumbersAndTexts() {
    Assert.areEqual(
      System.Label.LOBA_AC_Plano_FonteSim,
      LOBA_AC_PlanoValor.texto(new Opportunity(IsPrivate = true), 'IsPrivate')
    );
    Assert.areEqual(
      System.Label.LOBA_AC_Plano_FonteNao,
      LOBA_AC_PlanoValor.texto(new Opportunity(IsPrivate = false), 'IsPrivate')
    );
    Assert.areEqual('1500.5', LOBA_AC_PlanoValor.texto(deal(), 'Amount'));
    Assert.areEqual(
      '12',
      LOBA_AC_PlanoValor.texto(new Opportunity(Amount = 12.00), 'Amount'),
      'No trailing zeros'
    );
    Assert.areEqual(
      '20',
      LOBA_AC_PlanoValor.texto(
        new Account(NumberOfEmployees = 20),
        'NumberOfEmployees'
      )
    );
    Assert.areEqual(
      'Porto',
      LOBA_AC_PlanoValor.texto(deal(), 'Account.BillingCity')
    );
    Assert.areEqual(
      '',
      LOBA_AC_PlanoValor.texto(new Opportunity(), 'Name'),
      'Empty'
    );
  }

  @IsTest
  static void shouldTakeTheFirstNonBlankAlternative_CutToItsLimit() {
    Opportunity record = deal();
    Assert.areEqual(
      'Porto',
      LOBA_AC_PlanoValor.primeiro(record, 'Account.BillingCity|Account.Name')
    );
    Assert.areEqual(
      'Cliente A',
      LOBA_AC_PlanoValor.primeiro(record, 'Account.BillingState|Account.Name'),
      'The next one when the first is blank'
    );
    Assert.areEqual(
      '4000',
      LOBA_AC_PlanoValor.primeiro(record, 'Account.BillingPostalCode:4')
    );
    Assert.areEqual(
      'Cliente A',
      LOBA_AC_PlanoValor.primeiro(record, 'Account.Name:50'),
      'A limit above the length changes nothing'
    );
    Assert.areEqual(
      'Cl',
      LOBA_AC_PlanoValor.primeiro(
        record,
        'Account.BillingState:3|Account.Name:2'
      )
    );
    Assert.areEqual(
      'Porto',
      LOBA_AC_PlanoValor.primeiro(
        record,
        ' Account.BillingCity | Account.Name '
      ),
      'Spaces around an alternative'
    );
    Assert.areEqual(
      '',
      LOBA_AC_PlanoValor.primeiro(record, 'Account.BillingState')
    );
    Assert.areEqual('', LOBA_AC_PlanoValor.primeiro(record, null));
    Assert.areEqual(
      'Porto',
      LOBA_AC_PlanoValor.primeiro(record, 'não é caminho|Account.BillingCity'),
      'A malformed alternative is skipped'
    );
    Assert.areEqual(
      'Porto',
      LOBA_AC_FiltroPlano.local(record, 'Account.BillingCity')
    );
  }

  @IsTest
  static void shouldReadThePathsOfAnExpression_AndRefuseMalformedOnes() {
    Assert.areEqual(
      new List<String>{ 'Account.BillingCity', 'Account.Name' },
      LOBA_AC_PlanoValor.caminhosDe('Account.BillingCity:6|Account.Name')
    );
    Assert.areEqual(
      new List<String>{ 'Name' },
      LOBA_AC_PlanoValor.caminhosDe(' Name ')
    );
    List<String> bad = new List<String>{
      'a b',
      'Name:0',
      'Name:x',
      'Name:99999999999',
      '|Name',
      '',
      '1Name',
      'Name\' OR Id != null',
      'Name FROM Account',
      null
    };
    Integer refused = 0;
    for (String expression : bad) {
      try {
        LOBA_AC_PlanoValor.caminhosDe(expression);
      } catch (LOBA_AC_PlanoCaminho.FonteException e) {
        refused++;
      }
    }
    Assert.areEqual(
      bad.size(),
      refused,
      'Every malformed expression is refused'
    );
  }

  @IsTest
  static void shouldCutATextToTwoHundredAndFiftyFiveCharacters() {
    Assert.areEqual('', LOBA_AC_PlanoValor.cortar(null));
    Assert.areEqual('abc', LOBA_AC_PlanoValor.cortar('  abc  '));
    Assert.areEqual(255, LOBA_AC_PlanoValor.cortar('a'.repeat(255)).length());
    Assert.areEqual(255, LOBA_AC_PlanoValor.cortar('a'.repeat(300)).length());
    Assert.areEqual(
      254,
      LOBA_AC_PlanoValor.cortar('a'.repeat(254) + ' ' + 'b'.repeat(10))
        .length(),
      'Trimmed after the cut'
    );
  }

  @IsTest
  static void shouldFillATemplate_FromTheFirstNonBlankAlternativeOfEachPlaceholder() {
    Opportunity record = deal();
    Assert.areEqual(
      'Visita · Cliente A',
      LOBA_AC_FiltroPlano.preencher('Visita · {Account.Name}', record)
    );
    Assert.areEqual(
      'Fecha a 09/12 (Porto)',
      LOBA_AC_FiltroPlano.preencher(
        'Fecha a {CloseDate} ({Account.BillingCity})',
        record
      ),
      'Two placeholders, a date'
    );
    Assert.areEqual(
      'Cliente A',
      LOBA_AC_FiltroPlano.preencher(
        '{Account.BillingState|Account.Name}',
        record
      ),
      'Alternatives'
    );
    Assert.areEqual(
      'CP 4000',
      LOBA_AC_FiltroPlano.preencher('CP {Account.BillingPostalCode:4}', record)
    );
    Assert.areEqual(
      'Prospecting · 1500.5',
      LOBA_AC_FiltroPlano.preencher('{StageName} · {Amount}', record),
      'Picklist and number'
    );
    Assert.areEqual(
      'Visita',
      LOBA_AC_FiltroPlano.preencher('Visita {Account.BillingState}', record),
      'A blank placeholder renders as nothing, the result is trimmed'
    );
    Assert.areEqual(
      '',
      LOBA_AC_FiltroPlano.preencher('{Account.BillingState}', record),
      'Blank: the caller falls back to the row label'
    );
    Assert.areEqual('', LOBA_AC_FiltroPlano.preencher(null, record));
    Assert.areEqual('', LOBA_AC_FiltroPlano.preencher('   ', record));
    Assert.areEqual(
      'Sem chavetas e {aberta',
      LOBA_AC_FiltroPlano.preencher('Sem chavetas e {aberta', record),
      'An unclosed brace is text'
    );
  }

  @IsTest
  static void shouldCutAFilledTemplateToTwoHundredAndFiftyFiveCharacters() {
    Opportunity record = deal();
    record.Name = 'n'.repeat(120);
    String text = LOBA_AC_FiltroPlano.preencher('{Name} {Name} {Name}', record);
    Assert.areEqual(255, text.length(), 'Cut at 255');
    Assert.isTrue(text.startsWith('n'.repeat(120) + ' '), 'Its beginning kept');
    Assert.areEqual(
      255,
      LOBA_AC_FiltroPlano.preencher('x'.repeat(400), record).length(),
      'A long literal too'
    );
  }
}
