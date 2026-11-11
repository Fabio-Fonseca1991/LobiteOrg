/**
 * Tests for the agent action "LOBA Sinais de oportunidade". Besides the showcases (all with an open deal or
 * Potencial C), the setup adds: a Potencial A hotel with two signals, a Potencial A hotel with one signal and a
 * hotel with a signal but no Potencial A or B.
 */
@IsTest
private class LOBA_SinaisOportunidadeTest {
  private static final String TWO_SIGNALS = 'Hotel Dois Sinais';
  private static final String ONE_SIGNAL = 'Hotel Um Sinal';

  @TestSetup
  static void setup() {
    LOBA_TestDataFactory.createShowcases();
    Account twoSignals = hotel(TWO_SIGNALS, 120);
    twoSignals.LOBA_Fim_Contrato_Assistencia__c = Date.today().addDays(30);
    twoSignals.LOBA_Ano_Ultima_Remodelacao__c = Date.today().year() - 15;
    Account oneSignal = hotel(ONE_SIGNAL, 110);
    oneSignal.Type = 'Ex-cliente';
    Account small = hotel('Hotel Pequeno', 12);
    small.Type = 'Ex-cliente';
    insert new List<Account>{ twoSignals, oneSignal, small };
  }

  @IsTest
  static void shouldListAccountsWithSignals_MostSignalsFirst() {
    Test.startTest();
    LOBA_SinaisOportunidade.Response response = listAccounts(null);
    Test.stopTest();

    Assert.isTrue(response.sucesso, 'Listed: ' + response.erro);
    Assert.areEqual(
      2,
      response.total,
      'Only A/B accounts without an open deal: ' + response.lista
    );
    List<String> lines = response.lista.split('\n');
    Assert.areEqual(
      '2 contas com Potencial A ou B, sem oportunidade aberta e com sinais:',
      lines[0],
      'Header'
    );
    Assert.isTrue(
      lines[1].startsWith('1. ' + TWO_SIGNALS + ' (Hotel · '),
      lines[1]
    );
    Assert.isTrue(lines[1].contains('Potencial A'), lines[1]);
    Assert.isTrue(
      lines[1].contains(': contrato de assistência acaba a '),
      lines[1]
    );
    Assert.isTrue(lines[1].contains('; cozinha remodelada em '), lines[1]);
    Assert.isTrue(lines[2].startsWith('2. ' + ONE_SIGNAL + ' ('), lines[2]);
    Assert.isTrue(lines[2].endsWith(': ex-cliente'), lines[2]);
  }

  @IsTest
  static void shouldCutTheList_WhenLimitIsGiven() {
    LOBA_SinaisOportunidade.Response response = listAccounts(1);

    List<String> lines = response.lista.split('\n');
    Assert.areEqual(3, lines.size(), response.lista);
    Assert.areEqual('… e mais 1', lines[2], 'Says how many are left out');
  }

  @IsTest
  static void shouldSayNone_WhenRepOwnsNoAccounts() {
    User rep = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    LOBA_SinaisOportunidade.Response response;

    System.runAs(rep) {
      response = listAccounts(null);
    }

    Assert.isTrue(response.sucesso, 'Listed: ' + response.erro);
    Assert.areEqual(0, response.total, 'No accounts');
    Assert.isTrue(response.lista.startsWith('Nenhuma conta'), response.lista);
  }

  private static Account hotel(String name, Integer rooms) {
    Account hotel = LOBA_TestDataFactory.newEstablishment(
      name,
      'Empreendimento turistico',
      'Hotel'
    );
    hotel.LOBA_Num_Quartos__c = rooms;
    return hotel;
  }

  private static LOBA_SinaisOportunidade.Response listAccounts(
    Integer maxLines
  ) {
    LOBA_SinaisOportunidade.Request request = new LOBA_SinaisOportunidade.Request();
    request.limite = maxLines;
    return LOBA_SinaisOportunidade.listar(
      new List<LOBA_SinaisOportunidade.Request>{ request }
    )[0];
  }
}
