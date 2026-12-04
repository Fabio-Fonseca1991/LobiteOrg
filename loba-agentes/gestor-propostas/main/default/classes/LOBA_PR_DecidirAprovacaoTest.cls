/**
 * Tests for "LOBA Decidir aprovação", with a double in the place of Salesforce's approval engine: the list of what waits
 * for the user, the review that writes nothing and returns the token, the refusals (a step that waits for someone else, a
 * rejection without a reason), the save that reads only the token (none, another kind, another user, a proposal that
 * changed, a step already decided), approving, rejecting, the next step, the platform's refusals, a second request and a
 * rep as the approver.
 */
@IsTest
private class LOBA_PR_DecidirAprovacaoTest {
  private static Quote proposal(String deal, String account) {
    Opportunity opportunity = LOBA_PR_TestData.createDeal(
      LOBA_PR_TestData.createAccount(account).Id,
      deal
    );
    return read(
      LOBA_PR_TestData.createQuote(opportunity.Id, 'Proposta ' + deal).Id
    );
  }

  private static Quote proposal(String deal) {
    return proposal(deal, 'Cliente ' + deal);
  }

  private static Quote read(Id quoteId) {
    return [
      SELECT Id, QuoteNumber, OpportunityId, Status, SystemModstamp
      FROM Quote
      WHERE Id = :quoteId
    ];
  }

  /** A work item that waits for the running user, sent by someone else. */
  private static LOBA_PR_AprovacaoPlataforma.Item waiting(Quote target) {
    return LOBA_PR_AprovacaoDuplo.item(
      target.Id,
      'Eu',
      true,
      'Rita Comercial',
      'Direção Comercial'
    );
  }

  private static LOBA_PR_DecidirAprovacao.Response ask(
    String mode,
    String quote,
    String decision,
    String comment,
    String token
  ) {
    LOBA_PR_DecidirAprovacao.Request request = new LOBA_PR_DecidirAprovacao.Request();
    request.modo = mode;
    request.proposta = quote;
    request.decisao = decision;
    request.comentario = comment;
    request.pedido = token;
    return LOBA_PR_DecidirAprovacao.decidir(
      new List<LOBA_PR_DecidirAprovacao.Request>{ request }
    )[0];
  }

  private static LOBA_PR_DecidirAprovacao.Response preview(
    Quote target,
    String decision,
    String comment
  ) {
    return ask('rever', target.Id, decision, comment, null);
  }

  private static LOBA_PR_DecidirAprovacao.Response save(String token) {
    return ask('gravar', null, null, null, token);
  }

  private static String text(String label, List<String> values) {
    return String.format(label, values);
  }

  private static String tokenFor(
    Quote target,
    LOBA_PR_AprovacaoPlataforma.Item item,
    String decision,
    String comment
  ) {
    return LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.DECISAO,
      target.Id,
      target.SystemModstamp,
      UserInfo.getUserId(),
      new Map<String, Object>{ 'decisao' => decision, 'comentario' => comment },
      item.id
    );
  }

  // ─── The shape of the call ──────────────────────────────────────────

  @IsTest
  static void shouldRefuse_WhenTheModeIsUnknown() {
    LOBA_PR_DecidirAprovacao.Response response = ask(
      'apagar',
      null,
      null,
      null,
      null
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(System.Label.LOBA_PR_Decidir_ModoInvalido, response.erro);
  }

  @IsTest
  static void shouldRefuseTheSecondRequest() {
    new LOBA_PR_AprovacaoDuplo().install();
    LOBA_PR_DecidirAprovacao.Request first = new LOBA_PR_DecidirAprovacao.Request();
    first.modo = 'listar';
    LOBA_PR_DecidirAprovacao.Request second = new LOBA_PR_DecidirAprovacao.Request();
    second.modo = 'listar';

    List<LOBA_PR_DecidirAprovacao.Response> responses = LOBA_PR_DecidirAprovacao.decidir(
      new List<LOBA_PR_DecidirAprovacao.Request>{ first, second }
    );

    Assert.isTrue(responses[0].sucesso, 'erro: ' + responses[0].erro);
    Assert.areEqual(System.Label.LOBA_PR_Geral_UmaDeCadaVez, responses[1].erro);
  }

  // ─── Listing ────────────────────────────────────────────────────────

  @IsTest
  static void shouldListWhatWaitsForTheUser_OldestFirst() {
    Quote newer = proposal('Frota Norte', 'Alfa Comercial');
    Quote older = proposal('Frota Sul', 'Zeta Logística');
    Quote notMine = proposal('Frota Leste', 'Omega Transportes');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    LOBA_PR_AprovacaoPlataforma.Item newerItem = waiting(newer);
    LOBA_PR_AprovacaoPlataforma.Item olderItem = waiting(older);
    newerItem.criado = Datetime.now().addDays(-1);
    olderItem.criado = Datetime.now().addDays(-3);
    platform.itens.add(newerItem);
    platform.itens.add(olderItem);
    platform.itens.add(
      LOBA_PR_AprovacaoDuplo.item(notMine.Id, 'Outra', false, 'X', null)
    );

    LOBA_PR_DecidirAprovacao.Response response = ask(
      'listar',
      null,
      null,
      null,
      null
    );

    Assert.isTrue(response.sucesso, 'erro: ' + response.erro);
    Assert.areEqual(2, response.total);
    List<String> lines = response.resumo.split('\n');
    Assert.areEqual(
      text(System.Label.LOBA_PR_Decidir_VariasEsperam, new List<String>{ '2' }),
      lines[0]
    );
    Assert.areEqual(3, lines.size());
    Assert.isTrue(lines[1].contains(older.QuoteNumber), lines[1]);
    Assert.isTrue(lines[1].contains('Frota Sul'), lines[1]);
    Assert.isTrue(lines[1].contains('Zeta Logística'), lines[1]);
    Assert.isTrue(lines[1].contains('Rita Comercial'), lines[1]);
    Assert.isTrue(lines[1].contains('Direção Comercial'), lines[1]);
    Assert.isTrue(lines[2].contains(newer.QuoteNumber), lines[2]);
    Assert.areEqual(2, response.registos.size());
    Assert.areEqual(older.Id, response.registos[0].Id);
  }

  @IsTest
  static void shouldUseTheSingularHeader_WhenOneProposalWaits() {
    Quote target = proposal('Frota Norte');
    new LOBA_PR_AprovacaoDuplo().install().itens.add(waiting(target));

    LOBA_PR_DecidirAprovacao.Response response = ask(
      'listar',
      null,
      null,
      null,
      null
    );

    Assert.areEqual(1, response.total);
    Assert.areEqual(
      System.Label.LOBA_PR_Decidir_UmaEspera,
      response.resumo.split('\n')[0]
    );
  }

  @IsTest
  static void shouldSayNothingWaits_WhenNothingWaitsForTheUser() {
    new LOBA_PR_AprovacaoDuplo().install();

    LOBA_PR_DecidirAprovacao.Response response = ask(
      'listar',
      null,
      null,
      null,
      null
    );

    Assert.isTrue(response.sucesso, 'erro: ' + response.erro);
    Assert.areEqual(0, response.total);
    Assert.areEqual(System.Label.LOBA_PR_Decidir_NadaEspera, response.resumo);
    Assert.isTrue(response.registos == null || response.registos.isEmpty());
  }

  @IsTest
  static void shouldCutTheListAtTwentyLinesAndFiveCards() {
    Quote first = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.itens.add(waiting(first));
    for (Integer i = 0; i < 20; i++) {
      Quote more = read(
        LOBA_PR_TestData.createQuote(first.OpportunityId, 'Outra ' + i).Id
      );
      platform.itens.add(waiting(more));
    }

    LOBA_PR_DecidirAprovacao.Response response = ask(
      'listar',
      null,
      null,
      null,
      null
    );

    Assert.areEqual(21, response.total);
    List<String> lines = response.resumo.split('\n');
    // The header, twenty proposals and «e mais 1».
    Assert.areEqual(22, lines.size());
    Assert.areEqual(
      text(System.Label.LOBA_PR_Catalogo_EMais, new List<String>{ '1' }),
      lines[21]
    );
    Assert.areEqual(5, response.registos.size());
  }

  // ─── The review ─────────────────────────────────────────────────────

  @IsTest
  static void shouldPreviewWithoutWritingAndReturnTheToken_WhenAnApproverReviews() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    LOBA_PR_AprovacaoPlataforma.Item item = waiting(target);
    platform.itens.add(item);

    LOBA_PR_DecidirAprovacao.Response response = preview(
      target,
      'aprovar',
      'desconto aceitável'
    );

    Assert.isTrue(response.sucesso, 'erro: ' + response.erro);
    Assert.areEqual(0, platform.acoes);
    Assert.areEqual(0, platform.envios);
    Assert.areEqual(target.Status, read(target.Id).Status);
    Assert.isFalse(String.isBlank(response.pedido));
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(response.pedido);
    Assert.isTrue(parts.ok(), 'erro: ' + parts.erro);
    Assert.areEqual(LOBA_PR_Pedido.DECISAO, parts.acao);
    Assert.areEqual(target.Id, parts.registo);
    Assert.areEqual(target.SystemModstamp.getTime(), parts.visto.getTime());
    Assert.areEqual(UserInfo.getUserId(), parts.utilizador);
    Assert.areEqual('aprovar', parts.carga.get('decisao'));
    Assert.areEqual('desconto aceitável', parts.carga.get('comentario'));
    Assert.areEqual(String.valueOf(item.id), parts.visto2);
    Assert.areEqual(target.Id, response.propostaId);
    Assert.areEqual(target.QuoteNumber, response.propostaNumero);
    Assert.areEqual('Frota Norte', response.oportunidadeNome);
    Assert.isTrue(response.resumo.contains('Frota Norte'), response.resumo);
    Assert.isTrue(
      response.resumo.contains('Direção Comercial'),
      response.resumo
    );
    Assert.isTrue(response.resumo.contains('Rita Comercial'), response.resumo);
    Assert.isTrue(
      response.resumo.contains('desconto aceitável'),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.endsWith(
        text(
          System.Label.LOBA_PR_Decidir_PedeOkAprovar,
          new List<String>{ target.QuoteNumber }
        )
      ),
      response.resumo
    );
    Assert.areEqual(1, response.registos.size());
  }

  @IsTest
  static void shouldAskForARejectionOk_WhenTheApproverRejectsWithAReason() {
    Quote target = proposal('Frota Norte');
    new LOBA_PR_AprovacaoDuplo().install().itens.add(waiting(target));

    LOBA_PR_DecidirAprovacao.Response response = preview(
      target,
      'Rejeitar',
      'desconto alto de mais'
    );

    Assert.isTrue(response.sucesso, 'erro: ' + response.erro);
    Assert.isTrue(
      response.resumo.contains(System.Label.LOBA_PR_Decidir_DecisaoRejeitar),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.endsWith(
        text(
          System.Label.LOBA_PR_Decidir_PedeOkRejeitar,
          new List<String>{ target.QuoteNumber }
        )
      ),
      response.resumo
    );
    Assert.areEqual(
      'rejeitar',
      LOBA_PR_Pedido.parse(response.pedido).carga.get('decisao')
    );
  }

  @IsTest
  static void shouldPreviewWithoutAComment_WhenApproving() {
    Quote target = proposal('Frota Norte');
    new LOBA_PR_AprovacaoDuplo().install().itens.add(waiting(target));

    LOBA_PR_DecidirAprovacao.Response response = preview(
      target,
      'aprovar',
      null
    );

    Assert.isTrue(response.sucesso, 'erro: ' + response.erro);
    Assert.isTrue(
      response.resumo.contains(System.Label.LOBA_PR_Decidir_SemComentario),
      response.resumo
    );
  }

  @IsTest
  static void shouldRefuseARejectionWithoutAReason() {
    Quote target = proposal('Frota Norte');
    new LOBA_PR_AprovacaoDuplo().install().itens.add(waiting(target));

    LOBA_PR_DecidirAprovacao.Response response = preview(
      target,
      'rejeitar',
      '  '
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Decidir_PrecisaMotivo,
        new List<String>{ target.QuoteNumber }
      ),
      response.erro
    );
    Assert.isTrue(String.isBlank(response.pedido));
  }

  @IsTest
  static void shouldRefuseTheReview_WhenTheDecisionIsUnknown() {
    Quote target = proposal('Frota Norte');
    new LOBA_PR_AprovacaoDuplo().install().itens.add(waiting(target));

    LOBA_PR_DecidirAprovacao.Response response = preview(
      target,
      'talvez',
      null
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      System.Label.LOBA_PR_Decidir_DecisaoInvalida,
      response.erro
    );
  }

  @IsTest
  static void shouldRefuseTheReviewAndSayWhoDecides_WhenTheStepWaitsForSomeoneElse() {
    Quote target = proposal('Frota Norte');
    new LOBA_PR_AprovacaoDuplo()
      .install()
      .itens.add(
        LOBA_PR_AprovacaoDuplo.item(
          target.Id,
          'Ana Gestora',
          false,
          'Rita Comercial',
          null
        )
      );

    LOBA_PR_DecidirAprovacao.Response response = preview(
      target,
      'aprovar',
      null
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Decidir_EsperaPorOutro,
        new List<String>{ target.QuoteNumber, 'Ana Gestora' }
      ),
      response.erro
    );
    Assert.isTrue(String.isBlank(response.pedido));
  }

  @IsTest
  static void shouldRefuseTheReviewWithoutAName_WhenTheActorIsUnknown() {
    Quote target = proposal('Frota Norte');
    new LOBA_PR_AprovacaoDuplo()
      .install()
      .itens.add(
        LOBA_PR_AprovacaoDuplo.item(target.Id, null, false, 'X', null)
      );

    LOBA_PR_DecidirAprovacao.Response response = preview(
      target,
      'aprovar',
      null
    );

    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Decidir_EsperaPorOutroSemNome,
        new List<String>{ target.QuoteNumber }
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldRefuseTheReview_WhenNothingWaitsOnTheProposal() {
    Quote target = proposal('Frota Norte');
    new LOBA_PR_AprovacaoDuplo().install();

    LOBA_PR_DecidirAprovacao.Response response = preview(
      target,
      'aprovar',
      null
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Aprovacao_NaoEstaEmAprovacao,
        new List<String>{ target.QuoteNumber }
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldSayTheApproverSentItToo_WhenTheSenderIsTheApprover() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoPlataforma.Item item = waiting(target);
    item.enviadoPorId = UserInfo.getUserId();
    new LOBA_PR_AprovacaoDuplo().install().itens.add(item);

    LOBA_PR_DecidirAprovacao.Response response = preview(
      target,
      'aprovar',
      null
    );

    Assert.isTrue(
      response.resumo.contains(System.Label.LOBA_PR_Decidir_EnviadaPorTi),
      response.resumo
    );
  }

  @IsTest
  static void shouldTakeTheOnlyProposalThatWaits_WhenNoneIsNamed() {
    Quote target = proposal('Frota Norte');
    new LOBA_PR_AprovacaoDuplo().install().itens.add(waiting(target));

    LOBA_PR_DecidirAprovacao.Response response = ask(
      'rever',
      null,
      'aprovar',
      null,
      null
    );

    Assert.isTrue(response.sucesso, 'erro: ' + response.erro);
    Assert.areEqual(target.Id, response.propostaId);
  }

  @IsTest
  static void shouldAskWhichProposal_WhenNoneIsNamedAndSeveralWait() {
    Quote first = proposal('Frota Norte', 'Alfa Comercial');
    Quote second = proposal('Frota Sul', 'Zeta Logística');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.itens.add(waiting(first));
    platform.itens.add(waiting(second));

    LOBA_PR_DecidirAprovacao.Response response = ask(
      'rever',
      null,
      'aprovar',
      null,
      null
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_PropostaLeitura.ERROR_BLANK, response.erro);
  }

  @IsTest
  static void shouldGiveTheCandidates_WhenTheWordsFitSeveralDeals() {
    proposal('Frota Norte', 'Alfa Comercial');
    proposal('Frota Sul', 'Zeta Logística');
    new LOBA_PR_AprovacaoDuplo().install();

    LOBA_PR_DecidirAprovacao.Response response = ask(
      'rever',
      'Frota',
      'aprovar',
      null,
      null
    );

    Assert.isFalse(response.sucesso);
    Assert.isTrue(response.candidatos.contains('Frota Norte'));
    Assert.isTrue(response.candidatos.contains('Frota Sul'));
  }

  // ─── Saving ─────────────────────────────────────────────────────────

  @IsTest
  static void shouldApproveThePendingStep_WhenTheTokenIsValid() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    LOBA_PR_AprovacaoPlataforma.Item item = waiting(target);
    platform.itens.add(item);
    String token = preview(target, 'aprovar', 'pode seguir').pedido;

    LOBA_PR_DecidirAprovacao.Response response = save(token);

    Assert.isTrue(response.sucesso, 'erro: ' + response.erro);
    Assert.areEqual(1, platform.acoes);
    Assert.areEqual(item.id, platform.itemAfetado);
    Assert.areEqual(LOBA_PR_AprovacaoPlataforma.APROVAR, platform.acaoPedida);
    Assert.areEqual('pode seguir', platform.comentarioDaAcao);
    Assert.isTrue(
      response.resumo.startsWith(
        text(
          System.Label.LOBA_PR_Decidir_Aprovada,
          new List<String>{ target.QuoteNumber, UserInfo.getName() }
        )
      ),
      response.resumo
    );
    Assert.areEqual(target.Id, response.propostaId);
    Assert.areEqual(target.QuoteNumber, response.propostaNumero);
    Assert.areEqual(target.OpportunityId, response.oportunidadeId);
    Assert.areEqual('Frota Norte', response.oportunidadeNome);
    Assert.areEqual(
      LOBA_AC_PicklistLabels.labelOf(Quote.Status, target.Status),
      response.estado
    );
    Assert.areEqual(1, response.registos.size());
    Assert.isTrue(String.isBlank(response.pedido));
  }

  @IsTest
  static void shouldRejectThePendingStepAndPassTheReasonOn_WhenTheTokenIsValid() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.itens.add(waiting(target));
    String token = preview(target, 'rejeitar', 'desconto alto de mais').pedido;

    LOBA_PR_DecidirAprovacao.Response response = save(token);

    Assert.isTrue(response.sucesso, 'erro: ' + response.erro);
    Assert.areEqual(LOBA_PR_AprovacaoPlataforma.REJEITAR, platform.acaoPedida);
    Assert.areEqual('desconto alto de mais', platform.comentarioDaAcao);
    Assert.isTrue(
      response.resumo.startsWith(
        text(
          System.Label.LOBA_PR_Decidir_Rejeitada,
          new List<String>{ target.QuoteNumber, UserInfo.getName() }
        )
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldSayWhoDecidesNext_WhenAnotherStepWaitsAfterTheDecision() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.itens.add(waiting(target));
    platform.itensDepoisDaAcao.add(
      LOBA_PR_AprovacaoDuplo.item(
        target.Id,
        'Diretor Geral',
        false,
        'Rita',
        null
      )
    );
    String token = preview(target, 'aprovar', null).pedido;

    LOBA_PR_DecidirAprovacao.Response response = save(token);

    Assert.isTrue(response.sucesso, 'erro: ' + response.erro);
    Assert.isTrue(
      response.resumo.contains(
        text(
          System.Label.LOBA_PR_Decidir_OutroPasso,
          new List<String>{ 'Diretor Geral' }
        )
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldSayTheNextStepIsAlsoTheUsers_WhenHeDecidesTwice() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.itens.add(waiting(target));
    platform.itensDepoisDaAcao.add(waiting(target));
    String token = preview(target, 'aprovar', null).pedido;

    LOBA_PR_DecidirAprovacao.Response response = save(token);

    Assert.isTrue(
      response.resumo.contains(System.Label.LOBA_PR_Decidir_OutroPassoParaTi),
      response.resumo
    );
  }

  @IsTest
  static void shouldReportWhatTheOrgDid_WhenTheDecisionChangesTheProposal() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.itens.add(waiting(target));
    String token = preview(target, 'aprovar', null).pedido;
    // The org's own automation: the status turns to Presented when the approval ends.
    String presented = LOBA_AC_Config.get(
      LOBA_AC_Config.QUOTE_STATUS_PRESENTED
    );
    platform.respostaAAcao = LOBA_PR_AprovacaoDuplo.ok('Approved');
    platform.estadoDepoisDaAcao = presented;

    LOBA_PR_DecidirAprovacao.Response response = save(token);

    Assert.isTrue(response.sucesso, 'erro: ' + response.erro);
    String label = LOBA_AC_PicklistLabels.labelOf(Quote.Status, presented);
    Assert.areEqual(label, response.estado);
    Assert.isTrue(
      response.resumo.contains(
        text(
          System.Label.LOBA_PR_Resultado_PropostaAgoraSemTotal,
          new List<String>{ target.QuoteNumber, label }
        )
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldRefuseTheSave_WhenThereIsNoToken() {
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();

    LOBA_PR_DecidirAprovacao.Response response = save(null);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_NONE, response.erro);
    Assert.areEqual(0, platform.acoes);
  }

  @IsTest
  static void shouldRefuseTheSave_WhenTheTokenIsBroken() {
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();

    LOBA_PR_DecidirAprovacao.Response response = save('isto-não-é-um-pedido');

    Assert.areEqual(LOBA_PR_Pedido.ERROR_BROKEN, response.erro);
    Assert.areEqual(0, platform.acoes);
  }

  @IsTest
  static void shouldRefuseTheSave_WhenTheTokenIsOfAnotherKind() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.itens.add(waiting(target));
    String other = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.ALTERAR,
      target.Id,
      target.SystemModstamp,
      new Map<String, Object>()
    );

    LOBA_PR_DecidirAprovacao.Response response = save(other);

    Assert.areEqual(LOBA_PR_Pedido.ERROR_OTHER_KIND, response.erro);
    Assert.areEqual(0, platform.acoes);
  }

  @IsTest
  static void shouldRefuseTheSave_WhenTheTokenWasMadeForAnotherUser() {
    Quote target = proposal('Frota Norte');
    User rep = LOBA_PR_TestData.createRep();
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    LOBA_PR_AprovacaoPlataforma.Item item = waiting(target);
    platform.itens.add(item);
    String token = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.DECISAO,
      target.Id,
      target.SystemModstamp,
      rep.Id,
      new Map<String, Object>{ 'decisao' => 'aprovar' },
      item.id
    );

    LOBA_PR_DecidirAprovacao.Response response = save(token);

    Assert.areEqual(LOBA_PR_Pedido.ERROR_OTHER_USER, response.erro);
    Assert.areEqual(0, platform.acoes);
  }

  @IsTest
  static void shouldRefuseTheSave_WhenTheProposalChangedSinceThePreview() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    LOBA_PR_AprovacaoPlataforma.Item item = waiting(target);
    platform.itens.add(item);
    String token = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.DECISAO,
      target.Id,
      target.SystemModstamp.addDays(-1),
      UserInfo.getUserId(),
      new Map<String, Object>{ 'decisao' => 'aprovar' },
      item.id
    );

    LOBA_PR_DecidirAprovacao.Response response = save(token);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_CHANGED, response.erro);
    Assert.areEqual(0, platform.acoes);
  }

  @IsTest
  static void shouldSayItWasDecidedMeanwhile_WhenTheWorkItemIsGone() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.itens.add(waiting(target));
    String token = preview(target, 'aprovar', null).pedido;
    platform.itens = new List<LOBA_PR_AprovacaoPlataforma.Item>();

    LOBA_PR_DecidirAprovacao.Response response = save(token);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Decidir_JaDecidida,
        new List<String>{ target.QuoteNumber }
      ),
      response.erro
    );
    Assert.areEqual(0, platform.acoes);
  }

  @IsTest
  static void shouldSayItWasDecidedMeanwhile_WhenAnotherStepWaitsNow() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.itens.add(waiting(target));
    String token = preview(target, 'aprovar', null).pedido;
    platform.itens = new List<LOBA_PR_AprovacaoPlataforma.Item>{
      waiting(target)
    };

    LOBA_PR_DecidirAprovacao.Response response = save(token);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Decidir_JaDecidida,
        new List<String>{ target.QuoteNumber }
      ),
      response.erro
    );
    Assert.areEqual(0, platform.acoes);
  }

  @IsTest
  static void shouldRefuseTheSaveAndSayWhoDecides_WhenTheStepWaitsForSomeoneElseNow() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    LOBA_PR_AprovacaoPlataforma.Item item = waiting(target);
    platform.itens.add(item);
    String token = preview(target, 'aprovar', null).pedido;
    item.paraMim = false;
    item.atorNome = 'Ana Gestora';

    LOBA_PR_DecidirAprovacao.Response response = save(token);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Decidir_EsperaPorOutro,
        new List<String>{ target.QuoteNumber, 'Ana Gestora' }
      ),
      response.erro
    );
    Assert.areEqual(0, platform.acoes);
  }

  @IsTest
  static void shouldRefuseTheSave_WhenTheTokenNamesNoWorkItem() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.itens.add(waiting(target));
    String token = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.DECISAO,
      target.Id,
      target.SystemModstamp,
      UserInfo.getUserId(),
      new Map<String, Object>{ 'decisao' => 'aprovar' },
      'não-é-um-id'
    );

    LOBA_PR_DecidirAprovacao.Response response = save(token);

    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Decidir_JaDecidida,
        new List<String>{ target.QuoteNumber }
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldRefuseTheSave_WhenTheTokenCarriesAnUnknownDecision() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    LOBA_PR_AprovacaoPlataforma.Item item = waiting(target);
    platform.itens.add(item);
    String token = tokenFor(target, item, 'talvez', null);

    LOBA_PR_DecidirAprovacao.Response response = save(token);

    Assert.areEqual(LOBA_PR_Pedido.ERROR_BROKEN, response.erro);
    Assert.areEqual(0, platform.acoes);
  }

  // ─── The platform refuses ───────────────────────────────────────────

  @IsTest
  static void shouldSayItIsNotTheUsersToDecide_WhenThePlatformRefusesForAccess() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.itens.add(waiting(target));
    String token = preview(target, 'aprovar', null).pedido;
    platform.respostaAAcao = LOBA_PR_AprovacaoDuplo.recusa(
      'INSUFFICIENT_ACCESS_ON_CROSS_REFERENCE_ENTITY',
      'insufficient access rights on cross-reference id'
    );

    LOBA_PR_DecidirAprovacao.Response response = save(token);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Decidir_SemAcesso,
        new List<String>{ target.QuoteNumber }
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldSayItWasDecidedMeanwhile_WhenThePlatformSaysTheItemIsGone() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.itens.add(waiting(target));
    String token = preview(target, 'aprovar', null).pedido;
    platform.respostaAAcao = LOBA_PR_AprovacaoDuplo.recusa(
      'INVALID_CROSS_REFERENCE_KEY',
      'invalid cross reference id'
    );

    LOBA_PR_DecidirAprovacao.Response response = save(token);

    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Decidir_JaDecidida,
        new List<String>{ target.QuoteNumber }
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldGiveTheOrgsWords_WhenThePlatformRefusesForAnotherReason() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.itens.add(waiting(target));
    String token = preview(target, 'aprovar', null).pedido;
    platform.respostaAAcao = LOBA_PR_AprovacaoDuplo.recusa(
      'FIELD_CUSTOM_VALIDATION_EXCEPTION',
      'Falta a data de entrega.'
    );

    LOBA_PR_DecidirAprovacao.Response response = save(token);

    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Decidir_NaoGravada,
        new List<String>{ target.QuoteNumber, 'Falta a data de entrega.' }
      ),
      response.erro
    );
  }

  // ─── A rep as the approver ──────────────────────────────────────────

  @IsTest
  static void shouldReviewAndSave_WhenARepIsTheApprover() {
    User rep = LOBA_PR_TestData.createRep();
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    LOBA_PR_AprovacaoPlataforma.Item item = waiting(target);

    LOBA_PR_DecidirAprovacao.Response previewed;
    LOBA_PR_DecidirAprovacao.Response saved;
    System.runAs(rep) {
      platform.itens.add(item);
      previewed = preview(target, 'aprovar', 'ok');
      saved = save(previewed.pedido);
    }

    Assert.isTrue(previewed.sucesso, 'erro: ' + previewed.erro);
    Assert.isTrue(saved.sucesso, 'erro: ' + saved.erro);
    Assert.areEqual(1, platform.acoes);
  }
}
