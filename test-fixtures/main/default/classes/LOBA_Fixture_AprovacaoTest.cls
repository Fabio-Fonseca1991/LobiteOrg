/**
 * Never packaged. Runs the two approval actions (LOBA_PR_Aprovacao, LOBA_PR_DecidirAprovacao) against the fixture approval
 * process, with no double: the real Approval.process answers. Only for a scratch org that has the fixtures deployed.
 *
 * What the fixture process is: a Quote whose name starts with LOBA_FIXTURE_ enters; the opportunity's owner may submit;
 * one step whose approver the submitter picks at submit time (so the product, which never names an approver, cannot
 * submit to it: the platform says the approver is missing, and the action says so). The tests therefore submit through
 * LOBA_Fixture_Observador, as the user the process needs, and let the actions do everything else.
 */
@IsTest
private class LOBA_Fixture_AprovacaoTest {
  private static Quote fixtureQuote(String name) {
    Opportunity deal = new Opportunity(
      Name = 'LOBA_FIXTURE_OPP ' + name,
      StageName = [
        SELECT MasterLabel
        FROM OpportunityStage
        WHERE IsActive = TRUE AND IsClosed = FALSE
        LIMIT 1
      ]
      .MasterLabel,
      CloseDate = Date.today().addDays(30)
    );
    insert deal;
    Quote created = new Quote(Name = name, OpportunityId = deal.Id);
    insert created;
    return [
      SELECT Id, QuoteNumber, OpportunityId, SystemModstamp
      FROM Quote
      WHERE Id = :created.Id
    ];
  }

  private static Id submitTo(Quote target, Id approver) {
    String answer = LOBA_Fixture_Observador.submit(
      target.Id,
      approver,
      'enviada no teste',
      true
    );
    Assert.isTrue(answer.contains('isSuccess=true'), answer);
    Id item = LOBA_Fixture_Observador.workItem(target.Id);
    Assert.isNotNull(item, 'o item de trabalho pendente');
    return item;
  }

  private static String nameOf(Id userId) {
    return [SELECT Name FROM User WHERE Id = :userId].Name;
  }

  private static String numberOf(Quote target) {
    return target.QuoteNumber;
  }

  private static LOBA_PR_Aprovacao.Response send(Id quoteId, String mode) {
    LOBA_PR_Aprovacao.Request request = new LOBA_PR_Aprovacao.Request();
    request.proposta = quoteId;
    request.modo = mode;
    request.comentario = 'no teste';
    return LOBA_PR_Aprovacao.tratar(
      new List<LOBA_PR_Aprovacao.Request>{ request }
    )[0];
  }

  private static LOBA_PR_DecidirAprovacao.Response decide(
    String mode,
    Id quoteId,
    String decision,
    String comment,
    String token
  ) {
    LOBA_PR_DecidirAprovacao.Request request = new LOBA_PR_DecidirAprovacao.Request();
    request.modo = mode;
    request.proposta = quoteId;
    request.decisao = decision;
    request.comentario = comment;
    request.pedido = token;
    return LOBA_PR_DecidirAprovacao.decidir(
      new List<LOBA_PR_DecidirAprovacao.Request>{ request }
    )[0];
  }

  private static String statusOf(Quote target) {
    return [
      SELECT Status
      FROM ProcessInstance
      WHERE TargetObjectId = :target.Id
      ORDER BY CreatedDate DESC
      LIMIT 1
    ]
    .Status;
  }

  // ─── Sending, against the real platform ─────────────────────────────

  @IsTest
  static void shouldSayTheApproverIsMissing_WhenTheProcessAsksTheSubmitterToChoose() {
    Quote target = fixtureQuote('LOBA_FIXTURE_ENVIO');

    LOBA_PR_Aprovacao.Response response = send(target.Id, 'enviar');

    Assert.isFalse(response.sucesso);
    Assert.isTrue(response.erro.contains('nextApproverIds'), response.erro);
    Assert.isNull(LOBA_Fixture_Observador.workItem(target.Id));
  }

  @IsTest
  static void shouldExplainBothCauses_WhenTheQuoteIsOutsideTheEntryCriteria() {
    Quote target = fixtureQuote('Proposta fora do processo');

    LOBA_PR_Aprovacao.Response response = send(target.Id, 'enviar');

    Assert.isFalse(response.sucesso);
    Assert.isTrue(
      response.erro.startsWith(
        String.format(
          System.Label.LOBA_PR_Aprovacao_SemProcesso,
          new List<String>{ numberOf(target) }
        )
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldNameTheOwner_WhenARepSendsTheAdministratorsQuote() {
    String owner = UserInfo.getName();
    Quote target = fixtureQuote('LOBA_FIXTURE_DOUTRO');
    User rep = LOBA_PR_TestData.createRep();

    LOBA_PR_Aprovacao.Response response;
    System.runAs(rep) {
      response = send(target.Id, 'enviar');
    }

    Assert.isFalse(response.sucesso);
    Assert.isTrue(
      response.erro.startsWith(
        String.format(
          System.Label.LOBA_PR_Aprovacao_SemProcesso,
          new List<String>{ numberOf(target) }
        )
      ),
      response.erro
    );
    Assert.isTrue(response.erro.contains(owner), response.erro);
  }

  @IsTest
  static void shouldRefuseToSendAndSayWhoDecides_WhenTheQuoteIsAlreadyInApproval() {
    Quote target = fixtureQuote('LOBA_FIXTURE_JA');
    User rep = LOBA_PR_TestData.createRep();
    submitTo(target, rep.Id);

    LOBA_PR_Aprovacao.Response response = send(target.Id, 'enviar');

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Aprovacao_JaEmAprovacaoPara,
        new List<String>{ numberOf(target), nameOf(rep.Id) }
      ),
      response.erro
    );
  }

  // ─── Taking back ────────────────────────────────────────────────────

  @IsTest
  static void shouldTakeTheQuoteBack_WhenTheSenderAsks() {
    Quote target = fixtureQuote('LOBA_FIXTURE_RETIRAR');
    User rep = LOBA_PR_TestData.createRep();
    submitTo(target, rep.Id);

    LOBA_PR_Aprovacao.Response response = send(target.Id, 'retirar');

    Assert.isTrue(response.sucesso, 'erro: ' + response.erro);
    Assert.isTrue(
      response.resumo.startsWith(
        String.format(
          System.Label.LOBA_PR_Aprovacao_Retirada,
          new List<String>{ numberOf(target) }
        )
      ),
      response.resumo
    );
    Assert.isNull(LOBA_Fixture_Observador.workItem(target.Id));
    Assert.areEqual('Removed', statusOf(target));
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Aprovacao_NaoEstaEmAprovacao,
        new List<String>{ numberOf(target) }
      ),
      send(target.Id, 'retirar').erro
    );
  }

  @IsTest
  static void shouldSayWhoSentIt_WhenSomeoneElseTriesToTakeItBack() {
    Quote target = fixtureQuote('LOBA_FIXTURE_OUTRO');
    User approver = LOBA_PR_TestData.createRep();
    submitTo(target, approver.Id);

    LOBA_PR_Aprovacao.Response response;
    System.runAs(approver) {
      response = send(target.Id, 'retirar');
    }

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Aprovacao_SoQuemEnviou,
        new List<String>{ numberOf(target), nameOf(UserInfo.getUserId()) }
      ),
      response.erro
    );
    Assert.isNotNull(LOBA_Fixture_Observador.workItem(target.Id));
  }

  // ─── Deciding ───────────────────────────────────────────────────────

  @IsTest
  static void shouldApprove_WhenTheStepIsAssignedToTheAdministratorWhoTalks() {
    Quote target = fixtureQuote('LOBA_FIXTURE_APROVAR');
    submitTo(target, UserInfo.getUserId());

    LOBA_PR_DecidirAprovacao.Response listed = decide(
      'listar',
      null,
      null,
      null,
      null
    );
    Assert.areEqual(1, listed.total, listed.resumo);
    Assert.areEqual(target.Id, listed.registos[0].Id);

    LOBA_PR_DecidirAprovacao.Response reviewed = decide(
      'rever',
      target.Id,
      'aprovar',
      'pode seguir',
      null
    );
    Assert.isTrue(reviewed.sucesso, 'erro: ' + reviewed.erro);
    Assert.areEqual('Pending', statusOf(target), 'rever não grava nada');

    LOBA_PR_DecidirAprovacao.Response saved = decide(
      'gravar',
      null,
      null,
      null,
      reviewed.pedido
    );

    Assert.isTrue(saved.sucesso, 'erro: ' + saved.erro);
    Assert.areEqual('Approved', statusOf(target));
    Assert.isTrue(
      saved.resumo.startsWith(
        String.format(
          System.Label.LOBA_PR_Decidir_Aprovada,
          new List<String>{ numberOf(target), UserInfo.getName() }
        )
      ),
      saved.resumo
    );
    Assert.areEqual(
      0,
      decide('listar', null, null, null, null).total,
      'já não espera por ninguém'
    );
  }

  @IsTest
  static void shouldApproveAndKeepTheComment_WhenARepIsTheAssignedApprover() {
    Quote target = fixtureQuote('LOBA_FIXTURE_REP');
    User rep = LOBA_PR_TestData.createRep();
    submitTo(target, rep.Id);

    LOBA_PR_DecidirAprovacao.Response reviewed;
    LOBA_PR_DecidirAprovacao.Response saved;
    LOBA_PR_DecidirAprovacao.Response listed;
    System.runAs(rep) {
      listed = decide('listar', null, null, null, null);
      reviewed = decide('rever', target.Id, 'aprovar', 'pode seguir', null);
      Assert.areEqual('Pending', statusOf(target), 'rever não grava nada');
      saved = decide('gravar', null, null, null, reviewed.pedido);
    }

    Assert.areEqual(1, listed.total, listed.resumo);
    Assert.isTrue(reviewed.sucesso, 'erro: ' + reviewed.erro);
    Assert.isTrue(saved.sucesso, 'erro: ' + saved.erro);
    Assert.areEqual('Approved', statusOf(target));
    Assert.isNull(LOBA_Fixture_Observador.workItem(target.Id));
    Assert.areEqual(
      1,
      [
        SELECT COUNT()
        FROM ProcessInstanceStep
        WHERE
          ProcessInstance.TargetObjectId = :target.Id
          AND StepStatus = 'Approved'
          AND Comments = 'pode seguir'
      ]
    );
  }

  @IsTest
  static void shouldRejectWithTheReason_WhenARepIsTheAssignedApprover() {
    Quote target = fixtureQuote('LOBA_FIXTURE_REJEITAR');
    User rep = LOBA_PR_TestData.createRep();
    submitTo(target, rep.Id);

    LOBA_PR_DecidirAprovacao.Response withoutReason;
    LOBA_PR_DecidirAprovacao.Response reviewed;
    LOBA_PR_DecidirAprovacao.Response saved;
    System.runAs(rep) {
      withoutReason = decide('rever', target.Id, 'rejeitar', null, null);
      reviewed = decide('rever', target.Id, 'rejeitar', 'desconto alto', null);
      saved = decide('gravar', null, null, null, reviewed.pedido);
    }

    Assert.isFalse(withoutReason.sucesso);
    Assert.isTrue(saved.sucesso, 'erro: ' + saved.erro);
    Assert.areEqual('Rejected', statusOf(target));
    Assert.areEqual(
      1,
      [
        SELECT COUNT()
        FROM ProcessInstanceStep
        WHERE
          ProcessInstance.TargetObjectId = :target.Id
          AND StepStatus = 'Rejected'
          AND Comments = 'desconto alto'
      ]
    );
  }

  @IsTest
  static void shouldRefuseToDecideForSomeoneElse_EvenForAnAdministrator() {
    Quote target = fixtureQuote('LOBA_FIXTURE_ALHEIO');
    User approver = LOBA_PR_TestData.createRep();
    Id item = submitTo(target, approver.Id);

    LOBA_PR_DecidirAprovacao.Response listed = decide(
      'listar',
      null,
      null,
      null,
      null
    );
    LOBA_PR_DecidirAprovacao.Response reviewed = decide(
      'rever',
      target.Id,
      'aprovar',
      null,
      null
    );
    String forced = LOBA_PR_Pedido.build(
      LOBA_PR_Pedido.DECISAO,
      target.Id,
      target.SystemModstamp,
      UserInfo.getUserId(),
      new Map<String, Object>{ 'decisao' => 'aprovar', 'comentario' => null },
      String.valueOf(item)
    );
    LOBA_PR_DecidirAprovacao.Response saved = decide(
      'gravar',
      null,
      null,
      null,
      forced
    );

    Assert.areEqual(0, listed.total);
    Assert.isFalse(reviewed.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Decidir_EsperaPorOutro,
        new List<String>{ numberOf(target), nameOf(approver.Id) }
      ),
      reviewed.erro
    );
    Assert.isFalse(saved.sucesso);
    Assert.areEqual(reviewed.erro, saved.erro);
    Assert.areEqual('Pending', statusOf(target));
    Assert.areEqual(item, LOBA_Fixture_Observador.workItem(target.Id));
  }

  @IsTest
  static void shouldRefuseTheSave_WhenTheStepWasDecidedAfterThePreview() {
    Quote target = fixtureQuote('LOBA_FIXTURE_VELHO');
    Id item = submitTo(target, UserInfo.getUserId());
    LOBA_PR_DecidirAprovacao.Response reviewed = decide(
      'rever',
      target.Id,
      'aprovar',
      null,
      null
    );
    Assert.isTrue(reviewed.sucesso, 'erro: ' + reviewed.erro);
    String answer = LOBA_Fixture_Observador.decide(item, 'Approve', 'já', true);
    Assert.isTrue(answer.contains('isSuccess=true'), answer);

    LOBA_PR_DecidirAprovacao.Response saved = decide(
      'gravar',
      null,
      null,
      null,
      reviewed.pedido
    );

    Assert.isFalse(saved.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Decidir_JaDecidida,
        new List<String>{ numberOf(target) }
      ),
      saved.erro
    );
  }
}
