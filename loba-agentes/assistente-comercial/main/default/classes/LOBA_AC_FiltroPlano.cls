/**
 * Turns a planner source row (LOBA_AC_FontePlano) into one query of the rep's own records, checked against describe: the
 * object, every path of the filter, of the date field, of the link, of the place and of the subject and reason templates
 * must exist and be readable by the running user; a picklist value must be an active value; a value only reaches the
 * query as a bind; «OwnerId = :me» is always added, so a row can never read another person's records. A row with a
 * problem is not compiled: it comes back with the reasons and is skipped, the other rows still run.
 *
 * @example
 * LOBA_AC_FiltroPlano.Consulta query = LOBA_AC_FiltroPlano.compilar(source, window, UserInfo.getUserId());
 * if (query.valida) {
 *   List<SObject> records = Database.queryWithBinds(query.soql, query.binds, AccessLevel.USER_MODE);
 * }
 */
public with sharing class LOBA_AC_FiltroPlano {
  /** A row compiled: either soql and binds, or the reason it is not valid. */
  public class Consulta {
    public Boolean valida = false;
    /** pt-PT reason when not valida (the first problem). */
    public String erro;
    /** Complete SOQL with binds and LIMIT 200. */
    public String soql;
    public Map<String, Object> binds = new Map<String, Object>();
    /** Paths selected beyond Id and OwnerId, as describe spells them. */
    public List<String> caminhos = new List<String>();
  }

  /** The most conditions a filter may have. */
  public static final Integer MAX_CONDITIONS = 10;
  /** The most records a row reads. */
  public static final Integer MAX_RECORDS = 200;
  private static final Pattern PLACEHOLDER = Pattern.compile('\\{([^{}]*)\\}');

  /** What analysing a row found. */
  private class Analise {
    List<String> erros = new List<String>();
    List<String> condicoes = new List<String>();
    List<String> caminhos = new List<String>();
    Set<String> vistos = new Set<String>{ 'id', 'ownerid' };
    Map<String, Object> binds = new Map<String, Object>();
    String campoData;
    Boolean dataHora = false;
    Schema.DescribeSObjectResult raiz;

    void caminho(String path) {
      if (vistos.add(path.toLowerCase())) {
        caminhos.add(path);
      }
    }
  }

  /**
   * Compiles a row for one window.
   * @param fonte The row
   * @param janela The window (the date tokens, the source date bounds)
   * @param eu The running user's Id; null reads UserInfo
   * @return The query, or the reason the row is not valid
   */
  public static Consulta compilar(
    LOBA_AC_FontePlano fonte,
    LOBA_AC_PlanoJanela janela,
    Id eu
  ) {
    Id me = eu != null ? eu : UserInfo.getUserId();
    Analise found = analisar(fonte, janela, me);
    Consulta query = new Consulta();
    if (!found.erros.isEmpty()) {
      query.erro = found.erros[0];
      return query;
    }
    query.valida = true;
    query.caminhos = found.caminhos;
    query.binds = found.binds;
    query.binds.put('me', me);
    List<String> columns = new List<String>{ 'Id', 'OwnerId' };
    if (found.campoData != null) {
      columns.add(found.campoData);
      window(fonte, janela, found, query.binds);
      String inWindow =
        '(' +
        found.campoData +
        ' >= :dFrom AND ' +
        found.campoData +
        (found.dataHora ? ' < ' : ' <= ') +
        ':dTo)';
      if (allDayEvents(found)) {
        // An all-day event is stored at 00:00 GMT whatever the zone: its day is ActivityDate, read as the date it is.
        found.caminho('IsAllDayEvent');
        found.caminho('ActivityDate');
        inWindow =
          '(' +
          inWindow +
          ' OR (IsAllDayEvent = true AND ActivityDate >= :dFromDay AND ActivityDate <= :dToDay))';
      }
      found.condicoes.add(inWindow);
    }
    columns.addAll(found.caminhos);
    query.soql =
      'SELECT ' +
      String.join(columns, ', ') +
      ' FROM ' +
      found.raiz.getName() +
      ' WHERE OwnerId = :me' +
      (found.condicoes.isEmpty()
        ? ''
        : ' AND ' + String.join(found.condicoes, ' AND ')) +
      ' ORDER BY ' +
      (found.campoData != null ? found.campoData + ' ASC NULLS LAST, ' : '') +
      'Id LIMIT ' +
      MAX_RECORDS;
    return query;
  }

  /**
   * The problems of a row, for the self-check and the logs.
   * @param fonte The row
   * @return One sentence each, each starting «Fonte_<id>: »; empty when the row is sound
   */
  public static List<String> problemas(LOBA_AC_FontePlano fonte) {
    LOBA_AC_PlanoJanela window = LOBA_AC_PlanoJanela.de(
      null,
      false,
      null,
      null
    );
    List<String> lines = new List<String>();
    for (String reason : analisar(fonte, window, UserInfo.getUserId()).erros) {
      lines.add(
        String.format(
          System.Label.LOBA_AC_Plano_FontePrefixo,
          new List<String>{ fonte.id, reason }
        )
      );
    }
    return lines;
  }

  /**
   * Fills a template: each {a|b:3} is replaced by the first non-blank of its paths, cut to its limit.
   * @param modelo The template, e.g. «Visita · {Account.Name}»
   * @param registo The record the paths are read from
   * @return The text, trimmed, at most 255 characters; '' for a blank template
   */
  public static String preencher(String modelo, SObject registo) {
    if (String.isBlank(modelo)) {
      return '';
    }
    Matcher found = PLACEHOLDER.matcher(modelo);
    String result = '';
    Integer position = 0;
    while (found.find()) {
      result +=
        modelo.substring(position, found.start()) +
        LOBA_AC_PlanoValor.primeiro(registo, found.group(1));
      position = found.end();
    }
    return LOBA_AC_PlanoValor.cortar(result + modelo.substring(position));
  }

  /**
   * The place of a record.
   * @param registo The record
   * @param caminhos Alternatives «a|b:N»: the first non-blank path wins, cut to N characters
   * @return The place; '' when none
   */
  public static String local(SObject registo, String caminhos) {
    return LOBA_AC_PlanoValor.primeiro(registo, caminhos);
  }

  /**
   * The paths the object's coordinates are read from.
   * @param objeto API name of the object
   * @return Latitude and longitude paths, or an empty list when none is readable
   */
  public static List<String> caminhosGeo(String objeto) {
    try {
      return LOBA_AC_PlanoCaminho.geoCaminhos(
        LOBA_AC_PlanoCaminho.objeto(objeto)
      );
    } catch (LOBA_AC_PlanoCaminho.FonteException e) {
      return new List<String>();
    }
  }

  /**
   * The path of the linked record's name.
   * @param objeto API name of the row's object
   * @param ligacao The row's link; blank for the record itself
   * @return The path, or null when it is not readable
   */
  public static String caminhoNome(String objeto, String ligacao) {
    try {
      List<LOBA_AC_PlanoCaminho.Ligacao> links = LOBA_AC_PlanoCaminho.ligacoes(
        LOBA_AC_PlanoCaminho.objeto(objeto),
        ligacao
      );
      return links.isEmpty() ? null : links[0].nomeCaminho;
    } catch (LOBA_AC_PlanoCaminho.FonteException e) {
      return null;
    }
  }

  /**
   * The place expression a row uses: its own Local, else the default place paths of the settings that exist on its
   * object (on an Account the «Account.» prefix is dropped).
   * @param fonte The row
   * @return Alternatives «a|b:N»; '' when the row has no readable place
   */
  public static String expressaoLocal(LOBA_AC_FontePlano fonte) {
    if (String.isNotBlank(fonte.local)) {
      return fonte.local;
    }
    List<String> usable = new List<String>();
    try {
      Schema.DescribeSObjectResult root = LOBA_AC_PlanoCaminho.objeto(
        fonte.objeto
      );
      for (String alternative : LOBA_AC_PlanoConfig.placePaths()) {
        String adjusted = root.getName() == 'Account' &&
          alternative.startsWith('Account.')
          ? alternative.substring(8)
          : alternative;
        try {
          LOBA_AC_PlanoCaminho.resolver(
            root,
            LOBA_AC_PlanoValor.caminhosDe(adjusted)[0]
          );
          usable.add(adjusted);
        } catch (LOBA_AC_PlanoCaminho.FonteException e) {
          continue;
        }
      }
    } catch (LOBA_AC_PlanoCaminho.FonteException e) {
      return '';
    }
    return String.join(usable, '|');
  }

  // ─── Analysis ────────────────────────────────────────────────────────

  private static Analise analisar(
    LOBA_AC_FontePlano fonte,
    LOBA_AC_PlanoJanela janela,
    Id eu
  ) {
    Analise found = new Analise();
    try {
      found.raiz = LOBA_AC_PlanoCaminho.objeto(fonte.objeto);
      LOBA_AC_PlanoCaminho.Resolvido owner = LOBA_AC_PlanoCaminho.resolver(
        found.raiz,
        'OwnerId'
      );
      if (!owner.filtravel) {
        throw new LOBA_AC_PlanoCaminho.FonteException(
          String.format(
            System.Label.LOBA_AC_Plano_FonteSemDono,
            new List<String>{ fonte.objeto }
          )
        );
      }
    } catch (LOBA_AC_PlanoCaminho.FonteException e) {
      found.erros.add(e.getMessage());
      return found;
    }
    checkRow(fonte, found);
    checkFilter(fonte, found, janela, eu);
    checkLinks(fonte, found);
    checkTemplates(fonte, found);
    return found;
  }

  private static void checkRow(LOBA_AC_FontePlano fonte, Analise found) {
    Set<String> actions = new Set<String>{
      LOBA_AC_FontePlano.VISITA,
      LOBA_AC_FontePlano.CHAMADA,
      LOBA_AC_FontePlano.MENSAGEM,
      LOBA_AC_FontePlano.TAREFA,
      LOBA_AC_FontePlano.LEMBRETE,
      LOBA_AC_FontePlano.AUTO
    };
    Boolean hasDate = String.isNotBlank(fonte.campoData);
    if (!actions.contains(fonte.acao)) {
      problem(found, System.Label.LOBA_AC_Plano_FonteAcao, fonte.acao);
    }
    if (fonte.acao == LOBA_AC_FontePlano.LEMBRETE && !hasDate) {
      found.erros.add(System.Label.LOBA_AC_Plano_FonteLembrete);
    }
    if (!hasDate && fonte.desvioDias != null && fonte.desvioDias != 0) {
      found.erros.add(System.Label.LOBA_AC_Plano_FonteDesvio);
    }
    if (hasDate && fonte.diaAlvo != null) {
      found.erros.add(System.Label.LOBA_AC_Plano_FonteDataEDia);
    }
    if (String.isNotBlank(fonte.classe)) {
      problem(found, System.Label.LOBA_AC_Plano_FonteClasse, fonte.classe);
    }
    if (hasDate) {
      try {
        LOBA_AC_PlanoCaminho.Resolvido field = LOBA_AC_PlanoCaminho.resolver(
          found.raiz,
          fonte.campoData
        );
        Boolean isDate = field.tipo == LOBA_AC_PlanoCaminho.TipoCampo.DATA;
        Boolean isDateTime =
          field.tipo == LOBA_AC_PlanoCaminho.TipoCampo.DATAHORA;
        if (
          fonte.campoData.contains('.') ||
          !(isDate || isDateTime) ||
          !field.filtravel
        ) {
          throw new LOBA_AC_PlanoCaminho.FonteException('');
        }
        found.campoData = field.soql;
        found.vistos.add(field.soql.toLowerCase());
        found.dataHora = isDateTime;
      } catch (LOBA_AC_PlanoCaminho.FonteException e) {
        found.erros.add(
          String.format(
            System.Label.LOBA_AC_Plano_FonteCampoData,
            new List<String>{ fonte.campoData, found.raiz.getName() }
          )
        );
      }
    }
  }

  private static void checkFilter(
    LOBA_AC_FontePlano fonte,
    Analise found,
    LOBA_AC_PlanoJanela janela,
    Id eu
  ) {
    List<String> conditions = new List<String>();
    for (String piece : (fonte.filtro ?? '').split(';')) {
      if (String.isNotBlank(piece)) {
        conditions.add(piece);
      }
    }
    if (conditions.size() > MAX_CONDITIONS) {
      problem(
        found,
        System.Label.LOBA_AC_Plano_FonteCondicoes,
        String.valueOf(MAX_CONDITIONS)
      );
      return;
    }
    for (String condition : conditions) {
      try {
        found.condicoes.add(
          LOBA_AC_PlanoCondicao.compilar(
            condition,
            found.raiz,
            janela,
            eu,
            found.binds
          )
        );
      } catch (LOBA_AC_PlanoCaminho.FonteException e) {
        found.erros.add(e.getMessage());
      }
    }
  }

  /** The link, the account, the coordinates and the place: what the items are built from. */
  private static void checkLinks(LOBA_AC_FontePlano fonte, Analise found) {
    try {
      for (
        LOBA_AC_PlanoCaminho.Ligacao link : LOBA_AC_PlanoCaminho.ligacoes(
          found.raiz,
          fonte.ligacao
        )
      ) {
        found.caminho(link.idCaminho);
        if (link.nomeCaminho != null) {
          found.caminho(link.nomeCaminho);
        }
      }
    } catch (LOBA_AC_PlanoCaminho.FonteException e) {
      found.erros.add(e.getMessage());
    }
    for (String path : LOBA_AC_PlanoCaminho.contaCaminhos(found.raiz)) {
      found.caminho(path);
    }
    for (String path : LOBA_AC_PlanoCaminho.geoCaminhos(found.raiz)) {
      found.caminho(path);
    }
    if (String.isNotBlank(fonte.local)) {
      paths(fonte.local, System.Label.LOBA_AC_Plano_FonteLocal, found);
    } else {
      paths(expressaoLocal(fonte), null, found);
    }
  }

  private static void checkTemplates(LOBA_AC_FontePlano fonte, Analise found) {
    for (String template : new List<String>{ fonte.assunto, fonte.motivo }) {
      Matcher placeholders = PLACEHOLDER.matcher(template ?? '');
      while (placeholders.find()) {
        try {
          for (
            String path : LOBA_AC_PlanoValor.caminhosDe(placeholders.group(1))
          ) {
            found.caminho(LOBA_AC_PlanoCaminho.resolver(found.raiz, path).soql);
          }
        } catch (LOBA_AC_PlanoCaminho.FonteException e) {
          found.erros.add(
            String.format(
              System.Label.LOBA_AC_Plano_FonteTexto,
              new List<String>{ template, placeholders.group(1) }
            )
          );
        }
      }
    }
  }

  /** Adds the paths of «a|b:N»; a bad one is a problem when a label is given, else left out. */
  private static void paths(String expression, String label, Analise found) {
    if (String.isBlank(expression)) {
      return;
    }
    try {
      for (String path : LOBA_AC_PlanoValor.caminhosDe(expression)) {
        found.caminho(LOBA_AC_PlanoCaminho.resolver(found.raiz, path).soql);
      }
    } catch (LOBA_AC_PlanoCaminho.FonteException e) {
      if (label != null) {
        problem(found, label, expression);
      }
    }
  }

  /** An Event row read by its start: the all-day events have their own day. */
  private static Boolean allDayEvents(Analise found) {
    return found.dataHora &&
      found.raiz.getName() == 'Event' &&
      found.campoData.equalsIgnoreCase('StartDateTime');
  }

  /** The source dates that land between today and Sunday once the offset is added. */
  private static void window(
    LOBA_AC_FontePlano fonte,
    LOBA_AC_PlanoJanela janela,
    Analise found,
    Map<String, Object> binds
  ) {
    Integer shift = fonte.desvioDias == null ? 0 : fonte.desvioDias;
    Date first = janela.hoje.addDays(-shift);
    Date last = janela.domingo.addDays(-shift);
    if (found.dataHora) {
      binds.put('dFrom', LOBA_AC_PlanoCondicao.startOf(first));
      binds.put('dTo', LOBA_AC_PlanoCondicao.startOf(last.addDays(1)));
      binds.put('dFromDay', first);
      binds.put('dToDay', last);
    } else {
      binds.put('dFrom', first);
      binds.put('dTo', last);
    }
  }

  private static void problem(Analise found, String label, String value) {
    found.erros.add(String.format(label, new List<String>{ value }));
  }
}
