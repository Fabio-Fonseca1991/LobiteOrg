/**
 * Tests for LOBA_PR_OpportunityContextFormatter on hand-built contexts (no data needed).
 * Clone of LOBA_OpportunityContextFormatterTest (Quotation Manager v28), 2026-11-18.
 */
@IsTest
private class LOBA_PR_OpportunityContextFormatterTest {
  // ─── Number and date formats ─────────────────────────────────────────

  @IsTest
  static void shouldGroupThousandsWithSpaces_WhenFormattingMoney() {
    Assert.areEqual(
      '1 234 568 €',
      LOBA_PR_OpportunityContextFormatter.formatMoney(1234567.5),
      'Rounded, spaced, euro sign'
    );
  }

  @IsTest
  static void shouldKeepSmallAmounts_WhenUnderOneThousand() {
    Assert.areEqual(
      '590 €',
      LOBA_PR_OpportunityContextFormatter.formatMoney(590),
      'No separator under 1 000'
    );
  }

  @IsTest
  static void shouldReturnNull_WhenMoneyIsNull() {
    Assert.isNull(
      LOBA_PR_OpportunityContextFormatter.formatMoney(null),
      'Null stays null'
    );
  }

  @IsTest
  static void shouldFormatDateAsDayMonthYear() {
    Assert.areEqual(
      '01/03/2027',
      LOBA_PR_OpportunityContextFormatter.formatDate(
        Date.newInstance(2027, 3, 1)
      ),
      'dd/MM/yyyy'
    );
  }

  @IsTest
  static void shouldThrow_WhenContextIsNull() {
    try {
      LOBA_PR_OpportunityContextFormatter.format(null);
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
    LOBA_PR_OpportunityContext context = baseContext();
    context.closeDate = Date.today().addDays(-5);
    context.daysToClose = -5;
    context.closeDatePassed = true;

    Assert.isTrue(
      LOBA_PR_OpportunityContextFormatter.format(context)
        .contains('(ultrapassado há 5 dias)'),
      'Late'
    );
  }

  @IsTest
  static void shouldSayToday_WhenClosingToday() {
    LOBA_PR_OpportunityContext context = baseContext();
    context.closeDate = Date.today();
    context.daysToClose = 0;

    Assert.isTrue(
      LOBA_PR_OpportunityContextFormatter.format(context).contains('(hoje)'),
      'Closes today'
    );
  }

  @IsTest
  static void shouldSayDaysAgo_WhenAlreadyClosed() {
    LOBA_PR_OpportunityContext context = baseContext();
    context.isClosed = true;
    context.closeDate = Date.today().addDays(-1);
    context.daysToClose = -1;

    Assert.isTrue(
      LOBA_PR_OpportunityContextFormatter.format(context)
        .contains('(há 1 dia)'),
      'Closed yesterday'
    );
  }

  // ─── Emails ──────────────────────────────────────────────────────────

  @IsTest
  static void shouldSayOneOfTwoUnopened_WhenOnlyOneEmailOpened() {
    LOBA_PR_OpportunityContext context = contextWithEmails(
      new List<Date>{
        Date.newInstance(2026, 10, 2),
        Date.newInstance(2026, 9, 22)
      },
      1
    );

    Assert.isTrue(
      LOBA_PR_OpportunityContextFormatter.format(context)
        .contains('1 dos 2 últimos emails por abrir (22/09 e 02/10)'),
      'Oldest date first'
    );
  }

  @IsTest
  static void shouldSayBothOpened_WhenNoEmailUnopened() {
    LOBA_PR_OpportunityContext context = contextWithEmails(
      new List<Date>{
        Date.newInstance(2026, 10, 2),
        Date.newInstance(2026, 9, 22)
      },
      0
    );

    Assert.isTrue(
      LOBA_PR_OpportunityContextFormatter.format(context)
        .contains('2 últimos emails abertos'),
      'Both opened'
    );
  }

  @IsTest
  static void shouldSayLastEmailUnopened_WhenOnlyOneEmail() {
    LOBA_PR_OpportunityContext context = contextWithEmails(
      new List<Date>{ Date.newInstance(2026, 10, 2) },
      1
    );

    Assert.isTrue(
      LOBA_PR_OpportunityContextFormatter.format(context)
        .contains('último email por abrir (02/10)'),
      'One email'
    );
  }

  // ─── Details, purchases, similar deals ───────────────────────────────

  @IsTest
  static void shouldDescribeProject_WhenProjectFieldsAreSet() {
    LOBA_PR_OpportunityContext context = baseContext();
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
      LOBA_PR_OpportunityContextFormatter.format(context)
        .contains(
          'Abertura 01/03/2027 · energia elétrica · 220 refeições/dia · serviço: À la carte, Banquetes e eventos · 60 kW disponíveis · cozinha com 48,5 m²'
        ),
      'Project line'
    );
  }

  @IsTest
  static void shouldDescribeContract_WhenContractFieldsAreSet() {
    LOBA_PR_OpportunityContext context = baseContext();
    context.contractType = 'Assistência técnica';
    context.currentContractEnd = Date.newInstance(2026, 11, 30);

    Assert.isTrue(
      LOBA_PR_OpportunityContextFormatter.format(context)
        .contains('Assistência técnica · contrato atual acaba a 30/11/2026'),
      'Contract line'
    );
  }

  @IsTest
  static void shouldNameDealCompetitor_WhenDifferentFromCurrentOne() {
    LOBA_PR_OpportunityContext context = baseContext();
    context.contractType = 'Assistência técnica';
    context.competitor = 'Concorrente B';
    context.currentCompetitor = 'Concorrente A';

    Assert.isTrue(
      LOBA_PR_OpportunityContextFormatter.format(context)
        .contains('Assistência técnica · concorrente Concorrente B'),
      'The deal competitor is named when it differs'
    );
  }

  @IsTest
  static void shouldNotRepeatCompetitor_WhenSameAsCurrentOne() {
    LOBA_PR_OpportunityContext context = baseContext();
    context.contractType = 'Assistência técnica';
    context.competitor = 'Concorrente A';
    context.currentCompetitor = 'Concorrente A';

    Assert.isFalse(
      LOBA_PR_OpportunityContextFormatter.format(context)
        .contains('· concorrente Concorrente A'),
      'The same competitor is not repeated on the details line'
    );
  }

  @IsTest
  static void shouldCountPurchasesNotShown_WhenMoreThanShown() {
    LOBA_PR_OpportunityContext context = baseContext();
    LOBA_PR_OpportunityContext.Purchase purchase = new LOBA_PR_OpportunityContext.Purchase();
    purchase.closeDate = Date.newInstance(2026, 9, 20);
    purchase.recordTypeLabel = 'Contrato';
    purchase.amount = 2934;
    context.purchases.add(purchase);
    context.purchaseCount = 3;

    Assert.isTrue(
      LOBA_PR_OpportunityContextFormatter.format(context)
        .contains(
          'COMPRAS 12 meses: 3 ganhas: 20/09/2026 Contrato 2 934 €; e mais 2'
        ),
      'Purchases line'
    );
  }

  @IsTest
  static void shouldSayNoneClosed_WhenNoSimilarDeals() {
    Assert.isTrue(
      LOBA_PR_OpportunityContextFormatter.format(baseContext())
        .contains('SEMELHANTES Contrato em Hotel, 12 meses: nenhuma fechada'),
      'No similar deals'
    );
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static LOBA_PR_OpportunityContext baseContext() {
    LOBA_PR_OpportunityContext context = new LOBA_PR_OpportunityContext();
    context.name = 'Oportunidade de teste';
    context.recordTypeLabel = 'Contrato';
    context.stage = 'Renovação';
    context.similarDeals = new LOBA_PR_OpportunityContext.SimilarDeals();
    context.similarDeals.scope = 'Contrato em Hotel';
    return context;
  }

  private static LOBA_PR_OpportunityContext contextWithEmails(
    List<Date> newestFirst,
    Integer unopened
  ) {
    LOBA_PR_OpportunityContext context = baseContext();
    context.decisionMaker = new LOBA_PR_OpportunityContext.Person();
    context.decisionMaker.name = 'Ana Teste';
    context.lastEmailDates = newestFirst;
    context.unopenedEmails = unopened;
    return context;
  }
}
