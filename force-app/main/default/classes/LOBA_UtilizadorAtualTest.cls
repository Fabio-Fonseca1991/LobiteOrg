@IsTest
private class LOBA_UtilizadorAtualTest {
  @IsTest
  static void shouldReturnFirstName() {
    User rep = LOBA_TestDataFactory.createUser('Standard User', null);

    List<LOBA_UtilizadorAtual.Response> responses;
    System.runAs(rep) {
      responses = LOBA_UtilizadorAtual.ler();
    }

    Assert.areEqual(1, responses.size(), 'One response');
    Assert.areEqual('Teste', responses[0].primeiroNome, 'First name');
  }

  @IsTest
  static void shouldReturnLastName_WhenNoFirstName() {
    User rep = LOBA_TestDataFactory.createUser('Standard User', null);
    rep.FirstName = null;
    System.runAs(new User(Id = UserInfo.getUserId())) {
      update rep;
    }
    rep = [SELECT Id, LastName FROM User WHERE Id = :rep.Id];

    List<LOBA_UtilizadorAtual.Response> responses;
    System.runAs(rep) {
      responses = LOBA_UtilizadorAtual.ler();
    }

    Assert.areEqual(rep.LastName, responses[0].primeiroNome, 'Last name');
  }
}
