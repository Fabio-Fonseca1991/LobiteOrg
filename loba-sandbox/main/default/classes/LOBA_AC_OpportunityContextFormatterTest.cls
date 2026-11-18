/**
 * Tests for LOBA_AC_OpportunityContextFormatter on hand-built contexts (no data needed).
 */
@IsTest
private class LOBA_AC_OpportunityContextFormatterTest {
  // ─── Number and date formats ─────────────────────────────────────────

  @IsTest
  static void shouldGroupThousandsWithSpaces_WhenFormattingMoney() {
    Assert.areEqual(
      '1 234 568 €',
      LOBA_AC_OpportunityContextFormatter.formatMoney(1234567.5),
      'Rounded, spaced, euro sign'
    );
  }

  @IsTest
  static void shouldKeepSmallAmounts_WhenUnderOneThousand() {
    Assert.areEqual(
      '590 €',
      LOBA_AC_OpportunityContextFormatter.formatMoney(590),
      'No separator under 1 000'
    );
  }

  @IsTest
  static void shouldReturnNull_WhenMoneyIsNull() {
    Assert.isNull(
      LOBA_AC_OpportunityContextFormatter.formatMoney(null),
      'Null stays null'
    );
  }

  @IsTest
  static void shouldFormatDateAsDayMonthYear() {
    Assert.areEqual(
      '01/03/2027',
      LOBA_AC_OpportunityContextFormatter.formatDate(
        Date.newInstance(2027, 3, 1)
      ),
      'dd/MM/yyyy'
    );
  }

  @IsTest
  static void shouldThrow_WhenContextIsNull() {
    try {
      LOBA_AC_OpportunityContextFormatter.format(null);
      Assert.fail('Expected an IllegalArgumentException');
    } catch (IllegalArgumentException e) {
      Assert.isTrue(
        e.getMessage().contains('Contexto'),
        'Message names the missing context'
      );
    }
  }

  // ─── Close date ──────────────────────────────────────────────────────

  @IsTest
  static void shouldSayCloseDatePassed_WhenOpenAndLate() {
    LOBA_AC_OpportunityContext context = baseContext();
    context.closeDate = Date.today().addDays(-5);
    context.daysToClose = -5;
    context.closeDatePassed = true;

    Assert.isTrue(
      LOBA_AC_OpportunityContextFormatter.format(context)
        .contains('(ultrapassado há 5 dias)'),
      'Late'
    );
  }

  @IsTest
  static void shouldSayToday_WhenClosingToday() {
    LOBA_AC_OpportunityContext context = baseContext();
    context.closeDate = Date.today();
    context.daysToClose = 0;

    Assert.isTrue(
      LOBA_AC_OpportunityContextFormatter.format(context).contains('(hoje)'),
      'Closes today'
    );
  }

  @IsTest
  static void shouldSayDaysAgo_WhenAlreadyClosed() {
    LOBA_AC_OpportunityContext context = baseContext();
    context.isClosed = true;
    context.closeDate = Date.today().addDays(-1);
    context.daysToClose = -1;

    Assert.isTrue(
      LOBA_AC_OpportunityContextFormatter.format(context)
        .contains('(há 1 dia)'),
      'Closed yesterday'
    );
  }

  // ─── Emails ──────────────────────────────────────────────────────────

  @IsTest
  static void shouldSayOneOfTwoUnopened_WhenOnlyOneEmailOpened() {
    LOBA_AC_OpportunityContext context = contextWithEmails(
      new List<Date>{
        Date.newInstance(2026, 10, 2),
        Date.newInstance(2026, 9, 22)
      },
      1
    );

    Assert.isTrue(
      LOBA_AC_OpportunityContextFormatter.format(context)
        .contains('1 dos 2 últimos emails por abrir (22/09 e 02/10)'),
      'Oldest date first'
    );
  }

  @IsTest
  static void shouldSayBothOpened_WhenNoEmailUnopened() {
    LOBA_AC_OpportunityContext context = contextWithEmails(
      new List<Date>{
        Date.newInstance(2026, 10, 2),
        Date.newInstance(2026, 9, 22)
      },
      0
    );

    Assert.isTrue(
      LOBA_AC_OpportunityContextFormatter.format(context)
        .contains('2 últimos emails abertos'),
      'Both opened'
    );
  }

  @IsTest
  static void shouldSayLastEmailUnopened_WhenOnlyOneEmail() {
    LOBA_AC_OpportunityContext context = contextWithEmails(
      new List<Date>{ Date.newInstance(2026, 10, 2) },
      1
    );

    Assert.isTrue(
      LOBA_AC_OpportunityContextFormatter.format(context)
        .contains('último email por abrir (02/10)'),
      'One email'
    );
  }

  // ─── Details, purchases, similar deals ───────────────────────────────

  @IsTest
  static void shouldDescribeProject_WhenProjectFieldsAreSet() {
    LOBA_AC_OpportunityContext context = baseContext();
    context.openingDate = Date.newInstance(2027, 3, 1);
    context.energy = 'Elétrica';
    context.plannedMealsPerDay = 220;
    context.serviceTypes = new List<String>{
      'À la carte',
      'Banquetes e eventos'
    };
    context.availablePowerKw = 60;
    context.kitchenAreaM2 = 48.5;

    Assert.isTrue(
      LOBA_AC_OpportunityContextFormatter.format(context)
        .contains(
          'Abertura 01/03/2027 · energia elétrica · 220 refeições/dia · serviço: À la carte, Banquetes e eventos · 60 kW disponíveis · cozinha com 48,5 m²'
        ),
      'Project line'
    );
  }

  @IsTest
  static void shouldDescribeContract_WhenContractFieldsAreSet() {
    LOBA_AC_OpportunityContext context = baseContext();
    context.contractType = 'Assistência técnica';
    context.currentContractEnd = Date.newInstance(2026, 11, 30);

    Assert.isTrue(
      LOBA_AC_OpportunityContextFormatter.format(context)
        .contains('Assistência técnica · contrato atual acaba a 30/11/2026'),
      'Contract line'
    );
  }

  @IsTest
  static void shouldNameDealCompetitor_WhenDifferentFromCurrentOne() {
    LOBA_AC_OpportunityContext context = baseContext();
    context.contractType = 'Assistência técnica';
    context.competitor = 'Concorrente B';
    context.currentCompetitor = 'Concorrente A';

    Assert.isTrue(
      LOBA_AC_OpportunityContextFormatter.format(context)
        .contains('Assistência técnica · concorrente Concorrente B'),
      'The deal competitor is named when it differs'
    );
  }

  @IsTest
  static void shouldNotRepeatCompetitor_WhenSameAsCurrentOne() {
    LOBA_AC_OpportunityContext context = baseContext();
    context.contractType = 'Assistência técnica';
    context.competitor = 'Concorrente A';
    context.currentCompetitor = 'Concorrente A';

    Assert.isFalse(
      LOBA_AC_OpportunityContextFormatter.format(context)
        .contains('· concorrente Concorrente A'),
      'The same competitor is not repeated on the details line'
    );
  }

  @IsTest
  static void shouldCountPurchasesNotShown_WhenMoreThanShown() {
    LOBA_AC_OpportunityContext context = baseContext();
    LOBA_AC_OpportunityContext.Purchase purchase = new LOBA_AC_OpportunityContext.Purchase();
    purchase.closeDate = Date.newInstance(2026, 9, 20);
    purchase.recordTypeLabel = 'Contrato';
    purchase.amount = 2934;
    context.purchases.add(purchase);
    context.purchaseCount = 3;

    Assert.isTrue(
      LOBA_AC_OpportunityContextFormatter.format(context)
        .contains(
          'COMPRAS 12 meses: 3 ganhas: 20/09/2026 Contrato 2 934 €; e mais 2'
        ),
      'Purchases line'
    );
  }

  @IsTest
  static void shouldSayNoneClosed_WhenNoSimilarDeals() {
    Assert.isTrue(
      LOBA_AC_OpportunityContextFormatter.format(baseContext())
        .contains('SEMELHANTES Contrato em Hotel, 12 meses: nenhuma fechada'),
      'No similar deals'
    );
  }

  // ─── Proposal, account, activity, similar deals ──────────────────────

  @IsTest
  static void shouldDescribeTheProposal_WhenItWasPresented() {
    LOBA_AC_OpportunityContext context = baseContext();
    context.proposal = proposal('Apresentada', 'Presented', -7);
    context.proposalCount = 2;

    Assert.isTrue(
      LOBA_AC_OpportunityContextFormatter.format(context)
        .contains(
          'PROPOSTA nº 00000012 · Apresentada · 45 000 € · enviada a 08/09/2026' +
          ' · válida até 08/10/2026 (expirou há 7 dias) · 2 versões\n'
        ),
      'Number, status, total, sent, validity, versions'
    );
  }

  @IsTest
  static void shouldSayWhenTheProposalExpires_WhileTheClientHasNotAnswered() {
    LOBA_AC_OpportunityContext context = baseContext();
    context.proposal = proposal('Apresentada', 'Presented', 0);
    Assert.isTrue(
      LOBA_AC_OpportunityContextFormatter.format(context)
        .contains('(expira hoje)'),
      'Today'
    );

    context.proposal.daysToExpiry = 1;
    Assert.isTrue(
      LOBA_AC_OpportunityContextFormatter.format(context)
        .contains('(expira daqui a 1 dia)'),
      'Tomorrow'
    );

    context.proposal = proposal('Aceite', 'Accepted', -7);
    Assert.isFalse(
      LOBA_AC_OpportunityContextFormatter.format(context)
        .contains('válida até'),
      'No validity after the client answered'
    );
  }

  @IsTest
  static void shouldSayNotSentAndNotSynced_WhenTheProposalIsADraft() {
    LOBA_AC_OpportunityContext context = baseContext();
    context.proposal = proposal('Rascunho', 'Draft', 20);
    context.proposal.sentDate = null;
    context.proposal.synced = false;
    context.proposalCount = 1;

    Assert.isTrue(
      LOBA_AC_OpportunityContextFormatter.format(context)
        .contains(
          'PROPOSTA nº 00000012 · Rascunho · 45 000 € · ainda não enviada ao cliente' +
          ' · não sincronizada com a oportunidade\n'
        ),
      'A draft has no sent date and no validity'
    );
  }

  @IsTest
  static void shouldDescribeTheAccount_WhenTheDealHasOne() {
    LOBA_AC_OpportunityContext context = baseContext();
    context.accountId = '001000000000001AAA';
    context.accountName = 'Hotel Teste';
    context.accountProfile = 'Hotel 4 estrelas';
    context.accountPotential = 'A';
    context.customerType = 'Customer';
    context.currentCompetitor = 'Concorrente X';
    context.lastOrderDate = Date.newInstance(2026, 5, 2);

    Assert.isTrue(
      LOBA_AC_OpportunityContextFormatter.format(context)
        .contains(
          'CONTA Hotel Teste · Hotel 4 estrelas · Potencial A · Customer' +
          ' · concorrente atual: Concorrente X · última encomenda 02/05/2026\n'
        ),
      'Account line'
    );
    Assert.isTrue(
      LOBA_AC_OpportunityContextFormatter.format(baseContext())
        .contains('CONTA sem conta\n'),
      'No account'
    );
  }

  @IsTest
  static void shouldSayLastActivityAndTimeInStage_WhenTheDealHasThem() {
    LOBA_AC_OpportunityContext context = baseContext();
    context.lastActivityDate = Date.newInstance(2026, 10, 10);
    context.daysSinceLastActivity = 12;
    context.daysInStage = 30;
    context.stageSinceCreation = true;

    Assert.isTrue(
      LOBA_AC_OpportunityContextFormatter.format(context)
        .contains(
          'ATIVIDADE última há 12 dias (10/10/2026) · na fase Renovação há 30 dias (desde a criação)\n'
        ),
      'Activity line'
    );

    context.daysSinceLastActivity = 0;
    context.daysInStage = 1;
    context.stageSinceCreation = false;
    Assert.isTrue(
      LOBA_AC_OpportunityContextFormatter.format(context)
        .contains('ATIVIDADE última hoje · na fase Renovação há 1 dia\n'),
      'Today, one day in the stage'
    );

    context.isClosed = true;
    Assert.isTrue(
      LOBA_AC_OpportunityContextFormatter.format(context)
        .contains('ATIVIDADE última hoje\n'),
      'A closed deal has no time in the stage'
    );
  }

  @IsTest
  static void shouldSumUpSimilarDeals_WhenSomeAreClosed() {
    LOBA_AC_OpportunityContext context = baseContext();
    context.similarDeals.closedCount = 4;
    context.similarDeals.wonCount = 1;
    context.similarDeals.winRatePercent = 25;
    context.similarDeals.averageCycleDays = 41;
    context.similarDeals.lossReasons = new List<String>{ 'Preço', 'Prazo' };

    Assert.isTrue(
      LOBA_AC_OpportunityContextFormatter.format(context)
        .contains(
          'SEMELHANTES Contrato em Hotel, 12 meses: 4 fechadas, 1 ganha (25 %), ciclo médio 41 dias;' +
          ' perdas: Preço, Prazo\n'
        ),
      'Similar deals line'
    );

    context.similarDeals = null;
    Assert.isTrue(
      LOBA_AC_OpportunityContextFormatter.format(context)
        .contains('SEMELHANTES sem dados\n'),
      'No similar deals read'
    );
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static LOBA_AC_OpportunityContext baseContext() {
    LOBA_AC_OpportunityContext context = new LOBA_AC_OpportunityContext();
    context.name = 'Oportunidade de teste';
    context.recordTypeLabel = 'Contrato';
    context.stage = 'Renovação';
    context.similarDeals = new LOBA_AC_OpportunityContext.SimilarDeals();
    context.similarDeals.scope = 'Contrato em Hotel';
    return context;
  }

  private static LOBA_AC_OpportunityContext contextWithEmails(
    List<Date> newestFirst,
    Integer unopened
  ) {
    LOBA_AC_OpportunityContext context = baseContext();
    context.decisionMaker = new LOBA_AC_OpportunityContext.Person();
    context.decisionMaker.name = 'Ana Teste';
    context.lastEmailDates = newestFirst;
    context.unopenedEmails = unopened;
    return context;
  }

  /** A synced proposal of 45 000 €, sent on 8 September 2026 and valid until 8 October. */
  private static LOBA_AC_OpportunityContext.Proposal proposal(
    String status,
    String statusValue,
    Integer daysToExpiry
  ) {
    LOBA_AC_OpportunityContext.Proposal proposal = new LOBA_AC_OpportunityContext.Proposal();
    proposal.quoteNumber = '00000012';
    proposal.status = status;
    proposal.statusValue = statusValue;
    proposal.total = 45000;
    proposal.sentDate = Date.newInstance(2026, 9, 8);
    proposal.expirationDate = Date.newInstance(2026, 10, 8);
    proposal.daysToExpiry = daysToExpiry;
    proposal.synced = true;
    return proposal;
  }
}
