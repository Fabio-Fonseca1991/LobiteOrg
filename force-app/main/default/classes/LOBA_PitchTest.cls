/**
 * Tests for the sales pitch (LOBA_Pitch): which arguments it keeps and in what order, the objections, the ask for
 * each stage, what to fix before calling, and the text the agent reads. In memory, no DML.
 */
@IsTest
private class LOBA_PitchTest {
  private static final Date REFERENCE_DAY = Date.newInstance(2026, 10, 16);
  private static final String RT_REPLACEMENT = 'LOBA_Substituicao_Equipamento';
  private static final String RT_PROJECT = 'LOBA_Projeto_Cozinha';
  private static final String RT_CONTRACT = 'LOBA_Contrato';
  private static final String DECISION_MAKER = 'Rui Matos';

  @IsTest
  static void shouldKeepOneOfEachKind_InSayingOrder() {
    LOBA_OpportunityContext context = proposalDeal(45000, 20);
    context.clientBudget = 45000;
    context.equipmentToReplace = 'Fornos combinados de 2014';
    context.purchases.add(sameFamilyPurchase());
    context.purchaseCount = 1;
    Opportunity record = new Opportunity(
      Account = new Account(
        LOBA_Meses_Epoca_Alta__c = 'Junho;Julho',
        LOBA_Ano_Ultima_Remodelacao__c = 2012
      )
    );

    LOBA_Pitch pitch = LOBA_Pitch.build(context, record, null, REFERENCE_DAY);

    Assert.areEqual(LOBA_Pitch.MAX_ARGUMENTS, pitch.arguments.size(), 'Three');
    Assert.areEqual(
      LOBA_PitchArgumentos.ArgumentKind.FIT,
      pitch.arguments[0].kind,
      'What they asked first'
    );
    Assert.areEqual(
      LOBA_PitchArgumentos.ArgumentKind.TRUST,
      pitch.arguments[1].kind,
      'Then why LOBA'
    );
    Assert.areEqual(
      LOBA_PitchArgumentos.ArgumentKind.DEADLINE,
      pitch.arguments[2].kind,
      'Then why now; the need is left out'
    );
  }

  @IsTest
  static void shouldFillWithSecondDeadline_WhenNoOtherKind() {
    LOBA_OpportunityContext context = proposalDeal(9000, 20);
    Opportunity record = new Opportunity(
      Account = new Account(
        LOBA_Meses_Epoca_Alta__c = 'Dezembro',
        LOBA_Meses_Fechado__c = 'Novembro'
      )
    );

    LOBA_Pitch pitch = LOBA_Pitch.build(context, record, null, REFERENCE_DAY);

    Assert.areEqual(2, pitch.arguments.size(), 'Both deadlines');
    Assert.isTrue(
      pitch.arguments[0].fact.startsWith('a casa fecha a 01/11/2026'),
      'Nearest first: ' + pitch.arguments[0].fact
    );
  }

  @IsTest
  static void shouldRaiseDoubtsThenPrice_AndStopAtTwo() {
    LOBA_OpportunityContext context = proposalDeal(9100, 20);
    context.clientBudget = 9000;
    context.competitor = 'Cozinhas Teste';

    LOBA_Pitch pitch = LOBA_Pitch.build(
      context,
      null,
      'Prazo de instalação antes do Natal?',
      REFERENCE_DAY
    );

    Assert.areEqual(
      new List<String>{
        'dúvida registada na proposta: Prazo de instalação antes do Natal?',
        'a proposta (9 100 €) está 100 € acima do orçamento indicado (9 000 €)'
      },
      pitch.objections,
      'Doubts, then the price; the competitor is cut'
    );
  }

  @IsTest
  static void shouldSkipCompetitionLoss_WhenCompetitorAlreadyRaised() {
    LOBA_OpportunityContext context = proposalDeal(9000, 20);
    context.competitor = 'Frio Teste';
    context.currentCompetitor = 'Frio Teste';
    context.similarDeals = new LOBA_OpportunityContext.SimilarDeals();
    context.similarDeals.lossReasons = new List<String>{
      'Concorrência 3',
      'Preço 2'
    };

    LOBA_Pitch pitch = LOBA_Pitch.build(context, null, null, REFERENCE_DAY);

    Assert.areEqual(
      new List<String>{
        'estão a comparar com Frio Teste, o fornecedor atual',
        'motivo mais comum de perda em negócios semelhantes: Preço (2)'
      },
      pitch.objections,
      'Objections'
    );
  }

  @IsTest
  static void shouldNameSupplier_AndPastExit() {
    LOBA_OpportunityContext context = proposalDeal(9000, 20);
    context.currentCompetitor = 'Lusoequip Teste';
    context.customerType = 'Ex-cliente';

    LOBA_Pitch pitch = LOBA_Pitch.build(context, null, null, REFERENCE_DAY);

    Assert.areEqual(
      new List<String>{
        'já trabalham com Lusoequip Teste',
        'já foi cliente da LOBA e deixou de comprar'
      },
      pitch.objections,
      'Objections'
    );
  }

  @IsTest
  static void shouldAskToAcceptByValidity_WhenBeforeCloseDate() {
    LOBA_OpportunityContext context = proposalDeal(9000, 10);

    LOBA_Pitch pitch = LOBA_Pitch.build(context, null, null, REFERENCE_DAY);

    Assert.areEqual(
      'numa chamada com ' +
        DECISION_MAKER +
        ', Diretor de F&B: aceitar a proposta até ' +
        formatted(REFERENCE_DAY.addDays(10)) +
        ', a validade da proposta',
      pitch.ask,
      'Ask'
    );
    Assert.isTrue(pitch.preparation.isEmpty(), 'Nothing to fix');
  }

  @IsTest
  static void shouldAskByCloseDate_WhenValidityIsLater() {
    LOBA_OpportunityContext context = proposalDeal(9000, 60);

    LOBA_Pitch pitch = LOBA_Pitch.build(context, null, null, REFERENCE_DAY);

    Assert.isTrue(
      pitch.ask.endsWith(
        'aceitar a proposta até ' +
          formatted(context.closeDate) +
          ', a data de fecho prevista'
      ),
      pitch.ask
    );
  }

  @IsTest
  static void shouldAskForNewVersion_WhenProposalExpired() {
    LOBA_OpportunityContext context = proposalDeal(9000, -8);
    context.decisionMaker.preferredChannel = 'Presencial';

    LOBA_Pitch pitch = LOBA_Pitch.build(context, null, null, REFERENCE_DAY);

    Assert.isTrue(
      pitch.ask.startsWith('numa visita com ' + DECISION_MAKER),
      'In person: ' + pitch.ask
    );
    Assert.isTrue(
      pitch.ask.contains(': aceitar a nova versão da proposta até '),
      pitch.ask
    );
    Assert.areEqual(
      new List<String>{
        'a proposta expirou a ' +
        formatted(REFERENCE_DAY.addDays(-8)) +
        ': prepara uma nova versão antes de falar com o cliente'
      },
      pitch.preparation,
      'Renew first'
    );
  }

  @IsTest
  static void shouldAskToPresentIt_WhenTheProposalIsNotSentYet() {
    LOBA_OpportunityContext context = proposalDeal(9000, 10);
    context.proposal.statusValue = 'Draft';
    context.proposal.status = 'Rascunho';

    LOBA_Pitch pitch = LOBA_Pitch.build(context, null, null, REFERENCE_DAY);

    Assert.isTrue(
      pitch.ask.endsWith(
        ': apresentar a proposta e pedir a decisão até ' +
          formatted(context.closeDate) +
          ', a data de fecho prevista'
      ),
      pitch.ask
    );
    Assert.areEqual(
      new List<String>{
        'a proposta ainda não foi enviada ao cliente (rascunho): valida-a no Quotation Manager antes de a apresentar'
      },
      pitch.preparation,
      'Validate first'
    );
    context.proposal.statusValue = 'In Review';
    context.proposal.status = 'Em aprovação';
    Assert.areEqual(
      new List<String>{
        'a proposta ainda não foi enviada ao cliente (em aprovação): espera pela aprovação do teu gestor antes de a apresentar'
      },
      LOBA_Pitch.build(context, null, null, REFERENCE_DAY).preparation,
      'Wait for the approval'
    );
  }

  @IsTest
  static void shouldNotCallItExpired_WhenAnApprovedProposalIsNotSent() {
    LOBA_OpportunityContext context = proposalDeal(9000, -8);
    context.proposal.statusValue = 'Approved';
    context.proposal.status = 'Aprovada';

    LOBA_Pitch pitch = LOBA_Pitch.build(context, null, null, REFERENCE_DAY);

    Assert.isTrue(pitch.ask.contains(': apresentar a proposta '), pitch.ask);
    Assert.isFalse(pitch.ask.contains('nova versão'), pitch.ask);
    Assert.areEqual(
      new List<String>{
        'a proposta ainda não foi enviada ao cliente (aprovada): apresenta-a e regista a entrega no Quotation Manager'
      },
      pitch.preparation,
      'Present it'
    );
  }

  @IsTest
  static void shouldCloseTerms_InNegotiation() {
    LOBA_OpportunityContext context = proposalDeal(9000, 10);
    context.stage = LOBA_Pitch.STAGE_NEGOTIATION;

    LOBA_Pitch pitch = LOBA_Pitch.build(context, null, null, REFERENCE_DAY);

    Assert.isTrue(
      pitch.ask.contains(': fechar os termos e aceitar a proposta até '),
      pitch.ask
    );
  }

  @IsTest
  static void shouldAskForNextStep_BeforeProposal() {
    LOBA_OpportunityContext project = deal(
      RT_PROJECT,
      LOBA_Pitch.STAGE_QUALIFICATION
    );
    LOBA_OpportunityContext replacement = deal(
      RT_REPLACEMENT,
      LOBA_Pitch.STAGE_QUALIFICATION
    );
    LOBA_OpportunityContext survey = deal(RT_PROJECT, LOBA_Pitch.STAGE_SURVEY);

    Assert.isTrue(
      askOf(project).endsWith(': marcar o levantamento técnico da cozinha'),
      askOf(project)
    );
    Assert.isTrue(
      askOf(replacement)
        .endsWith(
          ': confirmar o equipamento a substituir e o prazo para receber a proposta'
        ),
      askOf(replacement)
    );
    Assert.isTrue(
      askOf(survey)
        .endsWith(
          ': validar as necessidades e marcar a apresentação da proposta'
        ),
      askOf(survey)
    );
  }

  @IsTest
  static void shouldRenewByContractEnd_InRenewal() {
    LOBA_OpportunityContext context = deal(
      RT_CONTRACT,
      LOBA_Pitch.STAGE_RENEWAL
    );
    context.currentContractEnd = REFERENCE_DAY.addDays(45);

    Assert.isTrue(
      askOf(context)
        .endsWith(
          ': renovar o contrato até ' +
            formatted(REFERENCE_DAY.addDays(45)) +
            ', o fim do contrato atual'
        ),
      askOf(context)
    );
  }

  @IsTest
  static void shouldListWhatToFix_WhenFactsAreMissing() {
    LOBA_OpportunityContext context = deal(
      RT_REPLACEMENT,
      LOBA_Pitch.STAGE_PROPOSAL
    );
    context.decisionMaker = null;
    context.closeDate = REFERENCE_DAY.addDays(-5);
    context.closeDatePassed = true;
    context.lastEmailsUnopened = true;

    LOBA_Pitch pitch = LOBA_Pitch.build(context, null, null, REFERENCE_DAY);

    Assert.areEqual(
      'numa chamada com quem decide: aceitar a nova versão da proposta e combinar a data da decisão',
      pitch.ask,
      'Ask'
    );
    Assert.areEqual(
      new List<String>{
        'não há proposta registada: prepara-a antes',
        'não há decisor registado: descobre quem decide',
        'a data de fecho (' +
        formatted(REFERENCE_DAY.addDays(-5)) +
        ') já passou: atualiza-a',
        'os 2 últimos emails ao decisor estão por abrir: fala com ele de viva voz'
      },
      pitch.preparation,
      'Before calling'
    );
  }

  @IsTest
  static void shouldGiveNoPitch_WhenClosed() {
    LOBA_OpportunityContext context = deal(RT_REPLACEMENT, 'Ganha');
    context.isClosed = true;

    LOBA_Pitch pitch = LOBA_Pitch.build(context, null, null, REFERENCE_DAY);

    Assert.areEqual(LOBA_Pitch.CLOSED_TEXT, pitch.text(), 'No pitch');
  }

  @IsTest
  static void shouldWriteOneLabelledLinePerItem() {
    LOBA_OpportunityContext context = proposalDeal(9000, 10);
    context.clientBudget = 9000;
    context.currentCompetitor = 'Frio Teste';

    String text = LOBA_Pitch.build(context, null, null, REFERENCE_DAY).text();

    Assert.areEqual(
      String.join(
        new List<String>{
          'PITCH (fase Proposta)',
          'ARGUMENTO 1: a proposta (9 000 €) está dentro do orçamento indicado (9 000 €) — porque é o que pediram, no valor que definiram',
          'OBJEÇÃO 1: já trabalham com Frio Teste',
          'PEDIDO numa chamada com ' +
          DECISION_MAKER +
          ', Diretor de F&B: aceitar a proposta até ' +
          formatted(REFERENCE_DAY.addDays(10)) +
          ', a validade da proposta'
        },
        '\n'
      ),
      text,
      'Text'
    );
  }

  @IsTest
  static void shouldSayWhenNothingStands() {
    LOBA_OpportunityContext context = proposalDeal(9000, 10);

    String text = LOBA_Pitch.build(context, null, null, REFERENCE_DAY).text();

    Assert.isTrue(
      text.contains('\nARGUMENTOS nenhum facto forte nesta oportunidade\n'),
      text
    );
    Assert.isTrue(
      text.contains('\nOBJEÇÕES nenhuma prevista nos factos\n'),
      text
    );
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  /** A replacement in Proposta closing in 30 days, with a decision-maker on the phone and a presented proposal. */
  private static LOBA_OpportunityContext proposalDeal(
    Decimal total,
    Integer daysToExpiry
  ) {
    LOBA_OpportunityContext context = deal(
      RT_REPLACEMENT,
      LOBA_Pitch.STAGE_PROPOSAL
    );
    context.amount = total;
    LOBA_OpportunityContext.Proposal proposal = new LOBA_OpportunityContext.Proposal();
    proposal.quoteNumber = '00000001';
    proposal.status = 'Apresentada';
    proposal.statusValue = 'Presented';
    proposal.total = total;
    proposal.expirationDate = REFERENCE_DAY.addDays(daysToExpiry);
    proposal.daysToExpiry = daysToExpiry;
    proposal.synced = true;
    context.proposal = proposal;
    return context;
  }

  private static LOBA_OpportunityContext deal(
    String recordTypeName,
    String stage
  ) {
    LOBA_OpportunityContext context = new LOBA_OpportunityContext();
    context.name = 'Teste';
    context.recordTypeName = recordTypeName;
    context.stage = stage;
    context.closeDate = REFERENCE_DAY.addDays(30);
    context.daysToClose = 30;
    LOBA_OpportunityContext.Person person = new LOBA_OpportunityContext.Person();
    person.name = DECISION_MAKER;
    person.title = 'Diretor de F&B';
    person.preferredChannel = 'Telefone';
    context.decisionMaker = person;
    return context;
  }

  private static LOBA_OpportunityContext.Purchase sameFamilyPurchase() {
    LOBA_OpportunityContext.Purchase purchase = new LOBA_OpportunityContext.Purchase();
    purchase.closeDate = Date.newInstance(2026, 3, 12);
    purchase.families = new List<String>{ 'Confeção' };
    purchase.sameFamily = true;
    return purchase;
  }

  private static String askOf(LOBA_OpportunityContext context) {
    return LOBA_Pitch.build(context, null, null, REFERENCE_DAY).ask;
  }

  private static String formatted(Date day) {
    return LOBA_OpportunityContextFormatter.formatDate(day);
  }
}
