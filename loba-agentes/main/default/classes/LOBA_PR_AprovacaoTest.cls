/**
 * Tests for "LOBA Aprovação da proposta", with a double in the place of Salesforce's approval engine so that every path
 * runs in an org that has no approval process: each refusal before the platform, the success and who it waits for, the
 * platform's refusals in plain words, taking a proposal back, the candidates, a second request and a rep.
 */
@IsTest
private class LOBA_PR_AprovacaoTest {
  private static Quote proposal(String name) {
    return proposal(name, 'Cliente ' + name);
  }

  private static Quote proposal(String name, String account) {
    Opportunity deal = LOBA_PR_TestData.createDeal(
      LOBA_PR_TestData.createAccount(account).Id,
      name
    );
    return read(LOBA_PR_TestData.createQuote(deal.Id, 'Proposta ' + name).Id);
  }

  private static Quote read(Id quoteId) {
    return [
      SELECT Id, QuoteNumber, OpportunityId, Status
      FROM Quote
      WHERE Id = :quoteId
    ];
  }

  private static LOBA_PR_Aprovacao.Response ask(
    String quote,
    String mode,
    String comment
  ) {
    LOBA_PR_Aprovacao.Request request = new LOBA_PR_Aprovacao.Request();
    request.proposta = quote;
    request.modo = mode;
    request.comentario = comment;
    return LOBA_PR_Aprovacao.tratar(
      new List<LOBA_PR_Aprovacao.Request>{ request }
    )[0];
  }

  private static String text(String label, List<String> values) {
    return String.format(label, values);
  }

  @IsTest
  static void shouldRefuse_WhenTheModeIsUnknown() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();

    LOBA_PR_Aprovacao.Response response = ask(target.Id, 'apagar', null);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(System.Label.LOBA_PR_Aprovacao_ModoInvalido, response.erro);
    Assert.areEqual(0, platform.envios);
  }

  @IsTest
  static void shouldTakeTheModeInAnyCaseAndWithAccents() {
    Quote target = proposal('Frota Norte');
    new LOBA_PR_AprovacaoDuplo().install();

    LOBA_PR_Aprovacao.Response response = ask(target.Id, ' ENVIAR ', null);

    Assert.isTrue(response.sucesso, 'erro: ' + response.erro);
  }

  @IsTest
  static void shouldAskForTheProposal_WhenNoneIsGiven() {
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();

    LOBA_PR_Aprovacao.Response response = ask(null, 'enviar', null);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(LOBA_PR_PropostaLeitura.ERROR_BLANK, response.erro);
    Assert.areEqual(0, platform.envios);
  }

  @IsTest
  static void shouldFindTheProposalOnThePage_WhenTheWordsAreBlank() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    LOBA_PR_Aprovacao.Request request = new LOBA_PR_Aprovacao.Request();
    request.registoAberto = target.Id;
    request.modo = 'enviar';

    LOBA_PR_Aprovacao.Response response = LOBA_PR_Aprovacao.tratar(
      new List<LOBA_PR_Aprovacao.Request>{ request }
    )[0];

    Assert.isTrue(response.sucesso, 'erro: ' + response.erro);
    Assert.areEqual(target.Id, platform.registoEnviado);
  }

  @IsTest
  static void shouldGiveTheCandidates_WhenTheWordsFitSeveralDeals() {
    proposal('Frota Norte', 'Alfa Comercial');
    proposal('Frota Sul', 'Zeta Logística');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();

    LOBA_PR_Aprovacao.Response response = ask('Frota', 'enviar', null);

    Assert.isFalse(response.sucesso);
    Assert.isTrue(response.candidatos.contains('Frota Norte'));
    Assert.isTrue(response.candidatos.contains('Frota Sul'));
    Assert.areEqual(0, platform.envios);
  }

  @IsTest
  static void shouldRefuseTheSecondRequest() {
    Quote target = proposal('Frota Norte');
    new LOBA_PR_AprovacaoDuplo().install();
    LOBA_PR_Aprovacao.Request first = new LOBA_PR_Aprovacao.Request();
    first.proposta = target.Id;
    first.modo = 'enviar';
    LOBA_PR_Aprovacao.Request second = new LOBA_PR_Aprovacao.Request();
    second.proposta = target.Id;
    second.modo = 'enviar';

    List<LOBA_PR_Aprovacao.Response> responses = LOBA_PR_Aprovacao.tratar(
      new List<LOBA_PR_Aprovacao.Request>{ first, second }
    );

    Assert.isTrue(responses[0].sucesso, 'erro: ' + responses[0].erro);
    Assert.isFalse(responses[1].sucesso);
    Assert.areEqual(System.Label.LOBA_PR_Geral_UmaDeCadaVez, responses[1].erro);
  }

  // ─── Sending: what is refused before the platform ───────────────────

  @IsTest
  static void shouldRefuseToSend_WhenTheDealIsClosed() {
    Opportunity deal = LOBA_PR_TestData.createClosedDeal(
      LOBA_PR_TestData.createAccount('Cliente Fechado').Id,
      'Negócio Fechado',
      true
    );
    Quote target = read(LOBA_PR_TestData.createQuote(deal.Id, 'Proposta').Id);
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();

    LOBA_PR_Aprovacao.Response response = ask(target.Id, 'enviar', null);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Geral_NegocioFechado,
        new List<String>{
          'Negócio Fechado',
          LOBA_AC_PicklistLabels.labelOf(
            Opportunity.StageName,
            LOBA_AC_Config.get(LOBA_AC_Config.STAGE_WON)
          )
        }
      ),
      response.erro
    );
    Assert.areEqual(0, platform.envios);
  }

  @IsTest
  static void shouldRefuseToSendAndSayWhoDecides_WhenTheProposalIsInReview() {
    Quote target = proposal('Frota Norte');
    update new Quote(
      Id = target.Id,
      Status = LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_IN_REVIEW)
    );
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.itens.add(
      LOBA_PR_AprovacaoDuplo.item(
        target.Id,
        'Ana Gestora',
        false,
        'Rita Comercial',
        null
      )
    );

    LOBA_PR_Aprovacao.Response response = ask(target.Id, 'enviar', null);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Aprovacao_JaEmAprovacaoPara,
        new List<String>{ target.QuoteNumber, 'Ana Gestora' }
      ),
      response.erro
    );
    Assert.areEqual(0, platform.envios);
  }

  @IsTest
  static void shouldRefuseToSend_WhenAWorkItemIsPendingWhateverTheStatus() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.itens.add(
      LOBA_PR_AprovacaoDuplo.item(target.Id, 'Ana Gestora', false, 'X', null)
    );

    LOBA_PR_Aprovacao.Response response = ask(target.Id, 'enviar', null);

    Assert.isFalse(response.sucesso);
    Assert.isTrue(response.erro.contains('Ana Gestora'), response.erro);
    Assert.areEqual(0, platform.envios);
  }

  @IsTest
  static void shouldRefuseToSendWithoutAName_WhenInReviewAndNoItemIsVisible() {
    Quote target = proposal('Frota Norte');
    update new Quote(
      Id = target.Id,
      Status = LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_IN_REVIEW)
    );
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();

    LOBA_PR_Aprovacao.Response response = ask(target.Id, 'enviar', null);

    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Aprovacao_JaEmAprovacao,
        new List<String>{ target.QuoteNumber }
      ),
      response.erro
    );
    Assert.areEqual(0, platform.envios);
  }

  @IsTest
  static void shouldRefuseToSendAndSayTheStatus_WhenTheProposalNoLongerChanges() {
    Quote target = proposal('Frota Norte');
    update new Quote(
      Id = target.Id,
      Status = LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_PRESENTED)
    );
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();

    LOBA_PR_Aprovacao.Response response = ask(target.Id, 'enviar', null);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Aprovacao_EstadoNaoPermite,
        new List<String>{
          target.QuoteNumber,
          LOBA_AC_PicklistLabels.labelOf(
            Quote.Status,
            LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_PRESENTED)
          )
        }
      ),
      response.erro
    );
    Assert.areEqual(0, platform.envios);
  }

  @IsTest
  static void shouldRefuseToSend_WhenTheOrgSaysNoApprovalIsNeeded() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD,
      'Description'
    );
    Quote target = proposal('Frota Norte');
    update new Quote(Id = target.Id, Description = 'não');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();

    LOBA_PR_Aprovacao.Response response = ask(target.Id, 'enviar', null);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Aprovacao_NaoPrecisa,
        new List<String>{ target.QuoteNumber }
      ),
      response.erro
    );
    Assert.areEqual(0, platform.envios);
  }

  @IsTest
  static void shouldSend_WhenTheOrgSaysApprovalIsNeeded() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD,
      'Description'
    );
    Quote target = proposal('Frota Norte');
    update new Quote(Id = target.Id, Description = 'sim');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();

    LOBA_PR_Aprovacao.Response response = ask(target.Id, 'enviar', null);

    Assert.isTrue(response.sucesso, 'erro: ' + response.erro);
    Assert.areEqual(1, platform.envios);
  }

  @IsTest
  static void shouldSend_WhenTheNamedFieldDoesNotExist() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD,
      'Campo_Que_Nao_Existe__c'
    );
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();

    LOBA_PR_Aprovacao.Response response = ask(target.Id, 'enviar', null);

    Assert.isTrue(response.sucesso, 'erro: ' + response.erro);
    Assert.areEqual(1, platform.envios);
  }

  // ─── Sending: the platform accepts ──────────────────────────────────

  @IsTest
  static void shouldSendAndSayWhoItWaitsFor() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.itensDepoisDoEnvio.add(
      LOBA_PR_AprovacaoDuplo.item(
        target.Id,
        'Ana Gestora',
        false,
        'Rita Comercial',
        'Direção Comercial'
      )
    );

    LOBA_PR_Aprovacao.Response response = ask(
      target.Id,
      'enviar',
      'desconto de 8 %'
    );

    Assert.isTrue(response.sucesso, 'erro: ' + response.erro);
    Assert.isTrue(
      response.resumo.startsWith(
        text(
          System.Label.LOBA_PR_Aprovacao_EnviadaPara,
          new List<String>{ target.QuoteNumber, 'Ana Gestora' }
        )
      ),
      response.resumo
    );
    Assert.areEqual(1, platform.envios);
    Assert.areEqual(target.Id, platform.registoEnviado);
    Assert.areEqual('desconto de 8 %', platform.comentarioEnviado);
    Assert.areEqual(target.Id, response.propostaId);
    Assert.areEqual(target.QuoteNumber, response.propostaNumero);
    Assert.areEqual(target.OpportunityId, response.oportunidadeId);
    Assert.areEqual('Frota Norte', response.oportunidadeNome);
    Assert.areEqual(
      LOBA_AC_PicklistLabels.labelOf(Quote.Status, 'Draft'),
      response.estado
    );
    Assert.areEqual(1, response.registos.size());
    Assert.areEqual(target.Id, response.registos[0].Id);
  }

  @IsTest
  static void shouldSay_WhenWhoSentItIsAlsoWhoDecides() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.itensDepoisDoEnvio.add(
      LOBA_PR_AprovacaoDuplo.item(target.Id, 'Eu', true, 'Eu', null)
    );

    LOBA_PR_Aprovacao.Response response = ask(target.Id, 'enviar', null);

    Assert.isTrue(response.sucesso, 'erro: ' + response.erro);
    Assert.isTrue(
      response.resumo.startsWith(
        text(
          System.Label.LOBA_PR_Aprovacao_EnviadaParaTi,
          new List<String>{ target.QuoteNumber }
        )
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldSendWithoutSayingWhoDecides_WhenNoWorkItemIsVisible() {
    Quote target = proposal('Frota Norte');
    new LOBA_PR_AprovacaoDuplo().install();

    LOBA_PR_Aprovacao.Response response = ask(target.Id, 'enviar', null);

    Assert.isTrue(response.sucesso, 'erro: ' + response.erro);
    Assert.isTrue(
      response.resumo.startsWith(
        text(
          System.Label.LOBA_PR_Aprovacao_Enviada,
          new List<String>{ target.QuoteNumber }
        )
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldReportWhatTheOrgDid_WhenTheProposalChangesStatus() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.estadoDepoisDoEnvio = LOBA_AC_Config.get(
      LOBA_AC_Config.QUOTE_STATUS_IN_REVIEW
    );
    platform.itensDepoisDoEnvio.add(
      LOBA_PR_AprovacaoDuplo.item(target.Id, 'Ana Gestora', false, 'X', null)
    );

    LOBA_PR_Aprovacao.Response response = ask(target.Id, 'enviar', null);

    Assert.isTrue(response.sucesso, 'erro: ' + response.erro);
    String inReview = LOBA_AC_PicklistLabels.labelOf(
      Quote.Status,
      LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_IN_REVIEW)
    );
    Assert.areEqual(inReview, response.estado);
    Assert.isTrue(
      response.resumo.contains(
        text(
          System.Label.LOBA_PR_Resultado_PropostaAgoraSemTotal,
          new List<String>{ target.QuoteNumber, inReview }
        )
      ),
      response.resumo
    );
    Assert.areEqual(
      LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_IN_REVIEW),
      response.registos[0].Status
    );
  }

  // ─── Sending: the platform refuses ──────────────────────────────────

  @IsTest
  static void shouldExplainBothCauses_WhenNoProcessAppliesAndTheUserOwnsEverything() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.respostaAoEnvio = LOBA_PR_AprovacaoDuplo.recusa(
      'NO_APPLICABLE_PROCESS',
      'No applicable approval process was found.'
    );

    LOBA_PR_Aprovacao.Response response = ask(target.Id, 'enviar', null);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Aprovacao_SemProcesso,
        new List<String>{ target.QuoteNumber }
      ),
      response.erro
    );
    Assert.areEqual(1, platform.envios);
  }

  @IsTest
  static void shouldAddWhatTheOrgSaysIsMissing_WhenNoProcessApplies() {
    LOBA_AC_Config.overrides.put(
      LOBA_AC_Config.QUOTE_MISSING_FIELD,
      'Description'
    );
    Quote target = proposal('Frota Norte');
    update new Quote(Id = target.Id, Description = 'Falta a morada de entrega');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.respostaAoEnvio = LOBA_PR_AprovacaoDuplo.recusa(
      'NO_APPLICABLE_PROCESS',
      'No applicable approval process was found.'
    );

    LOBA_PR_Aprovacao.Response response = ask(target.Id, 'enviar', null);

    Assert.isFalse(response.sucesso);
    Assert.isTrue(
      response.erro.contains(
        text(
          System.Label.LOBA_PR_Aprovacao_FaltaSegundoOrg,
          new List<String>{ 'Falta a morada de entrega' }
        )
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldNameTheOwners_WhenNoProcessAppliesAndTheyAreSomeoneElse() {
    String owner = UserInfo.getName();
    Quote target = proposal('Frota Norte');
    User rep = LOBA_PR_TestData.createRep();
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.respostaAoEnvio = LOBA_PR_AprovacaoDuplo.recusa(
      'NO_APPLICABLE_PROCESS',
      'No applicable approval process was found.'
    );

    LOBA_PR_Aprovacao.Response response;
    System.runAs(rep) {
      response = ask(target.Id, 'enviar', null);
    }

    Assert.isFalse(response.sucesso);
    Assert.isTrue(
      response.erro.contains(
        text(
          System.Label.LOBA_PR_Aprovacao_PropostaENegocioDe,
          new List<String>{ owner }
        )
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldNameOnlyTheDealsOwner_WhenTheUserOwnsTheProposal() {
    String owner = UserInfo.getName();
    Quote adminsQuote = proposal('Frota Norte');
    User rep = LOBA_PR_TestData.createRep();
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.respostaAoEnvio = LOBA_PR_AprovacaoDuplo.recusa(
      'NO_APPLICABLE_PROCESS',
      'No applicable approval process was found.'
    );

    LOBA_PR_Aprovacao.Response response;
    System.runAs(rep) {
      Quote own = read(
        LOBA_PR_TestData.createQuote(
            adminsQuote.OpportunityId,
            'Proposta do comercial'
          )
          .Id
      );
      response = ask(own.Id, 'enviar', null);
    }

    Assert.isFalse(response.sucesso);
    Assert.isTrue(
      response.erro.contains(
        text(
          System.Label.LOBA_PR_Aprovacao_NegocioDe,
          new List<String>{ owner }
        )
      ),
      response.erro
    );
    Assert.isFalse(
      response.erro.contains(
        text(
          System.Label.LOBA_PR_Aprovacao_PropostaDe,
          new List<String>{ rep.FirstName + ' ' + rep.LastName }
        )
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldSayItIsAlreadyInApproval_WhenThePlatformSaysSo() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.respostaAoEnvio = LOBA_PR_AprovacaoDuplo.recusa(
      'ALREADY_IN_PROCESS',
      'This record is currently in an approval process.'
    );

    LOBA_PR_Aprovacao.Response response = ask(target.Id, 'enviar', null);

    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Aprovacao_JaEmAprovacao,
        new List<String>{ target.QuoteNumber }
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldGiveTheOrgsOwnWords_WhenThePlatformRefusesForAnotherReason() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.respostaAoEnvio = LOBA_PR_AprovacaoDuplo.recusa(
      'FIELD_CUSTOM_VALIDATION_EXCEPTION',
      'Falta a data de entrega.'
    );

    LOBA_PR_Aprovacao.Response response = ask(target.Id, 'enviar', null);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Aprovacao_NaoEnviada,
        new List<String>{ target.QuoteNumber, 'Falta a data de entrega.' }
      ),
      response.erro
    );
  }

  // ─── Taking back ────────────────────────────────────────────────────

  @IsTest
  static void shouldTakeTheProposalBack_WhenItWaitsForApproval() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    LOBA_PR_AprovacaoPlataforma.Item waiting = LOBA_PR_AprovacaoDuplo.item(
      target.Id,
      'Ana Gestora',
      false,
      'Eu',
      null
    );
    platform.itens.add(waiting);
    platform.respostaAAcao = LOBA_PR_AprovacaoDuplo.ok('Removed');

    LOBA_PR_Aprovacao.Response response = ask(
      target.Id,
      'retirar',
      'preciso de mudar o desconto'
    );

    Assert.isTrue(response.sucesso, 'erro: ' + response.erro);
    Assert.isTrue(
      response.resumo.startsWith(
        text(
          System.Label.LOBA_PR_Aprovacao_Retirada,
          new List<String>{ target.QuoteNumber }
        )
      ),
      response.resumo
    );
    Assert.areEqual(1, platform.acoes);
    Assert.areEqual(waiting.id, platform.itemAfetado);
    Assert.areEqual(LOBA_PR_AprovacaoPlataforma.RETIRAR, platform.acaoPedida);
    Assert.areEqual('preciso de mudar o desconto', platform.comentarioDaAcao);
    Assert.areEqual(1, response.registos.size());
    Assert.areEqual(target.QuoteNumber, response.propostaNumero);
  }

  @IsTest
  static void shouldRefuseToTakeBack_WhenTheProposalIsNotWaiting() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();

    LOBA_PR_Aprovacao.Response response = ask(target.Id, 'retirar', null);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Aprovacao_NaoEstaEmAprovacao,
        new List<String>{ target.QuoteNumber }
      ),
      response.erro
    );
    Assert.areEqual(0, platform.acoes);
  }

  @IsTest
  static void shouldSayWhoSentIt_WhenOnlyTheSenderMayTakeItBack() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.itens.add(
      LOBA_PR_AprovacaoDuplo.item(
        target.Id,
        'Ana Gestora',
        false,
        'Rita Comercial',
        null
      )
    );
    platform.respostaAAcao = LOBA_PR_AprovacaoDuplo.recusa(
      'INSUFFICIENT_ACCESS_ON_CROSS_REFERENCE_ENTITY',
      'insufficient access rights on cross-reference id'
    );

    LOBA_PR_Aprovacao.Response response = ask(target.Id, 'retirar', null);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Aprovacao_SoQuemEnviou,
        new List<String>{ target.QuoteNumber, 'Rita Comercial' }
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldNotNameTheSender_WhenItIsNotKnown() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.itens.add(
      LOBA_PR_AprovacaoDuplo.item(target.Id, 'Ana Gestora', false, null, null)
    );
    platform.respostaAAcao = LOBA_PR_AprovacaoDuplo.recusa(
      'INSUFFICIENT_ACCESS_ON_CROSS_REFERENCE_ENTITY',
      'insufficient access rights on cross-reference id'
    );

    LOBA_PR_Aprovacao.Response response = ask(target.Id, 'retirar', null);

    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Aprovacao_SoQuemEnviouSemNome,
        new List<String>{ target.QuoteNumber }
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldSayItWasAlreadyDecided_WhenTheWorkItemIsGone() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.itens.add(
      LOBA_PR_AprovacaoDuplo.item(target.Id, 'Ana Gestora', false, 'Eu', null)
    );
    platform.respostaAAcao = LOBA_PR_AprovacaoDuplo.recusa(
      'INVALID_CROSS_REFERENCE_KEY',
      'invalid cross reference id'
    );

    LOBA_PR_Aprovacao.Response response = ask(target.Id, 'retirar', null);

    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Aprovacao_JaDecididaOuRetirada,
        new List<String>{ target.QuoteNumber }
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldGiveTheOrgsWords_WhenTakingBackIsRefusedForAnotherReason() {
    Quote target = proposal('Frota Norte');
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.itens.add(
      LOBA_PR_AprovacaoDuplo.item(target.Id, 'Ana Gestora', false, 'Eu', null)
    );
    platform.respostaAAcao = LOBA_PR_AprovacaoDuplo.recusa(
      'UNABLE_TO_LOCK_ROW',
      'unable to obtain exclusive access to this record'
    );

    LOBA_PR_Aprovacao.Response response = ask(target.Id, 'retirar', null);

    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Aprovacao_NaoRetirada,
        new List<String>{ target.QuoteNumber, LOBA_PR_Erros.ROW_LOCK }
      ),
      response.erro
    );
  }

  // ─── A rep ──────────────────────────────────────────────────────────

  @IsTest
  static void shouldSend_WhenARepSendsHisOwnProposal() {
    User rep = LOBA_PR_TestData.createRep();
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();

    LOBA_PR_Aprovacao.Response response;
    Quote own;
    System.runAs(rep) {
      own = proposal('Frota do comercial');
      platform.itensDepoisDoEnvio.add(
        LOBA_PR_AprovacaoDuplo.item(own.Id, 'Ana Gestora', false, 'Eu', null)
      );
      response = ask(own.Id, 'enviar', null);
    }

    Assert.isTrue(response.sucesso, 'erro: ' + response.erro);
    Assert.areEqual(own.Id, platform.registoEnviado);
    Assert.areEqual(own.QuoteNumber, response.propostaNumero);
  }
}
