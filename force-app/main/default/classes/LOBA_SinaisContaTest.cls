/**
 * Tests for the account signals (LOBA_SinaisConta) on in-memory accounts, with a fixed reference day
 * (16 October 2026).
 */
@IsTest
private class LOBA_SinaisContaTest {
  private static final Date TODAY = Date.newInstance(2026, 10, 16);

  @IsTest
  static void shouldFlagContractEnd_WhenWithin90Days() {
    Account account = new Account(
      LOBA_Fim_Contrato_Assistencia__c = TODAY.addDays(76)
    );

    Assert.areEqual(
      new List<String>{
        'contrato de assistência acaba a 31/12/2026 (daqui a 76 dias)'
      },
      LOBA_SinaisConta.signals(account, TODAY),
      'Contract ending'
    );
  }

  @IsTest
  static void shouldIgnoreContractEnd_WhenFurtherThan90Days() {
    Account account = new Account(
      LOBA_Fim_Contrato_Assistencia__c = TODAY.addDays(91)
    );

    Assert.isTrue(
      LOBA_SinaisConta.signals(account, TODAY).isEmpty(),
      'Too far'
    );
  }

  @IsTest
  static void shouldFlagHighSeason_WhenWithin120Days() {
    Account soon = new Account(LOBA_Meses_Epoca_Alta__c = 'Dezembro;Janeiro');
    Account later = new Account(
      LOBA_Meses_Epoca_Alta__c = 'Junho;Julho;Agosto'
    );

    Assert.areEqual(
      new List<String>{ 'época alta começa daqui a 46 dias' },
      LOBA_SinaisConta.signals(soon, TODAY),
      'December is 46 days away'
    );
    Assert.isTrue(
      LOBA_SinaisConta.signals(later, TODAY).isEmpty(),
      'June is too far'
    );
  }

  @IsTest
  static void shouldFlagWorksWindow_WhenClosedNowOrWithin60Days() {
    Account closedNow = new Account(LOBA_Meses_Fechado__c = 'Outubro;Novembro');
    Account closingSoon = new Account(LOBA_Meses_Fechado__c = 'Dezembro');
    Account closingLater = new Account(LOBA_Meses_Fechado__c = 'Fevereiro');

    Assert.areEqual(
      new List<String>{ 'está fechado agora: janela de obras' },
      LOBA_SinaisConta.signals(closedNow, TODAY),
      'Closed in October'
    );
    Assert.areEqual(
      new List<String>{ 'fecha daqui a 46 dias: janela de obras' },
      LOBA_SinaisConta.signals(closingSoon, TODAY),
      'Closes in December'
    );
    Assert.isTrue(
      LOBA_SinaisConta.signals(closingLater, TODAY).isEmpty(),
      'February is too far'
    );
  }

  @IsTest
  static void shouldFlagOldKitchen_WhenRenovatedTenOrMoreYearsAgo() {
    Account old = new Account(LOBA_Ano_Ultima_Remodelacao__c = 2016);
    Account recent = new Account(LOBA_Ano_Ultima_Remodelacao__c = 2017);

    Assert.areEqual(
      new List<String>{ 'cozinha remodelada em 2016, há 10 anos' },
      LOBA_SinaisConta.signals(old, TODAY),
      'Ten years'
    );
    Assert.isTrue(
      LOBA_SinaisConta.signals(recent, TODAY).isEmpty(),
      'Nine years'
    );
  }

  @IsTest
  static void shouldFlagFinancialSupport_WhenDeadlineWithin90Days() {
    Account parentGroup = new Account(
      LOBA_Apoio_Financeiro__c = 'Portugal 2030 eficiencia energetica',
      LOBA_Prazo_Apoio__c = TODAY.addDays(60)
    );
    Account site = new Account();
    site.Parent = parentGroup;
    Account none = new Account(
      LOBA_Apoio_Financeiro__c = 'Nenhum',
      LOBA_Prazo_Apoio__c = TODAY.addDays(60)
    );

    List<String> signals = LOBA_SinaisConta.signals(site, TODAY);

    Assert.areEqual(1, signals.size(), String.join(signals, ' | '));
    Assert.isTrue(signals[0].startsWith('apoio financeiro '), signals[0]);
    Assert.isTrue(
      signals[0].endsWith(' com prazo a 15/12/2026 (daqui a 60 dias)'),
      signals[0]
    );
    Assert.isTrue(
      LOBA_SinaisConta.signals(none, TODAY).isEmpty(),
      'No support'
    );
  }

  @IsTest
  static void shouldFlagLostClient_WhenExClientOrNoPurchaseFor18Months() {
    Account exClient = new Account(Type = 'Ex-cliente');
    Account quietClient = new Account(
      Type = 'Cliente',
      LOBA_Ultima_Encomenda__c = Date.newInstance(2025, 3, 10)
    );
    Account activeClient = new Account(
      Type = 'Cliente',
      LOBA_Ultima_Encomenda__c = TODAY.addMonths(-6)
    );

    Assert.areEqual(
      new List<String>{ 'ex-cliente' },
      LOBA_SinaisConta.signals(exClient, TODAY),
      'Ex-client'
    );
    Assert.areEqual(
      new List<String>{ 'sem compras há 19 meses' },
      LOBA_SinaisConta.signals(quietClient, TODAY),
      'Quiet client'
    );
    Assert.isTrue(
      LOBA_SinaisConta.signals(activeClient, TODAY).isEmpty(),
      'Bought 6 months ago'
    );
  }

  @IsTest
  static void shouldListEverySignal_InAFixedOrder() {
    Account account = new Account(
      Type = 'Ex-cliente',
      LOBA_Fim_Contrato_Assistencia__c = TODAY.addDays(30),
      LOBA_Ano_Ultima_Remodelacao__c = 2005
    );

    List<String> signals = LOBA_SinaisConta.signals(account, TODAY);

    Assert.areEqual(3, signals.size(), String.join(signals, ' | '));
    Assert.isTrue(
      signals[0].startsWith('contrato de assistência'),
      'Contract first'
    );
    Assert.isTrue(signals[1].startsWith('cozinha remodelada'), 'Kitchen next');
    Assert.areEqual('ex-cliente', signals[2], 'Client status last');
  }
}
