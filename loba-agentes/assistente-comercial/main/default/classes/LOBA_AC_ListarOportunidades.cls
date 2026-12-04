/**
 * Agent action "LOBA AC Listar oportunidades": the rep's open deals (for a user with the custom permission
 * LOBA_AC_Ver_Equipa, the whole team's, each with its owner; LOBA_AC_Equipa) closing by the end of this week, month
 * or quarter (overdue ones included), within next week,
 * month or quarter, or all of them, ordered by value, close date or probability, with the count and value per stage,
 * the total and the forecast weighted by the stage's standard probability (Opportunity.Probability). The deal's value
 * is the field named in LOBA_Config_Org__mdt Campo_Valor (LOBA_AC_Config.value). The first deals come as records, one
 * clickable card each. Read-only, user mode. No risk or estimated probability here: that is Phase 2.
 *
 * @example
 * "Quais são as minhas oportunidades a fechar este trimestre?" → periodo "trimestre", ordenar "valor"
 */
public with sharing class LOBA_AC_ListarOportunidades {
  public static final String PERIOD_WEEK = 'semana';
  public static final String PERIOD_MONTH = 'mes';
  public static final String PERIOD_QUARTER = 'trimestre';
  public static final String PERIOD_ALL = 'todas';
  public static final String PERIOD_NEXT_WEEK = 'proxima semana';
  public static final String PERIOD_NEXT_MONTH = 'proximo mes';
  public static final String PERIOD_NEXT_QUARTER = 'proximo trimestre';
  public static final String ORDER_AMOUNT = 'valor';
  public static final String ORDER_CLOSE = 'fecho';
  public static final String ORDER_PROBABILITY = 'probabilidade';

  @TestVisible
  private static final Integer DEFAULT_LIMIT = 10;
  private static final Integer MAX_LIMIT = 50;
  private static final Integer MAX_ROWS = 2000;
  private static final Map<String, String> PERIOD_TEXT = new Map<String, String>{
    PERIOD_WEEK => 'esta semana',
    PERIOD_MONTH => 'este mês',
    PERIOD_QUARTER => 'este trimestre',
    PERIOD_NEXT_WEEK => 'próxima semana',
    PERIOD_NEXT_MONTH => 'próximo mês',
    PERIOD_NEXT_QUARTER => 'próximo trimestre'
  };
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
      description='valor, fecho ou probabilidade (por omissão valor)'
    )
    public String ordenar;
    @InvocableVariable(
      label='Limite'
      description='Quantas oportunidades mostrar (10 por omissão, máximo 50)'
    )
    public Integer limite;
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
      description='Uma oportunidade por linha: fase, valor, fecho, probabilidade da fase e última atividade; no fim, quantas e quanto por fase, o total e a previsão ponderada'
    )
    public String lista;
    @InvocableVariable(
      label='Total'
      description='Quantas oportunidades cumprem o período'
    )
    public Integer total;
    @InvocableVariable(
      label='Oportunidades'
      description='As primeiras oportunidades da lista (até 5), que o painel mostra como cartões para as abrir'
    )
    public List<Opportunity> registos;
  }

  /**
   * Lists the rep's open deals.
   * @param requests Period, order and limit
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA AC Listar oportunidades'
    description='Lista as oportunidades abertas do comercial (esta semana, este mês, este trimestre, o próximo, ou todas) por valor, data de fecho ou probabilidade, com o total por fase e a previsão ponderada.'
    category='LOBA'
  )
  public static List<Response> listar(List<Request> requests) {
    Date today = LOBA_AC_DataHora.today();
    List<Response> responses = new List<Response>();
    List<Opportunity> deals;
    String error;
    try {
      deals = selectOpenDeals(
        LOBA_AC_Equipa.seesTheTeam() ? null : UserInfo.getUserId()
      );
    } catch (QueryException e) {
      error = 'Não foi possível ler as oportunidades: ' + e.getMessage();
    }
    for (Request request : requests) {
      responses.add(respond(request, deals, error, today));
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
   * @return The day after this period ends, for a next period; null otherwise (current periods include overdue deals)
   */
  @TestVisible
  private static Date periodStart(String period, Date today) {
    String current = CURRENT_OF_NEXT.get(period);
    return current == null ? null : periodEnd(current, today).addDays(1);
  }

  @TestVisible
  private static String periodOf(String text) {
    String plain = LOBA_AC_Pesquisa.plain(text);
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

  @TestVisible
  private static String orderOf(String text) {
    String plain = LOBA_AC_Pesquisa.plain(text);
    if (plain == '' || plain.contains('valor') || plain.contains('montante')) {
      return ORDER_AMOUNT;
    }
    if (plain.contains('fech') || plain.contains('data')) {
      return ORDER_CLOSE;
    }
    if (plain.contains('prob')) {
      return ORDER_PROBABILITY;
    }
    return null;
  }

  /**
   * Open deals of the record types the config names (all when it names none), of one owner or all, with the value
   * field the config names (dynamic, so the field is the org's own; LOBA_AC_CampoValor checks it against the schema,
   * so a wrong record reads Amount instead of breaking the query).
   */
  private static List<Opportunity> selectOpenDeals(Id ownerId) {
    List<String> recordTypes = LOBA_AC_Config.getList(
      LOBA_AC_Config.RECORD_TYPES
    );
    List<String> fields = LOBA_AC_CampoValor.selectFields(
      new List<String>{
        'Id',
        'Name',
        'StageName',
        'CloseDate',
        'Probability',
        'LastActivityDate',
        'OwnerId',
        'Owner.Name',
        'Account.Name'
      }
    );
    List<String> filters = new List<String>{ 'IsClosed = FALSE' };
    if (ownerId != null) {
      filters.add('OwnerId = :ownerId');
    }
    // An org whose opportunities have no record types has no RecordType relationship to filter by.
    if (
      !recordTypes.isEmpty() &&
      Opportunity.SObjectType.getDescribe()
        .fields.getMap()
        .containsKey('recordtypeid')
    ) {
      filters.add(
        '(RecordType.Name IN :recordTypes OR RecordType.DeveloperName IN :recordTypes)'
      );
    }
    String query =
      'SELECT ' +
      String.join(fields, ', ') +
      ' FROM Opportunity WHERE ' +
      String.join(filters, ' AND ') +
      ' ORDER BY CloseDate, Name LIMIT :maxRows';
    return Database.queryWithBinds(
      query,
      new Map<String, Object>{
        'ownerId' => ownerId,
        'recordTypes' => recordTypes,
        'maxRows' => MAX_ROWS
      },
      AccessLevel.USER_MODE
    );
  }

  private static Response respond(
    Request request,
    List<Opportunity> allDeals,
    String error,
    Date today
  ) {
    Response response = new Response();
    response.sucesso = false;
    String period = periodOf(request.periodo);
    String order = orderOf(request.ordenar);
    if (error != null) {
      response.erro = error;
      return response;
    }
    if (period == null) {
      response.erro =
        'Período desconhecido: ' +
        request.periodo +
        '. Usa semana, mês ou trimestre (este ou o próximo), ou todas.';
      return response;
    }
    if (order == null) {
      response.erro =
        'Ordem desconhecida: ' +
        request.ordenar +
        '. Usa valor, fecho ou probabilidade.';
      return response;
    }
    Date periodStart = periodStart(period, today);
    Date periodEnd = periodEnd(period, today);
    List<Row> rows = new List<Row>();
    for (Opportunity deal : allDeals) {
      if (
        deal.CloseDate != null &&
        (periodEnd == null ||
        deal.CloseDate <= periodEnd) &&
        (periodStart == null ||
        deal.CloseDate >= periodStart)
      ) {
        rows.add(new Row(deal, today));
      }
    }
    rows.sort(new RowOrder(order));
    Integer maxLines = limitOf(request);
    response.sucesso = true;
    response.total = rows.size();
    response.lista = text(
      rows,
      period,
      new List<Date>{ periodStart, periodEnd },
      order,
      maxLines
    );
    List<Opportunity> shown = new List<Opportunity>();
    for (Integer i = 0; i < Math.min(maxLines, rows.size()); i++) {
      shown.add(rows[i].deal);
    }
    response.registos = LOBA_AC_Cartoes.fromRecords(shown);
    return response;
  }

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
            LOBA_AC_OpportunityContextFormatter.formatDate(bounds[1]) +
            ' (' +
            PERIOD_TEXT.get(period) +
            ', incluindo as atrasadas)'
          : ' a fechar entre ' +
            LOBA_AC_OpportunityContextFormatter.formatDate(bounds[0]) +
            ' e ' +
            LOBA_AC_OpportunityContextFormatter.formatDate(bounds[1]) +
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
    LOBA_AC_PipelinePorFase stages = new LOBA_AC_PipelinePorFase();
    for (Integer i = 0; i < rows.size(); i++) {
      Row row = rows[i];
      Decimal value = row.value ?? 0;
      stages.add(row.deal.StageName, value);
      total += value;
      weighted += value * (row.deal.Probability ?? 0) / 100;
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
        LOBA_AC_OpportunityContextFormatter.formatMoney(total) +
        '; previsão ponderada pela probabilidade da fase ' +
        LOBA_AC_OpportunityContextFormatter.formatMoney(weighted.setScale(0))
    );
    return String.join(lines, '\n');
  }

  /** E.g. "Portal de clientes · Proposal · 18 400 € · fecho 20/12/2026 · prob. 60 % · última atividade há 12 dias". */
  private static String line(Row row) {
    Opportunity deal = row.deal;
    List<String> parts = new List<String>{ deal.Name };
    if (deal.Account?.Name != null && !deal.Name.contains(deal.Account.Name)) {
      parts.add(deal.Account.Name);
    }
    if (row.owner != null) {
      parts.add(row.owner);
    }
    parts.add(deal.StageName);
    parts.add(
      LOBA_AC_OpportunityContextFormatter.formatMoney(row.value) ??
        'valor sem dados'
    );
    parts.add(
      'fecho ' +
        LOBA_AC_OpportunityContextFormatter.formatDate(deal.CloseDate) +
        (row.overdue ? ' (atrasada)' : '')
    );
    if (deal.Probability != null) {
      parts.add('prob. ' + deal.Probability.intValue() + ' %');
    }
    parts.add(
      row.daysSinceActivity == null
        ? 'sem atividade registada'
        : 'última atividade há ' + row.daysSinceActivity + ' dias'
    );
    return String.join(parts, ' · ');
  }

  private static Integer limitOf(Request request) {
    Integer requested = request.limite;
    if (requested == null || requested < 1) {
      return DEFAULT_LIMIT;
    }
    return Math.min(requested, MAX_LIMIT);
  }

  /**
   * One deal with its value and the facts the line shows.
   */
  private class Row {
    Opportunity deal;
    Decimal value;
    Boolean overdue;
    Integer daysSinceActivity;
    /** The owner's name when the deal isn't the user's (team view); null for his own. */
    String owner;

    Row(Opportunity deal, Date today) {
      this.deal = deal;
      this.value = LOBA_AC_Config.value(deal);
      this.overdue = deal.CloseDate < today;
      this.daysSinceActivity = deal.LastActivityDate == null
        ? null
        : deal.LastActivityDate.daysBetween(today);
      this.owner = deal.OwnerId == UserInfo.getUserId()
        ? null
        : deal.Owner?.Name;
    }
  }

  /**
   * Orders rows by the chosen key (highest value and probability first; nearest close date first), then by name.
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
      if (order == ORDER_CLOSE) {
        result = right.deal.CloseDate.daysBetween(left.deal.CloseDate);
      } else if (order == ORDER_PROBABILITY) {
        result = sign(
          (right.deal.Probability ?? 0) - (left.deal.Probability ?? 0)
        );
      } else {
        result = sign((right.value ?? 0) - (left.value ?? 0));
      }
      return result != 0 ? result : left.deal.Name.compareTo(right.deal.Name);
    }

    private Integer sign(Decimal value) {
      return value > 0 ? 1 : (value < 0 ? -1 : 0);
    }
  }
}
