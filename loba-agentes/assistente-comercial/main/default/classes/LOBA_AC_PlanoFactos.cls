/**
 * Everything the week planner reads besides the source rows: the holidays of the week, the rep's busy periods, the
 * records that already have something in the week, and the people behind the candidates (the decision-maker of a
 * deal, the preferred channel of a contact, which decides an «Auto» item). LOBA_AC_PlaneadorSemana is pure; this class
 * is the one that reads the org for it. At most six queries, whatever the number of candidates, all in user mode.
 *
 * @example
 * LOBA_AC_PlanoFactos.Entrada input = LOBA_AC_PlanoFactos.carregar(window, LOBA_AC_PlanoFontes.carregar(window));
 * LOBA_AC_PlanoSemana plan = LOBA_AC_PlaneadorSemana.planear(input);
 */
public with sharing class LOBA_AC_PlanoFactos {
  private static final String OPPORTUNITY_PREFIX = Opportunity.SObjectType.getDescribe()
    .getKeyPrefix();
  private static final String CONTACT_PREFIX = Contact.SObjectType.getDescribe()
    .getKeyPrefix();
  private static final String FREE = 'Free';
  private static final Integer MAX_ROWS = 2000;

  /** A busy period of the rep: an event that is not all-day and does not show as free. */
  public class Ocupado {
    /** Start. */
    public Datetime inicio;
    /** End. */
    public Datetime fim;

    /** An empty period; fill inicio and fim. */
    public Ocupado() {
      // Fields are filled by the caller.
    }

    /**
     * @param inicio Start
     * @param fim End
     */
    public Ocupado(Datetime inicio, Datetime fim) {
      this.inicio = inicio;
      this.fim = fim;
    }
  }

  /** Everything the planner needs; built by hand in the planner's tests. */
  public class Entrada {
    /** The days of the request. */
    public LOBA_AC_PlanoJanela janela;
    /** Items to place, with the action resolved (never Auto). */
    public List<LOBA_AC_PlanoSemana.Item> candidatos = new List<LOBA_AC_PlanoSemana.Item>();
    /** Reminders: dated, shown and never placed. */
    public List<LOBA_AC_PlanoSemana.Item> lembretes = new List<LOBA_AC_PlanoSemana.Item>();
    /** The rep's busy periods in the week. */
    public List<Ocupado> ocupados = new List<Ocupado>();
    /** Holidays between the first day and Sunday (LOBA_AC_Feriados.holidays). */
    public Map<Date, String> feriados = new Map<Date, String>();
    /** Ids (whatId, whoId) that already have an open task or a meeting in the week. */
    public Set<Id> jaMarcados = new Set<Id>();
  }

  private LOBA_AC_PlanoFactos() {
    // Static methods only.
  }

  /**
   * Completes the source result and reads the rest of the facts.
   * @param janela The days of the request
   * @param fontes What the active rows gave
   * @return The input of the planner
   */
  public static Entrada carregar(
    LOBA_AC_PlanoJanela janela,
    LOBA_AC_PlanoFontes.Resultado fontes
  ) {
    Entrada input = new Entrada();
    input.janela = janela;
    input.candidatos = fontes.candidatos;
    input.lembretes = fontes.lembretes;
    input.feriados = LOBA_AC_Feriados.holidays(
      janela.primeiroDia,
      janela.domingo
    );
    completePeople(input.candidatos);
    readCalendar(input, fontes.registosFonte);
    return input;
  }

  // ─── People: decision-maker, channel, Auto ──────────────────────────

  /** The decision-maker of deals with no person, the contacts' names and channels, and Auto resolved. */
  private static void completePeople(List<LOBA_AC_PlanoSemana.Item> items) {
    Set<Id> deals = new Set<Id>();
    for (LOBA_AC_PlanoSemana.Item item : items) {
      if (item.whoId == null && isKind(item.whatId, OPPORTUNITY_PREFIX)) {
        deals.add(item.whatId);
      }
    }
    Map<Id, Contact> makers = deals.isEmpty()
      ? new Map<Id, Contact>()
      : LOBA_AC_CalendarSelector.selectDecisionMakers(deals);
    Set<Id> contacts = new Set<Id>();
    for (LOBA_AC_PlanoSemana.Item item : items) {
      // A role whose contact the rep cannot read is stored as null: no contact then, never a failure.
      Contact maker = makers.get(item.whatId);
      if (item.whoId == null && maker != null) {
        item.whoId = maker.Id;
        item.contacto = maker.Name;
      }
      if (
        isKind(item.whoId, CONTACT_PREFIX) &&
        (item.acao == LOBA_AC_FontePlano.AUTO || String.isBlank(item.contacto))
      ) {
        contacts.add(item.whoId);
      }
    }
    Map<Id, Contact> people = readContacts(contacts);
    for (LOBA_AC_PlanoSemana.Item item : items) {
      Contact person = people.get(item.whoId);
      if (person != null && String.isBlank(item.contacto)) {
        item.contacto = person.Name;
      }
      if (item.acao == LOBA_AC_FontePlano.AUTO || String.isBlank(item.acao)) {
        item.acao = resolve(channelOf(person));
      }
    }
  }

  /**
   * The action an Auto item becomes (R8): a visit for the visit channel, a message for the message channel, else a call.
   * @param channel The contact's channel API value, or null
   * @return Visita, Mensagem or Chamada
   */
  @TestVisible
  private static String resolve(String channel) {
    if (String.isNotBlank(channel)) {
      if (channel.equalsIgnoreCase(LOBA_AC_PlanoConfig.channelVisit())) {
        return LOBA_AC_FontePlano.VISITA;
      }
      if (channel.equalsIgnoreCase(LOBA_AC_PlanoConfig.channelMessage())) {
        return LOBA_AC_FontePlano.MENSAGEM;
      }
    }
    return LOBA_AC_FontePlano.CHAMADA;
  }

  /** The value of the configured channel field on a contact; null when absent or the field is not readable. */
  private static String channelOf(Contact person) {
    if (person == null) {
      return null;
    }
    String field = LOBA_AC_PlanoConfig.channelField();
    return channelFieldOk(field) && person.get(field) != null
      ? String.valueOf(person.get(field))
      : null;
  }

  /** Whether the channel key names an accessible Contact field. */
  private static Boolean channelFieldOk(String field) {
    Schema.SObjectField found = Contact.SObjectType.getDescribe()
      .fields.getMap()
      .get(field);
    return found != null && found.getDescribe().isAccessible();
  }

  /** Name and channel of some contacts, in user mode; the channel is read only when it is a readable field. */
  private static Map<Id, Contact> readContacts(Set<Id> ids) {
    if (ids.isEmpty()) {
      return new Map<Id, Contact>();
    }
    String field = LOBA_AC_PlanoConfig.channelField();
    String soql =
      'SELECT Id, Name' +
      (channelFieldOk(field) &&
        field != 'Name' &&
        field != 'Id'
        ? ', ' + String.escapeSingleQuotes(field)
        : '') +
      ' FROM Contact WHERE Id IN :ids';
    return new Map<Id, Contact>(
      (List<Contact>) Database.queryWithBinds(
        soql,
        new Map<String, Object>{ 'ids' => ids },
        AccessLevel.USER_MODE
      )
    );
  }

  private static Boolean isKind(Id record, String prefix) {
    return record != null && String.valueOf(record).startsWith(prefix);
  }

  // ─── Calendar: busy periods and what is already planned ──────────────

  /** One query on the rep's events of the week (busy periods and, when skipping, already planned) and one on his open tasks (only when skipping what is already planned). */
  private static void readCalendar(Entrada input, Set<Id> sourceRecords) {
    LOBA_AC_PlanoJanela window = input.janela;
    Id me = UserInfo.getUserId();
    Time midnight = Time.newInstance(0, 0, 0, 0);
    Datetime weekStart = LOBA_AC_DataHora.inZone(window.segunda, midnight);
    Datetime weekEnd = LOBA_AC_DataHora.inZone(
      window.domingo.addDays(1),
      midnight
    );
    Datetime busyFrom = LOBA_AC_DataHora.inZone(window.primeiroDia, midnight);
    Datetime plannedTo = LOBA_AC_DataHora.inZone(
      window.fim.addDays(1),
      midnight
    );
    Boolean track = LOBA_AC_PlanoConfig.skipAlreadyPlanned();
    for (Event meeting : [
      SELECT
        Id,
        WhatId,
        WhoId,
        StartDateTime,
        EndDateTime,
        IsAllDayEvent,
        ShowAs
      FROM Event
      WHERE
        OwnerId = :me
        AND StartDateTime < :weekEnd
        AND EndDateTime > :weekStart
      WITH USER_MODE
      ORDER BY StartDateTime
      LIMIT :MAX_ROWS
    ]) {
      if (
        !meeting.IsAllDayEvent &&
        meeting.ShowAs != FREE &&
        meeting.EndDateTime > busyFrom
      ) {
        input.ocupados.add(
          new Ocupado(meeting.StartDateTime, meeting.EndDateTime)
        );
      }
      if (
        track &&
        meeting.StartDateTime >= weekStart &&
        meeting.StartDateTime < plannedTo &&
        !sourceRecords.contains(meeting.Id)
      ) {
        addLinks(input.jaMarcados, meeting.WhatId, meeting.WhoId);
      }
    }
    if (!track) {
      return;
    }
    for (Task pending : [
      SELECT Id, WhatId, WhoId
      FROM Task
      WHERE
        OwnerId = :me
        AND IsClosed = FALSE
        AND ActivityDate >= :window.segunda
        AND ActivityDate <= :window.fim
      WITH USER_MODE
      LIMIT :MAX_ROWS
    ]) {
      if (!sourceRecords.contains(pending.Id)) {
        addLinks(input.jaMarcados, pending.WhatId, pending.WhoId);
      }
    }
  }

  private static void addLinks(Set<Id> ids, Id whatId, Id whoId) {
    if (whatId != null) {
      ids.add(whatId);
    }
    if (whoId != null) {
      ids.add(whoId);
    }
  }
}
