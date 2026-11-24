/**
 * Tests of the fixtures, and the observations that can only be made inside a test (System.runAs, getContentAsPDF in a test).
 * Never packaged. The observation methods end in Assert.fail with their findings while REPORT is true; set it to false
 * to leave the class green (docs/produto/propostas-escrita.md, «Mechanisms proven»).
 */
@IsTest
private class LOBA_Fixture_Test {
  private static final Boolean REPORT = false;

  @IsTest
  static void shouldDoNothing_WhenQuoteIsNotMarked() {
    Quote q = quote('LOBA_FIXTURE_NORMAL');
    Test.startTest();
    q.Name = 'OUTRA_PROPOSTA';
    update q;
    Test.stopTest();
    Assert.areEqual(
      0,
      [
        SELECT COUNT()
        FROM Account
        WHERE Name LIKE :(LOBA_Fixture_Marca.PREFIX + '%')
      ]
    );
    Assert.areEqual(0, Limits.getEmailInvocations());
  }

  @IsTest
  static void shouldQueueJobAndInsertAccountAndSendEmail_WhenQuoteCarriesTheCommand() {
    Quote q = quote('LOBA_FIXTURE_NORMAL');
    Test.startTest();
    q.Name = LOBA_Fixture_QuoteAcao.COMMAND;
    update q;
    Assert.areEqual(1, Limits.getEmailInvocations());
    Test.stopTest();
    Assert.areEqual(
      1,
      [
        SELECT COUNT()
        FROM Account
        WHERE Name = :(LOBA_Fixture_Marca.PREFIX + 'gatilho')
      ]
    );
    Assert.areEqual(
      1,
      [
        SELECT COUNT()
        FROM Account
        WHERE Name = :(LOBA_Fixture_Marca.PREFIX + 'trigger')
      ]
    );
  }

  @IsTest
  static void shouldLeaveNoJobAndNoAccount_WhenTheUpdateIsRolledBack() {
    Quote q = quote('LOBA_FIXTURE_NORMAL');
    Test.startTest();
    Savepoint sp = Database.setSavepoint();
    q.Name = LOBA_Fixture_QuoteAcao.COMMAND;
    update q;
    Database.rollback(sp);
    Test.stopTest();
    Assert.areEqual(
      0,
      [
        SELECT COUNT()
        FROM Account
        WHERE Name LIKE :(LOBA_Fixture_Marca.PREFIX + '%')
      ]
    );
    Assert.areEqual(
      'LOBA_FIXTURE_NORMAL',
      [SELECT Name FROM Quote WHERE Id = :q.Id].Name
    );
  }

  @IsTest
  static void shouldRefuseTheUpdate_WhenTheValidationRuleMatches() {
    Quote q = quote('LOBA_FIXTURE_NORMAL');
    String answer = LOBA_Fixture_Observador.updateQuote(
      new Quote(Id = q.Id, Name = 'LOBA_FIXTURE_VR'),
      'user'
    );
    Assert.isTrue(answer.contains('FIELD_CUSTOM_VALIDATION_EXCEPTION'), answer);
  }

  @IsTest
  static void shouldRefuseTheUpdate_WhenTheFlowRaisesItsCustomError() {
    Quote q = quote('LOBA_FIXTURE_NORMAL');
    String answer = LOBA_Fixture_Observador.updateQuote(
      new Quote(Id = q.Id, Name = 'LOBA_FIXTURE_FLOWERRO'),
      'plain'
    );
    Assert.isTrue(answer.contains('erro personalizado'), answer);
  }

  @IsTest
  static void shouldWrapTheFault_WhenTheFlowFailsWithoutAFaultPath() {
    Quote q = quote('LOBA_FIXTURE_NORMAL');
    String answer = LOBA_Fixture_Observador.updateQuote(
      new Quote(Id = q.Id, Name = 'LOBA_FIXTURE_FLOWFALHA'),
      'plain'
    );
    Assert.isTrue(answer.contains('LOBA_Fixture_FlowFalha'), answer);
  }

  @IsTest
  static void shouldReportTheTestLimit_WhenTheInvocableRendersInsideATest() {
    Quote q = quote('LOBA_FIXTURE_NORMAL');
    LOBA_Fixture_PdfGerar.Pedido p = new LOBA_Fixture_PdfGerar.Pedido();
    p.propostaId = q.Id;
    LOBA_Fixture_PdfGerar.Resposta r = LOBA_Fixture_PdfGerar.gerar(
      new List<LOBA_Fixture_PdfGerar.Pedido>{ p }
    )[0];
    Assert.isNotNull(r.erro);
    Assert.isTrue(r.erro.contains('do not support getContent'), r.erro);
    Assert.areEqual(
      0,
      [SELECT COUNT() FROM QuoteDocument WHERE QuoteId = :q.Id]
    );
  }

  @IsTest
  static void shouldReportTheRunAsObservations_WhenReporting() {
    Quote q = quote('LOBA_FIXTURE_NORMAL');
    Id admin = UserInfo.getUserId();
    User standard = userFor('Standard User');
    User platform = userFor('Standard Platform User');
    List<String> lines = new List<String>();
    System.runAs(standard) {
      lines.add(
        'runAs Standard User submits a quote of the administrator: ' +
        LOBA_Fixture_Observador.submit(q.Id, admin, 'x', true)
      );
    }
    lines.add(
      'runAs none, administrator submits: ' +
      LOBA_Fixture_Observador.submit(q.Id, standard.Id, 'x', true)
    );
    Id item = LOBA_Fixture_Observador.workItem(q.Id);
    System.runAs(platform) {
      lines.add(
        'runAs Platform user approves an item of the Standard User: ' +
        LOBA_Fixture_Observador.decide(item, 'Approve', 'x', true)
      );
      lines.add(
        'runAs Platform user updates a Quote, update as user: ' +
        LOBA_Fixture_Observador.updateQuote(
          new Quote(Id = q.Id, Name = 'LOBA_FIXTURE_NORMAL'),
          'user'
        )
      );
      lines.add(
        'runAs Platform user updates a Quote, plain update: ' +
        LOBA_Fixture_Observador.updateQuote(
          new Quote(Id = q.Id, Name = 'LOBA_FIXTURE_NORMAL'),
          'plain'
        )
      );
      lines.add(
        'runAs Platform user updates a Quote, Database.update user mode: ' +
        LOBA_Fixture_Observador.updateQuote(
          new Quote(Id = q.Id, Name = 'LOBA_FIXTURE_NORMAL'),
          'database'
        )
      );
    }
    System.runAs(standard) {
      lines.add(
        'runAs Standard User approves as the assigned approver: ' +
        LOBA_Fixture_Observador.decide(item, 'Approve', 'x', true)
      );
      lines.add(
        'runAs Standard User writes the field it cannot edit, plain: ' +
        LOBA_Fixture_Observador.writeBlocked(q.Id, null, 'plain')
      );
      lines.add(
        'runAs Standard User writes the field it cannot edit, as user: ' +
        LOBA_Fixture_Observador.writeBlocked(q.Id, null, 'user')
      );
      lines.add(
        'runAs Standard User reads the field it cannot see: ' +
        LOBA_Fixture_Observador.readBlocked(q.Id)
      );
    }
    report(lines);
  }

  @IsTest
  static void shouldReportThePdfObservations_WhenReporting() {
    Quote q = quote('LOBA_FIXTURE_NORMAL');
    List<String> lines = new List<String>();
    PageReference page = Page.LOBA_Fixture_QuotePdf;
    page.getParameters().put('id', q.Id);
    try {
      Blob b = page.getContentAsPDF();
      lines.add(
        'getContentAsPDF in a test: size=' +
          b.size() +
          ' toString=[' +
          b.toString() +
          ']'
      );
    } catch (Exception e) {
      lines.add(
        'getContentAsPDF in a test: ' + LOBA_Fixture_Observador.describe(e)
      );
    }
    try {
      Blob c = page.getContent();
      lines.add('getContent in a test: size=' + c.size());
    } catch (Exception e) {
      lines.add('getContent in a test: ' + LOBA_Fixture_Observador.describe(e));
    }
    report(lines);
  }

  private static void report(List<String> lines) {
    if (REPORT) {
      Assert.fail('OBSERVATIONS' + '\n' + String.join(lines, '\n'));
    }
    Assert.isFalse(lines.isEmpty());
  }

  private static Quote quote(String name) {
    Opportunity o = new Opportunity(
      Name = 'LOBA_FIXTURE_OPP',
      StageName = [
        SELECT MasterLabel
        FROM OpportunityStage
        WHERE IsActive = TRUE AND IsClosed = FALSE
        LIMIT 1
      ]
      .MasterLabel,
      CloseDate = Date.today().addDays(30)
    );
    insert o;
    Quote q = new Quote(Name = name, OpportunityId = o.Id);
    insert q;
    return q;
  }

  private static User userFor(String profileName) {
    List<User> found = [
      SELECT Id, Username, ProfileId
      FROM User
      WHERE
        Profile.Name = :profileName
        AND IsActive = TRUE
        AND Id != :UserInfo.getUserId()
      LIMIT 1
    ];
    if (!found.isEmpty()) {
      return found[0];
    }
    String stamp = String.valueOf(Crypto.getRandomInteger()).replace('-', 'n');
    User u = new User(
      Username = 'fx' + stamp + '@example.com',
      LastName = 'Fixture',
      Email = 'fx' + stamp + '@example.com',
      Alias = 'fx' + stamp.left(5),
      ProfileId = [SELECT Id FROM Profile WHERE Name = :profileName LIMIT 1]
      .Id,
      TimeZoneSidKey = 'Europe/Lisbon',
      LocaleSidKey = 'en_US',
      EmailEncodingKey = 'UTF-8',
      LanguageLocaleKey = 'en_US'
    );
    insert u;
    return u;
  }
}
