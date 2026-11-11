/**
 * Agent action "LOBA Listar oportunidades" (Passo 6): the rep's open LOBA deals (for a user with View All Data, a
 * System Administrator, the whole team's, each with its owner: Fábio, 2026-10-29) closing by the end of this week,
 * month or quarter (overdue ones included), within next week, month or quarter, or all of them, ordered by
 * probability of success, risk, amount or close date, with the total and the forecast weighted by probability.
 * The first deals shown also come as records, one clickable card each (the first LOBA_Cartoes.MAX_CARDS, as in version
 * 9: 10 cards didn't load in the panel), unless cartoes is false: the agent asks for the list without cards only when
 * the rep asks for it by risk (Fábio, 2026-10-21: the cards are a must everywhere else). Read-only, user mode.
 *
 * @example
 * "Quais são as minhas oportunidades com maior probabilidade de fechar este trimestre?"
 * → periodo "trimestre", ordenar "probabilidade", cartoes true
 * "Dá-me as oportunidades por risco" → ordenar "risco", cartoes false
 */
public with sharing class LOBA_ListarOportunidades {
  public static final String PERIOD_WEEK = 'semana';
  public static final String PERIOD_MONTH = 'mes';
  public static final String PERIOD_QUARTER = 'trimestre';
  public static final String PERIOD_ALL = 'todas';
  public static final String PERIOD_NEXT_WEEK = 'proxima semana';
  public static final String PERIOD_NEXT_MONTH = 'proximo mes';
  public static final String PERIOD_NEXT_QUARTER = 'proximo trimestre';
  public static final String ORDER_PROBABILITY = 'probabilidade';
  public static final String ORDER_RISK = 'risco';
  public static final String ORDER_AMOUNT = 'valor';
  public static final String ORDER_CLOSE = 'fecho';

  @TestVisible
  private static final Integer DEFAULT_LIMIT = 10;
  private static final Integer MAX_LIMIT = 50;
  private static final Map<String, String> PERIOD_TEXT = new Map<String, String>{
    PERIOD_WEEK => 'esta semana',
    PERIOD_MONTH => 'este mês',
    PERIOD_QUARTER => 'este trimestre',
    PERIOD_NEXT_WEEK => 'próxima semana',
    PERIOD_NEXT_MONTH => 'próximo mês',
    PERIOD_NEXT_QUARTER => 'próximo trimestre'
  };
  /** Each next period and the current one it follows. */
  private static final Map<String, String> CURRENT_OF_NEXT = new Map<String, String>{
    PERIOD_NEXT_WEEK => PERIOD_WEEK,
    PERIOD_NEXT_MONTH => PERIOD_MONTH,
    PERIOD_NEXT_QUARTER => PERIOD_QUARTER
  };
  /** 1 January 1900 was a Monday: weekdays are counted from it, whatever the user's locale. */
  private static final Date A_MONDAY = Date.newInstance(1900, 1, 1);

  /**
   * Which deals and in which order.
   */
  public class Request {
    @InvocableVariable(
      label='Período'
      description='semana, mês ou trimestre (este, ou o próximo: próximo mês), ou todas (por omissão todas)'
    )
    public String periodo;
    @InvocableVariable(
      label='Ordenar por'
      description='probabilidade, risco, valor ou fecho (por omissão probabilidade)'
    )
    public String ordenar;
    @InvocableVariable(
      label='Limite'
      description='Quantas oportunidades mostrar (10 por omissão, máximo 50)'
    )
    public Integer limite;
    @InvocableVariable(
      label='Cartões'
      description='Vazio ou verdadeiro para um cartão por oportunidade mostrada; falso para a lista só em texto, sem cartões (quando o comercial a pede por risco)'
    )
    public Boolean cartoes;
  }

  /**
   * The deals, one per line.
   */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(
      label='Lista'
      description='Uma oportunidade por linha: fase, valor, fecho, probabilidade e risco; no fim, quantas e quanto por fase, o total e a previsão ponderada'
    )
    public String lista;
    @InvocableVariable(
      label='Total'
      description='Quantas oportunidades cumprem o período'
    )
    public Integer total;
    @InvocableVariable(
      label='Oportunidades'
      description='As primeiras oportunidades da lista (até 5), que o painel mostra como cartões para as abrir; vazio quando a lista é pedida só em texto'
    )
    public List<Opportunity> registos;
  }

  /**
   * Lists the rep's open deals.
   * @param requests Period, order and limit
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA Listar oportunidades'
    description='Lista as oportunidades abertas do comercial (esta semana, este mês, este trimestre ou todas) por probabilidade de sucesso, risco, valor ou data de fecho, com o total e a previsão ponderada.'
    category='LOBA'
  )
  public static List<Response> listar(List<Request> requests) {
    Date today = Date.today();
    List<Response> responses = new List<Response>();
    List<Row> rows;
    String error;
    try {
      rows = rows(latestEnd(requests, today), today);
    } catch (QueryException e) {
      error = 'Não foi possível ler as oportunidades: ' + e.getMessage();
    } catch (LOBA_OpportunityContextService.ContextException e) {
      error = 'Não foi possível ler as oportunidades: ' + e.getMessage();
    }
    for (Request request : requests) {
      responses.add(respond(request, rows, error, today));
    }
    return responses;
  }

  /**
   * Last close date a period includes (Monday to Sunday weeks, calendar months and quarters).
   * @param period A PERIOD_ value
   * @param today Reference day
   * @return The period's last day; null for PERIOD_ALL
   */
  @TestVisible
  private static Date periodEnd(String period, Date today) {
    if (CURRENT_OF_NEXT.containsKey(period)) {
      String current = CURRENT_OF_NEXT.get(period);
      return periodEnd(current, periodEnd(current, today).addDays(1));
    }
    if (period == PERIOD_WEEK) {
      return today.addDays(6 - Math.mod(A_MONDAY.daysBetween(today), 7));
    }
    if (period == PERIOD_MONTH) {
      return today.toStartOfMonth().addMonths(1).addDays(-1);
    }
    if (period == PERIOD_QUARTER) {
      Integer firstMonth = ((today.month() - 1) / 3) * 3 + 1;
      return Date.newInstance(today.year(), firstMonth, 1)
        .addMonths(3)
        .addDays(-1);
    }
    return null;
  }

  /**
   * First close date a next period includes.
   * @param period A PERIOD_ value
   * @param today Reference day
   * @return The day after this period ends, for a next period; null for the current periods (they include the
   *   overdue deals) and PERIOD_ALL
   */
  @TestVisible
  private static Date periodStart(String period, Date today) {
    String current = CURRENT_OF_NEXT.get(period);
    return current == null ? null : periodEnd(current, today).addDays(1);
  }

  // ─── Input ───────────────────────────────────────────────────────────

  private static String periodOf(String text) {
    String plain = LOBA_Pesquisa.plain(text);
    if (plain == '' || plain.contains('tod')) {
      return PERIOD_ALL;
    }
    Boolean following = plain.contains('proxim') || plain.contains('seguinte');
    if (plain.contains('seman')) {
      return following ? PERIOD_NEXT_WEEK : PERIOD_WEEK;
    }
    if (plain.contains('trimestr')) {
      return following ? PERIOD_NEXT_QUARTER : PERIOD_QUARTER;
    }
    if (plain.contains('mes')) {
      return following ? PERIOD_NEXT_MONTH : PERIOD_MONTH;
    }
    return null;
  }

  private static String orderOf(String text) {
    String plain = LOBA_Pesquisa.plain(text);
    if (plain == '' || plain.contains('prob')) {
      return ORDER_PROBABILITY;
    }
    if (plain.contains('risc')) {
      return ORDER_RISK;
    }
    if (plain.contains('valor') || plain.contains('montante')) {
      return ORDER_AMOUNT;
    }
    if (plain.contains('fech') || plain.contains('data')) {
      return ORDER_CLOSE;
    }
    return null;
  }

  /** The widest period asked for, so one query serves every request. */
  private static Date latestEnd(List<Request> requests, Date today) {
    Date latest = today;
    for (Request request : requests) {
      String period = periodOf(request.periodo);
      if (period == null) {
        continue;
      }
      Date periodEnd = periodEnd(period, today);
      if (periodEnd == null) {
        return null;
      }
      latest = periodEnd > latest ? periodEnd : latest;
    }
    return latest;
  }

  // ─── Rows ────────────────────────────────────────────────────────────

  /** View All Data (an administrator) lists the team's deals; a rep, his own. Who may not read the assignments is a rep. */
  private static Boolean seesTheTeam() {
    try {
      return [
          SELECT COUNT()
          FROM PermissionSetAssignment
          WHERE
            AssigneeId = :UserInfo.getUserId()
            AND PermissionSet.PermissionsViewAllData = TRUE
        ] > 0;
    } catch (System.SecurityException e) {
      return false;
    }
  }

  private static List<Row> rows(Date closeUntil, Date today) {
    Id me = UserInfo.getUserId();
    Map<Id, Opportunity> deals = LOBA_AgentSelector.selectOpenOpportunitiesWithOwner(
      seesTheTeam() ? null : me,
      closeUntil
    );
    Set<Id> ids = deals.keySet();
    List<Row> rows = new List<Row>();
    if (ids.isEmpty()) {
      return rows;
    }
    LOBA_RiskRules rules = LOBA_RiskRules.load();
    Map<String, Decimal> stages = LOBA_Probabilidade.stageProbabilities();
    for (
      LOBA_OpportunityContext context : LOBA_OpportunityContextService.getContexts(
          ids
        )
        .values()
    ) {
      LOBA_RiskScoringService.Result risk = LOBA_RiskScoringService.score(
        context,
        rules
      );
      Row row = new Row(
        context,
        risk,
        LOBA_Probabilidade.estimate(context, risk, stages)
      );
      Opportunity deal = deals.get(context.opportunityId);
      row.owner = deal == null || deal.OwnerId == me ? null : deal.Owner.Name;
      rows.add(row);
    }
    return rows;
  }

  private static Response respond(
    Request request,
    List<Row> allRows,
    String error,
    Date today
  ) {
    Response response = new Response();
    response.sucesso = false;
    String period = periodOf(request.periodo);
    String order = orderOf(request.ordenar);
    if (error != null) {
      response.erro = error;
    } else if (period == null) {
      response.erro =
        'Período desconhecido: ' +
        request.periodo +
        '. Usa semana, mês ou trimestre (este ou o próximo), ou todas.';
    } else if (order == null) {
      response.erro =
        'Ordem desconhecida: ' +
        request.ordenar +
        '. Usa probabilidade, risco, valor ou fecho.';
    } else {
      Date periodStart = periodStart(period, today);
      Date periodEnd = periodEnd(period, today);
      List<Row> rows = new List<Row>();
      for (Row row : allRows) {
        if (
          (periodEnd == null || row.context.closeDate <= periodEnd) &&
          (periodStart == null ||
          row.context.closeDate >= periodStart)
        ) {
          rows.add(row);
        }
      }
      rows.sort(new RowOrder(order));
      response.sucesso = true;
      response.total = rows.size();
      response.lista = text(
        rows,
        period,
        new List<Date>{ periodStart, periodEnd },
        order,
        limitOf(request)
      );
      response.registos = request.cartoes == false
        ? new List<Opportunity>()
        : cards(rows, limitOf(request));
    }
    return response;
  }

  /** The list; bounds = the period's first close date (null for a current period) and its last (null for all). */
  private static String text(
    List<Row> rows,
    String period,
    List<Date> bounds,
    String order,
    Integer maxLines
  ) {
    String until = period == PERIOD_ALL
      ? ''
      : bounds[0] == null
          ? ' a fechar até ' +
            LOBA_OpportunityContextFormatter.formatDate(bounds[1]) +
            ' (' +
            PERIOD_TEXT.get(period) +
            ', incluindo as atrasadas)'
          : ' a fechar entre ' +
            LOBA_OpportunityContextFormatter.formatDate(bounds[0]) +
            ' e ' +
            LOBA_OpportunityContextFormatter.formatDate(bounds[1]) +
            ' (' +
            PERIOD_TEXT.get(period) +
            ')';
    if (rows.isEmpty()) {
      return 'Nenhuma oportunidade aberta' + until + '.';
    }
    Boolean team = false;
    for (Row row : rows) {
      team = team || row.owner != null;
    }
    List<String> lines = new List<String>{
      rows.size() +
      (rows.size() == 1 ? ' oportunidade aberta' : ' oportunidades abertas') +
      (team ? ' da equipa' : '') +
      until +
      ', por ' +
      order +
      ':'
    };
    Decimal total = 0;
    Decimal weighted = 0;
    LOBA_PipelinePorFase stages = new LOBA_PipelinePorFase();
    for (Integer i = 0; i < rows.size(); i++) {
      Row row = rows[i];
      Decimal amount = row.context.amount ?? 0;
      stages.add(row.context.stage, amount);
      total += amount;
      weighted += amount * (row.probability.percent ?? 0) / 100;
      if (i < maxLines) {
        lines.add((i + 1) + '. ' + line(row));
      }
    }
    if (rows.size() > maxLines) {
      lines.add('… e mais ' + (rows.size() - maxLines));
    }
    lines.add(stages.line());
    lines.add(
      'Valor total ' +
        LOBA_OpportunityContextFormatter.formatMoney(total) +
        '; previsão ponderada pela probabilidade ' +
        LOBA_OpportunityContextFormatter.formatMoney(weighted)
    );
    return String.join(lines, '\n');
  }

  /**
   * E.g. "Grande Real … · Proposta · 45 000 € · fecho 20/11/2026 · prob. 45 % · risco Alto 60"; in the team view
   * another rep's deal names its owner after the deal ("Grande Real … · Ricardo Quaresma · Proposta · …").
   */
  private static String line(Row row) {
    LOBA_OpportunityContext context = row.context;
    List<String> parts = new List<String>{ context.name };
    if (row.owner != null) {
      parts.add(row.owner);
    }
    parts.addAll(
      new List<String>{
        context.stage,
        LOBA_OpportunityContextFormatter.formatMoney(context.amount) ??
          'valor sem dados',
        'fecho ' +
        LOBA_OpportunityContextFormatter.formatDate(context.closeDate) +
        (context.closeDatePassed == true ? ' (atrasada)' : ''),
        'prob. ' +
        row.probability.percent +
        ' %',
        'risco ' +
        LOBA_PicklistLabels.labelOf(
          Opportunity.LOBA_Risco_Nivel__c,
          row.risk.level
        ) +
        ' ' +
        row.risk.score
      }
    );
    return String.join(parts, ' · ');
  }

  /** The deals the list shows first, for their cards (the first LOBA_Cartoes.MAX_CARDS, as since version 7). */
  private static List<Opportunity> cards(List<Row> rows, Integer maxLines) {
    List<LOBA_OpportunityContext> shown = new List<LOBA_OpportunityContext>();
    for (Integer i = 0; i < Math.min(maxLines, rows.size()); i++) {
      shown.add(rows[i].context);
    }
    return LOBA_Cartoes.fromContexts(shown);
  }

  private static Integer limitOf(Request request) {
    Integer requested = request.limite;
    if (requested == null || requested < 1) {
      return DEFAULT_LIMIT;
    }
    return Math.min(requested, MAX_LIMIT);
  }

  /**
   * One deal with its risk and probability.
   */
  private class Row {
    LOBA_OpportunityContext context;
    LOBA_RiskScoringService.Result risk;
    LOBA_Probabilidade.Result probability;
    /** The owner's name when the deal isn't the user's (team view); null for his own. */
    String owner;

    Row(
      LOBA_OpportunityContext context,
      LOBA_RiskScoringService.Result risk,
      LOBA_Probabilidade.Result probability
    ) {
      this.context = context;
      this.risk = risk;
      this.probability = probability;
    }
  }

  /**
   * Orders rows by the chosen key (highest probability, risk and amount first; nearest close date first),
   * then by name so the order is always the same.
   */
  private class RowOrder implements Comparator<Row> {
    String order;

    RowOrder(String order) {
      this.order = order;
    }

    /**
     * Compares two rows.
     * @param left One row
     * @param right Another row
     * @return Negative when left comes first
     */
    public Integer compare(Row left, Row right) {
      Integer result;
      if (order == ORDER_RISK) {
        result = (right.risk.score ?? 0) - (left.risk.score ?? 0);
      } else if (order == ORDER_AMOUNT) {
        result = sign((right.context.amount ?? 0) - (left.context.amount ?? 0));
      } else if (order == ORDER_CLOSE) {
        result = right.context.closeDate.daysBetween(left.context.closeDate);
      } else {
        result =
          (right.probability.percent ?? 0) - (left.probability.percent ?? 0);
      }
      return result != 0
        ? result
        : left.context.name.compareTo(right.context.name);
    }

    private Integer sign(Decimal value) {
      return value > 0 ? 1 : (value < 0 ? -1 : 0);
    }
  }
}
