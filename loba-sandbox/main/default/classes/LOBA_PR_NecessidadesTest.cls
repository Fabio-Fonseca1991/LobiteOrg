/**
 * Tests for LOBA_PR_Necessidades: the rep's validated needs as numbered requirements and a deadline.
 * Clone of LOBA_NecessidadesTest (Quotation Manager v28), 2026-11-18.
 */
@IsTest
private class LOBA_PR_NecessidadesTest {
  private static final String VILA_GALE =
    '1. forno combinado elétrico 10 GN · 1 · RFP\n' +
    '2. placa de indução 4 zonas · 1 · RFP\n' +
    '3. abatedor de temperatura · 1 · RFP\n' +
    '4. máquina de lavar louça de capota · 1 · RFP\n' +
    '5. contrato de assistência 24 h 2 visitas · 1 · RFP\n' +
    '6. extração de fumos hotte 3 m · 1 · RFP\n' +
    'PRAZO 31/01/2027';

  @IsTest
  static void shouldParseSixRequirementsAndDeadline_WhenVilaGaleNeeds() {
    List<LOBA_PR_Necessidades.Requisito> needs = LOBA_PR_Necessidades.parse(
      VILA_GALE
    );

    Assert.areEqual(6, needs.size(), 'Six requirements');
    Assert.areEqual(1, needs[0].numero, 'Number');
    Assert.areEqual(
      'forno combinado elétrico 10 GN',
      needs[0].funcao,
      'Function'
    );
    Assert.areEqual(1, needs[0].quantidade, 'Quantity');
    Assert.areEqual('RFP', needs[0].fonte, 'Source');
    Assert.areEqual('extração de fumos hotte 3 m', needs[5].funcao, 'Last');
    Assert.areEqual(
      Date.newInstance(2027, 1, 31),
      LOBA_PR_Necessidades.prazo(VILA_GALE),
      'Deadline'
    );
  }

  @IsTest
  static void shouldRefuse_WhenEmpty() {
    try {
      LOBA_PR_Necessidades.parse('PRAZO 31/01/2027\n\n');
      Assert.fail('Empty needs accepted');
    } catch (LOBA_PR_Necessidades.FormatoException e) {
      Assert.areEqual(
        'Indica pelo menos um requisito.',
        e.getMessage(),
        'Message'
      );
    }
  }

  @IsTest
  static void shouldRefuseNamingTheLine_WhenQuantityNotWholeNumber() {
    try {
      LOBA_PR_Necessidades.parse(
        '1. forno · 1 · RFP\n2. placa de indução · 1,5 · RFP'
      );
      Assert.fail('1,5 accepted');
    } catch (LOBA_PR_Necessidades.FormatoException e) {
      Assert.isTrue(e.getMessage().startsWith('Linha 2:'), e.getMessage());
      Assert.isTrue(
        e.getMessage().contains('número inteiro ou ?'),
        e.getMessage()
      );
    }
  }

  @IsTest
  static void shouldRefuseNamingTheLine_WhenQuantityZeroOrNumberTooLong() {
    for (
      String text : new List<String>{
        '1. forno · 0 · RFP',
        '99999999999. forno · 1 · RFP'
      }
    ) {
      try {
        LOBA_PR_Necessidades.parse(text);
        Assert.fail('Accepted: ' + text);
      } catch (LOBA_PR_Necessidades.FormatoException e) {
        Assert.isTrue(e.getMessage().startsWith('Linha 1:'), e.getMessage());
      }
    }
  }

  @IsTest
  static void shouldRefuseTheDeadline_WhenTheDayDoesNotExist() {
    try {
      LOBA_PR_Necessidades.prazo('1. forno · 1 · RFP\nPRAZO 31/02/2027');
      Assert.fail('31/02/2027 accepted');
    } catch (LOBA_PR_Necessidades.FormatoException e) {
      Assert.areEqual(
        'O PRAZO 31/02/2027 não existe no calendário.',
        e.getMessage(),
        'Message'
      );
    }
  }

  @IsTest
  static void shouldRefuseNamingTheLine_WhenNotInTheFormat() {
    try {
      LOBA_PR_Necessidades.parse(
        '1. forno · 1 · RFP\nquero também uma fritadeira'
      );
      Assert.fail('Free text accepted');
    } catch (LOBA_PR_Necessidades.FormatoException e) {
      Assert.isTrue(e.getMessage().startsWith('Linha 2:'), e.getMessage());
    }
  }

  @IsTest
  static void shouldKeepUnknownQuantity_WhenQuestionMark() {
    List<LOBA_PR_Necessidades.Requisito> needs = LOBA_PR_Necessidades.parse(
      '1. fritadeira · ? · comercial'
    );

    Assert.isNull(needs[0].quantidade, 'Unknown quantity');
    Assert.areEqual('comercial', needs[0].fonte, 'Source');
  }

  @IsTest
  static void shouldRenumberAndNormalise_WhenFormatting() {
    List<LOBA_PR_Necessidades.Requisito> needs = LOBA_PR_Necessidades.parse(
      '3) forno combinado · 2 · Reuniao\n7. fritadeira · ? · COMERCIAL'
    );

    String text = LOBA_PR_Necessidades.format(
      needs,
      Date.newInstance(2027, 1, 31)
    );

    Assert.areEqual(
      '1. forno combinado · 2 · reunião\n2. fritadeira · ? · comercial\nPRAZO 31/01/2027',
      text,
      'Normalised'
    );
    Assert.isNull(
      LOBA_PR_Necessidades.prazo(text.substringBefore('\nPRAZO')),
      'No deadline line'
    );
  }
}
