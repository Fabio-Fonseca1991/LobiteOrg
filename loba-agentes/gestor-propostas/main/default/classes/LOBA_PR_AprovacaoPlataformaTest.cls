/**
 * Tests for the approval seam: the double replaces every call, and the real calls answer as the platform does in an org
 * that has no approval process (no process applies, a work item that does not exist, nothing pending), without throwing.
 */
@IsTest
private class LOBA_PR_AprovacaoPlataformaTest {
  private static Quote proposal() {
    Opportunity deal = LOBA_PR_TestData.createDeal(
      LOBA_PR_TestData.createAccount('Cliente Teste').Id,
      'Frota Teste'
    );
    return LOBA_PR_TestData.createQuote(deal.Id, 'Proposta Teste');
  }

  @IsTest
  static void shouldUseTheDouble_WhenOneIsInstalled() {
    Quote target = proposal();
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    LOBA_PR_AprovacaoPlataforma.Item waiting = LOBA_PR_AprovacaoDuplo.item(
      target.Id,
      'Ana Gestora',
      true,
      'Eu',
      'Passo'
    );
    platform.itens.add(waiting);

    LOBA_PR_AprovacaoPlataforma.Resultado sent = LOBA_PR_AprovacaoPlataforma.submeter(
      target.Id,
      'nota',
      null
    );
    Assert.isTrue(sent.sucesso);
    Assert.areEqual(1, platform.envios);
    // After a success the double shows what the test said is pending next (nothing).
    Assert.isTrue(
      LOBA_PR_AprovacaoPlataforma.itensDe(new Set<Id>{ target.Id }).isEmpty()
    );

    platform.itens.add(waiting);
    LOBA_PR_AprovacaoPlataforma.Resultado acted = LOBA_PR_AprovacaoPlataforma.agir(
      waiting.id,
      LOBA_PR_AprovacaoPlataforma.APROVAR,
      'ok'
    );
    Assert.isTrue(acted.sucesso);
    Assert.areEqual(1, platform.acoes);
    Assert.areEqual(LOBA_PR_AprovacaoPlataforma.APROVAR, platform.acaoPedida);
  }

  @IsTest
  static void shouldListOnlyWhatWaitsForTheUser_WhenTheDoubleIsInstalled() {
    Quote target = proposal();
    LOBA_PR_AprovacaoDuplo platform = new LOBA_PR_AprovacaoDuplo().install();
    platform.itens.add(
      LOBA_PR_AprovacaoDuplo.item(target.Id, 'Eu', true, 'X', null)
    );
    platform.itens.add(
      LOBA_PR_AprovacaoDuplo.item(target.Id, 'Outra', false, 'X', null)
    );

    Assert.areEqual(1, LOBA_PR_AprovacaoPlataforma.itensDoUtilizador().size());
    Assert.areEqual(
      2,
      LOBA_PR_AprovacaoPlataforma.itensDe(new Set<Id>{ target.Id }).size()
    );
  }

  @IsTest
  static void shouldAnswerNoApplicableProcess_WhenTheOrgHasNoProcessForTheRecord() {
    Quote target = proposal();

    LOBA_PR_AprovacaoPlataforma.Resultado result = LOBA_PR_AprovacaoPlataforma.submeter(
      target.Id,
      'nota',
      null
    );

    Assert.isFalse(result.sucesso);
    Assert.areEqual('NO_APPLICABLE_PROCESS', result.codigo);
    Assert.isFalse(String.isBlank(result.mensagem));
    Assert.isNull(result.estado);
    Assert.isTrue(result.novosItens.isEmpty());
  }

  @IsTest
  static void shouldNotThrow_WhenTheRecordCannotBeSubmittedAtAll() {
    // An Id that is not a record of this org: the platform answers with an error, the seam with a result.
    LOBA_PR_AprovacaoPlataforma.Resultado result = LOBA_PR_AprovacaoPlataforma.submeter(
      '0Q0000000000001AAA',
      null,
      new List<Id>{ UserInfo.getUserId() }
    );

    Assert.isFalse(result.sucesso);
    Assert.isFalse(String.isBlank(result.codigo));
  }

  @IsTest
  static void shouldNotThrow_WhenTheWorkItemDoesNotExist() {
    LOBA_PR_AprovacaoPlataforma.Resultado result = LOBA_PR_AprovacaoPlataforma.agir(
      '04i000000000001AAA',
      LOBA_PR_AprovacaoPlataforma.RETIRAR,
      'nota'
    );

    Assert.isFalse(result.sucesso);
    Assert.isFalse(String.isBlank(result.codigo));
  }

  @IsTest
  static void shouldNotThrow_WhenNoRecordAndNoWorkItemAreGiven() {
    LOBA_PR_AprovacaoPlataforma.Resultado submitted = LOBA_PR_AprovacaoPlataforma.submeter(
      null,
      null,
      null
    );
    LOBA_PR_AprovacaoPlataforma.Resultado acted = LOBA_PR_AprovacaoPlataforma.agir(
      null,
      LOBA_PR_AprovacaoPlataforma.APROVAR,
      null
    );

    Assert.isFalse(submitted.sucesso);
    Assert.isFalse(String.isBlank(submitted.codigo));
    Assert.isFalse(acted.sucesso);
    Assert.isFalse(String.isBlank(acted.codigo));
  }

  @IsTest
  static void shouldReadNothing_WhenNothingIsPending() {
    Quote target = proposal();

    Assert.isTrue(
      LOBA_PR_AprovacaoPlataforma.itensDe(new Set<Id>{ target.Id }).isEmpty()
    );
    Assert.isTrue(LOBA_PR_AprovacaoPlataforma.itensDe(null).isEmpty());
    Assert.isTrue(LOBA_PR_AprovacaoPlataforma.itensDe(new Set<Id>()).isEmpty());
    Assert.isTrue(LOBA_PR_AprovacaoPlataforma.itensDoUtilizador().isEmpty());
  }

  @IsTest
  static void shouldReadNothing_WhenTheUserBelongsToAGroupAndNothingWaits() {
    Group mine = new Group(Name = 'Gestores LOBA teste', Type = 'Regular');
    System.runAs(new User(Id = UserInfo.getUserId())) {
      insert mine;
      insert new GroupMember(
        GroupId = mine.Id,
        UserOrGroupId = UserInfo.getUserId()
      );
    }

    Assert.isTrue(LOBA_PR_AprovacaoPlataforma.itensDoUtilizador().isEmpty());
  }

  @IsTest
  static void shouldReadNothing_WhenTheUserCannotReadApprovals() {
    Quote target = proposal();
    User rep = LOBA_PR_TestData.createRep();

    System.runAs(rep) {
      Assert.isTrue(
        LOBA_PR_AprovacaoPlataforma.itensDe(new Set<Id>{ target.Id }).isEmpty()
      );
      Assert.isTrue(LOBA_PR_AprovacaoPlataforma.itensDoUtilizador().isEmpty());
    }
  }

  // ─── Reading what the platform returns, from records built in memory ─

  private static Map<String, Object> record(
    String type,
    Map<String, Object> fields
  ) {
    fields.put('attributes', new Map<String, Object>{ 'type' => type });
    return fields;
  }

  private static Map<String, Object> named(String type, String name) {
    return record(type, new Map<String, Object>{ 'Name' => name });
  }

  private static Map<String, Object> children(List<Map<String, Object>> rows) {
    return new Map<String, Object>{
      'totalSize' => rows.size(),
      'done' => true,
      'records' => rows
    };
  }

  /** A process as a query returns it: one pending work item and its history row. */
  private static ProcessInstance process(
    Id quoteId,
    Id actorId,
    String actorType,
    String stepName,
    Id historyId
  ) {
    Id itemId = '04i000000000001AAA';
    Map<String, Object> built = record(
      'ProcessInstance',
      new Map<String, Object>{
        'Id' => '04g000000000001AAA',
        'TargetObjectId' => quoteId,
        'SubmittedById' => UserInfo.getUserId(),
        'SubmittedBy' => named('User', 'Rita Comercial'),
        'Workitems' => children(
          new List<Map<String, Object>>{
            record(
              'ProcessInstanceWorkitem',
              new Map<String, Object>{
                'Id' => itemId,
                'ActorId' => actorId,
                'Actor' => named(actorType, 'Quem decide'),
                'CreatedDate' => Datetime.now()
              }
            )
          }
        ),
        'StepsAndWorkitems' => children(
          new List<Map<String, Object>>{
            record(
              'ProcessInstanceHistory',
              new Map<String, Object>{
                'Id' => '04h000000000001AAA',
                'ActorId' => UserInfo.getUserId(),
                'ProcessNode' => named('ProcessNode', 'Passo já decidido'),
                'IsPending' => false
              }
            ),
            record(
              'ProcessInstanceHistory',
              new Map<String, Object>{
                'Id' => historyId ?? itemId,
                'ActorId' => actorId,
                'ProcessNode' => named('ProcessNode', stepName),
                'IsPending' => true
              }
            )
          }
        )
      }
    );
    return (ProcessInstance) JSON.deserialize(
      JSON.serialize(built),
      ProcessInstance.class
    );
  }

  @IsTest
  static void shouldReadTheItemWithItsStepAndSender_WhenTheActorIsTheUser() {
    Quote target = proposal();

    List<LOBA_PR_AprovacaoPlataforma.Item> items = LOBA_PR_AprovacaoPlataforma.toItems(
      new List<ProcessInstance>{
        process(
          target.Id,
          UserInfo.getUserId(),
          'User',
          'Direção Comercial',
          null
        )
      },
      null
    );

    Assert.areEqual(1, items.size());
    Assert.areEqual(target.Id, items[0].alvoId);
    Assert.areEqual('Quem decide', items[0].atorNome);
    Assert.areEqual('Rita Comercial', items[0].enviadoPorNome);
    Assert.areEqual(UserInfo.getUserId(), items[0].enviadoPorId);
    Assert.areEqual('Direção Comercial', items[0].passo);
    Assert.isTrue(items[0].paraMim);
  }

  @IsTest
  static void shouldTakeTheStepOfTheSameActor_WhenTheHistoryRowHasAnotherId() {
    Quote target = proposal();

    List<LOBA_PR_AprovacaoPlataforma.Item> items = LOBA_PR_AprovacaoPlataforma.toItems(
      new List<ProcessInstance>{
        process(
          target.Id,
          UserInfo.getUserId(),
          'User',
          'Direção Comercial',
          '04i000000000009AAA'
        )
      },
      null
    );

    Assert.areEqual('Direção Comercial', items[0].passo);
  }

  @IsTest
  static void shouldNotSayItIsMine_WhenTheActorIsSomeoneElse() {
    Quote target = proposal();
    User rep = LOBA_PR_TestData.createRep();

    List<LOBA_PR_AprovacaoPlataforma.Item> items = LOBA_PR_AprovacaoPlataforma.toItems(
      new List<ProcessInstance>{
        process(target.Id, rep.Id, 'User', 'Passo', null)
      },
      null
    );

    Assert.isFalse(items[0].paraMim);
  }

  @IsTest
  static void shouldSayItIsMine_WhenTheActorIsAGroupTheUserBelongsTo() {
    Quote target = proposal();
    Group mine = new Group(Name = 'Gestores LOBA teste', Type = 'Regular');
    Group other = new Group(Name = 'Outros LOBA teste', Type = 'Regular');
    // Setup objects after ordinary records in one transaction: a separate context for the groups.
    System.runAs(new User(Id = UserInfo.getUserId())) {
      insert new List<Group>{ mine, other };
      insert new GroupMember(
        GroupId = mine.Id,
        UserOrGroupId = UserInfo.getUserId()
      );
    }

    List<LOBA_PR_AprovacaoPlataforma.Item> ofMine = LOBA_PR_AprovacaoPlataforma.toItems(
      new List<ProcessInstance>{
        process(target.Id, mine.Id, 'Group', 'Passo', null)
      },
      null
    );
    List<LOBA_PR_AprovacaoPlataforma.Item> ofOther = LOBA_PR_AprovacaoPlataforma.toItems(
      new List<ProcessInstance>{
        process(target.Id, other.Id, 'Group', 'Passo', null)
      },
      null
    );

    Assert.isTrue(ofMine[0].paraMim);
    Assert.isFalse(ofOther[0].paraMim);
  }

  @IsTest
  static void shouldKeepOnlyWhatWaitsForTheUserAndIsAProposal() {
    Quote target = proposal();
    LOBA_PR_AprovacaoPlataforma.Item mine = LOBA_PR_AprovacaoDuplo.item(
      target.Id,
      'Eu',
      true,
      'X',
      null
    );
    LOBA_PR_AprovacaoPlataforma.Item notMine = LOBA_PR_AprovacaoDuplo.item(
      target.Id,
      'Outra',
      false,
      'X',
      null
    );
    LOBA_PR_AprovacaoPlataforma.Item aDeal = LOBA_PR_AprovacaoDuplo.item(
      target.OpportunityId,
      'Eu',
      true,
      'X',
      null
    );

    List<LOBA_PR_AprovacaoPlataforma.Item> kept = LOBA_PR_AprovacaoPlataforma.mineOfQuotes(
      new List<LOBA_PR_AprovacaoPlataforma.Item>{ mine, notMine, aDeal }
    );

    Assert.areEqual(1, kept.size());
    Assert.areEqual(mine.id, kept[0].id);
  }

  @IsTest
  static void shouldSortTheItemsOldestFirst() {
    Quote target = proposal();
    ProcessInstance first = process(
      target.Id,
      UserInfo.getUserId(),
      'User',
      'A',
      null
    );

    List<LOBA_PR_AprovacaoPlataforma.Item> items = LOBA_PR_AprovacaoPlataforma.toItems(
      new List<ProcessInstance>{ first, first },
      null
    );

    Assert.areEqual(2, items.size());
    Assert.isTrue(items[0].criado <= items[1].criado);
  }

  @IsTest
  static void shouldPutTheOldestItemFirst_WhenTheyWereCreatedAtDifferentTimes() {
    Quote target = proposal();
    LOBA_PR_AprovacaoPlataforma.Item newer = LOBA_PR_AprovacaoDuplo.item(
      target.Id,
      'Nova',
      true,
      'X',
      null
    );
    LOBA_PR_AprovacaoPlataforma.Item older = LOBA_PR_AprovacaoDuplo.item(
      target.Id,
      'Antiga',
      true,
      'X',
      null
    );
    LOBA_PR_AprovacaoPlataforma.Item undated = LOBA_PR_AprovacaoDuplo.item(
      target.Id,
      'Sem data',
      true,
      'X',
      null
    );
    newer.criado = Datetime.now();
    older.criado = Datetime.now().addDays(-2);
    undated.criado = null;
    List<LOBA_PR_AprovacaoPlataforma.Item> items = new List<LOBA_PR_AprovacaoPlataforma.Item>{
      newer,
      older,
      undated
    };

    LOBA_PR_AprovacaoPlataforma.sortOldestFirst(items);

    Assert.areEqual('Sem data', items[0].atorNome);
    Assert.areEqual('Antiga', items[1].atorNome);
    Assert.areEqual('Nova', items[2].atorNome);
  }

  // ─── The answers as results ─────────────────────────────────────────

  @IsTest
  static void shouldBuildTheResultOfASuccess_FromItsParts() {
    LOBA_PR_AprovacaoPlataforma.Resultado result = LOBA_PR_AprovacaoPlataforma.answered(
      true,
      'Pending',
      new List<Id>{ '04i000000000001AAA' },
      null,
      null
    );

    Assert.isTrue(result.sucesso);
    Assert.areEqual('Pending', result.estado);
    Assert.areEqual(1, result.novosItens.size());
    Assert.isNull(result.codigo);
  }

  @IsTest
  static void shouldBuildTheResultOfARefusal_WithoutNewItems() {
    LOBA_PR_AprovacaoPlataforma.Resultado result = LOBA_PR_AprovacaoPlataforma.answered(
      false,
      null,
      null,
      'ALREADY_IN_PROCESS',
      'texto'
    );

    Assert.isFalse(result.sucesso);
    Assert.isTrue(result.novosItens.isEmpty());
    Assert.areEqual('ALREADY_IN_PROCESS', result.codigo);
    Assert.areEqual('texto', result.mensagem);
  }

  @IsTest
  static void shouldTakeTheStatusCodeAndTextOfADmlException() {
    DmlException failure;
    try {
      insert new Account();
    } catch (DmlException e) {
      failure = e;
    }

    LOBA_PR_AprovacaoPlataforma.Resultado result = LOBA_PR_AprovacaoPlataforma.fromException(
      failure
    );

    Assert.isFalse(result.sucesso);
    Assert.areEqual('REQUIRED_FIELD_MISSING', result.codigo);
    Assert.isFalse(String.isBlank(result.mensagem));
  }

  @IsTest
  static void shouldTakeTheTypeAndMessageOfAnyOtherException() {
    LOBA_PR_AprovacaoPlataforma.Resultado result = LOBA_PR_AprovacaoPlataforma.fromException(
      new NullPointerException()
    );

    Assert.isFalse(result.sucesso);
    Assert.areEqual('System.NullPointerException', result.codigo);
  }
}
