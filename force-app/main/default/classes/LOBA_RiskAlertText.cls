/**
 * Text of a risk alert (roadmap Fase 2.3), as in the LOBA slide: what is wrong, what to do and what the
 * client bought, built by rules from the fired risk signals and the opportunity context. The same text goes
 * in the bell notification, the emails and the alert log.
 *
 * @example
 * LOBA_RiskAlertText.Message message = LOBA_RiskAlertText.build(context, risk, Date.today());
 */
public with sharing class LOBA_RiskAlertText {
  /** Longest custom notification title. */
  public static final Integer MAX_TITLE = 250;
  /** Longest custom notification body. */
  public static final Integer MAX_BODY = 750;

  private static final String SEPARATOR = ' · ';
  private static final String CHANNEL_PHONE = 'Telefone';
  private static final String CHANNEL_WHATSAPP = 'WhatsApp';
  private static final String CHANNEL_IN_PERSON = 'Presencial';

  /**
   * Title and body of one alert.
   */
  public class Message {
    /** E.g. "Oportunidade em risco (Alto, 60)". */
    public String title { get; set; }
    /** Opportunity and amount, then facts, suggestions and the last purchase. */
    public String body { get; set; }
  }

  private LOBA_RiskAlertText() {
    // Static methods only.
  }

  /**
   * Builds the alert text.
   * @param context Opportunity context (LOBA_OpportunityContextService)
   * @param risk Its risk, with the fired signals heaviest first
   * @param today Reference day for "há N meses"
   * @return The message, within the notification limits
   */
  public static Message build(
    LOBA_OpportunityContext context,
    LOBA_RiskScoringService.Result risk,
    Date today
  ) {
    List<String> facts = new List<String>();
    List<String> suggestions = new List<String>();
    Boolean emailsIgnored = risk.signals.contains(
      LOBA_RiskRules.SIGNAL_IGNORED_EMAILS
    );
    for (String signal : risk.signals) {
      addFact(facts, signal, context);
      addSuggestion(suggestions, signal, context, emailsIgnored);
    }
    String header = context.name;
    if (context.amount != null) {
      header +=
        SEPARATOR +
        LOBA_OpportunityContextFormatter.formatMoney(context.amount);
    }
    List<String> sentences = new List<String>();
    if (!facts.isEmpty()) {
      sentences.add(String.join(facts, '; ').capitalize() + '.');
    }
    sentences.addAll(suggestions);
    String purchase = purchaseSentence(context, today);
    if (purchase != null) {
      sentences.add(purchase);
    }
    Message message = new Message();
    message.title = ('Oportunidade em risco (' +
      LOBA_PicklistLabels.labelOf(Opportunity.LOBA_Risco_Nivel__c, risk.level) +
      ', ' +
      risk.score +
      ')')
      .abbreviate(MAX_TITLE);
    String text = String.join(sentences, ' ');
    message.body = (header.abbreviate(
        Math.max(4, MAX_BODY - text.length() - 1)
      ) +
      '\n' +
      text)
      .abbreviate(MAX_BODY);
    return message;
  }

  private static void addFact(
    List<String> facts,
    String signal,
    LOBA_OpportunityContext context
  ) {
    if (signal == LOBA_RiskRules.SIGNAL_NO_ACTIVITY) {
      facts.add(
        context.daysSinceLastActivity == null
          ? 'sem atividade desde a criação, há ' +
            days(context.daysSinceCreated)
          : days(context.daysSinceLastActivity) + ' sem atividade'
      );
    } else if (signal == LOBA_RiskRules.SIGNAL_IGNORED_EMAILS) {
      facts.add(
        context.decisionMaker == null
          ? 'os 2 últimos emails não foram abertos'
          : 'o decisor (' +
            context.decisionMaker.name +
            ') não abriu os 2 últimos emails'
      );
    } else if (signal == LOBA_RiskRules.SIGNAL_CLOSE_DATE_PASSED) {
      Integer late = context.daysToClose == null ? 0 : -context.daysToClose;
      facts.add('a data de fecho passou há ' + days(late));
    } else if (signal == LOBA_RiskRules.SIGNAL_NO_DECISION_MAKER) {
      facts.add('não há decisor identificado');
    } else if (signal == LOBA_RiskRules.SIGNAL_STALLED_STAGE) {
      facts.add(days(context.daysInStage) + ' na fase ' + context.stage);
    } else if (signal == LOBA_RiskRules.SIGNAL_HIGH_SEASON) {
      facts.add(
        'a época alta começa daqui a ' + days(context.daysToHighSeason)
      );
    }
  }

  private static void addSuggestion(
    List<String> suggestions,
    String signal,
    LOBA_OpportunityContext context,
    Boolean emailsIgnored
  ) {
    if (signal == LOBA_RiskRules.SIGNAL_NO_ACTIVITY && !emailsIgnored) {
      suggestions.add('Agenda um contacto esta semana.');
    } else if (signal == LOBA_RiskRules.SIGNAL_IGNORED_EMAILS) {
      suggestions.add(
        channelSuggestion(context.decisionMaker?.preferredChannel)
      );
    } else if (signal == LOBA_RiskRules.SIGNAL_CLOSE_DATE_PASSED) {
      suggestions.add('Confirma ou atualiza a data de fecho.');
    } else if (signal == LOBA_RiskRules.SIGNAL_NO_DECISION_MAKER) {
      suggestions.add('Identifica o decisor e regista-o na oportunidade.');
    } else if (signal == LOBA_RiskRules.SIGNAL_STALLED_STAGE) {
      suggestions.add(
        'Define o próximo passo para sair da fase ' + context.stage + '.'
      );
    } else if (signal == LOBA_RiskRules.SIGNAL_HIGH_SEASON) {
      suggestions.add(
        'Acelera a decisão: a obra tem de acabar antes da época alta.'
      );
    }
  }

  private static String channelSuggestion(String channel) {
    if (channel == CHANNEL_PHONE) {
      return 'Sugiro contacto telefónico direto: prefere chamadas a emails.';
    }
    if (channel == CHANNEL_WHATSAPP) {
      return 'Sugiro uma mensagem por WhatsApp: prefere WhatsApp a emails.';
    }
    if (channel == CHANNEL_IN_PERSON) {
      return 'Sugiro uma visita: prefere o contacto presencial a emails.';
    }
    return 'Sugiro contacto telefónico direto: os emails não estão a resultar.';
  }

  /** The most recent same-family purchase, or else the most recent purchase (purchases are newest first). */
  private static String purchaseSentence(
    LOBA_OpportunityContext context,
    Date today
  ) {
    for (LOBA_OpportunityContext.Purchase purchase : context.purchases) {
      if (purchase.sameFamily == true) {
        return 'Comprou um produto da mesma família ' +
          ago(purchase.closeDate, today) +
          '.';
      }
    }
    if (context.purchases.isEmpty()) {
      return null;
    }
    return 'Última compra ' + ago(context.purchases[0].closeDate, today) + '.';
  }

  private static String ago(Date day, Date today) {
    Integer months = day.monthsBetween(today);
    if (day.addMonths(months) > today) {
      months--;
    }
    if (months < 1) {
      return 'há menos de um mês';
    }
    return months == 1 ? 'há 1 mês' : 'há ' + months + ' meses';
  }

  private static String days(Integer count) {
    return count == 1 ? '1 dia' : count + ' dias';
  }
}
