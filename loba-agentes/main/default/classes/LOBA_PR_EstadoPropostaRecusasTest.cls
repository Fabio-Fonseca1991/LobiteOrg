/**
 * Tests of LOBA_PR_EstadoProposta, the review's refusals: a closed deal, a proposal already in the status asked for,
 * presenting while an approval is pending or needed (Quote.Tax stands in for the org's «needs approval» field in an empty
 * org: yes when not zero), answering for a proposal that was not presented. The rest of the review is in
 * LOBA_PR_EstadoPropostaTest.
 */
@IsTest
private class LOBA_PR_EstadoPropostaRecusasTest {
  /** A pending approval work item for one proposal, with nobody else of the platform involved. */
  private class WaitingFor implements LOBA_PR_AprovacaoPlataforma.Duplo {
    private final String actorName;

    WaitingFor(String actorName) {
      this.actorName = actorName;
    }

    public LOBA_PR_AprovacaoPlataforma.Resultado submeter(
      Id registo,
      String comentario,
      List<Id> aprovadores
    ) {
      return new LOBA_PR_AprovacaoPlataforma.Resultado();
    }

    public LOBA_PR_AprovacaoPlataforma.Resultado agir(
      Id item,
      String acao,
      String comentario
    ) {
      return new LOBA_PR_AprovacaoPlataforma.Resultado();
    }

    public List<LOBA_PR_AprovacaoPlataforma.Item> itensDe(Set<Id> registos) {
      LOBA_PR_AprovacaoPlataforma.Item item = new LOBA_PR_AprovacaoPlataforma.Item();
      item.alvoId = new List<Id>(registos)[0];
      item.atorNome = actorName;
      return new List<LOBA_PR_AprovacaoPlataforma.Item>{ item };
    }

    public List<LOBA_PR_AprovacaoPlataforma.Item> itensDoUtilizador() {
      return new List<LOBA_PR_AprovacaoPlataforma.Item>();
    }
  }

  @TestSetup
  static void makeData() {
    LOBA_PR_EstadoPropostaTestHelp.setup();
  }

  private static Quote draft() {
    return LOBA_PR_EstadoPropostaTestHelp.quote(
      LOBA_PR_EstadoPropostaTestHelp.DEAL,
      'Proposta Estado',
      null
    );
  }

  private static Quote inStatus(String status) {
    return LOBA_PR_EstadoPropostaTestHelp.quote(
      LOBA_PR_EstadoPropostaTestHelp.DEAL,
      'Proposta Estado',
      LOBA_AC_Config.get(status)
    );
  }

  // ─── The refusals ────────────────────────────────────────────────────

  @IsTest
  static void shouldRefuse_WhenTheDealIsClosed() {
    Quote quote = draft();
    update new Opportunity(
      Id = quote.OpportunityId,
      StageName = LOBA_AC_Config.get(LOBA_AC_Config.STAGE_WON)
    );

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.review(
      String.valueOf(quote.Id),
      'apresentar'
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual('', response.pedido);
    Assert.isTrue(
      response.erro.contains(LOBA_PR_EstadoPropostaTestHelp.DEAL),
      response.erro
    );
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_Geral_NegocioFechado,
        new List<String>{
          LOBA_PR_EstadoPropostaTestHelp.DEAL,
          LOBA_AC_PicklistLabels.labelOf(
            Opportunity.StageName,
            LOBA_AC_Config.get(LOBA_AC_Config.STAGE_WON)
          )
        }
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldRefuse_WhenTheProposalIsAlreadyInTheStatusAsked() {
    Quote presented = inStatus(LOBA_AC_Config.QUOTE_STATUS_PRESENTED);

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.review(
      String.valueOf(presented.Id),
      'apresentar'
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_EstadoProposta_JaNoEstado,
        new List<String>{
          presented.QuoteNumber,
          LOBA_PR_EstadoPropostaTestHelp.label(presented.Status)
        }
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldRefusePresenting_WhenTheProposalWaitsForApproval() {
    Quote waiting = inStatus(LOBA_AC_Config.QUOTE_STATUS_IN_REVIEW);

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.review(
      String.valueOf(waiting.Id),
      'apresentar'
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_EstadoProposta_EmAprovacao,
        new List<String>{ waiting.QuoteNumber }
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldSayWhoTheApprovalWaitsFor_WhenAWorkItemIsPending() {
    Quote waiting = inStatus(LOBA_AC_Config.QUOTE_STATUS_IN_REVIEW);
    LOBA_PR_AprovacaoPlataforma.duplo = new WaitingFor('Maria Gestora');

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.review(
      String.valueOf(waiting.Id),
      'apresentar'
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_EstadoProposta_EmAprovacaoPara,
        new List<String>{ waiting.QuoteNumber, 'Maria Gestora' }
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldRefusePresenting_WhenTheOrgSaysTheProposalNeedsApproval() {
    // Quote.Tax stands in for the client's «needs approval» field: a number that is not zero says yes.
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD,
      'Tax'
    );
    Quote quote = draft();
    update new Quote(Id = quote.Id, Tax = 5);

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.review(
      String.valueOf(quote.Id),
      'apresentar'
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_EstadoProposta_PrecisaAprovacao,
        new List<String>{ quote.QuoteNumber }
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldNotRefuse_WhenTheOrgSaysNoApprovalIsNeeded() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD,
      'Tax'
    );
    Quote quote = draft();

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.review(
      String.valueOf(quote.Id),
      'apresentar'
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
  }

  @IsTest
  static void shouldNotRefuse_WhenTheApprovalWasDecidedAndTheOrgStillSaysYes() {
    // After the approval the proposal is no longer editable (here: Approved), whatever the field still says.
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD,
      'Tax'
    );
    Quote quote = LOBA_PR_EstadoPropostaTestHelp.quote(
      LOBA_PR_EstadoPropostaTestHelp.DEAL,
      'Proposta Aprovada',
      'Approved'
    );
    update new Quote(Id = quote.Id, Tax = 5);

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.review(
      String.valueOf(quote.Id),
      'apresentar'
    );

    Assert.isTrue(response.sucesso, '' + response.erro);
  }

  @IsTest
  static void shouldRefuseTheAnswer_WhenTheProposalWasNotPresented() {
    Quote quote = draft();

    for (String step : new List<String>{ 'aceitar', 'recusar' }) {
      LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.review(
        String.valueOf(quote.Id),
        step
      );

      Assert.isFalse(response.sucesso);
      Assert.areEqual(
        String.format(
          System.Label.LOBA_PR_EstadoProposta_NaoApresentada,
          new List<String>{
            quote.QuoteNumber,
            LOBA_PR_EstadoPropostaTestHelp.label(quote.Status),
            LOBA_PR_EstadoPropostaTestHelp.label(
              LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_PRESENTED)
            )
          }
        ),
        response.erro
      );
    }
  }

  @IsTest
  static void shouldRefuseTheAnswer_WhenTheClientAlreadyAnswered() {
    Quote denied = inStatus(LOBA_AC_Config.QUOTE_STATUS_DENIED);

    LOBA_PR_EstadoProposta.Response response = LOBA_PR_EstadoPropostaTestHelp.review(
      String.valueOf(denied.Id),
      'aceitar'
    );
    LOBA_PR_EstadoProposta.Response again = LOBA_PR_EstadoPropostaTestHelp.review(
      String.valueOf(denied.Id),
      'recusar'
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_EstadoProposta_JaRespondida,
        new List<String>{
          denied.QuoteNumber,
          LOBA_PR_EstadoPropostaTestHelp.label(denied.Status)
        }
      ),
      response.erro
    );
    Assert.areEqual(
      String.format(
        System.Label.LOBA_PR_EstadoProposta_JaNoEstado,
        new List<String>{
          denied.QuoteNumber,
          LOBA_PR_EstadoPropostaTestHelp.label(denied.Status)
        }
      ),
      again.erro
    );
  }
}
