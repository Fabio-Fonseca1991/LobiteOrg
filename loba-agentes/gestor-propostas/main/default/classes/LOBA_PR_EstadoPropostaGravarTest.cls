/**
 * Tests of LOBA_PR_EstadoProposta, the save («gravar»): it reads only the token, repeats the refusals, writes the status
 * and the fields together as the user and leaves nothing written when anything fails. The review is tested in
 * LOBA_PR_EstadoPropostaTest. Quote.Description stands in for a client's field filled when accepting or refusing.
 */
@IsTest
private class LOBA_PR_EstadoPropostaGravarTest {
  @TestSetup
  static void makeData() {
    LOBA_PR_EstadoPropostaTestHelp.setup();
  }

  private static Quote quote(String statusRole) {
    return LOBA_PR_EstadoPropostaTestHelp.quote(
      LOBA_PR_EstadoPropostaTestHelp.DEAL,
      'Proposta Estado',
      statusRole == null ? null : LOBA_AC_Config.get(statusRole)
    );
  }

  private static String status(Id quoteId) {
    return LOBA_PR_EstadoPropostaTestHelp.stored(quoteId).Status;
  }

  /** The token again, with one thing changed. */
  private static String rebuilt(
    String token,
    String kind,
    Datetime seen,
    Map<String, Object> carga
  ) {
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(token);
    return LOBA_PR_Pedido.build(
      kind ?? parts.acao,
      parts.registo,
      seen ?? parts.visto,
      parts.utilizador,
      carga ?? parts.carga,
      null
    );
  }

  // ─── Each step lands ─────────────────────────────────────────────────

  @IsTest
  static void shouldPresent_WhenTheTokenIsValid() {
    Quote draft = quote(null);
    String token = LOBA_PR_EstadoPropostaTestHelp.token(draft.Id, 'apresentar');

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.save(
      token
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.areEqual(
      LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_PRESENTED),
      status(draft.Id)
    );
    Assert.areEqual('', response.pedido);
    Assert.areEqual('', response.etapaSugerida);
    Assert.areEqual(String.valueOf(draft.Id), response.propostaId);
    Assert.areEqual(draft.QuoteNumber, response.propostaNumero);
    Assert.areEqual(
      LOBA_PR_EstadoPropostaTestHelp.label(
        LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_PRESENTED)
      ),
      response.estado
    );
    Assert.areEqual(1, response.registos.size());
    Assert.areEqual(draft.Id, response.registos[0].Id);
    Assert.isTrue(
      response.resumo.startsWith(
        String.format(
          System.Label.LOBA_PR_EstadoProposta_Gravada,
          new List<String>{ draft.QuoteNumber, response.estado }
        )
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldAcceptWithItsFields_AndOfferTheNextStage() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_FIELDS_AFTER_PRESENTING,
      'Description'
    );
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.STAGE_NEGOTIATE,
      LOBA_PR_EstadoPropostaTestHelp.NEGOTIATION
    );
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);
    LOBA_PR_EstadoProposta.Request review = LOBA_PR_EstadoPropostaTestHelp.request(
      'rever',
      String.valueOf(presented.Id),
      'aceitar'
    );
    review.campos = 'Description: Aprovado pelo banco';

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.save(
      LOBA_PR_EstadoPropostaTestHelp.token(review)
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Quote saved = LOBA_PR_EstadoPropostaTestHelp.stored(presented.Id);
    Assert.areEqual(
      LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_ACCEPTED),
      saved.Status
    );
    Assert.areEqual('Aprovado pelo banco', saved.Description);
    Assert.areEqual(
      LOBA_PR_EstadoPropostaTestHelp.NEGOTIATION,
      response.etapaSugerida
    );
  }

  @IsTest
  static void shouldRefuseWithItsFields_AndOfferNoStage() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_REFUSAL_FIELDS,
      'Description'
    );
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.STAGE_NEGOTIATE,
      LOBA_PR_EstadoPropostaTestHelp.NEGOTIATION
    );
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);
    LOBA_PR_EstadoProposta.Request review = LOBA_PR_EstadoPropostaTestHelp.request(
      'rever',
      String.valueOf(presented.Id),
      'recusar'
    );
    review.campos = 'Description: Preço acima do orçamento';

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.save(
      LOBA_PR_EstadoPropostaTestHelp.token(review)
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Quote saved = LOBA_PR_EstadoPropostaTestHelp.stored(presented.Id);
    Assert.areEqual(
      LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_DENIED),
      saved.Status
    );
    Assert.areEqual('Preço acima do orçamento', saved.Description);
    Assert.areEqual(
      '',
      response.etapaSugerida,
      'Only an acceptance offers a stage'
    );
  }

  @IsTest
  static void shouldOfferNoStage_WhenTheDealIsAlreadyInIt() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.STAGE_NEGOTIATE,
      LOBA_PR_EstadoPropostaTestHelp.NEGOTIATION
    );
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);
    update new Opportunity(
      Id = presented.OpportunityId,
      StageName = LOBA_PR_EstadoPropostaTestHelp.NEGOTIATION
    );

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.save(
      LOBA_PR_EstadoPropostaTestHelp.token(presented.Id, 'aceitar')
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.areEqual('', response.etapaSugerida);
  }

  @IsTest
  static void shouldOfferNoStage_WhenTheOrgNamesNone() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.STAGE_NEGOTIATE, '');
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.save(
      LOBA_PR_EstadoPropostaTestHelp.token(presented.Id, 'aceitar')
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.areEqual('', response.etapaSugerida);
  }

  // ─── What the token must be ──────────────────────────────────────────

  @IsTest
  static void shouldNotSave_WhenThereIsNoToken() {
    Quote draft = quote(null);

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.save(
      null
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_NONE, response.erro);
    Assert.areEqual(draft.Status, status(draft.Id));
  }

  @IsTest
  static void shouldNotSave_WhenTheTokenWasEdited() {
    Quote draft = quote(null);
    String token = LOBA_PR_EstadoPropostaTestHelp.token(draft.Id, 'apresentar');

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.save(
      token.left(token.length() - 3) + 'xyz'
    );

    Assert.areEqual(LOBA_PR_Pedido.ERROR_BROKEN, response.erro);
    Assert.areEqual(draft.Status, status(draft.Id));
  }

  @IsTest
  static void shouldNotSave_WhenTheTokenIsOfAnotherKind() {
    Quote draft = quote(null);
    String token = LOBA_PR_EstadoPropostaTestHelp.token(draft.Id, 'apresentar');

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.save(
      rebuilt(token, LOBA_PR_Pedido.ALTERAR, null, null)
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_OTHER_KIND, response.erro);
    Assert.areEqual(draft.Status, status(draft.Id));
  }

  @IsTest
  static void shouldNotSave_WhenTheTokenHasNoKnownStep() {
    Quote draft = quote(null);
    String token = LOBA_PR_EstadoPropostaTestHelp.token(draft.Id, 'apresentar');

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.save(
      rebuilt(
        token,
        null,
        null,
        new Map<String, Object>{ LOBA_PR_EstadoProposta.KEY_STEP => 'apagar' }
      )
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_BROKEN, response.erro);
    Assert.areEqual(draft.Status, status(draft.Id));
  }

  @IsTest
  static void shouldNotSave_WhenTheTokenIsOfAnotherUser() {
    Quote draft = quote(null);
    String token = LOBA_PR_EstadoPropostaTestHelp.token(draft.Id, 'apresentar');
    User rep = LOBA_PR_TestData.createRep();

    LOBA_PR_EstadoProposta.Response response;
    System.runAs(rep) {
      response = LOBA_PR_EstadoPropostaTestHelp.save(token);
    }

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_OTHER_USER, response.erro);
    Assert.areEqual(draft.Status, status(draft.Id));
  }

  @IsTest
  static void shouldNotSave_WhenTheProposalChangedSinceTheReview() {
    Quote draft = quote(null);
    String token = LOBA_PR_EstadoPropostaTestHelp.token(draft.Id, 'apresentar');

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.save(
      rebuilt(
        token,
        null,
        LOBA_PR_Pedido.parse(token).visto.addMinutes(-5),
        null
      )
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_CHANGED, response.erro);
    Assert.areEqual(draft.Status, status(draft.Id));
  }

  @IsTest
  static void shouldNotSave_WhenTheProposalIsGoneSinceTheReview() {
    Quote draft = quote(null);
    String token = LOBA_PR_EstadoPropostaTestHelp.token(draft.Id, 'apresentar');
    delete draft;

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.save(
      token
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_Pedido.ERROR_CHANGED, response.erro);
  }

  // ─── What changed since the review ───────────────────────────────────

  @IsTest
  static void shouldSayTheDealIsClosed_WhenItWasClosedSinceTheReview() {
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);
    String token = LOBA_PR_EstadoPropostaTestHelp.token(
      presented.Id,
      'aceitar'
    );
    update new Opportunity(
      Id = presented.OpportunityId,
      StageName = LOBA_AC_Config.get(LOBA_AC_Config.STAGE_LOST)
    );

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.save(
      token
    );

    Assert.isFalse(response.sucesso);
    Assert.isTrue(
      response.erro.contains(LOBA_PR_EstadoPropostaTestHelp.DEAL),
      response.erro
    );
    Assert.areNotEqual(LOBA_PR_Pedido.ERROR_CHANGED, response.erro);
    Assert.areEqual(presented.Status, status(presented.Id));
  }

  @IsTest
  static void shouldRefuse_WhenTheStatusMovedSinceTheReview() {
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);
    String token = LOBA_PR_EstadoPropostaTestHelp.token(
      presented.Id,
      'aceitar'
    );
    update new Quote(
      Id = presented.Id,
      Status = LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_DENIED)
    );

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.save(
      token
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_EstadoProposta_JaRespondida,
        new List<String>{
          presented.QuoteNumber,
          LOBA_PR_EstadoPropostaTestHelp.label(
            LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_DENIED)
          )
        }
      ),
      response.erro
    );
    Assert.areEqual(
      LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_DENIED),
      status(presented.Id)
    );
  }

  @IsTest
  static void shouldRefuse_WhenAnApprovalStartedSinceTheReview() {
    Quote draft = quote(null);
    String token = LOBA_PR_EstadoPropostaTestHelp.token(draft.Id, 'apresentar');
    update new Quote(
      Id = draft.Id,
      Status = LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_IN_REVIEW)
    );

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.save(
      token
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_EstadoProposta_EmAprovacao,
        new List<String>{ draft.QuoteNumber }
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldNotWriteTwice_WhenTheSameTokenIsSavedAgain() {
    Quote draft = quote(null);
    String token = LOBA_PR_EstadoPropostaTestHelp.token(draft.Id, 'apresentar');
    LOBA_PR_EstadoProposta.Response first = LOBA_PR_EstadoPropostaTestHelp.save(
      token
    );

    LOBA_PR_EstadoProposta.Response second = LOBA_PR_EstadoPropostaTestHelp.save(
      token
    );

    Assert.isTrue(first.sucesso, '' + first.erro);
    Assert.isFalse(second.sucesso);
    Assert.isNotNull(second.erro);
  }

  // ─── The org refuses ─────────────────────────────────────────────────

  @IsTest
  static void shouldGiveTheOrgsMessageAndWriteNothing_WhenTheOrgRefuses() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_FIELDS_AFTER_PRESENTING,
      'Description'
    );
    Quote presented = quote(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);
    LOBA_PR_EstadoProposta.Request review = LOBA_PR_EstadoPropostaTestHelp.request(
      'rever',
      String.valueOf(presented.Id),
      'aceitar'
    );
    review.campos = 'Description: Aprovado';
    // A value the org cannot take (a text longer than the field): the update is refused as a whole.
    String token = LOBA_PR_EstadoPropostaTestHelp.token(review);
    String tooLong = rebuilt(
      token,
      null,
      null,
      new Map<String, Object>{
        LOBA_PR_EstadoProposta.KEY_STEP => 'aceitar',
        LOBA_PR_EstadoProposta.KEY_FIELDS => new Map<String, Object>{
          'Description' => 'x'.repeat(33000)
        }
      }
    );

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.save(
      tooLong
    );

    Assert.isFalse(response.sucesso);
    Assert.isNotNull(response.erro);
    Assert.isTrue(
      response.erro.startsWith(
        System.Label.LOBA_PR_EstadoProposta_NaoGravada.substringBefore('{0}')
      ),
      response.erro
    );
    Quote saved = LOBA_PR_EstadoPropostaTestHelp.stored(presented.Id);
    Assert.areEqual(presented.Status, saved.Status);
    Assert.isNull(
      saved.Description,
      'The fields are written with the status or not at all'
    );
  }

  // ─── A rep ───────────────────────────────────────────────────────────

  @IsTest
  static void shouldPresentAndAnswer_WhenARepReviewsAndSaves() {
    User rep = LOBA_PR_TestData.createRep();
    Quote draft = quote(null);

    LOBA_PR_EstadoProposta.Response presented;
    LOBA_PR_EstadoProposta.Response accepted;
    System.runAs(rep) {
      LOBA_PR_EstadoProposta.Response review = LOBA_PR_EstadoPropostaTestHelp.review(
        String.valueOf(draft.Id),
        'apresentar'
      );
      Assert.isTrue(review.sucesso, '' + review.erro);
      presented = LOBA_PR_EstadoPropostaTestHelp.save(review.pedido);
      LOBA_PR_EstadoProposta.Response answer = LOBA_PR_EstadoPropostaTestHelp.review(
        String.valueOf(draft.Id),
        'aceitar'
      );
      Assert.isTrue(answer.sucesso, '' + answer.erro);
      accepted = LOBA_PR_EstadoPropostaTestHelp.save(answer.pedido);
    }

    Assert.isTrue(presented.sucesso, '' + presented.erro);
    Assert.isTrue(accepted.sucesso, '' + accepted.erro);
    Assert.areEqual(
      LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_ACCEPTED),
      status(draft.Id)
    );
  }
}
