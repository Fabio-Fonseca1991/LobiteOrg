/**
 * Tests for LOBA_PR_Pedido: the token round trip, the refusals of a missing, cut or tampered token, and the checks of
 * kind, person and the state seen.
 */
@IsTest
private class LOBA_PR_PedidoTest {
  private static final Datetime STAMP = Datetime.newInstance(
    2026,
    11,
    20,
    10,
    30,
    15
  );

  private static Map<String, Object> payload() {
    return new Map<String, Object>{
      'texto' => 'Entrega: 15 de dezembro',
      'quantidade' => 3,
      'preco' => 1200.5,
      'ativo' => true,
      'linhas' => new List<Object>{ 'a', 'b' }
    };
  }

  @IsTest
  static void shouldGiveBackEveryPartWhenTheTokenIsParsed() {
    Account client = LOBA_PR_TestData.createAccount('Cliente Pedido');
    String token = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.CRIAR,
      client.Id,
      STAMP,
      UserInfo.getUserId(),
      payload(),
      'linha-1'
    );

    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(token);

    Assert.isTrue(parts.ok(), 'No refusal: ' + parts.erro);
    Assert.areEqual(LOBA_PR_Pedido.CRIAR, parts.acao, 'Kind');
    Assert.areEqual(client.Id, parts.registo, 'Record');
    Assert.areEqual(STAMP, parts.visto, 'Stamp seen');
    Assert.areEqual(UserInfo.getUserId(), parts.utilizador, 'User');
    Assert.areEqual('linha-1', parts.visto2, 'Second seen value');
    Assert.areEqual(
      'Entrega: 15 de dezembro',
      parts.carga.get('texto'),
      'Text'
    );
    Assert.areEqual(
      3,
      Integer.valueOf(parts.carga.get('quantidade')),
      'Number'
    );
    Assert.areEqual(1200.5, (Decimal) parts.carga.get('preco'), 'Decimal');
    Assert.areEqual(true, parts.carga.get('ativo'), 'Boolean');
    Assert.areEqual(
      2,
      ((List<Object>) parts.carga.get('linhas')).size(),
      'List'
    );
  }

  @IsTest
  static void shouldUseTheCurrentUserWhenTheShortBuildIsUsed() {
    String token = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.ALTERAR,
      null,
      null,
      null
    );

    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(token);

    Assert.isTrue(parts.ok(), 'Parsed: ' + parts.erro);
    Assert.areEqual(UserInfo.getUserId(), parts.utilizador, 'Current user');
    Assert.isNull(parts.registo, 'No record');
    Assert.isNull(parts.visto, 'No stamp');
    Assert.isTrue(parts.carga.isEmpty(), 'Empty payload');
  }

  @IsTest
  static void shouldBeCompactAndOpaque() {
    String token = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.NEGOCIO,
      null,
      STAMP,
      null
    );

    Assert.isFalse(token.contains('{'), 'Not readable JSON');
    Assert.isFalse(
      token.contains('+') || token.contains('/') || token.contains('='),
      'Safe characters'
    );
    Assert.isTrue(token.length() < 400, 'Short: ' + token.length());
  }

  @IsTest
  static void shouldRefuseABlankToken() {
    Assert.areEqual(
      LOBA_PR_Pedido.ERROR_NONE,
      LOBA_PR_Pedido.parse(null).erro,
      'Null'
    );
    Assert.areEqual(
      LOBA_PR_Pedido.ERROR_NONE,
      LOBA_PR_Pedido.parse('').erro,
      'Empty'
    );
    Assert.areEqual(
      LOBA_PR_Pedido.ERROR_NONE,
      LOBA_PR_Pedido.parse('  ').erro,
      'Blank'
    );
    Assert.isFalse(LOBA_PR_Pedido.parse(null).ok(), 'Not ok');
  }

  @IsTest
  static void shouldRefuseACutOrTamperedToken() {
    String token = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.CRIAR,
      null,
      STAMP,
      null
    );
    Integer dot = token.indexOf('.');
    String tampered = 'A' + token.substring(1);
    if (tampered == token) {
      tampered = 'B' + token.substring(1);
    }

    Assert.areEqual(
      LOBA_PR_Pedido.ERROR_BROKEN,
      LOBA_PR_Pedido.parse(token.substring(0, token.length() - 5)).erro,
      'Cut at the end'
    );
    Assert.areEqual(
      LOBA_PR_Pedido.ERROR_BROKEN,
      LOBA_PR_Pedido.parse(token.substring(0, dot)).erro,
      'Without the digest'
    );
    Assert.areEqual(
      LOBA_PR_Pedido.ERROR_BROKEN,
      LOBA_PR_Pedido.parse(tampered).erro,
      'Changed body'
    );
    Assert.areEqual(
      LOBA_PR_Pedido.ERROR_BROKEN,
      LOBA_PR_Pedido.parse('qualquer coisa que o modelo inventou').erro,
      'Invented'
    );
  }

  @IsTest
  static void shouldRefuseAnUnknownKindWhenBuilding() {
    try {
      LOBA_PR_Pedido.build('inventado', null, null, null);
      Assert.fail('An unknown kind must not build');
    } catch (IllegalArgumentException e) {
      Assert.isTrue(e.getMessage().contains('inventado'), 'Names the kind');
    }
  }

  @IsTest
  static void shouldAcceptATokenForThisKindAndThisUserWithTheSameStamp() {
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(
      LOBA_PR_Pedido.build(LOBA_PR_Pedido.ESTADO, null, STAMP, null)
    );

    Assert.isNull(
      LOBA_PR_Pedido.check(
        parts,
        LOBA_PR_Pedido.ESTADO,
        UserInfo.getUserId(),
        STAMP
      ),
      'Valid'
    );
  }

  @IsTest
  static void shouldRefuseAnotherKind() {
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(
      LOBA_PR_Pedido.build(LOBA_PR_Pedido.ESTADO, null, STAMP, null)
    );

    Assert.areEqual(
      LOBA_PR_Pedido.ERROR_OTHER_KIND,
      LOBA_PR_Pedido.check(
        parts,
        LOBA_PR_Pedido.VIATURA,
        UserInfo.getUserId(),
        STAMP
      ),
      'Other kind'
    );
  }

  @IsTest
  static void shouldRefuseAnotherPersonsPreview() {
    User other = LOBA_AC_TestData.createUser('Standard User', null);
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(
      LOBA_PR_Pedido.build(
        LOBA_PR_Pedido.DECISAO,
        null,
        STAMP,
        other.Id,
        new Map<String, Object>(),
        null
      )
    );

    Assert.areEqual(
      LOBA_PR_Pedido.ERROR_OTHER_USER,
      LOBA_PR_Pedido.check(
        parts,
        LOBA_PR_Pedido.DECISAO,
        UserInfo.getUserId(),
        STAMP
      ),
      'Another user'
    );
  }

  @IsTest
  static void shouldRefuseWhenTheRecordChangedSincePreview() {
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(
      LOBA_PR_Pedido.build(LOBA_PR_Pedido.ALTERAR, null, STAMP, null)
    );

    Assert.areEqual(
      LOBA_PR_Pedido.ERROR_CHANGED,
      LOBA_PR_Pedido.check(
        parts,
        LOBA_PR_Pedido.ALTERAR,
        UserInfo.getUserId(),
        STAMP.addSeconds(1)
      ),
      'Changed'
    );
    Assert.areEqual(
      LOBA_PR_Pedido.ERROR_CHANGED,
      LOBA_PR_Pedido.check(
        parts,
        LOBA_PR_Pedido.ALTERAR,
        UserInfo.getUserId(),
        null
      ),
      'No state now'
    );
  }

  @IsTest
  static void shouldRefuseARefusedTokenWithItsOwnReason() {
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse('');

    Assert.areEqual(
      LOBA_PR_Pedido.ERROR_NONE,
      LOBA_PR_Pedido.check(
        parts,
        LOBA_PR_Pedido.CRIAR,
        UserInfo.getUserId(),
        STAMP
      ),
      'The parse refusal comes through'
    );
  }

  @IsTest
  static void shouldReadTheCurrentStampOfTheRecordWhenCheckingByRecord() {
    Account client = LOBA_PR_TestData.createAccount('Cliente Estado');
    Datetime now = [SELECT SystemModstamp FROM Account WHERE Id = :client.Id]
    .SystemModstamp;
    LOBA_PR_Pedido.Partes same = LOBA_PR_Pedido.parse(
      LOBA_PR_Pedido.build(LOBA_PR_Pedido.ALTERAR, client.Id, now, null)
    );
    LOBA_PR_Pedido.Partes older = LOBA_PR_Pedido.parse(
      LOBA_PR_Pedido.build(
        LOBA_PR_Pedido.ALTERAR,
        client.Id,
        now.addMinutes(-5),
        null
      )
    );

    Assert.isNull(
      LOBA_PR_Pedido.check(same, LOBA_PR_Pedido.ALTERAR),
      'Same stamp'
    );
    Assert.areEqual(
      LOBA_PR_Pedido.ERROR_CHANGED,
      LOBA_PR_Pedido.check(older, LOBA_PR_Pedido.ALTERAR),
      'Stamp differs'
    );
  }

  @IsTest
  static void shouldRefuseWhenTheRecordIsGoneOrNotVisible() {
    Account client = LOBA_PR_TestData.createAccount('Cliente Apagado');
    String token = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.ALTERAR,
      client.Id,
      STAMP,
      null
    );
    delete client;

    Assert.areEqual(
      LOBA_PR_Pedido.ERROR_CHANGED,
      LOBA_PR_Pedido.check(LOBA_PR_Pedido.parse(token), LOBA_PR_Pedido.ALTERAR),
      'Gone'
    );
  }

  @IsTest
  static void shouldRefuseInsteadOfThrowingWhenTheRecordsTypeCannotBeRead() {
    // 008 is a history object without SystemModstamp; 999 is no object at all.
    for (
      String fake : new List<String>{
        '008000000000001AAA',
        '999000000000001AAA'
      }
    ) {
      LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(
        LOBA_PR_Pedido.build(
          LOBA_PR_Pedido.ALTERAR,
          Id.valueOf(fake),
          STAMP,
          null
        )
      );

      Assert.areEqual(
        LOBA_PR_Pedido.ERROR_CHANGED,
        LOBA_PR_Pedido.check(parts, LOBA_PR_Pedido.ALTERAR),
        'A record that cannot be read counts as changed: ' + fake
      );
    }
  }

  @IsTest
  static void shouldCompareKindAndDigestExactly() {
    String token = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.CRIAR,
      null,
      STAMP,
      null
    );
    Integer dot = token.indexOf('.');
    String shouted =
      token.substring(0, dot + 1) + token.substring(dot + 1).toUpperCase();
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(token);

    Assert.areEqual(
      LOBA_PR_Pedido.ERROR_OTHER_KIND,
      LOBA_PR_Pedido.check(parts, 'CRIAR', UserInfo.getUserId(), STAMP),
      'A kind in capitals is another kind'
    );
    Assert.areEqual(
      LOBA_PR_Pedido.ERROR_BROKEN,
      LOBA_PR_Pedido.parse(shouted).erro,
      'A digest in capitals was edited'
    );
  }

  @IsTest
  static void shouldReadATokenTheModelWrappedInQuotesOrBackticks() {
    String token = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.CRIAR,
      null,
      STAMP,
      payload()
    );

    Assert.isTrue(LOBA_PR_Pedido.parse('`' + token + '`').ok(), 'Backticks');
    Assert.isTrue(
      LOBA_PR_Pedido.parse('"' + token + '"\n').ok(),
      'Quotes and a line break'
    );
    Assert.isTrue(
      LOBA_PR_Pedido.parse('\'' + token + '\'').ok(),
      'Single quotes'
    );
  }

  @IsTest
  static void shouldRefuseHostileTokens() {
    for (
      String hostile : new List<String>{
        '.',
        '..',
        'a.b.c',
        '.0123456789abcdef',
        'e30.0123456789abcdef',
        '!!!!.0123456789abcdef',
        'eyJhIjoiY3JpYXIifQ',
        'ção.ção'
      }
    ) {
      Assert.areEqual(
        LOBA_PR_Pedido.ERROR_BROKEN,
        LOBA_PR_Pedido.parse(hostile).erro,
        'Hostile: ' + hostile
      );
    }
  }

  @IsTest
  static void shouldKeepNullsAndNestedValuesInThePayload() {
    Map<String, Object> deep = new Map<String, Object>{
      'nulo' => null,
      'mapa' => new Map<String, Object>{ 'x' => new List<Object>{ 1, null } },
      'acentos' => 'Pré-visualização «ok»'
    };

    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(
      LOBA_PR_Pedido.build(LOBA_PR_Pedido.ALTERAR, null, null, deep)
    );

    Assert.isTrue(parts.ok(), 'Parsed: ' + parts.erro);
    Assert.isTrue(parts.carga.containsKey('nulo'), 'A null value stays a key');
    Assert.areEqual(
      'Pré-visualização «ok»',
      parts.carga.get('acentos'),
      'Accents'
    );
    Assert.areEqual(
      2,
      ((List<Object>) ((Map<String, Object>) parts.carga.get('mapa')).get('x'))
        .size(),
      'Nested'
    );
  }

  @IsTest
  static void shouldSkipTheStampWhenNoneWasSeen() {
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(
      LOBA_PR_Pedido.build(LOBA_PR_Pedido.CRIAR, null, null, null)
    );

    Assert.isNull(
      LOBA_PR_Pedido.check(parts, LOBA_PR_Pedido.CRIAR),
      'Nothing to compare'
    );
  }

  @IsTest
  static void shouldBuildParseAndCheckTheDeleteKind() {
    Task item = new Task(Subject = 'Ligar ao cliente');
    insert item;
    String token = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.APAGAR,
      item.Id,
      null,
      new Map<String, Object>{ 'tipo' => 'tarefa' }
    );

    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(token);

    Assert.isTrue(parts.ok(), 'No refusal: ' + parts.erro);
    Assert.areEqual('apagar', LOBA_PR_Pedido.APAGAR, 'Kind word');
    Assert.areEqual(LOBA_PR_Pedido.APAGAR, parts.acao, 'Kind');
    Assert.areEqual(item.Id, parts.registo, 'Record');
    Assert.areEqual('tarefa', parts.carga.get('tipo'), 'Payload');
    Assert.isNull(
      LOBA_PR_Pedido.check(parts, LOBA_PR_Pedido.APAGAR),
      'Valid for the delete kind'
    );
  }

  @IsTest
  static void shouldRefuseADeleteTokenForAnotherKindAndTheOtherWayRound() {
    LOBA_PR_Pedido.Partes forDelete = LOBA_PR_Pedido.parse(
      LOBA_PR_Pedido.build(LOBA_PR_Pedido.APAGAR, null, null, null)
    );
    LOBA_PR_Pedido.Partes forCreate = LOBA_PR_Pedido.parse(
      LOBA_PR_Pedido.build(LOBA_PR_Pedido.CRIAR, null, null, null)
    );

    Assert.areEqual(
      LOBA_PR_Pedido.ERROR_OTHER_KIND,
      LOBA_PR_Pedido.check(forDelete, LOBA_PR_Pedido.CRIAR),
      'A delete token does not save a creation'
    );
    Assert.areEqual(
      LOBA_PR_Pedido.ERROR_OTHER_KIND,
      LOBA_PR_Pedido.check(forCreate, LOBA_PR_Pedido.APAGAR),
      'Another kind does not delete'
    );
  }

  @IsTest
  static void shouldBuildParseAndCheckTheCancelPlanKind_AndRefuseOtherKinds() {
    String token = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.ANULAR_PLANO,
      null,
      null,
      new Map<String, Object>{ 's' => new List<String>{ '2030-W10' } }
    );

    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(token);

    Assert.isTrue(parts.ok(), 'No refusal: ' + parts.erro);
    Assert.areEqual('anularplano', LOBA_PR_Pedido.ANULAR_PLANO, 'Kind word');
    Assert.areEqual(LOBA_PR_Pedido.ANULAR_PLANO, parts.acao, 'Kind');
    Assert.isNull(
      LOBA_PR_Pedido.check(parts, LOBA_PR_Pedido.ANULAR_PLANO),
      'Valid for the cancel kind'
    );
    Assert.areEqual(
      LOBA_PR_Pedido.ERROR_OTHER_KIND,
      LOBA_PR_Pedido.check(parts, LOBA_PR_Pedido.APAGAR),
      'A cancel token does not delete one record'
    );
  }
}
