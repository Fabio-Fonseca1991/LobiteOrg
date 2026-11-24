/**
 * Tests for the agent action "LOBA Listar oportunidades" on the showcase records (5 open deals owned by the
 * test user: Quotation 75 000 €, Role-play 63 250 €, Comercial 45 000 €, Controlo 12 050 €, Vazia without amount).
 */
@IsTest
private class LOBA_ListarOportunidadesTest {
  private static final Integer OPEN_SHOWCASES = 5;

  @TestSetup
  static void setup() {
    LOBA_TestDataFactory.createShowcases();
  }

  @IsTest
  static void shouldListAllByProbability_WhenNothingIsSaid() {
    LOBA_RiskRules.recordsOverride = LOBA_RiskTestData.riskRules();

    Test.startTest();
    LOBA_ListarOportunidades.Response response = listDeals(null, null, null);
    Test.stopTest();

    Assert.isTrue(response.sucesso, 'Listed: ' + response.erro);
    Assert.areEqual(OPEN_SHOWCASES, response.total, 'Every open deal');
    List<String> lines = response.lista.split('\n');
    Assert.areEqual(
      OPEN_SHOWCASES + ' oportunidades abertas, por probabilidade:',
      lines[0],
      'Header'
    );
    Integer previous = 100;
    for (Integer i = 1; i <= OPEN_SHOWCASES; i++) {
      Integer percent = Integer.valueOf(
        lines[i].substringBetween('prob. ', ' %')
      );
      Assert.isTrue(
        percent <= previous,
        'Highest probability first: ' + response.lista
      );
      previous = percent;
    }
    Assert.isTrue(
      lines[lines.size() - 1]
        .startsWith('Valor total 195 300 €; previsão ponderada'),
      response.lista
    );
  }

  /** The agent added the lines up itself and got a stage's total wrong: the list gives each stage's count and total. */
  @IsTest
  static void shouldCountAndTotalEachStage_OfTheWholeList() {
    LOBA_RiskRules.recordsOverride = LOBA_RiskTestData.riskRules();
    Map<String, AggregateResult> expected = new Map<String, AggregateResult>();
    for (AggregateResult stage : [
      SELECT StageName fase, COUNT(Id) n, SUM(Amount) total
      FROM Opportunity
      WHERE IsClosed = FALSE
      GROUP BY StageName
    ]) {
      expected.put((String) stage.get('fase'), stage);
    }

    Test.startTest();
    LOBA_ListarOportunidades.Response response = listDeals(null, null, 1);
    Test.stopTest();

    List<String> lines = response.lista.split('\n');
    String byStage = lines[lines.size() - 2];
    Assert.isTrue(byStage.startsWith('Por fase: '), response.lista);
    List<String> parts = byStage.removeStart('Por fase: ').split('; ');
    Assert.areEqual(expected.size(), parts.size(), 'One per stage: ' + byStage);
    for (String stage : expected.keySet()) {
      String part =
        stage +
        ' ' +
        expected.get(stage).get('n') +
        ' · ' +
        LOBA_OpportunityContextFormatter.formatMoney(
          (Decimal) expected.get(stage).get('total') ?? 0
        );
      Assert.isTrue(parts.contains(part), part + ' in: ' + byStage);
    }
  }

  @IsTest
  static void shouldPutBiggestFirst_WhenOrderedByAmount() {
    LOBA_ListarOportunidades.Response response = listDeals(null, 'valor', null);

    Assert.isTrue(
      response.lista.split('\n')[1]
        .startsWith('1. ' + LOBA_TestDataFactory.OPP_QUOTATION + ' · '),
      response.lista
    );
  }

  @IsTest
  static void shouldPutNearestFirst_WhenOrderedByCloseDate() {
    LOBA_ListarOportunidades.Response response = listDeals(
      'todas',
      'data de fecho',
      null
    );

    Assert.isTrue(
      response.lista.split('\n')[1]
        .startsWith('1. ' + LOBA_TestDataFactory.OPP_CONTROLO + ' · '),
      response.lista
    );
  }

  @IsTest
  static void shouldPutNearestFirst_WhenAskedForTheMostUrgent() {
    LOBA_ListarOportunidades.Response response = listDeals(
      'todas',
      'urgência',
      null
    );

    Assert.isNull(response.erro, 'Urgency is an order: ' + response.erro);
    Assert.isTrue(
      response.lista.split('\n')[1]
        .startsWith('1. ' + LOBA_TestDataFactory.OPP_CONTROLO + ' · '),
      response.lista
    );
  }

  @IsTest
  static void shouldKeepDealsClosingThisQuarter_WhenAskedForTheQuarter() {
    Date quarterEnd = LOBA_ListarOportunidades.periodEnd(
      LOBA_ListarOportunidades.PERIOD_QUARTER,
      Date.today()
    );
    Integer expected = [
      SELECT COUNT()
      FROM Opportunity
      WHERE
        IsClosed = FALSE
        AND OwnerId = :UserInfo.getUserId()
        AND CloseDate <= :quarterEnd
    ];

    LOBA_ListarOportunidades.Response response = listDeals(
      'este trimestre',
      null,
      null
    );

    Assert.isTrue(response.sucesso, 'Listed: ' + response.erro);
    Assert.areEqual(
      expected,
      response.total,
      'Only deals closing by ' + quarterEnd
    );
  }

  @IsTest
  static void shouldEndPeriodsOnSundayMonthEndAndQuarterEnd() {
    Date friday = Date.newInstance(2026, 10, 16);

    Assert.areEqual(
      Date.newInstance(2026, 10, 18),
      LOBA_ListarOportunidades.periodEnd('semana', friday),
      'Week'
    );
    Assert.areEqual(
      Date.newInstance(2026, 10, 31),
      LOBA_ListarOportunidades.periodEnd('mes', friday),
      'Month'
    );
    Assert.areEqual(
      Date.newInstance(2026, 12, 31),
      LOBA_ListarOportunidades.periodEnd('trimestre', friday),
      'Quarter'
    );
    Assert.isNull(LOBA_ListarOportunidades.periodEnd('todas', friday), 'All');
  }

  @IsTest
  static void shouldStartNextPeriods_TheDayAfterTheCurrentOnesEnd() {
    Date friday = Date.newInstance(2026, 10, 16);
    Map<String, List<Date>> expected = new Map<String, List<Date>>{
      LOBA_ListarOportunidades.PERIOD_NEXT_WEEK => new List<Date>{
        Date.newInstance(2026, 10, 19),
        Date.newInstance(2026, 10, 25)
      },
      LOBA_ListarOportunidades.PERIOD_NEXT_MONTH => new List<Date>{
        Date.newInstance(2026, 11, 1),
        Date.newInstance(2026, 11, 30)
      },
      LOBA_ListarOportunidades.PERIOD_NEXT_QUARTER => new List<Date>{
        Date.newInstance(2027, 1, 1),
        Date.newInstance(2027, 3, 31)
      }
    };
    for (String period : expected.keySet()) {
      Assert.areEqual(
        expected.get(period)[0],
        LOBA_ListarOportunidades.periodStart(period, friday),
        period + ' start'
      );
      Assert.areEqual(
        expected.get(period)[1],
        LOBA_ListarOportunidades.periodEnd(period, friday),
        period + ' end'
      );
    }
    Assert.isNull(
      LOBA_ListarOportunidades.periodStart('mes', friday),
      'This month has no start: it includes the overdue deals'
    );
  }

  @IsTest
  static void shouldKeepOnlyDealsClosingNextMonth_WhenAskedForNextMonth() {
    String nextMonth = LOBA_ListarOportunidades.PERIOD_NEXT_MONTH;
    Date first = LOBA_ListarOportunidades.periodStart(nextMonth, Date.today());
    Date last = LOBA_ListarOportunidades.periodEnd(nextMonth, Date.today());
    Integer expected = [
      SELECT COUNT()
      FROM Opportunity
      WHERE
        IsClosed = FALSE
        AND OwnerId = :UserInfo.getUserId()
        AND CloseDate >= :first
        AND CloseDate <= :last
    ];

    LOBA_ListarOportunidades.Response response = listDeals(
      'próximo mês',
      null,
      null
    );

    Assert.isTrue(response.sucesso, 'Listed: ' + response.erro);
    Assert.areEqual(
      expected,
      response.total,
      'Only deals closing from ' + first + ' to ' + last
    );
    Assert.isTrue(response.lista.contains('(próximo mês)'), response.lista);
  }

  @IsTest
  static void shouldCutTheList_WhenLimitIsGiven() {
    LOBA_ListarOportunidades.Response response = listDeals(null, null, 2);

    List<String> lines = response.lista.split('\n');
    Assert.areEqual(
      6,
      lines.size(),
      'Header, 2 deals, the rest, the stages, totals: ' + response.lista
    );
    Assert.areEqual('… e mais 3', lines[3], 'Says how many are left out');
    Assert.areEqual(2, response.registos.size(), 'A card per deal shown');
  }

  @IsTest
  static void shouldGiveCards_ForTheFirstFiveDealsInListOrder() {
    LOBA_ListarOportunidades.Response response = listDeals(null, 'valor', null);

    Assert.areEqual(
      LOBA_Cartoes.MAX_CARDS,
      response.registos.size(),
      'Five cards'
    );
    Assert.areEqual(
      LOBA_TestDataFactory.OPP_QUOTATION,
      response.registos[0].Name,
      'Biggest deal first, as in the list'
    );
    Assert.isNotNull(response.registos[0].Id, 'The card opens the record');
  }

  @IsTest
  static void shouldGiveNoCards_WhenTheListIsAskedInText() {
    // The rep asked for the risk: the list comes as text only, so the agent writes every line.
    LOBA_ListarOportunidades.Request request = new LOBA_ListarOportunidades.Request();
    request.ordenar = 'risco';
    request.cartoes = false;

    LOBA_ListarOportunidades.Response response = LOBA_ListarOportunidades.listar(
      new List<LOBA_ListarOportunidades.Request>{ request }
    )[0];

    Assert.isTrue(response.sucesso, 'Listed: ' + response.erro);
    Assert.isTrue(response.registos.isEmpty(), 'No cards');
    Assert.areEqual(
      response.total + 3,
      response.lista.split('\n').size(),
      'Header, every deal, the stages and the totals: ' + response.lista
    );
  }

  @IsTest
  static void shouldExplain_WhenPeriodIsUnknown() {
    LOBA_ListarOportunidades.Response response = listDeals(
      'década',
      null,
      null
    );

    Assert.isFalse(response.sucesso, 'Refused');
    Assert.isTrue(
      response.erro.startsWith('Período desconhecido: década.'),
      response.erro
    );
  }

  @IsTest
  static void shouldSayNone_WhenRepOwnsNoDeals() {
    User rep = LOBA_TestDataFactory.createUser(
      'Minimum Access - Salesforce',
      'LOBA_Agentes_Vendas'
    );
    LOBA_ListarOportunidades.Response response;

    System.runAs(rep) {
      response = listDeals(null, null, null);
    }

    Assert.isTrue(response.sucesso, 'Listed: ' + response.erro);
    Assert.areEqual(0, response.total, 'No deals');
    Assert.areEqual('Nenhuma oportunidade aberta.', response.lista, 'Message');
  }

  @IsTest
  static void shouldListTheTeamsDeals_WithTheirOwner_ForAnAdministrator() {
    // As Fábio: System Administrator with the agents' permission set (its field access on the LOBA fields).
    User admin = LOBA_TestDataFactory.createUser(
      'System Administrator',
      'LOBA_Agentes_Vendas'
    );
    String owner = [
      SELECT Owner.Name
      FROM Opportunity
      WHERE Name = :LOBA_TestDataFactory.OPP_QUOTATION
    ]
    .Owner.Name;
    LOBA_ListarOportunidades.Response response;

    System.runAs(admin) {
      response = listDeals(null, 'valor', null);
    }

    Assert.areEqual(
      OPEN_SHOWCASES,
      response.total,
      'Every rep\'s open deal: ' + response.erro
    );
    List<String> lines = response.lista.split('\n');
    Assert.areEqual(
      OPEN_SHOWCASES + ' oportunidades abertas da equipa, por valor:',
      lines[0],
      'Header'
    );
    Assert.isTrue(
      lines[1]
        .startsWith(
          '1. ' + LOBA_TestDataFactory.OPP_QUOTATION + ' · ' + owner + ' · '
        ),
      'The owner after the deal: ' + response.lista
    );
  }

  private static LOBA_ListarOportunidades.Response listDeals(
    String period,
    String order,
    Integer maxLines
  ) {
    LOBA_ListarOportunidades.Request request = new LOBA_ListarOportunidades.Request();
    request.periodo = period;
    request.ordenar = order;
    request.limite = maxLines;
    return LOBA_ListarOportunidades.listar(
      new List<LOBA_ListarOportunidades.Request>{ request }
    )[0];
  }
}
