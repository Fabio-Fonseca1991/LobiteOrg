/**
 * Tests for the agent action "LOBA Resumo da conta" on the showcase accounts.
 */
@IsTest
private class LOBA_ResumoContaTest {
  private static final String HOTEL = 'Hotel Teste';
  private static final String ENTITY = 'Entidade Teste';

  @TestSetup
  static void setup() {
    LOBA_TestDataFactory.createShowcases();
  }

  @IsTest
  static void shouldSummariseEstablishment_WithDealsPurchasesAndRegion() {
    LOBA_RiskRules.recordsOverride = LOBA_RiskTestData.riskRules();

    Test.startTest();
    LOBA_ResumoConta.Response response = ask(HOTEL);
    Test.stopTest();

    Assert.isTrue(response.sucesso, 'Summary: ' + response.erro);
    String summary = response.resumo;
    Assert.isTrue(
      summary.startsWith('CONTA ' + HOTEL + ' · Hotel · '),
      summary
    );
    Assert.isTrue(summary.contains(' · 150 quartos · Potencial A · '), summary);
    Assert.isTrue(summary.contains('\nSAZONALIDADE '), summary);
    Assert.isTrue(
      summary.contains(
        '\nOPORTUNIDADES ABERTAS 1: ' +
          LOBA_TestDataFactory.OPP_COMERCIAL +
          ' · Proposta · 45 000 € · prob. '
      ),
      summary
    );
    Assert.isTrue(summary.contains(' · risco Alto 60'), summary);
    Assert.isTrue(summary.contains('\nÚLTIMA INTERAÇÃO há '), summary);
    Assert.isTrue(
      summary.contains('\nCOMPRAS 12 meses: 1 ganha, 11 900 €: Confeção'),
      summary
    );
    Assert.isTrue(summary.contains('\nREFERÊNCIA REGIONAL Algarve'), summary);
    Assert.areEqual(1, response.registos.size(), 'A card for the open deal');
    Assert.areEqual(
      LOBA_TestDataFactory.OPP_COMERCIAL,
      response.registos[0].Name,
      'The open deal'
    );
    Assert.isTrue(
      summary.contains(' · Portugal: '),
      'Compared with the country: ' + summary
    );
  }

  @IsTest
  static void shouldListEstablishmentsAndDeals_WhenAccountIsAnEntity() {
    LOBA_ResumoConta.Response response = ask(ENTITY);

    Assert.isTrue(response.sucesso, 'Summary: ' + response.erro);
    Assert.isTrue(
      response.resumo.startsWith('CONTA ' + ENTITY + ' · Entidade'),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains('\nESTABELECIMENTOS '),
      response.resumo
    );
    Assert.isFalse(
      response.resumo.contains('\nSAZONALIDADE '),
      'Seasonality belongs to establishments'
    );
    String missingLine = response.resumo.substringAfter('\nSEM DADOS ');
    Assert.isFalse(
      missingLine.contains('potencial') || missingLine.contains('perfil'),
      'A group has no Perfil or Potencial of its own: ' + missingLine
    );
    Assert.isTrue(
      response.resumo.contains(
        '\nOPORTUNIDADES ABERTAS 1: ' + LOBA_TestDataFactory.OPP_VAZIA
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldShowTheGroupAndTheSeasons_WhenTheEstablishmentHasThem() {
    LOBA_RiskRules.recordsOverride = LOBA_RiskTestData.riskRules();
    joinTheGroup();

    LOBA_ResumoConta.Response response = ask(HOTEL);

    Assert.isTrue(response.sucesso, 'Summary: ' + response.erro);
    Assert.isTrue(
      response.resumo.contains(
        '\nGRUPO ' +
          ENTITY +
          ' · Cadeia nacional · compras centralizadas · 3 unidades\n'
      ),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains(
        '\nSAZONALIDADE Fecha parte do ano · época alta: agosto'
      ),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains(' · fechado: janeiro\n'),
      response.resumo
    );
  }

  @IsTest
  static void shouldListItsEstablishments_WhenTheEntityHasSome() {
    LOBA_RiskRules.recordsOverride = LOBA_RiskTestData.riskRules();
    joinTheGroup();

    LOBA_ResumoConta.Response response = ask(ENTITY);

    Assert.isTrue(response.sucesso, 'Summary: ' + response.erro);
    Assert.isTrue(
      response.resumo.contains('\nESTABELECIMENTOS 1: ' + HOTEL + ' (Hotel · '),
      response.resumo
    );
    Assert.isTrue(response.resumo.contains(' · 1 aberta)\n'), response.resumo);
    Assert.isTrue(
      response.resumo.contains('\nOPORTUNIDADES ABERTAS 2: '),
      'The entity\'s deal and its establishment\'s: ' + response.resumo
    );
  }

  @IsTest
  static void shouldListCandidates_WhenSeveralAccountsMatch() {
    LOBA_ResumoConta.Response response = ask('restaurante');

    Assert.isFalse(response.sucesso, 'Needs a choice');
    Assert.areEqual(LOBA_ResumoConta.ERROR_SEVERAL, response.erro, 'Message');
    Assert.areEqual(
      2,
      response.candidatos.split('\n').size(),
      response.candidatos
    );
  }

  @IsTest
  static void shouldSayNotFound_WhenNothingMatches() {
    LOBA_ResumoConta.Response response = ask('Conta inexistente');

    Assert.isFalse(response.sucesso, 'Not found');
    Assert.areEqual(
      'Conta não encontrada ou sem acesso: Conta inexistente.',
      response.erro,
      'Message'
    );
  }

  @IsTest
  static void shouldAskForAccount_WhenBlank() {
    Assert.areEqual(LOBA_ResumoConta.ERROR_BLANK, ask('').erro, 'Message');
  }

  @IsTest
  static void shouldListMissingFacts_WhenAccountIsIncomplete() {
    Account bare = LOBA_TestDataFactory.newEstablishment(
      'Café Incompleto',
      'Restauracao e bebidas',
      'Cafe'
    );
    bare.LOBA_Sazonalidade__c = null;
    insert bare;

    LOBA_ResumoConta.Response response = ask('Café Incompleto');

    Assert.isTrue(response.sucesso, 'Summary: ' + response.erro);
    String missingLine = response.resumo.substringAfter('\nSEM DADOS ');
    Assert.isTrue(missingLine.contains('sazonalidade'), missingLine);
    Assert.isTrue(
      response.resumo.contains('\nOPORTUNIDADES ABERTAS nenhuma'),
      response.resumo
    );
    Assert.isTrue(
      response.resumo.contains('\nÚLTIMA INTERAÇÃO sem interações registadas'),
      response.resumo
    );
  }

  @IsTest
  static void shouldGiveSummary_ToRepWithPermissionSet() {
    LOBA_RiskRules.recordsOverride = LOBA_RiskTestData.riskRules();
    User rep = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    LOBA_ResumoConta.Response response;

    System.runAs(rep) {
      response = ask(HOTEL);
    }

    Assert.isTrue(response.sucesso, 'Summary: ' + response.erro);
    Assert.isTrue(
      response.resumo.contains('\nOPORTUNIDADES ABERTAS 1: '),
      response.resumo
    );
  }

  /** Hotel Teste joins Entidade Teste (a national chain that buys centrally) and closes in January, busiest in August. */
  @IsTest
  static void shouldSayNoBalanceData_InTheAccountSummary() {
    LOBA_RiskRules.recordsOverride = LOBA_RiskTestData.riskRules();

    String summary = ask(HOTEL).resumo;

    Assert.isTrue(
      summary.contains('\nCONTA CORRENTE sem dados de conta corrente\n'),
      summary
    );
  }

  @IsTest
  static void shouldLeaveOutTheBalanceLine_WhenTheOrganisationHasNoCurrentAccount() {
    LOBA_RiskRules.recordsOverride = LOBA_RiskTestData.riskRules();
    LOBA_Config.setSwitch(LOBA_Capacidades.CURRENT_ACCOUNT, false);

    String summary = ask(HOTEL).resumo;

    Assert.isFalse(summary.contains('CONTA CORRENTE'), summary);
    Assert.isTrue(summary.contains('\nREFERÊNCIA REGIONAL '), summary);
  }

  @IsTest
  static void shouldShowTheOverdueAmount_InTheAccountSummary() {
    LOBA_RiskRules.recordsOverride = LOBA_RiskTestData.riskRules();
    update new Account(
      Id = [SELECT Id FROM Account WHERE Name = :HOTEL]
      .Id,
      LOBA_Limite_Credito__c = 20000,
      LOBA_Saldo_Aberto__c = 3200,
      LOBA_Valor_Vencido__c = 3200,
      LOBA_Dias_Atraso_Max__c = 75,
      LOBA_Saldo_Atualizado_Em__c = Datetime.now()
    );

    String summary = ask(HOTEL).resumo;

    Assert.isTrue(
      summary.contains(
        '\nCONTA CORRENTE ' +
          HOTEL +
          ': 3 200 € vencidos há 75 dias (Atenção) · saldo 3 200 € · crédito disponível 16 800 € de 20 000 €\n'
      ),
      summary
    );
  }

  private static void joinTheGroup() {
    Account entity = [SELECT Id FROM Account WHERE Name = :ENTITY];
    entity.LOBA_Gestao__c = 'Cadeia nacional';
    entity.LOBA_Compras_Centralizadas__c = true;
    entity.LOBA_Num_Unidades__c = 3;
    Account hotel = [SELECT Id FROM Account WHERE Name = :HOTEL];
    hotel.ParentId = entity.Id;
    hotel.LOBA_Sazonalidade__c = 'Fecha parte do ano';
    hotel.LOBA_Meses_Epoca_Alta__c = 'Agosto';
    hotel.LOBA_Meses_Fechado__c = 'Janeiro';
    update new List<Account>{ entity, hotel };
  }

  private static LOBA_ResumoConta.Response ask(String term) {
    LOBA_ResumoConta.Request request = new LOBA_ResumoConta.Request();
    request.conta = term;
    return LOBA_ResumoConta.obter(
      new List<LOBA_ResumoConta.Request>{ request }
    )[0];
  }
}
