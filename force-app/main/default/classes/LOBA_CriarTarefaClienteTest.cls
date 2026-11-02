/**
 * Tests for "LOBA Criar tarefa" when the rep names only the contact (LOBA_CriarTarefaCliente; review 2026-10-29,
 * finding 6): «Marca reunião com o Nuno Valente quinta às 15h» used to answer «Com que cliente é?».
 */
@IsTest
private class LOBA_CriarTarefaClienteTest {
  @TestSetup
  static void setup() {
    LOBA_TestDataFactory.createShowcases();
  }

  @IsTest
  static void shouldTakeTheContactsDeal_WhenOnlyTheContactIsNamed() {
    LOBA_CriarTarefa.Response response = prepare('reunião', 'Nuno Valente');

    Assert.isTrue(response.sucesso, 'Prepared: ' + response.erro);
    LOBA_PedidoRegisto pedido = LOBA_PedidoRegisto.fromJson(response.pedido);
    Assert.areEqual(
      opportunityId(LOBA_TestDataFactory.OPP_ROLEPLAY),
      pedido.relacionadoId,
      'Nuno Valente decides the Role-play deal'
    );
    Assert.areEqual(contactId('Valente'), pedido.contactoId, 'The contact');
    Assert.isTrue(
      response.resumo.contains(
        'oportunidade ' + LOBA_TestDataFactory.OPP_ROLEPLAY
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldIgnoreAccentsAndCase_InTheContactsName() {
    LOBA_CriarTarefa.Response response = prepare('tarefa', 'patricia monteiro');

    Assert.isTrue(response.sucesso, 'Prepared: ' + response.erro);
    Assert.areEqual(
      opportunityId(LOBA_TestDataFactory.OPP_QUOTATION),
      LOBA_PedidoRegisto.fromJson(response.pedido).relacionadoId,
      'Her role on the Quotation deal wins over the group\'s own open deal'
    );
  }

  @IsTest
  static void shouldUseTheAccount_WhenTheContactsAccountHasNoOpenDeal() {
    Id similarId = [
      SELECT Id
      FROM Account
      WHERE Name = 'Restaurante Semelhante Teste'
    ]
    .Id;
    insert LOBA_TestDataFactory.newContact(similarId, 'Inês Faria', 'Email');

    LOBA_CriarTarefa.Response response = prepare('tarefa', 'Inês Faria');

    Assert.isTrue(response.sucesso, 'Prepared: ' + response.erro);
    Assert.areEqual(
      similarId,
      LOBA_PedidoRegisto.fromJson(response.pedido).relacionadoId,
      'Linked to the account'
    );
    Assert.isTrue(
      response.resumo.contains('ligada à conta Restaurante Semelhante Teste'),
      response.resumo
    );
  }

  @IsTest
  static void shouldAskWhichDeal_WhenTheContactsAccountHasSeveral() {
    Account restaurant = [
      SELECT Id
      FROM Account
      WHERE Name = 'Restaurante Teste'
    ];
    insert LOBA_TestDataFactory.newContact(
      restaurant.Id,
      'Sofia Lemos',
      'Telefone'
    );
    insert LOBA_TestDataFactory.newOpportunity(
      'Teste Segunda',
      restaurant.Id,
      LOBA_TestDataFactory.RT_REPLACEMENT,
      'Qualificação',
      Date.today().addDays(30)
    );

    LOBA_CriarTarefa.Response response = prepare('tarefa', 'Sofia Lemos');

    Assert.isFalse(response.sucesso, 'Needs a choice');
    Assert.areEqual(
      'Sofia Lemos tem mais do que uma oportunidade aberta: diz qual é.',
      response.erro,
      'Message'
    );
    Assert.isTrue(
      response.candidatos.contains('Teste Segunda (Restaurante Teste)'),
      response.candidatos
    );
    Assert.isTrue(
      response.candidatos.contains(
        LOBA_TestDataFactory.OPP_ROLEPLAY + ' (Restaurante Teste)'
      ),
      response.candidatos
    );
  }

  @IsTest
  static void shouldAskWhichOne_WhenTwoContactsHaveTheName() {
    Id cafeId = [
      SELECT Id
      FROM Account
      WHERE Name = :LOBA_TestDataFactory.ACCOUNT_CAFE
    ]
    .Id;
    insert LOBA_TestDataFactory.newContact(cafeId, 'Rui Costa', 'Telefone');

    LOBA_CriarTarefa.Response response = prepare('tarefa', 'Rui');

    Assert.isFalse(response.sucesso, 'Needs a choice');
    Assert.areEqual(
      'Há mais do que um «Rui» nos teus contactos: diz qual é ou o cliente.',
      response.erro,
      'Message'
    );
    Assert.isTrue(
      response.candidatos.contains('Rui Matos · Hotel Teste'),
      response.candidatos
    );
    Assert.isTrue(
      response.candidatos.contains(
        'Rui Costa · ' + LOBA_TestDataFactory.ACCOUNT_CAFE
      ),
      response.candidatos
    );
  }

  @IsTest
  static void shouldAskForTheClient_WhenTheContactIsUnknown() {
    LOBA_CriarTarefa.Response response = prepare('tarefa', 'Joaquim Ninguém');

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.isTrue(
      response.erro.startsWith(
        'Com que cliente é? Não encontrei «Joaquim Ninguém»'
      ),
      response.erro
    );
  }

  @IsTest
  static void shouldStillAskForTheClient_WithoutAContact() {
    LOBA_CriarTarefa.Response response = prepare('tarefa', null);

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.areEqual(
      'Com que cliente é? Diz o nome da oportunidade ou da conta.',
      response.erro,
      'Message'
    );
  }

  @IsTest
  static void shouldFindTheContactWithoutAccents_AsARepWhoOwnsOnlyTheDeal() {
    User rep = repOwning(LOBA_TestDataFactory.OPP_QUOTATION);
    LOBA_CriarTarefa.Response response;

    System.runAs(rep) {
      response = prepare('tarefa', 'patricia');
    }

    Assert.isTrue(response.sucesso, 'Prepared: ' + response.erro);
    Assert.areEqual(
      opportunityId(LOBA_TestDataFactory.OPP_QUOTATION),
      LOBA_PedidoRegisto.fromJson(response.pedido).relacionadoId,
      'Her role on his deal finds her, though LIKE misses «Patrícia»'
    );
  }

  @IsTest
  static void shouldFindAContactOfHisDealsAccount_WithoutAccents() {
    User rep = repOwning(LOBA_TestDataFactory.OPP_ROLEPLAY);
    Id restaurantId = [
      SELECT Id
      FROM Account
      WHERE Name = 'Restaurante Teste'
    ]
    .Id;
    insert LOBA_TestDataFactory.newContact(restaurantId, 'Inês Faria', 'Email');
    LOBA_CriarTarefa.Response response;

    System.runAs(rep) {
      response = prepare('tarefa', 'ines');
    }

    Assert.isTrue(response.sucesso, 'Prepared: ' + response.erro);
    Assert.areEqual(
      opportunityId(LOBA_TestDataFactory.OPP_ROLEPLAY),
      LOBA_PedidoRegisto.fromJson(response.pedido).relacionadoId,
      'No role, but on the account of his only open deal there'
    );
  }

  @IsTest
  static void shouldFindTheContactByAnyWord_WhenOneHasNoAccent() {
    User rep = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    LOBA_CriarTarefa.Response response;

    System.runAs(rep) {
      response = prepare('tarefa', 'patricia monteiro');
    }

    Assert.isTrue(response.sucesso, 'Prepared: ' + response.erro);
    Assert.areEqual(
      opportunityId(LOBA_TestDataFactory.OPP_QUOTATION),
      LOBA_PedidoRegisto.fromJson(response.pedido).relacionadoId,
      '«monteiro» finds her though he owns none of her deals'
    );
  }

  @IsTest
  static void shouldResolveEachRequest_InOneCall() {
    List<LOBA_CriarTarefa.Request> requests = new List<LOBA_CriarTarefa.Request>{
      request('tarefa', 'Nuno Valente'),
      request('tarefa', 'Duarte Reis'),
      request('tarefa', 'Joaquim Ninguém')
    };

    List<LOBA_CriarTarefa.Response> responses = LOBA_CriarTarefa.criar(
      requests
    );

    Assert.areEqual(3, responses.size(), 'One answer per request');
    Assert.areEqual(
      opportunityId(LOBA_TestDataFactory.OPP_ROLEPLAY),
      LOBA_PedidoRegisto.fromJson(responses[0].pedido).relacionadoId,
      'First'
    );
    Assert.areEqual(
      opportunityId(LOBA_TestDataFactory.OPP_CONTROLO),
      LOBA_PedidoRegisto.fromJson(responses[1].pedido).relacionadoId,
      'Second'
    );
    Assert.isFalse(responses[2].sucesso, 'Third not found');
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static LOBA_CriarTarefa.Response prepare(
    String kind,
    String contact
  ) {
    return LOBA_CriarTarefa.criar(
      new List<LOBA_CriarTarefa.Request>{ request(kind, contact) }
    )[0];
  }

  /** A request a week ahead at 15h, without the client: only the contact. */
  private static LOBA_CriarTarefa.Request request(String kind, String contact) {
    LOBA_CriarTarefa.Request request = new LOBA_CriarTarefa.Request();
    request.confirmar = false;
    request.tipo = kind;
    request.canal = kind == 'tarefa' ? 'telefone' : null;
    request.data = LOBA_OpportunityContextFormatter.formatDate(
        Date.today().addDays(7)
      )
      .left(5);
    request.hora = '15h';
    request.contacto = contact;
    return request;
  }

  /** A rep like Ricardo (Minimum Access + LOBA_Agentes_Vendas) who owns the deal and not its account. */
  private static User repOwning(String dealName) {
    User rep = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    update new Opportunity(Id = opportunityId(dealName), OwnerId = rep.Id);
    return rep;
  }

  private static Id opportunityId(String name) {
    return [SELECT Id FROM Opportunity WHERE Name = :name].Id;
  }

  private static Id contactId(String lastName) {
    return [SELECT Id FROM Contact WHERE LastName = :lastName LIMIT 1].Id;
  }
}
