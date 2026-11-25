/**
 * Tests for the sentences of "LOBA Aprovação da proposta": why a submission or a take-back was refused, and who a sent
 * proposal waits for. The proposals are built in memory: no record is needed to word an answer.
 */
@IsTest
private class LOBA_PR_AprovacaoFrasesTest {
  private static Quote proposal() {
    return LOBA_PR_TestData.quote(
      LOBA_PR_TestData.QUOTE_ONE,
      '00000017',
      'Draft',
      1000,
      Datetime.now(),
      null,
      LOBA_PR_TestData.DEAL_ONE,
      'Frota Norte',
      false,
      null,
      'Cliente'
    );
  }

  private static LOBA_PR_Resultado.PropostaFoto seen(String missing) {
    LOBA_PR_Resultado.PropostaFoto picture = new LOBA_PR_Resultado.PropostaFoto();
    picture.falta = missing;
    return picture;
  }

  private static String text(String label, List<String> values) {
    return String.format(label, values);
  }

  @IsTest
  static void shouldSayItIsAlreadyInApproval_WhenThePlatformSaysSo() {
    String sentence = LOBA_PR_AprovacaoFrases.refusalOfSending(
      proposal(),
      LOBA_PR_AprovacaoDuplo.recusa('ALREADY_IN_PROCESS', 'texto'),
      null
    );

    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Aprovacao_JaEmAprovacao,
        new List<String>{ '00000017' }
      ),
      sentence
    );
  }

  @IsTest
  static void shouldGiveTheOrgsWords_WhenThePlatformRefusesForAnotherReason() {
    String sentence = LOBA_PR_AprovacaoFrases.refusalOfSending(
      proposal(),
      LOBA_PR_AprovacaoDuplo.recusa('ENTITY_IS_LOCKED', 'texto'),
      null
    );

    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Aprovacao_NaoEnviada,
        new List<String>{ '00000017', LOBA_PR_Erros.LOCKED }
      ),
      sentence
    );
  }

  @IsTest
  static void shouldStillAnswer_WhenThePlatformGaveNoCodeAndNoText() {
    String sentence = LOBA_PR_AprovacaoFrases.refusalOfSending(
      proposal(),
      LOBA_PR_AprovacaoDuplo.recusa(null, null),
      null
    );

    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Aprovacao_NaoEnviada,
        new List<String>{ '00000017', LOBA_PR_Erros.GENERIC }
      ),
      sentence
    );
  }

  @IsTest
  static void shouldSayBothCausesAndWhatIsMissing_WhenNoProcessApplies() {
    String sentence = LOBA_PR_AprovacaoFrases.noProcess(
      proposal(),
      seen('Falta o NIF')
    );

    Assert.isTrue(
      sentence.startsWith(
        text(
          System.Label.LOBA_PR_Aprovacao_SemProcesso,
          new List<String>{ '00000017' }
        )
      ),
      sentence
    );
    Assert.isTrue(
      sentence.endsWith(
        text(
          System.Label.LOBA_PR_Aprovacao_FaltaSegundoOrg,
          new List<String>{ 'Falta o NIF' }
        )
      ),
      sentence
    );
  }

  @IsTest
  static void shouldSayOnlyBothCauses_WhenTheOrgSaysNothingIsMissing() {
    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Aprovacao_SemProcesso,
        new List<String>{ '00000017' }
      ),
      LOBA_PR_AprovacaoFrases.noProcess(proposal(), seen('  '))
    );
    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Aprovacao_SemProcesso,
        new List<String>{ '00000017' }
      ),
      LOBA_PR_AprovacaoFrases.noProcess(proposal(), null)
    );
  }

  @IsTest
  static void shouldSayWhoItWaitsFor_WhenTheWorkItemNamesHim() {
    LOBA_PR_AprovacaoPlataforma.Item item = LOBA_PR_AprovacaoDuplo.item(
      LOBA_PR_TestData.QUOTE_ONE,
      'Ana Gestora',
      false,
      'X',
      null
    );

    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Aprovacao_EnviadaPara,
        new List<String>{ '00000017', 'Ana Gestora' }
      ),
      LOBA_PR_AprovacaoFrases.sentenceSent(
        proposal(),
        new List<LOBA_PR_AprovacaoPlataforma.Item>{ item }
      )
    );
  }

  @IsTest
  static void shouldSayTheSenderDecides_WhenTheWorkItemIsTheSenders() {
    LOBA_PR_AprovacaoPlataforma.Item item = LOBA_PR_AprovacaoDuplo.item(
      LOBA_PR_TestData.QUOTE_ONE,
      'Eu',
      true,
      'Eu',
      null
    );

    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Aprovacao_EnviadaParaTi,
        new List<String>{ '00000017' }
      ),
      LOBA_PR_AprovacaoFrases.sentenceSent(
        proposal(),
        new List<LOBA_PR_AprovacaoPlataforma.Item>{ item }
      )
    );
  }

  @IsTest
  static void shouldNotSayWhoDecides_WhenNoItemOrNoNameIsKnown() {
    String plain = text(
      System.Label.LOBA_PR_Aprovacao_Enviada,
      new List<String>{ '00000017' }
    );
    LOBA_PR_AprovacaoPlataforma.Item nameless = LOBA_PR_AprovacaoDuplo.item(
      LOBA_PR_TestData.QUOTE_ONE,
      null,
      false,
      'X',
      null
    );

    Assert.areEqual(
      plain,
      LOBA_PR_AprovacaoFrases.sentenceSent(
        proposal(),
        new List<LOBA_PR_AprovacaoPlataforma.Item>()
      )
    );
    Assert.areEqual(
      plain,
      LOBA_PR_AprovacaoFrases.sentenceSent(
        proposal(),
        new List<LOBA_PR_AprovacaoPlataforma.Item>{ nameless }
      )
    );
  }

  @IsTest
  static void shouldExplainATakeBackRefusal_ByTheStatusCode() {
    LOBA_PR_AprovacaoPlataforma.Item item = LOBA_PR_AprovacaoDuplo.item(
      LOBA_PR_TestData.QUOTE_ONE,
      'Ana',
      false,
      'Rita',
      null
    );
    List<String> quoteNumber = new List<String>{ '00000017' };

    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Aprovacao_SoQuemEnviou,
        new List<String>{ '00000017', 'Rita' }
      ),
      LOBA_PR_AprovacaoFrases.refusalOfRecall(
        proposal(),
        item,
        LOBA_PR_AprovacaoDuplo.recusa(
          'INSUFFICIENT_ACCESS_ON_CROSS_REFERENCE_ENTITY',
          'x'
        )
      )
    );
    Assert.areEqual(
      text(System.Label.LOBA_PR_Aprovacao_JaDecididaOuRetirada, quoteNumber),
      LOBA_PR_AprovacaoFrases.refusalOfRecall(
        proposal(),
        item,
        LOBA_PR_AprovacaoDuplo.recusa('INVALID_CROSS_REFERENCE_KEY', 'x')
      )
    );
    Assert.areEqual(
      text(
        System.Label.LOBA_PR_Aprovacao_NaoRetirada,
        new List<String>{ '00000017', LOBA_PR_Erros.ROW_LOCK }
      ),
      LOBA_PR_AprovacaoFrases.refusalOfRecall(
        proposal(),
        item,
        LOBA_PR_AprovacaoDuplo.recusa('UNABLE_TO_LOCK_ROW', 'x')
      )
    );
  }

  @IsTest
  static void shouldNameTheProposalsOwner_WhenSomeoneElseOwnsItAndTheDealIsNotKnown() {
    Map<String, Object> built = (Map<String, Object>) JSON.deserializeUntyped(
      JSON.serialize(proposal())
    );
    built.put('OwnerId', '005000000000001AAA');
    built.put(
      'Owner',
      new Map<String, Object>{
        'attributes' => new Map<String, Object>{ 'type' => 'User' },
        'Name' => 'Rita Comercial'
      }
    );
    Quote others = (Quote) JSON.deserialize(JSON.serialize(built), Quote.class);

    String sentence = LOBA_PR_AprovacaoFrases.noProcess(others, null);

    Assert.isTrue(
      sentence.endsWith(
        text(
          System.Label.LOBA_PR_Aprovacao_PropostaDe,
          new List<String>{ 'Rita Comercial' }
        )
      ),
      sentence
    );
  }

  @IsTest
  static void shouldTakeWhoDecidesFromTheHistory_WhenAStepIsPending() {
    LOBA_PR_HistoricoAprovacao.Passo decided = new LOBA_PR_HistoricoAprovacao.Passo();
    decided.estado = 'Approved';
    decided.quem = 'Antiga';
    LOBA_PR_HistoricoAprovacao.Passo unnamed = new LOBA_PR_HistoricoAprovacao.Passo();
    unnamed.pendente = true;
    LOBA_PR_HistoricoAprovacao.Passo waiting = new LOBA_PR_HistoricoAprovacao.Passo();
    waiting.pendente = true;
    waiting.quem = 'Ana Gestora';
    waiting.nome = 'Direção Comercial';
    LOBA_PR_HistoricoAprovacao.Processo process = new LOBA_PR_HistoricoAprovacao.Processo();
    process.passos = new List<LOBA_PR_HistoricoAprovacao.Passo>{
      decided,
      unnamed,
      waiting
    };

    LOBA_PR_AprovacaoPlataforma.Item item = LOBA_PR_AprovacaoFrases.waitingIn(
      new List<LOBA_PR_HistoricoAprovacao.Processo>{ process }
    );

    Assert.areEqual('Ana Gestora', item.atorNome);
    Assert.areEqual('Direção Comercial', item.passo);
  }

  @IsTest
  static void shouldKnowNobody_WhenTheHistoryHasNoPendingStep() {
    LOBA_PR_HistoricoAprovacao.Processo finished = new LOBA_PR_HistoricoAprovacao.Processo();

    Assert.isNull(LOBA_PR_AprovacaoFrases.waitingIn(null));
    Assert.isNull(
      LOBA_PR_AprovacaoFrases.waitingIn(
        new List<LOBA_PR_HistoricoAprovacao.Processo>()
      )
    );
    Assert.isNull(
      LOBA_PR_AprovacaoFrases.waitingIn(
        new List<LOBA_PR_HistoricoAprovacao.Processo>{ finished }
      )
    );
  }
}
