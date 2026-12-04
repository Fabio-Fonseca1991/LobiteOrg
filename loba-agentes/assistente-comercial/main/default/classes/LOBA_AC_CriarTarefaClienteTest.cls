/**
 * Tests for the client of a "LOBA AC Criar tarefa" request. When the rep names only the contact
 * (LOBA_AC_CriarTarefaCliente): «marca reunião com a Ana Lopes quinta às 15h» takes the client from the contact instead
 * of asking «Com que cliente é?». When the client or the contact he names fits several, it asks which one.
 *
 * The records are the org's own model (LOBA_AC_TestData: the configured record type, stages and decision-maker role).
 * A test makes at most one user, and none in the setup: an org may have a single free licence. The tests that say who
 * owns what give the other records to that user and run as the running user, so they hold whatever the org's sharing
 * model: they only need the running user to see records he doesn't own, as the administrator who deploys does. One
 * test runs as a rep with the agent's permission set, on what any deal owner sees: his deal and its account's
 * contacts.
 */
@IsTest
private class LOBA_AC_CriarTarefaClienteTest {
  private static final String GROUP_ACCOUNT = 'Grupo Teste AC';
  private static final String UNIT_ACCOUNT = 'Unidade Teste AC';
  private static final String QUIET_ACCOUNT = 'Cliente Sem Negócio AC';
  private static final String GROUP_DEAL = 'Rollout do Grupo Teste';
  private static final String UNIT_DEAL = 'Service Cloud da Unidade Teste';

  /**
   * The client with its decision-maker Ana Lopes on its open deal (LOBA_AC_TestData), a group with its buyer Patrícia
   * Monteiro and its own open deal, a unit with Rui Matos and an open deal where Patrícia has a role, and a client
   * without deals.
   */
  @TestSetup
  static void setup() {
    LOBA_AC_TestData.createDealWithDecisionMaker();
    Account groupAccount = LOBA_AC_TestData.newAccount(GROUP_ACCOUNT);
    Account unit = LOBA_AC_TestData.newAccount(UNIT_ACCOUNT);
    insert new List<Account>{
      groupAccount,
      unit,
      LOBA_AC_TestData.newAccount(QUIET_ACCOUNT)
    };
    Contact buyer = newContact(groupAccount.Id, 'Patrícia Monteiro');
    insert new List<Contact>{ buyer, newContact(unit.Id, 'Rui Matos') };
    Opportunity unitDeal = LOBA_AC_TestData.newOpportunity(
      unit.Id,
      UNIT_DEAL,
      LOBA_AC_Config.STAGE_DEMO,
      12000,
      Date.today().addDays(30)
    );
    insert new List<Opportunity>{
      unitDeal,
      LOBA_AC_TestData.newOpportunity(
        groupAccount.Id,
        GROUP_DEAL,
        LOBA_AC_Config.STAGE_QUALIFY,
        30000,
        Date.today().addDays(40)
      )
    };
    // Any role counts, so she gets one without a name: the role picklist is each org's own.
    insert LOBA_AC_TestData.fillRequired(
      new OpportunityContactRole(
        OpportunityId = unitDeal.Id,
        ContactId = buyer.Id
      )
    );
  }

  @IsTest
  static void shouldTakeTheContactsDeal_WhenOnlyTheContactIsNamed() {
    LOBA_AC_CriarTarefa.Response response = prepare('reunião', 'Ana Lopes');

    Assert.isTrue(response.sucesso, 'Prepared: ' + response.erro);
    LOBA_AC_PedidoRegisto pedido = LOBA_AC_PedidoRegisto.fromJson(
      response.pedido
    );
    Assert.areEqual(
      opportunityId(LOBA_AC_TestData.DEAL),
      pedido.relacionadoId,
      'Ana Lopes decides that deal'
    );
    Assert.areEqual(contactId('Lopes'), pedido.contactoId, 'The contact');
    Assert.isTrue(
      response.resumo.contains('oportunidade ' + LOBA_AC_TestData.DEAL),
      response.resumo
    );
  }

  @IsTest
  static void shouldIgnoreAccentsAndCase_WhenTheContactIsTypedPlain() {
    LOBA_AC_CriarTarefa.Response response = prepare(
      'tarefa',
      'patricia monteiro'
    );

    Assert.isTrue(response.sucesso, 'Prepared: ' + response.erro);
    LOBA_AC_PedidoRegisto pedido = LOBA_AC_PedidoRegisto.fromJson(
      response.pedido
    );
    Assert.areEqual(
      opportunityId(UNIT_DEAL),
      pedido.relacionadoId,
      'Her role on the unit\'s deal wins over the group\'s own open deal'
    );
    Assert.areEqual(contactId('Monteiro'), pedido.contactoId, 'The contact');
  }

  @IsTest
  static void shouldUseTheAccount_WhenTheContactsAccountHasNoOpenDeal() {
    Id quietId = accountId(QUIET_ACCOUNT);
    insert newContact(quietId, 'Inês Faria');

    LOBA_AC_CriarTarefa.Response response = prepare('tarefa', 'Inês Faria');

    Assert.isTrue(response.sucesso, 'Prepared: ' + response.erro);
    Assert.areEqual(
      quietId,
      LOBA_AC_PedidoRegisto.fromJson(response.pedido).relacionadoId,
      'Linked to the account'
    );
    Assert.isTrue(
      response.resumo.contains('ligada à conta ' + QUIET_ACCOUNT),
      response.resumo
    );
  }

  @IsTest
  static void shouldTakeTheAccountsOnlyOpenDeal_WhenTheContactHasNoRole() {
    LOBA_AC_CriarTarefa.Response response = prepare('tarefa', 'Rui Matos');

    Assert.isTrue(response.sucesso, 'Prepared: ' + response.erro);
    Assert.areEqual(
      opportunityId(UNIT_DEAL),
      LOBA_AC_PedidoRegisto.fromJson(response.pedido).relacionadoId,
      'No role, but his account has one open deal'
    );
  }

  @IsTest
  static void shouldAskWhichDeal_WhenTheContactsAccountHasSeveral() {
    Id clientId = accountId(LOBA_AC_TestData.ACCOUNT);
    insert newContact(clientId, 'Sofia Lemos');
    insert LOBA_AC_TestData.newOpportunity(
      clientId,
      'Teste Segunda',
      LOBA_AC_Config.STAGE_QUALIFY,
      5000,
      Date.today().addDays(30)
    );

    LOBA_AC_CriarTarefa.Response response = prepare('tarefa', 'Sofia Lemos');

    Assert.isFalse(response.sucesso, 'Needs a choice');
    Assert.areEqual(
      'Sofia Lemos tem mais do que uma oportunidade aberta: diz qual é.',
      response.erro,
      'Message'
    );
    Assert.areEqual(
      LOBA_AC_TestData.DEAL +
        ' (' +
        LOBA_AC_TestData.ACCOUNT +
        ')\nTeste Segunda (' +
        LOBA_AC_TestData.ACCOUNT +
        ')',
      response.candidatos,
      'Both deals, by name'
    );
    Assert.isNull(response.pedido, 'Nothing prepared');
  }

  @IsTest
  static void shouldAskWhichOne_WhenTwoContactsHaveTheName() {
    insert newContact(accountId(QUIET_ACCOUNT), 'Rui Costa');

    LOBA_AC_CriarTarefa.Response response = prepare('tarefa', 'Rui');

    Assert.isFalse(response.sucesso, 'Needs a choice');
    Assert.areEqual(
      'Há mais do que um «Rui» nos teus contactos: diz qual é ou o cliente.',
      response.erro,
      'Message'
    );
    Assert.areEqual(
      'Rui Costa · ' + QUIET_ACCOUNT + '\nRui Matos · ' + UNIT_ACCOUNT,
      response.candidatos,
      'Each with his account, by name'
    );
  }

  @IsTest
  static void shouldListFiveCandidatesAtMost_WhenManyContactsHaveTheName() {
    Id quietId = accountId(QUIET_ACCOUNT);
    List<Contact> people = new List<Contact>();
    for (
      String lastName : new List<String>{
        'Alves',
        'Bento',
        'Cruz',
        'Dias',
        'Esteves',
        'Fonseca'
      }
    ) {
      people.add(newContact(quietId, 'Marta ' + lastName));
    }
    insert people;

    LOBA_AC_CriarTarefa.Response response = prepare('tarefa', 'Marta');

    Assert.isFalse(response.sucesso, 'Needs a choice');
    Assert.areEqual(
      5,
      response.candidatos.split('\n').size(),
      response.candidatos
    );
    Assert.isTrue(
      response.candidatos.startsWith('Marta Alves · ' + QUIET_ACCOUNT),
      response.candidatos
    );
    Assert.isFalse(
      response.candidatos.contains('Marta Fonseca'),
      'The sixth by name is left out: ' + response.candidatos
    );
  }

  /**
   * The model sometimes sends the client's name in the contact slot and no client («marca uma chamada com a Cimentos
   * do Tejo», seen on a published agent as the rep on 2026-11-25, four times in four). Nobody has that name, so the
   * text is tried as the client, and the deal's decision-maker is the contact.
   */
  @IsTest
  static void shouldTakeTheTextAsTheClient_WhenTheContactSlotNamesAnAccount() {
    LOBA_AC_CriarTarefa.Response response = prepare(
      'tarefa',
      LOBA_AC_TestData.ACCOUNT
    );

    Assert.isTrue(response.sucesso, 'Prepared: ' + response.erro);
    LOBA_AC_PedidoRegisto pedido = LOBA_AC_PedidoRegisto.fromJson(
      response.pedido
    );
    Assert.areEqual(
      opportunityId(LOBA_AC_TestData.DEAL),
      pedido.relacionadoId,
      'The open deal of the account named in the contact slot'
    );
    Assert.areEqual(
      contactId('Lopes'),
      pedido.contactoId,
      'No person was named: the deal\'s decision-maker'
    );
  }

  /** The same slip with the client also named: the contact slot repeats the account, so nobody in particular was named. */
  @IsTest
  static void shouldUseTheDecisionMaker_WhenTheContactSlotRepeatsTheClient() {
    LOBA_AC_CriarTarefa.Response response = prepare(
      'tarefa',
      LOBA_AC_TestData.DEAL,
      LOBA_AC_TestData.ACCOUNT
    );

    Assert.isTrue(response.sucesso, 'Prepared: ' + response.erro);
    Assert.areEqual(
      contactId('Lopes'),
      LOBA_AC_PedidoRegisto.fromJson(response.pedido).contactoId,
      'The deal\'s decision-maker'
    );
  }

  @IsTest
  static void shouldAskForTheClient_WhenTheContactIsUnknown() {
    LOBA_AC_CriarTarefa.Response response = prepare(
      'tarefa',
      'Joaquim Ninguém'
    );

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.areEqual(
      'Com que cliente é? Não encontrei «Joaquim Ninguém» nos teus contactos: diz o nome da oportunidade ou da conta.',
      response.erro,
      'Message'
    );
    Assert.isNull(response.candidatos, 'Nobody to choose from');
  }

  @IsTest
  static void shouldAskForTheClient_WhenNoContactIsNamedEither() {
    LOBA_AC_CriarTarefa.Response response = prepare('tarefa', null);

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.areEqual(
      'Com que cliente é? Diz o nome da oportunidade ou da conta.',
      response.erro,
      'Message'
    );
  }

  /**
   * As a rep with the agent's permission set, who owns the deal and not its account: LIKE misses «Inês» for «ines»,
   * and she has no role, but she is on the account of his only open deal there.
   */
  @IsTest
  static void shouldFindAContactOfHisDealsAccount_WhenARepTypesHerWithoutAccents() {
    Id dealId = opportunityId(LOBA_AC_TestData.DEAL);
    insert newContact(accountId(LOBA_AC_TestData.ACCOUNT), 'Inês Faria');
    User rep = LOBA_AC_TestData.createUser(
      'Standard User',
      'LOBA_Assistente_Comercial'
    );
    update new Opportunity(Id = dealId, OwnerId = rep.Id);
    LOBA_AC_CriarTarefa.Response response;

    System.runAs(rep) {
      response = prepare('tarefa', 'ines');
    }

    Assert.isTrue(response.sucesso, 'Prepared: ' + response.erro);
    LOBA_AC_PedidoRegisto pedido = LOBA_AC_PedidoRegisto.fromJson(
      response.pedido
    );
    Assert.areEqual(dealId, pedido.relacionadoId, 'His deal on her account');
    Assert.areEqual(contactId('Faria'), pedido.contactoId, 'The contact');
  }

  /**
   * The running user owns only the deal: the contact sits on someone else's account, which has no deal of his, and
   * LIKE misses «Lúcia» for «lucia», so only her role on his deal finds her.
   */
  @IsTest
  static void shouldFindTheContactByHerRole_WhenHeOwnsOnlyTheDeal() {
    User colleague = LOBA_AC_TestData.createUser('Standard User', null);
    Account hers = accountOf(colleague, 'Cliente da Colega AC');
    Account dealAccount = accountOf(colleague, 'Cliente do Negócio AC');
    insert new List<Account>{ hers, dealAccount };
    Contact lucia = newContact(hers.Id, 'Lúcia Bastos');
    insert lucia;
    Opportunity mine = LOBA_AC_TestData.newOpportunity(
      dealAccount.Id,
      'Negócio Só Dele AC',
      LOBA_AC_Config.STAGE_PROPOSAL,
      9000,
      Date.today().addDays(15)
    );
    insert mine;
    insert LOBA_AC_TestData.fillRequired(
      new OpportunityContactRole(OpportunityId = mine.Id, ContactId = lucia.Id)
    );

    LOBA_AC_CriarTarefa.Response response = prepare('tarefa', 'lucia');

    Assert.isTrue(response.sucesso, 'Prepared: ' + response.erro);
    LOBA_AC_PedidoRegisto pedido = LOBA_AC_PedidoRegisto.fromJson(
      response.pedido
    );
    Assert.areEqual(mine.Id, pedido.relacionadoId, 'Her role on his deal');
    Assert.areEqual(lucia.Id, pedido.contactoId, 'The contact');
  }

  /**
   * The running user owns neither her account nor her deal, so nothing he works with finds her: «bastos» does, by
   * LIKE, though «lucia» alone would miss «Lúcia».
   */
  @IsTest
  static void shouldFindTheContactByAnyWord_WhenHeOwnsNothingOfHers() {
    User colleague = LOBA_AC_TestData.createUser('Standard User', null);
    Account hers = accountOf(colleague, 'Cliente da Colega AC');
    insert hers;
    Contact lucia = newContact(hers.Id, 'Lúcia Bastos');
    insert lucia;
    Opportunity colleaguesDeal = LOBA_AC_TestData.newOpportunity(
      hers.Id,
      'Negócio da Colega AC',
      LOBA_AC_Config.STAGE_PROPOSAL,
      9000,
      Date.today().addDays(15)
    );
    colleaguesDeal.OwnerId = colleague.Id;
    insert colleaguesDeal;

    LOBA_AC_CriarTarefa.Response response = prepare('tarefa', 'lucia bastos');

    Assert.isTrue(response.sucesso, 'Prepared: ' + response.erro);
    Assert.areEqual(
      colleaguesDeal.Id,
      LOBA_AC_PedidoRegisto.fromJson(response.pedido).relacionadoId,
      '«bastos» finds her though he owns none of her deals'
    );
  }

  @IsTest
  static void shouldResolveEachRequest_WhenSeveralComeInOneCall() {
    List<LOBA_AC_CriarTarefa.Request> requests = new List<LOBA_AC_CriarTarefa.Request>{
      request('tarefa', 'Ana Lopes'),
      request('tarefa', 'Rui Matos'),
      request('tarefa', 'Joaquim Ninguém')
    };

    Test.startTest();
    List<LOBA_AC_CriarTarefa.Response> responses = LOBA_AC_CriarTarefa.criar(
      requests
    );
    Test.stopTest();

    Assert.areEqual(3, responses.size(), 'One answer per request');
    Assert.areEqual(
      opportunityId(LOBA_AC_TestData.DEAL),
      LOBA_AC_PedidoRegisto.fromJson(responses[0].pedido).relacionadoId,
      'First'
    );
    Assert.areEqual(
      opportunityId(UNIT_DEAL),
      LOBA_AC_PedidoRegisto.fromJson(responses[1].pedido).relacionadoId,
      'Second'
    );
    Assert.isFalse(responses[2].sucesso, 'Third not found');
  }

  // ─── The client named fits several ───────────────────────────────────

  @IsTest
  static void shouldAskWhichDeal_WhenTheClientNamedFitsSeveral() {
    LOBA_AC_CriarTarefa.Response response = prepare('tarefa', 'Teste AC', null);

    Assert.isFalse(response.sucesso, 'Needs a choice');
    Assert.areEqual(
      'Há mais do que uma oportunidade para «Teste AC»: diz qual é.',
      response.erro,
      'Message'
    );
    List<String> candidates = response.candidatos.split('\n');
    Assert.areEqual(3, candidates.size(), response.candidatos);
    Assert.isTrue(
      response.candidatos.contains(UNIT_DEAL + ' (' + UNIT_ACCOUNT),
      response.candidatos
    );
  }

  @IsTest
  static void shouldAskWhichAccount_WhenTheNameFitsSeveralWithoutOpenDeals() {
    String other = 'Parceiro Sem Negócio AC';
    insert LOBA_AC_TestData.newAccount(other);

    LOBA_AC_CriarTarefa.Response response = prepare(
      'tarefa',
      'Sem Negócio',
      null
    );

    Assert.isFalse(response.sucesso, 'Needs a choice');
    Assert.areEqual(
      'Há mais do que uma conta para «Sem Negócio»: diz qual é.',
      response.erro,
      'Message'
    );
    List<String> candidates = response.candidatos.split('\n');
    Assert.areEqual(2, candidates.size(), response.candidatos);
    Assert.isTrue(candidates[0].startsWith(QUIET_ACCOUNT), candidates[0]);
    Assert.isTrue(candidates[1].startsWith(other), candidates[1]);
  }

  @IsTest
  static void shouldAskWhichContact_WhenTwoOfTheClientHaveTheName() {
    insert newContact(accountId(LOBA_AC_TestData.ACCOUNT), 'Ana Reis');

    LOBA_AC_CriarTarefa.Response response = prepare(
      'tarefa',
      LOBA_AC_TestData.DEAL,
      'Ana'
    );

    Assert.isFalse(response.sucesso, 'Needs a choice');
    Assert.areEqual(
      'Há mais do que um «Ana» em ' +
        LOBA_AC_TestData.ACCOUNT +
        ': diz qual é.',
      response.erro,
      'Message'
    );
    Assert.areEqual('Ana Lopes\nAna Reis', response.candidatos, 'By name');
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static LOBA_AC_CriarTarefa.Response prepare(
    String kind,
    String contact
  ) {
    return prepare(kind, null, contact);
  }

  /** Prepares a request that names the client (a deal or an account), the contact, or both. */
  private static LOBA_AC_CriarTarefa.Response prepare(
    String kind,
    String client,
    String contact
  ) {
    LOBA_AC_CriarTarefa.Request words = request(kind, contact);
    words.relacionado = client;
    return LOBA_AC_CriarTarefa.criar(
      new List<LOBA_AC_CriarTarefa.Request>{ words }
    )[0];
  }

  /** A request a week ahead at 15h, without the client: only the contact. */
  private static LOBA_AC_CriarTarefa.Request request(
    String kind,
    String contact
  ) {
    LOBA_AC_CriarTarefa.Request request = new LOBA_AC_CriarTarefa.Request();
    request.confirmar = false;
    request.tipo = kind;
    request.canal = kind == 'tarefa' ? 'telefone' : null;
    request.data = LOBA_AC_OpportunityContextFormatter.formatDate(
        Date.today().addDays(7)
      )
      .left(5);
    request.hora = '15h';
    request.contacto = contact;
    return request;
  }

  /** A contact (not inserted) whose email carries no accents: «Patrícia» is not a valid address. */
  private static Contact newContact(Id accountId, String fullName) {
    Contact person = LOBA_AC_TestData.newContact(accountId, fullName, null);
    person.Email =
      LOBA_AC_Pesquisa.plain(fullName).replace(' ', '.') + '@exemplo.invalid';
    return person;
  }

  /** An account (not inserted) that belongs to another user. */
  private static Account accountOf(User owner, String name) {
    Account record = LOBA_AC_TestData.newAccount(name);
    record.OwnerId = owner.Id;
    return record;
  }

  private static Id opportunityId(String name) {
    return [SELECT Id FROM Opportunity WHERE Name = :name].Id;
  }

  private static Id accountId(String name) {
    return [SELECT Id FROM Account WHERE Name = :name].Id;
  }

  private static Id contactId(String lastName) {
    return [SELECT Id FROM Contact WHERE LastName = :lastName].Id;
  }
}
