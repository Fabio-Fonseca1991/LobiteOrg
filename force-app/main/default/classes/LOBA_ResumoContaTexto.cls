/**
 * The words of "LOBA Resumo da conta" (LOBA_ResumoConta): one line per section (CONTA, GRUPO, ESTABELECIMENTOS or
 * SAZONALIDADE, SINAIS, FORNECEDOR ATUAL, OPORTUNIDADES ABERTAS, ÚLTIMA INTERAÇÃO, COMPRAS, REFERÊNCIA REGIONAL, SEM
 * DADOS), from what LOBA_ResumoContaFactos loaded; the regional reference comes from its custom metadata. No queries.
 */
public with sharing class LOBA_ResumoContaTexto {
  private static String ENTITY {
    get {
      return LOBA_Config.groupRecordType();
    }
  }
  private static final String NATIONAL = 'Portugal';
  private static final String NONE = 'sem dados';

  private LOBA_ResumoContaTexto() {
    // Static methods only.
  }

  /**
   * The summary of one account, one section per line.
   * @param record The account (LOBA_AgentSelector.selectAccounts)
   * @param facts What was loaded for the call
   * @param today Today
   * @return The text the agent reads
   */
  public static String summary(
    Account record,
    LOBA_ResumoContaFactos facts,
    Date today
  ) {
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
    // Without a conta corrente in this organisation (LOBA_Capacidades) there is no line to say «sem dados».
    if (LOBA_Capacidades.isOn(LOBA_Capacidades.CURRENT_ACCOUNT)) {
      lines.add(
        LOBA_ContaCorrente.linha(
          LOBA_ContaCorrente.of(record, LOBA_RegrasProposta.get())
        )
      );
    }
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
    LOBA_ResumoContaFactos facts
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

  private static String dealsLine(Set<Id> scope, LOBA_ResumoContaFactos facts) {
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
    LOBA_ResumoContaFactos facts,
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
    LOBA_ResumoContaFactos facts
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

  /** Perfil and Potencial are an establishment's (their formulas read its tipologia): a group never has them. */
  private static List<String> missing(Account record) {
    List<String> missing = new List<String>();
    Boolean establishment = record.RecordType?.DeveloperName != ENTITY;
    if (establishment && record.LOBA_Potencial__c == null) {
      missing.add('potencial');
    }
    if (establishment && String.isBlank(record.LOBA_Perfil__c)) {
      missing.add('perfil');
    }
    if (record.LOBA_Regiao__c == null) {
      missing.add('região');
    }
    if (establishment) {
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

  /**
   * The parts that have something, joined with " · ".
   * @param parts Parts, some blank
   * @return The joined text
   */
  public static String joined(List<String> parts) {
    List<String> filled = new List<String>();
    for (String part : parts) {
      if (String.isNotBlank(part)) {
        filled.add(part);
      }
    }
    return String.join(filled, ' · ');
  }
}
