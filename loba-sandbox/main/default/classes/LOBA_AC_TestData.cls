/**
 * Test records for the Assistente Comercial on LOBA's own model: a client account, contacts, deals of the configured
 * record types and stages (LOBA_AC_Config), meetings, tasks and client emails. Values stay in Amount: tests point the
 * value field at Amount (useAmount), so they don't depend on how the org computes its own value field. fillRequired
 * gives every record what the org's own required fields ask for; contacts take the configured client record type.
 */
@IsTest
public class LOBA_AC_TestData {
  public static final String ACCOUNT = 'Cliente Teste AC';
  public static final String DEAL = 'Implementação Sales Cloud Teste';
  /** Optional LOBA_Config_Org key: the DeveloperName of the client contacts' record type (blank = none is set). */
  public static final String CONTACT_RECORD_TYPE = LOBA_AC_Config.CONTACT_RECORD_TYPE;

  /** Points the deal value at Amount for this test (the org's value field may be a formula). */
  public static void useAmount() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.VALUE_FIELD, 'Amount');
  }

  /**
   * An account (not inserted).
   * @param name Account name
   * @return The account
   */
  public static Account newAccount(String name) {
    return (Account) fillRequired(
      new Account(
        Name = name,
        Type = LOBA_AC_Config.get(LOBA_AC_Config.CLIENT_TYPE),
        BillingCity = 'Lisboa',
        BillingCountry = 'Portugal'
      )
    );
  }

  /**
   * A client contact (not inserted), as the Lobite factory makes it, of the configured client record type.
   * @param accountId The account
   * @param fullName First and last name
   * @param channel Preferred channel (LOBA_Canal_Preferido__c), or null
   * @return The contact
   */
  public static Contact newContact(
    Id accountId,
    String fullName,
    String channel
  ) {
    String firstName = fullName.substringBefore(' ');
    String lastName = fullName.substringAfter(' ');
    Contact person = new Contact(
      AccountId = accountId,
      FirstName = firstName,
      LastName = lastName,
      Title = 'Diretor de TI',
      Email = LOBA_AC_Pesquisa.plain(firstName + '.' + lastName)
          .replace(' ', '.') + '@exemplo.invalid',
      LOBA_Canal_Preferido__c = channel
    );
    setRecordType(person, contactRecordTypeId());
    return (Contact) fillRequired(person);
  }

  /**
   * The client contacts' record type: the first active DeveloperName in the config key CONTACT_RECORD_TYPE, which an
   * org fills when it also keeps other people (its own staff) as contacts of another record type.
   * @return The record type Id; null when the key is blank
   */
  public static Id contactRecordTypeId() {
    List<String> names = LOBA_AC_Config.getList(CONTACT_RECORD_TYPE);
    Map<String, Schema.RecordTypeInfo> byDeveloperName = Contact.SObjectType.getDescribe()
      .getRecordTypeInfosByDeveloperName();
    for (String name : names) {
      Schema.RecordTypeInfo info = byDeveloperName.get(name);
      if (info != null && info.isActive() && info.isAvailable()) {
        return info.getRecordTypeId();
      }
    }
    if (!names.isEmpty()) {
      throw new IllegalArgumentException(
        'Tipo de registo de contacto inexistente ou indisponível para o utilizador: ' +
        String.join(names, ', ')
      );
    }
    return null;
  }

  /** Sets a record type by field name: an object without record types has no RecordTypeId to compile against. */
  private static void setRecordType(SObject record, Id recordTypeId) {
    if (recordTypeId != null) {
      record.put('RecordTypeId', recordTypeId);
    }
  }

  /**
   * An account (not inserted), for the tests ported from Lobite: LOBA has no establishment record types, so the
   * category and type are ignored.
   * @param name Account name
   * @param category Ignored
   * @param establishmentType Ignored
   * @return The account
   */
  public static Account newEstablishment(
    String name,
    String category,
    String establishmentType
  ) {
    return newAccount(name);
  }

  /**
   * A client email received (not inserted), as the Lobite factory makes it.
   * @param relatedToId Deal or null
   * @param subject Subject
   * @param body Text
   * @param hoursAgo Hours since it arrived
   * @return The email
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
   * An open deal of the first configured record type (not inserted).
   * @param accountId The account
   * @param name Deal name
   * @param stageKey A LOBA_AC_Config stage key (STAGE_QUALIFY…)
   * @param amount Value
   * @param closeDate Close date
   * @return The deal
   */
  public static Opportunity newOpportunity(
    Id accountId,
    String name,
    String stageKey,
    Decimal amount,
    Date closeDate
  ) {
    Opportunity deal = new Opportunity(
      AccountId = accountId,
      Name = name,
      StageName = LOBA_AC_Config.get(stageKey),
      Amount = amount,
      CloseDate = closeDate
    );
    setRecordType(deal, recordTypeId());
    return (Opportunity) fillRequired(deal);
  }

  /** The first configured Opportunity record type that exists, by developer name or name; null when none. */
  public static Id recordTypeId() {
    for (String name : LOBA_AC_Config.getList(LOBA_AC_Config.RECORD_TYPES)) {
      Map<String, Schema.RecordTypeInfo> byDeveloperName = Opportunity.SObjectType.getDescribe()
        .getRecordTypeInfosByDeveloperName();
      Map<String, Schema.RecordTypeInfo> byName = Opportunity.SObjectType.getDescribe()
        .getRecordTypeInfosByName();
      Schema.RecordTypeInfo info = byDeveloperName.get(name) ??
        byName.get(name);
      if (info != null && info.isActive() && info.isAvailable()) {
        return info.getRecordTypeId();
      }
    }
    return null;
  }

  /**
   * A meeting with a client (not inserted).
   * @param whatId Deal or account
   * @param subject Subject
   * @param starts Start
   * @return The event (one hour)
   */
  public static Event newMeeting(Id whatId, String subject, Datetime starts) {
    return (Event) fillRequired(
      new Event(
        WhatId = whatId,
        Subject = subject,
        StartDateTime = starts,
        EndDateTime = starts.addHours(1)
      )
    );
  }

  /**
   * A client email received on a deal (not inserted).
   * @param dealId The deal
   * @param sender The contact who wrote
   * @param subject Subject
   * @param body Text
   * @param received When
   * @return The email
   */
  public static EmailMessage newReceivedEmail(
    Id dealId,
    Contact sender,
    String subject,
    String body,
    Datetime received
  ) {
    return new EmailMessage(
      RelatedToId = dealId,
      Incoming = true,
      Status = '0',
      Subject = subject,
      TextBody = body,
      FromAddress = sender.Email,
      FromName = sender.FirstName + ' ' + sender.LastName,
      ToAddress = UserInfo.getUserEmail(),
      MessageDate = received
    );
  }

  /**
   * One client with a decision-maker and an open deal in Proposal closing in 20 days.
   * @return The deal
   */
  public static Opportunity createDealWithDecisionMaker() {
    Account client = newAccount(ACCOUNT);
    insert client;
    Contact decisionMaker = newContact(client.Id, 'Ana Lopes', 'Email');
    insert decisionMaker;
    Opportunity deal = newOpportunity(
      client.Id,
      DEAL,
      LOBA_AC_Config.STAGE_PROPOSAL,
      18400,
      Date.today().addDays(20)
    );
    insert deal;
    insert fillRequired(
      new OpportunityContactRole(
        OpportunityId = deal.Id,
        ContactId = decisionMaker.Id,
        Role = LOBA_AC_Config.get(LOBA_AC_Config.DECISION_MAKER_ROLE),
        IsPrimary = true
      )
    );
    return deal;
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

  /** Whole words that say tax number in a field's API name or label (NIF__c, «N Contribuinte», VatNumber). */
  private static final String TAX_WORDS = '.* (nif|nipc|vat|tin|tax|contribuinte|fiscal) .*';
  /** What a required field gets when its type alone decides. */
  private static final Map<Schema.DisplayType, Object> FIXED = new Map<Schema.DisplayType, Object>{
    Schema.DisplayType.PHONE => '+351210000000',
    Schema.DisplayType.URL => 'https://exemplo.invalid',
    Schema.DisplayType.DATE => Date.today(),
    Schema.DisplayType.DATETIME => Datetime.now(),
    Schema.DisplayType.TIME => Time.newInstance(9, 0, 0, 0),
    Schema.DisplayType.INTEGER => 1
  };
  private static Map<Schema.SObjectType, List<Schema.DescribeFieldResult>> required = new Map<Schema.SObjectType, List<Schema.DescribeFieldResult>>();
  private static Integer sequence = 0;

  /**
   * Fills what the org requires and the record doesn't carry yet: every createable field that can't be null and has
   * no default gets a plausible value of its type, read from the describe, so no client field is named here. A
   * required lookup can't be invented (the caller sets it) and a validation rule's own format isn't read.
   * @param record An unsaved record
   * @return The same record
   */
  public static SObject fillRequired(SObject record) {
    Schema.SObjectType objectType = record.getSObjectType();
    if (!required.containsKey(objectType)) {
      required.put(objectType, new List<Schema.DescribeFieldResult>());
      Schema.DescribeSObjectResult describe = objectType.getDescribe();
      for (Schema.SObjectField token : describe.fields.getMap().values()) {
        Schema.DescribeFieldResult field = token.getDescribe();
        Boolean optional = field.isNillable() || field.isDefaultedOnCreate();
        if (field.isCreateable() && !optional) {
          required.get(objectType).add(field);
        }
      }
    }
    for (Schema.DescribeFieldResult field : required.get(objectType)) {
      String name = field.getName();
      Object value = record.get(name) == null ? plausible(field) : null;
      if (value != null) {
        record.put(name, value);
      }
    }
    return record;
  }

  /** A value of the field's type (digits for a tax number); null for a type that can't be invented (a lookup). */
  private static Object plausible(Schema.DescribeFieldResult field) {
    Integer n = ++sequence;
    switch on field.getType() {
      when STRING, TEXTAREA, ENCRYPTEDSTRING, COMBOBOX {
        String text = isTaxNumber(field) ? taxNumber(n) : 'Teste ' + n;
        return text.right(field.getLength());
      }
      when EMAIL {
        return 'teste' + n + '@exemplo.invalid';
      }
      when PICKLIST, MULTIPICKLIST {
        for (Schema.PicklistEntry entry : field.getPicklistValues()) {
          if (entry.isActive()) {
            return entry.getValue();
          }
        }
        return null;
      }
      when DOUBLE, CURRENCY, PERCENT {
        Decimal one = field.getPrecision() > field.getScale() ? 1 : 0;
        Boolean wide = field.getScale() == 0 && field.getPrecision() >= 9;
        return wide && isTaxNumber(field) ? Decimal.valueOf(taxNumber(n)) : one;
      }
      when else {
        return FIXED.get(field.getType());
      }
    }
  }

  /** True for a tax-number field, by its words: camel case split, letters only, then TAX_WORDS. */
  private static Boolean isTaxNumber(Schema.DescribeFieldResult field) {
    String name = field.getName() + ' ' + field.getLabel();
    String words = name.replaceAll('([a-z])([A-Z])', '$1 $2')
      .replaceAll('([A-Z]+)([A-Z][a-z])', '$1 $2')
      .replaceAll('[^A-Za-z]+', ' ');
    return Pattern.matches(TAX_WORDS, ' ' + words.toLowerCase() + ' ');
  }

  /**
   * A made-up Portuguese tax number (NIF) that passes the check digit (mod 11), outside the ranges given to people:
   * from the top of the 99 range down, one for each n (n = 0 gives 999999990, the generic «consumidor final» number).
   */
  @TestVisible
  private static String taxNumber(Integer n) {
    String body = String.valueOf(99999999 - n);
    Integer sum = 0;
    for (Integer i = 0; i < 8; i++) {
      sum += Integer.valueOf(body.substring(i, i + 1)) * (9 - i);
    }
    Integer rest = Math.mod(sum, 11);
    return body + (rest < 2 ? 0 : 11 - rest);
  }

  /**
   * A user of a profile, with a permission set (inserted).
   * @param profileName Profile name
   * @param permissionSetName Permission set API name, or null
   * @return The user
   */
  public static User createUser(String profileName, String permissionSetName) {
    // Standard profile names come back in the running user's language (pt_PT «Utilizador padrão»).
    String uniqueKey = String.valueOf(Crypto.getRandomInteger()).remove('-');
    User newUser = new User(
      FirstName = 'Teste',
      LastName = 'LOBA ' + uniqueKey,
      Email = 'loba' + uniqueKey + '@example.com',
      Username = 'loba' + uniqueKey + '@exemplo.invalid',
      Alias = 'lb' + uniqueKey.left(6),
      TimeZoneSidKey = 'Europe/Lisbon',
      LocaleSidKey = 'pt_PT',
      EmailEncodingKey = 'UTF-8',
      LanguageLocaleKey = 'en_US',
      ProfileId = profileId(profileName)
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

  /** Profile names Salesforce shows for a standard profile in English, European and Brazilian Portuguese. */
  private static final Map<String, Set<String>> TRANSLATED = new Map<String, Set<String>>{
    'Standard User' => new Set<String>{
      'Standard User',
      'Utilizador padrão',
      'Usuário padrão'
    },
    'System Administrator' => new Set<String>{
      'System Administrator',
      'Administrador do sistema'
    }
  };

  /**
   * A profile's Id by its English name or its translation; for Standard User, any standard Salesforce profile without
   * admin permissions when no name matches.
   * @param profileName English profile name
   * @return The profile Id
   */
  public static Id profileId(String profileName) {
    Set<String> names = TRANSLATED.get(profileName) ??
      new Set<String>{ profileName };
    List<Profile> profiles = [
      SELECT Id
      FROM Profile
      WHERE Name IN :names
      LIMIT 1
    ];
    if (profiles.isEmpty() && profileName == 'Standard User') {
      profiles = [
        SELECT Id
        FROM Profile
        WHERE
          UserType = 'Standard'
          AND UserLicense.Name = 'Salesforce'
          AND PermissionsModifyAllData = FALSE
          AND PermissionsViewAllData = FALSE
          AND PermissionsCustomizeApplication = FALSE
        ORDER BY CreatedDate
        LIMIT 1
      ];
    }
    if (profiles.isEmpty()) {
      throw new IllegalArgumentException(
        'Perfil não encontrado: ' + profileName
      );
    }
    return profiles[0].Id;
  }
}
