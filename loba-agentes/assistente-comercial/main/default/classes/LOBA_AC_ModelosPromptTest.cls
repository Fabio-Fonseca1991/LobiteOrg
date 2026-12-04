/**
 * Tests for LOBA_AC_ModelosPrompt and its helpers. A scratch org has no prompt templates and a custom metadata record
 * cannot be inserted in a test, so the registered records are built in memory and the platform call is replaced by a
 * fake that records what it was asked. Sentences are compared with the labels, formatted with the test's own values.
 */
@IsTest
private class LOBA_AC_ModelosPromptTest {
  /** Stands in for the platform: records the call and answers a fixed text or throws. */
  private class FakeExecutor extends LOBA_AC_ModelosPrompt.Executor {
    String modelo;
    Map<String, String> entradas;
    Integer calls = 0;
    String answer = 'Texto gerado';
    String failure;

    public override String executar(
      String modelo,
      Map<String, String> entradas
    ) {
      this.calls++;
      this.modelo = modelo;
      this.entradas = entradas;
      if (failure != null) {
        throw new LOBA_AC_ModelosPrompt.ModeloException(failure);
      }
      return answer;
    }
  }

  private static LOBA_Modelo_Prompt__mdt record(
    String developerName,
    String label,
    String api,
    String usage,
    String inputs,
    Boolean active
  ) {
    return new LOBA_Modelo_Prompt__mdt(
      DeveloperName = developerName,
      MasterLabel = label,
      LOBA_Modelo__c = api,
      LOBA_Quando_Usar__c = usage,
      LOBA_Entradas__c = inputs,
      LOBA_Ativo__c = active
    );
  }

  private static FakeExecutor registerSummary() {
    LOBA_AC_ModelosPromptRegisto.registos = new List<LOBA_Modelo_Prompt__mdt>{
      record(
        'Resumo_Visita',
        'Resumo da visita',
        'Resumo_Visita_Template',
        'Usar depois de uma visita.',
        'Notas=o que se disse na visita\nTom=formal ou informal',
        true
      )
    };
    FakeExecutor fake = new FakeExecutor();
    LOBA_AC_ModelosPrompt.executor = fake;
    return fake;
  }

  private static LOBA_AC_ModelosPrompt.Response run(
    String mode,
    String name,
    String inputs
  ) {
    LOBA_AC_ModelosPrompt.Request request = new LOBA_AC_ModelosPrompt.Request();
    request.modo = mode;
    request.modelo = name;
    request.entradas = inputs;
    return LOBA_AC_ModelosPrompt.usar(
      new List<LOBA_AC_ModelosPrompt.Request>{ request }
    )[0];
  }

  @IsTest
  static void shouldSaySoAndSucceed_WhenListingWithNoTemplatesRegistered() {
    LOBA_AC_ModelosPromptRegisto.registos = new List<LOBA_Modelo_Prompt__mdt>();

    LOBA_AC_ModelosPrompt.Response response = run(null, null, null);

    Assert.isTrue(response.sucesso);
    Assert.areEqual(0, response.quantidade);
    Assert.areEqual(System.Label.LOBA_AC_Modelos_Nenhum, response.texto);
  }

  @IsTest
  static void shouldRunTheOrgsQuery_WhenNothingIsOverridden() {
    // The real read is a SOQL query (getAll() cuts long text to 255 characters). A test cannot insert a record, so it
    // only proves the query is valid and lists what the org has (none in an empty org); the 5000-character read is a
    // manual probe (docs/produto/modelos-prompt.md).
    LOBA_AC_ModelosPromptRegisto.useOrgRecords = true;

    LOBA_AC_ModelosPrompt.Response response = run('listar', null, null);

    Assert.isTrue(response.sucesso);
    Assert.areEqual(
      [SELECT COUNT() FROM LOBA_Modelo_Prompt__mdt WHERE LOBA_Ativo__c = TRUE],
      response.quantidade,
      'The org\'s active templates'
    );
  }

  @IsTest
  static void shouldListActiveTemplatesInLabelOrderWithTheirInputs() {
    LOBA_AC_ModelosPromptRegisto.registos = new List<LOBA_Modelo_Prompt__mdt>{
      record('B', 'Zebra', null, 'Para zebras.', 'Nome=o nome', true),
      record(
        'A',
        'Álamo',
        null,
        'Para álamos.',
        'Nome=o nome\nIdade=a idade',
        true
      ),
      record('C', 'Livre', null, 'Sem entradas.', null, true)
    };

    LOBA_AC_ModelosPrompt.Response response = run('listar', null, null);

    List<String> lines = response.texto.split('\n');
    Assert.areEqual(3, response.quantidade);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Modelos_Linha,
        new List<String>{
          'Álamo',
          'Para álamos.',
          'Nome (o nome); Idade (a idade)'
        }
      ),
      lines[0]
    );
    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Modelos_LinhaSemEntradas,
        new List<String>{ 'Livre', 'Sem entradas.' }
      ),
      lines[1]
    );
    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Modelos_Linha,
        new List<String>{ 'Zebra', 'Para zebras.', 'Nome (o nome)' }
      ),
      lines[2]
    );
  }

  @IsTest
  static void shouldRunTheTemplateWithExactlyTheDeclaredInputs() {
    FakeExecutor fake = registerSummary();

    LOBA_AC_ModelosPrompt.Response response = run(
      'executar',
      'Resumo da visita',
      'Notas=Gostaram da proposta\nTom=formal'
    );

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual('Texto gerado', response.texto);
    Assert.areEqual('Resumo da visita', response.modelo);
    Assert.areEqual(1, fake.calls);
    Assert.areEqual('Resumo_Visita_Template', fake.modelo);
    Assert.areEqual(
      new Map<String, String>{
        'Notas' => 'Gostaram da proposta',
        'Tom' => 'formal'
      },
      fake.entradas
    );
  }

  @IsTest
  static void shouldReturnTheGeneratedTextUnchanged() {
    FakeExecutor fake = registerSummary();
    fake.answer = '  Linha 1\n\nLinha 2 =  fim  ';

    LOBA_AC_ModelosPrompt.Response response = run(
      'executar',
      'Resumo da visita',
      'Notas=a\nTom=b'
    );

    Assert.areEqual('  Linha 1\n\nLinha 2 =  fim  ', response.texto);
  }

  @IsTest
  static void shouldKeepEqualsSignsInsideAValue() {
    FakeExecutor fake = registerSummary();

    run('executar', 'Resumo da visita', 'Notas=desconto=5% e prazo=30\nTom=x');

    Assert.areEqual('desconto=5% e prazo=30', fake.entradas.get('Notas'));
  }

  @IsTest
  static void shouldKeepAValueThatSpansSeveralLines() {
    FakeExecutor fake = registerSummary();

    run(
      'executar',
      'Resumo da visita',
      'Notas=primeira linha\nsegunda linha\n\nquarta linha\r\nTom=formal'
    );

    Assert.areEqual(
      'primeira linha\nsegunda linha\n\nquarta linha',
      fake.entradas.get('Notas')
    );
    Assert.areEqual('formal', fake.entradas.get('Tom'));
  }

  @IsTest
  static void shouldMatchTheNameWithoutCaseOrAccents() {
    FakeExecutor fake = new FakeExecutor();
    LOBA_AC_ModelosPrompt.executor = fake;
    LOBA_AC_ModelosPromptRegisto.registos = new List<LOBA_Modelo_Prompt__mdt>{
      record('Reuniao', 'Preparação da reunião', 'Prep', 'Antes.', 'A=b', true)
    };

    LOBA_AC_ModelosPrompt.Response response = run(
      'executar',
      'PREPARACAO DA REUNIAO',
      'a=valor'
    );

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual('Prep', fake.modelo);
    Assert.areEqual(
      'valor',
      fake.entradas.get('A'),
      'Name case is the record\'s'
    );
  }

  @IsTest
  static void shouldMatchTheDeveloperNameAndTheTemplateApiName() {
    FakeExecutor fake = registerSummary();

    Assert.isTrue(
      run('executar', 'resumo visita', 'Notas=a\nTom=b').sucesso,
      'DeveloperName with a space for the underscore'
    );
    Assert.isTrue(
      run('executar', 'Resumo_Visita_Template', 'Notas=a\nTom=b').sucesso,
      'Template API name'
    );
    Assert.areEqual(2, fake.calls);
  }

  @IsTest
  static void shouldMatchAPartOfTheLabel_WhenNothingMatchesExactly() {
    FakeExecutor fake = registerSummary();

    LOBA_AC_ModelosPrompt.Response response = run(
      'executar',
      'visita',
      'Notas=a\nTom=b'
    );

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual(1, fake.calls);
  }

  @IsTest
  static void shouldRefuseAndListTheAvailable_WhenTheNameMatchesNothing() {
    FakeExecutor fake = registerSummary();

    LOBA_AC_ModelosPrompt.Response response = run(
      'executar',
      'Inventado',
      'Notas=a'
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Modelos_NaoExiste,
        new List<String>{ 'Inventado', 'Resumo da visita' }
      ),
      response.erro
    );
    Assert.areEqual(0, fake.calls, 'A guessed name runs nothing');
  }

  @IsTest
  static void shouldRefuse_WhenNoTemplateIsRegisteredAtAll() {
    LOBA_AC_ModelosPromptRegisto.registos = new List<LOBA_Modelo_Prompt__mdt>();
    FakeExecutor fake = new FakeExecutor();
    LOBA_AC_ModelosPrompt.executor = fake;

    LOBA_AC_ModelosPrompt.Response response = run('executar', 'Qualquer', null);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Modelos_NaoExisteNenhum,
        new List<String>{ 'Qualquer' }
      ),
      response.erro
    );
    Assert.areEqual(0, fake.calls);
  }

  @IsTest
  static void shouldRefuse_WhenNoTemplateIsNamed() {
    FakeExecutor fake = registerSummary();

    LOBA_AC_ModelosPrompt.Response response = run('executar', ' ', 'Notas=a');

    Assert.isFalse(response.sucesso);
    Assert.areEqual(System.Label.LOBA_AC_Modelos_SemNome, response.erro);
    Assert.areEqual(0, fake.calls);
  }

  @IsTest
  static void shouldReturnCandidates_WhenTheNameFitsSeveralTemplates() {
    LOBA_AC_ModelosPromptRegisto.registos = new List<LOBA_Modelo_Prompt__mdt>{
      record('Resumo_A', 'Resumo curto', 'A', 'x', 'N=n', true),
      record('Resumo_B', 'Resumo longo', 'B', 'x', 'N=n', true)
    };
    FakeExecutor fake = new FakeExecutor();
    LOBA_AC_ModelosPrompt.executor = fake;

    LOBA_AC_ModelosPrompt.Response response = run('executar', 'resumo', 'N=1');

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Modelos_Varios,
        new List<String>{ 'resumo' }
      ),
      response.erro
    );
    Assert.areEqual('Resumo curto\nResumo longo', response.candidatos);
    Assert.areEqual(0, fake.calls);
  }

  @IsTest
  static void shouldRefuseAnInputTheRecordDoesNotDeclare() {
    FakeExecutor fake = registerSummary();

    LOBA_AC_ModelosPrompt.Response response = run(
      'executar',
      'Resumo da visita',
      'Notas=a\nTom=b\nSegredo=x'
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Modelos_EntradaDesconhecida,
        new List<String>{ 'Resumo da visita', 'Segredo', 'Notas, Tom' }
      ),
      response.erro
    );
    Assert.areEqual(0, fake.calls);
  }

  @IsTest
  static void shouldRefuseTextBeforeAnyInputName() {
    FakeExecutor fake = registerSummary();

    LOBA_AC_ModelosPrompt.Response response = run(
      'executar',
      'Resumo da visita',
      'texto solto\nNotas=a\nTom=b'
    );

    Assert.isFalse(response.sucesso);
    Assert.isTrue(response.erro.contains('texto solto'), response.erro);
    Assert.areEqual(0, fake.calls);
  }

  @IsTest
  static void shouldAcceptTheInputPrefixAndAnyCaseOfAName() {
    FakeExecutor fake = registerSummary();

    LOBA_AC_ModelosPrompt.Response response = run(
      'executar',
      'Resumo da visita',
      'Input:Notas=a\nTOM=b'
    );

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual('a', fake.entradas.get('Notas'));
    Assert.areEqual('b', fake.entradas.get('Tom'));
  }

  @IsTest
  static void shouldNameTheMissingInputs_WhenSomeAreMissingOrBlank() {
    FakeExecutor fake = registerSummary();

    LOBA_AC_ModelosPrompt.Response response = run(
      'executar',
      'Resumo da visita',
      'Notas=   '
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Modelos_EntradaFalta,
        new List<String>{
          'Resumo da visita',
          'Notas (o que se disse na visita); Tom (formal ou informal)'
        }
      ),
      response.erro
    );
    Assert.areEqual(0, fake.calls);
  }

  @IsTest
  static void shouldIgnoreAnInactiveRecord() {
    LOBA_AC_ModelosPromptRegisto.registos = new List<LOBA_Modelo_Prompt__mdt>{
      record('Desligado', 'Desligado', 'D', 'x', 'N=n', false),
      record('Ligado', 'Ligado', 'L', 'x', 'N=n', true)
    };
    FakeExecutor fake = new FakeExecutor();
    LOBA_AC_ModelosPrompt.executor = fake;

    LOBA_AC_ModelosPrompt.Response listed = run('listar', null, null);
    LOBA_AC_ModelosPrompt.Response ran = run('executar', 'Desligado', 'N=1');

    Assert.areEqual(1, listed.quantidade);
    Assert.isFalse(listed.texto.contains('Desligado'));
    Assert.isFalse(ran.sucesso);
    Assert.areEqual(0, fake.calls, 'An inactive template never runs');
  }

  @IsTest
  static void shouldReportThePlatformsMessage_WhenTheRunFails() {
    FakeExecutor fake = registerSummary();
    fake.failure = 'Sem permissão no modelo';

    LOBA_AC_ModelosPrompt.Response response = run(
      'executar',
      'Resumo da visita',
      'Notas=a\nTom=b'
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Modelos_Falhou,
        new List<String>{ 'Resumo da visita', 'Sem permissão no modelo' }
      ),
      response.erro
    );
    Assert.isNull(response.texto);
  }

  @IsTest
  static void shouldReportAFailure_WhenTheTemplateReturnsNoText() {
    FakeExecutor fake = registerSummary();
    fake.answer = ' ';

    LOBA_AC_ModelosPrompt.Response response = run(
      'executar',
      'Resumo da visita',
      'Notas=a\nTom=b'
    );

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Modelos_SemTexto,
        new List<String>{ 'Resumo da visita' }
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldRunATemplateWithoutInputs() {
    LOBA_AC_ModelosPromptRegisto.registos = new List<LOBA_Modelo_Prompt__mdt>{
      record('Saudacao', 'Saudação', null, 'Sempre.', null, true)
    };
    FakeExecutor fake = new FakeExecutor();
    LOBA_AC_ModelosPrompt.executor = fake;

    LOBA_AC_ModelosPrompt.Response response = run('executar', 'Saudação', null);

    Assert.isTrue(response.sucesso, 'Erro: ' + response.erro);
    Assert.areEqual('Saudacao', fake.modelo, 'No API name: the DeveloperName');
    Assert.isTrue(fake.entradas.isEmpty());
  }

  @IsTest
  static void shouldUseTheDeveloperName_WhenTheRecordsTemplateFieldIsBlank() {
    LOBA_AC_ModelosPromptRegisto.registos = new List<LOBA_Modelo_Prompt__mdt>{
      record('Resumo_Conta', 'Resumo da conta', '  ', 'x', 'N=n', true)
    };
    FakeExecutor fake = new FakeExecutor();
    LOBA_AC_ModelosPrompt.executor = fake;

    run('executar', 'Resumo da conta', 'N=1');

    Assert.areEqual('Resumo_Conta', fake.modelo);
  }

  @IsTest
  static void shouldRefuseAnUnknownMode() {
    registerSummary();

    LOBA_AC_ModelosPrompt.Response response = run('apagar', null, null);

    Assert.isFalse(response.sucesso);
    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Modelos_ModoInvalido,
        new List<String>{ 'apagar' }
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldAnswerEachRequestInOrder() {
    FakeExecutor fake = registerSummary();
    LOBA_AC_ModelosPrompt.Request first = new LOBA_AC_ModelosPrompt.Request();
    LOBA_AC_ModelosPrompt.Request second = new LOBA_AC_ModelosPrompt.Request();
    second.modo = 'executar';
    second.modelo = 'Resumo da visita';
    second.entradas = 'Notas=a\nTom=b';

    List<LOBA_AC_ModelosPrompt.Response> responses = LOBA_AC_ModelosPrompt.usar(
      new List<LOBA_AC_ModelosPrompt.Request>{ first, second }
    );

    Assert.areEqual(2, responses.size());
    Assert.isTrue(responses[0].texto.startsWith('Resumo da visita: '));
    Assert.areEqual('Texto gerado', responses[1].texto);
    Assert.areEqual(1, fake.calls);
  }

  @IsTest
  static void shouldFailWithAMessage_WhenThePlatformHasNoSuchTemplate() {
    // The real runner, in an org without prompt templates: the platform's refusal must surface as ModeloException.
    LOBA_AC_ModelosPromptRegisto.registos = new List<LOBA_Modelo_Prompt__mdt>{
      record('Nao_Existe', 'Não existe', null, 'x', 'N=n', true)
    };

    LOBA_AC_ModelosPrompt.Response response = run(
      'executar',
      'Não existe',
      'N=1'
    );

    Assert.isFalse(response.sucesso);
    // The platform's own message follows the label's start, so a swallowed exception cannot pass for it.
    String start = String.format(
        System.Label.LOBA_AC_Modelos_Falhou,
        new List<String>{ 'Não existe', '@' }
      )
      .substringBefore('@');
    Assert.isTrue(
      response.erro != null && response.erro.startsWith(start),
      'Erro: ' + response.erro
    );
    Assert.isTrue(response.erro.length() > start.length(), response.erro);
  }

  @IsTest
  static void shouldListTemplates_WhenRunByAnAssistantUser() {
    User rep = LOBA_AC_TestData.createUser(
      'Standard User',
      'LOBA_Assistente_Comercial'
    );

    System.runAs(rep) {
      LOBA_AC_ModelosPrompt.Response response = run('listar', null, null);

      Assert.isTrue(response.sucesso);
      Assert.areEqual(0, response.quantidade);
    }
  }
}
