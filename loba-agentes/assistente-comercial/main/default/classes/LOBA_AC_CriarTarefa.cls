/**
 * Agent action "LOBA Criar tarefa" (Passo 6, task 5): one task, one meeting or the log of an interaction that already
 * happened, from the rep's own words ("liga ao Rui Matos amanhã às 10h", "reunião com o Nuno Valente quinta às 15h",
 * "liguei ao Rui, aceitou rever a proposta"), on a deal or an account.
 *
 * Two steps, so a misunderstanding never becomes a record: without confirmar it resolves everything (the deal or
 * account, the contact — the deal's decision-maker when none is named —, the day and the hour), checks holidays,
 * weekends and clashes in the calendar, and returns the summary to confirm plus the request (JSON) the agent keeps;
 * with confirmar it creates exactly that request. Days and hours are read in Apex (LOBA_AC_DataHora), never computed by
 * the model. A log is a completed task, so it counts as activity for the risk and the alerts. User mode.
 *
 * @example
 * "Marca uma reunião com o Nuno Valente quinta às 15h" → tipo "reunião", data "quinta", hora "15h",
 *   relacionado "Cervejaria Ramiro", contacto "Nuno Valente", confirmar false
 * "Sim" → pedido = the request returned, confirmar true
 */
public with sharing class LOBA_AC_CriarTarefa {
  private static final String KIND_MEETING = LOBA_AC_PedidoRegisto.KIND_MEETING;
  private static final String KIND_LOG = LOBA_AC_PedidoRegisto.KIND_LOG;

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
      description='A hora nas palavras do comercial: 15h, 15:30, 3 da tarde, ou «o mais cedo possível»'
    )
    public String hora;
    @InvocableVariable(
      label='Cliente'
      description='A oportunidade ou a conta, pelo nome ou Id; vazio quando só o contacto é dito'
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
    label='LOBA AC Criar tarefa'
    description='Cria, depois do OK do comercial, uma tarefa, uma reunião ou o registo de uma interação que já aconteceu, numa oportunidade ou conta. Sem confirmar só prepara: diz o que vai criar e avisa de feriados e sobreposições.'
    category='LOBA'
  )
  public static List<Response> criar(List<Request> requests) {
    Date today = LOBA_AC_DataHora.today();
    Datetime now = Datetime.now();
    List<LOBA_AC_CriarTarefaTrabalho> works = new List<LOBA_AC_CriarTarefaTrabalho>();
    for (Request request : requests) {
      works.add(new LOBA_AC_CriarTarefaTrabalho(request, today, now));
    }
    resolve(works);
    warn(works);
    create(works);
    List<Response> responses = new List<Response>();
    for (LOBA_AC_CriarTarefaTrabalho work : works) {
      responses.add(work.response(today));
    }
    return responses;
  }

  // ─── Resolve: deal or account, contact, address ─────────────────────

  private static void resolve(List<LOBA_AC_CriarTarefaTrabalho> works) {
    LOBA_AC_CriarTarefaCliente.resolve(works);
    List<String> terms = new List<String>();
    for (LOBA_AC_CriarTarefaTrabalho work : works) {
      if (work.preparing()) {
        terms.add(work.relatedText);
      }
    }
    if (terms.isEmpty()) {
      return;
    }
    Map<String, LOBA_AC_Pesquisa.Matches> deals = LOBA_AC_Pesquisa.opportunities(
      terms
    );
    List<String> accountTerms = new List<String>();
    for (LOBA_AC_CriarTarefaTrabalho work : works) {
      if (work.preparing()) {
        work.pickDeal(deals.get(work.relatedText));
        if (work.preparing() && work.opportunityId == null) {
          accountTerms.add(work.relatedText);
        }
      }
    }
    Map<String, LOBA_AC_Pesquisa.Matches> accounts = accountTerms.isEmpty()
      ? new Map<String, LOBA_AC_Pesquisa.Matches>()
      : LOBA_AC_Pesquisa.accounts(accountTerms);
    Set<Id> opportunityIds = new Set<Id>();
    for (LOBA_AC_CriarTarefaTrabalho work : works) {
      if (work.preparing() && work.opportunityId == null) {
        work.pickAccount(accounts.get(work.relatedText));
      }
      if (work.preparing() && work.opportunityId != null) {
        opportunityIds.add(work.opportunityId);
      }
    }
    Map<Id, Opportunity> opportunities = LOBA_AC_CalendarSelector.selectOpportunities(
      opportunityIds
    );
    Set<Id> accountIds = new Set<Id>();
    for (LOBA_AC_CriarTarefaTrabalho work : works) {
      if (work.preparing()) {
        work.useDeal(opportunities.get(work.opportunityId));
        accountIds.add(work.accountId);
      }
    }
    Map<Id, Account> addresses = LOBA_AC_CalendarSelector.selectAddresses(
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
      Contact person : LOBA_AC_CalendarSelector.selectContacts(
        contactAccountIds
      )
    ) {
      if (!contactsByAccount.containsKey(person.AccountId)) {
        contactsByAccount.put(person.AccountId, new List<Contact>());
      }
      contactsByAccount.get(person.AccountId).add(person);
    }
    Map<Id, List<Contact>> dealContacts = LOBA_AC_CalendarSelector.selectDealContacts(
      opportunityIds
    );
    Map<Id, Contact> decisionMakers = LOBA_AC_CalendarSelector.selectDecisionMakers(
      opportunityIds
    );
    for (LOBA_AC_CriarTarefaTrabalho work : works) {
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
   * (a group's buyer sits on the parent account), then the parent account's contacts.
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

  private static void warn(List<LOBA_AC_CriarTarefaTrabalho> works) {
    Date firstDay;
    Date lastDay;
    Datetime firstStart;
    Datetime lastEnd;
    for (LOBA_AC_CriarTarefaTrabalho work : works) {
      if (!work.preparing() || work.kind == KIND_LOG) {
        continue;
      }
      Date day = work.pedido.dia;
      firstDay = firstDay == null || day < firstDay ? day : firstDay;
      lastDay = lastDay == null || day > lastDay ? day : lastDay;
      if (work.kind == KIND_MEETING) {
        Datetime starts = work.pedido.starts();
        Datetime ends = starts.addMinutes(
          LOBA_AC_PedidoRegisto.MEETING_MINUTES
        );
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
    Map<Date, String> holidays = LOBA_AC_Feriados.holidays(firstDay, lastDay);
    List<Event> events = firstStart == null
      ? new List<Event>()
      : LOBA_AC_CalendarSelector.selectOverlapping(
          UserInfo.getUserId(),
          firstStart,
          lastEnd
        );
    for (LOBA_AC_CriarTarefaTrabalho work : works) {
      if (work.preparing() && work.kind != KIND_LOG) {
        work.addWarnings(holidays, events);
      }
    }
  }

  // ─── Create ──────────────────────────────────────────────────────────

  private static void create(List<LOBA_AC_CriarTarefaTrabalho> works) {
    List<SObject> records = new List<SObject>();
    List<LOBA_AC_CriarTarefaTrabalho> creating = new List<LOBA_AC_CriarTarefaTrabalho>();
    for (LOBA_AC_CriarTarefaTrabalho work : works) {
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
}
