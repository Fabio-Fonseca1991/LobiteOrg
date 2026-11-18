/**
 * Tests for the proposal (Quote) in the opportunity context: what the context holds, the PROPOSTA line and
 * "proposta" in the missing data.
 * Clone of LOBA_OpportunityContextProposalTest (Quotation Manager v28), 2026-11-18.
 */
@IsTest
private class LOBA_PR_OpportunityContextProposalTest {
  @TestSetup
  static void setup() {
    LOBA_PR_TestDataFactory.createShowcases();
  }

  @IsTest
  static void shouldDescribeProposal_WhenDealHasOne() {
    Test.startTest();
    LOBA_PR_OpportunityContext context = context(
      LOBA_PR_TestDataFactory.OPP_COMERCIAL
    );
    Test.stopTest();

    Assert.isNotNull(context.proposal, 'Comercial has a proposal');
    Assert.areEqual(
      LOBA_PR_PropostaContexto.ESTADO.get('Presented'),
      context.proposal.status,
      'Status as the path shows it'
    );
    Assert.areEqual(
      -LOBA_PR_TestDataFactory.COMERCIAL_PROPOSAL_EXPIRED_DAYS_AGO,
      context.proposal.daysToExpiry,
      'Expired a week ago'
    );
    Assert.areEqual(1, context.proposalCount, 'One version');
    String text = LOBA_PR_OpportunityContextFormatter.format(context);
    Assert.isTrue(text.contains('\nPROPOSTA nº '), text);
    Assert.isTrue(
      text.contains(LOBA_PR_PropostaContexto.ESTADO.get('Presented')),
      text
    );
    Assert.isTrue(
      text.contains(
        '(expirou há ' +
          LOBA_PR_TestDataFactory.COMERCIAL_PROPOSAL_EXPIRED_DAYS_AGO +
          ' dias)'
      ),
      text
    );
  }

  @IsTest
  static void shouldTakeLatestVersion_WhenThereAreSeveral() {
    Id comercialId = opportunityId(LOBA_PR_TestDataFactory.OPP_COMERCIAL);
    Quote first = [SELECT Id FROM Quote WHERE OpportunityId = :comercialId];
    Test.setCreatedDate(first.Id, Datetime.now().addDays(-30));
    Quote revised = LOBA_PR_TestDataFactory.newProposal(
      comercialId,
      LOBA_PR_TestDataFactory.PROPOSAL_DAYS_LEFT
    );
    revised.Name = 'Proposta revista';
    LOBA_PR_TestDataFactory.insertHistoricalQuotes(new List<Quote>{ revised });

    LOBA_PR_OpportunityContext context = context(
      LOBA_PR_TestDataFactory.OPP_COMERCIAL
    );

    Assert.areEqual(revised.Id, context.proposal.quoteId, 'The newest version');
    Assert.areEqual(2, context.proposalCount, 'Two versions');
    Assert.isTrue(
      LOBA_PR_OpportunityContextFormatter.format(context).contains('2 versões'),
      'Says how many versions'
    );
  }

  @IsTest
  static void shouldSayApprovedAndNotSent_WhenTheClientHasNotReceivedIt() {
    Id comercialId = opportunityId(LOBA_PR_TestDataFactory.OPP_COMERCIAL);
    Quote first = [SELECT Id FROM Quote WHERE OpportunityId = :comercialId];
    Test.setCreatedDate(first.Id, Datetime.now().addDays(-30));
    Quote approved = LOBA_PR_TestDataFactory.newProposal(
      comercialId,
      LOBA_PR_TestDataFactory.PROPOSAL_DAYS_LEFT
    );
    approved.Name = 'Proposta aprovada';
    approved.Status = 'Approved';
    LOBA_PR_TestDataFactory.insertHistoricalQuotes(new List<Quote>{ approved });

    LOBA_PR_OpportunityContext context = context(
      LOBA_PR_TestDataFactory.OPP_COMERCIAL
    );

    Assert.areEqual(
      approved.Id,
      context.proposal.quoteId,
      'The newest version'
    );
    Assert.areEqual(
      LOBA_PR_PropostaContexto.ESTADO.get('Approved'),
      context.proposal.status,
      'Status as the path shows it'
    );
    Assert.isNull(context.proposal.sentDate, 'Not sent');
    String text = LOBA_PR_OpportunityContextFormatter.format(context);
    Assert.isTrue(
      text.contains(
        ' · ' + LOBA_PR_PropostaContexto.ESTADO.get('Approved') + ' · '
      ),
      text
    );
    Assert.isTrue(text.contains(' · ainda não enviada ao cliente'), text);
    Assert.isFalse(
      text.contains('válida até'),
      'The validity starts when it is presented'
    );
  }

  @IsTest
  static void shouldSkipReplacedVersion_WhenTheNewestIsReplaced() {
    Id comercialId = opportunityId(LOBA_PR_TestDataFactory.OPP_COMERCIAL);
    Quote first = [SELECT Id FROM Quote WHERE OpportunityId = :comercialId];
    Test.setCreatedDate(first.Id, Datetime.now().addDays(-30));
    Quote replaced = LOBA_PR_TestDataFactory.newProposal(
      comercialId,
      LOBA_PR_TestDataFactory.PROPOSAL_DAYS_LEFT
    );
    replaced.Name = 'Proposta substituída';
    replaced.LOBA_Substituida__c = true;
    LOBA_PR_TestDataFactory.insertHistoricalQuotes(new List<Quote>{ replaced });

    LOBA_PR_OpportunityContext context = context(
      LOBA_PR_TestDataFactory.OPP_COMERCIAL
    );

    Assert.areEqual(first.Id, context.proposal.quoteId, 'The version standing');
    Assert.areEqual(
      LOBA_PR_PropostaContexto.ESTADO.get('Presented'),
      context.proposal.status,
      'Not replaced'
    );
    Assert.areEqual(2, context.proposalCount, 'Both versions counted');
  }

  @IsTest
  static void shouldSayReplaced_WhenEveryVersionIsReplaced() {
    Id comercialId = opportunityId(LOBA_PR_TestDataFactory.OPP_COMERCIAL);
    update new Quote(
      Id = [SELECT Id FROM Quote WHERE OpportunityId = :comercialId]
      .Id,
      LOBA_Substituida__c = true
    );

    LOBA_PR_OpportunityContext context = context(
      LOBA_PR_TestDataFactory.OPP_COMERCIAL
    );

    Assert.areEqual(
      LOBA_PR_PropostaContexto.ESTADO.get('Presented') + ', substituída',
      context.proposal.status,
      'Says it was replaced'
    );
  }

  @IsTest
  static void shouldListProposalAsMissing_WhenDealAtProposalStageHasNone() {
    Id controloId = opportunityId(LOBA_PR_TestDataFactory.OPP_CONTROLO);
    delete [SELECT Id FROM Quote WHERE OpportunityId = :controloId];

    LOBA_PR_OpportunityContext context = context(
      LOBA_PR_TestDataFactory.OPP_CONTROLO
    );

    Assert.isNull(context.proposal, 'No proposal');
    Assert.isTrue(
      context.missingData.contains('proposta'),
      String.join(context.missingData, ', ')
    );
    Assert.isTrue(
      LOBA_PR_OpportunityContextFormatter.format(context)
        .contains('\nPROPOSTA nenhuma'),
      'Says there is none'
    );
  }

  @IsTest
  static void shouldNotAskForProposal_WhenDealIsStillInSurvey() {
    LOBA_PR_OpportunityContext context = context(
      LOBA_PR_TestDataFactory.OPP_QUOTATION
    );

    Assert.isNull(context.proposal, 'Quotation has no proposal yet');
    Assert.isFalse(
      context.missingData.contains('proposta'),
      'Not expected in Levantamento técnico'
    );
  }

  @IsTest
  static void shouldHideValidity_WhenClientAlreadyAnswered() {
    LOBA_PR_OpportunityContext context = new LOBA_PR_OpportunityContext();
    context.name = 'Teste';
    context.recordTypeLabel = 'Contrato';
    context.stage = 'Proposta';
    context.proposal = proposal('Accepted', 'Aceite', -40);
    context.proposalCount = 1;

    String text = LOBA_PR_OpportunityContextFormatter.format(context);

    Assert.isTrue(
      text.contains('\nPROPOSTA nº 00000001 · Aceite · 12 000 €'),
      text
    );
    Assert.isFalse(
      text.contains('válida até'),
      'An accepted proposal has no validity to show'
    );
  }

  @IsTest
  static void shouldSayWhenItExpires_WhenStillValid() {
    LOBA_PR_OpportunityContext context = new LOBA_PR_OpportunityContext();
    context.name = 'Teste';
    context.recordTypeLabel = 'Contrato';
    context.stage = 'Proposta';
    context.proposal = proposal('Presented', 'Apresentada', 5);
    context.proposalCount = 1;

    Assert.isTrue(
      LOBA_PR_OpportunityContextFormatter.format(context)
        .contains('(expira daqui a 5 dias)'),
      'Days left'
    );
    context.proposal.daysToExpiry = 0;
    Assert.isTrue(
      LOBA_PR_OpportunityContextFormatter.format(context)
        .contains('(expira hoje)'),
      'Last day'
    );
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static LOBA_PR_OpportunityContext.Proposal proposal(
    String value,
    String label,
    Integer daysToExpiry
  ) {
    LOBA_PR_OpportunityContext.Proposal proposal = new LOBA_PR_OpportunityContext.Proposal();
    proposal.quoteNumber = '00000001';
    proposal.statusValue = value;
    proposal.status = label;
    proposal.total = 12000;
    proposal.sentDate = Date.today().addDays(daysToExpiry - 30);
    proposal.expirationDate = Date.today().addDays(daysToExpiry);
    proposal.daysToExpiry = daysToExpiry;
    proposal.synced = true;
    return proposal;
  }

  private static LOBA_PR_OpportunityContext context(String name) {
    return LOBA_PR_OpportunityContextService.getContext(opportunityId(name));
  }

  private static Id opportunityId(String name) {
    return [SELECT Id FROM Opportunity WHERE Name = :name LIMIT 1].Id;
  }
}
