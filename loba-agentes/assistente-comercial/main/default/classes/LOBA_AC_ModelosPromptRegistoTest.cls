/**
 * Tests for the registered-template reader (LOBA_AC_ModelosPromptRegisto) and for the inputs the agent sends
 * (LOBA_AC_ModelosPromptEntradas), through the action. Records are built in memory; the platform call is a fake.
 */
@IsTest
private class LOBA_AC_ModelosPromptRegistoTest {
  private class FakeExecutor extends LOBA_AC_ModelosPrompt.Executor {
    Map<String, String> entradas;
    Integer calls = 0;

    public override String executar(
      String modelo,
      Map<String, String> entradas
    ) {
      this.calls++;
      this.entradas = entradas;
      return 'Texto';
    }
  }

  private static LOBA_Modelo_Prompt__mdt record(
    String developerName,
    String label,
    String inputs
  ) {
    return new LOBA_Modelo_Prompt__mdt(
      DeveloperName = developerName,
      MasterLabel = label,
      LOBA_Quando_Usar__c = 'Quando.',
      LOBA_Entradas__c = inputs,
      LOBA_Ativo__c = true
    );
  }

  private static FakeExecutor register(List<LOBA_Modelo_Prompt__mdt> records) {
    LOBA_AC_ModelosPromptRegisto.registos = records;
    FakeExecutor fake = new FakeExecutor();
    LOBA_AC_ModelosPrompt.executor = fake;
    return fake;
  }

  private static LOBA_AC_ModelosPrompt.Response run(
    String name,
    String inputs
  ) {
    LOBA_AC_ModelosPrompt.Request request = new LOBA_AC_ModelosPrompt.Request();
    request.modo = 'executar';
    request.modelo = name;
    request.entradas = inputs;
    return LOBA_AC_ModelosPrompt.usar(
      new List<LOBA_AC_ModelosPrompt.Request>{ request }
    )[0];
  }

  @IsTest
  static void shouldStripAnInputPrefixFromADeclaredName() {
    FakeExecutor fake = register(
      new List<LOBA_Modelo_Prompt__mdt>{
        record('M', 'Modelo', 'Input:Notas=o texto')
      }
    );

    LOBA_AC_ModelosPrompt.Response response = run('Modelo', 'Notas=x');

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual('x', fake.entradas.get('Notas'));
  }

  @IsTest
  static void shouldRefuseToRunARecordWithAnInputNameThatCanNeverBeGiven() {
    FakeExecutor fake = register(
      new List<LOBA_Modelo_Prompt__mdt>{
        record('M', 'Modelo', 'Notas do cliente=o texto\nTom=formal')
      }
    );

    LOBA_AC_ModelosPromptRegisto.Modelo model = LOBA_AC_ModelosPromptRegisto.ativos()[0];
    LOBA_AC_ModelosPrompt.Response response = run('Modelo', 'Tom=x');

    Assert.areEqual(1, model.linhasInvalidas.size());
    Assert.areEqual(1, model.entradas.size());
    Assert.isFalse(response.sucesso);
    Assert.areEqual(0, fake.calls, 'A broken record never runs');
    Assert.isTrue(
      response.erro.contains('Notas do cliente=o texto'),
      response.erro
    );
  }

  @IsTest
  static void shouldTreatARepeatedDeclaredNameAsAnInvalidLine() {
    register(
      new List<LOBA_Modelo_Prompt__mdt>{
        record('M', 'Modelo', 'Nome=a\nNOME=b')
      }
    );

    LOBA_AC_ModelosPromptRegisto.Modelo model = LOBA_AC_ModelosPromptRegisto.ativos()[0];

    Assert.areEqual(1, model.entradas.size());
    Assert.areEqual(new List<String>{ 'NOME=b' }, model.linhasInvalidas);
  }

  @IsTest
  static void shouldRefuseAnInputGivenTwice() {
    FakeExecutor fake = register(
      new List<LOBA_Modelo_Prompt__mdt>{ record('M', 'Modelo', 'Nome=o nome') }
    );

    LOBA_AC_ModelosPrompt.Response response = run('Modelo', 'Nome=a\nNome=b');

    Assert.isFalse(response.sucesso);
    Assert.areEqual(0, fake.calls);
  }

  @IsTest
  static void shouldNotMatchByAVeryShortName() {
    FakeExecutor fake = register(
      new List<LOBA_Modelo_Prompt__mdt>{
        record('M', 'Resumo da visita', 'Notas=n')
      }
    );

    LOBA_AC_ModelosPrompt.Response response = run('a', 'Notas=x');

    Assert.isFalse(response.sucesso);
    Assert.areEqual(0, fake.calls);
    Assert.areEqual(1, response.quantidade);
  }

  @IsTest
  static void shouldKeepTwoInputsApartWhenOneNameStartsTheOther() {
    FakeExecutor fake = register(
      new List<LOBA_Modelo_Prompt__mdt>{
        record('M', 'Modelo', 'Nome=curto\nNomeCompleto=longo')
      }
    );

    LOBA_AC_ModelosPrompt.Response response = run(
      'Modelo',
      'NomeCompleto=Ana Silva\nNome=Ana'
    );

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual('Ana', fake.entradas.get('Nome'));
    Assert.areEqual('Ana Silva', fake.entradas.get('NomeCompleto'));
  }
}
