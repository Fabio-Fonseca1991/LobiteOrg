/**
 * Turns a LOBA_PR_OpportunityContext into the compact pt-PT text the prompt templates read (roadmap 1.5 and 3.1).
 * One labelled block per line, numbers and dates already formatted the Portuguese way, and a SEM DADOS line that
 * lists what is missing, so the prompt can say "sem dados" instead of guessing. Pure formatting: no queries.
 *
 * @example
 * String text = LOBA_PR_OpportunityContextFormatter.format(LOBA_PR_OpportunityContextService.getContext(opportunityId));
 * Clone of LOBA_OpportunityContextFormatter (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_OpportunityContextFormatter {
  private static final String SEPARATOR = ' · ';
  private static final String NOTHING = '—';
  private static final String CURRENCY_SUFFIX = ' €';
  private static final String ERROR_NO_CONTEXT = 'Contexto em falta.';
  /** Quote statuses after the client answered: no validity to show. */
  private static final Set<String> FINAL_QUOTE_STATUSES = new Set<String>{
    'Accepted',
    'Denied'
  };

  private LOBA_PR_OpportunityContextFormatter() {
    // Static methods only.
  }

  // ─── Public API ──────────────────────────────────────────────────────

  /**
   * Formats a context as prompt text.
   * @param context The context built by LOBA_PR_OpportunityContextService
   * @return One block per line: OPORTUNIDADE, details, PROPOSTA, CONTA, ATIVIDADE, DECISOR, COMPRAS, SEMELHANTES, SEM DADOS
   * @throws IllegalArgumentException when the context is null
   */
  public static String format(LOBA_PR_OpportunityContext context) {
    if (context == null) {
      throw new IllegalArgumentException(ERROR_NO_CONTEXT);
    }
    List<String> lines = new List<String>{
      'OPORTUNIDADE ' + context.name,
      headlineLine(context)
    };
    String details = detailsLine(context);
    if (String.isNotBlank(details)) {
      lines.add(details);
    }
    lines.add('PROPOSTA ' + proposalLine(context));
    lines.add('CONTA ' + accountLine(context));
    lines.add('ATIVIDADE ' + activityLine(context));
    lines.add('DECISOR ' + decisionMakerLine(context));
    lines.add('COMPRAS 12 meses: ' + purchasesLine(context));
    lines.add('SEMELHANTES ' + similarLine(context.similarDeals));
    lines.add(
      'SEM DADOS ' +
      (context.missingData.isEmpty()
        ? NOTHING
        : String.join(context.missingData, ', '))
    );
    return String.join(lines, '\n');
  }

  /**
   * Formats an amount in euros the Portuguese way, without cents: 45000 → "45 000 €".
   * @param value Amount
   * @return Formatted amount, or null for null
   */
  public static String formatMoney(Decimal value) {
    if (value == null) {
      return null;
    }
    Long rounded = value.setScale(0, System.RoundingMode.HALF_UP).longValue();
    String digits = String.valueOf(Math.abs(rounded));
    String grouped = '';
    while (digits.length() > 3) {
      grouped = ' ' + digits.right(3) + grouped;
      digits = digits.left(digits.length() - 3);
    }
    return (rounded < 0 ? '-' : '') + digits + grouped + CURRENCY_SUFFIX;
  }

  /**
   * Formats a date as dd/MM/yyyy.
   * @param value Date
   * @return Formatted date, or null for null
   */
  public static String formatDate(Date value) {
    return value == null ? null : formatDayMonth(value) + '/' + value.year();
  }

  // ─── Lines ───────────────────────────────────────────────────────────

  private static String headlineLine(LOBA_PR_OpportunityContext context) {
    return joinParts(
      new List<String>{
        context.recordTypeLabel,
        context.stage,
        formatMoney(context.amount) ?? 'valor sem dados',
        closeDatePhrase(context)
      }
    );
  }

  private static String closeDatePhrase(LOBA_PR_OpportunityContext context) {
    if (context.closeDate == null) {
      return null;
    }
    Integer days = context.daysToClose;
    String whenText;
    if (days == 0) {
      whenText = 'hoje';
    } else if (days > 0) {
      whenText = 'daqui a ' + daysText(days);
    } else if (context.closeDatePassed) {
      whenText = 'ultrapassado há ' + daysText(-days);
    } else {
      whenText = 'há ' + daysText(-days);
    }
    return 'fecho ' + formatDate(context.closeDate) + ' (' + whenText + ')';
  }

  private static String detailsLine(LOBA_PR_OpportunityContext context) {
    List<String> parts = new List<String>();
    if (String.isNotBlank(context.equipmentToReplace)) {
      parts.add(
        'Equipamento: ' +
          context.equipmentToReplace +
          (context.equipmentFamily == null
            ? ''
            : ' (' + context.equipmentFamily + ')')
      );
    } else if (context.equipmentFamily != null) {
      parts.add('Família: ' + context.equipmentFamily);
    }
    addProjectParts(parts, context);
    if (context.contractType != null) {
      parts.add(context.contractType);
    }
    if (context.currentContractEnd != null) {
      parts.add(
        'contrato atual acaba a ' + formatDate(context.currentContractEnd)
      );
    }
    if (context.clientBudget != null) {
      parts.add('orçamento indicado ' + formatMoney(context.clientBudget));
    }
    // The account line already names the current competitor; repeat it here only when this deal differs.
    if (
      String.isNotBlank(context.competitor) &&
      context.competitor != context.currentCompetitor
    ) {
      parts.add('concorrente ' + context.competitor);
    }
    return joinParts(parts).capitalize();
  }

  private static void addProjectParts(
    List<String> parts,
    LOBA_PR_OpportunityContext context
  ) {
    if (context.openingDate != null) {
      parts.add('abertura ' + formatDate(context.openingDate));
    }
    if (context.energy != null) {
      parts.add('energia ' + context.energy.toLowerCase());
    }
    if (context.plannedMealsPerDay != null) {
      parts.add(formatNumber(context.plannedMealsPerDay) + ' refeições/dia');
    }
    if (!context.serviceTypes.isEmpty()) {
      parts.add('serviço: ' + String.join(context.serviceTypes, ', '));
    }
    if (context.availablePowerKw != null) {
      parts.add(formatNumber(context.availablePowerKw) + ' kW disponíveis');
    }
    if (context.kitchenAreaM2 != null) {
      parts.add('cozinha com ' + formatNumber(context.kitchenAreaM2) + ' m²');
    }
  }

  /** E.g. "nº 00000012 · Apresentada · 45 000 € · enviada a 08/09/2026 · válida até 08/10/2026 (expirou há 7 dias)". */
  private static String proposalLine(LOBA_PR_OpportunityContext context) {
    LOBA_PR_OpportunityContext.Proposal proposal = context.proposal;
    if (proposal == null) {
      return 'nenhuma';
    }
    List<String> parts = new List<String>{
      'nº ' + proposal.quoteNumber,
      proposal.status,
      formatMoney(proposal.total)
    };
    if (proposal.notYetSent()) {
      parts.add('ainda não enviada ao cliente');
    } else if (proposal.sentDate != null) {
      parts.add('enviada a ' + formatDate(proposal.sentDate));
    }
    // The validity starts when it is presented (LOBA_QuoteHandler) and ends with the client's answer.
    if (
      proposal.expirationDate != null &&
      !proposal.notYetSent() &&
      !FINAL_QUOTE_STATUSES.contains(proposal.statusValue)
    ) {
      parts.add(
        'válida até ' +
          formatDate(proposal.expirationDate) +
          ' (' +
          expiryText(proposal.daysToExpiry) +
          ')'
      );
    }
    if (context.proposalCount > 1) {
      parts.add(context.proposalCount + ' versões');
    }
    if (proposal.synced != true) {
      parts.add('não sincronizada com a oportunidade');
    }
    return joinParts(parts);
  }

  private static String expiryText(Integer days) {
    if (days == 0) {
      return 'expira hoje';
    }
    return days > 0
      ? 'expira daqui a ' + daysText(days)
      : 'expirou há ' + daysText(-days);
  }

  private static String accountLine(LOBA_PR_OpportunityContext context) {
    if (context.accountId == null) {
      return 'sem conta';
    }
    List<String> parts = new List<String>{
      context.accountName,
      context.accountProfile
    };
    if (context.accountPotential != null) {
      parts.add('Potencial ' + context.accountPotential);
    }
    parts.add(context.customerType);
    if (String.isNotBlank(context.currentCompetitor)) {
      parts.add('concorrente atual: ' + context.currentCompetitor);
    }
    if (context.lastOrderDate != null) {
      parts.add('última encomenda ' + formatDate(context.lastOrderDate));
    }
    return joinParts(parts);
  }

  private static String activityLine(LOBA_PR_OpportunityContext context) {
    String lastActivity;
    if (context.lastActivityDate == null) {
      lastActivity = 'sem atividades registadas';
    } else if (context.daysSinceLastActivity == 0) {
      lastActivity = 'última hoje';
    } else {
      lastActivity =
        'última há ' +
        daysText(context.daysSinceLastActivity) +
        ' (' +
        formatDate(context.lastActivityDate) +
        ')';
    }
    String inStage;
    if (context.daysInStage != null && !context.isClosed) {
      inStage =
        'na fase ' +
        context.stage +
        ' há ' +
        daysText(context.daysInStage) +
        (context.stageSinceCreation ? ' (desde a criação)' : '');
    }
    return joinParts(new List<String>{ lastActivity, inStage });
  }

  private static String decisionMakerLine(LOBA_PR_OpportunityContext context) {
    LOBA_PR_OpportunityContext.Person person = context.decisionMaker;
    if (person == null) {
      return 'nenhum contacto com o papel Decisor';
    }
    List<String> parts = new List<String>{
      person.name + (String.isBlank(person.title) ? '' : ', ' + person.title)
    };
    if (person.preferredChannel != null) {
      parts.add('prefere ' + person.preferredChannel);
    }
    parts.add(emailsPhrase(context));
    return joinParts(parts);
  }

  private static String emailsPhrase(LOBA_PR_OpportunityContext context) {
    Integer count = context.lastEmailDates.size();
    if (count == 0) {
      return 'sem emails registados';
    }
    if (count == 1) {
      return 'último email ' +
        (context.unopenedEmails == 1 ? 'por abrir' : 'aberto') +
        ' (' +
        formatDayMonth(context.lastEmailDates[0]) +
        ')';
    }
    // Newest first in the context; oldest first in the text.
    String dates =
      ' (' +
      formatDayMonth(context.lastEmailDates[1]) +
      ' e ' +
      formatDayMonth(context.lastEmailDates[0]) +
      ')';
    if (context.unopenedEmails == 2) {
      return '2 últimos emails por abrir' + dates;
    }
    if (context.unopenedEmails == 1) {
      return '1 dos 2 últimos emails por abrir' + dates;
    }
    return '2 últimos emails abertos' + dates;
  }

  private static String purchasesLine(LOBA_PR_OpportunityContext context) {
    if (context.purchases.isEmpty()) {
      return 'nenhuma';
    }
    List<String> items = new List<String>();
    for (LOBA_PR_OpportunityContext.Purchase purchase : context.purchases) {
      items.add(purchaseText(purchase));
    }
    String text =
      context.purchaseCount +
      (context.purchaseCount == 1 ? ' ganha: ' : ' ganhas: ') +
      String.join(items, '; ');
    Integer notShown = context.purchaseCount - context.purchases.size();
    return notShown > 0 ? text + '; e mais ' + notShown : text;
  }

  private static String purchaseText(
    LOBA_PR_OpportunityContext.Purchase purchase
  ) {
    String text = formatDate(purchase.closeDate);
    if (purchase.recordTypeLabel != null) {
      text += ' ' + purchase.recordTypeLabel;
    }
    if (!purchase.families.isEmpty()) {
      text += ' (' + String.join(purchase.families, ', ') + ')';
    }
    if (purchase.amount != null) {
      text += ' ' + formatMoney(purchase.amount);
    }
    return purchase.sameFamily ? text + ', mesma família' : text;
  }

  private static String similarLine(
    LOBA_PR_OpportunityContext.SimilarDeals similar
  ) {
    if (similar == null) {
      return 'sem dados';
    }
    String text = similar.scope + ', 12 meses: ';
    if (similar.closedCount == 0) {
      return text + 'nenhuma fechada';
    }
    text +=
      similar.closedCount +
      (similar.closedCount == 1 ? ' fechada, ' : ' fechadas, ') +
      similar.wonCount +
      (similar.wonCount == 1 ? ' ganha' : ' ganhas') +
      ' (' +
      similar.winRatePercent +
      ' %)';
    if (similar.averageCycleDays != null) {
      text += ', ciclo médio ' + daysText(similar.averageCycleDays);
    }
    if (!similar.lossReasons.isEmpty()) {
      text += '; perdas: ' + String.join(similar.lossReasons, ', ');
    }
    return text;
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static String joinParts(List<String> parts) {
    List<String> present = new List<String>();
    for (String part : parts) {
      if (String.isNotBlank(part)) {
        present.add(part);
      }
    }
    return String.join(present, SEPARATOR);
  }

  private static String daysText(Integer days) {
    return days + (days == 1 ? ' dia' : ' dias');
  }

  private static String formatDayMonth(Date value) {
    return String.valueOf(value.day()).leftPad(2, '0') +
      '/' +
      String.valueOf(value.month()).leftPad(2, '0');
  }

  private static String formatNumber(Decimal value) {
    return value.stripTrailingZeros().toPlainString().replace('.', ',');
  }
}
