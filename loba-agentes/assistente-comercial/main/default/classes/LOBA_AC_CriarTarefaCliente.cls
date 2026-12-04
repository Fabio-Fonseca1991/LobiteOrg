/**
 * The client of a "LOBA Criar tarefa" request when the rep names only the contact («marca reunião com o Nuno Valente
 * quinta às 15h», review 2026-10-29, finding 6). A single contact with that name among the ones the rep can see gives
 * the client: the open deal where the contact has a role, else the open deal of the contact's account, else the
 * account itself. Several open deals or several contacts with the name come back as candidates.
 */
public with sharing class LOBA_AC_CriarTarefaCliente {
  private static final Integer MAX_ROWS = 2000;
  private static final Integer MAX_CANDIDATES = 5;

  private LOBA_AC_CriarTarefaCliente() {
    // Static methods only.
  }

  /**
   * Fills the client (relatedText: an opportunity or account Id) of each request still being prepared that names a
   * contact and no client; sets the error and the candidates when the contact doesn't give a single client.
   * @param works The requests of one call
   */
  public static void resolve(List<LOBA_AC_CriarTarefaTrabalho> works) {
    List<LOBA_AC_CriarTarefaTrabalho> waiting = new List<LOBA_AC_CriarTarefaTrabalho>();
    List<String> patterns = new List<String>();
    for (LOBA_AC_CriarTarefaTrabalho work : works) {
      if (work.preparing() && String.isBlank(work.relatedText)) {
        waiting.add(work);
        patterns.addAll(wordPatterns(work.request.contacto));
      }
    }
    if (waiting.isEmpty()) {
      return;
    }
    List<Contact> people = selectContacts(patterns);
    List<LOBA_AC_CriarTarefaTrabalho> found = new List<LOBA_AC_CriarTarefaTrabalho>();
    List<Contact> chosen = new List<Contact>();
    Set<Id> contactIds = new Set<Id>();
    Set<Id> accountIds = new Set<Id>();
    for (LOBA_AC_CriarTarefaTrabalho work : waiting) {
      Contact person = pickContact(work, people);
      if (person != null) {
        found.add(work);
        chosen.add(person);
        contactIds.add(person.Id);
        accountIds.add(person.AccountId);
      }
    }
    if (found.isEmpty()) {
      return;
    }
    Map<Id, List<Opportunity>> dealsByContact = selectRoleDeals(contactIds);
    Map<Id, List<Opportunity>> dealsByAccount = selectAccountDeals(accountIds);
    for (Integer i = 0; i < found.size(); i++) {
      LOBA_AC_CriarTarefaTrabalho work = found[i];
      Contact person = chosen[i];
      List<Opportunity> deals = dealsByContact.get(person.Id);
      if (deals == null || deals.isEmpty()) {
        deals = dealsByAccount.get(person.AccountId) ?? new List<Opportunity>();
      }
      useClient(work, person, deals);
    }
  }

  private static Contact pickContact(
    LOBA_AC_CriarTarefaTrabalho work,
    List<Contact> people
  ) {
    String wanted = LOBA_AC_Pesquisa.plain(work.request.contacto);
    List<Contact> found = new List<Contact>();
    for (Contact person : people) {
      if (
        person.AccountId != null &&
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
      // Nobody has that name. The model sometimes puts the client's name in the contact slot («marca uma chamada com
      // a Cimentos do Tejo», 2026-11-25), so the text is tried as the client by the deal and account search that
      // follows; only when that finds nothing either does the rep get the question (LOBA_AC_CriarTarefaTrabalho).
      work.relatedText = work.request.contacto.trim();
      work.clientFromContact = true;
      return null;
    }
    List<String> labels = new List<String>();
    for (Contact person : found) {
      labels.add(person.Name + ' · ' + person.Account?.Name);
    }
    labels.sort();
    while (labels.size() > MAX_CANDIDATES) {
      labels.remove(labels.size() - 1);
    }
    work.error =
      'Há mais do que um «' +
      work.request.contacto.trim() +
      '» nos teus contactos: diz qual é ou o cliente.';
    work.candidates = String.join(labels, '\n');
    return null;
  }

  private static void useClient(
    LOBA_AC_CriarTarefaTrabalho work,
    Contact person,
    List<Opportunity> deals
  ) {
    if (deals.size() > 1) {
      List<String> labels = new List<String>();
      for (Opportunity deal : deals) {
        if (labels.size() < MAX_CANDIDATES) {
          labels.add(deal.Name + ' (' + deal.Account?.Name + ')');
        }
      }
      work.error =
        person.Name + ' tem mais do que uma oportunidade aberta: diz qual é.';
      work.candidates = String.join(labels, '\n');
      return;
    }
    // An Id finds exactly that record in the deal or account search that follows (LOBA_AC_Pesquisa).
    work.relatedText = deals.isEmpty() ? person.AccountId : deals[0].Id;
  }

  /**
   * "%word%" for each word of a name of 3 letters or more, as typed (LIKE ignores case, not accents: «patricia
   * monteiro» still finds «Patrícia Monteiro» by «monteiro»); the match in Apex then ignores accents too.
   */
  private static List<String> wordPatterns(String name) {
    List<String> patterns = new List<String>();
    for (String word : (name ?? '').trim().split('\\s+')) {
      if (word.length() >= 3) {
        patterns.add('%' + word.replace('%', '\\%').replace('_', '\\_') + '%');
      }
    }
    return patterns;
  }

  // ─── Queries (user mode: only what the rep can see) ──────────────────

  /**
   * Contacts whose name has one of the words and, because LIKE misses accents («patricia» misses «Patrícia»), every
   * contact the rep works with: a role on his deals, the accounts of his deals, his own accounts. Deals, not accounts
   * alone: in LobiteOrg the reps own the deals and the administrator owns the accounts.
   */
  private static List<Contact> selectContacts(List<String> patterns) {
    Id me = UserInfo.getUserId();
    Map<Id, Contact> people = new Map<Id, Contact>();
    if (!patterns.isEmpty()) {
      people.putAll(
        [
          SELECT Id, Name, AccountId, Account.Name
          FROM Contact
          WHERE Name LIKE :patterns
          WITH USER_MODE
          ORDER BY Name
          LIMIT :MAX_ROWS
        ]
      );
    }
    people.putAll(
      [
        SELECT Id, Name, AccountId, Account.Name
        FROM Contact
        WHERE
          Id IN (
            SELECT ContactId
            FROM OpportunityContactRole
            WHERE Opportunity.OwnerId = :me
          )
        WITH USER_MODE
        LIMIT :MAX_ROWS
      ]
    );
    people.putAll(
      [
        SELECT Id, Name, AccountId, Account.Name
        FROM Contact
        WHERE
          AccountId IN (SELECT AccountId FROM Opportunity WHERE OwnerId = :me)
        WITH USER_MODE
        LIMIT :MAX_ROWS
      ]
    );
    people.putAll(
      [
        SELECT Id, Name, AccountId, Account.Name
        FROM Contact
        WHERE Account.OwnerId = :me
        WITH USER_MODE
        LIMIT :MAX_ROWS
      ]
    );
    return people.values();
  }

  private static Map<Id, List<Opportunity>> selectRoleDeals(
    Set<Id> contactIds
  ) {
    Map<Id, List<Opportunity>> byContact = new Map<Id, List<Opportunity>>();
    Map<Id, Set<Id>> seen = new Map<Id, Set<Id>>();
    for (OpportunityContactRole role : [
      SELECT
        ContactId,
        OpportunityId,
        Opportunity.Id,
        Opportunity.Name,
        Opportunity.Account.Name
      FROM OpportunityContactRole
      WHERE ContactId IN :contactIds AND Opportunity.IsClosed = FALSE
      WITH USER_MODE
      ORDER BY Opportunity.Name
      LIMIT :MAX_ROWS
    ]) {
      if (!byContact.containsKey(role.ContactId)) {
        byContact.put(role.ContactId, new List<Opportunity>());
        seen.put(role.ContactId, new Set<Id>());
      }
      if (seen.get(role.ContactId).add(role.OpportunityId)) {
        byContact.get(role.ContactId).add(role.Opportunity);
      }
    }
    return byContact;
  }

  private static Map<Id, List<Opportunity>> selectAccountDeals(
    Set<Id> accountIds
  ) {
    Map<Id, List<Opportunity>> byAccount = new Map<Id, List<Opportunity>>();
    for (Opportunity deal : [
      SELECT Id, Name, AccountId, Account.Name
      FROM Opportunity
      WHERE AccountId IN :accountIds AND IsClosed = FALSE
      WITH USER_MODE
      ORDER BY Name
      LIMIT :MAX_ROWS
    ]) {
      if (!byAccount.containsKey(deal.AccountId)) {
        byAccount.put(deal.AccountId, new List<Opportunity>());
      }
      byAccount.get(deal.AccountId).add(deal);
    }
    return byAccount;
  }
}
