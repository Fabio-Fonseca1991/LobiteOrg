/**
 * Tests for the field paths of a planner source against describe (LOBA_AC_PlanoCaminho and the path helpers of
 * LOBA_AC_FiltroPlano): the describe spelling, the two-hop limit, polymorphic relationships, the fields a filter cannot
 * use, the fields a rep cannot read, the link, account and coordinate paths. Standard objects and the package's own
 * fields only; run as a rep.
 */
@IsTest
private class LOBA_AC_PlanoCaminhoTest {
  @TestSetup
  static void setup() {
    LOBA_AC_PlanoTestApoio.criarRep();
  }

  private static LOBA_AC_PlanoCaminho.Resolvido path(
    String objeto,
    String caminho
  ) {
    return LOBA_AC_PlanoCaminho.resolver(
      LOBA_AC_PlanoCaminho.objeto(objeto),
      caminho
    );
  }

  private static void refused(String objeto, String caminho) {
    try {
      path(objeto, caminho);
      Assert.fail(caminho + ' should be refused on ' + objeto);
    } catch (LOBA_AC_PlanoCaminho.FonteException e) {
      Assert.isTrue(
        String.isNotBlank(e.getMessage()),
        'A reason is given for ' + caminho
      );
    }
  }

  @IsTest
  static void shouldUseTheDescribeSpelling_WhateverTheCaseOfTheRow() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Assert.areEqual(
        'Account.Name',
        path('Opportunity', 'account.name').soql,
        'Relationship and field'
      );
      Assert.areEqual(
        'Account.Name',
        path('opportunity', ' ACCOUNT.NAME ').soql
      );
      Assert.areEqual('StageName', path('Opportunity', 'STAGENAME').soql);
      LOBA_AC_PlanoCaminho.Resolvido reference = path(
        'Opportunity',
        'accountid'
      );
      Assert.areEqual('AccountId', reference.soql, 'Reference field');
      Assert.areEqual('Account', reference.relacao, 'Its relationship');
      Assert.isTrue(
        reference.alvos.contains(Account.SObjectType),
        'Its target'
      );
    }
  }

  @IsTest
  static void shouldTypeFieldsFromDescribe() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Assert.areEqual(
        LOBA_AC_PlanoCaminho.TipoCampo.TEXTO,
        path('Opportunity', 'Name').tipo
      );
      Assert.areEqual(
        LOBA_AC_PlanoCaminho.TipoCampo.LISTA,
        path('Opportunity', 'StageName').tipo
      );
      Assert.areEqual(
        LOBA_AC_PlanoCaminho.TipoCampo.BOOLEANO,
        path('Opportunity', 'IsClosed').tipo
      );
      Assert.areEqual(
        LOBA_AC_PlanoCaminho.TipoCampo.NUMERO,
        path('Opportunity', 'Amount').tipo
      );
      Assert.areEqual(
        LOBA_AC_PlanoCaminho.TipoCampo.DATA,
        path('Opportunity', 'CloseDate').tipo
      );
      Assert.areEqual(
        LOBA_AC_PlanoCaminho.TipoCampo.DATAHORA,
        path('Opportunity', 'CreatedDate').tipo
      );
      Assert.areEqual(
        LOBA_AC_PlanoCaminho.TipoCampo.REFERENCIA,
        path('Opportunity', 'OwnerId').tipo
      );
      LOBA_AC_PlanoCaminho.Resolvido idField = path('Opportunity', 'Id');
      Assert.areEqual(LOBA_AC_PlanoCaminho.TipoCampo.REFERENCIA, idField.tipo);
      Assert.isTrue(
        idField.alvos.contains(Opportunity.SObjectType),
        'An Id field points to its own object'
      );
      LOBA_AC_PlanoCaminho.Resolvido stage = path('Opportunity', 'StageName');
      Assert.isTrue(stage.ativos.containsKey('prospecting'), 'Active values');
      Assert.areEqual(
        'Prospecting',
        stage.ativos.get('prospecting'),
        'By API value'
      );
      Assert.isTrue(stage.etiquetas.containsKey('Prospecting'), 'Labels');
    }
  }

  @IsTest
  static void shouldAllowTwoHops_AndRefuseThree() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Assert.areEqual(
        'Account.Parent.Name',
        path('Opportunity', 'account.parent.name').soql,
        'Two hops, describe spelling'
      );
      Assert.areEqual(
        'Account.Owner.Name',
        path('Opportunity', 'Account.Owner.Name').soql,
        'Two hops ending in a polymorphic Name'
      );
      refused('Opportunity', 'Account.Parent.Parent.Name');
      refused('Opportunity', 'Account.Parent.Parent.Parent.Name');
      try {
        path('Opportunity', 'Account.Parent.Parent.Name');
      } catch (LOBA_AC_PlanoCaminho.FonteException e) {
        Assert.isTrue(
          e.getMessage().contains('Account.Parent.Parent.Name'),
          'The reason names the path: ' + e.getMessage()
        );
      }
    }
  }

  @IsTest
  static void shouldOnlyEndInName_WhenARelationshipPointsToSeveralObjects() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      LOBA_AC_PlanoCaminho.Resolvido what = path('Event', 'what.name');
      Assert.areEqual('What.Name', what.soql, 'What');
      Assert.isTrue(what.polimorfico, 'Marked polymorphic');
      Assert.isTrue(what.filtravel, 'Its name can be filtered');
      Assert.areEqual('Who.Name', path('Event', 'WHO.NAME').soql, 'Who');
      Assert.areEqual('What.Name', path('Task', 'What.Name').soql, 'Task');
      LOBA_AC_PlanoCaminho.Resolvido owner = path('Opportunity', 'owner.name');
      Assert.areEqual('Owner.Name', owner.soql, 'Owner');
      Assert.isTrue(owner.polimorfico, 'Owner is treated as polymorphic');
      refused('Event', 'What.Type');
      refused('Event', 'What.Id');
      refused('Event', 'What.Owner.Name');
      refused('Event', 'What.Account.Name');
      refused('Event', 'What.Name.Foo');
      refused('Opportunity', 'Owner.Email');
      refused('Opportunity', 'Owner.Profile.Name');
    }
  }

  @IsTest
  static void shouldRefuseUnknownAndMalformedPaths() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      refused('Opportunity', 'Campo_Que_Nao_Existe__c');
      refused('Opportunity', 'Relacao_Que_Nao_Existe__r.Name');
      refused('Opportunity', 'Account.Campo_Que_Nao_Existe__c');
      refused('Opportunity', '');
      refused('Opportunity', null);
      refused('Opportunity', '1Name');
      refused('Opportunity', 'Name.');
      refused('Opportunity', '.Name');
      refused('Opportunity', 'Account..Name');
      refused('Opportunity', 'Name FROM Opportunity');
      refused('Opportunity', 'Name, Id');
      refused('Opportunity', 'Account.Name FROM Account WHERE Id != null --');
      refused('Opportunity', 'Name\' OR Id != null');
    }
  }

  @IsTest
  static void shouldRecognisePathsByShapeOnly() {
    Assert.isTrue(LOBA_AC_PlanoCaminho.isPath('Name'));
    Assert.isTrue(LOBA_AC_PlanoCaminho.isPath(' Account.Parent.Name '));
    Assert.isTrue(LOBA_AC_PlanoCaminho.isPath('Foo__r.Bar__c'));
    Assert.isFalse(LOBA_AC_PlanoCaminho.isPath(null));
    Assert.isFalse(LOBA_AC_PlanoCaminho.isPath(''));
    Assert.isFalse(LOBA_AC_PlanoCaminho.isPath('   '));
    Assert.isFalse(LOBA_AC_PlanoCaminho.isPath('a b'));
    Assert.isFalse(LOBA_AC_PlanoCaminho.isPath('a.'));
    Assert.isFalse(LOBA_AC_PlanoCaminho.isPath('a,b'));
    Assert.isFalse(LOBA_AC_PlanoCaminho.isPath('a--b'));
  }

  @IsTest
  static void shouldMarkFieldsAFilterCannotUse_AsNotFilterable() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Assert.isFalse(
        path('Opportunity', 'Description').filtravel,
        'A long text cannot be filtered'
      );
      Assert.areEqual(
        LOBA_AC_PlanoCaminho.TipoCampo.OUTRO,
        path('Account', 'BillingAddress').tipo,
        'An address is not a type the grammar knows'
      );
      Assert.isFalse(path('Account', 'BillingAddress').filtravel, 'Address');
      Assert.isTrue(path('Opportunity', 'Name').filtravel, 'A name can');
    }
  }

  @IsTest
  static void shouldRefuseWhatTheRepCannotRead() {
    // Who reads a package field depends on how its package came: a source deploy or the package's own build gives it
    // to no profile (the refusals below are proven there), an install for all users to every profile (there the path
    // is the user's to read). Event.LOBA_Resultado__c is this package's own, so its own build proves the refusal; the
    // base's field is installed for all users in that build, so its refusal is proven where the base is not.
    User rep = LOBA_AC_PlanoTestApoio.rep();
    User blind = LOBA_AC_TestData.createUser('Standard User', null);
    Boolean readsOwnField = LOBA_AC_TestPerfis.profileReads(
      blind.ProfileId,
      'Event.LOBA_Resultado__c'
    );
    Boolean readsBaseField = LOBA_AC_TestPerfis.profileReads(
      blind.ProfileId,
      'Contact.LOBA_Canal_Preferido__c'
    );
    System.runAs(rep) {
      Assert.isTrue(
        path('Event', 'LOBA_Resultado__c').filtravel,
        'The rep with the permission set reads the package field'
      );
      Assert.isTrue(
        path('Contact', 'LOBA_Canal_Preferido__c').filtravel,
        'And the base\'s field'
      );
    }
    System.runAs(blind) {
      if (readsOwnField) {
        Assert.isTrue(
          path('Event', 'LOBA_Resultado__c').filtravel,
          'His profile reads it here'
        );
      } else {
        refused('Event', 'LOBA_Resultado__c');
      }
      if (readsBaseField) {
        Assert.isTrue(
          path('Contact', 'LOBA_Canal_Preferido__c').filtravel,
          'His profile reads it here'
        );
      } else {
        refused('Contact', 'LOBA_Canal_Preferido__c');
      }
      // Contacts is a child list, not a lookup: refused whoever reads the field.
      refused('Opportunity', 'Account.Contacts.LOBA_Canal_Preferido__c');
      Assert.areEqual('Name', path('Contact', 'Name').soql, 'The rest is fine');
    }
  }

  @IsTest
  static void shouldRefuseAnObjectThatDoesNotExist_AndNameIt() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      for (
        String name : new List<String>{
          'Objeto_Que_Nao_Existe__c',
          'Opportunity WHERE Id != null',
          '',
          '  '
        }
      ) {
        try {
          LOBA_AC_PlanoCaminho.objeto(name);
          Assert.fail('Should be refused: ' + name);
        } catch (LOBA_AC_PlanoCaminho.FonteException e) {
          Assert.isTrue(e.getMessage().contains(name.trim()), e.getMessage());
        }
      }
      try {
        LOBA_AC_PlanoCaminho.objeto(null);
        Assert.fail('A null object should be refused');
      } catch (LOBA_AC_PlanoCaminho.FonteException e) {
        Assert.isNotNull(e.getMessage(), 'Refused');
      }
      Assert.areEqual(
        'Opportunity',
        LOBA_AC_PlanoCaminho.objeto(' opportunity ').getName(),
        'Any case, trimmed'
      );
      Assert.areEqual(
        'Opportunity',
        LOBA_AC_PlanoCaminho.objeto('OPPORTUNITY').getName(),
        'A second read'
      );
    }
  }

  @IsTest
  static void shouldFindTheLinkOfARow() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      List<LOBA_AC_PlanoCaminho.Ligacao> own = LOBA_AC_PlanoCaminho.ligacoes(
        LOBA_AC_PlanoCaminho.objeto('Opportunity'),
        null
      );
      Assert.areEqual(1, own.size(), 'The record itself');
      Assert.areEqual('Id', own[0].idCaminho);
      Assert.areEqual('Name', own[0].nomeCaminho);

      List<LOBA_AC_PlanoCaminho.Ligacao> activity = LOBA_AC_PlanoCaminho.ligacoes(
        LOBA_AC_PlanoCaminho.objeto('Event'),
        ''
      );
      Assert.areEqual(
        2,
        activity.size(),
        'An event links to its WhatId and WhoId'
      );
      Assert.areEqual('WhatId', activity[0].idCaminho);
      Assert.areEqual('What.Name', activity[0].nomeCaminho);
      Assert.areEqual('WhoId', activity[1].idCaminho);
      Assert.areEqual('Who.Name', activity[1].nomeCaminho);

      for (
        String text : new List<String>{
          'AccountId',
          'Account',
          'accountid',
          'ACCOUNT'
        }
      ) {
        List<LOBA_AC_PlanoCaminho.Ligacao> byField = LOBA_AC_PlanoCaminho.ligacoes(
          LOBA_AC_PlanoCaminho.objeto('Opportunity'),
          text
        );
        Assert.areEqual(1, byField.size(), text);
        Assert.areEqual('AccountId', byField[0].idCaminho, text);
        Assert.areEqual('Account.Name', byField[0].nomeCaminho, text);
      }
      List<LOBA_AC_PlanoCaminho.Ligacao> quote = LOBA_AC_PlanoCaminho.ligacoes(
        LOBA_AC_PlanoCaminho.objeto('Quote'),
        'OpportunityId'
      );
      Assert.areEqual('OpportunityId', quote[0].idCaminho);
      Assert.areEqual('Opportunity.Name', quote[0].nomeCaminho);
      List<LOBA_AC_PlanoCaminho.Ligacao> deep = LOBA_AC_PlanoCaminho.ligacoes(
        LOBA_AC_PlanoCaminho.objeto('Opportunity'),
        'Account.Parent'
      );
      Assert.areEqual(
        'Account.ParentId',
        deep[0].idCaminho,
        'A relation two hops away'
      );
      Assert.areEqual('Account.Parent.Name', deep[0].nomeCaminho);
    }
  }

  @IsTest
  static void shouldRefuseALinkThatIsNotAReference() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      for (
        String text : new List<String>{
          'Name',
          'Campo_Que_Nao_Existe__c',
          'Relacao_Que_Nao_Existe__r',
          'Account.Name',
          'Id\' OR Id != null'
        }
      ) {
        try {
          LOBA_AC_PlanoCaminho.ligacoes(
            LOBA_AC_PlanoCaminho.objeto('Opportunity'),
            text
          );
          Assert.fail('Should be refused: ' + text);
        } catch (LOBA_AC_PlanoCaminho.FonteException e) {
          Assert.isTrue(e.getMessage().contains(text), e.getMessage());
        }
      }
      Assert.isNull(
        LOBA_AC_PlanoCaminho.ligacoes(
            LOBA_AC_PlanoCaminho.objeto('Case'),
            ''
          )[0]
          .nomeCaminho,
        'An object with no Name has no name path'
      );
    }
  }

  @IsTest
  static void shouldFindTheAccountPaths() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Assert.areEqual(
        new List<String>{ 'Id', 'Name' },
        LOBA_AC_PlanoCaminho.contaCaminhos(
          LOBA_AC_PlanoCaminho.objeto('Account')
        )
      );
      for (
        String name : new List<String>{
          'Opportunity',
          'Contact',
          'Task',
          'Event',
          'Quote',
          'Contract'
        }
      ) {
        Assert.areEqual(
          new List<String>{ 'AccountId', 'Account.Name' },
          LOBA_AC_PlanoCaminho.contaCaminhos(LOBA_AC_PlanoCaminho.objeto(name)),
          name
        );
      }
      Assert.isTrue(
        LOBA_AC_PlanoCaminho.contaCaminhos(LOBA_AC_PlanoCaminho.objeto('Lead'))
          .isEmpty(),
        'A Lead has no account'
      );
    }
  }

  @IsTest
  static void shouldRefuseALinkAnActivityCannotHold() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      for (
        String text : new List<String>{ 'OwnerId', 'Pricebook2Id', 'Owner' }
      ) {
        try {
          LOBA_AC_PlanoCaminho.ligacoes(
            LOBA_AC_PlanoCaminho.objeto('Opportunity'),
            text
          );
          Assert.fail('Should be refused: ' + text);
        } catch (LOBA_AC_PlanoCaminho.FonteException e) {
          Assert.isTrue(e.getMessage().contains(text), e.getMessage());
        }
      }
    }
    // As an administrator, who can read these objects: the rep could not, which is another refusal.
    for (String name : new List<String>{ 'Group', 'ContentVersion' }) {
      try {
        LOBA_AC_PlanoCaminho.ligacoes(LOBA_AC_PlanoCaminho.objeto(name), '');
        Assert.fail('The record itself cannot be linked: ' + name);
      } catch (LOBA_AC_PlanoCaminho.FonteException e) {
        Assert.isTrue(e.getMessage().contains(name), e.getMessage());
      }
    }
  }

  @IsTest
  static void shouldFindTheCoordinatePaths() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Assert.areEqual(
        new List<String>{ 'BillingLatitude', 'BillingLongitude' },
        LOBA_AC_FiltroPlano.caminhosGeo('Account'),
        'Account'
      );
      Assert.areEqual(
        new List<String>{ 'Latitude', 'Longitude' },
        LOBA_AC_FiltroPlano.caminhosGeo('Lead'),
        'Lead'
      );
      for (
        String name : new List<String>{
          'Opportunity',
          'Contact',
          'Task',
          'Event'
        }
      ) {
        Assert.areEqual(
          new List<String>{
            'Account.BillingLatitude',
            'Account.BillingLongitude'
          },
          LOBA_AC_FiltroPlano.caminhosGeo(name),
          name
        );
      }
      Assert.isTrue(
        LOBA_AC_FiltroPlano.caminhosGeo('Campaign').isEmpty(),
        'None'
      );
      Assert.isTrue(LOBA_AC_FiltroPlano.caminhosGeo('Nao_Existe__c').isEmpty());
      Assert.isTrue(LOBA_AC_FiltroPlano.caminhosGeo(null).isEmpty());
    }
  }

  @IsTest
  static void shouldFindThePathOfTheLinkedRecordsName() {
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Assert.areEqual(
        'Name',
        LOBA_AC_FiltroPlano.caminhoNome('Opportunity', null)
      );
      Assert.areEqual(
        'Account.Name',
        LOBA_AC_FiltroPlano.caminhoNome('Opportunity', 'AccountId')
      );
      Assert.areEqual(
        'Opportunity.Name',
        LOBA_AC_FiltroPlano.caminhoNome('Quote', 'OpportunityId')
      );
      Assert.areEqual(
        'What.Name',
        LOBA_AC_FiltroPlano.caminhoNome('Event', '')
      );
      Assert.isNull(LOBA_AC_FiltroPlano.caminhoNome('Case', ''), 'No name');
      Assert.isNull(
        LOBA_AC_FiltroPlano.caminhoNome(
          'Opportunity',
          'Campo_Que_Nao_Existe__c'
        )
      );
      Assert.isNull(LOBA_AC_FiltroPlano.caminhoNome('Nao_Existe__c', ''));
    }
  }
}
