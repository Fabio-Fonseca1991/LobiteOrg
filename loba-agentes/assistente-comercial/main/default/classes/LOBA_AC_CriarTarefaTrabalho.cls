/**
 * One request to "LOBA Criar tarefa" (LOBA_AC_CriarTarefa), from the rep's words to the record: reads the kind, the day
 * and the hour (LOBA_AC_DataHora) or the prepared request, takes the deal or account and the contact the action resolved,
 * builds the request to confirm (LOBA_AC_PedidoRegisto) with its warnings, and answers.
 */
public with sharing class LOBA_AC_CriarTarefaTrabalho {
  private static final String KIND_TASK = LOBA_AC_PedidoRegisto.KIND_TASK;
  private static final String KIND_MEETING = LOBA_AC_PedidoRegisto.KIND_MEETING;
  private static final String KIND_LOG = LOBA_AC_PedidoRegisto.KIND_LOG;
  private static final Integer MAX_CLASHES = 2;

  public LOBA_AC_CriarTarefa.Request request;
  public Boolean confirm;
  public String error;
  public String candidates;
  public String kind;
  public String channel;
  public Date day;
  public Time clock;
  public String relatedText;
  /** The client's name came in the contact slot (nobody has that name): relatedText holds it, and no person was named. */
  public Boolean clientFromContact = false;
  public Id opportunityId;
  public Id accountId;
  public String relatedLabel;
  public String accountName;
  public LOBA_AC_PedidoRegisto pedido;
  public Id createdId;

  /**
   * Reads one request: the prepared one to create, or the rep's words to prepare.
   * @param request The request
   * @param today Today
   * @param now Now
   */
  public LOBA_AC_CriarTarefaTrabalho(
    LOBA_AC_CriarTarefa.Request request,
    Date today,
    Datetime now
  ) {
    this.request = request;
    this.confirm = request.confirmar == true;
    if (confirm) {
      readPrepared(today, now);
    } else {
      readWords(today, now);
    }
  }

  public Boolean preparing() {
    return !confirm && error == null;
  }

  private void readPrepared(Date today, Datetime now) {
    if (String.isBlank(request.pedido)) {
      error = 'Não tenho nada preparado para criar: diz-me primeiro o que queres marcar ou registar.';
      return;
    }
    try {
      pedido = LOBA_AC_PedidoRegisto.fromJson(request.pedido);
    } catch (JSONException e) {
      error = 'O pedido preparado não é válido: diz-me outra vez o que queres criar.';
      return;
    }
    kind = pedido.tipo;
    if (kind == KIND_MEETING && pedido.starts() < now) {
      error = 'A hora dessa reunião já passou: escolhe outra.';
    } else if (kind == KIND_TASK && pedido.dia < today) {
      error = 'O dia dessa tarefa já passou: escolhe hoje ou um dia à frente.';
    } else if (
      kind == KIND_TASK &&
      pedido.hora != null &&
      pedido.starts() < now
    ) {
      error = 'A hora dessa tarefa já passou: escolhe outra.';
    }
  }

  private void readWords(Date today, Datetime now) {
    channel = LOBA_AC_CriarTarefaPalavras.channelOf(request.canal) ??
      LOBA_AC_CriarTarefaPalavras.channelOf(request.tipo) ??
      LOBA_AC_CriarTarefaPalavras.channelOf(request.assunto);
    // When the type says nothing («liga ao Rui…» sent without one), the channel does: in person is a meeting,
    // a call, WhatsApp or email a task.
    kind = LOBA_AC_CriarTarefaPalavras.kindOf(request.tipo) ??
      LOBA_AC_CriarTarefaPalavras.kindOf(request.assunto) ??
      (channel == LOBA_AC_PedidoRegisto.CHANNEL_IN_PERSON
        ? KIND_MEETING
        : (channel == null ? null : KIND_TASK));
    if (kind == null) {
      error = 'Diz se é uma tarefa, uma reunião ou o registo de algo que já fizeste.';
      return;
    }
    relatedText = (request.relacionado ?? '').trim();
    // Only the contact named («marca reunião com o Nuno Valente»): LOBA_AC_CriarTarefaCliente finds the client from it.
    if (relatedText == '' && String.isBlank(request.contacto)) {
      error = 'Com que cliente é? Diz o nome da oportunidade ou da conta.';
      return;
    }
    if (
      kind != KIND_LOG &&
      (LOBA_AC_CriarTarefaPalavras.asSoonAsPossible(request.data) ||
      LOBA_AC_CriarTarefaPalavras.asSoonAsPossible(request.hora))
    ) {
      // «O mais cedo possível»: the next full working hour, never one that has passed (the model used to send 9h).
      Datetime soonest = LOBA_AC_DataHora.nextWorkingHour(now);
      day = LOBA_AC_DataHora.lisbonDay(soonest);
      clock = LOBA_AC_DataHora.parseTime(LOBA_AC_DataHora.lisbonTime(soonest));
      checkWhen(today, now);
      return;
    }
    try {
      day = LOBA_AC_DataHora.parseDay(
        request.data,
        today,
        kind == KIND_LOG
          ? LOBA_AC_DataHora.Direction.PAST
          : LOBA_AC_DataHora.Direction.FUTURE
      );
    } catch (TypeException e) {
      error =
        'Não percebi o dia «' +
        request.data +
        '»: diz por exemplo amanhã, quinta ou 22/10.';
      return;
    }
    try {
      clock = LOBA_AC_DataHora.parseTime(request.hora);
    } catch (TypeException e) {
      error =
        'Não percebi a hora «' +
        request.hora +
        '»: diz por exemplo 15h ou 15:30.';
      return;
    }
    checkWhen(today, now);
  }

  private void checkWhen(Date today, Datetime now) {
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
      kind != KIND_LOG &&
      clock != null &&
      LOBA_AC_DataHora.lisbon(day, clock) < now
    ) {
      // A task's hour is its reminder: today at an hour that has passed is refused like a meeting's.
      error = 'Essa hora já passou: escolhe outra.';
    }
  }

  public void pickDeal(LOBA_AC_Pesquisa.Matches matches) {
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

  public void pickAccount(LOBA_AC_Pesquisa.Matches matches) {
    if (matches == null || matches.ids.isEmpty()) {
      error = clientFromContact
        ? 'Com que cliente é? Não encontrei «' +
          relatedText +
          '» nos teus contactos: diz o nome da oportunidade ou da conta.'
        : 'Não encontrei «' +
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

  public void useDeal(Opportunity deal) {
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

  public void build(
    Account account,
    List<Contact> contacts,
    Contact decisionMaker
  ) {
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
    pedido = new LOBA_AC_PedidoRegisto();
    pedido.tipo = kind;
    // The contact's preferred channel only shapes a task ("contactar o Rui" → "Ligar a Rui Matos"); a meeting or a
    // log follows what the rep said ("reunião" stays a meeting even if the contact prefers in person).
    pedido.canal = channel ??
      (kind == KIND_TASK &&
        person != null
        ? person.LOBA_Canal_Preferido__c
        : null);
    pedido.assunto = LOBA_AC_CriarTarefaPalavras.subjectFor(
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
      ? LOBA_AC_CalendarSelector.addressOf(account)
      : null;
    pedido.nota = String.isBlank(request.nota) ? null : request.nota.trim();
  }

  /** The contact named, among the people of the account and deal (contactsOf); when none is named, the deal's decision-maker. */
  private Contact pickContact(List<Contact> contacts, Contact decisionMaker) {
    String wanted = LOBA_AC_Pesquisa.plain(request.contacto);
    // The contact slot held the client's name, alone (clientFromContact) or next to the client: nobody was named.
    if (
      String.isBlank(wanted) ||
      clientFromContact ||
      LOBA_AC_Pesquisa.plain(accountName).contains(wanted)
    ) {
      return decisionMaker;
    }
    List<Contact> found = new List<Contact>();
    List<String> names = new List<String>();
    for (Contact person : contacts) {
      names.add(person.Name);
      if (
        LOBA_AC_CriarTarefaPalavras.matchesName(
          LOBA_AC_Pesquisa.plain(person.Name),
          wanted
        )
      ) {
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

  public void addWarnings(Map<Date, String> holidays, List<Event> events) {
    Date onDay = pedido.dia;
    String dayText = LOBA_AC_OpportunityContextFormatter.formatDate(onDay)
      .left(5);
    if (holidays.containsKey(onDay)) {
      pedido.avisos.add(dayText + ' é feriado (' + holidays.get(onDay) + ')');
    } else if (LOBA_AC_PlanoSemana.weekdayIndex(onDay) > 4) {
      pedido.avisos.add(dayText + ' é ' + LOBA_AC_DataHora.weekdayName(onDay));
    }
    if (kind != KIND_MEETING) {
      return;
    }
    Datetime starts = pedido.starts();
    Datetime ends = starts.addMinutes(LOBA_AC_PedidoRegisto.MEETING_MINUTES);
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
              : LOBA_AC_DataHora.lisbonTime(busy.StartDateTime) +
                '–' +
                LOBA_AC_DataHora.lisbonTime(busy.EndDateTime)) +
            ')'
        );
        clashes++;
      }
    }
  }

  public LOBA_AC_CriarTarefa.Response response(Date today) {
    LOBA_AC_CriarTarefa.Response response = new LOBA_AC_CriarTarefa.Response();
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
