/**
 * Tests for the pitch arguments (LOBA_PitchArgumentos): which facts become arguments, with which words, and the
 * limits that keep a deadline or a proof out. In memory, no DML.
 */
@IsTest
private class LOBA_PitchArgumentosTest {
  private static final Date REFERENCE_DAY = Date.newInstance(2026, 10, 16);
  private static final String RT_REPLACEMENT = 'LOBA_Substituicao_Equipamento';
  private static final String RT_PROJECT = 'LOBA_Projeto_Cozinha';
  private static final String RT_CONTRACT = 'LOBA_Contrato';
  private static final String SUPPORT = 'Portugal 2030 eficiencia energetica';
  private static final String SUPPORT_LABEL = 'Portugal 2030 — eficiência energética';

  @IsTest
  static void shouldSortByKind_WithNearestDeadlineFirst() {
    Opportunity record = withAccount(
      new Account(
        LOBA_Apoio_Financeiro__c = SUPPORT,
        LOBA_Prazo_Apoio__c = REFERENCE_DAY.addDays(30),
        LOBA_Meses_Epoca_Alta__c = 'Dezembro',
        LOBA_Ano_Ultima_Remodelacao__c = 2012
      )
    );
    LOBA_OpportunityContext context = context(RT_REPLACEMENT);
    context.clientBudget = 10000;
    context.amount = 9000;

    List<LOBA_PitchArgumentos.Argument> found = LOBA_PitchArgumentos.all(
      context,
      record,
      REFERENCE_DAY
    );

    Assert.areEqual(4, found.size(), 'Support, season, budget, kitchen');
    Assert.areEqual(
      'o apoio financeiro ' +
        SUPPORT_LABEL +
        ' tem prazo a ' +
        formatted(REFERENCE_DAY.addDays(30)) +
        ' (daqui a 30 dias)',
      found[0].fact,
      'Nearest deadline first'
    );
    Assert.areEqual(
      'a época alta começa a 01/12/2026 (daqui a ' +
        REFERENCE_DAY.daysBetween(Date.newInstance(2026, 12, 1)) +
        ' dias)',
      found[1].fact,
      'Then the season'
    );
    Assert.areEqual(
      LOBA_PitchArgumentos.ArgumentKind.FIT,
      found[2].kind,
      'Then the fit'
    );
    Assert.areEqual(
      'a cozinha foi remodelada em 2012 (há 14 anos)',
      found[3].fact,
      'The need last'
    );
  }

  @IsTest
  static void shouldUseGroupSupport_WhenEstablishmentHasNone() {
    Account establishment = new Account(
      LOBA_Apoio_Financeiro__c = 'Nenhum',
      Parent = new Account(
        LOBA_Apoio_Financeiro__c = SUPPORT,
        LOBA_Prazo_Apoio__c = REFERENCE_DAY.addDays(1)
      )
    );

    List<LOBA_PitchArgumentos.Argument> found = all(
      context(RT_REPLACEMENT),
      withAccount(establishment)
    );

    Assert.areEqual(1, found.size(), 'The group support');
    Assert.isTrue(
      found[0].fact.endsWith('(daqui a 1 dia)'),
      'Singular day: ' + found[0].fact
    );
    Assert.areEqual(
      'decidir antes do prazo permite usar o apoio neste investimento',
      found[0].reason,
      'Reason'
    );
  }

  @IsTest
  static void shouldLeaveOutDeadlines_BeyondTheirLimits() {
    LOBA_OpportunityContext context = context(RT_PROJECT);
    context.openingDate = REFERENCE_DAY.addDays(
      LOBA_PitchArgumentos.DEADLINE_DAYS + 1
    );
    Account establishment = new Account(
      LOBA_Fim_Contrato_Assistencia__c = REFERENCE_DAY.addDays(
        LOBA_PitchArgumentos.DEADLINE_DAYS + 1
      ),
      LOBA_Meses_Epoca_Alta__c = 'Agosto',
      LOBA_Meses_Fechado__c = 'Fevereiro'
    );

    List<LOBA_PitchArgumentos.Argument> found = all(
      context,
      withAccount(establishment)
    );

    Assert.isTrue(found.isEmpty(), 'Nothing close enough: ' + found);
  }

  @IsTest
  static void shouldTellInstallInLowSeason_WhenSeasonWithinLimit() {
    List<LOBA_PitchArgumentos.Argument> found = all(
      context(RT_REPLACEMENT),
      withAccount(new Account(LOBA_Meses_Epoca_Alta__c = 'Junho;Julho'))
    );

    Assert.areEqual(1, found.size(), 'The season');
    Assert.areEqual(
      'a época alta começa a 01/06/2027 (daqui a ' +
        REFERENCE_DAY.daysBetween(Date.newInstance(2027, 6, 1)) +
        ' dias)',
      found[0].fact,
      'Fact'
    );
    Assert.isTrue(
      found[0].reason.contains('época baixa'),
      'Install in the low season: ' + found[0].reason
    );
  }

  @IsTest
  static void shouldSayClosedNow_WhenInWorksWindow() {
    List<LOBA_PitchArgumentos.Argument> found = all(
      context(RT_REPLACEMENT),
      withAccount(new Account(LOBA_Meses_Fechado__c = 'Outubro;Novembro'))
    );

    Assert.areEqual('a casa está fechada agora', found[0].fact, 'Fact');
    Assert.areEqual(0, found[0].days, 'Now');
  }

  @IsTest
  static void shouldSayWhenItCloses_WhenWorksWindowIsNear() {
    List<LOBA_PitchArgumentos.Argument> found = all(
      context(RT_REPLACEMENT),
      withAccount(new Account(LOBA_Meses_Fechado__c = 'Novembro'))
    );

    Assert.areEqual(
      'a casa fecha a 01/11/2026 (daqui a 16 dias)',
      found[0].fact,
      'Fact'
    );
  }

  @IsTest
  static void shouldNameSupplier_WhenAssistanceContractEnds() {
    Account establishment = new Account(
      LOBA_Fornecedor_Atual__c = 'Frio Teste, Lda.',
      LOBA_Fim_Contrato_Assistencia__c = REFERENCE_DAY.addDays(100)
    );

    List<LOBA_PitchArgumentos.Argument> found = all(
      context(RT_REPLACEMENT),
      withAccount(establishment)
    );

    Assert.areEqual(
      'o contrato de assistência com Frio Teste, Lda. acaba a ' +
        formatted(REFERENCE_DAY.addDays(100)) +
        ' (daqui a 100 dias)',
      found[0].fact,
      'Fact'
    );
    Assert.isTrue(found[0].reason.contains('mudar para a LOBA'), 'Reason');
  }

  @IsTest
  static void shouldUseDealContractEnd_ForContracts() {
    LOBA_OpportunityContext context = context(RT_CONTRACT);
    context.contractType = 'Contrato de assistência';
    context.currentContractEnd = REFERENCE_DAY.addDays(45);
    Account establishment = new Account(
      LOBA_Fim_Contrato_Assistencia__c = REFERENCE_DAY.addDays(10),
      LOBA_Meses_Fechado__c = 'Outubro'
    );

    List<LOBA_PitchArgumentos.Argument> found = all(
      context,
      withAccount(establishment)
    );

    Assert.areEqual(1, found.size(), 'Only the deal contract: ' + found);
    Assert.areEqual(
      'o contrato de assistência atual acaba a ' +
        formatted(REFERENCE_DAY.addDays(45)) +
        ' (daqui a 45 dias)',
      found[0].fact,
      'Fact'
    );
  }

  @IsTest
  static void shouldSayOpening_ForKitchenProjects() {
    LOBA_OpportunityContext context = context(RT_PROJECT);
    context.openingDate = REFERENCE_DAY.addDays(90);

    List<LOBA_PitchArgumentos.Argument> found = all(context, null);

    Assert.areEqual(
      'a cozinha abre a ' +
        formatted(REFERENCE_DAY.addDays(90)) +
        ' (daqui a 90 dias)',
      found[0].fact,
      'Fact'
    );
  }

  @IsTest
  static void shouldQuoteValidatedNeeds_AndBudgetFit() {
    LOBA_OpportunityContext context = context(RT_PROJECT);
    context.clientBudget = 45000;
    context.amount = 50000;
    context.proposal = new LOBA_OpportunityContext.Proposal();
    context.proposal.total = 45000;
    Opportunity record = new Opportunity(
      LOBA_Necessidades_Validadas__c = 'Fornos para 300\nrefeições'
    );

    List<LOBA_PitchArgumentos.Argument> found = all(context, record);

    Assert.areEqual(
      'necessidades validadas: Fornos para 300 refeições',
      found[0].fact,
      'Needs on one line'
    );
    Assert.areEqual(
      'a proposta (45 000 €) está dentro do orçamento indicado (45 000 €)',
      found[1].fact,
      'The proposal total, not the amount'
    );
  }

  @IsTest
  static void shouldLeaveOutBudget_WhenAbove() {
    LOBA_OpportunityContext context = context(RT_REPLACEMENT);
    context.clientBudget = 9000;
    context.amount = 9100;

    Assert.isTrue(all(context, null).isEmpty(), 'Above budget: no argument');
  }

  @IsTest
  static void shouldPreferSameFamilyPurchase() {
    LOBA_OpportunityContext context = context(RT_REPLACEMENT);
    context.purchases.add(
      purchase(Date.newInstance(2026, 9, 1), new List<String>{ 'Frio' }, false)
    );
    context.purchases.add(
      purchase(
        Date.newInstance(2026, 3, 12),
        new List<String>{ 'Confeção' },
        true
      )
    );
    context.purchaseCount = 2;

    List<LOBA_PitchArgumentos.Argument> found = all(context, null);

    Assert.areEqual(
      'já comprou à LOBA a 12/03/2026 (Substituição de equipamento, Confeção, 12 000 €), da mesma família; 2 compras em 12 meses',
      found[0].fact,
      'Fact'
    );
    Assert.areEqual(
      'já conhece este equipamento e a assistência da LOBA',
      found[0].reason,
      'Reason'
    );
  }

  @IsTest
  static void shouldCiteSimilarWins_OnlyWithEnoughDeals() {
    LOBA_OpportunityContext context = context(RT_REPLACEMENT);
    context.similarDeals = similar(4, 3);

    List<LOBA_PitchArgumentos.Argument> found = all(context, null);
    context.similarDeals = similar(2, 2);
    List<LOBA_PitchArgumentos.Argument> fewDeals = all(context, null);

    Assert.areEqual(
      'a LOBA ganhou 3 de 4 negócios semelhantes (Substituição em Hotel) nos últimos 12 meses',
      found[0].fact,
      'Fact'
    );
    Assert.isTrue(fewDeals.isEmpty(), 'Two deals are no proof');
  }

  @IsTest
  static void shouldCiteWarehouse_WhenNear() {
    List<LOBA_PitchArgumentos.Argument> near = all(
      context(RT_REPLACEMENT),
      withAccount(accountAt(1.34))
    );
    List<LOBA_PitchArgumentos.Argument> farther = all(
      context(RT_REPLACEMENT),
      withAccount(accountAt(12.6))
    );
    List<LOBA_PitchArgumentos.Argument> far = all(
      context(RT_REPLACEMENT),
      withAccount(accountAt(198.7))
    );

    Assert.areEqual('o armazém da LOBA fica a 1,3 km', near[0].fact, 'Near');
    Assert.areEqual(
      'o armazém da LOBA fica a 13 km',
      farther[0].fact,
      'Whole km'
    );
    Assert.isTrue(far.isEmpty(), 'Too far to be an argument');
  }

  @IsTest
  static void shouldNameEquipmentToReplace_AsNeed() {
    LOBA_OpportunityContext context = context(RT_REPLACEMENT);
    context.equipmentToReplace = 'Fornos combinados de 2014';

    List<LOBA_PitchArgumentos.Argument> found = all(context, null);

    Assert.areEqual(
      LOBA_PitchArgumentos.ArgumentKind.NEED,
      found[0].kind,
      'Need'
    );
    Assert.areEqual(
      'o equipamento a substituir: Fornos combinados de 2014',
      found[0].fact,
      'Fact'
    );
  }

  @IsTest
  static void shouldCutLongTextAtWord() {
    String text = 'palavra '.repeat(30);

    String cut = LOBA_Pitch.shorten(text);

    Assert.isTrue(cut.endsWith('palavra…'), cut);
    Assert.isTrue(
      cut.length() <= LOBA_Pitch.MAX_TEXT + 1,
      'Length ' + cut.length()
    );
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static List<LOBA_PitchArgumentos.Argument> all(
    LOBA_OpportunityContext context,
    Opportunity record
  ) {
    return LOBA_PitchArgumentos.all(context, record, REFERENCE_DAY);
  }

  private static LOBA_OpportunityContext context(String recordTypeName) {
    LOBA_OpportunityContext context = new LOBA_OpportunityContext();
    context.name = 'Teste';
    context.stage = 'Proposta';
    context.recordTypeName = recordTypeName;
    return context;
  }

  private static Opportunity withAccount(Account establishment) {
    return new Opportunity(Account = establishment);
  }

  /** The distance is a formula, so the account comes from JSON. */
  private static Account accountAt(Decimal kilometres) {
    return (Account) JSON.deserialize(
      JSON.serialize(
        new Map<String, Object>{
          'attributes' => new Map<String, Object>{ 'type' => 'Account' },
          'LOBA_Distancia_Armazem_km__c' => kilometres
        }
      ),
      Account.class
    );
  }

  private static LOBA_OpportunityContext.Purchase purchase(
    Date closeDate,
    List<String> families,
    Boolean sameFamily
  ) {
    LOBA_OpportunityContext.Purchase purchase = new LOBA_OpportunityContext.Purchase();
    purchase.closeDate = closeDate;
    purchase.recordTypeLabel = 'Substituição de equipamento';
    purchase.families = families;
    purchase.amount = 12000;
    purchase.sameFamily = sameFamily;
    return purchase;
  }

  private static LOBA_OpportunityContext.SimilarDeals similar(
    Integer closedCount,
    Integer wonCount
  ) {
    LOBA_OpportunityContext.SimilarDeals similar = new LOBA_OpportunityContext.SimilarDeals();
    similar.scope = 'Substituição em Hotel';
    similar.closedCount = closedCount;
    similar.wonCount = wonCount;
    similar.winRatePercent = Math.round(100.0 * wonCount / closedCount);
    return similar;
  }

  private static String formatted(Date day) {
    return LOBA_OpportunityContextFormatter.formatDate(day);
  }
}
