/**
 * Tests for "LOBA PR Listar propostas": the status words against the org's own picklist (tested here on a status list
 * the test supplies, so no org's labels are assumed), the text with each status's count and total, the expired flag, and
 * the action on stored proposals.
 */
@IsTest
private class LOBA_PR_ConsultarPropostasTest {
  private static final Datetime NOW = Datetime.now();
  private static final Date TODAY = Date.newInstance(2026, 11, 24);

  /** Statuses as an org that labels them in Portuguese might (API values English). */
  private static List<LOBA_PR_ConsultarPropostas.Estado> statuses() {
    return new List<LOBA_PR_ConsultarPropostas.Estado>{
      new LOBA_PR_ConsultarPropostas.Estado('Draft', 'Rascunho'),
      new LOBA_PR_ConsultarPropostas.Estado('In Review', 'Em Aprovação'),
      new LOBA_PR_ConsultarPropostas.Estado('Rejected', 'Não Aprovada'),
      new LOBA_PR_ConsultarPropostas.Estado('Presented', 'Apresentada'),
      new LOBA_PR_ConsultarPropostas.Estado('Accepted', 'Aceite'),
      new LOBA_PR_ConsultarPropostas.Estado('Denied', 'Recusada')
    };
  }

  private static Set<String> named(String text) {
    return LOBA_PR_ConsultarPropostas.statusesOf(text, statuses());
  }

  private static Quote proposal(
    Id id,
    String quoteNumber,
    String status,
    Decimal total,
    Date expires
  ) {
    return LOBA_PR_TestData.quote(
      id,
      quoteNumber,
      status,
      total,
      NOW,
      expires,
      LOBA_PR_TestData.DEAL_ONE,
      'Beira Transportes',
      false,
      null,
      'Beira SA'
    );
  }

  @IsTest
  static void shouldMatchStatusWordsWithoutAccentsAgainstTheOrgsLabels() {
    Assert.areEqual(
      new Set<String>{ 'In Review' },
      named('as propostas em aprovação'),
      'Label'
    );
    Assert.areEqual(
      new Set<String>{ 'In Review' },
      named('EM APROVACAO'),
      'No accents, any case'
    );
    Assert.areEqual(
      new Set<String>{ 'Accepted' },
      named('aceites'),
      'Plural of a label'
    );
    Assert.areEqual(
      new Set<String>{ 'Presented' },
      named('quantas apresentadas tenho?'),
      'Inside a sentence'
    );
    Assert.areEqual(new Set<String>{ 'Denied' }, named('recusadas'), 'Denied');
    Assert.areEqual(
      new Set<String>{ 'Presented' },
      named('presented'),
      'The API value'
    );
    Assert.areEqual(
      new Set<String>{ 'In Review' },
      named('in review'),
      'The API value with a space'
    );
  }

  @IsTest
  static void shouldKeepALongerLabelFromBeingTakenForAShorterOne() {
    List<LOBA_PR_ConsultarPropostas.Estado> withApproved = statuses();
    withApproved.add(
      new LOBA_PR_ConsultarPropostas.Estado('Approved', 'Aprovada')
    );

    Set<String> notApproved = LOBA_PR_ConsultarPropostas.statusesOf(
      'não aprovadas',
      withApproved
    );
    Set<String> approved = LOBA_PR_ConsultarPropostas.statusesOf(
      'aprovadas',
      withApproved
    );

    Assert.areEqual(
      new Set<String>{ 'Rejected' },
      notApproved,
      '«Não Aprovada» is not «Aprovada»'
    );
    Assert.areEqual(
      new Set<String>{ 'Approved' },
      approved,
      '«Aprovada» alone'
    );
  }

  @IsTest
  static void shouldNameSeveralStatuses_AndAllWhenNoneIsSaid() {
    Assert.areEqual(
      new Set<String>{ 'Accepted', 'Denied' },
      named('aceites e recusadas'),
      'Two statuses'
    );
    Assert.isTrue(named('').isEmpty(), 'Blank is all');
    Assert.isTrue(named(null).isEmpty(), 'Null is all');
    Assert.isTrue(named('todas').isEmpty(), 'Todas is all');
    Assert.isTrue(
      named('As minhas propostas').isEmpty(),
      'My proposals is all'
    );
  }

  @IsTest
  static void shouldNotGuess_WhenTheWordsFitNoStatusOrTwo() {
    Assert.isNull(named('arquivadas'), 'Unknown');
    Assert.isNull(
      named('por aprovar'),
      'A stem that fits «Em Aprovação» and «Não Aprovada»'
    );
  }

  @IsTest
  static void shouldFindTheStatusByAStem_WhenOnlyOneFits() {
    List<LOBA_PR_ConsultarPropostas.Estado> few = new List<LOBA_PR_ConsultarPropostas.Estado>{
      new LOBA_PR_ConsultarPropostas.Estado('Draft', 'Rascunho'),
      new LOBA_PR_ConsultarPropostas.Estado('In Review', 'Em Aprovação')
    };

    Assert.areEqual(
      new Set<String>{ 'In Review' },
      LOBA_PR_ConsultarPropostas.statusesOf('por aprovar', few),
      'Aprovar finds Aprovação'
    );
  }

  @IsTest
  static void shouldListTheOrgsStatusesInTheError() {
    String error = LOBA_PR_ConsultarPropostas.unknownStatus(statuses());

    Assert.areEqual(
      'Não conheço esse estado. Diz Rascunho, Em Aprovação, Não Aprovada, Apresentada, Aceite ou Recusada, ou nenhum para todas.',
      error,
      'The org\'s own labels'
    );
    Assert.isTrue(
      LOBA_PR_ConsultarPropostas.unknownStatus(
          new List<LOBA_PR_ConsultarPropostas.Estado>()
        )
        .startsWith('Não conheço'),
      'No statuses at all'
    );
  }

  @IsTest
  static void shouldKeepTheLimitBetweenOneAndFifty() {
    Assert.areEqual(10, LOBA_PR_ConsultarPropostas.limitOf(null), 'Default');
    Assert.areEqual(
      10,
      LOBA_PR_ConsultarPropostas.limitOf(0),
      'Zero is the default'
    );
    Assert.areEqual(3, LOBA_PR_ConsultarPropostas.limitOf(3), 'Asked');
    Assert.areEqual(50, LOBA_PR_ConsultarPropostas.limitOf(500), 'Capped');
  }

  @IsTest
  static void shouldSayCountAndTotalPerStatus_AndFlagWhatExpired() {
    Quote review = proposal(
      LOBA_PR_TestData.QUOTE_ONE,
      '00000017',
      'In Review',
      216000,
      TODAY.addDays(-20)
    );
    Quote accepted = proposal(
      LOBA_PR_TestData.QUOTE_TWO,
      '00000018',
      'Accepted',
      268373,
      TODAY.addDays(-20)
    );
    Quote presented = proposal(
      LOBA_PR_TestData.QUOTE_TWO,
      '00000019',
      'Presented',
      100000,
      TODAY.addDays(10)
    );
    List<Quote> all = new List<Quote>{ review, accepted, presented };

    String everything = LOBA_PR_ConsultarPropostas.text(
      all,
      all,
      new Set<String>(),
      statuses(),
      false,
      10,
      TODAY
    );
    String onlyReview = LOBA_PR_ConsultarPropostas.text(
      new List<Quote>{ review },
      all,
      new Set<String>{ 'In Review' },
      statuses(),
      false,
      10,
      TODAY
    );

    Assert.isTrue(everything.startsWith('3 propostas, por valor:'), everything);
    Assert.isTrue(
      everything.contains(
        'Por estado: Em Aprovação 1 · 216 000 €; Apresentada 1 · 100 000 €; Aceite 1 · 268 373 €'
      ),
      everything
    );
    Assert.isTrue(everything.contains('Valor total 584 373 €'), everything);
    Assert.isTrue(
      everything.contains(
        'Proposta nº 00000017 · Beira Transportes · Beira SA · estado ' +
          LOBA_AC_PicklistLabels.labelOf(Quote.Status, 'In Review') +
          ' · 216 000 €'
      ),
      everything
    );
    Assert.isTrue(
      everything.contains(
        'validade terminou em ' +
        LOBA_AC_OpportunityContextFormatter.formatDate(TODAY.addDays(-20))
      ),
      'The expired proposal is flagged, not hidden: ' + everything
    );
    Assert.isTrue(
      everything.contains('o cliente sem responder: 1'),
      'Only the unanswered one counts: ' + everything
    );
    Assert.isTrue(
      onlyReview.startsWith('1 proposta no estado Em Aprovação, por valor:'),
      onlyReview
    );
    Assert.isTrue(
      onlyReview.contains('Por estado:'),
      'The per-status line covers every proposal: ' + onlyReview
    );
  }

  @IsTest
  static void shouldCutTheLinesAtTheLimit_AndSayNoneWhenEmpty() {
    Quote one = proposal(
      LOBA_PR_TestData.QUOTE_ONE,
      '00000001',
      'Draft',
      3,
      null
    );
    Quote two = proposal(
      LOBA_PR_TestData.QUOTE_TWO,
      '00000002',
      'Draft',
      2,
      null
    );
    List<Quote> all = new List<Quote>{ one, two };

    String cut = LOBA_PR_ConsultarPropostas.text(
      all,
      all,
      new Set<String>(),
      statuses(),
      true,
      1,
      TODAY
    );
    String none = LOBA_PR_ConsultarPropostas.text(
      new List<Quote>(),
      new List<Quote>(),
      new Set<String>{ 'Denied' },
      statuses(),
      false,
      10,
      TODAY
    );

    Assert.isTrue(cut.contains('… e mais 1'), cut);
    Assert.isTrue(cut.contains('2 propostas da equipa'), cut);
    Assert.areEqual(
      'Nenhuma proposta no estado Recusada.',
      none,
      'Nothing listed'
    );
  }

  @IsTest
  static void shouldReadTheOrgsStatusPicklist() {
    Assert.isFalse(
      LOBA_PR_ConsultarPropostas.orgStatuses().isEmpty(),
      'Quote.Status has values'
    );
  }

  // ─── The action ──────────────────────────────────────────────────────

  private static LOBA_PR_ConsultarPropostas.Response runList(
    String status,
    Integer maximum
  ) {
    LOBA_PR_ConsultarPropostas.Request request = new LOBA_PR_ConsultarPropostas.Request();
    request.estado = status;
    request.limite = maximum;
    return LOBA_PR_ConsultarPropostas.listar(
      new List<LOBA_PR_ConsultarPropostas.Request>{ request }
    )[0];
  }

  @IsTest
  static void shouldListNothing_WhenTheUserHasNoProposals() {
    // A rep's answer: the install of the base gives the team view to administrators, and the test may run as one.
    LOBA_AC_Equipa.teamViewForTests = false;
    LOBA_PR_ConsultarPropostas.Response response = runList('', null);

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(0, response.total, response.lista);
    Assert.areEqual('Nenhuma proposta.', response.lista, 'Nothing to list');
    Assert.isTrue(response.registos.isEmpty(), 'No cards');
  }

  @IsTest
  static void shouldRefuseAnUnknownStatus_WithTheOrgsLabels() {
    LOBA_PR_ConsultarPropostas.Response response = runList('arquivadas', null);

    Assert.isFalse(response.sucesso, 'Unknown status');
    Assert.isTrue(
      response.erro.startsWith('Não conheço esse estado. Diz '),
      response.erro
    );
  }

  @IsTest
  static void shouldListTheUsersProposals_WithCardsAndTotals() {
    Opportunity deal = LOBA_AC_TestData.createDealWithDecisionMaker();
    LOBA_PR_TestData.createQuote(deal.Id, 'Primeira');
    Quote second = LOBA_PR_TestData.createQuote(deal.Id, 'Segunda');
    LOBA_PR_TestData.createLine(second.Id, 'Produto Teste', 2, 500);

    LOBA_PR_ConsultarPropostas.Response all = runList('', 5);
    String firstStatus = [SELECT Status FROM Quote LIMIT 1].Status;
    LOBA_PR_ConsultarPropostas.Response ofStatus = runList(
      LOBA_AC_PicklistLabels.labelOf(Quote.Status, firstStatus),
      null
    );

    Assert.isTrue(all.sucesso, 'Erro: ' + all.erro);
    Assert.areEqual(2, all.total, all.lista);
    Assert.areEqual(2, all.registos.size(), 'Both as cards');
    Assert.areEqual(
      second.Id,
      all.registos[0].Id,
      'The biggest first: ' + all.lista
    );
    Assert.isTrue(all.lista.contains('Por estado:'), all.lista);
    Assert.isTrue(ofStatus.sucesso, 'Erro: ' + ofStatus.erro);
    Assert.areEqual(
      2,
      ofStatus.total,
      'Both have that status: ' + ofStatus.lista
    );
  }

  @IsTest
  static void shouldReadTheCreationDayInLisbon() {
    // 23:30 GMT in July is already the next day in Lisbon (UTC+1), the configured zone.
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.TIME_ZONE, 'Europe/Lisbon');
    Date day = LOBA_PR_ConsultarPropostas.createdDay(
      Datetime.newInstanceGmt(2026, 7, 1, 23, 30, 0)
    );
    Assert.areEqual(Date.newInstance(2026, 7, 2), day, 'Lisbon day');
    Assert.isNull(
      LOBA_PR_ConsultarPropostas.createdDay(null),
      'No date, no day'
    );
  }
}
