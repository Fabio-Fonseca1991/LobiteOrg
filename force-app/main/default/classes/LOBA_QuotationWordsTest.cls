/**
 * The words and values of the quote side that a client changes in LOBA_Config: the rep's words for a status or a
 * refusal reason, the list limits, the number words, the payment terms and the stages a quote moves a deal through.
 * Without records every one gives Lobite's value; a record changes it without touching code.
 */
@IsTest
private class LOBA_QuotationWordsTest {
  // ─── The rep's words for a status (what the answer action takes) ────

  @IsTest
  static void shouldReadTheAnswerInTheClientsWords_WhenConfigured() {
    LOBA_Config.setText(
      LOBA_Config.ANSWER_WORDS,
      'entregue=Presented;fechada=Accepted;caiu=Denied'
    );

    Assert.areEqual('Presented', LOBA_EstadoProposta.statusOf('Entregue'));
    Assert.areEqual('Denied', LOBA_EstadoProposta.statusOf('caiu'));
    Assert.isNull(
      LOBA_EstadoProposta.statusOf('enviada'),
      'A configured list replaces the default list'
    );
    Assert.areEqual(
      'Presented',
      LOBA_EstadoProposta.statusOf('apresentada'),
      'The status word itself is always understood'
    );
  }

  // ─── Refusal reasons ────────────────────────────────────────────────

  @IsTest
  static void shouldKeepLobitesReasonWords_WithoutRecords() {
    Assert.areEqual(
      new List<String>{ 'Preco' },
      LOBA_EstadoProposta.reasons('achou caro')
    );
    Assert.areEqual(
      new List<String>{ 'Preco' },
      LOBA_EstadoProposta.reasons('o prazo de pagamento'),
      'A phrase takes its words away from the others'
    );
    Assert.areEqual(
      new List<String>{ 'Sem orcamento' },
      LOBA_EstadoProposta.reasons('Sem orçamento')
    );
    Assert.areEqual(
      new List<String>{ 'Concorrencia' },
      LOBA_EstadoProposta.reasons('foram para outro fornecedor')
    );
  }

  @IsTest
  static void shouldReadAReasonFromTheClientsWords_WhenConfigured() {
    LOBA_Config.setText(LOBA_Config.REFUSAL_REASONS, 'Preco;Prazo de entrega');
    LOBA_Config.setText(
      LOBA_MotivosRecusa.wordsKey('Preco'),
      'dinheiro*;orcamento curto'
    );
    LOBA_Config.setText(
      LOBA_MotivosRecusa.wordsKey('Prazo de entrega'),
      'urgente'
    );

    Assert.areEqual(
      'Palavras_Motivo_Prazo_de_entrega',
      LOBA_MotivosRecusa.wordsKey('Prazo de entrega')
    );
    Assert.areEqual(
      new List<String>{ 'Preco' },
      LOBA_EstadoProposta.reasons('falta de dinheiro')
    );
    Assert.areEqual(
      new List<String>{ 'Prazo de entrega' },
      LOBA_EstadoProposta.reasons('era urgente')
    );
    Assert.isTrue(
      LOBA_EstadoProposta.reasons('achou caro').isEmpty(),
      'The default words of Preco are replaced'
    );
    Assert.isTrue(
      LOBA_EstadoProposta.reasons('Concorrencia').isEmpty(),
      'A reason that is not configured is not read'
    );
  }

  @IsTest
  static void shouldNameTheReasonsFromThePicklist_WhenAskingBack() {
    String message = LOBA_EstadoProposta.ERROR_REASON;

    Assert.isTrue(
      message.startsWith('Não percebi o motivo: escolhe entre '),
      message
    );
    for (
      Schema.PicklistEntry entry : Quote.LOBA_Motivo_Recusa__c.getDescribe()
        .getPicklistValues()
    ) {
      Assert.isTrue(
        message.contains(entry.getLabel()),
        entry.getLabel() + ': ' + message
      );
    }
  }

  // ─── Listing words and limits ───────────────────────────────────────

  @IsTest
  static void shouldFilterByTheClientsWords_WhenConfigured() {
    LOBA_Config.setText(
      LOBA_Config.STATUS_FILTER_WORDS,
      'entregues=Presented;ganhas=Accepted'
    );
    LOBA_ListarPropostas.Request request = new LOBA_ListarPropostas.Request();
    request.estado = 'as entregues';

    LOBA_ListarPropostas.Response known = LOBA_ListarPropostas.listar(
      new List<LOBA_ListarPropostas.Request>{ request }
    )[0];
    request.estado = 'rascunho';
    LOBA_ListarPropostas.Response replaced = LOBA_ListarPropostas.listar(
      new List<LOBA_ListarPropostas.Request>{ request }
    )[0];

    Assert.isTrue(known.sucesso, '' + known.erro);
    Assert.isTrue(known.lista.contains('no estado Apresentada'), known.lista);
    Assert.isFalse(replaced.sucesso, 'The default words are replaced');
  }

  @IsTest
  static void shouldTakeTheClientsWordForAll_WhenConfigured() {
    LOBA_Config.setText(LOBA_Config.ALL_PROPOSALS_WORDS, 'tudo');
    LOBA_ListarPropostas.Request request = new LOBA_ListarPropostas.Request();
    request.estado = 'tudo';

    LOBA_ListarPropostas.Response response = LOBA_ListarPropostas.listar(
      new List<LOBA_ListarPropostas.Request>{ request }
    )[0];

    Assert.isTrue(response.sucesso, '' + response.erro);
  }

  @IsTest
  static void shouldKeepTheListLimitsOfLobite_AndTakeTheClientsOwn() {
    Assert.areEqual(10, LOBA_ListarPropostas.limitOf(null));
    Assert.areEqual(10, LOBA_ListarPropostas.limitOf(0));
    Assert.areEqual(7, LOBA_ListarPropostas.limitOf(7));
    Assert.areEqual(50, LOBA_ListarPropostas.limitOf(500));

    LOBA_Config.setNumber(LOBA_Config.LIST_LIMIT, 4);
    LOBA_Config.setNumber(LOBA_Config.LIST_MAX, 6);
    Assert.areEqual(4, LOBA_ListarPropostas.limitOf(null));
    Assert.areEqual(6, LOBA_ListarPropostas.limitOf(500));
  }

  // ─── The rep's percentage ───────────────────────────────────────────

  @IsTest
  static void shouldReadNumberWordsAsLobiteDoes_WithoutRecords() {
    Assert.areEqual(8, LOBA_PercentagemComercial.parse('oito'));
    Assert.areEqual(5, LOBA_PercentagemComercial.parse('cinco por cento'));
    Assert.areEqual(3, LOBA_PercentagemComercial.parse('três %'));
    Assert.areEqual(0, LOBA_PercentagemComercial.parse(null));
  }

  @IsTest
  static void shouldReadTheClientsNumberWords_WhenConfigured() {
    LOBA_Config.setText(LOBA_Config.NUMBER_WORDS, 'eight=8;five=5');
    LOBA_Config.setText(LOBA_Config.PERCENT_WORD, 'percent');

    Assert.areEqual(8, LOBA_PercentagemComercial.parse('Eight percent'));
    Assert.areEqual(5, LOBA_PercentagemComercial.parse('five'));
    try {
      LOBA_PercentagemComercial.parse('oito');
      Assert.fail('The default words are replaced');
    } catch (LOBA_PercentagemComercial.InvalidaException e) {
      Assert.areEqual(LOBA_PercentagemComercial.error(), e.getMessage());
    }
  }

  // ─── Payment terms ──────────────────────────────────────────────────

  @IsTest
  static void shouldKeepTheTermsOfLobite_WithoutRecords() {
    Assert.areEqual(60, LOBA_DefinirPagamento.daysOf('a 60 dias'));
    Assert.areEqual(0, LOBA_DefinirPagamento.daysOf('pronto pagamento'));
    Assert.isNull(LOBA_DefinirPagamento.daysOf('a 45 dias'));
    Assert.areEqual(30, LOBA_DefinirPagamento.embeddedDays('50/50 a 30 dias'));
    Assert.areEqual(-1, LOBA_DefinirPagamento.embeddedDays('50/50 a 45 dias'));
    Assert.isNull(LOBA_DefinirPagamento.embeddedDays('50/50'));
    Assert.areEqual(
      'Prazo de pagamento: 0, 30 ou 60 dias.',
      LOBA_DefinirPagamento.ERROR_TERM
    );
  }

  @IsTest
  static void shouldTakeTheClientsTermsAndWords_WhenConfigured() {
    LOBA_Config.setText(LOBA_Config.PAYMENT_TERMS, '15;45;90');
    LOBA_Config.setText(LOBA_Config.CASH_WORD, 'imediato');
    LOBA_Config.setText(LOBA_Config.DAYS_WORD, 'days');

    Assert.areEqual(45, LOBA_DefinirPagamento.daysOf('45'));
    Assert.isNull(LOBA_DefinirPagamento.daysOf('60'), '60 is no longer a term');
    Assert.areEqual(15, LOBA_DefinirPagamento.embeddedDays('50/50 a 15 days'));
    Assert.isNull(
      LOBA_DefinirPagamento.embeddedDays('50/50 a 15 dias'),
      'The configured word for days replaces the default'
    );
    Assert.areEqual(
      'Prazo de pagamento: 15, 45 ou 90 dias.',
      LOBA_DefinirPagamento.ERROR_TERM
    );
  }

  @IsTest
  static void shouldAcceptImmediatePaymentOnlyWhenZeroIsATerm() {
    LOBA_Config.setText(LOBA_Config.CASH_WORD, 'imediato');
    Assert.areEqual(0, LOBA_DefinirPagamento.daysOf('pagamento imediato'));

    LOBA_Config.setText(LOBA_Config.PAYMENT_TERMS, '30;60');
    Assert.isNull(LOBA_DefinirPagamento.daysOf('pagamento imediato'));
  }

  // ─── The stages a quote moves a deal through ────────────────────────

  private static Opportunity deal(String recordType, String stage) {
    return (Opportunity) System.JSON.deserialize(
      '{"StageName":"' +
        stage +
        '","RecordType":{"DeveloperName":"' +
        recordType +
        '"}}',
      Opportunity.class
    );
  }

  private static String targetOf(Opportunity deal, String status) {
    Quote current = new Quote(Status = status, LOBA_Substituida__c = false);
    return LOBA_FaseOportunidade.target(
      deal,
      current,
      new List<Quote>{ current }
    );
  }

  @IsTest
  static void shouldMoveTheStageAsLobiteDoes_WithoutRecords() {
    Assert.areEqual(
      'Proposta',
      targetOf(
        deal('LOBA_Projeto_Cozinha', 'Levantamento técnico'),
        'Presented'
      )
    );
    Assert.isNull(
      targetOf(deal('LOBA_Projeto_Cozinha', 'Negociação'), 'Presented'),
      'Never backwards'
    );
    Assert.areEqual(
      'Negociação',
      targetOf(deal('LOBA_Contrato', 'Renovação'), 'Presented')
    );
    Assert.areEqual(
      'Proposta',
      targetOf(
        deal('LOBA_Substituicao_Equipamento', 'Qualificação'),
        'Presented'
      )
    );
    Assert.areEqual(
      'Ganha',
      targetOf(deal('LOBA_Projeto_Cozinha', 'Proposta'), 'Accepted')
    );
    Assert.areEqual(
      'Perdida',
      targetOf(deal('LOBA_Projeto_Cozinha', 'Proposta'), 'Denied')
    );
    Assert.isNull(targetOf(deal('LOBA_Projeto_Cozinha', 'Ganha'), 'Accepted'));
    Assert.isNull(targetOf(deal('LOBA_Projeto_Cozinha', 'Proposta'), 'Draft'));
  }

  @IsTest
  static void shouldMoveTheStageOfTheClientsPipeline_WhenConfigured() {
    LOBA_Config.setText(LOBA_Config.PROJECT_RECORD_TYPE, 'Greenfield');
    LOBA_Config.setText(LOBA_Config.CONTRACT_RECORD_TYPE, 'Brownfield');
    LOBA_Config.setText(LOBA_Config.REPLACEMENT_RECORD_TYPE, 'Outros');
    LOBA_Config.setText(LOBA_Config.QUALIFICATION_STAGE, 'Discovery');
    LOBA_Config.setText(LOBA_Config.SURVEY_STAGE, 'Scoping');
    LOBA_Config.setText(LOBA_Config.PROPOSAL_STAGE, 'Proposal');
    LOBA_Config.setText(LOBA_Config.NEGOTIATION_STAGE, 'Closing');
    LOBA_Config.setText(LOBA_Config.RENEWAL_STAGE, 'Renewal');
    LOBA_Config.setText(LOBA_Config.WON_STAGE, 'Closed Won');
    LOBA_Config.setText(LOBA_Config.LOST_STAGE, 'Closed Lost');

    Assert.areEqual(
      'Proposal',
      targetOf(deal('Greenfield', 'Scoping'), 'Presented')
    );
    Assert.areEqual(
      'Closing',
      targetOf(deal('Brownfield', 'Renewal'), 'Presented')
    );
    Assert.areEqual(
      'Closed Won',
      targetOf(deal('Greenfield', 'Proposal'), 'Accepted')
    );
    Assert.areEqual(
      'Closed Lost',
      targetOf(deal('Outros', 'Proposal'), 'Denied')
    );
    Assert.isNull(targetOf(deal('Outros', 'Closed Lost'), 'Denied'));
    Assert.isNull(
      targetOf(
        deal('LOBA_Projeto_Cozinha', 'Levantamento técnico'),
        'Presented'
      ),
      'A record type the client does not use has no stages'
    );
  }
}
