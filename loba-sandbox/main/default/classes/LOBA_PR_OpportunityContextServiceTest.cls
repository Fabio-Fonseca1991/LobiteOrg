/**
 * Tests for LOBA_PR_OpportunityContextService (and its selector) on the four showcase records of the roadmap,
 * built by LOBA_PR_TestDataFactory.createShowcases(). Gate F1: the context of each showcase is right.
 * Clone of LOBA_OpportunityContextServiceTest (Quotation Manager v28), 2026-11-18.
 */
@IsTest
private class LOBA_PR_OpportunityContextServiceTest {
  private static final Integer BULK_SIZE = 251;
  private static final Integer QUERIES_PER_CALL = 7;

  @TestSetup
  static void setupShowcases() {
    LOBA_PR_TestDataFactory.createShowcases();
  }

  // ─── Activity ────────────────────────────────────────────────────────

  @IsTest
  static void shouldCountDaysSinceLastActivity_WhenTasksAreTheLatest() {
    Id comercialId = opportunityId(LOBA_PR_TestDataFactory.OPP_COMERCIAL);

    Test.startTest();
    LOBA_PR_OpportunityContext context = LOBA_PR_OpportunityContextService.getContext(
      comercialId
    );
    Test.stopTest();

    Assert.areEqual(
      LOBA_PR_TestDataFactory.COMERCIAL_LAST_ACTIVITY_DAYS_AGO,
      context.daysSinceLastActivity,
      'Comercial: the last activity is the unopened follow-up email'
    );
  }

  @IsTest
  static void shouldUseMeetingDate_WhenMeetingIsTheLatestActivity() {
    Id quotationId = opportunityId(LOBA_PR_TestDataFactory.OPP_QUOTATION);

    Test.startTest();
    LOBA_PR_OpportunityContext context = LOBA_PR_OpportunityContextService.getContext(
      quotationId
    );
    Test.stopTest();

    Assert.areEqual(
      LOBA_PR_TestDataFactory.QUOTATION_LAST_MEETING_DAYS_AGO,
      context.daysSinceLastActivity,
      'Quotation: the last activity is the technical visit'
    );
  }

  @IsTest
  static void shouldIgnoreMeetingsThatDidNotHappen_WhenCountingActivity() {
    Id quotationId = opportunityId(LOBA_PR_TestDataFactory.OPP_QUOTATION);
    Event missed = LOBA_PR_TestDataFactory.newMeeting(quotationId, null, 1);
    missed.LOBA_Resultado__c = 'Nao realizada';
    Event moved = LOBA_PR_TestDataFactory.newMeeting(quotationId, null, 2);
    moved.LOBA_Resultado__c = 'Reagendada';
    insert new List<Event>{ missed, moved };

    Test.startTest();
    LOBA_PR_OpportunityContext context = LOBA_PR_OpportunityContextService.getContext(
      quotationId
    );
    Test.stopTest();

    Assert.areEqual(
      LOBA_PR_TestDataFactory.QUOTATION_LAST_MEETING_DAYS_AGO,
      context.daysSinceLastActivity,
      'A meeting the rep said did not happen, or moved, is no contact: still the technical visit'
    );
  }

  @IsTest
  static void shouldCountDaysInStageFromCreation_WhenStageNeverChanged() {
    Id comercialId = opportunityId(LOBA_PR_TestDataFactory.OPP_COMERCIAL);

    Test.startTest();
    LOBA_PR_OpportunityContext context = LOBA_PR_OpportunityContextService.getContext(
      comercialId
    );
    Test.stopTest();

    Assert.areEqual(
      LOBA_PR_TestDataFactory.COMERCIAL_CREATED_DAYS_AGO,
      context.daysInStage,
      'Days in stage count from creation'
    );
    Assert.isTrue(
      context.stageSinceCreation,
      'The context says the count starts at creation'
    );
  }

  // ─── Decision-maker and emails ───────────────────────────────────────

  @IsTest
  static void shouldReadDecisionMaker_WhenContactHasDecisorRole() {
    Id comercialId = opportunityId(LOBA_PR_TestDataFactory.OPP_COMERCIAL);

    Test.startTest();
    LOBA_PR_OpportunityContext context = LOBA_PR_OpportunityContextService.getContext(
      comercialId
    );
    Test.stopTest();

    Assert.areEqual(
      LOBA_PR_TestDataFactory.DECISOR_COMERCIAL,
      context.decisionMaker.name,
      'Decision-maker name'
    );
    Assert.areEqual(
      'Telefone',
      context.decisionMaker.preferredChannel,
      'Preferred channel label'
    );
  }

  @IsTest
  static void shouldFlagLastEmailsUnopened_WhenDecisionMakerOpenedNeither() {
    Id comercialId = opportunityId(LOBA_PR_TestDataFactory.OPP_COMERCIAL);

    Test.startTest();
    LOBA_PR_OpportunityContext context = LOBA_PR_OpportunityContextService.getContext(
      comercialId
    );
    Test.stopTest();

    Assert.areEqual(
      2,
      context.unopenedEmails,
      'Both of the last two emails are unopened'
    );
    Assert.isTrue(
      context.lastEmailsUnopened,
      'Comercial carries the "emails ignored" risk signal'
    );
  }

  @IsTest
  static void shouldNotFlagEmails_WhenDecisionMakerOpenedThem() {
    Id controloId = opportunityId(LOBA_PR_TestDataFactory.OPP_CONTROLO);

    Test.startTest();
    LOBA_PR_OpportunityContext context = LOBA_PR_OpportunityContextService.getContext(
      controloId
    );
    Test.stopTest();

    Assert.areEqual(
      0,
      context.unopenedEmails,
      'Controlo: both emails were opened'
    );
    Assert.isFalse(
      context.lastEmailsUnopened,
      'Controlo never carries the "emails ignored" signal'
    );
    Assert.areEqual(
      LOBA_PR_TestDataFactory.CONTROLO_LAST_ACTIVITY_DAYS_AGO,
      context.daysSinceLastActivity,
      'Controlo: called a few days ago'
    );
  }

  // ─── Purchases and similar deals ─────────────────────────────────────

  @IsTest
  static void shouldMarkSameFamilyPurchase_WhenAccountBoughtThatFamily() {
    Id comercialId = opportunityId(LOBA_PR_TestDataFactory.OPP_COMERCIAL);

    Test.startTest();
    LOBA_PR_OpportunityContext context = LOBA_PR_OpportunityContextService.getContext(
      comercialId
    );
    Test.stopTest();

    Assert.areEqual(
      1,
      context.purchaseCount,
      'One won deal on the account in the last 12 months'
    );
    Assert.isTrue(
      context.purchases[0].sameFamily,
      'The purchase was in the family this replacement is about'
    );
    Assert.areEqual(
      new List<String>{ 'Confeção' },
      context.purchases[0].families,
      'Family label from the lines'
    );
  }

  @IsTest
  static void shouldSummarizeSimilarDeals_WhenEnoughClosedOfSameType() {
    Id roleplayId = opportunityId(LOBA_PR_TestDataFactory.OPP_ROLEPLAY);

    Test.startTest();
    LOBA_PR_OpportunityContext.SimilarDeals similar = LOBA_PR_OpportunityContextService.getContext(
        roleplayId
      )
      .similarDeals;
    Test.stopTest();

    Assert.areEqual(
      'Projeto de cozinha em Restaurante',
      similar.scope,
      'Same record type and tipo'
    );
    Assert.areEqual(5, similar.closedCount, 'Five restaurant projects closed');
    Assert.areEqual(1, similar.wonCount, 'One won');
    Assert.areEqual(20, similar.winRatePercent, '1 of 5 won');
    Assert.areEqual(
      LOBA_PR_TestDataFactory.SIMILAR_WON_CYCLE_DAYS,
      similar.averageCycleDays,
      'Cycle of the won one'
    );
    Assert.areEqual(
      new List<String>{ 'Concorrência 2', 'Preço 2' },
      similar.lossReasons,
      'Ties sorted by label'
    );
  }

  @IsTest
  static void shouldWidenToCategory_WhenTooFewSimilarOfSameType() {
    Id comercialId = opportunityId(LOBA_PR_TestDataFactory.OPP_COMERCIAL);

    Test.startTest();
    LOBA_PR_OpportunityContext.SimilarDeals similar = LOBA_PR_OpportunityContextService.getContext(
        comercialId
      )
      .similarDeals;
    Test.stopTest();

    Assert.areEqual(
      'Substituição de equipamento em Empreendimento turístico (RNET)',
      similar.scope,
      'Widened to the categoria'
    );
    Assert.areEqual(
      1,
      similar.closedCount,
      'Only the Confeção purchase closed in that scope'
    );
  }

  @IsTest
  static void shouldUseWholeRecordType_WhenAccountHasNoType() {
    Id emptyId = opportunityId(LOBA_PR_TestDataFactory.OPP_VAZIA);

    Test.startTest();
    LOBA_PR_OpportunityContext.SimilarDeals similar = LOBA_PR_OpportunityContextService.getContext(
        emptyId
      )
      .similarDeals;
    Test.stopTest();

    Assert.areEqual(
      'Substituição de equipamento (todos os tipos)',
      similar.scope,
      'An Entidade has no tipo or categoria'
    );
    Assert.areEqual(1, similar.closedCount, 'Every closed replacement counts');
  }

  // ─── Missing data and text ───────────────────────────────────────────

  @IsTest
  static void shouldListMissingData_WhenOpportunityIsAlmostEmpty() {
    Id emptyId = opportunityId(LOBA_PR_TestDataFactory.OPP_VAZIA);
    List<String> expected = new List<String>{
      'perfil da conta',
      'potencial da conta',
      'valor',
      'orçamento indicado',
      'equipamento a substituir',
      'família do equipamento',
      'decisor',
      'atividades'
    };

    Test.startTest();
    LOBA_PR_OpportunityContext context = LOBA_PR_OpportunityContextService.getContext(
      emptyId
    );
    Test.stopTest();

    Assert.areEqual(
      expected,
      context.missingData,
      'Everything the agent must call "sem dados"'
    );
  }

  @IsTest
  static void shouldReportNoMissingData_WhenShowcaseIsComplete() {
    Id comercialId = opportunityId(LOBA_PR_TestDataFactory.OPP_COMERCIAL);

    Test.startTest();
    LOBA_PR_OpportunityContext context = LOBA_PR_OpportunityContextService.getContext(
      comercialId
    );
    Test.stopTest();

    Assert.isTrue(
      context.missingData.isEmpty(),
      'Comercial has everything: ' + context.missingData
    );
  }

  @IsTest
  static void shouldWriteDecisionMakerLine_WhenComercialShowcase() {
    Id comercialId = opportunityId(LOBA_PR_TestDataFactory.OPP_COMERCIAL);

    Test.startTest();
    String text = LOBA_PR_OpportunityContextService.getContextText(comercialId);
    Test.stopTest();

    Assert.isTrue(
      text.contains(
        'DECISOR Rui Matos, Diretor de F&B · prefere Telefone · 2 últimos emails por abrir'
      ),
      'Decision-maker line: ' + text
    );
  }

  @IsTest
  static void shouldWriteAmountAndActivity_WhenComercialShowcase() {
    Id comercialId = opportunityId(LOBA_PR_TestDataFactory.OPP_COMERCIAL);

    Test.startTest();
    String text = LOBA_PR_OpportunityContextService.getContextText(comercialId);
    Test.stopTest();

    Assert.isTrue(
      text.contains('Proposta · 45 000 €'),
      'Amount the Portuguese way: ' + text
    );
    Assert.isTrue(
      text.contains('ATIVIDADE última há 23 dias'),
      'Days since activity: ' + text
    );
    Assert.isTrue(
      text.contains('na fase Proposta há 66 dias (desde a criação)'),
      'Days in stage: ' + text
    );
    Assert.isTrue(
      text.contains(', mesma família'),
      'Same-family purchase: ' + text
    );
  }

  @IsTest
  static void shouldWriteMissingDataLine_WhenOpportunityIsAlmostEmpty() {
    Id emptyId = opportunityId(LOBA_PR_TestDataFactory.OPP_VAZIA);

    Test.startTest();
    String text = LOBA_PR_OpportunityContextService.getContextText(emptyId);
    Test.stopTest();

    Assert.isTrue(
      text.contains('SEM DADOS perfil da conta, potencial da conta, valor'),
      'Missing data: ' + text
    );
    Assert.isTrue(
      text.contains('DECISOR nenhum contacto com o papel Decisor'),
      'No decision-maker: ' + text
    );
    Assert.isTrue(
      text.contains('ATIVIDADE sem atividades registadas'),
      'No activity: ' + text
    );
  }

  // ─── Bulk ────────────────────────────────────────────────────────────

  @IsTest
  static void shouldUseFixedNumberOfQueries_WhenBuildingManyContexts() {
    Set<Id> ids = insertOpenOpportunities(BULK_SIZE);

    Test.startTest();
    Integer queriesBefore = Limits.getQueries();
    Map<Id, LOBA_PR_OpportunityContext> contexts = LOBA_PR_OpportunityContextService.getContexts(
      ids
    );
    Integer queriesUsed = Limits.getQueries() - queriesBefore;
    Test.stopTest();

    Assert.areEqual(BULK_SIZE, contexts.size(), 'One context per opportunity');
    Assert.areEqual(
      QUERIES_PER_CALL,
      queriesUsed,
      'One query per object, whatever the number of opportunities'
    );
  }

  // ─── Invalid input ───────────────────────────────────────────────────

  @IsTest
  static void shouldReturnEmptyMap_WhenIdsAreNull() {
    Test.startTest();
    Map<Id, LOBA_PR_OpportunityContext> contexts = LOBA_PR_OpportunityContextService.getContexts(
      null
    );
    Test.stopTest();

    Assert.isTrue(contexts.isEmpty(), 'Null input gives no contexts');
  }

  @IsTest
  static void shouldReturnEmptyMap_WhenIdsAreEmpty() {
    Test.startTest();
    Map<Id, LOBA_PR_OpportunityContext> contexts = LOBA_PR_OpportunityContextService.getContexts(
      new Set<Id>()
    );
    Test.stopTest();

    Assert.isTrue(contexts.isEmpty(), 'Empty input gives no contexts');
  }

  @IsTest
  static void shouldThrow_WhenIdIsNull() {
    Test.startTest();
    try {
      LOBA_PR_OpportunityContextService.getContext(null);
      Assert.fail('Expected a ContextException for a null Id');
    } catch (LOBA_PR_OpportunityContextService.ContextException e) {
      Assert.isTrue(
        e.getMessage().contains('Indica a oportunidade'),
        'Message asks for the opportunity'
      );
    }
    Test.stopTest();
  }

  @IsTest
  static void shouldThrow_WhenOpportunityDoesNotExist() {
    Id notAnOpportunity = [
      SELECT Id
      FROM Account
      WHERE Name = :LOBA_PR_TestDataFactory.ACCOUNT_CAFE
    ]
    .Id;

    Test.startTest();
    try {
      LOBA_PR_OpportunityContextService.getContext(notAnOpportunity);
      Assert.fail('Expected a ContextException for an unknown opportunity');
    } catch (LOBA_PR_OpportunityContextService.ContextException e) {
      Assert.isTrue(
        e.getMessage().contains('não encontrada'),
        'Message says it was not found'
      );
    }
    Test.stopTest();
  }

  // ─── User mode ───────────────────────────────────────────────────────

  @IsTest
  static void shouldThrow_WhenUserCannotReadOpportunities() {
    Id comercialId = opportunityId(LOBA_PR_TestDataFactory.OPP_COMERCIAL);
    User restricted = LOBA_PR_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      null
    );

    Test.startTest();
    System.runAs(restricted) {
      try {
        LOBA_PR_OpportunityContextService.getContext(comercialId);
        Assert.fail('Expected a ContextException for a user without access');
      } catch (LOBA_PR_OpportunityContextService.ContextException e) {
        Assert.isTrue(
          e.getMessage().contains('oportunidade'),
          'Message mentions the opportunity'
        );
      }
    }
    Test.stopTest();
  }

  @IsTest
  static void shouldBuildContext_WhenUserHasAgentPermissionSet() {
    Id comercialId = opportunityId(LOBA_PR_TestDataFactory.OPP_COMERCIAL);
    User seller = LOBA_PR_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    LOBA_PR_OpportunityContext context;

    Test.startTest();
    System.runAs(seller) {
      context = LOBA_PR_OpportunityContextService.getContext(comercialId);
    }
    Test.stopTest();

    Assert.isTrue(
      context.lastEmailsUnopened,
      'A seller with LOBA_Agentes_Vendas reads every field the context needs'
    );
    Assert.areEqual(
      LOBA_PR_TestDataFactory.DECISOR_COMERCIAL,
      context.decisionMaker.name,
      'Including the contact'
    );
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static Id opportunityId(String name) {
    return [SELECT Id FROM Opportunity WHERE Name = :name LIMIT 1].Id;
  }

  private static Set<Id> insertOpenOpportunities(Integer count) {
    Id cafeId = [
      SELECT Id
      FROM Account
      WHERE Name = :LOBA_PR_TestDataFactory.ACCOUNT_CAFE
    ]
    .Id;
    List<Opportunity> opps = new List<Opportunity>();
    for (Integer i = 0; i < count; i++) {
      opps.add(
        LOBA_PR_TestDataFactory.newOpportunity(
          'Bulk ' + i,
          cafeId,
          LOBA_PR_TestDataFactory.RT_REPLACEMENT,
          'Qualificação',
          Date.today().addDays(30)
        )
      );
    }
    insert opps;
    return new Map<Id, Opportunity>(opps).keySet();
  }
}
