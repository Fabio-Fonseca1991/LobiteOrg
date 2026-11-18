/**
 * Tests for LOBA_PR_DescontosProposta (one per row of the design's decision table) and LOBA_PR_PercentagemComercial (the
 * rep's percentage in his words).
 * Clone of LOBA_DescontosPropostaTest (Quotation Manager v28), 2026-11-18.
 */
@IsTest
private class LOBA_PR_DescontosPropostaTest {
  private static final Date TODAY = Date.newInstance(2026, 10, 22);
  private static final LOBA_PR_RegrasProposta.Limites LIMITS = new LOBA_PR_RegrasProposta.Limites();

  @IsTest
  static void shouldGiveLoyalty5OnEquipment_WhenClientSince2021AndBoughtThisYear() {
    LOBA_PR_DescontosProposta.Decisao d = decide(
      replacement(),
      buyer(Date.newInstance(2021, 6, 15), Date.newInstance(2026, 2, 25)),
      30000,
      null
    );

    Assert.areEqual('Fidelização', d.regra, d.explicacao);
    Assert.areEqual(5, d.pct, 'Loyalty');
    Assert.areEqual('Equipamento', d.classeLinhas, 'Equipment lines');
    Assert.isFalse(d.pctDoComercial, 'A rule, not the rep');
  }

  @IsTest
  static void shouldRefuseLoyalty_WhenTheLastWonDealIsOlderThan24Months() {
    LOBA_PR_DescontosProposta.Decisao d = decide(
      replacement(),
      buyer(Date.newInstance(2021, 6, 15), Date.newInstance(2024, 9, 30)),
      30000,
      null
    );

    Assert.isNull(d.regra, 'Ex-cliente no longer active');
    Assert.areEqual(0, d.pct, 'No discount');
    Assert.isTrue(d.explicacao.contains('há mais de 24 meses'), d.explicacao);
  }

  @IsTest
  static void shouldRefuseLoyalty_WhenClientForLessThan3Years() {
    LOBA_PR_DescontosProposta.Decisao d = decide(
      replacement(),
      buyer(Date.newInstance(2024, 3, 1), Date.newInstance(2026, 2, 25)),
      30000,
      null
    );

    Assert.isNull(d.regra, 'Client since 2024');
  }

  @IsTest
  static void shouldTakeTheRepsPercent_WhenNewClientAbove10000() {
    LOBA_PR_DescontosProposta.Decisao d = decide(
      project(),
      new LOBA_PR_Comprador(),
      10500,
      8
    );

    Assert.areEqual('Primeira compra', d.regra, d.explicacao);
    Assert.areEqual(8, d.pct, 'His 8 %');
    Assert.isTrue(d.pctDoComercial, 'The rep chose it');
    Assert.isFalse(d.pedePercentagem, 'Already given');
  }

  @IsTest
  static void shouldAskForThePercent_WhenNewClientAbove10000AndNoneGiven() {
    LOBA_PR_DescontosProposta.Decisao d = decide(
      project(),
      new LOBA_PR_Comprador(),
      10500,
      null
    );

    Assert.isTrue(d.pedePercentagem, 'Ask the rep');
    Assert.isTrue(d.explicacao.contains('podes dar até 10 %'), d.explicacao);
  }

  @IsTest
  static void shouldGiveNothingWithTheReason_WhenNewClientBelow10000() {
    LOBA_PR_DescontosProposta.Decisao d = decide(
      project(),
      new LOBA_PR_Comprador(),
      9800,
      8
    );

    Assert.isNull(d.regra, 'Below the minimum');
    Assert.areEqual(0, d.pct, 'No discount');
    Assert.isFalse(d.pedePercentagem, 'Nothing to ask');
    Assert.isTrue(d.explicacao.contains('9 800 €'), d.explicacao);
  }

  @IsTest
  static void shouldGive5OnContractLines_WhenContractOf3Years() {
    LOBA_PR_DescontosProposta.Decisao d = decide(
      contract('3'),
      new LOBA_PR_Comprador(),
      0,
      null
    );

    Assert.areEqual('Contrato plurianual', d.regra, d.explicacao);
    Assert.areEqual(5, d.pct, 'Contract');
    Assert.areEqual('Contrato', d.classeLinhas, 'Contract lines');
  }

  @IsTest
  static void shouldGiveNothing_WhenContractOf1Year() {
    LOBA_PR_DescontosProposta.Decisao d = decide(
      contract('1'),
      new LOBA_PR_Comprador(),
      0,
      null
    );

    Assert.isNull(d.regra, '1 year');
    Assert.isTrue(d.explicacao.contains('a partir de 2 anos'), d.explicacao);
  }

  @IsTest
  static void shouldNameLoyaltyOnce_WhenLoyalClientSignsA2YearContract() {
    LOBA_PR_DescontosProposta.Decisao d = decide(
      contract('2'),
      buyer(Date.newInstance(2021, 6, 15), Date.newInstance(2026, 2, 25)),
      0,
      null
    );

    Assert.areEqual('Fidelização', d.regra, 'One rule named');
    Assert.areEqual(5, d.pct, 'Not 10: the highest only');
    Assert.areEqual('Contrato', d.classeLinhas, 'On the contract lines');
  }

  @IsTest
  static void shouldDiscountOnlyTheRulesLines_WhenApplied() {
    LOBA_PR_DescontosProposta.Decisao d = decide(
      project(),
      new LOBA_PR_Comprador(),
      10500,
      8
    );
    Product2 oven = new Product2(
      Id = fakeId(1),
      LOBA_Classe_Linha__c = 'Equipamento'
    );
    Product2 install = new Product2(
      Id = fakeId(2),
      LOBA_Classe_Linha__c = 'Servico'
    );
    Product2 detergent = new Product2(
      Id = fakeId(3),
      LOBA_Classe_Linha__c = 'Consumivel'
    );
    List<QuoteLineItem> lines = new List<QuoteLineItem>{
      new QuoteLineItem(Product2Id = oven.Id),
      new QuoteLineItem(Product2Id = install.Id),
      new QuoteLineItem(Product2Id = detergent.Id)
    };

    LOBA_PR_DescontosProposta.apply(
      d,
      lines,
      new Map<Id, Product2>{
        oven.Id => oven,
        install.Id => install,
        detergent.Id => detergent
      }
    );

    Assert.areEqual(8, lines[0].Discount, 'Equipment');
    Assert.isNull(lines[1].Discount, 'Installation never');
    Assert.isNull(lines[2].Discount, 'Consumables never');
  }

  @IsTest
  static void shouldReadOnlyWholeNumbersFrom0To10_WhenTheRepSaysHisPercent() {
    Map<String, Integer> valid = new Map<String, Integer>{
      '8' => 8,
      '8 %' => 8,
      '8%' => 8,
      'oito' => 8,
      'Oito por cento' => 8,
      '10' => 10,
      'zero' => 0,
      '' => 0
    };
    for (String words : valid.keySet()) {
      Assert.areEqual(
        valid.get(words),
        LOBA_PR_PercentagemComercial.parse(words),
        words
      );
    }
    Assert.areEqual(0, LOBA_PR_PercentagemComercial.parse(null), 'Blank');
    LOBA_PR_RegrasProposta.get().descontoNovoClienteMax = 8;
    try {
      LOBA_PR_PercentagemComercial.parse('9');
      Assert.fail('9 accepted above the rule\'s 8');
    } catch (LOBA_PR_PercentagemComercial.InvalidaException e) {
      Assert.areEqual(
        'Indica uma percentagem inteira de 0 a 8.',
        e.getMessage(),
        'The maximum comes from the rules'
      );
    }
    LOBA_PR_RegrasProposta.get().descontoNovoClienteMax = 10;
    for (
      String words : new List<String>{
        '8,5',
        '-3',
        '12',
        'onze',
        'metade',
        'oito e meio'
      }
    ) {
      try {
        LOBA_PR_PercentagemComercial.parse(words);
        Assert.fail(words + ' accepted');
      } catch (LOBA_PR_PercentagemComercial.InvalidaException e) {
        Assert.areEqual(
          'Indica uma percentagem inteira de 0 a 10.',
          e.getMessage(),
          words
        );
      }
    }
  }

  private static LOBA_PR_DescontosProposta.Decisao decide(
    Opportunity deal,
    LOBA_PR_Comprador buyer,
    Decimal equipment,
    Integer pct
  ) {
    return LOBA_PR_DescontosProposta.decide(
      deal,
      buyer,
      equipment,
      pct,
      LIMITS,
      TODAY
    );
  }

  private static LOBA_PR_Comprador buyer(Date firstWon, Date lastWon) {
    LOBA_PR_Comprador b = new LOBA_PR_Comprador();
    b.primeiraGanha = firstWon;
    b.ultimaGanha = lastWon;
    b.temGanha = true;
    return b;
  }

  private static Opportunity replacement() {
    return new Opportunity(
      RecordType = new RecordType(
        DeveloperName = 'LOBA_Substituicao_Equipamento'
      )
    );
  }

  private static Opportunity project() {
    return new Opportunity(
      RecordType = new RecordType(DeveloperName = 'LOBA_Projeto_Cozinha')
    );
  }

  private static Opportunity contract(String years) {
    return new Opportunity(
      RecordType = new RecordType(DeveloperName = 'LOBA_Contrato'),
      LOBA_Duracao_Contrato_Anos__c = years
    );
  }

  private static Id fakeId(Integer n) {
    return Id.valueOf('01t' + String.valueOf(n).leftPad(12, '0'));
  }
}
