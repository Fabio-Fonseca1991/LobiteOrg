/**
 * Tests for the agent action "LOBA Listar propostas" (Quotation Manager): the proposals by status, biggest first, with
 * each status's count and total; replaced versions left out; a rep sees his own, an administrator the team's.
 * The showcases bring three presented proposals; the setup adds an accepted one, a denied one and a replaced version.
 * Clone of LOBA_ListarPropostasTest (Quotation Manager v28), 2026-11-18.
 */
@IsTest
private class LOBA_PR_ListarPropostasTest {
  private static final Integer LISTED = 5;
  private static final String ZERO = LOBA_PR_OpportunityContextFormatter.formatMoney(
    0
  );

  @TestSetup
  static void setup() {
    LOBA_PR_TestDataFactory.createShowcases();
    Map<String, Id> deals = new Map<String, Id>();
    for (Opportunity deal : [
      SELECT Id, Name
      FROM Opportunity
      WHERE
        Name IN (
          'Semelhante ganha',
          'Semelhante perdida 1',
          :LOBA_PR_TestDataFactory.OPP_COMERCIAL
        )
    ]) {
      deals.put(deal.Name, deal.Id);
    }
    Quote accepted = LOBA_PR_TestDataFactory.newProposal(
      deals.get('Semelhante ganha'),
      30
    );
    accepted.Status = 'Accepted';
    Quote denied = LOBA_PR_TestDataFactory.newProposal(
      deals.get('Semelhante perdida 1'),
      30
    );
    denied.Status = 'Denied';
    denied.LOBA_Motivo_Recusa__c = 'Preco';
    denied.LOBA_Palavras_Cliente__c = '(simulado) Ficou acima do orçamento.';
    Quote replaced = LOBA_PR_TestDataFactory.newProposal(
      deals.get(LOBA_PR_TestDataFactory.OPP_COMERCIAL),
      30
    );
    replaced.LOBA_Substituida__c = true;
    LOBA_PR_TestDataFactory.insertHistoricalQuotes(
      new List<Quote>{ accepted, denied, replaced }
    );
  }

  @IsTest
  static void shouldListTheTeamsProposals_WithEachStatusCountAndTotal_ForAnAdministrator() {
    LOBA_PR_ListarPropostas.Response response;

    System.runAs(administrator()) {
      response = listProposals(null, null);
    }

    Assert.isTrue(response.sucesso, 'Listed: ' + response.erro);
    Assert.areEqual(LISTED, response.total, 'The replaced version is left out');
    List<String> lines = response.lista.split('\n');
    Assert.areEqual(
      LISTED + ' propostas da equipa, por valor:',
      lines[0],
      'Header'
    );
    Assert.isTrue(lines[1].startsWith('1. Proposta nº '), lines[1]);
    Assert.isTrue(lines[1].contains(' · estado '), lines[1]);
    Assert.areEqual(
      'Por estado: Presented 3 · ' +
        ZERO +
        '; Accepted 1 · ' +
        ZERO +
        '; Denied 1 · ' +
        ZERO,
      lines[lines.size() - 2],
      'Every status in the path\'s order, with its count and total'
    );
    Assert.isTrue(
      lines[lines.size() - 1].startsWith('Valor total ' + ZERO),
      response.lista
    );
  }

  @IsTest
  static void shouldKeepOneStatus_InTheRepsWords() {
    User admin = administrator();
    LOBA_PR_ListarPropostas.Response presented;
    LOBA_PR_ListarPropostas.Response accepted;
    LOBA_PR_ListarPropostas.Response denied;
    LOBA_PR_ListarPropostas.Response inReview;

    System.runAs(admin) {
      presented = listProposals('apresentadas', null);
      accepted = listProposals('Aceites', null);
      denied = listProposals('recusada', null);
      inReview = listProposals('em aprovação', null);
    }

    Assert.areEqual(3, presented.total, 'Presented');
    Assert.areEqual(
      '3 propostas da equipa em Presented, por valor:',
      presented.lista.split('\n')[0],
      'The status as the quote\'s path shows it'
    );
    Assert.isTrue(
      presented.lista.contains('Por estado: Presented 3 · '),
      'The other statuses stay in the count: ' + presented.lista
    );
    Assert.isTrue(presented.lista.contains('; Denied 1 · '), presented.lista);
    Assert.areEqual(1, accepted.total, 'Accepted');
    Assert.areEqual(1, denied.total, 'Denied');
    Assert.areEqual(0, inReview.total, 'None in approval');
    Assert.isTrue(
      inReview.lista.startsWith('Nenhuma proposta da equipa em In Review.'),
      inReview.lista
    );
  }

  @IsTest
  static void shouldExplain_WhenTheStatusIsUnknown() {
    LOBA_PR_ListarPropostas.Response response = listProposals(
      'perdidas no correio',
      null
    );

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.areEqual(
      LOBA_PR_ListarPropostas.ERROR_STATUS,
      response.erro,
      'Message'
    );
  }

  @IsTest
  static void shouldCutTheList_AndGiveACardPerProposalShown() {
    LOBA_PR_ListarPropostas.Response cut;
    LOBA_PR_ListarPropostas.Response whole;

    System.runAs(administrator()) {
      cut = listProposals(null, 2);
      whole = listProposals(null, null);
    }

    List<String> lines = cut.lista.split('\n');
    Assert.areEqual(
      6,
      lines.size(),
      'Header, 2 proposals, the rest, the statuses, the total: ' + cut.lista
    );
    Assert.areEqual('… e mais 3', lines[3], 'Says how many are left out');
    Assert.areEqual(2, cut.registos.size(), 'A card per proposal shown');
    Assert.areEqual(LISTED, whole.registos.size(), 'Five cards at most');
    Assert.isNotNull(whole.registos[0].Id, 'The card opens the record');
  }

  /** The real rep: the Minimum Access profile with the agents' permission set, who sees only his own proposals. */
  @IsTest
  static void shouldListOnlyHisOwn_ForARep() {
    User rep = LOBA_PR_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    Quote his = LOBA_PR_TestDataFactory.newProposal(
      [
        SELECT Id
        FROM Opportunity
        WHERE Name = :LOBA_PR_TestDataFactory.OPP_ROLEPLAY
      ]
      .Id,
      30
    );
    his.OwnerId = rep.Id;
    LOBA_PR_TestDataFactory.insertHistoricalQuotes(new List<Quote>{ his });
    LOBA_PR_ListarPropostas.Response mine;
    LOBA_PR_ListarPropostas.Response none;

    System.runAs(rep) {
      mine = listProposals('apresentadas', null);
      none = listProposals('aceites', null);
    }

    Assert.isTrue(mine.sucesso, 'Listed as the rep: ' + mine.erro);
    Assert.areEqual(1, mine.total, 'Only his own');
    List<String> lines = mine.lista.split('\n');
    Assert.areEqual('1 proposta em Presented, por valor:', lines[0], 'Header');
    Assert.isFalse(
      lines[1].contains(rep.LastName),
      'No owner in his own list: ' + lines[1]
    );
    Assert.areEqual(0, none.total, 'None accepted');
    Assert.isTrue(
      none.lista.startsWith('Nenhuma proposta em Accepted.'),
      none.lista
    );
  }

  private static User administrator() {
    return LOBA_PR_TestDataFactory.createUser(
      'System Administrator',
      'LOBA_Agentes_Vendas'
    );
  }

  private static LOBA_PR_ListarPropostas.Response listProposals(
    String status,
    Integer maxLines
  ) {
    LOBA_PR_ListarPropostas.Request request = new LOBA_PR_ListarPropostas.Request();
    request.estado = status;
    request.limite = maxLines;
    return LOBA_PR_ListarPropostas.listar(
      new List<LOBA_PR_ListarPropostas.Request>{ request }
    )[0];
  }
}
