/**
 * Agent action "LOBA Criar tarefa" (Passo 6, task 5): one task, one meeting or the log of an interaction that already
 * happened, from the rep's own words ("liga ao Rui Matos amanhã às 10h", "reunião com o Nuno Valente quinta às 15h",
 * "liguei ao Rui, aceitou rever a proposta"), on a deal or an account.
 *
 * Two steps, so a misunderstanding never becomes a record: without confirmar it resolves everything (the deal or
 * account, the contact — the deal's decision-maker when none is named —, the day and the hour), checks holidays,
 * weekends and clashes in the calendar, and returns the summary to confirm plus the request (JSON) the agent keeps;
 * with confirmar it creates exactly that request. Days and hours are read in Apex (LOBA_DataHora), never computed by
 * the model. A log is a completed task, so it counts as activity for the risk and the alerts. User mode.
 *
 * @example
 * "Marca uma reunião com o Nuno Valente quinta às 15h" → tipo "reunião", data "quinta", hora "15h",
 *   relacionado "Cervejaria Ramiro", contacto "Nuno Valente", confirmar false
 * "Sim" → pedido = the request returned, confirmar true
 */
public with sharing class LOBA_CriarTarefa {
  private static final String KIND_TASK = LOBA_PedidoRegisto.KIND_TASK;
  private static final String KIND_MEETING = LOBA_PedidoRegisto.KIND_MEETING;
  private static final String KIND_LOG = LOBA_PedidoRegisto.KIND_LOG;
  private static final Integer MAX_CLASHES = 2;

  /**
   * What to prepare, or the prepared request to create.
   */
  public class Request {
    @InvocableVariable(
      label='Confirmar'
      description='Falso: prepara e mostra o resumo. Verdadeiro: cria o pedido preparado, depois do OK do comercial'
    )
    public Boolean confirmar;
    @InvocableVariable(
      label='Pedido'
      description='O pedido (JSON) preparado antes por esta ação, para criar'
    )
    public String pedido;
    @InvocableVariable(
      label='Tipo'
      description='tarefa, reunião (ou visita) ou registo de algo que já aconteceu'
    )
    public String tipo;
    @InvocableVariable(
      label='Canal'
      description='telefone, WhatsApp, email ou presencial'
    )
    public String canal;
    @InvocableVariable(
      label='Assunto'
      description='O que fazer, nas palavras do comercial; vazio para o assunto por omissão'
    )
    public String assunto;
    @InvocableVariable(
      label='Dia'
      description='O dia nas palavras do comercial: hoje, amanhã, quinta, dia 22, 22/10'
    )
    public String data;
    @InvocableVariable(
      label='Hora'
      description='A hora nas palavras do comercial: 15h, 15:30, 3 da tarde'
    )
    public String hora;
    @InvocableVariable(
      label='Cliente'
      description='A oportunidade ou a conta, pelo nome ou Id'
    )
    public String relacionado;
    @InvocableVariable(
      label='Contacto'
      description='O nome do contacto; vazio para o decisor da oportunidade'
    )
    public String contacto;
    @InvocableVariable(
      label='Nota'
      description='Uma nota, ou o resumo do que aconteceu'
    )
    public String nota;
  }

  /**
   * The summary to confirm, or what was created.
   */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso;
    @InvocableVariable(
      label='Erro'
      description='O que falta ou o que está errado, para perguntar ao comercial'
    )
    public String erro;
    @InvocableVariable(
      label='Resumo'
      description='O que vai ser criado (para confirmar) ou o que foi criado'
    )
    public String resumo;
    @InvocableVariable(
      label='Pedido'
      description='O pedido preparado (JSON), guardado para a confirmação'
    )
    public String pedido;
    @InvocableVariable(
      label='Candidatos'
      description='Uma opção por linha quando o cliente ou o contacto não é único'
    )
    public String candidatos;
    @InvocableVariable(label='Id do registo')
    public Id registoId;
  }

  /**
   * Prepares or creates each request for the running user.
   * @param requests What to prepare, or what to create
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA Criar tarefa'
    description='Cria, depois do OK do comercial, uma tarefa, uma reunião ou o registo de uma interação que já aconteceu, numa oportunidade ou conta. Sem confirmar só prepara: diz o que vai criar e avisa de feriados e sobreposições.'
    category='LOBA'
  )
  public static List<Response> criar(List<Request> requests) {
    Date today = Date.today();
    Datetime now = Datetime.now();
    List<Work> works = new List<Work>();
    for (Request request : requests) {
      works.add(new Work(request, today, now));
    }
    resolve(works);
    warn(works);
    create(works);
    List<Response> responses = new List<Response>();
    for (Work work : works) {
      responses.add(work.response(today));
    }
    return responses;
  }

  // ─── Resolve: deal or account, contact, address ─────────────────────

  private static void resolve(List<Work> works) {
    List<String> terms = new List<String>();
    for (Work work : works) {
      if (work.preparing()) {
        terms.add(work.relatedText);
      }
    }
    if (terms.isEmpty()) {
      return;
    }
    Map<String, LOBA_Pesquisa.Matches> deals = LOBA_Pesquisa.opportunities(
      terms
    );
    List<String> accountTerms = new List<String>();
    for (Work work : works) {
      if (work.preparing()) {
        work.pickDeal(deals.get(work.relatedText));
        if (work.preparing() && work.opportunityId == null) {
          accountTerms.add(work.relatedText);
        }
      }
    }
    Map<String, LOBA_Pesquisa.Matches> accounts = accountTerms.isEmpty()
      ? new Map<String, LOBA_Pesquisa.Matches>()
      : LOBA_Pesquisa.accounts(accountTerms);
    Set<Id> opportunityIds = new Set<Id>();
    for (Work work : works) {
      if (work.preparing() && work.opportunityId == null) {
        work.pickAccount(accounts.get(work.relatedText));
      }
      if (work.preparing() && work.opportunityId != null) {
        opportunityIds.add(work.opportunityId);
      }
    }
    Map<Id, Opportunity> opportunities = LOBA_CalendarSelector.selectOpportunities(
      opportunityIds
    );
    Set<Id> accountIds = new Set<Id>();
    for (Work work : works) {
      if (work.preparing()) {
        work.useDeal(opportunities.get(work.opportunityId));
        accountIds.add(work.accountId);
      }
    }
    Map<Id, Account> addresses = LOBA_CalendarSelector.selectAddresses(
      accountIds
    );
    // The rep may name someone at the group: the Conta-mãe's contacts count too.
    Set<Id> contactAccountIds = new Set<Id>(accountIds);
    for (Account record : addresses.values()) {
      if (record.ParentId != null) {
        contactAccountIds.add(record.ParentId);
      }
    }
    Map<Id, List<Contact>> contactsByAccount = new Map<Id, List<Contact>>();
    for (
      Contact person : LOBA_CalendarSelector.selectContacts(contactAccountIds)
    ) {
      if (!contactsByAccount.containsKey(person.AccountId)) {
        contactsByAccount.put(person.AccountId, new List<Contact>());
      }
      contactsByAccount.get(person.AccountId).add(person);
    }
    Map<Id, List<Contact>> dealContacts = LOBA_CalendarSelector.selectDealContacts(
      opportunityIds
    );
    Map<Id, Contact> decisionMakers = LOBA_CalendarSelector.selectDecisionMakers(
      opportunityIds
    );
    for (Work work : works) {
      if (work.preparing()) {
        Account account = addresses.get(work.accountId);
        work.build(
          account,
          contactsOf(
            new List<List<Contact>>{
              contactsByAccount.get(work.accountId),
              dealContacts.get(work.opportunityId),
              contactsByAccount.get(account?.ParentId)
            }
          ),
          decisionMakers.get(work.opportunityId)
        );
      }
    }
  }

  /**
   * The people the rep may name, each once: the account's own contacts, then everyone with a role on the deal
   * (a group's buyer sits on the Entidade), then the Conta-mãe's contacts.
   */
  private static List<Contact> contactsOf(List<List<Contact>> sources) {
    List<Contact> people = new List<Contact>();
    Set<Id> seen = new Set<Id>();
    for (List<Contact> source : sources) {
      for (Contact person : source ?? new List<Contact>()) {
        if (seen.add(person.Id)) {
          people.add(person);
        }
      }
    }
    return people;
  }

  // ─── Warn: holidays, weekends, clashes ───────────────────────────────

  private static void warn(List<Work> works) {
    Date firstDay;
    Date lastDay;
    Datetime firstStart;
    Datetime lastEnd;
    for (Work work : works) {
      if (!work.preparing() || work.kind == KIND_LOG) {
        continue;
      }
      Date day = work.pedido.dia;
      firstDay = firstDay == null || day < firstDay ? day : firstDay;
      lastDay = lastDay == null || day > lastDay ? day : lastDay;
      if (work.kind == KIND_MEETING) {
        Datetime starts = work.pedido.starts();
        Datetime ends = starts.addMinutes(LOBA_PedidoRegisto.MEETING_MINUTES);
        firstStart = firstStart == null ||
          starts < firstStart
          ? starts
          : firstStart;
        lastEnd = lastEnd == null || ends > lastEnd ? ends : lastEnd;
      }
    }
    if (firstDay == null) {
      return;
    }
    Map<Date, String> holidays = LOBA_Feriados.holidays(firstDay, lastDay);
    List<Event> events = firstStart == null
      ? new List<Event>()
      : LOBA_CalendarSelector.selectOverlapping(
          UserInfo.getUserId(),
          firstStart,
          lastEnd
        );
    for (Work work : works) {
      if (work.preparing() && work.kind != KIND_LOG) {
        work.addWarnings(holidays, events);
      }
    }
  }

  // ─── Create ──────────────────────────────────────────────────────────

  private static void create(List<Work> works) {
    List<SObject> records = new List<SObject>();
    List<Work> creating = new List<Work>();
    for (Work work : works) {
      if (work.confirm && work.error == null) {
        records.add(work.pedido.toRecord());
        creating.add(work);
      }
    }
    if (records.isEmpty()) {
      return;
    }
    List<Database.SaveResult> results = Database.insert(
      records,
      false,
      AccessLevel.USER_MODE
    );
    for (Integer i = 0; i < results.size(); i++) {
      if (results[i].isSuccess()) {
        creating[i].createdId = results[i].getId();
      } else {
        creating[i].error =
          'Não consegui criar: ' + results[i].getErrors()[0].getMessage();
      }
    }
  }

  // ─── Reading the rep's words ─────────────────────────────────────────

  /** tarefa, reunião or registo; null when the words say none of them. */
  @TestVisible
  private static String kindOf(String text) {
    String words = LOBA_Pesquisa.plain(text);
    if (String.isBlank(words)) {
      return null;
    }
    if (
      containsAny(
        words,
        new List<String>{
          'regist',
          'liguei',
          'falei',
          'estive',
          'enviei',
          'visitei',
          'aconteceu',
          'feit'
        }
      )
    ) {
      return KIND_LOG;
    }
    if (
      containsAny(
        words,
        new List<String>{ 'reuni', 'visita', 'encontro', 'evento' }
      )
    ) {
      return KIND_MEETING;
    }
    if (
      containsAny(
        words,
        new List<String>{
          'tarefa',
          'ligar',
          'chamada',
          'lembr',
          'contactar',
          'enviar',
          'whatsapp',
          'email',
          'mensagem'
        }
      )
    ) {
      return KIND_TASK;
    }
    return null;
  }

  /** Telefone, WhatsApp, Email or Presencial; null when the words say none. */
  @TestVisible
  private static String channelOf(String text) {
    String words = LOBA_Pesquisa.plain(text);
    if (containsAny(words, new List<String>{ 'whats' })) {
      return LOBA_PlaneadorSemana.CHANNEL_WHATSAPP;
    }
    if (containsAny(words, new List<String>{ 'mail' })) {
      return LOBA_PlaneadorSemana.CHANNEL_EMAIL;
    }
    if (
      containsAny(
        words,
        new List<String>{ 'telef', 'telem', 'chamada', 'ligar', 'liguei' }
      )
    ) {
      return LOBA_PlaneadorSemana.CHANNEL_PHONE;
    }
    if (
      containsAny(
        words,
        new List<String>{ 'presencial', 'visita', 'pessoal', 'estive' }
      )
    ) {
      return LOBA_PlaneadorSemana.CHANNEL_IN_PERSON;
    }
    return null;
  }

  private static Boolean containsAny(String words, List<String> parts) {
    for (String part : parts) {
      if (words.contains(part)) {
        return true;
      }
    }
    return false;
  }

  /**
   * Default subject, or the rep's own words with the account: "Ligar a Rui Matos · Grande Real", "Reunião com … · …",
   * "Visita · …", "Chamada com … · …".
   */
  @TestVisible
  private static String subjectFor(
    String kind,
    String channel,
    String ownWords,
    String contactName,
    String accountName
  ) {
    if (String.isNotBlank(ownWords) && !restatesTheAction(ownWords)) {
      String text = ownWords.normalizeSpace();
      return text.left(1).toUpperCase() +
        text.substring(1) +
        ' · ' +
        accountName;
    }
    String what;
    if (kind == KIND_MEETING) {
      what = channel == LOBA_PlaneadorSemana.CHANNEL_IN_PERSON
        ? 'Visita'
        : 'Reunião';
    } else if (kind == KIND_LOG) {
      what = new Map<String, String>{
          LOBA_PlaneadorSemana.CHANNEL_PHONE => 'Chamada',
          LOBA_PlaneadorSemana.CHANNEL_WHATSAPP => 'WhatsApp',
          LOBA_PlaneadorSemana.CHANNEL_EMAIL => 'Email',
          LOBA_PlaneadorSemana.CHANNEL_IN_PERSON => 'Visita'
        }
        .get(channel) ?? 'Contacto';
    } else {
      what = new Map<String, String>{
          LOBA_PlaneadorSemana.CHANNEL_PHONE => 'Ligar',
          LOBA_PlaneadorSemana.CHANNEL_WHATSAPP => 'WhatsApp',
          LOBA_PlaneadorSemana.CHANNEL_EMAIL => 'Email',
          LOBA_PlaneadorSemana.CHANNEL_IN_PERSON => 'Marcar visita'
        }
        .get(channel) ?? 'Tarefa';
    }
    if (contactName == null || (kind == KIND_MEETING && what == 'Visita')) {
      return what + ' · ' + accountName;
    }
    String link = kind == KIND_TASK &&
      what != 'Tarefa' &&
      what != 'Marcar visita'
      ? ' a '
      : ' com ';
    return what + link + contactName + ' · ' + accountName;
  }

  /**
   * Whether the rep's (or the model's) subject only restates the action ("ligação ao Rui", "reunião com o Nuno",
   * "registo da chamada"): then the clean default subject is better. A concrete action ("enviar catálogo") stays.
   */
  @TestVisible
  private static Boolean restatesTheAction(String ownWords) {
    String words = LOBA_Pesquisa.plain(ownWords);
    for (
      String start : new List<String>{
        'liga',
        'chamada',
        'telefonar',
        'reuni',
        'visita',
        'contact',
        'regist',
        'whatsapp',
        'mensagem',
        'tarefa'
      }
    ) {
      if (words.startsWith(start)) {
        return true;
      }
    }
    return false;
  }

  // ─── One request ─────────────────────────────────────────────────────

  /**
   * One request, from the rep's words to the record.
   */
  private class Work {
    Request request;
    Boolean confirm;
    String error;
    String candidates;
    String kind;
    String channel;
    Date day;
    Time clock;
    String relatedText;
    Id opportunityId;
    Id accountId;
    String relatedLabel;
    String accountName;
    LOBA_PedidoRegisto pedido;
    Id createdId;

    Work(Request request, Date today, Datetime now) {
      this.request = request;
      this.confirm = request.confirmar == true;
      if (confirm) {
        readPrepared(today, now);
      } else {
        readWords(today, now);
      }
    }

    Boolean preparing() {
      return !confirm && error == null;
    }

    void readPrepared(Date today, Datetime now) {
      if (String.isBlank(request.pedido)) {
        error = 'Não tenho nada preparado para criar: diz-me primeiro o que queres marcar ou registar.';
        return;
      }
      try {
        pedido = LOBA_PedidoRegisto.fromJson(request.pedido);
      } catch (JSONException e) {
        error = 'O pedido preparado não é válido: diz-me outra vez o que queres criar.';
        return;
      }
      kind = pedido.tipo;
      if (kind == KIND_MEETING && pedido.starts() < now) {
        error = 'A hora dessa reunião já passou: escolhe outra.';
      } else if (kind == KIND_TASK && pedido.dia < today) {
        error = 'O dia dessa tarefa já passou: escolhe hoje ou um dia à frente.';
      }
    }

    void readWords(Date today, Datetime now) {
      kind = kindOf(request.tipo);
      if (kind == null) {
        error = 'Diz se é uma tarefa, uma reunião ou o registo de algo que já fizeste.';
        return;
      }
      channel = channelOf(request.canal) ?? channelOf(request.tipo) ??
        channelOf(request.assunto);
      relatedText = (request.relacionado ?? '').trim();
      if (relatedText == '') {
        error = 'Com que cliente é? Diz o nome da oportunidade ou da conta.';
        return;
      }
      try {
        day = LOBA_DataHora.parseDay(
          request.data,
          today,
          kind == KIND_LOG
            ? LOBA_DataHora.Direction.PAST
            : LOBA_DataHora.Direction.FUTURE
        );
      } catch (TypeException e) {
        error =
          'Não percebi o dia «' +
          request.data +
          '»: diz por exemplo amanhã, quinta ou 22/10.';
        return;
      }
      try {
        clock = LOBA_DataHora.parseTime(request.hora);
      } catch (TypeException e) {
        error =
          'Não percebi a hora «' +
          request.hora +
          '»: diz por exemplo 15h ou 15:30.';
        return;
      }
      checkWhen(today, now);
    }

    void checkWhen(Date today, Datetime now) {
      if (kind == KIND_MEETING && (day == null || clock == null)) {
        error =
          'Para marcar a reunião preciso ' +
          (day == null &&
            clock == null
            ? 'do dia e da hora.'
            : (day == null ? 'do dia.' : 'da hora.'));
        return;
      }
      day = day ?? today;
      if (kind == KIND_LOG && day > today) {
        error = 'Um registo é de algo que já aconteceu: diz hoje ou um dia que já passou.';
      } else if (kind == KIND_TASK && day < today) {
        error = 'Esse dia já passou: escolhe hoje ou um dia à frente.';
      } else if (
        kind == KIND_MEETING &&
        LOBA_DataHora.lisbon(day, clock) < now
      ) {
        error = 'Essa hora já passou: escolhe outra.';
      }
    }

    void pickDeal(LOBA_Pesquisa.Matches matches) {
      if (matches == null || matches.ids.isEmpty()) {
        return;
      }
      if (matches.ids.size() == 1) {
        opportunityId = matches.ids[0];
        return;
      }
      error =
        'Há mais do que uma oportunidade para «' +
        relatedText +
        '»: diz qual é.';
      candidates = String.join(matches.labels, '\n');
    }

    void pickAccount(LOBA_Pesquisa.Matches matches) {
      if (matches == null || matches.ids.isEmpty()) {
        error =
          'Não encontrei «' +
          relatedText +
          '» nas tuas oportunidades abertas nem nas tuas contas.';
        return;
      }
      if (matches.ids.size() > 1) {
        error =
          'Há mais do que uma conta para «' +
          relatedText +
          '»: diz qual é.';
        candidates = String.join(matches.labels, '\n');
        return;
      }
      accountId = matches.ids[0];
    }

    void useDeal(Opportunity deal) {
      if (opportunityId == null) {
        return;
      }
      if (deal == null) {
        error = 'Não tenho acesso à oportunidade «' + relatedText + '».';
        return;
      }
      accountId = deal.AccountId;
      relatedLabel = 'oportunidade ' + deal.Name;
    }

    void build(Account account, List<Contact> contacts, Contact decisionMaker) {
      if (error != null) {
        return;
      }
      accountName = account?.Name ?? relatedText;
      if (opportunityId == null) {
        relatedLabel = 'conta ' + accountName;
      }
      Contact person = pickContact(contacts, decisionMaker);
      if (error != null) {
        return;
      }
      pedido = new LOBA_PedidoRegisto();
      pedido.tipo = kind;
      // The contact's preferred channel only shapes a task ("contactar o Rui" → "Ligar a Rui Matos"); a meeting or a
      // log follows what the rep said ("reunião" stays a meeting even if the contact prefers in person).
      pedido.canal = channel ??
        (kind == KIND_TASK &&
          person != null
          ? person.LOBA_Canal_Preferido__c
          : null);
      pedido.assunto = subjectFor(
        kind,
        pedido.canal,
        request.assunto,
        person?.Name,
        accountName
      );
      pedido.relacionadoId = opportunityId ?? accountId;
      pedido.relacionado = relatedLabel;
      pedido.conta = accountName;
      pedido.contactoId = person?.Id;
      pedido.contacto = person?.Name;
      pedido.dia = day;
      pedido.hora = clock == null
        ? null
        : String.valueOf(clock.hour()).leftPad(2, '0') +
          ':' +
          String.valueOf(clock.minute()).leftPad(2, '0');
      pedido.local = kind == KIND_MEETING
        ? LOBA_CalendarSelector.addressOf(account)
        : null;
      pedido.nota = String.isBlank(request.nota) ? null : request.nota.trim();
    }

    /** The contact named, among the people of the account and deal (contactsOf); when none is named, the deal's decision-maker. */
    Contact pickContact(List<Contact> contacts, Contact decisionMaker) {
      String wanted = LOBA_Pesquisa.plain(request.contacto);
      if (String.isBlank(wanted)) {
        return decisionMaker;
      }
      List<Contact> found = new List<Contact>();
      List<String> names = new List<String>();
      for (Contact person : contacts) {
        names.add(person.Name);
        if (matchesName(LOBA_Pesquisa.plain(person.Name), wanted)) {
          found.add(person);
        }
      }
      if (found.size() == 1) {
        return found[0];
      }
      if (found.isEmpty()) {
        error =
          'Não encontrei «' +
          request.contacto +
          '» nos contactos de ' +
          accountName +
          (names.isEmpty() ? ' (não tem contactos).' : ': diz qual é.');
        candidates = names.isEmpty() ? null : String.join(names, '\n');
        return null;
      }
      List<String> foundNames = new List<String>();
      for (Contact person : found) {
        foundNames.add(person.Name);
      }
      error =
        'Há mais do que um «' +
        request.contacto +
        '» em ' +
        accountName +
        ': diz qual é.';
      candidates = String.join(foundNames, '\n');
      return null;
    }

    void addWarnings(Map<Date, String> holidays, List<Event> events) {
      Date onDay = pedido.dia;
      String dayText = LOBA_OpportunityContextFormatter.formatDate(onDay)
        .left(5);
      if (holidays.containsKey(onDay)) {
        pedido.avisos.add(dayText + ' é feriado (' + holidays.get(onDay) + ')');
      } else if (LOBA_PlanoSemana.weekdayIndex(onDay) > 4) {
        pedido.avisos.add(dayText + ' é ' + LOBA_DataHora.weekdayName(onDay));
      }
      if (kind != KIND_MEETING) {
        return;
      }
      Datetime starts = pedido.starts();
      Datetime ends = starts.addMinutes(LOBA_PedidoRegisto.MEETING_MINUTES);
      Integer clashes = 0;
      for (Event busy : events) {
        if (
          clashes < MAX_CLASHES &&
          busy.StartDateTime < ends &&
          busy.EndDateTime > starts
        ) {
          pedido.avisos.add(
            'nessa hora já tens «' +
              busy.Subject +
              '» (' +
              (busy.IsAllDayEvent
                ? 'dia inteiro'
                : LOBA_DataHora.lisbonTime(busy.StartDateTime) +
                  '–' +
                  LOBA_DataHora.lisbonTime(busy.EndDateTime)) +
              ')'
          );
          clashes++;
        }
      }
    }

    Response response(Date today) {
      Response response = new Response();
      if (error != null) {
        response.sucesso = false;
        response.erro = error;
        response.candidatos = candidates;
        return response;
      }
      response.sucesso = true;
      if (confirm) {
        response.resumo = pedido.done(today);
        response.registoId = createdId;
      } else {
        response.resumo = pedido.preview(today);
        response.pedido = pedido.toJson();
      }
      return response;
    }
  }

  /** Every word the rep said is the start of a word of the name ("rui" → "rui matos", "n valente" → "nuno valente"). */
  private static Boolean matchesName(String name, String wanted) {
    List<String> nameWords = name.split(' ');
    for (String word : wanted.split(' ')) {
      Boolean hit = false;
      for (String part : nameWords) {
        hit = hit || part.startsWith(word);
      }
      if (!hit) {
        return false;
      }
    }
    return true;
  }
}
