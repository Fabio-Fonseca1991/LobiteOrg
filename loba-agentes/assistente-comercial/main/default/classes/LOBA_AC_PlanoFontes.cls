/**
 * Runs the active source rows of the week plan (LOBA_Fonte_Plano__mdt) for the running rep and turns the records they
 * read into candidate items. Each row is one query of the rep's own records in user mode (LOBA_AC_FiltroPlano), at most
 * 200 records; a row with a problem is skipped and reported in avisos while the others carry on. Then «no next step» is
 * applied with two queries for all rows, and one candidate is kept per linked record (the lowest row order wins and takes
 * the next one's reason). Reminders are shown, never numbered, and never de-duplicated.
 *
 * Source dates (rule R5): an item's day is the source date plus the offset; before today or after Sunday it is dropped,
 * before the first working day it becomes that day, after the last working day the last one, and a non-working day of
 * the week moves to the previous working day (else the next). Only the configured working days are known here: a
 * holiday is the planner's to handle.
 *
 * @example
 * LOBA_AC_PlanoFontes.Resultado found = LOBA_AC_PlanoFontes.carregar(LOBA_AC_PlanoJanela.de(null, false, null, null));
 */
public with sharing class LOBA_AC_PlanoFontes {
  /** What the active rows gave for one window. */
  public class Resultado {
    /** Items to place (acao Visita, Chamada, Mensagem, Tarefa or Auto still unresolved); dia null or dated. */
    public List<LOBA_AC_PlanoSemana.Item> candidatos = new List<LOBA_AC_PlanoSemana.Item>();
    /** Reminders (acao Lembrete), dated, never numbered. */
    public List<LOBA_AC_PlanoSemana.Item> lembretes = new List<LOBA_AC_PlanoSemana.Item>();
    /** Ids of Event and Task records read by a row whose action is not Lembrete (not counted as «already planned»). */
    public Set<Id> registosFonte = new Set<Id>();
    /** Rows skipped and why, for the self-check and logs; never shown to the rep. */
    public List<String> avisos = new List<String>();
  }

  /** The order of an item whose row has none: after every row that has one. */
  private static final Integer LAST_ORDER = 999999;
  private static final String SEPARATOR = ' · ';

  /** A row ready to read: its compiled query and the paths its items are built from. */
  private class Linha {
    LOBA_AC_FontePlano fonte;
    LOBA_AC_FiltroPlano.Consulta consulta;
    List<LOBA_AC_PlanoCaminho.Ligacao> ligacoes;
    List<String> conta;
    List<String> geo;
    String local;
    String nomeCampoData;
    Boolean dataHora = false;
  }

  /**
   * Runs every active row for the running user and window; one query per row, plus two for «no next step».
   * @param janela The window of the request
   * @return The candidates, the reminders, the source records and what was skipped
   */
  public static Resultado carregar(LOBA_AC_PlanoJanela janela) {
    Resultado found = new Resultado();
    List<LOBA_AC_PlanoSemana.Item> raw = new List<LOBA_AC_PlanoSemana.Item>();
    Set<Integer> needNextStep = new Set<Integer>();
    for (LOBA_AC_FontePlano fonte : LOBA_AC_FontePlano.ativas()) {
      Linha line = prepare(fonte, janela, found);
      if (line == null) {
        continue;
      }
      List<SObject> records = read(line, found);
      for (SObject record : records) {
        if (
          fonte.acao != LOBA_AC_FontePlano.LEMBRETE &&
          (record.getSObjectType() == Event.SObjectType ||
          record.getSObjectType() == Task.SObjectType)
        ) {
          found.registosFonte.add(record.Id);
        }
        LOBA_AC_PlanoSemana.Item item = build(record, line, janela);
        if (item == null) {
          continue;
        }
        if (fonte.acao == LOBA_AC_FontePlano.LEMBRETE) {
          found.lembretes.add(item);
        } else {
          if (fonte.semProximoPasso) {
            needNextStep.add(raw.size());
          }
          raw.add(item);
        }
      }
    }
    reportExtraRows(found);
    found.candidatos = deduplicate(withoutNextStep(raw, needNextStep, janela));
    return found;
  }

  // ─── Rows ────────────────────────────────────────────────────────────

  private static Linha prepare(
    LOBA_AC_FontePlano fonte,
    LOBA_AC_PlanoJanela janela,
    Resultado found
  ) {
    LOBA_AC_FiltroPlano.Consulta query = LOBA_AC_FiltroPlano.compilar(
      fonte,
      janela,
      UserInfo.getUserId()
    );
    if (!query.valida) {
      found.avisos.add(warning(fonte, query.erro));
      return null;
    }
    Linha line = new Linha();
    line.fonte = fonte;
    line.consulta = query;
    try {
      Schema.DescribeSObjectResult root = LOBA_AC_PlanoCaminho.objeto(
        fonte.objeto
      );
      line.ligacoes = LOBA_AC_PlanoCaminho.ligacoes(root, fonte.ligacao);
      line.conta = LOBA_AC_PlanoCaminho.contaCaminhos(root);
      line.geo = LOBA_AC_PlanoCaminho.geoCaminhos(root);
      line.local = LOBA_AC_FiltroPlano.expressaoLocal(fonte);
      if (String.isNotBlank(fonte.campoData)) {
        LOBA_AC_PlanoCaminho.Resolvido dateField = LOBA_AC_PlanoCaminho.resolver(
          root,
          fonte.campoData
        );
        line.nomeCampoData = dateField.soql;
        line.dataHora =
          dateField.tipo == LOBA_AC_PlanoCaminho.TipoCampo.DATAHORA;
      }
    } catch (LOBA_AC_PlanoCaminho.FonteException e) {
      found.avisos.add(warning(fonte, e.getMessage()));
      return null;
    }
    return line;
  }

  private static List<SObject> read(Linha line, Resultado found) {
    try {
      return Database.queryWithBinds(
        line.consulta.soql,
        line.consulta.binds,
        AccessLevel.USER_MODE
      );
    } catch (Exception e) {
      found.avisos.add(
        warning(
          line.fonte,
          String.format(
            System.Label.LOBA_AC_Plano_FonteFalhou,
            new List<String>{ e.getMessage() }
          )
        )
      );
      return new List<SObject>();
    }
  }

  private static void reportExtraRows(Resultado found) {
    Integer active = 0;
    for (LOBA_AC_FontePlano fonte : LOBA_AC_FontePlano.todas()) {
      if (fonte.ativa == true && ++active > LOBA_AC_FontePlano.MAX_ACTIVE) {
        found.avisos.add(
          warning(
            fonte,
            String.format(
              System.Label.LOBA_AC_Plano_FonteDemais,
              new List<String>{ String.valueOf(LOBA_AC_FontePlano.MAX_ACTIVE) }
            )
          )
        );
      }
    }
  }

  private static String warning(LOBA_AC_FontePlano fonte, String reason) {
    return String.format(
      System.Label.LOBA_AC_Plano_FontePrefixo,
      new List<String>{ fonte.id, reason }
    );
  }

  // ─── Items ───────────────────────────────────────────────────────────

  /** One record as an item; null when its date falls outside the week. */
  private static LOBA_AC_PlanoSemana.Item build(
    SObject record,
    Linha line,
    LOBA_AC_PlanoJanela janela
  ) {
    LOBA_AC_FontePlano fonte = line.fonte;
    LOBA_AC_PlanoSemana.Item item = new LOBA_AC_PlanoSemana.Item();
    item.fonte = fonte.id;
    item.ordem = fonte.ordem != null ? fonte.ordem : LAST_ORDER;
    item.acao = fonte.acao;
    item.tipo = typeOf(fonte.acao);
    item.alta = fonte.prioridadeAlta == true;
    item.fixo = false;
    if (line.nomeCampoData != null) {
      Object source = LOBA_AC_PlanoValor.ler(record, line.nomeCampoData);
      if (source == null) {
        return null;
      }
      // An all-day event is stored at 00:00 GMT: its day is ActivityDate and it has no hour.
      Boolean allDay =
        line.dataHora &&
        record.getSObjectType() == Event.SObjectType &&
        record.get('IsAllDayEvent') == true;
      Date sourceDay = allDay
        ? (Date) record.get('ActivityDate')
        : line.dataHora
            ? LOBA_AC_DataHora.localDay((Datetime) source)
            : (Date) source;
      Integer shift = fonte.desvioDias == null ? 0 : fonte.desvioDias;
      item.fixo = true;
      if (fonte.acao == LOBA_AC_FontePlano.LEMBRETE) {
        item.dia = sourceDay.addDays(shift);
        item.hora = line.dataHora && !allDay
          ? LOBA_AC_DataHora.localTime((Datetime) source)
          : null;
        if (item.dia < janela.hoje || item.dia > janela.domingo) {
          return null;
        }
      } else {
        item.dia = workingDay(sourceDay.addDays(shift), janela);
        if (item.dia == null) {
          return null;
        }
      }
    } else {
      item.diaAlvo = fonte.diaAlvo;
    }
    link(item, record, line);
    place(item, record, line);
    text(item, record, fonte);
    return item;
  }

  private static String typeOf(String action) {
    if (action == LOBA_AC_FontePlano.VISITA) {
      return LOBA_AC_PlanoSemana.TYPE_VISIT;
    }
    if (action == LOBA_AC_FontePlano.CHAMADA) {
      return LOBA_AC_PlanoSemana.TYPE_CALL;
    }
    if (action == LOBA_AC_FontePlano.MENSAGEM) {
      return LOBA_AC_PlanoSemana.TYPE_MESSAGE;
    }
    if (action == LOBA_AC_FontePlano.TAREFA) {
      return LOBA_AC_PlanoSemana.TYPE_TASK;
    }
    return action == LOBA_AC_FontePlano.LEMBRETE
      ? LOBA_AC_PlanoSemana.TYPE_REMINDER
      : null;
  }

  /** The linked record (a Lead or Contact goes to whoId only, anything else to whatId), its name and the account. */
  private static void link(
    LOBA_AC_PlanoSemana.Item item,
    SObject record,
    Linha line
  ) {
    for (LOBA_AC_PlanoCaminho.Ligacao link : line.ligacoes) {
      Object value = LOBA_AC_PlanoValor.ler(record, link.idCaminho);
      if (value == null) {
        continue;
      }
      Id target = Id.valueOf(String.valueOf(value));
      String name = link.nomeCaminho == null
        ? null
        : (String) LOBA_AC_PlanoValor.ler(record, link.nomeCaminho);
      Schema.SObjectType type = target.getSObjectType();
      if (type == Lead.SObjectType || type == Contact.SObjectType) {
        item.whoId = target;
        item.contacto = name;
        item.cliente = item.cliente ?? name;
      } else {
        item.whatId = target;
        item.cliente = name ?? item.cliente;
      }
    }
    if (line.conta.size() == 2) {
      Object accountId = LOBA_AC_PlanoValor.ler(record, line.conta[0]);
      item.contaId = accountId == null
        ? null
        : Id.valueOf(String.valueOf(accountId));
      item.conta = (String) LOBA_AC_PlanoValor.ler(record, line.conta[1]);
    }
  }

  private static void place(
    LOBA_AC_PlanoSemana.Item item,
    SObject record,
    Linha line
  ) {
    String place = LOBA_AC_FiltroPlano.local(record, line.local);
    item.local = String.isBlank(place) ? null : place;
    if (line.geo.size() == 2) {
      Object latitude = LOBA_AC_PlanoValor.ler(record, line.geo[0]);
      Object longitude = LOBA_AC_PlanoValor.ler(record, line.geo[1]);
      if (latitude != null && longitude != null) {
        item.lat = Decimal.valueOf(String.valueOf(latitude));
        item.lon = Decimal.valueOf(String.valueOf(longitude));
      }
    }
  }

  private static void text(
    LOBA_AC_PlanoSemana.Item item,
    SObject record,
    LOBA_AC_FontePlano fonte
  ) {
    String subject = LOBA_AC_FiltroPlano.preencher(fonte.assunto, record);
    item.assunto = String.isNotBlank(subject)
      ? subject
      : LOBA_AC_PlanoValor.cortar(fonte.nome ?? fonte.id);
    String reason = LOBA_AC_FiltroPlano.preencher(fonte.motivo, record);
    item.motivo = String.isBlank(reason) ? null : reason;
  }

  // ─── Days ────────────────────────────────────────────────────────────

  /** R5: the working day of a source date; null when the date is out of the week or no working day is left. */
  private static Date workingDay(Date wanted, LOBA_AC_PlanoJanela janela) {
    if (wanted < janela.hoje || wanted > janela.domingo) {
      return null;
    }
    List<Integer> days = LOBA_AC_PlanoConfig.workDays();
    Date firstDay = null;
    for (
      Date day = janela.primeiroDia; day <= janela.fim; day = day.addDays(1)
    ) {
      if (days.contains(LOBA_AC_PlanoSemana.weekdayIndex(day) + 1)) {
        firstDay = day;
        break;
      }
    }
    if (firstDay == null) {
      return null;
    }
    if (wanted < firstDay) {
      return firstDay;
    }
    if (wanted > janela.fim) {
      return janela.fim;
    }
    for (Date day = wanted; day >= firstDay; day = day.addDays(-1)) {
      if (days.contains(LOBA_AC_PlanoSemana.weekdayIndex(day) + 1)) {
        return day;
      }
    }
    return firstDay;
  }

  // ─── No next step and de-duplication ─────────────────────────────────

  /** R9: keeps, for rows that ask for it, the items whose linked record has no open task and no future event. */
  private static List<LOBA_AC_PlanoSemana.Item> withoutNextStep(
    List<LOBA_AC_PlanoSemana.Item> items,
    Set<Integer> checked,
    LOBA_AC_PlanoJanela janela
  ) {
    Set<Id> ids = new Set<Id>();
    for (Integer position : checked) {
      ids.add(key(items[position]));
    }
    ids.remove(null);
    Set<Id> busy = new Set<Id>();
    if (!ids.isEmpty()) {
      for (Task open : [
        SELECT WhatId, WhoId
        FROM Task
        WHERE IsClosed = FALSE AND (WhatId IN :ids OR WhoId IN :ids)
        WITH USER_MODE
        LIMIT 10000
      ]) {
        busy.add(open.WhatId);
        busy.add(open.WhoId);
      }
      Datetime now = janela.agora;
      for (Event ahead : [
        SELECT WhatId, WhoId
        FROM Event
        WHERE StartDateTime >= :now AND (WhatId IN :ids OR WhoId IN :ids)
        WITH USER_MODE
        LIMIT 10000
      ]) {
        busy.add(ahead.WhatId);
        busy.add(ahead.WhoId);
      }
    }
    List<LOBA_AC_PlanoSemana.Item> kept = new List<LOBA_AC_PlanoSemana.Item>();
    for (Integer i = 0; i < items.size(); i++) {
      Id linked = key(items[i]);
      if (!checked.contains(i) || linked == null || !busy.contains(linked)) {
        kept.add(items[i]);
      }
    }
    return kept;
  }

  /** R10: one item per linked record; the first (lowest order) wins and the next one's reason is added to its own. */
  private static List<LOBA_AC_PlanoSemana.Item> deduplicate(
    List<LOBA_AC_PlanoSemana.Item> items
  ) {
    List<LOBA_AC_PlanoSemana.Item> kept = new List<LOBA_AC_PlanoSemana.Item>();
    Map<Id, LOBA_AC_PlanoSemana.Item> winners = new Map<Id, LOBA_AC_PlanoSemana.Item>();
    Set<Id> merged = new Set<Id>();
    for (LOBA_AC_PlanoSemana.Item item : items) {
      Id linked = key(item);
      LOBA_AC_PlanoSemana.Item winner = linked == null
        ? null
        : winners.get(linked);
      if (winner == null) {
        kept.add(item);
        if (linked != null) {
          winners.put(linked, item);
        }
      } else if (merged.add(linked)) {
        String reason = item.motivo;
        String own = winner.motivo;
        if (String.isNotBlank(reason) && reason != own) {
          winner.motivo = String.isBlank(own)
            ? reason
            : own + SEPARATOR + reason;
        }
      }
    }
    return kept;
  }

  /** The linked record of an item: its whatId, else its whoId. */
  private static Id key(LOBA_AC_PlanoSemana.Item item) {
    return item.whatId != null ? item.whatId : item.whoId;
  }
}
