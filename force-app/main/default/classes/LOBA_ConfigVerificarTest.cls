/**
 * LOBA_ConfigVerificar: each kind of wrong value is reported with its key, and a right one is not.
 */
@IsTest
private class LOBA_ConfigVerificarTest {
  private static Boolean mentions(List<String> problems, String text) {
    for (String problem : problems) {
      if (problem.contains(text)) {
        return true;
      }
    }
    return false;
  }

  private static String firstActiveStage() {
    for (
      Schema.PicklistEntry entry : Opportunity.StageName.getDescribe()
        .getPicklistValues()
    ) {
      if (entry.isActive()) {
        return entry.getValue();
      }
    }
    return null;
  }

  @IsTest
  static void wrongValuesAreReportedWithTheirKey() {
    LOBA_Config.setText(LOBA_Config.KEY_STAGES, 'Fase que não existe');
    LOBA_Config.setText(
      LOBA_Config.PROPOSAL_STAGES,
      'Outra fase que não existe'
    );
    LOBA_Config.setText(
      LOBA_Config.DECISION_MAKER_ROLE,
      'Papel que não existe'
    );
    LOBA_Config.setText(LOBA_Config.CLIENT_TYPE, 'Tipo que não existe');
    LOBA_Config.setText(LOBA_Config.BUSINESS_HOURS, 'Horário que não existe');
    LOBA_Config.setText(LOBA_Config.TIME_ZONE, 'Marte/Fobos');
    LOBA_Config.setText(LOBA_Config.SURVEY_STAGE, 'Visita que não existe');
    LOBA_Config.setText(
      LOBA_Config.CONTRACT_RECORD_TYPE,
      'Tipo_Que_Nao_Existe'
    );
    LOBA_Config.setText(LOBA_Config.SITE_RECORD_TYPE, 'Outro_Que_Nao_Existe');

    List<String> problems = LOBA_ConfigVerificar.problems();

    Assert.isTrue(
      mentions(problems, 'Etapa_Levantamento: «Visita que não existe»'),
      'Stage role: ' + problems
    );
    Assert.isTrue(
      mentions(problems, 'Tipo_Oportunidade_Contrato: «Tipo_Que_Nao_Existe»'),
      'Deal record type: ' + problems
    );
    Assert.isTrue(
      mentions(problems, 'Tipo_Conta_Local: «Outro_Que_Nao_Existe»'),
      'Account record type: ' + problems
    );

    Assert.isTrue(
      mentions(problems, 'Etapas_Chave: «Fase que não existe»'),
      'Key stage: ' + problems
    );
    Assert.isTrue(
      mentions(problems, 'Etapas_Com_Proposta: «Outra fase que não existe»'),
      'Proposal stage: ' + problems
    );
    Assert.isTrue(
      mentions(problems, 'Papel_Decisor: «Papel que não existe»'),
      'Role: ' + problems
    );
    Assert.isTrue(
      mentions(problems, 'Tipo_Cliente: «Tipo que não existe»'),
      'Account type: ' + problems
    );
    Assert.isTrue(
      mentions(problems, 'Horario_Empresa: '),
      'Business Hours: ' + problems
    );
    Assert.isTrue(
      mentions(problems, 'Fuso_Horario: «Marte/Fobos»'),
      'Time zone: ' + problems
    );
  }

  @IsTest
  static void wrongQuoteValuesAreReportedWithTheirKey() {
    LOBA_Config.setText(LOBA_Config.WON_STAGE, 'Fase ganha que não existe');
    LOBA_Config.setText(LOBA_Config.LOST_STAGE, 'Fase perdida que não existe');
    LOBA_Config.setText(
      LOBA_Config.ANSWER_WORDS,
      'entregue=Presented;caiu=Nope'
    );
    LOBA_Config.setText(LOBA_Config.STATUS_FILTER_WORDS, 'minuta=Nada');
    LOBA_Config.setText(
      LOBA_Config.REFUSAL_REASONS,
      'Preco;Motivo que nao existe'
    );
    LOBA_Config.setText(LOBA_Config.PAYMENT_TERMS, '30;abc;60');

    List<String> problems = LOBA_ConfigVerificar.problems();

    Assert.isTrue(
      mentions(problems, 'Etapa_Ganha: «Fase ganha que não existe»'),
      'Won stage: ' + problems
    );
    Assert.isTrue(
      mentions(problems, 'Etapa_Perdida: «Fase perdida que não existe»'),
      'Lost stage: ' + problems
    );
    Assert.isTrue(
      mentions(problems, 'Palavras_Estado_Proposta: «Nope»'),
      'Answer words: ' + problems
    );
    Assert.isFalse(
      mentions(problems, 'Palavras_Estado_Proposta: «Presented»'),
      'A right status is not reported: ' + problems
    );
    Assert.isTrue(
      mentions(problems, 'Palavras_Filtro_Estado: «Nada»'),
      'Filter words: ' + problems
    );
    Assert.isTrue(
      mentions(problems, 'Motivos_Recusa: «Motivo que nao existe»'),
      'Reason: ' + problems
    );
    Assert.isFalse(
      mentions(problems, 'Motivos_Recusa: «Preco»'),
      'A right reason is not reported: ' + problems
    );
    Assert.isTrue(
      mentions(problems, 'Prazos_Pagamento_Dias: «abc»'),
      'Terms: ' + problems
    );
    Assert.isFalse(
      mentions(problems, 'Prazos_Pagamento_Dias: «30»'),
      'A right term is not reported: ' + problems
    );
  }

  @IsTest
  static void malformedPairsAreReported() {
    LOBA_Config.setText(
      LOBA_Config.ANSWER_WORDS,
      'entregue Presented;=Presented;caiu=Denied;perdida='
    );
    LOBA_Config.setText(LOBA_Config.STATUS_FILTER_WORDS, 'semigual');
    LOBA_Config.setText(LOBA_Config.NUMBER_WORDS, 'oito=8;nove=x;abc');

    List<String> problems = LOBA_ConfigVerificar.problems();

    Assert.isTrue(
      mentions(problems, 'Palavras_Estado_Proposta: «entregue Presented»'),
      'No =: ' + problems
    );
    Assert.isTrue(
      mentions(problems, 'Palavras_Estado_Proposta: «=Presented»'),
      'No word: ' + problems
    );
    Assert.isFalse(
      mentions(problems, 'Palavras_Estado_Proposta: «caiu=Denied»'),
      'A right pair: ' + problems
    );
    Assert.isFalse(
      mentions(problems, 'Palavras_Estado_Proposta: «perdida=»'),
      'word= is the way to take a default word away: ' + problems
    );
    Assert.isTrue(
      mentions(problems, 'Palavras_Filtro_Estado: «semigual»'),
      problems.toString()
    );
    Assert.isTrue(
      mentions(problems, 'Numeros_Por_Extenso: «nove=x»'),
      'Not a whole number: ' + problems
    );
    Assert.isTrue(
      mentions(problems, 'Numeros_Por_Extenso: «abc»'),
      problems.toString()
    );
  }

  @IsTest
  static void aRecordOfWordsForAnUnknownReasonIsReported() {
    LOBA_Config.setText('Palavras_Motivo_Nao_Existe', 'x');
    LOBA_Config.setText('Palavras_Motivo_Preco', 'caro');
    LOBA_Config.setText('Palavras_Motivo_Preco_2', 'barato');
    LOBA_Config.setText('Palavras_Motivo_Prazo_de_entrega', 'tarde');

    List<String> problems = LOBA_ConfigVerificar.problems();

    Assert.isTrue(
      mentions(problems, 'palavras_motivo_nao_existe'),
      'Unknown reason: ' + problems
    );
    Assert.isFalse(
      mentions(problems, 'palavras_motivo_preco'),
      'A reason and its continuation key are fine: ' + problems
    );
    Assert.isFalse(
      mentions(problems, 'palavras_motivo_prazo_de_entrega'),
      'A reason with spaces: ' + problems
    );
  }

  @IsTest
  static void aStepTextThatRepeatsAnotherIsReported() {
    LOBA_Config.setText('Passo_Proposta_4', 'Em aprovação');
    LOBA_Config.setText('Passo_Proposta_5', '5 · EM APROVAÇÃO');
    LOBA_Config.setText('Passo_Proposta_6', '5 · em aprovacao');

    List<String> problems = LOBA_ConfigVerificar.problems();

    Assert.isTrue(
      mentions(problems, 'Passo_Proposta_6: o texto «5 · em aprovacao»'),
      'Same as step 5, without case or accents: ' + problems
    );
    Assert.isFalse(
      mentions(problems, 'Passo_Proposta_5:'),
      'The first one to have the text is fine: ' + problems
    );
    Assert.isFalse(
      mentions(problems, 'Passo_Proposta_4:'),
      'A different text: ' + problems
    );
  }

  @IsTest
  static void aStepRecordForAnUnknownStepIsReported() {
    LOBA_Config.setText('Passo_Proposta_9', 'Nono');
    LOBA_Config.setText('Passo_Proposta_8A', 'Ganha');
    LOBA_Config.setText('Passo_Proposta_1_2', 'Continuação que não existe');

    List<String> problems = LOBA_ConfigVerificar.problems();

    Assert.isTrue(
      mentions(problems, 'passo_proposta_9: não há um passo'),
      'Unknown step: ' + problems
    );
    Assert.isTrue(
      mentions(problems, 'passo_proposta_1_2: não há um passo'),
      'A step text is one value, with no continuation: ' + problems
    );
    Assert.isFalse(
      mentions(problems, 'passo_proposta_8a'),
      'A known step: ' + problems
    );
  }

  @IsTest
  static void lobitesOwnStepTextsAreNotReported() {
    List<String> problems = LOBA_ConfigVerificar.problems();

    Assert.isFalse(mentions(problems, 'Passo_Proposta_'), '' + problems);
    Assert.isFalse(mentions(problems, 'passo_proposta_'), '' + problems);
  }

  @IsTest
  static void lobitesOwnQuoteWordsAreNotReported() {
    List<String> problems = LOBA_ConfigVerificar.problems();

    Assert.isFalse(mentions(problems, 'Estado_Proposta_'), '' + problems);
    Assert.isFalse(mentions(problems, 'Palavras_'), '' + problems);
    Assert.isFalse(mentions(problems, 'Motivos_Recusa'), '' + problems);
    Assert.isFalse(mentions(problems, 'Prazos_Pagamento_Dias'), '' + problems);
    Assert.isFalse(mentions(problems, 'Etapa_Ganha'), '' + problems);
    Assert.isFalse(mentions(problems, 'Etapa_Perdida'), '' + problems);
  }

  @IsTest
  static void aCapabilityRecordThatNamesNoCapabilityIsReported() {
    LOBA_Config.setSwitch('Desconto', false);
    LOBA_Config.setSwitch('Nao_Existe', true);
    LOBA_Config.setSwitch(LOBA_Capacidades.PDF, false);

    List<String> problems = LOBA_ConfigVerificar.problems();

    Assert.isTrue(
      mentions(problems, 'desconto: não há uma capacidade'),
      '' + problems
    );
    Assert.isTrue(
      mentions(problems, 'nao_existe: não há uma capacidade'),
      '' + problems
    );
    Assert.isTrue(
      mentions(problems, 'Fase_Oportunidade'),
      'names the known ones: ' + problems
    );
    Assert.isFalse(mentions(problems, 'pdf: não há'), '' + problems);
  }

  @IsTest
  static void capabilitiesWithRightNamesAreNotReported() {
    for (String name : LOBA_Capacidades.names()) {
      LOBA_Config.setSwitch(name.toUpperCase(), false);
    }

    Assert.isFalse(
      mentions(LOBA_ConfigVerificar.problems(), 'não há uma capacidade'),
      '' + LOBA_ConfigVerificar.problems()
    );
  }

  @IsTest
  static void needsOffWithProductsOnIsReported() {
    LOBA_Config.setSwitch(LOBA_Capacidades.NEEDS, false);

    List<String> problems = LOBA_ConfigVerificar.problems();

    Assert.isTrue(
      mentions(problems, 'Necessidades: com as necessidades desligadas'),
      '' + problems
    );
    Assert.isTrue(mentions(problems, 'desliga também Produtos'), '' + problems);
  }

  @IsTest
  static void needsOffWithProductsOffOrProductsAloneOffIsNotReported() {
    LOBA_Config.setSwitch(LOBA_Capacidades.PRODUCTS, false);
    Assert.isFalse(
      mentions(LOBA_ConfigVerificar.problems(), 'desligadas'),
      'Products off alone'
    );

    LOBA_Config.setSwitch(LOBA_Capacidades.NEEDS, false);
    Assert.isFalse(
      mentions(LOBA_ConfigVerificar.problems(), 'desligadas'),
      'Both off'
    );
  }

  @IsTest
  static void withoutCapabilityRecordsNothingIsReported() {
    Assert.isFalse(
      mentions(LOBA_ConfigVerificar.problems(), 'capacidade'),
      '' + LOBA_ConfigVerificar.problems()
    );
  }

  @IsTest
  static void rightValuesAreNotReported() {
    String stage = firstActiveStage();
    LOBA_Config.setText(LOBA_Config.KEY_STAGES, stage);
    LOBA_Config.setText(LOBA_Config.PROPOSAL_STAGES, stage);
    LOBA_Config.setText(LOBA_Config.TIME_ZONE, 'America/New_York');
    BusinessHours anyHours = [
      SELECT Name
      FROM BusinessHours
      WHERE IsActive = TRUE
      LIMIT 1
    ];
    LOBA_Config.setText(LOBA_Config.BUSINESS_HOURS, anyHours.Name);

    List<String> problems = LOBA_ConfigVerificar.problems();

    Assert.isFalse(
      mentions(problems, 'Etapas_Chave'),
      'Key stage: ' + problems
    );
    Assert.isFalse(
      mentions(problems, 'Etapas_Com_Proposta'),
      'Proposal stage: ' + problems
    );
    Assert.isFalse(
      mentions(problems, 'Horario_Empresa'),
      'Business Hours: ' + problems
    );
    Assert.isFalse(
      mentions(problems, 'Fuso_Horario'),
      'Time zone: ' + problems
    );
  }
}
