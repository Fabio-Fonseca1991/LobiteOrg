/**
 * Tests for LOBA_DecisaoAprovacao (Passo 7): the bell the rep gets when his manager decides a quote in approval. The
 * approvals are real (the process LOBA_Aprovacao_Proposta: submit as the rep, decide as his manager). A test cannot
 * read sent notifications, so the class keeps the bells it decided in the transaction.
 */
@IsTest
private class LOBA_DecisaoAprovacaoTest {
  @TestSetup
  static void setup() {
    LOBA_TestDataPropostas.createRuralProject(
      LOBA_TestDataPropostas.createCatalogue()
    );
  }

  @IsTest
  static void shouldTellApprovedRejectedOrNothing_FromTheChangeAndWhoMadeIt() {
    Id rep = UserInfo.getUserId();
    Id manager = User.SObjectType.getDescribe().getKeyPrefix() + '000000000001';

    Assert.areEqual(
      LOBA_DecisaoAprovacao.APROVADA,
      decided('In Review', 'Approved', rep, manager),
      'The manager approved'
    );
    Assert.areEqual(
      LOBA_DecisaoAprovacao.REJEITADA,
      decided('In Review', 'Draft', rep, manager),
      'The manager rejected: back to draft by someone else'
    );
    Assert.isNull(
      decided('In Review', 'Draft', rep, rep),
      'The rep recalled it himself'
    );
    Assert.isNull(
      decided('Draft', 'Approved', rep, rep),
      'Validated under the limits: no manager decided'
    );
    Assert.isNull(
      decided('Approved', 'Draft', rep, manager),
      'Changed after the approval: not a decision'
    );
    Assert.isNull(
      decided('In Review', 'In Review', rep, manager),
      'Still waiting'
    );
    Assert.isNull(
      LOBA_DecisaoAprovacao.decisao(
        null,
        new Quote(Status = 'Approved', OwnerId = rep),
        manager
      ),
      'No earlier state: nothing to compare'
    );
  }

  @IsTest
  static void shouldRingTheRep_WhenHisManagerApproves() {
    User rep = repWithManager();
    Quote big;
    System.runAs(rep) {
      big = newQuote(3);
      validate(big.Id);
      Approval.process(submitRequest(big.Id));
    }
    Assert.isTrue(
      LOBA_DecisaoAprovacao.avisos.isEmpty(),
      'Sending to approval rings nothing'
    );

    Approval.process(decision(big.Id, 'Approve'));

    Assert.areEqual('Approved', read(big.Id).Status, 'Approved');
    Assert.areEqual(1, LOBA_DecisaoAprovacao.avisos.size(), 'One bell');
    LOBA_DecisaoAprovacao.Aviso bell = LOBA_DecisaoAprovacao.avisos[0];
    Assert.areEqual(rep.Id, bell.destinatario, 'To the rep who owns it');
    Assert.areEqual(big.Id, bell.propostaId, 'A click opens the quote');
    Assert.areEqual(
      'Proposta nº ' + read(big.Id).QuoteNumber + ' aprovada',
      bell.titulo,
      'The title says which quote and what was decided'
    );
    Assert.isTrue(
      bell.corpo.startsWith(UserInfo.getName() + ' aprovou a proposta'),
      'Who decided: ' + bell.corpo
    );
  }

  @IsTest
  static void shouldRingTheRep_WhenHisManagerRejects() {
    User rep = repWithManager();
    Quote big;
    System.runAs(rep) {
      big = newQuote(3);
      validate(big.Id);
      Approval.process(submitRequest(big.Id));
    }

    Approval.process(decision(big.Id, 'Reject'));

    Assert.areEqual('Draft', read(big.Id).Status, 'Rejected: back to draft');
    Assert.areEqual(1, LOBA_DecisaoAprovacao.avisos.size(), 'One bell');
    LOBA_DecisaoAprovacao.Aviso bell = LOBA_DecisaoAprovacao.avisos[0];
    Assert.areEqual(rep.Id, bell.destinatario, 'To the rep who owns it');
    Assert.areEqual(
      'Proposta nº ' + read(big.Id).QuoteNumber + ' rejeitada',
      bell.titulo,
      'The title says which quote and what was decided'
    );
    Assert.isTrue(
      bell.corpo.contains('voltou a Rascunho'),
      'What happened to the quote: ' + bell.corpo
    );
  }

  @IsTest
  static void shouldStaySilent_WhenTheRepRecallsItHimself() {
    User rep = repWithManager();
    Quote big;
    LOBA_SubmeterAprovacao.Response recalled;
    System.runAs(rep) {
      big = newQuote(3);
      validate(big.Id);
      Approval.process(submitRequest(big.Id));
      LOBA_SubmeterAprovacao.Request request = new LOBA_SubmeterAprovacao.Request();
      request.proposta = big.Id;
      request.modo = 'retirar';
      recalled = LOBA_SubmeterAprovacao.submeter(
        new List<LOBA_SubmeterAprovacao.Request>{ request }
      )[0];
    }

    Assert.isTrue(recalled.sucesso, 'Erro: ' + recalled.erro);
    Assert.areEqual('Draft', read(big.Id).Status, 'Recalled: back to draft');
    Assert.isTrue(
      LOBA_DecisaoAprovacao.avisos.isEmpty(),
      'His own recall is not a decision of the manager'
    );
  }

  @IsTest
  static void shouldStaySilent_WhenValidatingNeedsNoApproval() {
    User rep = repWithManager();
    Quote small;
    System.runAs(rep) {
      small = newQuote(1);
      validate(small.Id);
    }

    Assert.areEqual('Approved', read(small.Id).Status, 'Under the limits');
    Assert.isTrue(
      LOBA_DecisaoAprovacao.avisos.isEmpty(),
      'No manager decided anything'
    );
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static String decided(
    String before,
    String after,
    Id owner,
    Id changedBy
  ) {
    return LOBA_DecisaoAprovacao.decisao(
      new Quote(Status = before, OwnerId = owner),
      new Quote(Status = after, OwnerId = owner),
      changedBy
    );
  }

  private static Quote newQuote(Integer ovens) {
    Opportunity deal = [
      SELECT Id
      FROM Opportunity
      WHERE Name = :LOBA_TestDataPropostas.OPP_RURAL
    ];
    Quote q = new Quote(
      Name = 'Teste decisão',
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
    return q;
  }

  private static void validate(Id quoteId) {
    update new Quote(Id = quoteId, LOBA_Validada__c = true);
  }

  private static Quote read(Id quoteId) {
    return [SELECT Status, QuoteNumber FROM Quote WHERE Id = :quoteId];
  }

  private static User repWithManager() {
    User rep = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    System.runAs(new User(Id = UserInfo.getUserId())) {
      update new User(Id = rep.Id, ManagerId = UserInfo.getUserId());
    }
    return rep;
  }

  private static Approval.ProcessSubmitRequest submitRequest(Id quoteId) {
    Approval.ProcessSubmitRequest request = new Approval.ProcessSubmitRequest();
    request.setObjectId(quoteId);
    request.setComments('Teste');
    return request;
  }

  private static Approval.ProcessWorkitemRequest decision(
    Id quoteId,
    String action
  ) {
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
    request.setComments(action == 'Reject' ? 'Desconto alto demais.' : 'OK');
    return request;
  }
}
