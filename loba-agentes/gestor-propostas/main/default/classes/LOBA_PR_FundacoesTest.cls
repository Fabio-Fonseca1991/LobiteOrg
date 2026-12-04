/**
 * Integration test of the Step 1 foundations: the five classes agree with each other. A user's words become typed
 * values (LOBA_PR_CamposEscrita), travel in a token (LOBA_PR_Pedido), are put on a record, rehearsed
 * (LOBA_PR_Ensaio) and refused in the org's own sentence (LOBA_PR_Erros), with the fields named through LOBA_AC_Config.
 */
@IsTest
private class LOBA_PR_FundacoesTest {
  private static Quote newQuote() {
    Account client = LOBA_PR_TestData.createAccount('Cliente Fundações');
    Opportunity deal = LOBA_PR_TestData.createDeal(
      client.Id,
      'Negócio Fundações'
    );
    return LOBA_PR_TestData.createQuote(deal.Id, 'Proposta Fundações');
  }

  private static String labelOf(String fieldName) {
    return Schema.SObjectType.Quote.fields.getMap()
      .get(fieldName)
      .getDescribe()
      .getLabel();
  }

  @IsTest
  static void shouldCarryWordsThroughTokenRehearsalAndSave_WhenAllFiveClassesAreUsedTogether() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_CONDITION_FIELDS,
      'Description;ExpirationDate'
    );
    Quote quote = newQuote();
    Quote seen = [
      SELECT Id, SystemModstamp
      FROM Quote
      WHERE Id = :quote.Id
    ];

    // The user's words become typed values.
    String words =
      labelOf('Description') +
      ': Entrega em duas fases; ' +
      labelOf('ExpirationDate') +
      ': 31/12/2030';
    LOBA_PR_CamposEscrita.Result read = LOBA_PR_CamposEscrita.parse(
      'Quote',
      LOBA_AC_Config.QUOTE_CONDITION_FIELDS,
      words,
      false
    );
    Assert.isTrue(read.ok(), 'The words should be read: ' + read.errorText());
    Assert.areEqual(2, read.values.size());
    Assert.areEqual(
      Date.newInstance(2030, 12, 31),
      read.values.get('ExpirationDate')
    );

    // They travel in a token and come back as they were.
    String token = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.ALTERAR,
      seen.Id,
      seen.SystemModstamp,
      LOBA_PR_CamposEscrita.toPayload(read.values)
    );
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(token);
    Assert.isTrue(parts.ok(), 'The token should be read: ' + parts.erro);
    Assert.isNull(LOBA_PR_Pedido.check(parts, LOBA_PR_Pedido.ALTERAR));
    LOBA_PR_CamposEscrita.Result back = LOBA_PR_CamposEscrita.fromPayload(
      'Quote',
      parts.carga
    );
    Assert.isTrue(back.ok(), 'The payload should be read: ' + back.errorText());
    Assert.areEqual(
      Date.newInstance(2030, 12, 31),
      back.values.get('ExpirationDate')
    );

    // They are applied to the record and rehearsed: the values show, nothing is saved.
    Quote change = new Quote(Id = parts.registo);
    LOBA_PR_CamposEscrita.apply(change, back.values);
    LOBA_PR_Ensaio.Resultado trial = LOBA_PR_Ensaio.run(
      new List<SObject>{ change },
      new List<String>{ 'Description', 'ExpirationDate' }
    );
    Assert.isFalse(
      trial.refused,
      'The rehearsal should work: ' + trial.message
    );
    Assert.areEqual(
      'Entrega em duas fases',
      trial.values.get(quote.Id).get('Description')
    );
    Quote stored = [
      SELECT Description, ExpirationDate
      FROM Quote
      WHERE Id = :quote.Id
    ];
    Assert.isNull(stored.Description, 'The rehearsal must save nothing.');
    Assert.areNotEqual(
      Date.newInstance(2030, 12, 31),
      stored.ExpirationDate,
      'The rehearsal must save nothing.'
    );

    // The real save takes what the token said.
    Quote real = new Quote(Id = parts.registo);
    LOBA_PR_CamposEscrita.apply(real, back.values);
    update as user real;
    stored = [
      SELECT Description, ExpirationDate
      FROM Quote
      WHERE Id = :quote.Id
    ];
    Assert.areEqual('Entrega em duas fases', stored.Description);
    Assert.areEqual(Date.newInstance(2030, 12, 31), stored.ExpirationDate);
  }

  @IsTest
  static void shouldRefuseTheTokenInTheErrorsSentence_WhenTheRecordChangedAfterThePreview() {
    Quote quote = newQuote();
    Datetime stale = Datetime.now().addDays(-1);
    String token = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.ALTERAR,
      quote.Id,
      stale,
      new Map<String, Object>{ 'Description' => 'x' }
    );
    String refusal = LOBA_PR_Pedido.check(
      LOBA_PR_Pedido.parse(token),
      LOBA_PR_Pedido.ALTERAR
    );
    Assert.areEqual(LOBA_PR_Pedido.ERROR_CHANGED, refusal);
  }

  @IsTest
  static void shouldReportTheOrgsSentence_WhenTheRehearsedUpdateIsRefused() {
    Quote quote = newQuote();
    // A required field emptied: the platform refuses, and the rehearsal words it through LOBA_PR_Erros.
    Quote change = new Quote(Id = quote.Id, Name = null);
    LOBA_PR_Ensaio.Resultado trial = LOBA_PR_Ensaio.run(
      new List<SObject>{ change },
      new List<String>{ 'Name' }
    );
    Assert.isTrue(trial.refused);
    Assert.isTrue(String.isNotBlank(trial.message));
    Assert.isFalse(
      trial.message.contains('First exception on row'),
      'The platform wrapping should be gone: ' + trial.message
    );
    Assert.areEqual(
      'Proposta Fundações',
      [SELECT Name FROM Quote WHERE Id = :quote.Id].Name
    );
  }

  @IsTest
  static void shouldFollowTheConfiguredFields_WhenTheListChangesAndRefuseTheRest() {
    Quote quote = newQuote();
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_CONDITION_FIELDS,
      'ExpirationDate'
    );
    LOBA_PR_CamposEscrita.Result read = LOBA_PR_CamposEscrita.parse(
      'Quote',
      LOBA_AC_Config.QUOTE_CONDITION_FIELDS,
      labelOf('Description') + ': fora da lista',
      false
    );
    Assert.isFalse(
      read.ok(),
      'A field off the configured list must be refused.'
    );
    Assert.isTrue(String.isNotBlank(read.errorText()));
    Assert.isNotNull(quote.Id);
  }
}
