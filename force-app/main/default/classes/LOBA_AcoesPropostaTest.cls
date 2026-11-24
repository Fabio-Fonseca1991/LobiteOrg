/**
 * Tests for the quote actions after confirmation 3, as the Minimum Access rep: "LOBA Validar proposta", "LOBA Submeter
 * aprovação", "LOBA Comentário da aprovação", "LOBA Estado da proposta", "LOBA Fase da oportunidade", and the quote
 * lookup LOBA_PropostaPesquisa.
 */
@IsTest
private class LOBA_AcoesPropostaTest {
  @TestSetup
  static void setup() {
    LOBA_TestDataPropostas.createRuralProject(
      LOBA_TestDataPropostas.createCatalogue()
    );
  }

  @IsTest
  static void shouldValidateADraft_AndSayWhetherApprovalIsNeeded() {
    User rep = rep(true);
    LOBA_ValidarProposta.Response small;
    LOBA_ValidarProposta.Response big;
    Quote bigQuote;
    System.runAs(rep) {
      small = validate(newQuote(1).QuoteNumber);
      bigQuote = newQuote(3);
      big = validate(bigQuote.Id);
    }

    Assert.isTrue(small.sucesso, 'Erro: ' + small.erro);
    Assert.isFalse(small.precisaAprovacao, '17 800 €');
    Assert.isTrue(small.resumo.contains('podes apresentá-la'), small.resumo);
    Assert.isTrue(
      small.resumo.contains('está ' + LOBA_QuoteStatus.rotulo('Approved')),
      'Under the limits validating approves it, as the path then shows: ' +
      small.resumo
    );
    Assert.isTrue(big.precisaAprovacao, '53 400 €');
    Assert.isTrue(
      big.resumo.contains(
        'Precisa de aprovação do teu gestor antes de a apresentares.\nPagamento: '
      ) && !big.resumo.contains('?'),
      'Says it, then the payment plan, without asking what only the agent or the button does: ' +
      big.resumo
    );
    Assert.isTrue(read(bigQuote.Id).LOBA_Validada__c, 'Validated by the rep');
    // The agent's gate for the standard Submit for Approval action.
    Assert.isTrue(big.podeSubmeter, 'Validated, needs approval, has a manager');
    Assert.areEqual(String.valueOf(bigQuote.Id), big.propostaId, 'Its Id');
    Assert.isFalse(small.podeSubmeter, 'No approval needed');
    Assert.areEqual(
      LOBA_SubmeterAprovacao.ERROR_NOT_NEEDED,
      small.motivoSubmeter,
      'Why not'
    );
  }

  @IsTest
  static void shouldSayWhySubmittingIsNotAllowed_WhenReadingTheDeal() {
    User rep = rep(false);
    Quote big;
    LOBA_LerProposta.Response unvalidated;
    LOBA_LerProposta.Response noManager;
    System.runAs(rep) {
      big = newQuote(3);
      unvalidated = readDeal(LOBA_TestDataPropostas.OPP_RURAL);
      validate(big.Id);
      noManager = readDeal(LOBA_TestDataPropostas.OPP_RURAL);
    }

    Assert.areEqual(String.valueOf(big.Id), unvalidated.propostaId, 'Current');
    Assert.isFalse(unvalidated.podeSubmeter, 'Not validated');
    Assert.areEqual(
      LOBA_SubmeterAprovacao.ERROR_NOT_VALIDATED,
      unvalidated.motivoSubmeter,
      'Why not'
    );
    Assert.isFalse(noManager.podeSubmeter, 'The rep has no manager');
    Assert.areEqual(
      LOBA_SubmeterAprovacao.ERROR_NO_MANAGER,
      noManager.motivoSubmeter,
      'Why not'
    );
  }

  @IsTest
  static void shouldRefuseToValidate_WhenNotADraft() {
    Quote presented = newQuote(1);
    update new Quote(Id = presented.Id, LOBA_Validada__c = true);
    update new Quote(Id = presented.Id, Status = 'Presented');

    Assert.areEqual(
      LOBA_ValidarProposta.ERROR_NOT_DRAFT,
      validate(presented.Id).erro,
      'Presented'
    );
  }

  @IsTest
  static void shouldEndTheValidationWithThePaymentPlan() {
    User rep = rep(true);
    LOBA_ValidarProposta.Response validated;
    System.runAs(rep) {
      validated = validate(newQuote(1).QuoteNumber);
    }

    Assert.isTrue(validated.sucesso, 'Erro: ' + validated.erro);
    Assert.isTrue(
      validated.resumo.contains(
        '\nPagamento: Condição: 30/70 (por omissão) · a 30 dias da data da fatura'
      ),
      validated.resumo
    );
  }

  @IsTest
  static void shouldExplainWhyNot_WhenSubmittingIsNotAllowed() {
    User withManager = rep(true);
    User withoutManager = rep(false);
    Quote notValidated;
    Quote small;
    Quote big;
    System.runAs(withManager) {
      notValidated = newQuote(3);
      small = newQuote(1);
      validate(small.Id);
      big = newQuote(3);
      validate(big.Id);
      Assert.areEqual(
        LOBA_SubmeterAprovacao.ERROR_NOT_VALIDATED,
        submit(notValidated.Id, 'submeter').erro,
        'Not validated'
      );
      Assert.areEqual(
        LOBA_SubmeterAprovacao.ERROR_NOT_NEEDED,
        submit(small.Id, 'submeter').erro,
        'Small'
      );
      Assert.isTrue(submit(big.Id, 'submeter').sucesso, 'Big goes');
      Assert.areEqual(
        LOBA_SubmeterAprovacao.ERROR_PENDING,
        submit(big.Id, 'submeter').erro,
        'Twice'
      );
    }
    Quote orphan;
    System.runAs(withoutManager) {
      orphan = newQuote(3);
      validate(orphan.Id);
      Assert.areEqual(
        LOBA_SubmeterAprovacao.ERROR_NO_MANAGER,
        submit(orphan.Id, 'submeter').erro,
        'No manager'
      );
    }
  }

  @IsTest
  static void shouldSubmitWithTheStandardAction_WhenTheAgentAllowsIt() {
    User rep = rep(true);
    Quote big;
    Flow.Interview.LOBA_Submeter_Aprovacao run;
    System.runAs(rep) {
      big = newQuote(3);
      Assert.isTrue(validate(big.Id).podeSubmeter, 'The agent offers it');
      run = new Flow.Interview.LOBA_Submeter_Aprovacao(
        new Map<String, Object>{ 'propostaId' => String.valueOf(big.Id) }
      );
      run.start();
    }

    Assert.isNull(run.getVariableValue('erro'), 'No error');
    Assert.areEqual('Pending', run.getVariableValue('estado'), 'Sent');
    Assert.areEqual('In Review', read(big.Id).Status, 'In approval');
  }

  @IsTest
  static void shouldRecall_WhenTheRepTakesItBack() {
    User rep = rep(true);
    Quote big;
    LOBA_SubmeterAprovacao.Response recalled;
    System.runAs(rep) {
      big = newQuote(3);
      validate(big.Id);
      submit(big.Id, 'submeter');
      Assert.areEqual('In Review', read(big.Id).Status, 'In approval');
      recalled = submit(big.Id, 'retirar');
    }

    Assert.isTrue(recalled.sucesso, 'Erro: ' + recalled.erro);
    Quote after = read(big.Id);
    Assert.areEqual('Draft', after.Status, 'Back to draft');
    Assert.isFalse(after.LOBA_Validada__c, 'Validate again');
  }

  @IsTest
  static void shouldSayItInPortuguese_WhenTheRecallIsRefused() {
    User submitter = rep(true);
    User other = rep(true);
    Quote big;
    System.runAs(submitter) {
      big = newQuote(3);
      validate(big.Id);
      submit(big.Id, 'submeter');
    }
    LOBA_SubmeterAprovacao.Response recalled;
    System.runAs(other) {
      recalled = submit(big.Id, 'retirar');
    }

    Assert.isFalse(recalled.sucesso, 'Only the submitter takes it back');
    Assert.areEqual(
      'Não foi possível retirar a proposta da aprovação: só quem a submeteu a pode retirar; o gestor pode rejeitá-la.',
      recalled.erro,
      'pt-PT, without the platform text'
    );
    Assert.areEqual('In Review', read(big.Id).Status, 'Still in approval');
  }

  @IsTest
  static void shouldGiveTheManagersComment_WhenRejected() {
    User rep = rep(true);
    Quote big;
    System.runAs(rep) {
      big = newQuote(3);
      validate(big.Id);
      Assert.isTrue(
        comment(big.Id).comentario.startsWith('Ainda sem decisão'),
        comment(big.Id).comentario
      );
      submit(big.Id, 'submeter');
    }
    decide(big.Id, 'Reject', 'Desconto alto demais.');

    LOBA_ComentarioAprovacao.Response answer;
    System.runAs(rep) {
      answer = comment(big.Id);
    }

    Assert.isTrue(answer.comentario.contains('Rejeitada'), answer.comentario);
    Assert.isTrue(
      answer.comentario.contains('«Desconto alto demais.»'),
      answer.comentario
    );
  }

  @IsTest
  static void shouldSaySemComentario_WhenApprovedWithoutOne() {
    User rep = rep(true);
    Quote big;
    System.runAs(rep) {
      big = newQuote(3);
      validate(big.Id);
      submit(big.Id, 'submeter');
    }
    decide(big.Id, 'Approve', null);

    Assert.isTrue(
      comment(big.Id).comentario.contains('sem comentário'),
      comment(big.Id).comentario
    );
  }

  @IsTest
  static void shouldSayTheApprovalNoLongerHolds_WhenTheQuoteChangedAfterIt() {
    // Fábio, 2026-11-02 (D3): a change after the approval sends the quote back to Draft, while the approval history
    // keeps the old decision, which must not read as the current one.
    User rep = rep(true);
    Quote big;
    System.runAs(rep) {
      big = newQuote(3);
      validate(big.Id);
      submit(big.Id, 'submeter');
    }
    decide(big.Id, 'Approve', 'OK');
    update new QuoteLineItem(
      Id = [SELECT Id FROM QuoteLineItem WHERE QuoteId = :big.Id]
      .Id,
      Quantity = 4
    );

    String answer;
    System.runAs(rep) {
      answer = comment(big.Id).comentario;
    }

    Assert.isTrue(answer.startsWith('Aprovada por '), 'The history: ' + answer);
    Assert.isTrue(answer.contains('deixou de valer'), 'Undone: ' + answer);
    Assert.isTrue(
      answer.contains('ainda não foi validada nem submetida'),
      'What it needs now: ' + answer
    );
  }

  @IsTest
  static void shouldReadTheQuote_WhenThereIsNoApprovalHistory() {
    User rep = rep(true);
    Quote small;
    Quote big;
    Quote loaded;
    System.runAs(rep) {
      small = newQuote(1);
      big = newQuote(3);
      loaded = newQuote(3);
      validate(loaded.Id);
    }
    // Approved before Passo 7, as the sample data loads Grande Real: Aprovada ticked, no approval history.
    update new Quote(Id = loaded.Id, LOBA_Aprovada__c = true);

    String notNeeded;
    String notValidated;
    String approved;
    System.runAs(rep) {
      notNeeded = comment(small.Id).comentario;
      notValidated = comment(big.Id).comentario;
      approved = comment(loaded.Id).comentario;
    }

    Assert.isTrue(notNeeded.startsWith('Sem aprovação'), notNeeded);
    Assert.isTrue(notNeeded.contains('40 000 €'), 'The limits: ' + notNeeded);
    Assert.isTrue(
      notValidated.contains('ainda não foi validada nem submetida'),
      notValidated
    );
    Assert.isTrue(approved.startsWith('Aprovada'), approved);
    Assert.isFalse(
      approved.contains('não foi submetida'),
      'Never says an approved quote was not submitted: ' + approved
    );
  }

  @IsTest
  static void shouldPresentAndDenyWithTheReasonInTheRepsWords() {
    User rep = rep(true);
    Quote small;
    LOBA_EstadoProposta.Response presented;
    LOBA_EstadoProposta.Response denied;
    LOBA_EstadoProposta.Response unclear;
    System.runAs(rep) {
      small = newQuote(1);
      validate(small.Id);
      presented = state(small.Id, 'apresentada', null, null);
      unclear = state(small.Id, 'recusada', 'não sei bem', 'Vai pensar.');
      denied = state(
        small.Id,
        'recusada',
        'achou caro',
        'Achou caro face ao orçamento.'
      );
    }

    Assert.isTrue(presented.sucesso, 'Erro: ' + presented.erro);
    Assert.isTrue(presented.resumo.contains('válida até'), presented.resumo);
    Assert.areEqual('Proposta', presented.fase, 'The stage it proposes');
    Assert.isTrue(
      presented.resumo.endsWith(
        ' Proponho mudar a oportunidade de Levantamento técnico para Proposta. Mudo?'
      ),
      presented.resumo
    );
    Assert.areEqual('Perdida', denied.fase, 'Denied proposes Perdida');
    Assert.isTrue(
      denied.resumo.contains('para Perdida (motivo: Preço). Mudo?'),
      denied.resumo
    );
    Assert.isFalse(unclear.sucesso, 'Unknown reason');
    Assert.isTrue(
      unclear.erro.startsWith('Não percebi o motivo'),
      unclear.erro
    );
    Assert.isTrue(denied.sucesso, 'Erro: ' + denied.erro);
    Quote after = [
      SELECT Status, LOBA_Motivo_Recusa__c, LOBA_Palavras_Cliente__c
      FROM Quote
      WHERE Id = :small.Id
    ];
    Assert.areEqual('Denied', after.Status, 'Denied');
    Assert.areEqual('Preco', after.LOBA_Motivo_Recusa__c, '«caro» is price');
    Assert.areEqual(
      'Achou caro face ao orçamento.',
      after.LOBA_Palavras_Cliente__c,
      'His words'
    );
  }

  @IsTest
  static void shouldReadTheReasonFromWholeWords_AndAskBackWhenTwoFit() {
    Assert.areEqual(
      new List<String>{ 'Preco' },
      LOBA_EstadoProposta.reasons('achou caro'),
      '«caro»'
    );
    Assert.areEqual(
      new List<String>{ 'Preco' },
      LOBA_EstadoProposta.reasons('não gostou do prazo de pagamento'),
      'Payment terms are price, not delivery'
    );
    Assert.areEqual(
      new List<String>{ 'Prazo de entrega' },
      LOBA_EstadoProposta.reasons('por causa do prazo'),
      'A deadline'
    );
    Assert.areEqual(
      new List<String>{ 'Concorrencia' },
      LOBA_EstadoProposta.reasons('adiantou-se outro fornecedor'),
      '«adiantou» is not «adiou»'
    );
    Assert.areEqual(
      new List<String>{ 'Projeto adiado' },
      LOBA_EstadoProposta.reasons('adiaram a obra'),
      '«adiaram»'
    );
    Assert.areEqual(
      new List<String>{ 'Preco' },
      LOBA_EstadoProposta.reasons('achou caro para o que gasta'),
      '«gasta» says nothing about energy'
    );
    Assert.isTrue(
      LOBA_EstadoProposta.reasons('não querem gastar mais').isEmpty(),
      'Unclear: asked back'
    );
    Assert.areEqual(
      new List<String>{ 'Prazo de entrega', 'Eficiencia energetica' },
      LOBA_EstadoProposta.reasons('demora muito e consome muita energia'),
      'Two reasons'
    );

    Quote small = newQuote(1);
    update new Quote(Id = small.Id, LOBA_Validada__c = true);
    update new Quote(Id = small.Id, Status = 'Presented');
    LOBA_EstadoProposta.Response two = state(
      small.Id,
      'recusada',
      'demora muito e consome muita energia',
      'Não serve.'
    );

    Assert.isFalse(two.sucesso, 'Asked back, not guessed');
    Assert.areEqual(
      'O motivo pode ser Prazo de entrega ou Eficiência energética: qual foi?',
      two.erro,
      'Both named'
    );
    Assert.areEqual('Presented', read(small.Id).Status, 'Nothing written');
  }

  @IsTest
  static void shouldSayWhatWillBeRecorded_WithoutRecording_WhenReviewing() {
    Quote small = newQuote(1);
    update new Quote(Id = small.Id, LOBA_Validada__c = true);
    update new Quote(Id = small.Id, Status = 'Presented');

    LOBA_EstadoProposta.Response denied = review(
      small.Id,
      'recusaram',
      'acharam caro',
      '  Achou caro.  '
    );
    LOBA_EstadoProposta.Response noWords = review(
      small.Id,
      'recusada',
      'caro',
      ''
    );
    LOBA_EstadoProposta.Response accepted = review(
      small.Id,
      'aceitou',
      null,
      null
    );

    Assert.isTrue(denied.sucesso, 'Erro: ' + denied.erro);
    Assert.areEqual('recusada', denied.estadoLido, 'State to record');
    Assert.areEqual('Preco', denied.motivoLido, 'Reason to record');
    Assert.areEqual('Achou caro.', denied.palavrasLidas, 'Words to record');
    Assert.areEqual(
      'Vou registar: proposta nº ' +
        small.QuoteNumber +
        ' recusada (Preço): «Achou caro.».',
      denied.resumo,
      'One line for the OK'
    );
    Assert.areEqual(
      LOBA_EstadoProposta.ERROR_WORDS,
      noWords.erro,
      'The client\'s words are asked before the OK'
    );
    Assert.areEqual('aceite', accepted.estadoLido, 'Accepted');
    Assert.areEqual('Presented', read(small.Id).Status, 'Nothing recorded');

    LOBA_EstadoProposta.Response recorded = state(
      small.Id,
      denied.estadoLido,
      denied.motivoLido,
      denied.palavrasLidas
    );
    Assert.isTrue(recorded.sucesso, 'Erro: ' + recorded.erro);
    Assert.areEqual('8 · Recusada', recorded.etapa, 'The step it moves to');
    Assert.areEqual('8R', recorded.etapaCodigo, 'And its neutral code');
  }

  @IsTest
  static void shouldGiveTheStepTextAndCode_WhenPresentingAndAccepting() {
    Quote small = newQuote(1);
    update new Quote(Id = small.Id, LOBA_Validada__c = true);

    LOBA_EstadoProposta.Response presented = state(
      small.Id,
      'apresentada',
      null,
      null
    );
    LOBA_EstadoProposta.Response accepted = state(
      small.Id,
      'aceitou',
      null,
      null
    );

    Assert.isTrue(presented.sucesso, 'Erro: ' + presented.erro);
    Assert.areEqual('7 · Apresentada', presented.etapa, 'Presented text');
    Assert.areEqual('7', presented.etapaCodigo, 'Presented code');
    Assert.isTrue(accepted.sucesso, 'Erro: ' + accepted.erro);
    Assert.areEqual('8 · Aceite', accepted.etapa, 'Accepted text');
    Assert.areEqual('8A', accepted.etapaCodigo, 'Accepted code');
  }

  @IsTest
  static void shouldReadTheStepText_FromConfiguration_AndKeepTheCode() {
    LOBA_Config.setText('Passo_Proposta_7', 'Enviada ao cliente');
    Quote small = newQuote(1);
    update new Quote(Id = small.Id, LOBA_Validada__c = true);

    LOBA_EstadoProposta.Response presented = state(
      small.Id,
      'apresentada',
      null,
      null
    );

    Assert.isTrue(presented.sucesso, 'Erro: ' + presented.erro);
    Assert.areEqual('Enviada ao cliente', presented.etapa, 'Configured text');
    Assert.areEqual('7', presented.etapaCodigo, 'The code does not change');
  }

  @IsTest
  static void shouldGiveTheRulesMessage_WhenPresentingANotValidatedQuote() {
    Quote small = newQuote(1);

    LOBA_EstadoProposta.Response response = state(
      small.Id,
      'apresentada',
      null,
      null
    );

    Assert.isFalse(response.sucesso, 'Blocked by the rule');
    Assert.areEqual(
      'Valida a proposta e, acima dos limites, pede aprovação antes de a apresentar.',
      response.erro,
      'Message'
    );
  }

  @IsTest
  static void shouldProposeAndMoveTheStage_FromTheQuote() {
    User rep = rep(true);
    Quote small;
    LOBA_FaseOportunidade.Response proposed;
    LOBA_FaseOportunidade.Response moved;
    LOBA_FaseOportunidade.Response lost;
    System.runAs(rep) {
      small = newQuote(1);
      validate(small.Id);
      state(small.Id, 'apresentada', null, null);
      Opportunity deal = [
        SELECT Id
        FROM Opportunity
        WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
      ];
      update new Opportunity(Id = deal.Id, SyncedQuoteId = small.Id);
      proposed = stage('propor');
      moved = stage('mudar');
      state(small.Id, 'recusada', 'adiaram o projeto', 'Fica para o ano.');
      lost = stage('propor');
    }

    Assert.areEqual('Proposta', proposed.fase, proposed.resumo);
    Assert.isTrue(moved.sucesso, 'Erro: ' + moved.erro);
    Assert.areEqual(
      'Proposta',
      [
        SELECT StageName
        FROM Opportunity
        WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
      ]
      .StageName,
      'Moved'
    );
    Assert.areEqual('Perdida', lost.fase, lost.resumo);
    Assert.isTrue(lost.resumo.contains('Projeto adiado'), lost.resumo);
  }

  @IsTest
  static void shouldProposeNegociacao_ForAPresentedContract() {
    Opportunity contract = LOBA_TestDataFactory.newOpportunity(
      'Teste Contrato Proposta',
      [
        SELECT AccountId
        FROM Opportunity
        WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
      ]
      .AccountId,
      LOBA_TestDataFactory.RT_CONTRACT,
      'Renovação',
      Date.today().addDays(30)
    );
    contract.Pricebook2Id = Test.getStandardPricebookId();
    insert contract;
    Quote q = new Quote(
      Name = 'Contrato',
      OpportunityId = contract.Id,
      Pricebook2Id = Test.getStandardPricebookId(),
      Status = 'Draft'
    );
    insert q;
    update new Quote(Id = q.Id, LOBA_Validada__c = true);
    update new Quote(Id = q.Id, Status = 'Presented');
    update new Opportunity(Id = contract.Id, SyncedQuoteId = q.Id);

    LOBA_FaseOportunidade.Request request = new LOBA_FaseOportunidade.Request();
    request.oportunidade = contract.Id;
    request.modo = 'propor';
    LOBA_FaseOportunidade.Response response = LOBA_FaseOportunidade.fase(
      new List<LOBA_FaseOportunidade.Request>{ request }
    )[0];

    Assert.areEqual('Negociação', response.fase, response.resumo);
  }

  @IsTest
  static void shouldFindTheDealsLatestQuote_WhenAskedByTheDealsName() {
    Quote first = newQuote(1);
    Quote second = newQuote(2);
    update new Quote(Id = first.Id, LOBA_Substituida__c = true);

    LOBA_PropostaPesquisa.Encontrada found = LOBA_PropostaPesquisa.find(
      LOBA_TestDataPropostas.OPP_RURAL
    );

    Assert.areEqual(second.Id, found.proposta.Id, 'The current version');
    Assert.isNull(
      LOBA_PropostaPesquisa.find('Nada parecido').proposta,
      'Not found'
    );
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static User rep(Boolean withManager) {
    User u = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    if (withManager) {
      System.runAs(new User(Id = UserInfo.getUserId())) {
        update new User(Id = u.Id, ManagerId = UserInfo.getUserId());
      }
    }
    return u;
  }

  private static Quote newQuote(Integer ovens) {
    Opportunity deal = [
      SELECT Id
      FROM Opportunity
      WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
    ];
    Quote q = new Quote(
      Name = 'Teste ações',
      OpportunityId = deal.Id,
      Pricebook2Id = Test.getStandardPricebookId(),
      Status = 'Draft'
    );
    insert q;
    PricebookEntry oven = [
      SELECT Id, Product2Id, UnitPrice
      FROM PricebookEntry
      WHERE Product2.ProductCode = 'LOBA-CF-02'
    ];
    insert new QuoteLineItem(
      QuoteId = q.Id,
      PricebookEntryId = oven.Id,
      Product2Id = oven.Product2Id,
      Quantity = ovens,
      UnitPrice = oven.UnitPrice
    );
    return [SELECT Id, QuoteNumber FROM Quote WHERE Id = :q.Id];
  }

  private static LOBA_LerProposta.Response readDeal(String deal) {
    LOBA_LerProposta.Request request = new LOBA_LerProposta.Request();
    request.oportunidade = deal;
    return LOBA_LerProposta.ler(
      new List<LOBA_LerProposta.Request>{ request }
    )[0];
  }

  private static Quote read(Id quoteId) {
    return [SELECT Status, LOBA_Validada__c FROM Quote WHERE Id = :quoteId];
  }

  private static LOBA_ValidarProposta.Response validate(String quote) {
    LOBA_ValidarProposta.Request request = new LOBA_ValidarProposta.Request();
    request.proposta = quote;
    return LOBA_ValidarProposta.validar(
      new List<LOBA_ValidarProposta.Request>{ request }
    )[0];
  }

  private static LOBA_SubmeterAprovacao.Response submit(
    String quote,
    String mode
  ) {
    LOBA_SubmeterAprovacao.Request request = new LOBA_SubmeterAprovacao.Request();
    request.proposta = quote;
    request.modo = mode;
    return LOBA_SubmeterAprovacao.submeter(
      new List<LOBA_SubmeterAprovacao.Request>{ request }
    )[0];
  }

  private static LOBA_ComentarioAprovacao.Response comment(String quote) {
    LOBA_ComentarioAprovacao.Request request = new LOBA_ComentarioAprovacao.Request();
    request.proposta = quote;
    return LOBA_ComentarioAprovacao.ler(
      new List<LOBA_ComentarioAprovacao.Request>{ request }
    )[0];
  }

  private static LOBA_EstadoProposta.Response state(
    String quote,
    String status,
    String reason,
    String words
  ) {
    LOBA_EstadoProposta.Request request = new LOBA_EstadoProposta.Request();
    request.proposta = quote;
    request.estado = status;
    request.motivo = reason;
    request.palavras = words;
    return LOBA_EstadoProposta.mudar(
      new List<LOBA_EstadoProposta.Request>{ request }
    )[0];
  }

  private static LOBA_EstadoProposta.Response review(
    String quote,
    String status,
    String reason,
    String words
  ) {
    LOBA_EstadoProposta.Request request = new LOBA_EstadoProposta.Request();
    request.proposta = quote;
    request.estado = status;
    request.motivo = reason;
    request.palavras = words;
    request.modo = 'rever';
    return LOBA_EstadoProposta.mudar(
      new List<LOBA_EstadoProposta.Request>{ request }
    )[0];
  }

  private static LOBA_FaseOportunidade.Response stage(String mode) {
    LOBA_FaseOportunidade.Request request = new LOBA_FaseOportunidade.Request();
    request.oportunidade = LOBA_TestDataPropostas.OPP_RURAL;
    request.modo = mode;
    return LOBA_FaseOportunidade.fase(
      new List<LOBA_FaseOportunidade.Request>{ request }
    )[0];
  }

  private static void decide(Id quoteId, String action, String note) {
    Approval.ProcessWorkitemRequest request = new Approval.ProcessWorkitemRequest();
    request.setWorkitemId(
      [
        SELECT Id
        FROM ProcessInstanceWorkitem
        WHERE ProcessInstance.TargetObjectId = :quoteId
      ]
      .Id
    );
    request.setAction(action);
    request.setComments(note);
    Approval.process(request);
  }
}
