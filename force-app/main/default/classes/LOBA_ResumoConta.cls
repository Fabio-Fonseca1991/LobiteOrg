/**
 * Agent action "LOBA Resumo da conta" (Passo 6, "Resumos e insights" of the Agente Comercial flow): everything
 * about one record the agent may say, as text. Profile, group, seasonality, signals, current supplier, open
 * deals with probability and risk, last interaction, purchases in the last 12 months, the INE regional reference
 * against Portugal, and what is missing. For an Entidade it also lists its establishments and their deals.
 * Finds the record by Id or name among those the rep can see. Read-only, user mode.
 */
public with sharing class LOBA_ResumoConta {
  public static final String ERROR_BLANK = 'Indica a conta.';
  public static final String ERROR_NOT_FOUND = 'Conta não encontrada ou sem acesso: ';
  public static final String ERROR_SEVERAL = 'Há várias contas com esse nome. Qual delas?';

  private static final Integer WINDOW_DAYS = 365;
  private static final String ENTITY = 'LOBA_Entidade';
  private static final String NATIONAL = 'Portugal';
  private static final String NONE = 'sem dados';

  /**
   * The record the rep asks about.
   */
  public class Request {
    @InvocableVariable(
      label='Conta'
      description='Id ou nome da conta (estabelecimento ou entidade)'
      required=true
    )
    public String conta;
  }

  /**
   * The summary, or why there is none.
   */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso;
    @InvocableVariable(
      label='Erro'
      description='Mensagem para o comercial quando não há resumo'
    )
    public String erro;
    @InvocableVariable(
      label='Resumo'
      description='Factos da conta: perfil, grupo, sazonalidade, sinais, oportunidades abertas, última interação, compras e referência regional'
    )
    public String resumo;
    @InvocableVariable(
      label='Candidatos'
      description='Uma conta por linha quando o nome não é único'
    )
    public String candidatos;
    @InvocableVariable(label='Id da conta')
    public Id accountId;
    @InvocableVariable(
      label='Oportunidades'
      description='As oportunidades abertas da conta (até 5), que o painel mostra como cartões para as abrir'
    )
    public List<Opportunity> registos;
  }

  /**
   * Summarises each requested record.
   * @param requests Accounts by Id or name
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA Resumo da conta'
    description='Devolve os factos de uma conta (do Salesforce, nada inventado): perfil e potencial, grupo, sazonalidade, sinais de oportunidade, oportunidades abertas com probabilidade e risco, última interação, compras e referência regional do INE.'
    category='LOBA'
  )
  public static List<Response> obter(List<Request> requests) {
    List<String> terms = new List<String>();
    for (Request request : requests) {
      terms.add(request.conta);
    }
    Map<String, LOBA_Pesquisa.Matches> matches = LOBA_Pesquisa.accounts(terms);
    Set<Id> found = new Set<Id>();
    for (LOBA_Pesquisa.Matches match : matches.values()) {
      if (match.ids.size() == 1) {
        found.add(match.ids[0]);
      }
    }
    Map<Id, String> summaries = new Map<Id, String>();
    Map<Id, List<Opportunity>> cards = new Map<Id, List<Opportunity>>();
    String error;
    try {
      summaries = summaries(found, Date.today(), cards);
    } catch (QueryException e) {
      error = 'Não foi possível ler a conta: ' + e.getMessage();
    } catch (LOBA_OpportunityContextService.ContextException e) {
      error = 'Não foi possível ler a conta: ' + e.getMessage();
    }
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      responses.add(
        respond(request.conta, matches.get(request.conta), summaries, error)
      );
      Response last = responses[responses.size() - 1];
      if (last.sucesso == true) {
        last.registos = cards.get(last.accountId);
      }
    }
    return responses;
  }

  private static Response respond(
    String term,
    LOBA_Pesquisa.Matches match,
    Map<Id, String> summaries,
    String error
  ) {
    Response response = new Response();
    response.sucesso = false;
    if (String.isBlank(term)) {
      response.erro = ERROR_BLANK;
    } else if (match == null || match.ids.isEmpty()) {
      response.erro = ERROR_NOT_FOUND + term.trim() + '.';
    } else if (match.ids.size() > 1) {
      response.erro = ERROR_SEVERAL;
      response.candidatos = String.join(match.labels, '\n');
    } else if (error != null) {
      response.erro = error;
    } else if (!summaries.containsKey(match.ids[0])) {
      response.erro = ERROR_NOT_FOUND + term.trim() + '.';
    } else {
      response.sucesso = true;
      response.accountId = match.ids[0];
      response.resumo = summaries.get(match.ids[0]);
    }
    return response;
  }

  // ─── Building ────────────────────────────────────────────────────────

  private static Map<Id, String> summaries(
    Set<Id> accountIds,
    Date today,
    Map<Id, List<Opportunity>> cards
  ) {
    Map<Id, String> summaries = new Map<Id, String>();
    if (accountIds.isEmpty()) {
      return summaries;
    }
    Facts facts = new Facts(accountIds, today);
    for (Account record : facts.accounts) {
      summaries.put(record.Id, summary(record, facts, today));
      cards.put(record.Id, cardsOf(record, facts));
    }
    return summaries;
  }

  /** The open deals the summary lists (the account's and its establishments'), for their cards. */
  private static List<Opportunity> cardsOf(Account record, Facts facts) {
    List<Id> accountIds = new List<Id>{ record.Id };
    for (
      Account child : facts.childrenByParent.get(record.Id) ??
        new List<Account>()
    ) {
      accountIds.add(child.Id);
    }
    List<Opportunity> deals = new List<Opportunity>();
    for (Id accountId : accountIds) {
      for (
        Id dealId : facts.openDealIdsByAccount.get(accountId) ?? new List<Id>()
      ) {
        if (facts.dealCardById.containsKey(dealId)) {
          deals.add(facts.dealCardById.get(dealId));
        }
      }
    }
    return LOBA_Cartoes.fromRecords(deals);
  }

  private static String summary(Account record, Facts facts, Date today) {
    Set<Id> scope = new Set<Id>{ record.Id };
    List<Account> children = facts.childrenByParent.get(record.Id) ??
      new List<Account>();
    for (Account child : children) {
      scope.add(child.Id);
    }
    List<String> lines = new List<String>{ 'CONTA ' + profileLine(record) };
    if (record.ParentId != null) {
      lines.add('GRUPO ' + groupLine(record));
    }
    if (record.RecordType?.DeveloperName == ENTITY) {
      lines.add('ESTABELECIMENTOS ' + establishmentsLine(children, facts));
    } else {
      lines.add('SAZONALIDADE ' + seasonLine(record, today));
    }
    List<String> signals = LOBA_SinaisConta.signals(record, today);
    lines.add(
      'SINAIS ' + (signals.isEmpty() ? 'nenhum' : String.join(signals, '; '))
    );
    lines.add('FORNECEDOR ATUAL ' + (record.LOBA_Fornecedor_Atual__c ?? NONE));
    lines.add('OPORTUNIDADES ABERTAS ' + dealsLine(scope, facts));
    lines.add('ÚLTIMA INTERAÇÃO ' + interactionLine(scope, facts, today));
    lines.add('COMPRAS 12 meses: ' + purchasesLine(record, scope, facts));
    lines.add('REFERÊNCIA REGIONAL ' + regionalLine(record.LOBA_Regiao__c));
    List<String> missing = missing(record);
    lines.add(
      'SEM DADOS ' + (missing.isEmpty() ? '—' : String.join(missing, ', '))
    );
    return String.join(lines, '\n');
  }

  /** Perfil (formula) already holds type, 4 or 5 stars, group, seasonality and region: show it, plus the rest. */
  private static String profileLine(Account record) {
    String stars = label(
      Account.LOBA_Classificacao__c,
      record.LOBA_Classificacao__c
    );
    List<String> parts = new List<String>{ record.Name };
    if (String.isNotBlank(record.LOBA_Perfil__c)) {
      parts.add(record.LOBA_Perfil__c);
      if (stars != null && !record.LOBA_Perfil__c.contains(stars)) {
        parts.add(stars);
      }
    } else {
      parts.add(
        record.RecordType?.DeveloperName == ENTITY
          ? 'Entidade'
          : label(
              Account.LOBA_Tipo_Estabelecimento__c,
              record.LOBA_Tipo_Estabelecimento__c
            )
      );
      parts.add(stars);
      parts.add(label(Account.LOBA_Regiao__c, record.LOBA_Regiao__c));
    }
    parts.addAll(
      new List<String>{
        capacity(record),
        record.LOBA_Potencial__c == null
          ? null
          : 'Potencial ' + record.LOBA_Potencial__c,
        label(Account.LOBA_Zona__c, record.LOBA_Zona__c),
        label(Account.Type, record.Type),
        record.LOBA_CAE__c == null ? null : 'CAE ' + record.LOBA_CAE__c
      }
    );
    return joined(parts);
  }

  private static String capacity(Account record) {
    if (record.LOBA_Num_Quartos__c != null) {
      return record.LOBA_Num_Quartos__c.intValue() + ' quartos';
    }
    if (record.LOBA_Lugares__c != null) {
      return record.LOBA_Lugares__c.intValue() + ' lugares';
    }
    if (record.LOBA_Refeicoes_Dia__c != null) {
      return record.LOBA_Refeicoes_Dia__c.intValue() + ' refeições/dia';
    }
    return null;
  }

  private static String groupLine(Account record) {
    Account parent = record.Parent;
    return joined(
      new List<String>{
        parent.Name,
        label(Account.LOBA_Gestao__c, parent.LOBA_Gestao__c),
        parent.LOBA_Compras_Centralizadas__c == true
          ? 'compras centralizadas'
          : null,
        parent.LOBA_Num_Unidades__c == null
          ? null
          : parent.LOBA_Num_Unidades__c.intValue() + ' unidades'
      }
    );
  }

  private static String establishmentsLine(
    List<Account> children,
    Facts facts
  ) {
    if (children.isEmpty()) {
      return 'nenhum';
    }
    List<String> items = new List<String>();
    for (Account child : children) {
      Integer open = facts.openDealIdsByAccount.get(child.Id)?.size() ?? 0;
      items.add(
        child.Name +
          ' (' +
          joined(
            new List<String>{
              label(
                Account.LOBA_Tipo_Estabelecimento__c,
                child.LOBA_Tipo_Estabelecimento__c
              ),
              child.LOBA_Potencial__c == null
                ? null
                : 'Potencial ' + child.LOBA_Potencial__c,
              open + (open == 1 ? ' aberta' : ' abertas')
            }
          ) +
          ')'
      );
    }
    return children.size() + ': ' + String.join(items, '; ');
  }

  private static String seasonLine(Account record, Date today) {
    List<String> parts = new List<String>{
      label(Account.LOBA_Sazonalidade__c, record.LOBA_Sazonalidade__c)
    };
    if (String.isNotBlank(record.LOBA_Meses_Epoca_Alta__c)) {
      Integer days = LOBA_HighSeason.daysUntil(
        record.LOBA_Meses_Epoca_Alta__c,
        today
      );
      parts.add(
        'época alta: ' +
          months(
            Account.LOBA_Meses_Epoca_Alta__c,
            record.LOBA_Meses_Epoca_Alta__c
          ) +
          (LOBA_HighSeason.isInSeason(record.LOBA_Meses_Epoca_Alta__c, today)
            ? ' (agora)'
            : (days == null ? '' : ' (começa daqui a ' + days + ' dias)'))
      );
    }
    if (String.isNotBlank(record.LOBA_Meses_Fechado__c)) {
      parts.add(
        'fechado: ' +
        months(Account.LOBA_Meses_Fechado__c, record.LOBA_Meses_Fechado__c)
      );
    }
    String line = joined(parts);
    return String.isBlank(line) ? NONE : line;
  }

  private static String dealsLine(Set<Id> scope, Facts facts) {
    List<String> items = new List<String>();
    for (Id accountId : scope) {
      for (
        Id opportunityId : facts.openDealIdsByAccount.get(accountId) ??
          new List<Id>()
      ) {
        String item = facts.dealLineById.get(opportunityId);
        if (item != null) {
          items.add(item);
        }
      }
    }
    return items.isEmpty()
      ? 'nenhuma'
      : items.size() + ': ' + String.join(items, '; ');
  }

  private static String interactionLine(
    Set<Id> scope,
    Facts facts,
    Date today
  ) {
    Date last;
    for (Id accountId : scope) {
      Date candidate = facts.lastInteractionByAccount.get(accountId);
      if (candidate != null && (last == null || candidate > last)) {
        last = candidate;
      }
    }
    if (last == null) {
      return 'sem interações registadas';
    }
    return 'há ' +
      last.daysBetween(today) +
      ' dias (' +
      LOBA_OpportunityContextFormatter.formatDate(last) +
      ')';
  }

  private static String purchasesLine(
    Account record,
    Set<Id> scope,
    Facts facts
  ) {
    Integer count = 0;
    Decimal total = 0;
    Set<String> families = new Set<String>();
    for (Id accountId : scope) {
      for (
        Opportunity won : facts.wonByAccount.get(accountId) ??
          new List<Opportunity>()
      ) {
        count++;
        total += won.Amount ?? 0;
        for (OpportunityLineItem line : won.OpportunityLineItems) {
          if (String.isNotBlank(line.Product2?.Family)) {
            families.add(label(Product2.Family, line.Product2.Family));
          }
        }
      }
    }
    String lastOrder = record.LOBA_Ultima_Encomenda__c == null
      ? ''
      : ' · última encomenda ' +
        LOBA_OpportunityContextFormatter.formatDate(
          record.LOBA_Ultima_Encomenda__c
        );
    if (count == 0) {
      return 'nenhuma' + lastOrder;
    }
    List<String> familyList = new List<String>(families);
    familyList.sort();
    return count +
      (count == 1 ? ' ganha, ' : ' ganhas, ') +
      LOBA_OpportunityContextFormatter.formatMoney(total) +
      (familyList.isEmpty() ? '' : ': ' + String.join(familyList, ', ')) +
      lastOrder;
  }

  private static String regionalLine(String region) {
    Map<String, LOBA_Referencia_Regional__mdt> byRegion = new Map<String, LOBA_Referencia_Regional__mdt>();
    for (
      LOBA_Referencia_Regional__mdt reference : LOBA_Referencia_Regional__mdt.getAll()
        .values()
    ) {
      byRegion.put(reference.LOBA_Regiao__c, reference);
    }
    LOBA_Referencia_Regional__mdt regional = byRegion.get(region);
    if (regional == null) {
      return NONE;
    }
    String line =
      label(Account.LOBA_Regiao__c, region) +
      (regional.LOBA_Ano__c == null
        ? ''
        : ' (' + regional.LOBA_Ano__c.intValue() + ')') +
      ': ' +
      indicators(regional);
    LOBA_Referencia_Regional__mdt country = byRegion.get(NATIONAL);
    if (country != null && region != NATIONAL) {
      line += ' · Portugal: ' + indicators(country);
    }
    return line +
      (String.isBlank(regional.LOBA_Fonte__c)
        ? ''
        : ' · fonte: ' + regional.LOBA_Fonte__c);
  }

  private static String indicators(LOBA_Referencia_Regional__mdt reference) {
    return joined(
      new List<String>{
        reference.LOBA_Taxa_Sazonalidade__c == null
          ? null
          : 'taxa de sazonalidade ' +
            reference.LOBA_Taxa_Sazonalidade__c.setScale(0) +
            ' %',
        reference.LOBA_RevPAR__c == null
          ? null
          : 'RevPAR ' +
            LOBA_OpportunityContextFormatter.formatMoney(
              reference.LOBA_RevPAR__c
            )
      }
    );
  }

  private static List<String> missing(Account record) {
    List<String> missing = new List<String>();
    if (record.LOBA_Potencial__c == null) {
      missing.add('potencial');
    }
    if (String.isBlank(record.LOBA_Perfil__c)) {
      missing.add('perfil');
    }
    if (record.LOBA_Regiao__c == null) {
      missing.add('região');
    }
    if (record.RecordType?.DeveloperName != ENTITY) {
      if (record.LOBA_Tipo_Estabelecimento__c == null) {
        missing.add('tipo de estabelecimento');
      }
      if (capacity(record) == null) {
        missing.add('capacidade');
      }
      if (record.LOBA_Sazonalidade__c == null) {
        missing.add('sazonalidade');
      }
    }
    return missing;
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static String label(Schema.SObjectField field, String value) {
    return LOBA_PicklistLabels.labelOf(field, value);
  }

  private static String months(Schema.SObjectField field, String values) {
    return String.join(LOBA_PicklistLabels.labelsOf(field, values), ', ')
      .toLowerCase();
  }

  private static String joined(List<String> parts) {
    List<String> filled = new List<String>();
    for (String part : parts) {
      if (String.isNotBlank(part)) {
        filled.add(part);
      }
    }
    return String.join(filled, ' · ');
  }

  /**
   * Everything loaded for one call: the accounts, their establishments, open deals with probability and risk,
   * last interactions and recent purchases.
   */
  private class Facts {
    List<Account> accounts;
    Map<Id, List<Account>> childrenByParent = new Map<Id, List<Account>>();
    Map<Id, List<Id>> openDealIdsByAccount = new Map<Id, List<Id>>();
    Map<Id, String> dealLineById = new Map<Id, String>();
    Map<Id, Opportunity> dealCardById = new Map<Id, Opportunity>();
    Map<Id, Date> lastInteractionByAccount;
    Map<Id, List<Opportunity>> wonByAccount = new Map<Id, List<Opportunity>>();

    Facts(Set<Id> accountIds, Date today) {
      accounts = LOBA_AgentSelector.selectAccounts(accountIds);
      Set<Id> scope = new Set<Id>(accountIds);
      for (Account child : LOBA_AgentSelector.selectChildAccounts(accountIds)) {
        if (!childrenByParent.containsKey(child.ParentId)) {
          childrenByParent.put(child.ParentId, new List<Account>());
        }
        childrenByParent.get(child.ParentId).add(child);
        scope.add(child.Id);
      }
      loadDeals(scope);
      lastInteractionByAccount = LOBA_AgentSelector.selectLastInteractionDates(
        scope,
        today
      );
      for (
        Opportunity won : LOBA_AgentSelector.selectWonSince(
          scope,
          today.addDays(-WINDOW_DAYS)
        )
      ) {
        if (!wonByAccount.containsKey(won.AccountId)) {
          wonByAccount.put(won.AccountId, new List<Opportunity>());
        }
        wonByAccount.get(won.AccountId).add(won);
      }
    }

    private void loadDeals(Set<Id> scope) {
      Set<Id> dealIds = new Set<Id>();
      for (
        Opportunity open : LOBA_AgentSelector.selectOpenOpportunities(scope)
      ) {
        if (!openDealIdsByAccount.containsKey(open.AccountId)) {
          openDealIdsByAccount.put(open.AccountId, new List<Id>());
        }
        openDealIdsByAccount.get(open.AccountId).add(open.Id);
        dealIds.add(open.Id);
      }
      if (dealIds.isEmpty()) {
        return;
      }
      LOBA_RiskRules rules = LOBA_RiskRules.load();
      Map<String, Decimal> stages = LOBA_Probabilidade.stageProbabilities();
      for (
        LOBA_OpportunityContext context : LOBA_OpportunityContextService.getContexts(
            dealIds
          )
          .values()
      ) {
        LOBA_RiskScoringService.Result risk = LOBA_RiskScoringService.score(
          context,
          rules
        );
        dealCardById.put(
          context.opportunityId,
          LOBA_Cartoes.opportunity(context)
        );
        dealLineById.put(
          context.opportunityId,
          joined(
            new List<String>{
              context.name,
              context.stage,
              LOBA_OpportunityContextFormatter.formatMoney(context.amount),
              'prob. ' +
              LOBA_Probabilidade.estimate(context, risk, stages).percent +
              ' %',
              'risco ' +
              label(Opportunity.LOBA_Risco_Nivel__c, risk.level) +
              ' ' +
              risk.score
            }
          )
        );
      }
    }
  }
}
