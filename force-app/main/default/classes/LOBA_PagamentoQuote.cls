/**
 * A quote's payment plan (Passo 7): LOBA_Plano_Pagamento__c and LOBA_Pagamento_Exige_Aprovacao__c, written from the
 * quote's condition, term and total and from the client's Potencial and conta corrente (LOBA_PagamentoRegras).
 * - Before a quote is saved, while it is being made (Draft), or when its condition, term or total changed.
 * - After its lines changed: in the line's trigger the quote's total is not recalculated yet, so the total is the
 *   sum of the lines.
 * A quote answered (Accepted, Denied) or with the manager (In Review) keeps the plan it has. The account is read as
 * system: the rep sees the balance fields but the plan must not depend on who saves.
 */
public with sharing class LOBA_PagamentoQuote {
  private static final String DRAFT = 'Draft';
  private static final Set<String> FIXED = new Set<String>{
    'Accepted',
    'Denied',
    'In Review'
  };
  private static final String PICK_ANOTHER = ' Escolhe outra condição de pagamento.';
  /** refresh() already wrote the plan with the lines' total: the quote's own total is still the old one. */
  private static Boolean refreshing = false;

  /** Quote fields a selector must read for of(). */
  public static List<String> FIELDS {
    get {
      if (FIELDS == null) {
        FIELDS = new List<String>{
          'Id',
          'Status',
          'OpportunityId',
          'TotalPrice',
          'LOBA_Condicao_Pagamento__c',
          'LOBA_Condicao_Aplicada__c',
          'LOBA_Prazo_Pagamento_Dias__c',
          'LOBA_Plano_Pagamento__c',
          'LOBA_Pagamento_Exige_Aprovacao__c',
          'Account.LOBA_Potencial__c'
        };
        for (String name : LOBA_ContaCorrente.FIELDS) {
          FIELDS.add('Account.' + name);
        }
      }
      return FIELDS;
    }
    private set;
  }

  /**
   * Whether a quote in this status keeps its plan.
   * @param status Quote status
   * @return True for Accepted, Denied and In Review
   */
  public static Boolean isFixed(String status) {
    return FIXED.contains(status);
  }

  /**
   * Before insert and before update: writes the plan and the approval checkbox on the quotes being saved.
   * @param news Trigger.new
   * @param olds Trigger.oldMap (null on insert)
   */
  public static void apply(List<Quote> news, Map<Id, Quote> olds) {
    if (refreshing) {
      return;
    }
    List<Quote> work = new List<Quote>();
    Set<Id> dealIds = new Set<Id>();
    for (Quote q : news) {
      Quote old = olds?.get(q.Id);
      if (isFixed(q.Status)) {
        continue;
      }
      // A new quote has no lines yet: its plan is written when they arrive, unless the condition is chosen now.
      if (old == null && String.isBlank(q.LOBA_Condicao_Pagamento__c)) {
        continue;
      }
      if (
        old != null &&
        q.Status != DRAFT &&
        !inputsChanged(q, old) &&
        String.isNotBlank(q.LOBA_Plano_Pagamento__c)
      ) {
        continue;
      }
      work.add(q);
      dealIds.add(q.OpportunityId);
    }
    if (work.isEmpty()) {
      return;
    }
    Map<Id, Account> clients = clientsOf(dealIds);
    for (Quote q : work) {
      Quote old = olds?.get(q.Id);
      LOBA_PagamentoRegras.Plano plan = planOf(
        q.LOBA_Condicao_Pagamento__c,
        q.LOBA_Prazo_Pagamento_Dias__c,
        q.TotalPrice,
        clients.get(q.OpportunityId)
      );
      // A condition the rep has just chosen and may not have: his save is refused with the reason.
      if (
        plan.erro != null &&
        (old == null ||
        old.LOBA_Condicao_Pagamento__c != q.LOBA_Condicao_Pagamento__c)
      ) {
        q.addError(Quote.LOBA_Condicao_Pagamento__c, plan.erro);
        continue;
      }
      // A condition that stopped fitting the quote can't be validated: the manager can't approve what the rules
      // refuse (final review, 2026-11-20).
      if (
        plan.erro != null &&
        q.LOBA_Validada__c == true &&
        old != null &&
        old.LOBA_Validada__c != true
      ) {
        q.addError(textOf(plan));
        continue;
      }
      q.LOBA_Plano_Pagamento__c = textOf(plan);
      q.LOBA_Pagamento_Exige_Aprovacao__c = needsManager(plan);
      q.LOBA_Condicao_Aplicada__c = plan.condicao;
    }
  }

  /**
   * After the lines of these quotes changed: recalculates their stored plan with the sum of their lines.
   * @param quoteIds Quotes
   */
  public static void refresh(Set<Id> quoteIds) {
    if (quoteIds == null || quoteIds.isEmpty()) {
      return;
    }
    Map<Id, Decimal> totals = new Map<Id, Decimal>();
    for (AggregateResult sum : [
      SELECT QuoteId quoteId, SUM(TotalPrice) total
      FROM QuoteLineItem
      WHERE QuoteId IN :quoteIds
      WITH SYSTEM_MODE
      GROUP BY QuoteId
    ]) {
      totals.put((Id) sum.get('quoteId'), (Decimal) sum.get('total'));
    }
    List<Quote> changes = new List<Quote>();
    for (
      Quote q : (List<Quote>) Database.queryWithBinds(
        'SELECT ' +
          String.join(FIELDS, ', ') +
          ' FROM Quote WHERE Id IN :quoteIds',
        new Map<String, Object>{ 'quoteIds' => quoteIds },
        AccessLevel.SYSTEM_MODE
      )
    ) {
      if (isFixed(q.Status)) {
        continue;
      }
      LOBA_PagamentoRegras.Plano plan = planOf(
        q.LOBA_Condicao_Pagamento__c,
        q.LOBA_Prazo_Pagamento_Dias__c,
        totals.get(q.Id) ?? 0,
        q.Account
      );
      String text = textOf(plan);
      Boolean manager = needsManager(plan);
      if (
        text != q.LOBA_Plano_Pagamento__c ||
        manager != q.LOBA_Pagamento_Exige_Aprovacao__c ||
        plan.condicao != q.LOBA_Condicao_Aplicada__c
      ) {
        changes.add(
          new Quote(
            Id = q.Id,
            LOBA_Plano_Pagamento__c = text,
            LOBA_Pagamento_Exige_Aprovacao__c = manager,
            LOBA_Condicao_Aplicada__c = plan.condicao
          )
        );
      }
    }
    if (changes.isEmpty()) {
      return;
    }
    refreshing = true;
    try {
      Database.update(changes, AccessLevel.SYSTEM_MODE);
    } finally {
      refreshing = false;
    }
  }

  /**
   * The plan of a stored quote, calculated now, for the agent actions and the PDF.
   * @param quote Quote read with FIELDS
   * @return The plan
   */
  public static LOBA_PagamentoRegras.Plano of(Quote quote) {
    // Once the quote left Draft, the condition its plan was written with stands: the default no longer follows
    // the client's credit, so the PDF prints what was validated, approved or presented.
    Boolean settled =
      quote.Status != DRAFT &&
      quote.isSet('LOBA_Condicao_Aplicada__c') &&
      String.isNotBlank(quote.LOBA_Condicao_Aplicada__c);
    return planOf(
      settled
        ? quote.LOBA_Condicao_Aplicada__c
        : quote.LOBA_Condicao_Pagamento__c,
      quote.LOBA_Prazo_Pagamento_Dias__c,
      quote.TotalPrice,
      quote.Account
    );
  }

  private static LOBA_PagamentoRegras.Plano planOf(
    String condition,
    Decimal days,
    Decimal total,
    Account client
  ) {
    return LOBA_PagamentoRegras.plan(
      condition,
      days?.intValue(),
      total,
      client?.LOBA_Potencial__c,
      LOBA_ContaCorrente.of(client, LOBA_RegrasProposta.get())
    );
  }

  /** A condition the quote no longer fits (its total fell under the minimum): said in the plan, and the manager is needed. */
  private static String textOf(LOBA_PagamentoRegras.Plano plan) {
    return plan.erro == null ? plan.texto() : plan.erro + PICK_ANOTHER;
  }

  private static Boolean needsManager(LOBA_PagamentoRegras.Plano plan) {
    return plan.erro != null || plan.exigeAprovacao();
  }

  private static Boolean inputsChanged(Quote q, Quote old) {
    return q.LOBA_Condicao_Pagamento__c != old.LOBA_Condicao_Pagamento__c ||
      q.LOBA_Prazo_Pagamento_Dias__c != old.LOBA_Prazo_Pagamento_Dias__c ||
      q.TotalPrice != old.TotalPrice;
  }

  /** The client of each deal, with the Potencial and the balance fields of the entity that pays. */
  private static Map<Id, Account> clientsOf(Set<Id> dealIds) {
    List<String> fields = new List<String>{ 'Id', 'Account.LOBA_Potencial__c' };
    for (String name : LOBA_ContaCorrente.FIELDS) {
      fields.add('Account.' + name);
    }
    Map<Id, Account> byDeal = new Map<Id, Account>();
    for (
      Opportunity deal : (List<Opportunity>) Database.queryWithBinds(
        'SELECT ' +
          String.join(fields, ', ') +
          ' FROM Opportunity WHERE Id IN :dealIds',
        new Map<String, Object>{ 'dealIds' => dealIds },
        AccessLevel.SYSTEM_MODE
      )
    ) {
      byDeal.put(deal.Id, deal.Account);
    }
    return byDeal;
  }
}
