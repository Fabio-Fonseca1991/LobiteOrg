/**
 * Tests for LOBA_AC_FontePlano: one source row from LOBA_Fonte_Plano__mdt, the test override, the order and the limit of
 * active rows. A test cannot create custom metadata, so rows are built in memory and dictated through recordsOverride.
 */
@IsTest
private class LOBA_AC_FontePlanoTest {
  private static LOBA_AC_FontePlano row(
    String id,
    Boolean active,
    Integer order
  ) {
    LOBA_AC_FontePlano source = new LOBA_AC_FontePlano();
    source.id = id;
    source.nome = id;
    source.ativa = active;
    source.ordem = order;
    return source;
  }

  private static List<String> ids(List<LOBA_AC_FontePlano> rows) {
    List<String> ids = new List<String>();
    for (LOBA_AC_FontePlano source : rows) {
      ids.add(source.id);
    }
    return ids;
  }

  @IsTest
  static void shouldCopyEveryField_FromAMetadataRecord() {
    LOBA_Fonte_Plano__mdt record = new LOBA_Fonte_Plano__mdt(
      DeveloperName = 'Fecho_Semana',
      MasterLabel = 'Fecho da semana',
      LOBA_Ativa__c = true,
      LOBA_Ordem__c = 20,
      LOBA_Objeto__c = 'Opportunity',
      LOBA_Filtro__c = 'IsClosed = false',
      LOBA_Campo_Data__c = 'CloseDate',
      LOBA_Desvio_Dias__c = -1,
      LOBA_Dia_Alvo__c = 2,
      LOBA_Acao__c = 'Visita',
      LOBA_Ligacao__c = 'Account',
      LOBA_Local__c = 'Account.BillingCity:5',
      LOBA_Assunto__c = 'Visita · {Account.Name}',
      LOBA_Motivo__c = 'Fecha a {CloseDate}',
      LOBA_Sem_Proximo_Passo__c = true,
      LOBA_Prioridade_Alta__c = true,
      LOBA_Classe__c = 'MinhaClasse'
    );

    LOBA_AC_FontePlano source = LOBA_AC_FontePlano.de(record);

    Assert.areEqual('Fecho_Semana', source.id, 'Id is the DeveloperName');
    Assert.areEqual('Fecho da semana', source.nome, 'Name is the label');
    Assert.isTrue(source.ativa, 'Active');
    Assert.areEqual(20, source.ordem, 'Order');
    Assert.areEqual('Opportunity', source.objeto, 'Object');
    Assert.areEqual('IsClosed = false', source.filtro, 'Filter');
    Assert.areEqual('CloseDate', source.campoData, 'Date field');
    Assert.areEqual(-1, source.desvioDias, 'Offset');
    Assert.areEqual(2, source.diaAlvo, 'Target day');
    Assert.areEqual(LOBA_AC_FontePlano.VISITA, source.acao, 'Action');
    Assert.areEqual('Account', source.ligacao, 'Link');
    Assert.areEqual('Account.BillingCity:5', source.local, 'Place');
    Assert.areEqual('Visita · {Account.Name}', source.assunto, 'Subject');
    Assert.areEqual('Fecha a {CloseDate}', source.motivo, 'Reason');
    Assert.isTrue(source.semProximoPasso, 'No next step');
    Assert.isTrue(source.prioridadeAlta, 'High priority');
    Assert.areEqual('MinhaClasse', source.classe, 'Class');
  }

  @IsTest
  static void shouldTurnBlanksIntoSafeValues() {
    LOBA_AC_FontePlano source = LOBA_AC_FontePlano.de(
      new LOBA_Fonte_Plano__mdt(DeveloperName = 'Vazia', MasterLabel = 'Vazia')
    );

    Assert.isFalse(source.ativa, 'Inactive');
    Assert.isFalse(source.semProximoPasso, 'No next step is false');
    Assert.isFalse(source.prioridadeAlta, 'Priority is false');
    Assert.isNull(source.ordem, 'Order stays blank');
    Assert.isNull(source.desvioDias, 'Offset stays blank');
    Assert.isNull(source.diaAlvo, 'Target day stays blank');
    Assert.areEqual('', source.objeto, 'Text is never null');
    Assert.areEqual('', source.filtro, 'Filter is never null');
    Assert.areEqual('', source.acao, 'Action is never null');
    Assert.areEqual('', source.classe, 'Class is never null');
  }

  @IsTest
  static void shouldTrimTheText() {
    LOBA_AC_FontePlano source = LOBA_AC_FontePlano.de(
      new LOBA_Fonte_Plano__mdt(
        DeveloperName = 'A',
        MasterLabel = 'A',
        LOBA_Objeto__c = '  Lead ',
        LOBA_Acao__c = 'Tarefa'
      )
    );

    Assert.areEqual('Lead', source.objeto, 'Trimmed');
    Assert.areEqual(LOBA_AC_FontePlano.TAREFA, source.acao, 'Action');
  }

  @IsTest
  static void shouldOrderByOrderThenId_BlankLast() {
    LOBA_AC_FontePlano.recordsOverride = new List<LOBA_AC_FontePlano>{
      row('Zeta', true, 10),
      row('Sem_Ordem', true, null),
      row('Beta', true, 10),
      row('Primeira', false, 1),
      row('Alfa', true, 20)
    };

    Assert.areEqual(
      new List<String>{ 'Primeira', 'Beta', 'Zeta', 'Alfa', 'Sem_Ordem' },
      ids(LOBA_AC_FontePlano.todas()),
      'All rows, active or not'
    );
    Assert.areEqual(
      new List<String>{ 'Beta', 'Zeta', 'Alfa', 'Sem_Ordem' },
      ids(LOBA_AC_FontePlano.ativas()),
      'Only the active ones'
    );
  }

  @IsTest
  static void shouldNotReorderTheTestsOwnList() {
    List<LOBA_AC_FontePlano> dictated = new List<LOBA_AC_FontePlano>{
      row('B', true, 2),
      row('A', true, 1)
    };
    LOBA_AC_FontePlano.recordsOverride = dictated;

    LOBA_AC_FontePlano.todas();

    Assert.areEqual(
      'B',
      dictated[0].id,
      'The override list is copied before sorting'
    );
  }

  @IsTest
  static void shouldReadTheOrgRowsBySoql_NotByGetAll() {
    // A test cannot create custom metadata, so this proves the query is valid and reads once; that long text is not
    // cut to 255 characters is the reason for SOQL (getAll() cuts it) and cannot be proven here.
    LOBA_AC_FontePlano.recordsOverride = null;
    LOBA_AC_FontePlano.useOrgRecords = true;

    List<LOBA_AC_FontePlano> first = LOBA_AC_FontePlano.todas();
    List<LOBA_AC_FontePlano> second = LOBA_AC_FontePlano.todas();

    Assert.areEqual(
      [SELECT COUNT() FROM LOBA_Fonte_Plano__mdt],
      first.size(),
      'Every row of the org'
    );
    Assert.areEqual(first.size(), second.size(), 'Same rows when read again');
  }

  @IsTest
  static void shouldReadAtMostTheMaximumOfActiveRows() {
    List<LOBA_AC_FontePlano> rows = new List<LOBA_AC_FontePlano>();
    for (Integer i = 0; i < LOBA_AC_FontePlano.MAX_ACTIVE + 3; i++) {
      rows.add(row('F' + String.valueOf(i).leftPad(2, '0'), true, i));
    }
    rows.add(row('Inativa', false, 0));
    LOBA_AC_FontePlano.recordsOverride = rows;

    List<LOBA_AC_FontePlano> active = LOBA_AC_FontePlano.ativas();

    Assert.areEqual(LOBA_AC_FontePlano.MAX_ACTIVE, active.size(), 'At most 20');
    Assert.areEqual('F00', active[0].id, 'The lowest orders stay');
    Assert.areEqual('F19', active[19].id, 'The extra ones are the last');
    Assert.areEqual(
      LOBA_AC_FontePlano.MAX_ACTIVE + 4,
      LOBA_AC_FontePlano.todas().size(),
      'todas() keeps every row'
    );
  }

  @IsTest
  static void shouldGiveEmptyLists_WhenThereAreNoRows() {
    LOBA_AC_FontePlano.recordsOverride = new List<LOBA_AC_FontePlano>();
    Assert.isTrue(LOBA_AC_FontePlano.todas().isEmpty(), 'None');
    Assert.isTrue(LOBA_AC_FontePlano.ativas().isEmpty(), 'None active');
  }

  @IsTest
  static void shouldReadTheOrg_WhenNoOverrideIsSet() {
    // The package ships the type with no records: a rep sees none (and the read does not fail).
    User rep = LOBA_AC_TestData.createUser(
      'Standard User',
      'LOBA_Assistente_Comercial'
    );
    System.runAs(rep) {
      LOBA_AC_FontePlano.recordsOverride = null;
      LOBA_AC_FontePlano.useOrgRecords = true;

      Assert.isNotNull(LOBA_AC_FontePlano.todas(), 'A list');
      Assert.isNotNull(LOBA_AC_FontePlano.ativas(), 'A list');
    }
  }

  @IsTest
  static void shouldNameTheSixActions() {
    Set<String> actions = new Set<String>{
      LOBA_AC_FontePlano.VISITA,
      LOBA_AC_FontePlano.CHAMADA,
      LOBA_AC_FontePlano.MENSAGEM,
      LOBA_AC_FontePlano.TAREFA,
      LOBA_AC_FontePlano.LEMBRETE,
      LOBA_AC_FontePlano.AUTO
    };

    Assert.areEqual(6, actions.size(), 'Six different actions');
    // The picklist of LOBA_Acao__c has exactly these API values.
    List<String> values = new List<String>();
    for (
      Schema.PicklistEntry entry : LOBA_Fonte_Plano__mdt.LOBA_Acao__c.getDescribe()
        .getPicklistValues()
    ) {
      values.add(entry.getValue());
    }
    Assert.areEqual(actions, new Set<String>(values), 'Same as the picklist');
  }
}
