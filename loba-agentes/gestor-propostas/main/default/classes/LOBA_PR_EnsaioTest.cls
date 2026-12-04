/**
 * Tests of LOBA_PR_Ensaio: the rehearsal shows what an update would produce, refuses with the org's own text and
 * never leaves anything behind.
 */
@IsTest
private class LOBA_PR_EnsaioTest {
  /** The refusal text of a result, or a placeholder when it was not refused (Assert needs a message). */
  private static String why(LOBA_PR_Ensaio.Resultado r) {
    return r.message == null ? 'sem recusa' : r.message;
  }

  /** A deal with a quote of 2 x 100 + 3 x 40 (320), made as an administrator. */
  private static Quote makeQuote() {
    Account client = LOBA_PR_TestData.createAccount('Cliente Ensaio');
    Opportunity deal = LOBA_PR_TestData.createDeal(client.Id, 'Negócio Ensaio');
    PricebookEntry a = LOBA_PR_TestData.createProduct('Produto A', 100);
    PricebookEntry b = LOBA_PR_TestData.createProduct('Produto B', 40);
    return LOBA_PR_TestData.createQuoteWithLines(
      deal.Id,
      'Proposta Ensaio',
      new List<PricebookEntry>{ a, b },
      new List<Decimal>{ 2, 3 }
    );
  }

  private static Quote stored(Id quoteId) {
    return [
      SELECT Id, Name, Description, ShippingHandling, TotalPrice
      FROM Quote
      WHERE Id = :quoteId
    ];
  }

  @IsTest
  static void shouldReturnValuesAndSaveNothing_WhenUpdateIsValid() {
    Quote q = makeQuote();
    Test.startTest();
    LOBA_PR_Ensaio.Resultado r = LOBA_PR_Ensaio.run(
      new List<SObject>{ new Quote(Id = q.Id, Description = 'Só a ensaiar') },
      new List<String>{ 'Description', 'Name' }
    );
    Test.stopTest();
    Assert.isFalse(r.refused, why(r));
    Assert.isNull(r.message);
    Assert.areEqual('Só a ensaiar', r.values.get(q.Id).get('Description'));
    Assert.areEqual('Proposta Ensaio', r.values.get(q.Id).get('Name'));
    Assert.isNull(stored(q.Id).Description, 'Nada ficou guardado.');
  }

  @IsTest
  static void shouldShowRecalculatedTotal_WhenShippingChanges() {
    Quote q = makeQuote();
    Decimal before = stored(q.Id).TotalPrice;
    Assert.areEqual(320, before);
    LOBA_PR_Ensaio.Resultado r = LOBA_PR_Ensaio.run(
      new List<SObject>{ new Quote(Id = q.Id, ShippingHandling = 10) },
      new List<String>{ 'ShippingHandling', 'GrandTotal' }
    );
    Assert.isFalse(r.refused, why(r));
    Assert.areEqual(10, (Decimal) r.values.get(q.Id).get('ShippingHandling'));
    Assert.areEqual(330, (Decimal) r.values.get(q.Id).get('GrandTotal'));
    Quote after = stored(q.Id);
    Assert.areEqual(320, after.TotalPrice);
    Assert.isNull(after.ShippingHandling, 'O guardado não mudou.');
  }

  @IsTest
  static void shouldHandleSeveralRecords_WhenTheyShareAnObject() {
    Quote q = makeQuote();
    Id dealId = [SELECT OpportunityId FROM Quote WHERE Id = :q.Id]
    .OpportunityId;
    Quote other = LOBA_PR_TestData.createQuote(dealId, 'Outra');
    LOBA_PR_Ensaio.Resultado r = LOBA_PR_Ensaio.run(
      new List<SObject>{
        new Quote(Id = q.Id, Description = 'Um'),
        new Quote(Id = other.Id, Description = 'Dois')
      },
      new List<String>{ 'Description' }
    );
    Assert.isFalse(r.refused, why(r));
    Assert.areEqual(2, r.values.size());
    Assert.areEqual('Um', r.values.get(q.Id).get('Description'));
    Assert.areEqual('Dois', r.values.get(other.Id).get('Description'));
    Assert.isNull(stored(q.Id).Description);
    Assert.isNull(stored(other.Id).Description);
  }

  @IsTest
  static void shouldReadRelatedField_WhenFieldIsDotted() {
    Quote q = makeQuote();
    LOBA_PR_Ensaio.Resultado r = LOBA_PR_Ensaio.run(
      new List<SObject>{ new Quote(Id = q.Id, Description = 'x') },
      new List<String>{ 'Opportunity.Name' }
    );
    Assert.isFalse(r.refused, why(r));
    Assert.areEqual(
      'Negócio Ensaio',
      r.values.get(q.Id).get('Opportunity.Name')
    );
  }

  @IsTest
  static void shouldRefuseWithOrgText_WhenUpdateFails() {
    Quote q = makeQuote();
    LOBA_PR_Ensaio.Resultado r = LOBA_PR_Ensaio.run(
      new List<SObject>{ new Quote(Id = q.Id, Name = '') },
      new List<String>{ 'Name' }
    );
    Assert.isTrue(r.refused);
    Assert.isTrue(String.isNotBlank(r.message));
    Assert.isTrue(r.values.isEmpty());
    Assert.areEqual('Proposta Ensaio', stored(q.Id).Name);
  }

  @IsTest
  static void shouldRollBackEverything_WhenOneRecordOfTheListFails() {
    Quote q = makeQuote();
    Id dealId = [SELECT OpportunityId FROM Quote WHERE Id = :q.Id]
    .OpportunityId;
    Quote other = LOBA_PR_TestData.createQuote(dealId, 'Outra');
    LOBA_PR_Ensaio.Resultado r = LOBA_PR_Ensaio.run(
      new List<SObject>{
        new Quote(Id = q.Id, Description = 'Bom'),
        new Quote(Id = other.Id, Name = '')
      },
      new List<String>{ 'Description' }
    );
    Assert.isTrue(r.refused);
    Assert.isNull(stored(q.Id).Description, 'A parte boa também não ficou.');
    Assert.areEqual('Outra', stored(other.Id).Name);
  }

  @IsTest
  static void shouldRefuse_WhenRecordHasNoId() {
    Quote q = makeQuote();
    LOBA_PR_Ensaio.Resultado r = LOBA_PR_Ensaio.run(
      new List<SObject>{
        new Quote(Id = q.Id, Description = 'a'),
        new Quote(Name = 'Nova')
      },
      new List<String>{ 'Name' }
    );
    Assert.isTrue(r.refused);
    Assert.areEqual(LOBA_PR_Ensaio.ERROR_NO_ID, r.message);
    Assert.areEqual(1, [SELECT COUNT() FROM Quote], 'Nada foi criado.');
    Assert.isNull(stored(q.Id).Description);
  }

  @IsTest
  static void shouldRefuse_WhenNothingToRehearse() {
    Assert.isTrue(LOBA_PR_Ensaio.run(null, new List<String>{ 'Name' }).refused);
    Assert.isTrue(
      LOBA_PR_Ensaio.run(new List<SObject>(), new List<String>{ 'Name' })
        .refused
    );
  }

  @IsTest
  static void shouldRefuse_WhenObjectsAreMixed() {
    Quote q = makeQuote();
    Opportunity deal = [SELECT Id FROM Opportunity LIMIT 1];
    LOBA_PR_Ensaio.Resultado r = LOBA_PR_Ensaio.run(
      new List<SObject>{ new Quote(Id = q.Id), new Opportunity(Id = deal.Id) },
      new List<String>{ 'Name' }
    );
    Assert.isTrue(r.refused);
    Assert.areEqual(LOBA_PR_Ensaio.ERROR_MIXED, r.message);
  }

  @IsTest
  static void shouldRefuse_WhenFieldNameIsNotAFieldPath() {
    Quote q = makeQuote();
    LOBA_PR_Ensaio.Resultado r = LOBA_PR_Ensaio.run(
      new List<SObject>{ new Quote(Id = q.Id, Description = 'a') },
      new List<String>{ 'Name FROM Account' }
    );
    Assert.isTrue(r.refused);
    Assert.areEqual(LOBA_PR_Ensaio.ERROR_FIELD, r.message);
    Assert.isNull(stored(q.Id).Description);
  }

  @IsTest
  static void shouldRefuse_WhenFieldToReadDoesNotExist() {
    Quote q = makeQuote();
    LOBA_PR_Ensaio.Resultado r = LOBA_PR_Ensaio.run(
      new List<SObject>{ new Quote(Id = q.Id, Description = 'a') },
      new List<String>{ 'Campo_Inexistente__c' }
    );
    Assert.isTrue(r.refused);
    Assert.isNull(stored(q.Id).Description, 'Também desfeito.');
  }

  @IsTest
  static void shouldRefuse_WhenUserCannotEditTheField() {
    Account client = LOBA_PR_TestData.createAccount('Cliente Rep');
    Contact person = (Contact) LOBA_AC_TestData.fillRequired(
      new Contact(AccountId = client.Id, LastName = 'Silva')
    );
    insert person;
    User rep = LOBA_PR_TestData.createRep();
    // The refusal needs a rep whose profile does not edit the base's field: so it is where the base was deployed from
    // source or installed for admins only. The build of this package installs the base for all users, which gives every
    // profile the field: there the rehearsal must go through.
    Boolean profileEdits = LOBA_AC_TestPerfis.profileEdits(
      rep.ProfileId,
      'Contact.LOBA_Canal_Preferido__c'
    );
    System.runAs(rep) {
      LOBA_PR_Ensaio.Resultado r = LOBA_PR_Ensaio.run(
        new List<SObject>{
          new Contact(Id = person.Id, LOBA_Canal_Preferido__c = 'Email')
        },
        new List<String>{ 'LOBA_Canal_Preferido__c' }
      );
      if (profileEdits) {
        Assert.isFalse(r.refused, 'His profile edits the field: ' + why(r));
      } else {
        Assert.isTrue(r.refused, 'O comercial não edita um campo sem acesso.');
        Assert.isTrue(String.isNotBlank(r.message));
      }
      LOBA_PR_Ensaio.Resultado ok = LOBA_PR_Ensaio.run(
        new List<SObject>{ new Contact(Id = person.Id, Title = 'Chefe') },
        new List<String>{ 'Title' }
      );
      Assert.isFalse(ok.refused, why(ok));
      Assert.areEqual('Chefe', ok.values.get(person.Id).get('Title'));
    }
    Assert.isNull([SELECT Title FROM Contact WHERE Id = :person.Id].Title);
  }

  @IsTest
  static void shouldRefuseWithoutThrowing_WhenAListEntryIsNull() {
    Quote q = makeQuote();
    LOBA_PR_Ensaio.Resultado r = LOBA_PR_Ensaio.run(
      new List<SObject>{ new Quote(Id = q.Id, Description = 'a'), null },
      new List<String>{ 'Name' }
    );
    Assert.isTrue(r.refused);
    Assert.areEqual(LOBA_PR_Ensaio.ERROR_NO_ID, r.message);
    Assert.isNull(stored(q.Id).Description);
  }

  @IsTest
  static void shouldRefuse_WhenNoFieldsAreAsked() {
    Quote q = makeQuote();
    List<SObject> changes = new List<SObject>{
      new Quote(Id = q.Id, Description = 'a')
    };
    Assert.areEqual(
      LOBA_PR_Ensaio.ERROR_FIELD,
      LOBA_PR_Ensaio.run(changes, null).message
    );
    Assert.areEqual(
      LOBA_PR_Ensaio.ERROR_FIELD,
      LOBA_PR_Ensaio.run(changes, new List<String>()).message
    );
    Assert.areEqual(
      LOBA_PR_Ensaio.ERROR_FIELD,
      LOBA_PR_Ensaio.run(changes, new List<String>{ null }).message
    );
    Assert.areEqual(
      LOBA_PR_Ensaio.ERROR_FIELD,
      LOBA_PR_Ensaio.run(changes, new List<String>{ 'Name, Id' }).message
    );
    Assert.areEqual(
      LOBA_PR_Ensaio.ERROR_FIELD,
      LOBA_PR_Ensaio.run(changes, new List<String>{ 'Name.' }).message
    );
    Assert.isNull(stored(q.Id).Description);
  }

  @IsTest
  static void shouldAnswer_WhenFieldsRepeatOrIncludeId() {
    Quote q = makeQuote();
    LOBA_PR_Ensaio.Resultado r = LOBA_PR_Ensaio.run(
      new List<SObject>{ new Quote(Id = q.Id, Description = 'x') },
      new List<String>{ 'Id', 'name', 'Name', 'Description' }
    );
    Assert.isFalse(r.refused, why(r));
    Assert.areEqual(q.Id, (Id) r.values.get(q.Id).get('Id'));
    Assert.areEqual('Proposta Ensaio', r.values.get(q.Id).get('name'));
    Assert.areEqual('Proposta Ensaio', r.values.get(q.Id).get('Name'));
    Assert.areEqual('x', r.values.get(q.Id).get('Description'));
  }

  @IsTest
  static void shouldRefuseAndRollBack_WhenSameIdIsListedTwice() {
    Quote q = makeQuote();
    LOBA_PR_Ensaio.Resultado r = LOBA_PR_Ensaio.run(
      new List<SObject>{
        new Quote(Id = q.Id, Description = 'a'),
        new Quote(Id = q.Id, Description = 'b')
      },
      new List<String>{ 'Description' }
    );
    Assert.isTrue(r.refused);
    Assert.isTrue(String.isNotBlank(r.message));
    Assert.isNull(stored(q.Id).Description);
  }

  @IsTest
  static void shouldSayWhichFieldIsMissing_WhenRequiredFieldIsEmpty() {
    Quote q = makeQuote();
    LOBA_PR_Ensaio.Resultado r = LOBA_PR_Ensaio.run(
      new List<SObject>{ new Quote(Id = q.Id, Name = '') },
      new List<String>{ 'Name' }
    );
    Assert.isTrue(r.refused);
    Assert.isFalse(
      r.message.contains('first error'),
      'Sem o texto técnico da plataforma: ' + r.message
    );
    Assert.isTrue(r.message.contains('Name'), r.message);
  }

  @IsTest
  static void shouldBeOnOnlyWhenSwitchSaysYes() {
    Assert.isFalse(LOBA_PR_Ensaio.isOn(), 'Desligado por omissão.');
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.REHEARSAL, 'Sim');
    Assert.isTrue(LOBA_PR_Ensaio.isOn());
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.REHEARSAL, 'não');
    Assert.isFalse(LOBA_PR_Ensaio.isOn());
  }
}
