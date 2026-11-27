/**
 * Tests for the token of «LOBA Apagar tarefa ou reunião» (LOBA_ApagarPedido) seen through the action: a token cut or
 * edited on its way is refused, a token the model wrapped in quotes still works, and a record deleted after the summary
 * is answered as changed. The kind, user and stamp checks are in LOBA_ApagarAtividadeTest.
 */
@IsTest
private class LOBA_ApagarPedidoTest {
  @TestSetup
  static void setup() {
    LOBA_ApagarDados.setup();
  }

  @IsTest
  static void shouldNotDelete_WhenTheTokenWasCutOrEditedOnItsWay() {
    Id taskId = LOBA_ApagarDados.taskId(LOBA_ApagarDados.CATALOGUE);
    Datetime stamp = [SELECT SystemModstamp FROM Task WHERE Id = :taskId]
    .SystemModstamp;
    String token = LOBA_ApagarDados.forgedToken(taskId, stamp, 'tarefa');
    String lastChar = token.right(1);
    List<String> bad = new List<String>{
      token.left(token.length() - 6),
      token.left(token.length() - 1) + (lastChar == '0' ? '1' : '0'),
      token.substringBefore('.'),
      token + '.mais'
    };
    List<LOBA_ApagarAtividade.Response> responses = new List<LOBA_ApagarAtividade.Response>();
    System.runAs(LOBA_ApagarDados.rep()) {
      for (String edited : bad) {
        responses.add(LOBA_ApagarDados.confirm(edited));
      }
    }

    for (Integer i = 0; i < responses.size(); i++) {
      Assert.isFalse(responses[i].sucesso, 'Case ' + i);
      Assert.areEqual(
        LOBA_ApagarTextos.TOKEN_INVALID,
        responses[i].erro,
        'Case ' + i
      );
      Assert.areEqual('', responses[i].pedido, 'Case ' + i);
    }
    Assert.areEqual(1, [SELECT COUNT() FROM Task WHERE Id = :taskId]);
  }

  @IsTest
  static void shouldDelete_WhenTheModelPutQuotesAroundTheToken() {
    LOBA_ApagarAtividade.Response confirmed;
    Id taskId = LOBA_ApagarDados.taskId(LOBA_ApagarDados.CATALOGUE);
    System.runAs(LOBA_ApagarDados.rep()) {
      String token = LOBA_ApagarDados.ask('tarefa', null, null, 'catalogo')
        .pedido;
      confirmed = LOBA_ApagarDados.confirm('"' + token + '"' + ' ');
    }

    Assert.isTrue(confirmed.sucesso, confirmed.erro);
    Assert.areEqual(0, [SELECT COUNT() FROM Task WHERE Id = :taskId]);
  }

  @IsTest
  static void shouldSayItIsGone_WhenTheRecordWasDeletedAfterTheSummary() {
    LOBA_ApagarAtividade.Response confirmed;
    Id taskId = LOBA_ApagarDados.taskId(LOBA_ApagarDados.CATALOGUE);
    System.runAs(LOBA_ApagarDados.rep()) {
      String token = LOBA_ApagarDados.ask('tarefa', null, null, 'catalogo')
        .pedido;
      delete [SELECT Id FROM Task WHERE Id = :taskId];
      confirmed = LOBA_ApagarDados.confirm(token);
    }

    Assert.isFalse(confirmed.sucesso);
    Assert.areEqual(LOBA_ApagarTextos.REFUSE_CHANGED, confirmed.erro);
    Assert.areEqual('', confirmed.pedido);
  }
}
