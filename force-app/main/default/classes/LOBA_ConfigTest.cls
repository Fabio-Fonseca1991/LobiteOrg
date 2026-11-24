/**
 * LOBA_Config: defaults without records, records over defaults, blank records, lists, numbers and switches.
 */
@IsTest
private class LOBA_ConfigTest {
  private static void useRecords(String json) {
    LOBA_Config.recordsOverride = (List<LOBA_Config_Org__mdt>) System.JSON.deserialize(
      json,
      List<LOBA_Config_Org__mdt>.class
    );
    LOBA_Config.reset();
  }

  @IsTest
  static void withoutRecordsEveryReadIsLobitesValue() {
    Assert.areEqual('Decisor', LOBA_Config.decisionMakerRole());
    Assert.areEqual(
      new Set<String>{ 'Proposta', 'Negociação', 'Renovação' },
      LOBA_Config.keyStages()
    );
    Assert.areEqual(
      new Set<String>{ 'Proposta', 'Negociação', 'Renovação' },
      LOBA_Config.proposalStages()
    );
    Assert.areEqual('Cliente', LOBA_Config.clientType());
    Assert.areEqual('LOBA Portugal', LOBA_Config.businessHoursName());
    Assert.areEqual('Europe/Lisbon', LOBA_Config.timeZoneId());
    Assert.areEqual('Europe/Lisbon', LOBA_Config.timeZone().getID());
    Assert.areEqual('€', LOBA_Config.currencySymbol());
    Assert.areEqual(
      new Set<String>{
        'LOBA_Projeto_Cozinha',
        'LOBA_Substituicao_Equipamento',
        'LOBA_Contrato'
      },
      LOBA_Config.opportunityRecordTypes()
    );
    Assert.areEqual('LOBA_Projeto_Cozinha', LOBA_Config.projectRecordType());
    Assert.areEqual(
      'LOBA_Substituicao_Equipamento',
      LOBA_Config.replacementRecordType()
    );
    Assert.areEqual('LOBA_Contrato', LOBA_Config.contractRecordType());
    Assert.areEqual(
      new Set<String>{ 'LOBA_Estabelecimento', 'LOBA_Entidade' },
      LOBA_Config.accountRecordTypes()
    );
    Assert.areEqual('LOBA_Estabelecimento', LOBA_Config.siteRecordType());
    Assert.areEqual('LOBA_Entidade', LOBA_Config.groupRecordType());
    Assert.areEqual('Qualificação', LOBA_Config.qualificationStage());
    Assert.areEqual('Levantamento técnico', LOBA_Config.surveyStage());
    Assert.areEqual('Proposta', LOBA_Config.proposalStage());
    Assert.areEqual('Negociação', LOBA_Config.negotiationStage());
    Assert.areEqual('Renovação', LOBA_Config.renewalStage());
    Assert.areEqual('Ganha', LOBA_Config.wonStage());
    Assert.areEqual('Perdida', LOBA_Config.lostStage());
    Assert.areEqual(30, LOBA_Config.defaultPaymentTerm());
    Assert.areEqual('x', LOBA_Config.textOf('Chave_Que_Nao_Existe', 'x'));
    Assert.areEqual(7, LOBA_Config.integerOf('Chave_Que_Nao_Existe', 7));
    Assert.areEqual(2.5, LOBA_Config.decimalOf('Chave_Que_Nao_Existe', 2.5));
    Assert.isTrue(
      LOBA_Config.isOn('Emails'),
      'A capability is on unless a record switches it off'
    );
  }

  @IsTest
  static void aRecordReplacesTheDefaultWhateverTheCaseOfTheKey() {
    useRecords(
      '[{"DeveloperName":"Papel_Decisor","LOBA_Valor__c":"  Decisão final  "},' +
        '{"DeveloperName":"Etapas_Chave","LOBA_Valor__c":"Proposal; Closing ;;"},' +
        '{"DeveloperName":"Emails_Janela_Dias","LOBA_Numero__c":45},' +
        '{"DeveloperName":"Peso","LOBA_Numero__c":2.75}]'
    );

    Assert.areEqual('Decisão final', LOBA_Config.decisionMakerRole());
    Assert.areEqual(
      'Decisão final',
      LOBA_Config.textOf('PAPEL_DECISOR', 'Decisor')
    );
    Assert.areEqual(
      new Set<String>{ 'Proposal', 'Closing' },
      LOBA_Config.keyStages()
    );
    Assert.areEqual(
      new List<String>{ 'Proposal', 'Closing' },
      LOBA_Config.listOf('Etapas_Chave', new List<String>{ 'x' }),
      'A list keeps the order written and drops the blanks'
    );
    Assert.areEqual(45, LOBA_Config.integerOf('Emails_Janela_Dias', 30));
    Assert.areEqual(2.75, LOBA_Config.decimalOf('Peso', 1));
    Assert.areEqual(
      2,
      LOBA_Config.integerOf('Peso', 1),
      'A whole number drops the decimals'
    );
    Assert.areEqual(
      'Cliente',
      LOBA_Config.clientType(),
      'A key without a record keeps its default'
    );
  }

  @IsTest
  static void aBlankRecordKeepsTheDefault() {
    useRecords(
      '[{"DeveloperName":"Papel_Decisor","LOBA_Valor__c":"   "},' +
        '{"DeveloperName":"Etapas_Chave","LOBA_Valor__c":";;"},' +
        '{"DeveloperName":"Emails_Janela_Dias"}]'
    );

    Assert.areEqual('Decisor', LOBA_Config.decisionMakerRole());
    Assert.areEqual(3, LOBA_Config.keyStages().size());
    Assert.areEqual(30, LOBA_Config.integerOf('Emails_Janela_Dias', 30));
  }

  @IsTest
  static void aTestSetsItsOwnValues() {
    LOBA_Config.setText(LOBA_Config.CLIENT_TYPE, 'Customer');
    LOBA_Config.setText(LOBA_Config.TIME_ZONE, 'America/New_York');
    LOBA_Config.setNumber('Emails_Janela_Dias', 10);
    LOBA_Config.setSwitch('Emails', false);

    Assert.areEqual('Customer', LOBA_Config.clientType());
    LOBA_Config.setText(LOBA_Config.PROPOSAL_STAGE, 'Proposal');
    Assert.areEqual('Proposal', LOBA_Config.proposalStage());
    Assert.areEqual('America/New_York', LOBA_Config.timeZone().getID());
    Assert.areEqual(10, LOBA_Config.integerOf('Emails_Janela_Dias', 30));
    Assert.isFalse(LOBA_Config.isOn('emails'));
    Assert.isTrue(LOBA_Config.isOn('Pitch'));

    LOBA_Config.setSwitch('Emails', true);
    Assert.isTrue(LOBA_Config.isOn('Emails'));

    LOBA_Config.reset();
    Assert.areEqual(
      'Cliente',
      LOBA_Config.clientType(),
      'After a reset the defaults are back'
    );
  }

  @IsTest
  static void configuredPairsAreAddedToTheDefaultsAndOverrideOnlyTheirWord() {
    Map<String, String> fallback = new Map<String, String>{
      'a' => '1',
      'b' => '2'
    };
    useRecords(
      '[{"DeveloperName":"Palavras","LOBA_Valor__c":" B = 9 ;c=3;sem igual;=4;"}]'
    );

    Map<String, String> pairs = LOBA_Config.mapOf('Palavras', fallback);

    Assert.areEqual(
      new Map<String, String>{ 'a' => '1', 'B' => '9', 'c' => '3' },
      pairs,
      'A pair adds a word or overrides one (case ignored); the rest of the defaults stay; a pair without = or a word is dropped'
    );
    Assert.areEqual(
      2,
      fallback.size(),
      'The fallback is never handed out itself'
    );
    Assert.areEqual(
      '2',
      fallback.get('b'),
      'The fallback keeps its own values'
    );
  }

  @IsTest
  static void aPairWithoutMeaningTakesTheDefaultWordAway() {
    Map<String, String> fallback = new Map<String, String>{
      'aprovacao' => 'x',
      'b' => '2'
    };
    LOBA_Config.setText('Palavras', 'Aprovação=; zzz= ');

    Assert.areEqual(
      new Map<String, String>{ 'b' => '2' },
      LOBA_Config.mapOf('Palavras', fallback),
      'word= removes the default word, accents and case ignored; removing a word that is not there changes nothing'
    );
  }

  @IsTest
  static void aPairOverridesTheDefaultWordWhateverItsAccentsAndCase() {
    Map<String, String> fallback = new Map<String, String>{
      'aprovacao' => 'x'
    };
    LOBA_Config.setText('Palavras', 'Aprovação=y');

    Assert.areEqual(
      new Map<String, String>{ 'Aprovação' => 'y' },
      LOBA_Config.mapOf('Palavras', fallback)
    );
  }

  @IsTest
  static void noRecordOrNoValidPairGivesTheDefaults() {
    Map<String, String> fallback = new Map<String, String>{ 'x' => 'y' };

    Assert.areEqual(
      fallback,
      LOBA_Config.mapOf('Chave_Que_Nao_Existe', fallback)
    );
    LOBA_Config.mapOf('Chave_Que_Nao_Existe', fallback).put('z', 'w');
    Assert.areEqual(1, fallback.size(), 'A copy, never the fallback itself');
    LOBA_Config.setText('Palavras', 'sem igual;;');
    Assert.areEqual(fallback, LOBA_Config.mapOf('Palavras', fallback));
  }

  @IsTest
  static void aLongValueContinuesInTheNextKeysInOrder() {
    useRecords(
      '[{"DeveloperName":"Palavras","LOBA_Valor__c":"c=3"},' +
        '{"DeveloperName":"Palavras_2","LOBA_Valor__c":"d=4"},' +
        '{"DeveloperName":"Palavras_3","LOBA_Valor__c":"e=5"},' +
        '{"DeveloperName":"Palavras_5","LOBA_Valor__c":"g=7"},' +
        '{"DeveloperName":"Lista","LOBA_Valor__c":"A"},' +
        '{"DeveloperName":"Lista_2","LOBA_Valor__c":"B;C"}]'
    );

    Assert.areEqual(
      new Map<String, String>{ 'c' => '3', 'd' => '4', 'e' => '5' },
      LOBA_Config.mapOf('Palavras', new Map<String, String>()),
      'Palavras_2, Palavras_3 … are read in order until one is missing; Palavras_5 is not read'
    );
    Assert.areEqual(
      new List<String>{ 'A', 'B', 'C' },
      LOBA_Config.listOf('Lista', new List<String>{ 'x' })
    );
  }

  @IsTest
  static void aWordListAddsToTheDefaultsAndTakesOutWhatStartsWithAMinus() {
    List<String> fallback = new List<String>{ 'caro', 'barato', 'valor' };
    useRecords(
      '[{"DeveloperName":"Palavras","LOBA_Valor__c":"Preço*; -CARO; barato"},' +
      '{"DeveloperName":"Palavras_2","LOBA_Valor__c":"-valor;novo"}]'
    );

    Assert.areEqual(
      new List<String>{ 'barato', 'Preço*', 'novo' },
      LOBA_Config.wordsOf('Palavras', fallback),
      'The defaults minus what starts with -, then the new words in the order written; a word already there is not repeated'
    );
    Assert.areEqual(
      new List<String>{ 'caro', 'barato', 'valor' },
      fallback,
      'The fallback is never changed'
    );
    Assert.areEqual(
      fallback,
      LOBA_Config.wordsOf('Chave_Que_Nao_Existe', fallback)
    );
  }

  @IsTest
  static void theKeysOfAPrefixAreFoundWithTheirContinuations() {
    useRecords(
      '[{"DeveloperName":"Palavras_Motivo_Preco","LOBA_Valor__c":"a"},' +
        '{"DeveloperName":"Palavras_Motivo_Preco_2","LOBA_Valor__c":"b"},' +
        '{"DeveloperName":"Outra","LOBA_Valor__c":"c"}]'
    );

    Assert.areEqual(
      new Set<String>{ 'palavras_motivo_preco', 'palavras_motivo_preco_2' },
      LOBA_Config.keysStartingWith('Palavras_Motivo_')
    );
  }

  @IsTest
  static void foldingIgnoresCaseAndAccents() {
    Assert.areEqual('preco', LOBA_Config.fold(' PREÇO '));
    Assert.areEqual(
      'aprovacao do gestor',
      LOBA_Config.fold('Aprovação do Gestor')
    );
  }

  @IsTest
  static void theFallbackListIsNeverHandedOutItself() {
    List<String> fallback = new List<String>{ 'a' };
    List<String> values = LOBA_Config.listOf('Chave_Que_Nao_Existe', fallback);
    values.add('b');

    Assert.areEqual(
      1,
      fallback.size(),
      'A caller that changes the result must not change the default'
    );
  }
}
