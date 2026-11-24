@IsTest
private class LOBA_ConsultarConsumoIATest {
  @TestSetup
  static void setup() {
    Account entity = LOBA_TestDataFactory.newEntity('Entidade Consumo Agente');
    insert entity;
    Account establishment = LOBA_TestDataFactory.newEstablishment(
      'Estabelecimento Consumo Agente',
      'Restauracao e bebidas',
      'Restaurante'
    );
    establishment.ParentId = entity.Id;
    insert establishment;
    Opportunity opportunity = new Opportunity(
      Name = 'Oportunidade Consumo Agente',
      AccountId = establishment.Id,
      StageName = 'Prospecting',
      CloseDate = Date.today().addDays(30)
    );
    insert opportunity;
    insert new LOBA_AI_Consumption__c(
      LOBA_Event_Key__c = 'agent-read-test',
      LOBA_Session_Key__c = 'agent-read-session',
      LOBA_Turn__c = 1,
      LOBA_Opportunity__c = opportunity.Id,
      LOBA_User__c = UserInfo.getUserId(),
      LOBA_Agent_API_Name__c = 'LOBA_Quotation_Manager',
      LOBA_Occurred_At__c = System.now(),
      LOBA_Observed_Action_Count__c = 2,
      LOBA_Tracking_Action_Count__c = 1,
      LOBA_Internal_Lower__c = 80,
      LOBA_Internal_Central__c = 100,
      LOBA_Internal_Stress__c = 500,
      LOBA_Estimated_Total_Tokens__c = 100,
      LOBA_Estimated_Flex_Credits__c = 40,
      LOBA_Method_Version__c = 'agent-read-test',
      LOBA_Status__c = 'Calculated'
    );
  }

  @IsTest
  static void returnsTheOpportunityTabValues() {
    Opportunity opportunity = [
      SELECT Id
      FROM Opportunity
      WHERE Name = 'Oportunidade Consumo Agente'
      LIMIT 1
    ];
    LOBA_ConsultarConsumoIA.Request request = new LOBA_ConsultarConsumoIA.Request();
    request.registo = opportunity.Id;

    Test.startTest();
    LOBA_ConsultarConsumoIA.Response result = LOBA_ConsultarConsumoIA.consultar(
      new List<LOBA_ConsultarConsumoIA.Request>{ request }
    )[0];
    Test.stopTest();

    System.assertEquals(
      true,
      result.sucesso,
      'Erro inesperado: ' + result.erro
    );
    System.assert(result.resumo.contains('Tokens centrais estimados: 100'));
    System.assert(result.resumo.contains('Flex Credits estimados: 40'));
    System.assert(result.resumo.contains('Valor total estimado: 0.20 €'));
    System.assert(result.resumo.contains('Eventos de consumo:'));
    System.assert(result.resumo.contains('não medições nativas'));
  }

  @IsTest
  static void returnsTheEntityConsolidationAndOpportunityDetail() {
    Account entity = [
      SELECT Id
      FROM Account
      WHERE Name = 'Entidade Consumo Agente'
      LIMIT 1
    ];
    LOBA_ConsultarConsumoIA.Request request = new LOBA_ConsultarConsumoIA.Request();
    request.registo = entity.Id;
    request.tipo = 'Account';

    Test.startTest();
    LOBA_ConsultarConsumoIA.Response result = LOBA_ConsultarConsumoIA.consultar(
      new List<LOBA_ConsultarConsumoIA.Request>{ request }
    )[0];
    Test.stopTest();

    System.assertEquals(
      true,
      result.sucesso,
      'Erro inesperado: ' + result.erro
    );
    System.assert(
      result.resumo.contains('entidade e dos seus estabelecimentos')
    );
    System.assert(result.resumo.contains('Oportunidades com consumo: 1'));
    System.assert(result.resumo.contains('Oportunidade Consumo Agente'));
    System.assert(result.resumo.contains('Estabelecimento Consumo Agente'));
  }

  @IsTest
  static void requiresTypeForANameAndReturnsOneResponsePerRequest() {
    LOBA_ConsultarConsumoIA.Request request = new LOBA_ConsultarConsumoIA.Request();
    request.registo = 'Oportunidade Consumo Agente';

    LOBA_ConsultarConsumoIA.Response result = LOBA_ConsultarConsumoIA.consultar(
      new List<LOBA_ConsultarConsumoIA.Request>{ request }
    )[0];

    System.assertEquals(false, result.sucesso);
    System.assertEquals(
      'Indica se o registo é uma Opportunity ou uma Account.',
      result.erro
    );
  }
}
