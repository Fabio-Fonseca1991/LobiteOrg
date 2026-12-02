/**
 * One condition of a planner source's filter, turned into a piece of SOQL with binds. The grammar is
 * «caminho operador [valor] [ou vazio]»; the operators are = != < <= > >= em «fora de» vazio preenchido. The field is
 * checked against describe (LOBA_AC_PlanoCaminho), the value is typed from the field, never from its text, and the value
 * only ever reaches the query as a bind, so no text a row holds can change the query.
 *
 * @example
 * Map<String, Object> binds = new Map<String, Object>();
 * String soql = LOBA_AC_PlanoCondicao.compilar('StageName em Prospecting|Closed Won', raiz, janela, userId, binds);
 * // (StageName IN :b0)
 */
public with sharing class LOBA_AC_PlanoCondicao {
  private static final Pattern START = Pattern.compile(
    '(?s)^([A-Za-z][A-Za-z0-9_]*(?:\\.[A-Za-z][A-Za-z0-9_]*)*)\\s*(.*)$'
  );
  private static final Pattern SYMBOL = Pattern.compile(
    '(?s)^(<=|>=|!=|<|>|=)\\s*(.*)$'
  );
  private static final Pattern WORD = Pattern.compile(
    '(?is)^(fora\\s+de|em|vazio|preenchido)(?=\\s|\\(|$)\\s*(.*)$'
  );
  private static final Pattern OR_EMPTY = Pattern.compile(
    '(?is)^(.*?)\\s+ou\\s+vazio\\s*$'
  );
  private static final Pattern DATE_TOKEN = Pattern.compile(
    '^(HOJE|INICIO|FIM)([+-][0-9]{1,4})?$'
  );
  private static final Pattern ISO_DATE = Pattern.compile(
    '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
  );
  private static final Pattern NUMERIC = Pattern.compile(
    '^-?[0-9]+(\\.[0-9]+)?$'
  );
  private static final Pattern RECORD_ID = Pattern.compile(
    '^[A-Za-z0-9]{15}([A-Za-z0-9]{3})?$'
  );
  private static final Integer MAX_VALUE = 255;
  private static final Integer MAX_LIST = 100;

  /**
   * Compiles one condition.
   * @param condicao The condition's text
   * @param raiz The object the row reads
   * @param janela The window (the date tokens)
   * @param eu The running user (the token $EU)
   * @param binds The binds so far; this condition adds its own as b0, b1…
   * @return The SOQL piece, in parentheses
   * @throws LOBA_AC_PlanoCaminho.FonteException With the reason, a pt-PT sentence
   */
  public static String compilar(
    String condicao,
    Schema.DescribeSObjectResult raiz,
    LOBA_AC_PlanoJanela janela,
    Id eu,
    Map<String, Object> binds
  ) {
    Matcher start = START.matcher((condicao ?? '').trim());
    if (!start.matches()) {
      throw failure(System.Label.LOBA_AC_Plano_FonteCondicao, condicao);
    }
    String path = start.group(1);
    String rest = start.group(2).trim();
    String operator;
    String value = '';
    Matcher symbol = SYMBOL.matcher(rest);
    Matcher word = WORD.matcher(rest);
    if (symbol.matches()) {
      operator = symbol.group(1);
      value = symbol.group(2).trim();
    } else if (word.matches()) {
      operator = word.group(1).toLowerCase().normalizeSpace();
      value = word.group(2).trim();
    } else {
      throw failure(System.Label.LOBA_AC_Plano_FonteCondicao, condicao);
    }
    Boolean noValue = operator == 'vazio' || operator == 'preenchido';
    Boolean orEmpty = false;
    Matcher orMatch = OR_EMPTY.matcher(value);
    if (!noValue && orMatch.matches()) {
      value = orMatch.group(1).trim();
      orEmpty = true;
    }
    if (noValue == (value != '') || (!noValue && value == '')) {
      throw failure(System.Label.LOBA_AC_Plano_FonteCondicao, condicao);
    }
    LOBA_AC_PlanoCaminho.Resolvido field = LOBA_AC_PlanoCaminho.resolver(
      raiz,
      path
    );
    if (!field.filtravel) {
      throw failure(System.Label.LOBA_AC_Plano_FonteNaoFiltravel, path);
    }
    checkOperator(operator, orEmpty, field, path);
    if (noValue) {
      return '(' +
        field.soql +
        (operator == 'vazio' ? ' = ' : ' != ') +
        'null)';
    }
    return build(operator, orEmpty, value, field, path, janela, eu, binds);
  }

  /**
   * The start of a local day as an instant: how a filter compares a datetime with a day.
   * @param day The day in the rep's zone
   * @return Its 00:00
   */
  public static Datetime startOf(Date day) {
    return LOBA_AC_DataHora.inZone(day, Time.newInstance(0, 0, 0, 0));
  }

  // ─── Checks ──────────────────────────────────────────────────────────

  private static void checkOperator(
    String operator,
    Boolean orEmpty,
    LOBA_AC_PlanoCaminho.Resolvido field,
    String path
  ) {
    Boolean ordered =
      operator == '<' ||
      operator == '<=' ||
      operator == '>' ||
      operator == '>=';
    Boolean isList = operator == 'em' || operator == 'fora de';
    LOBA_AC_PlanoCaminho.TipoCampo type = field.tipo;
    Boolean orderedType =
      type == LOBA_AC_PlanoCaminho.TipoCampo.NUMERO ||
      type == LOBA_AC_PlanoCaminho.TipoCampo.DATA ||
      type == LOBA_AC_PlanoCaminho.TipoCampo.DATAHORA;
    if (
      (ordered && !orderedType) ||
      (isList && type == LOBA_AC_PlanoCaminho.TipoCampo.DATAHORA)
    ) {
      throw new LOBA_AC_PlanoCaminho.FonteException(
        String.format(
          System.Label.LOBA_AC_Plano_FonteOperador,
          new List<String>{ operator, path }
        )
      );
    }
    if (orEmpty && (operator == '!=' || operator == 'fora de')) {
      throw failure(System.Label.LOBA_AC_Plano_FonteOuVazio, operator);
    }
  }

  // ─── Building ────────────────────────────────────────────────────────

  private static String build(
    String operator,
    Boolean orEmpty,
    String value,
    LOBA_AC_PlanoCaminho.Resolvido field,
    String path,
    LOBA_AC_PlanoJanela janela,
    Id eu,
    Map<String, Object> binds
  ) {
    if (value.contains('{')) {
      throw failure(System.Label.LOBA_AC_Plano_FonteChave, value);
    }
    String name = field.soql;
    String clause;
    if (operator == 'em' || operator == 'fora de') {
      List<Object> items = new List<Object>();
      String body = value;
      if (body.startsWith('(') && body.endsWith(')')) {
        body = body.substring(1, body.length() - 1);
      }
      for (String item : body.split('\\|')) {
        items.add(convert(item.trim(), field, path, janela, eu));
      }
      if (items.size() > MAX_LIST) {
        throw failure(System.Label.LOBA_AC_Plano_FonteValor, value, path);
      }
      String bind = bind(binds, typedList(field, items));
      clause = name + (operator == 'em' ? ' IN ' : ' NOT IN ') + bind;
    } else {
      Object typed = convert(value, field, path, janela, eu);
      clause = field.tipo == LOBA_AC_PlanoCaminho.TipoCampo.DATAHORA
        ? dateTimeClause(name, operator, (Date) typed, binds)
        : name + ' ' + operator + ' ' + bind(binds, typed);
    }
    return orEmpty
      ? '(' + clause + ' OR ' + name + ' = null)'
      : '(' + clause + ')';
  }

  /** A datetime compared with a local day: the day's bounds, in the rep's zone. */
  private static String dateTimeClause(
    String name,
    String operator,
    Date day,
    Map<String, Object> binds
  ) {
    Datetime first = startOf(day);
    Datetime next = startOf(day.addDays(1));
    if (operator == '=') {
      return '(' +
        name +
        ' >= ' +
        bind(binds, first) +
        ' AND ' +
        name +
        ' < ' +
        bind(binds, next) +
        ')';
    }
    if (operator == '!=') {
      return '(' +
        name +
        ' < ' +
        bind(binds, first) +
        ' OR ' +
        name +
        ' >= ' +
        bind(binds, next) +
        ' OR ' +
        name +
        ' = null)';
    }
    if (operator == '>=') {
      return name + ' >= ' + bind(binds, first);
    }
    if (operator == '<') {
      return name + ' < ' + bind(binds, first);
    }
    return operator == '<='
      ? name + ' < ' + bind(binds, next)
      : name + ' >= ' + bind(binds, next);
  }

  private static String bind(Map<String, Object> binds, Object value) {
    String key = 'b' + binds.size();
    binds.put(key, value);
    return ':' + key;
  }

  // ─── Values ──────────────────────────────────────────────────────────

  /** A value typed from the field: a String, Boolean, Decimal, Date (also for a datetime: the local day) or Id. */
  private static Object convert(
    String raw,
    LOBA_AC_PlanoCaminho.Resolvido field,
    String path,
    LOBA_AC_PlanoJanela janela,
    Id eu
  ) {
    if (raw == '' || raw.length() > MAX_VALUE) {
      throw failure(System.Label.LOBA_AC_Plano_FonteValor, raw, path);
    }
    LOBA_AC_PlanoCaminho.TipoCampo type = field.tipo;
    Boolean isDate =
      type == LOBA_AC_PlanoCaminho.TipoCampo.DATA ||
      type == LOBA_AC_PlanoCaminho.TipoCampo.DATAHORA;
    if (!isDate && DATE_TOKEN.matcher(raw).matches()) {
      throw failure(System.Label.LOBA_AC_Plano_FonteToken, raw);
    }
    switch on type {
      when TEXTO {
        return raw;
      }
      when LISTA {
        String api = field.ativos.get(raw.toLowerCase());
        if (api == null) {
          throw failure(System.Label.LOBA_AC_Plano_FonteValorLista, raw, path);
        }
        return api;
      }
      when BOOLEANO {
        return toBoolean(raw, path);
      }
      when NUMERO {
        if (!NUMERIC.matcher(raw).matches()) {
          throw failure(System.Label.LOBA_AC_Plano_FonteValor, raw, path);
        }
        return toNumber(raw, field, path);
      }
      when DATA, DATAHORA {
        return toDate(raw, path, janela);
      }
      when else {
        return toId(raw, field, path, eu);
      }
    }
  }

  /** A Decimal, or an Integer or Long for a whole-number field (a query refuses a Decimal bound to those). */
  private static Object toNumber(
    String raw,
    LOBA_AC_PlanoCaminho.Resolvido field,
    String path
  ) {
    Decimal amount = Decimal.valueOf(raw);
    if (field.inteiro == null) {
      return amount;
    }
    Boolean isLong = field.inteiro == Schema.DisplayType.LONG;
    if (
      amount.setScale(0, RoundingMode.DOWN) != amount ||
      (!isLong && Math.abs(amount) > 2147483647) ||
      (isLong && Math.abs(amount) > 9223372036854775807L)
    ) {
      throw failure(System.Label.LOBA_AC_Plano_FonteValor, raw, path);
    }
    return isLong ? (Object) amount.longValue() : (Object) amount.intValue();
  }

  private static Boolean toBoolean(String raw, String path) {
    String word = raw.toLowerCase();
    if (word == 'true' || word == 'sim') {
      return true;
    }
    if (word == 'false' || word == 'não' || word == 'nao') {
      return false;
    }
    throw failure(System.Label.LOBA_AC_Plano_FonteValor, raw, path);
  }

  private static Date toDate(
    String raw,
    String path,
    LOBA_AC_PlanoJanela janela
  ) {
    Matcher token = DATE_TOKEN.matcher(raw);
    if (token.matches()) {
      Date base = token.group(1) == 'HOJE'
        ? janela.hoje
        : (token.group(1) == 'INICIO' ? janela.segunda : janela.fim);
      Integer shift = token.group(2) == null
        ? 0
        : Integer.valueOf(token.group(2).replace('+', ''));
      return base.addDays(shift);
    }
    if (ISO_DATE.matcher(raw).matches()) {
      try {
        return Date.valueOf(raw);
      } catch (Exception e) {
        throw failure(System.Label.LOBA_AC_Plano_FonteValor, raw, path);
      }
    }
    throw failure(System.Label.LOBA_AC_Plano_FonteValor, raw, path);
  }

  private static Id toId(
    String raw,
    LOBA_AC_PlanoCaminho.Resolvido field,
    String path,
    Id eu
  ) {
    Id found;
    if (raw == '$EU') {
      found = eu != null ? eu : UserInfo.getUserId();
    } else if (RECORD_ID.matcher(raw).matches()) {
      try {
        found = Id.valueOf(raw);
      } catch (Exception e) {
        throw failure(System.Label.LOBA_AC_Plano_FonteValor, raw, path);
      }
    } else {
      throw failure(System.Label.LOBA_AC_Plano_FonteValor, raw, path);
    }
    if (!field.alvos.contains(found.getSObjectType())) {
      throw failure(System.Label.LOBA_AC_Plano_FonteValor, raw, path);
    }
    return found;
  }

  private static Object typedList(
    LOBA_AC_PlanoCaminho.Resolvido field,
    List<Object> items
  ) {
    if (field.inteiro == Schema.DisplayType.INTEGER) {
      List<Integer> whole = new List<Integer>();
      for (Object item : items) {
        whole.add((Integer) item);
      }
      return whole;
    }
    if (field.inteiro == Schema.DisplayType.LONG) {
      List<Long> whole = new List<Long>();
      for (Object item : items) {
        whole.add((Long) item);
      }
      return whole;
    }
    switch on field.tipo {
      when BOOLEANO {
        List<Boolean> flags = new List<Boolean>();
        for (Object item : items) {
          flags.add((Boolean) item);
        }
        return flags;
      }
      when NUMERO {
        List<Decimal> numbers = new List<Decimal>();
        for (Object item : items) {
          numbers.add((Decimal) item);
        }
        return numbers;
      }
      when DATA {
        List<Date> days = new List<Date>();
        for (Object item : items) {
          days.add((Date) item);
        }
        return days;
      }
      when REFERENCIA {
        List<Id> ids = new List<Id>();
        for (Object item : items) {
          ids.add((Id) item);
        }
        return ids;
      }
      when else {
        List<String> texts = new List<String>();
        for (Object item : items) {
          texts.add((String) item);
        }
        return texts;
      }
    }
  }

  private static LOBA_AC_PlanoCaminho.FonteException failure(
    String label,
    String first
  ) {
    return new LOBA_AC_PlanoCaminho.FonteException(
      String.format(label, new List<String>{ first })
    );
  }

  private static LOBA_AC_PlanoCaminho.FonteException failure(
    String label,
    String first,
    String second
  ) {
    return new LOBA_AC_PlanoCaminho.FonteException(
      String.format(label, new List<String>{ first, second })
    );
  }
}
