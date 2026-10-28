/**
 * Test data for LOBA tests: valid LOBA accounts, contacts, opportunities and activities, and the four showcase
 * records of the roadmap (Comercial, Role-play, Quotation, Controlo) in small form. Builders return unsaved
 * records with defaults that pass the LOBA validation rules; createShowcases() inserts the whole scenario.
 * Expected values the tests assert on are the public constants below.
 */
@IsTest
public class LOBA_TestDataFactory {
  // ─── Showcase names ──────────────────────────────────────────────────

  public static final String OPP_COMERCIAL = 'Teste Comercial';
  public static final String OPP_ROLEPLAY = 'Teste Role-play';
  public static final String OPP_QUOTATION = 'Teste Quotation';
  public static final String OPP_CONTROLO = 'Teste Controlo';
  public static final String OPP_VAZIA = 'Teste Vazia';
  public static final String ACCOUNT_CAFE = 'Café Teste';
  public static final String DECISOR_COMERCIAL = 'Rui Matos';

  // ─── Showcase facts (days are counted back from today) ────────────────

  public static final Integer COMERCIAL_CREATED_DAYS_AGO = 66;
  public static final Integer COMERCIAL_LAST_ACTIVITY_DAYS_AGO = 23;
  public static final Integer COMERCIAL_PURCHASE_DAYS_AGO = 245;
  public static final Decimal COMERCIAL_AMOUNT = 45000;
  /** The Comercial showcase's proposal expired this many days ago, as in the org. */
  public static final Integer COMERCIAL_PROPOSAL_EXPIRED_DAYS_AGO = 7;
  /** Days of validity left on the other showcase proposals. */
  public static final Integer PROPOSAL_DAYS_LEFT = 20;
  public static final Integer CONTROLO_LAST_ACTIVITY_DAYS_AGO = 3;
  public static final Integer QUOTATION_LAST_MEETING_DAYS_AGO = 7;
  public static final Integer SIMILAR_WON_CYCLE_DAYS = 90;

  public static final String RT_REPLACEMENT = 'LOBA_Substituicao_Equipamento';
  public static final String RT_PROJECT = 'LOBA_Projeto_Cozinha';
  public static final String RT_CONTRACT = 'LOBA_Contrato';

  // ─── Builders ────────────────────────────────────────────────────────

  /**
   * Unsaved Estabelecimento with the fields its categoria requires (registration and rooms for lodging,
   * seats and meals for food & drink).
   * @param name Account name
   * @param category LOBA_Categoria__c API value
   * @param establishmentType LOBA_Tipo_Estabelecimento__c API value
   * @return Unsaved account
   */
  public static Account newEstablishment(
    String name,
    String category,
    String establishmentType
  ) {
    Account record = new Account(
      Name = name,
      RecordTypeId = recordTypeId(Account.SObjectType, 'LOBA_Estabelecimento'),
      LOBA_Categoria__c = category,
      LOBA_Tipo_Estabelecimento__c = establishmentType,
      Type = 'Prospect'
    );
    if (category == 'Restauracao e bebidas') {
      record.LOBA_Lugares__c = 60;
      record.LOBA_Refeicoes_Dia__c = 120;
    } else {
      record.LOBA_Registo_Turismo__c = '12345';
      record.LOBA_Estado_Registo__c = 'Ativo';
      record.LOBA_Num_Quartos__c = 40;
    }
    return record;
  }

  /**
   * Unsaved Entidade (group or legal entity) with only a name.
   * @param name Account name
   * @return Unsaved account
   */
  public static Account newEntity(String name) {
    return new Account(
      Name = name,
      RecordTypeId = recordTypeId(Account.SObjectType, 'LOBA_Entidade')
    );
  }

  /**
   * Unsaved contact.
   * @param accountId Account Id
   * @param fullName First and last name separated by a space
   * @param channel LOBA_Canal_Preferido__c API value, or null
   * @return Unsaved contact
   */
  public static Contact newContact(
    Id accountId,
    String fullName,
    String channel
  ) {
    return new Contact(
      AccountId = accountId,
      FirstName = fullName.substringBefore(' '),
      LastName = fullName.substringAfter(' '),
      Title = 'Diretor de F&B',
      LOBA_Canal_Preferido__c = channel
    );
  }

  /**
   * Unsaved opportunity of a LOBA record type with the fields its stage requires: technical data for
   * projects past Qualificação, budget from Proposta on, contract type for contracts and a loss reason when lost.
   * @param name Opportunity name
   * @param accountId Account Id
   * @param recordTypeName LOBA record type developer name
   * @param stage StageName API value
   * @param closeDate Close date
   * @return Unsaved opportunity
   */
  public static Opportunity newOpportunity(
    String name,
    Id accountId,
    String recordTypeName,
    String stage,
    Date closeDate
  ) {
    Opportunity record = new Opportunity(
      Name = name,
      AccountId = accountId,
      RecordTypeId = recordTypeId(Opportunity.SObjectType, recordTypeName),
      StageName = stage,
      CloseDate = closeDate
    );
    if (recordTypeName == RT_PROJECT && stage != 'Qualificação') {
      record.LOBA_Data_Abertura__c = closeDate.addDays(120);
      record.LOBA_Energia__c = 'Eletrica';
      record.LOBA_Refeicoes_Dia_Previstas__c = 200;
    }
    if (
      recordTypeName != RT_CONTRACT &&
      (stage == 'Proposta' ||
      stage == 'Negociação' ||
      stage == 'Ganha')
    ) {
      record.LOBA_Orcamento_Indicado__c = 10000;
    }
    if (recordTypeName == RT_CONTRACT) {
      record.LOBA_Tipo_Contrato__c = 'Assistencia tecnica';
      record.LOBA_Duracao_Contrato_Anos__c = '1';
    }
    if (stage == 'Perdida') {
      record.LOBA_Motivo_Perda__c = 'Preco';
    }
    return record;
  }

  /**
   * Unsaved completed task on an opportunity.
   * @param opportunityId Opportunity Id
   * @param contactId Contact Id
   * @param subtype TaskSubtype: Call or Email
   * @param daysAgo Activity date, in days before today
   * @param opened LOBA_Email_Aberto__c (emails only)
   * @return Unsaved task
   */
  public static Task newTask(
    Id opportunityId,
    Id contactId,
    String subtype,
    Integer daysAgo,
    Boolean opened
  ) {
    return new Task(
      WhatId = opportunityId,
      WhoId = contactId,
      Subject = subtype + ' de teste',
      TaskSubtype = subtype,
      Status = 'Completed',
      ActivityDate = Date.today().addDays(-daysAgo),
      LOBA_Email_Aberto__c = opened == true
    );
  }

  /**
   * Unsaved one-hour meeting on an opportunity.
   * @param opportunityId Opportunity Id
   * @param contactId Contact Id
   * @param daysAgo Meeting date, in days before today
   * @return Unsaved event
   */
  public static Event newMeeting(
    Id opportunityId,
    Id contactId,
    Integer daysAgo
  ) {
    return new Event(
      WhatId = opportunityId,
      WhoId = contactId,
      Subject = 'Reunião de teste',
      ActivityDateTime = Datetime.newInstance(
        Date.today().addDays(-daysAgo),
        Time.newInstance(10, 0, 0, 0)
      ),
      DurationInMinutes = 60,
      Description = 'Resumo da reunião de teste.'
    );
  }

  /**
   * Unsaved client email received (Incoming, New), as Enhanced Email stores it.
   * @param relatedToId Related record (an opportunity), or null
   * @param subject Subject
   * @param body Text body
   * @param hoursAgo When it arrived, in hours before now
   * @return Unsaved email
   */
  public static EmailMessage newReceivedEmail(
    Id relatedToId,
    String subject,
    String body,
    Integer hoursAgo
  ) {
    return new EmailMessage(
      Incoming = true,
      Status = '0',
      Subject = subject,
      TextBody = body,
      FromAddress = 'cliente@exemplo.invalid',
      FromName = 'Cliente de teste',
      ToAddress = 'comercial@exemplo.invalid',
      MessageDate = Datetime.now().addHours(-hoursAgo),
      RelatedToId = relatedToId
    );
  }

  /**
   * Unsaved email sent by the rep (Sent).
   * @param relatedToId Related record (an opportunity), or null
   * @param hoursAgo When it was sent, in hours before now
   * @return Unsaved email
   */
  public static EmailMessage newSentEmail(Id relatedToId, Integer hoursAgo) {
    return new EmailMessage(
      Incoming = false,
      Status = '3',
      Subject = 'RE: pedido do cliente',
      TextBody = 'Resposta do comercial.',
      FromAddress = 'comercial@exemplo.invalid',
      ToAddress = 'cliente@exemplo.invalid',
      MessageDate = Datetime.now().addHours(-hoursAgo),
      RelatedToId = relatedToId
    );
  }

  /**
   * Inserts emails and links each to its client and to its owner, as synced mail arrives: a received email goes
   * from the client to the owner, a sent one from the owner to the client. Salesforce links the addresses itself;
   * a link to a record only takes when the address is that record's, so the emails get the real addresses.
   * @param emails Unsaved emails
   * @param clientIds The client (contact) of each email, in the same order; null for none
   * @param userId The rep (a user), or another recipient (a contact)
   */
  public static void insertEmails(
    List<EmailMessage> emails,
    List<Id> clientIds,
    Id userId
  ) {
    Set<Id> people = new Set<Id>(clientIds);
    people.add(userId);
    Map<Id, String> addresses = new Map<Id, String>();
    for (Contact person : [SELECT Id, Email FROM Contact WHERE Id IN :people]) {
      addresses.put(person.Id, person.Email);
    }
    for (User person : [SELECT Id, Email FROM User WHERE Id IN :people]) {
      addresses.put(person.Id, person.Email);
    }
    for (Integer i = 0; i < emails.size(); i++) {
      EmailMessage email = emails[i];
      String client = addresses.get(clientIds[i]);
      String owner = addresses.get(userId);
      if (email.Incoming) {
        email.FromAddress = client ?? email.FromAddress;
        email.ToAddress = owner;
      } else {
        email.FromAddress = owner;
        email.ToAddress = client ?? email.ToAddress;
      }
    }
    insert emails;
    List<EmailMessageRelation> relations = new List<EmailMessageRelation>();
    for (Integer i = 0; i < emails.size(); i++) {
      EmailMessage email = emails[i];
      Id clientId = clientIds[i];
      relations.add(
        new EmailMessageRelation(
          EmailMessageId = email.Id,
          RelationId = userId,
          RelationType = email.Incoming ? 'ToAddress' : 'FromAddress'
        )
      );
      if (clientId != null) {
        relations.add(
          new EmailMessageRelation(
            EmailMessageId = email.Id,
            RelationId = clientId,
            RelationType = email.Incoming ? 'FromAddress' : 'ToAddress'
          )
        );
      }
    }
    insert relations;
  }

  /**
   * Unsaved contact role.
   * @param opportunityId Opportunity Id
   * @param contactId Contact Id
   * @param role Role API value, e.g. Decisor
   * @param isPrimary Primary contact
   * @return Unsaved contact role
   */
  public static OpportunityContactRole newRole(
    Id opportunityId,
    Id contactId,
    String role,
    Boolean isPrimary
  ) {
    return new OpportunityContactRole(
      OpportunityId = opportunityId,
      ContactId = contactId,
      Role = role,
      IsPrimary = isPrimary
    );
  }

  /**
   * Inserts a user with a profile, optionally with a permission set (inside runAs to avoid mixed DML).
   * @param profileName Profile name, e.g. Standard User
   * @param permissionSetName Permission set API name, or null
   * @return Inserted user
   */
  public static User createUser(String profileName, String permissionSetName) {
    String uniqueKey = String.valueOf(Crypto.getRandomInteger()).remove('-');
    User newUser = new User(
      FirstName = 'Teste',
      LastName = 'LOBA ' + uniqueKey,
      Email = 'loba' + uniqueKey + '@example.com',
      Username = 'loba' + uniqueKey + '@lobite.test',
      Alias = 'lb' + uniqueKey.left(6),
      TimeZoneSidKey = 'Europe/Lisbon',
      LocaleSidKey = 'pt_PT',
      EmailEncodingKey = 'UTF-8',
      LanguageLocaleKey = 'en_US',
      ProfileId = [SELECT Id FROM Profile WHERE Name = :profileName LIMIT 1]
      .Id
    );
    System.runAs(new User(Id = UserInfo.getUserId())) {
      insert newUser;
      if (permissionSetName != null) {
        Id permissionSetId = [
          SELECT Id
          FROM PermissionSet
          WHERE Name = :permissionSetName
          LIMIT 1
        ]
        .Id;
        insert new PermissionSetAssignment(
          AssigneeId = newUser.Id,
          PermissionSetId = permissionSetId
        );
      }
    }
    return newUser;
  }

  private static User fixtureLoader;

  /** A fresh identity receives its permission before its first runAs/permission evaluation. */
  public static User historicalLoader() {
    if (fixtureLoader == null) {
      fixtureLoader = createUser('System Administrator', 'LOBA_Carga_Dados');
      // Explicit runtime grant in a test-only permission set. The separate configuration test verifies
      // LOBA_Carga_Dados itself; this must not repair that production metadata during test setup.
      System.runAs(new User(Id = UserInfo.getUserId())) {
        String grantSuffix = String.valueOf(Crypto.getRandomInteger())
          .remove('-');
        PermissionSet isolatedGrant = new PermissionSet(
          Name = 'LOBA_HistoryFixture_' + grantSuffix,
          Label = 'LOBA historical fixture ' + grantSuffix
        );
        Database.insert(isolatedGrant, AccessLevel.SYSTEM_MODE);
        Id permissionId = [
          SELECT Id
          FROM CustomPermission
          WHERE DeveloperName = 'LOBA_Importar_Historico'
          WITH SYSTEM_MODE
        ]
        .Id;
        Database.insert(
          new SetupEntityAccess(
            ParentId = isolatedGrant.Id,
            SetupEntityId = permissionId
          ),
          AccessLevel.SYSTEM_MODE
        );
        Database.insert(
          new PermissionSetAssignment(
            AssigneeId = fixtureLoader.Id,
            PermissionSetId = isolatedGrant.Id
          ),
          AccessLevel.SYSTEM_MODE
        );
      }
    }
    return fixtureLoader;
  }

  /** Explicit historical fixtures; neither the current actor nor any commercial user is elevated. */
  public static void insertHistoricalQuotes(List<Quote> quotes) {
    User loader = historicalLoader();
    System.runAs(loader) {
      Assert.isTrue(
        FeatureManagement.checkPermission('LOBA_Importar_Historico'),
        'The dedicated fixture loader must hold the explicit historical permission.'
      );
      Database.insert(quotes, AccessLevel.SYSTEM_MODE);
    }
  }

  /**
   * Record type Id by developer name.
   * @param objectType SObject type
   * @param developerName Record type developer name
   * @return Record type Id
   */
  public static Id recordTypeId(
    Schema.SObjectType objectType,
    String developerName
  ) {
    return objectType.getDescribe()
      .getRecordTypeInfosByDeveloperName()
      .get(developerName)
      .getRecordTypeId();
  }

  // ─── Showcase scenario ───────────────────────────────────────────────

  /**
   * Inserts the four showcase records, a near-empty opportunity and the history they rely on:
   * a Confeção purchase on the Comercial account, five closed restaurant kitchen projects (1 won, 2 lost on
   * price, 2 to a competitor) for the Role-play, two meetings on the Quotation, opened emails on the Controlo.
   */
  public static void createShowcases() {
    Map<String, Account> accounts = insertShowcaseAccounts();
    Map<String, Contact> contacts = insertShowcaseContacts(accounts);
    Map<String, Opportunity> opps = insertShowcaseOpportunities(accounts);
    insertShowcaseProposals(opps);
    insertSimilarRestaurantProjects(accounts.get('similar').Id);
    insertComercialPurchase(accounts.get('hotel').Id);
    insertShowcaseActivity(opps, contacts);
    Test.setCreatedDate(
      opps.get(OPP_COMERCIAL).Id,
      Datetime.now().addDays(-COMERCIAL_CREATED_DAYS_AGO)
    );
  }

  private static Map<String, Account> insertShowcaseAccounts() {
    Account hotel = newEstablishment(
      'Hotel Teste',
      'Empreendimento turistico',
      'Hotel'
    );
    hotel.LOBA_Classificacao__c = '5 estrelas';
    hotel.LOBA_Num_Quartos__c = 150;
    hotel.LOBA_Regiao__c = 'Algarve';
    hotel.Type = 'Cliente';
    hotel.LOBA_Fornecedor_Atual__c = 'Concorrente Teste, Lda.';
    hotel.LOBA_Ultima_Encomenda__c = Date.today()
      .addDays(-COMERCIAL_PURCHASE_DAYS_AGO);
    Account ruralHotel = newEstablishment(
      'Hotel Rural Teste',
      'Empreendimento turistico',
      'Hotel rural'
    );
    ruralHotel.LOBA_Classificacao__c = '4 estrelas';
    Account cafe = newEstablishment(
      ACCOUNT_CAFE,
      'Restauracao e bebidas',
      'Cafe'
    );
    cafe.Type = 'Cliente';
    Map<String, Account> accounts = new Map<String, Account>{
      'hotel' => hotel,
      'restaurant' => newEstablishment(
        'Restaurante Teste',
        'Restauracao e bebidas',
        'Restaurante'
      ),
      'similar' => newEstablishment(
        'Restaurante Semelhante Teste',
        'Restauracao e bebidas',
        'Restaurante'
      ),
      'ruralHotel' => ruralHotel,
      'cafe' => cafe,
      'entity' => newEntity('Entidade Teste')
    };
    insert accounts.values();
    return accounts;
  }

  private static Map<String, Contact> insertShowcaseContacts(
    Map<String, Account> accounts
  ) {
    Map<String, Contact> contacts = new Map<String, Contact>{
      OPP_COMERCIAL => newContact(
        accounts.get('hotel').Id,
        DECISOR_COMERCIAL,
        'Telefone'
      ),
      OPP_ROLEPLAY => newContact(
        accounts.get('restaurant').Id,
        'Nuno Valente',
        'Presencial'
      ),
      OPP_QUOTATION => newContact(
        accounts.get('ruralHotel').Id,
        'Helena Cardoso',
        'Email'
      ),
      'chef' => newContact(
        accounts.get('ruralHotel').Id,
        'Tiago Barros',
        'Telefone'
      ),
      'compras' => newContact(
        accounts.get('entity').Id,
        'Patrícia Monteiro',
        'Email'
      ),
      OPP_CONTROLO => newContact(
        accounts.get('cafe').Id,
        'Duarte Reis',
        'WhatsApp'
      )
    };
    insert contacts.values();
    return contacts;
  }

  private static Map<String, Opportunity> insertShowcaseOpportunities(
    Map<String, Account> accounts
  ) {
    Date today = Date.today();
    Opportunity comercial = newOpportunity(
      OPP_COMERCIAL,
      accounts.get('hotel').Id,
      RT_REPLACEMENT,
      'Proposta',
      today.addDays(36)
    );
    comercial.Amount = COMERCIAL_AMOUNT;
    comercial.LOBA_Orcamento_Indicado__c = COMERCIAL_AMOUNT;
    comercial.LOBA_Familia_Substituir__c = 'Confecao';
    comercial.LOBA_Equipamento_Substituir__c = 'Fornos combinados de 2014';
    Opportunity roleplay = newOpportunity(
      OPP_ROLEPLAY,
      accounts.get('restaurant').Id,
      RT_PROJECT,
      'Negociação',
      today.addDays(46)
    );
    roleplay.Amount = 63250;
    Opportunity quotation = newOpportunity(
      OPP_QUOTATION,
      accounts.get('ruralHotel').Id,
      RT_PROJECT,
      'Levantamento técnico',
      today.addDays(61)
    );
    quotation.Amount = 75000;
    Opportunity controlo = newOpportunity(
      OPP_CONTROLO,
      accounts.get('cafe').Id,
      RT_REPLACEMENT,
      'Proposta',
      today.addDays(21)
    );
    controlo.Amount = 12050;
    controlo.LOBA_Familia_Substituir__c = 'Cafetaria e bar';
    controlo.LOBA_Equipamento_Substituir__c = 'Máquina de café de 3 grupos';
    Map<String, Opportunity> opps = new Map<String, Opportunity>{
      OPP_COMERCIAL => comercial,
      OPP_ROLEPLAY => roleplay,
      OPP_QUOTATION => quotation,
      OPP_CONTROLO => controlo,
      OPP_VAZIA => newOpportunity(
        OPP_VAZIA,
        accounts.get('entity').Id,
        RT_REPLACEMENT,
        'Qualificação',
        today.addDays(30)
      )
    };
    insert opps.values();
    return opps;
  }

  /**
   * Unsaved proposal (Quote) presented to the client and validated by the rep, as the Passo 2 rule requires.
   * @param opportunityId Opportunity Id
   * @param daysToExpiry Days until it expires (negative: already expired)
   * @return Unsaved quote
   */
  public static Quote newProposal(Id opportunityId, Integer daysToExpiry) {
    return new Quote(
      Name = 'Proposta de teste',
      OpportunityId = opportunityId,
      Status = 'Presented',
      ExpirationDate = Date.today().addDays(daysToExpiry),
      LOBA_Validada__c = true,
      LOBA_Validada_Por__c = UserInfo.getUserId(),
      LOBA_Validada_Em__c = Datetime.now()
    );
  }

  /** The showcases past the proposal stage have their proposal, as in the org (Quotation is still in survey). */
  private static void insertShowcaseProposals(Map<String, Opportunity> opps) {
    insertHistoricalQuotes(
      new List<Quote>{
        newProposal(
          opps.get(OPP_COMERCIAL).Id,
          -COMERCIAL_PROPOSAL_EXPIRED_DAYS_AGO
        ),
        newProposal(opps.get(OPP_ROLEPLAY).Id, PROPOSAL_DAYS_LEFT),
        newProposal(opps.get(OPP_CONTROLO).Id, PROPOSAL_DAYS_LEFT)
      }
    );
  }

  private static void insertSimilarRestaurantProjects(Id accountId) {
    Date today = Date.today();
    Opportunity won = newOpportunity(
      'Semelhante ganha',
      accountId,
      RT_PROJECT,
      'Ganha',
      today.addDays(-100)
    );
    List<Opportunity> similar = new List<Opportunity>{ won };
    for (
      String reason : new List<String>{
        'Preco',
        'Preco',
        'Concorrencia',
        'Concorrencia'
      }
    ) {
      Opportunity lost = newOpportunity(
        'Semelhante perdida ' + similar.size(),
        accountId,
        RT_PROJECT,
        'Perdida',
        today.addDays(-20 - similar.size())
      );
      lost.LOBA_Motivo_Perda__c = reason;
      similar.add(lost);
    }
    insert similar;
    Test.setCreatedDate(
      won.Id,
      Datetime.now().addDays(-100 - SIMILAR_WON_CYCLE_DAYS)
    );
  }

  private static void insertComercialPurchase(Id accountId) {
    Product2 oven = new Product2(
      Name = 'Forno de teste',
      ProductCode = 'TST-CF',
      Family = 'Confecao',
      IsActive = true
    );
    insert oven;
    PricebookEntry price = new PricebookEntry(
      Pricebook2Id = Test.getStandardPricebookId(),
      Product2Id = oven.Id,
      UnitPrice = 11900,
      IsActive = true
    );
    insert price;
    Opportunity purchase = newOpportunity(
      'Compra de confeção',
      accountId,
      RT_REPLACEMENT,
      'Ganha',
      Date.today().addDays(-COMERCIAL_PURCHASE_DAYS_AGO)
    );
    purchase.Pricebook2Id = Test.getStandardPricebookId();
    purchase.LOBA_Familia_Substituir__c = 'Confecao';
    insert purchase;
    insert new OpportunityLineItem(
      OpportunityId = purchase.Id,
      PricebookEntryId = price.Id,
      Quantity = 1,
      UnitPrice = 11900
    );
    Test.setCreatedDate(
      purchase.Id,
      Datetime.now().addDays(-COMERCIAL_PURCHASE_DAYS_AGO - 45)
    );
  }

  private static void insertShowcaseActivity(
    Map<String, Opportunity> opps,
    Map<String, Contact> contacts
  ) {
    Id comercial = opps.get(OPP_COMERCIAL).Id;
    Id comercialContact = contacts.get(OPP_COMERCIAL).Id;
    Id quotation = opps.get(OPP_QUOTATION).Id;
    Id controlo = opps.get(OPP_CONTROLO).Id;
    Id controloContact = contacts.get(OPP_CONTROLO).Id;
    insert new List<OpportunityContactRole>{
      newRole(comercial, comercialContact, 'Decisor', true),
      newRole(
        opps.get(OPP_ROLEPLAY).Id,
        contacts.get(OPP_ROLEPLAY).Id,
        'Decisor',
        true
      ),
      newRole(quotation, contacts.get(OPP_QUOTATION).Id, 'Decisor', true),
      newRole(
        quotation,
        contacts.get('chef').Id,
        'Influenciador tecnico',
        false
      ),
      newRole(quotation, contacts.get('compras').Id, 'Compras', false),
      newRole(controlo, controloContact, 'Decisor', true)
    };
    insert new List<Task>{
      newTask(
        comercial,
        comercialContact,
        'Call',
        COMERCIAL_CREATED_DAYS_AGO - 1,
        null
      ),
      newTask(
        comercial,
        comercialContact,
        'Email',
        COMERCIAL_LAST_ACTIVITY_DAYS_AGO + 14,
        false
      ),
      newTask(
        comercial,
        comercialContact,
        'Email',
        COMERCIAL_LAST_ACTIVITY_DAYS_AGO,
        false
      ),
      newTask(
        opps.get(OPP_ROLEPLAY).Id,
        contacts.get(OPP_ROLEPLAY).Id,
        'Call',
        6,
        null
      ),
      newTask(
        controlo,
        controloContact,
        'Email',
        CONTROLO_LAST_ACTIVITY_DAYS_AGO + 3,
        true
      ),
      newTask(
        controlo,
        controloContact,
        'Email',
        CONTROLO_LAST_ACTIVITY_DAYS_AGO + 2,
        true
      ),
      newTask(
        controlo,
        controloContact,
        'Call',
        CONTROLO_LAST_ACTIVITY_DAYS_AGO,
        null
      )
    };
    insert new List<Event>{
      newMeeting(comercial, comercialContact, 51),
      newMeeting(quotation, contacts.get(OPP_QUOTATION).Id, 21),
      newMeeting(
        quotation,
        contacts.get('chef').Id,
        QUOTATION_LAST_MEETING_DAYS_AGO
      )
    };
  }
}
