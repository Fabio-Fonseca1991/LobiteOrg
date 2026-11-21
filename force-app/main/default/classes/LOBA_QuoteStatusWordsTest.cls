/**
 * Every sentence a rep reads that names a quote status says it in the status word (LOBA_QuoteStatus.rotulo): Lobite's
 * pt-PT word by default, the client's when configured, never the Salesforce API value.
 */
@IsTest
private class LOBA_QuoteStatusWordsTest {
  @IsTest
  static void shouldBuildThePathsLabelsFromTheStatusWords() {
    LOBA_Config.setText(LOBA_QuoteStatus.keyOf('Approved'), 'Liberada');

    Assert.areEqual(
      'Liberada',
      LOBA_PropostaContexto.ESTADO.get('Approved'),
      'The public map follows the status words'
    );
    Assert.areEqual(
      'Apresentada',
      LOBA_PropostaContexto.ESTADO.get('Presented')
    );
  }

  @IsTest
  static void shouldNameTheStatusesInTheRepsWords_WhenAskingWhichOne() {
    Assert.areEqual(
      'Não conheço esse estado. Diz rascunho, em aprovação, aprovada, apresentada, aceite ou recusada, ou nenhum para todas.',
      LOBA_ListarPropostas.ERROR_STATUS
    );

    LOBA_Config.setText(LOBA_QuoteStatus.keyOf('Draft'), 'Minuta');

    Assert.isTrue(
      LOBA_ListarPropostas.ERROR_STATUS.startsWith(
        'Não conheço esse estado. Diz minuta, '
      ),
      LOBA_ListarPropostas.ERROR_STATUS
    );
  }

  @IsTest
  static void shouldSayTheStatusInTheRepsWord_WhenListingProposals() {
    LOBA_Config.setText(LOBA_QuoteStatus.keyOf('In Review'), 'Pendente');
    LOBA_ListarPropostas.Request request = new LOBA_ListarPropostas.Request();
    request.estado = 'por aprovar';

    LOBA_ListarPropostas.Response response = LOBA_ListarPropostas.listar(
      new List<LOBA_ListarPropostas.Request>{ request }
    )[0];

    Assert.isTrue(response.sucesso, '' + response.erro);
    Assert.isTrue(
      response.lista.startsWith('Nenhuma proposta') &&
      response.lista.contains('no estado Pendente.'),
      response.lista
    );
  }

  @IsTest
  static void shouldNameTheDraftStatusInTheMessagesThatMentionIt() {
    LOBA_Config.setText(LOBA_QuoteStatus.keyOf('Draft'), 'Minuta');

    Assert.areEqual(
      'Só se valida uma proposta em Minuta.',
      LOBA_ValidarProposta.ERROR_NOT_DRAFT
    );
    Assert.areEqual(
      'Só se submete uma proposta em Minuta.',
      LOBA_SubmeterAprovacao.ERROR_NOT_DRAFT
    );
    Assert.isTrue(
      LOBA_DefinirPagamento.WILL_GO_BACK.contains('volta a Minuta'),
      LOBA_DefinirPagamento.WILL_GO_BACK
    );
    Assert.isTrue(
      LOBA_DefinirPagamento.WENT_BACK.contains('voltou a Minuta'),
      LOBA_DefinirPagamento.WENT_BACK
    );
    Assert.isTrue(
      LOBA_QuoteGuard.ERROR_ANSWERED.endsWith('nova versão em Minuta.'),
      LOBA_QuoteGuard.ERROR_ANSWERED
    );
  }

  @IsTest
  static void shouldKeepLobitesMessages_WithoutRecords() {
    Assert.areEqual(
      'Só se valida uma proposta em Rascunho.',
      LOBA_ValidarProposta.ERROR_NOT_DRAFT
    );
    Assert.areEqual(
      'Só se submete uma proposta em Rascunho.',
      LOBA_SubmeterAprovacao.ERROR_NOT_DRAFT
    );
    Assert.areEqual(
      '\nA proposta volta a Rascunho: tens de a validar outra vez.',
      LOBA_DefinirPagamento.WILL_GO_BACK
    );
    Assert.areEqual(
      '\nA proposta voltou a Rascunho: valida-a outra vez.',
      LOBA_DefinirPagamento.WENT_BACK
    );
    Assert.areEqual(
      'Uma proposta Aceite ou Recusada não pode ser alterada comercialmente. Cria uma nova versão em Rascunho.',
      LOBA_QuoteGuard.ERROR_ANSWERED
    );
  }

  @IsTest
  static void shouldReadTheAnswerInLobitesWords_WithoutRecords() {
    Assert.areEqual('Presented', LOBA_EstadoProposta.statusOf('Apresentada'));
    Assert.areEqual('Presented', LOBA_EstadoProposta.statusOf('enviada'));
    Assert.areEqual('Accepted', LOBA_EstadoProposta.statusOf('aceitaram'));
    Assert.areEqual('Denied', LOBA_EstadoProposta.statusOf('perdida'));
    Assert.isNull(LOBA_EstadoProposta.statusOf('talvez'));
    Assert.areEqual(
      'Indica o estado: apresentada, aceite ou recusada.',
      LOBA_EstadoProposta.ERROR_STATE
    );
  }

  @IsTest
  static void shouldTakeBackTheWordItGaveTheRep_WhateverTheStatusWordsAre() {
    LOBA_Config.setText(
      LOBA_QuoteStatus.keyOf('Denied'),
      'Perdida para a concorrência'
    );

    Assert.areEqual(
      'perdida para a concorrência',
      LOBA_EstadoProposta.readAs('Denied')
    );
    Assert.areEqual(
      'Denied',
      LOBA_EstadoProposta.statusOf('Perdida para a concorrência'),
      'The preview hands the status word back to the action as it is'
    );
    Assert.isTrue(
      LOBA_EstadoProposta.ERROR_STATE.contains(
        'ou perdida para a concorrência.'
      ),
      LOBA_EstadoProposta.ERROR_STATE
    );
  }
}
