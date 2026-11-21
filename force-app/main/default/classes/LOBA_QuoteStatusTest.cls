/**
 * LOBA_QuoteStatus: the six API values, the words the rep reads (Lobite's by default, the client's when configured),
 * and the groupings the other classes share.
 */
@IsTest
private class LOBA_QuoteStatusTest {
  @IsTest
  static void shouldGiveLobitesWordsWithoutConfiguration() {
    Assert.areEqual('Rascunho', LOBA_QuoteStatus.rotulo('Draft'));
    Assert.areEqual('Em aprovação', LOBA_QuoteStatus.rotulo('In Review'));
    Assert.areEqual('Aprovada', LOBA_QuoteStatus.rotulo('Approved'));
    Assert.areEqual('Apresentada', LOBA_QuoteStatus.rotulo('Presented'));
    Assert.areEqual('Aceite', LOBA_QuoteStatus.rotulo('Accepted'));
    Assert.areEqual('Recusada', LOBA_QuoteStatus.rotulo('Denied'));
  }

  @IsTest
  static void shouldGiveTheStatusItself_WhenItIsNotOneOfTheSix() {
    Assert.areEqual('Needs Review', LOBA_QuoteStatus.rotulo('Needs Review'));
    Assert.isNull(LOBA_QuoteStatus.rotulo(null));
  }

  @IsTest
  static void shouldReadTheClientsWord_WhenConfigured() {
    LOBA_Config.setText('Estado_Proposta_In_Review', 'Pendente');
    LOBA_Config.setText(LOBA_QuoteStatus.keyOf('Draft'), 'Rascunho interno');

    Assert.areEqual('Pendente', LOBA_QuoteStatus.rotulo('In Review'));
    Assert.areEqual('Rascunho interno', LOBA_QuoteStatus.rotulo('Draft'));
    Assert.areEqual(
      'Aprovada',
      LOBA_QuoteStatus.rotulo('Approved'),
      'A status without a record keeps its default'
    );
  }

  @IsTest
  static void shouldNameEachKeyAfterItsStatus() {
    Assert.areEqual('Estado_Proposta_Draft', LOBA_QuoteStatus.keyOf('Draft'));
    Assert.areEqual(
      'Estado_Proposta_In_Review',
      LOBA_QuoteStatus.keyOf('In Review')
    );
  }

  @IsTest
  static void shouldKeepThePathInItsOrder() {
    Assert.areEqual(
      new List<String>{
        'Draft',
        'In Review',
        'Approved',
        'Presented',
        'Accepted',
        'Denied'
      },
      LOBA_QuoteStatus.path()
    );
  }

  @IsTest
  static void shouldGroupTheStatuses() {
    Assert.areEqual(
      new Set<String>{ 'Accepted', 'Denied' },
      LOBA_QuoteStatus.answered()
    );
    Assert.areEqual(
      new Set<String>{ 'Accepted', 'Denied', 'In Review' },
      LOBA_QuoteStatus.fixed()
    );
    Assert.areEqual(
      new Set<String>{ 'Draft', 'In Review', 'Approved' },
      LOBA_QuoteStatus.notYetPresented()
    );
    Assert.areEqual(
      new Set<String>{ 'Approved', 'Presented', 'Accepted', 'Denied' },
      LOBA_QuoteStatus.approvedOrLater()
    );
  }

  @IsTest
  static void shouldNeverHandOutItsOwnGroupings() {
    Set<String> answered = LOBA_QuoteStatus.answered();
    answered.add('Draft');
    List<String> path = LOBA_QuoteStatus.path();
    path.clear();

    Assert.areEqual(2, LOBA_QuoteStatus.answered().size());
    Assert.areEqual(6, LOBA_QuoteStatus.path().size());
  }

  @IsTest
  static void shouldHaveEveryStatusInTheOrgsPicklist() {
    Set<String> inOrg = new Set<String>();
    for (
      Schema.PicklistEntry entry : Quote.Status.getDescribe()
        .getPicklistValues()
    ) {
      inOrg.add(entry.getValue());
    }
    for (String status : LOBA_QuoteStatus.path()) {
      Assert.isTrue(inOrg.contains(status), status + ' must be a Quote status');
    }
  }
}
