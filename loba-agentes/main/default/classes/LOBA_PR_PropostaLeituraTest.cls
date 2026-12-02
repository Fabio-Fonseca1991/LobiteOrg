/**
 * Tests for LOBA_PR_PropostaLeitura that need no stored data: which proposal is the current one of a deal, the expired
 * note and the name match (without accents, words in any order). The search on stored proposals is in
 * LOBA_PR_PropostaLeituraDadosTest, so an org whose rules refuse the test deals still runs these.
 */
@IsTest
private class LOBA_PR_PropostaLeituraTest {
  private static final Datetime NOW = Datetime.now();

  private static Quote draft(
    Id id,
    String quoteNumber,
    Datetime created,
    Id synced
  ) {
    return LOBA_PR_TestData.quote(
      id,
      quoteNumber,
      'Draft',
      1000,
      created,
      null,
      LOBA_PR_TestData.DEAL_ONE,
      'Café do Cais',
      false,
      synced,
      'Cais SA'
    );
  }

  // ─── In memory ───────────────────────────────────────────────────────

  @IsTest
  static void shouldTakeTheSyncedProposal_WhenThereIsOne() {
    Quote older = draft(
      LOBA_PR_TestData.QUOTE_ONE,
      '00000001',
      NOW.addDays(-5),
      LOBA_PR_TestData.QUOTE_ONE
    );
    Quote newer = draft(
      LOBA_PR_TestData.QUOTE_TWO,
      '00000002',
      NOW,
      LOBA_PR_TestData.QUOTE_ONE
    );

    Quote current = LOBA_PR_PropostaLeitura.current(
      new List<Quote>{ newer, older }
    );

    Assert.areEqual(
      older.Id,
      current.Id,
      'The synced one wins over a newer one'
    );
  }

  @IsTest
  static void shouldTakeTheMostRecentProposal_WhenNoneIsSynced() {
    Quote older = draft(
      LOBA_PR_TestData.QUOTE_ONE,
      '00000001',
      NOW.addDays(-5),
      null
    );
    Quote newer = draft(LOBA_PR_TestData.QUOTE_TWO, '00000002', NOW, null);

    Assert.areEqual(
      newer.Id,
      LOBA_PR_PropostaLeitura.current(new List<Quote>{ older, newer }).Id,
      'The newest, whatever the order'
    );
    Assert.isNull(LOBA_PR_PropostaLeitura.current(null), 'No proposals');
  }

  @IsTest
  static void shouldFlagAnExpiredProposal_OnlyWhileTheClientHasNotAnswered() {
    Date today = Date.newInstance(2026, 11, 24);
    Date passed = Date.newInstance(2026, 11, 4);
    Id deal = LOBA_PR_TestData.DEAL_ONE;
    Quote open = LOBA_PR_TestData.quote(
      LOBA_PR_TestData.QUOTE_ONE,
      '1',
      'Presented',
      1,
      NOW,
      passed,
      deal,
      'N',
      false,
      null,
      'C'
    );
    Quote accepted = LOBA_PR_TestData.quote(
      LOBA_PR_TestData.QUOTE_ONE,
      '1',
      'Accepted',
      1,
      NOW,
      passed,
      deal,
      'N',
      false,
      null,
      'C'
    );
    Quote closedDeal = LOBA_PR_TestData.quote(
      LOBA_PR_TestData.QUOTE_ONE,
      '1',
      'Presented',
      1,
      NOW,
      passed,
      deal,
      'N',
      true,
      null,
      'C'
    );
    Quote future = LOBA_PR_TestData.quote(
      LOBA_PR_TestData.QUOTE_ONE,
      '1',
      'Presented',
      1,
      NOW,
      today,
      deal,
      'N',
      false,
      null,
      'C'
    );

    Assert.areEqual(
      'validade terminou em 04/11/2026',
      LOBA_PR_PropostaLeitura.expiredNote(open, today),
      'Open and past'
    );
    Assert.isNull(
      LOBA_PR_PropostaLeitura.expiredNote(accepted, today),
      'Accepted'
    );
    Assert.isNull(
      LOBA_PR_PropostaLeitura.expiredNote(closedDeal, today),
      'Closed deal'
    );
    Assert.isNull(
      LOBA_PR_PropostaLeitura.expiredNote(future, today),
      'Valid today'
    );
    Assert.isNull(
      LOBA_PR_PropostaLeitura.expiredNote(null, today),
      'No proposal'
    );
  }

  @IsTest
  static void shouldMatchWithoutAccentsAndWithWordsInAnyOrder() {
    Quote one = draft(LOBA_PR_TestData.QUOTE_ONE, '00000001', NOW, null);

    Assert.areEqual(
      1,
      LOBA_PR_PropostaLeitura.matching(new List<Quote>{ one }, 'cafe do cais')
        .size(),
      'Without accents'
    );
    Assert.areEqual(
      1,
      LOBA_PR_PropostaLeitura.matching(new List<Quote>{ one }, 'cais café')
        .size(),
      'Words in any order'
    );
    Assert.areEqual(
      1,
      LOBA_PR_PropostaLeitura.matching(new List<Quote>{ one }, 'CAIS sa')
        .size(),
      'The account name too'
    );
    Assert.isTrue(
      LOBA_PR_PropostaLeitura.matching(new List<Quote>{ one }, 'padaria')
        .isEmpty(),
      'No match'
    );
    Assert.isTrue(
      LOBA_PR_PropostaLeitura.matching(new List<Quote>{ one }, '').isEmpty(),
      'Blank'
    );
  }

  @IsTest
  static void shouldPreferTheDealNamedExactly() {
    Quote cafe = draft(LOBA_PR_TestData.QUOTE_ONE, '00000001', NOW, null);
    Quote cafeBar = LOBA_PR_TestData.quote(
      LOBA_PR_TestData.QUOTE_TWO,
      '00000002',
      'Draft',
      1,
      NOW,
      null,
      LOBA_PR_TestData.DEAL_TWO,
      'Café do Cais Bar',
      false,
      null,
      'Cais SA'
    );

    List<Quote> fits = LOBA_PR_PropostaLeitura.matching(
      new List<Quote>{ cafe, cafeBar },
      'café do cais'
    );

    Assert.areEqual(1, fits.size(), 'The exact name wins over a longer one');
    Assert.areEqual(cafe.Id, fits[0].Id, 'Exact');
  }

  @IsTest
  static void shouldLabelACandidateWithItsAccountAndProposalCount() {
    Quote one = draft(LOBA_PR_TestData.QUOTE_ONE, '00000001', NOW, null);
    Quote two = draft(LOBA_PR_TestData.QUOTE_TWO, '00000002', NOW, null);

    Assert.areEqual(
      'Café do Cais (Cais SA · 2 propostas)',
      LOBA_PR_PropostaLeitura.candidateLabel(new List<Quote>{ one, two }),
      'Deal name first, as the rep will pick it'
    );
  }

  @IsTest
  static void shouldAskWhichProposal_WhenNothingIsSaid() {
    LOBA_PR_PropostaLeitura.Encontrada found = LOBA_PR_PropostaLeitura.find(
      '  ',
      null
    );

    Assert.isNull(found.proposta, 'Nothing to find');
    Assert.areEqual(LOBA_PR_PropostaLeitura.ERROR_BLANK, found.erro, 'Asks');
  }

  @IsTest
  static void shouldSayWhenNoProposalFitsTheWords() {
    LOBA_PR_PropostaLeitura.Encontrada found = LOBA_PR_PropostaLeitura.find(
      'Padaria Inexistente',
      null
    );

    Assert.isNull(found.proposta, 'Nothing found');
    Assert.areEqual(
      LOBA_PR_PropostaLeitura.ERROR_NOT_FOUND + 'Padaria Inexistente.',
      found.erro,
      'Says what was not found'
    );
  }

  @IsTest
  static void shouldSayNotFound_ForAnUnknownQuoteNumberOrId() {
    Assert.isNull(
      LOBA_PR_PropostaLeitura.find('nº 99999999', null).proposta,
      'Number'
    );
    Assert.isNull(
      LOBA_PR_PropostaLeitura.find(
          String.valueOf(LOBA_PR_TestData.QUOTE_ONE),
          null
        )
        .proposta,
      'Id'
    );
  }

  @IsTest
  static void shouldSayWhichRuleChoseTheCurrentProposal() {
    Quote older = draft(
      LOBA_PR_TestData.QUOTE_ONE,
      '00000001',
      NOW.addDays(-5),
      LOBA_PR_TestData.QUOTE_ONE
    );
    Quote newer = draft(
      LOBA_PR_TestData.QUOTE_TWO,
      '00000002',
      NOW,
      LOBA_PR_TestData.QUOTE_ONE
    );
    Quote unsyncedOlder = draft(
      LOBA_PR_TestData.QUOTE_ONE,
      '00000001',
      NOW.addDays(-5),
      null
    );
    Quote unsyncedNewer = draft(
      LOBA_PR_TestData.QUOTE_TWO,
      '00000002',
      NOW,
      null
    );

    LOBA_PR_PropostaLeitura.Encontrada synced = LOBA_PR_PropostaLeitura.ofDealQuotes(
      new List<Quote>{ newer, older }
    );
    LOBA_PR_PropostaLeitura.Encontrada latest = LOBA_PR_PropostaLeitura.ofDealQuotes(
      new List<Quote>{ unsyncedOlder, unsyncedNewer }
    );
    LOBA_PR_PropostaLeitura.Encontrada single = LOBA_PR_PropostaLeitura.ofDealQuotes(
      new List<Quote>{ unsyncedNewer }
    );
    LOBA_PR_PropostaLeitura.Encontrada none = LOBA_PR_PropostaLeitura.ofDealQuotes(
      new List<Quote>()
    );

    Assert.areEqual(older.Id, synced.proposta.Id, 'Synced');
    Assert.areEqual(
      LOBA_PR_PropostaLeitura.RULE_SYNCED,
      synced.regra,
      'Says the synced rule'
    );
    Assert.areEqual(unsyncedNewer.Id, latest.proposta.Id, 'Latest');
    Assert.areEqual(
      LOBA_PR_PropostaLeitura.RULE_LATEST,
      latest.regra,
      'Says the latest rule'
    );
    Assert.areEqual('', single.regra, 'One proposal: no rule to say');
    Assert.areEqual(
      LOBA_PR_PropostaLeitura.ERROR_NONE,
      none.erro,
      'No proposals'
    );
  }

  @IsTest
  static void shouldOfferCandidates_WhenTheRowsBelongToSeveralDeals() {
    Quote cafe = draft(LOBA_PR_TestData.QUOTE_ONE, '00000001', NOW, null);
    Quote other = LOBA_PR_TestData.quote(
      LOBA_PR_TestData.QUOTE_TWO,
      '00000002',
      'Draft',
      1,
      NOW,
      null,
      LOBA_PR_TestData.DEAL_TWO,
      'Café do Cais Bar',
      false,
      null,
      'Cais SA'
    );

    LOBA_PR_PropostaLeitura.Encontrada found = LOBA_PR_PropostaLeitura.group(
      new List<Quote>{ cafe, other }
    );

    Assert.isNull(found.proposta, 'The rep chooses');
    Assert.areEqual(
      LOBA_PR_PropostaLeitura.ERROR_SEVERAL,
      found.erro,
      'Asks which'
    );
    Assert.areEqual(
      'Café do Cais (Cais SA · 1 proposta)\nCafé do Cais Bar (Cais SA · 1 proposta)',
      found.candidatos,
      'One deal per line'
    );
    Assert.areEqual(
      LOBA_PR_PropostaLeitura.ERROR_NONE,
      LOBA_PR_PropostaLeitura.group(new List<Quote>()).erro,
      'No rows'
    );
  }

  @IsTest
  static void shouldFindNothing_ForADealOrAccountPageWithoutProposals() {
    LOBA_PR_PropostaLeitura.Encontrada ofDeal = LOBA_PR_PropostaLeitura.find(
      String.valueOf(LOBA_PR_TestData.DEAL_ONE),
      null
    );
    LOBA_PR_PropostaLeitura.Encontrada ofAccount = LOBA_PR_PropostaLeitura.find(
      '',
      '001000000000001AAA'
    );

    Assert.areEqual(
      LOBA_PR_PropostaLeitura.ERROR_NONE,
      ofDeal.erro,
      'A deal Id'
    );
    Assert.areEqual(
      LOBA_PR_TestData.DEAL_ONE,
      ofDeal.negocioId,
      'The deal is known, so the reader can name it'
    );
    Assert.areEqual(
      LOBA_PR_PropostaLeitura.ERROR_NONE,
      ofAccount.erro,
      'An account page'
    );
    Assert.isNull(ofAccount.negocioId, 'An account is not one deal');
  }
}
