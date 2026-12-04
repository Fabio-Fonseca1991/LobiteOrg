/**
 * Tests for "LOBA PR Ler proposta": the proposal as text (built on in-memory records, so no org's rules interfere), the
 * money format, and the action on stored proposals, with the approval-only answer.
 */
@IsTest
private class LOBA_PR_VerPropostaTest {
  private static final Date TODAY = Date.newInstance(2026, 11, 24);
  private static final Datetime CREATED = Datetime.newInstanceGmt(
    2026,
    10,
    5,
    12,
    0,
    0
  );

  private static Quote proposal(
    String status,
    Date expires,
    Boolean dealClosed
  ) {
    return LOBA_PR_TestData.quote(
      LOBA_PR_TestData.QUOTE_ONE,
      '00000017',
      status,
      216000,
      CREATED,
      expires,
      LOBA_PR_TestData.DEAL_ONE,
      'Beira Transportes Interior',
      dealClosed,
      null,
      'Beira Transportes SA'
    );
  }

  @IsTest
  static void shouldWriteTheProposalInFewLines() {
    Quote record = proposal('In Review', Date.newInstance(2026, 11, 4), false);
    List<QuoteLineItem> lines = new List<QuoteLineItem>{
      LOBA_PR_TestData.line('Classe C 200', 4, 36000, 5, 136800),
      LOBA_PR_TestData.line('Extra de manutenção', 1, 12.5, null, 12.5)
    };

    String text = LOBA_PR_VerProposta.render(
      record,
      lines,
      new LOBA_PR_PropostaLeitura.Encontrada(),
      new List<String>{ 'Modalidade: Leasing' },
      'Aprovação: em curso desde 05/10/2026.',
      TODAY
    );

    Assert.isTrue(
      text.startsWith('Proposta nº 00000017 · Proposta 00000017'),
      text
    );
    Assert.isTrue(
      text.contains(
        'Estado: ' +
          LOBA_AC_PicklistLabels.labelOf(Quote.Status, 'In Review') +
          ' · Total: 216 000 € (total da proposta, sem impostos nem portes)'
      ),
      text
    );
    Assert.isTrue(
      text.contains(
        'Validade: 04/11/2026 (expirada: validade terminou em 04/11/2026)'
      ),
      text
    );
    Assert.isTrue(
      text.contains('Oportunidade: Beira Transportes Interior · fase '),
      text
    );
    Assert.isTrue(text.contains('Cliente: Beira Transportes SA'), text);
    Assert.isTrue(
      text.contains(
        '1. Classe C 200 · qtd 4 · preço unitário 36 000 € · desconto 5 % · total 136 800 €'
      ),
      text
    );
    Assert.isTrue(
      text.contains(
        '2. Extra de manutenção · qtd 1 · preço unitário 12,50 € · total 12,50 €'
      ),
      text
    );
    Assert.isFalse(
      text.contains(
        '2. Extra de manutenção · qtd 1 · preço unitário 12,50 € · desconto'
      ),
      'No discount, none shown: ' + text
    );
    Assert.isTrue(text.contains('Mais dados:\n- Modalidade: Leasing'), text);
    Assert.isTrue(text.endsWith('Aprovação: em curso desde 05/10/2026.'), text);
  }

  @IsTest
  static void shouldNotCallAnAnsweredOrClosedProposalExpired() {
    Quote accepted = proposal('Accepted', Date.newInstance(2026, 11, 4), false);

    String text = LOBA_PR_VerProposta.render(
      accepted,
      new List<QuoteLineItem>(),
      new LOBA_PR_PropostaLeitura.Encontrada(),
      new List<String>(),
      'Aprovação: x',
      TODAY
    );

    Assert.isTrue(text.contains('Validade: 04/11/2026\n'), text);
    Assert.isFalse(text.contains('expirada'), text);
    Assert.isTrue(text.contains('Linhas: a proposta não tem linhas.'), text);
  }

  @IsTest
  static void shouldListTheOtherProposalsAndTheRuleThatChoseTheCurrentOne() {
    // The creation day is read in the configured zone, whatever the zone of whoever runs the tests.
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.TIME_ZONE, 'Europe/Lisbon');
    Quote current = proposal('Presented', null, false);
    Quote other = LOBA_PR_TestData.quote(
      LOBA_PR_TestData.QUOTE_TWO,
      '00000016',
      'Draft',
      100.5,
      CREATED.addDays(-2),
      null,
      LOBA_PR_TestData.DEAL_ONE,
      'Beira Transportes Interior',
      false,
      null,
      'Beira Transportes SA'
    );
    LOBA_PR_PropostaLeitura.Encontrada found = new LOBA_PR_PropostaLeitura.Encontrada();
    found.outras = new List<Quote>{ other };
    found.regra = LOBA_PR_PropostaLeitura.RULE_LATEST;

    String text = LOBA_PR_VerProposta.render(
      current,
      new List<QuoteLineItem>(),
      found,
      new List<String>(),
      'Aprovação: x',
      TODAY
    );

    Assert.isTrue(text.contains('Validade: sem data de validade'), text);
    Assert.isTrue(
      text.contains(
        'Outras propostas desta oportunidade:\n- nº 00000016 · estado '
      ),
      text
    );
    Assert.isTrue(text.contains(' · 100,50 € · criada a 03/10/2026'), text);
    Assert.isTrue(text.contains(LOBA_PR_PropostaLeitura.RULE_LATEST), text);
  }

  @IsTest
  static void shouldShowGrandTotalOnlyWhenItDiffers() {
    Quote withTax = (Quote) JSON.deserialize(
      '{"attributes":{"type":"Quote"},"QuoteNumber":"00000001","TotalPrice":1000,"GrandTotal":1230}',
      Quote.class
    );

    String text = LOBA_PR_VerProposta.render(
      withTax,
      new List<QuoteLineItem>(),
      new LOBA_PR_PropostaLeitura.Encontrada(),
      new List<String>(),
      'x',
      TODAY
    );

    Assert.isTrue(
      text.contains(
        'Total: 1 000 € (total da proposta, sem impostos nem portes) · com impostos e portes: 1 230 €'
      ),
      text
    );
    Assert.isTrue(text.contains('Estado: sem estado'), text);
  }

  @IsTest
  static void shouldWriteMoneyWithItsCentsWhenItHasThem() {
    Assert.areEqual('36 000 €', LOBA_PR_VerProposta.money(36000), 'Whole');
    Assert.areEqual('12,50 €', LOBA_PR_VerProposta.money(12.5), 'Cents');
    Assert.areEqual(
      '0,05 €',
      LOBA_PR_VerProposta.money(0.05),
      'Less than a euro'
    );
    Assert.areEqual(
      '-1 200,99 €',
      LOBA_PR_VerProposta.money(-1200.99),
      'Negative'
    );
    Assert.areEqual(
      '10 €',
      LOBA_PR_VerProposta.money(9.999),
      'Rounded to the cent first'
    );
    Assert.isNull(LOBA_PR_VerProposta.money(null), 'No value');
  }

  // ─── The action ──────────────────────────────────────────────────────

  private static LOBA_PR_VerProposta.Response read(
    String term,
    String page,
    String choice,
    Boolean onlyApproval
  ) {
    LOBA_PR_VerProposta.Request request = new LOBA_PR_VerProposta.Request();
    request.proposta = term;
    request.registoAberto = page;
    request.escolha = choice;
    request.soAprovacao = onlyApproval;
    return LOBA_PR_VerProposta.ler(
      new List<LOBA_PR_VerProposta.Request>{ request }
    )[0];
  }

  @IsTest
  static void shouldAskWhichProposal_WhenNothingIsSaid() {
    LOBA_PR_VerProposta.Response response = read('', null, null, null);

    Assert.isFalse(response.sucesso, 'Nothing to read');
    Assert.areEqual(LOBA_PR_PropostaLeitura.ERROR_BLANK, response.erro, 'Asks');
  }

  @IsTest
  static void shouldSayWhenTheProposalIsNotFound() {
    LOBA_PR_VerProposta.Response response = read(
      'Padaria Inexistente',
      null,
      null,
      null
    );

    Assert.isFalse(response.sucesso, 'Not found');
    Assert.isTrue(
      response.erro.startsWith('Proposta não encontrada'),
      response.erro
    );
  }

  @IsTest
  static void shouldNameTheDealOpenOnThePage_WhenItHasNoProposalYet() {
    Opportunity deal = LOBA_AC_TestData.createDealWithDecisionMaker();

    LOBA_PR_VerProposta.Response response = read(
      String.valueOf(deal.Id),
      String.valueOf(deal.Id),
      null,
      null
    );

    Assert.isFalse(response.sucesso, 'There is no proposal to read');
    Assert.areEqual(deal.Id, response.oportunidadeId, 'The deal');
    Assert.areEqual(
      LOBA_AC_TestData.DEAL,
      response.oportunidadeNome,
      'Its name, so the agent never answers with an Id'
    );
    Assert.areEqual('', response.propostaId, 'No proposal');
    Assert.isTrue(
      response.erro.startsWith(
        'A oportunidade «' + LOBA_AC_TestData.DEAL + '» (cliente ' +
          LOBA_AC_TestData.ACCOUNT
      ),
      response.erro
    );
    Assert.isTrue(response.erro.contains(' · fase '), response.erro);
    Assert.isTrue(
      response.erro.endsWith(') ainda não tem proposta.'),
      response.erro
    );
    Assert.isFalse(
      response.erro.contains(String.valueOf(deal.Id).left(15)),
      'Never the Id: ' + response.erro
    );
  }

  @IsTest
  static void shouldNameTheDealSaidByName_WhenItHasNoProposalYet() {
    Opportunity deal = LOBA_AC_TestData.createDealWithDecisionMaker();

    LOBA_PR_VerProposta.Response response = read(
      LOBA_AC_TestData.DEAL,
      null,
      null,
      null
    );

    Assert.isFalse(response.sucesso, 'There is no proposal to read');
    Assert.areEqual(deal.Id, response.oportunidadeId, 'The deal');
    Assert.areEqual(LOBA_AC_TestData.DEAL, response.oportunidadeNome, 'Named');
    Assert.isTrue(
      response.erro.startsWith('A oportunidade «' + LOBA_AC_TestData.DEAL),
      response.erro
    );
  }

  @IsTest
  static void shouldKeepThePlainSentence_ForAnAccountPageWithoutProposals() {
    Opportunity deal = LOBA_AC_TestData.createDealWithDecisionMaker();
    Id accountId = [SELECT AccountId FROM Opportunity WHERE Id = :deal.Id]
    .AccountId;

    LOBA_PR_VerProposta.Response response = read(
      '',
      String.valueOf(accountId),
      null,
      null
    );

    Assert.isFalse(response.sucesso, 'Nothing to read');
    Assert.areEqual(
      LOBA_PR_PropostaLeitura.ERROR_NONE,
      response.erro,
      'An account names no single deal'
    );
    Assert.areEqual('', response.oportunidadeId, 'No deal');
    Assert.areEqual('', response.oportunidadeNome, 'No name');
  }

  @IsTest
  static void shouldAnswerOneRequestAtATime() {
    LOBA_PR_VerProposta.Request request = new LOBA_PR_VerProposta.Request();
    request.proposta = 'Padaria Inexistente';

    List<LOBA_PR_VerProposta.Response> responses = LOBA_PR_VerProposta.ler(
      new List<LOBA_PR_VerProposta.Request>{ request, request }
    );

    Assert.areEqual(2, responses.size(), 'One answer per request');
    Assert.areEqual(
      LOBA_PR_VerProposta.ERROR_ONE_AT_A_TIME,
      responses[1].erro,
      'The second waits'
    );
  }

  @IsTest
  static void shouldReadAStoredProposalWithItsLinesAndNoApproval() {
    Opportunity deal = LOBA_AC_TestData.createDealWithDecisionMaker();
    Quote stored = LOBA_PR_TestData.createQuote(deal.Id, 'Proposta de teste');
    LOBA_PR_TestData.createLine(stored.Id, 'Produto Teste', 2, 500);

    LOBA_PR_VerProposta.Response response = read(
      'Sales Cloud Teste',
      null,
      null,
      null
    );

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(stored.Id, response.propostaId, 'The proposal');
    Assert.areEqual(deal.Id, response.oportunidadeId, 'The deal');
    Assert.areEqual(1, response.registos.size(), 'One card');
    Assert.isTrue(
      response.texto.contains(
        '1. Produto Teste · qtd 2 · preço unitário 500 €'
      ),
      response.texto
    );
    Assert.isTrue(
      response.texto.contains('Cliente: ' + LOBA_AC_TestData.ACCOUNT),
      response.texto
    );
    Assert.isTrue(
      response.aprovacao.contains('nunca foi submetida'),
      response.aprovacao
    );
    Assert.isTrue(
      response.texto.endsWith(response.aprovacao),
      'The approval line closes the text'
    );
  }

  @IsTest
  static void shouldReturnOnlyTheApprovalHistory_WhenAsked() {
    Opportunity deal = LOBA_AC_TestData.createDealWithDecisionMaker();
    Quote stored = LOBA_PR_TestData.createQuote(deal.Id, 'Proposta de teste');
    LOBA_PR_TestData.createLine(stored.Id, 'Produto Teste', 1, 100);

    LOBA_PR_VerProposta.Response response = read(
      '',
      String.valueOf(stored.Id),
      null,
      true
    );

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.isTrue(
      response.texto.contains(LOBA_PR_HistoricoAprovacao.NO_HISTORY),
      response.texto
    );
    Assert.isFalse(
      response.texto.contains('Produto Teste'),
      'No lines in the approval answer: ' + response.texto
    );
  }

  @IsTest
  static void shouldUseTheChosenCandidateInsteadOfTheWords() {
    Opportunity deal = LOBA_AC_TestData.createDealWithDecisionMaker();
    LOBA_PR_TestData.createQuote(deal.Id, 'Proposta de teste');

    LOBA_PR_VerProposta.Response response = read(
      'a primeira',
      null,
      deal.Name,
      null
    );

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(deal.Id, response.oportunidadeId, 'The chosen deal');
  }
}
