/**
 * Wording of the week plan's deal items (pt-PT), in two lengths: a short reason for the chat, where the rep decides
 * in a narrow panel, and the full detail for the description of the event or task, where he reads it when he does
 * it (Fábio, 2026-10-16). Subjects name the account; the record is linked to the deal. Prospect visits are worded by
 * LOBA_ProspectosPerto.
 *
 * @example
 * LOBA_PlanoSemanaMotivos.visitReason(deal, LOBA_PlaneadorSemana.GROUP_ALERT);
 * // "Alto 60, alerta: sem atividade há 24 dias; liga antes a Rui Matos"
 */
public with sharing class LOBA_PlanoSemanaMotivos {
  private LOBA_PlanoSemanaMotivos() {
    // Static methods only.
  }

  /**
   * @param deal The deal
   * @return "Visita · <account>"
   */
  public static String visitSubject(LOBA_PlanoSemanaFactos.Deal deal) {
    return 'Visita · ' + deal.accountName;
  }

  /**
   * Short reason of a deal visit: risk and its main reason, then how to confirm the visit.
   * @param deal The deal
   * @param priority Its group
   * @return E.g. "Alto 60, alerta: sem atividade há 24 dias; liga antes a Rui Matos"
   */
  public static String visitReason(
    LOBA_PlanoSemanaFactos.Deal deal,
    Integer priority
  ) {
    return join(
      new List<String>{
        riskText(deal, priority),
        visitChannelText(deal),
        isSurvey(deal) ? 'levantamento técnico no local' : null
      }
    );
  }

  /**
   * Subject of a task: "Ligar a <decisor> · <conta>", "WhatsApp a …", "Identificar o decisor · …",
   * "Marcar visita com … · …" or "Confirmar fecho · …".
   * @param deal The deal
   * @param type LOBA_PlanoSemana task type
   * @param bookVisit The task books a visit that did not fit in the week
   * @return The subject
   */
  public static String taskSubject(
    LOBA_PlanoSemanaFactos.Deal deal,
    String type,
    Boolean bookVisit
  ) {
    String account = deal.accountName;
    if (type == LOBA_PlanoSemana.TYPE_CONFIRM_CLOSE) {
      return 'Confirmar fecho · ' + account;
    }
    if (deal.contactName == null) {
      return (bookVisit ? 'Marcar visita' : 'Identificar o decisor') +
        ' · ' +
        account;
    }
    if (bookVisit) {
      return 'Marcar visita com ' + deal.contactName + ' · ' + account;
    }
    return (type == LOBA_PlanoSemana.TYPE_WHATSAPP
        ? 'WhatsApp a '
        : 'Ligar a ') +
      deal.contactName +
      ' · ' +
      account;
  }

  /**
   * Short reason of a task: risk and its main reason, or the close date; islands, a visit that did not fit, no
   * decision-maker, an email preference.
   * @param deal The deal
   * @param priority Its group
   * @param bookVisit The task books a visit that did not fit in the week
   * @param firstDay First day of the plan
   * @param today Day the plan is built (a close date before it has passed)
   * @return The reason; null when there is nothing to say
   */
  public static String taskReason(
    LOBA_PlanoSemanaFactos.Deal deal,
    Integer priority,
    Boolean bookVisit,
    Date firstDay,
    Date today
  ) {
    List<String> parts = new List<String>{
      riskText(deal, priority),
      closeText(deal, priority, firstDay, today)
    };
    if (isIsland(deal, priority)) {
      parts.add(deal.regionLabel + ', sem visita');
    }
    if (bookVisit) {
      parts.add('a visita não coube nesta semana');
    }
    if (deal.contactName == null) {
      parts.add('sem decisor identificado');
    } else if (
      deal.channel == LOBA_PlaneadorSemana.CHANNEL_EMAIL &&
      priority != LOBA_PlaneadorSemana.GROUP_CLOSING
    ) {
      parts.add('prefere email: confirma depois por email');
    }
    return join(parts);
  }

  /**
   * Full detail of a deal item, for the description of its event or task: the deal, the risk with all its reasons
   * and the alert, the decision-maker and how to reach him, and what this item is for.
   * @param deal The deal
   * @param priority Its group
   * @param visit True for a visit, false for a task
   * @param bookVisit The task books a visit that did not fit in the week
   * @param firstDay First day of the plan
   * @param today Day the plan is built
   * @return Lines separated by "\n"
   */
  public static String detail(
    LOBA_PlanoSemanaFactos.Deal deal,
    Integer priority,
    Boolean visit,
    Boolean bookVisit,
    Date firstDay,
    Date today
  ) {
    List<String> lines = new List<String>{ dealLine(deal) };
    if (priority == LOBA_PlaneadorSemana.GROUP_CLOSING) {
      lines.add(sentence(closeText(deal, priority, firstDay, today)));
    } else {
      lines.add(riskLine(deal));
    }
    lines.add(decisionMakerLine(deal, visit));
    if (isSurvey(deal) && visit) {
      lines.add('Levantamento técnico no local.');
    }
    if (isIsland(deal, priority) && !visit) {
      lines.add(
        deal.regionLabel + ': sem visita nesta semana, contacto à distância.'
      );
    }
    if (bookVisit) {
      lines.add(
        'A visita não coube nesta semana: combina o dia com o decisor.'
      );
    }
    return String.join(lines, '\n');
  }

  // ─── Short parts ─────────────────────────────────────────────────────

  /** "Alto 60, alerta: sem atividade há 24 dias"; null for a Baixo deal closing. */
  private static String riskText(
    LOBA_PlanoSemanaFactos.Deal deal,
    Integer priority
  ) {
    if (priority == LOBA_PlaneadorSemana.GROUP_CLOSING) {
      return null;
    }
    String text = (deal.riskLabel ?? deal.riskLevel) + ' ' + deal.riskScore;
    if (deal.alertEscalated == true) {
      text += ', alerta escalado';
    } else if (deal.alertOpen == true) {
      text += ', alerta';
    }
    String reason = shortReason(deal.riskReason);
    return reason == null ? text : text + ': ' + reason;
  }

  /** "Sem atividade há 24 dias (limite 14)" → "sem atividade há 24 dias". */
  @TestVisible
  private static String shortReason(String reason) {
    if (String.isBlank(reason)) {
      return null;
    }
    String text = reason.replaceAll('\\s*\\([^)]*\\)\\s*$', '').trim();
    return text.left(1).toLowerCase() + text.substring(1);
  }

  /**
   * "fecho a 21/10"; before today, "fecho a 05/10 já passou: confirma ou atualiza a data"; after today but before
   * the planned week, "fecho a 05/11, antes desta semana: confirma ou atualiza a data". Null unless a Baixo closing.
   */
  private static String closeText(
    LOBA_PlanoSemanaFactos.Deal deal,
    Integer priority,
    Date firstDay,
    Date today
  ) {
    if (priority != LOBA_PlaneadorSemana.GROUP_CLOSING) {
      return null;
    }
    String closeDate = LOBA_OpportunityContextFormatter.formatDate(
      deal.closeDate
    );
    if (deal.closeDate < today) {
      return 'fecho previsto a ' +
        closeDate +
        ' já passou: confirma ou atualiza a data';
    }
    if (deal.closeDate < firstDay) {
      return 'fecho previsto a ' +
        closeDate +
        ', antes desta semana: confirma ou atualiza a data';
    }
    return 'fecho previsto a ' + closeDate;
  }

  /** "liga antes a Rui Matos", "confirma por WhatsApp com …", "com …" (prefers in person), "identificar o decisor no local". */
  private static String visitChannelText(LOBA_PlanoSemanaFactos.Deal deal) {
    if (deal.contactName == null) {
      return 'identificar o decisor no local';
    }
    if (deal.channel == LOBA_PlaneadorSemana.CHANNEL_PHONE) {
      return 'liga antes a ' + deal.contactName;
    }
    if (deal.channel == LOBA_PlaneadorSemana.CHANNEL_WHATSAPP) {
      return 'confirma por WhatsApp com ' + deal.contactName;
    }
    if (deal.channel == LOBA_PlaneadorSemana.CHANNEL_EMAIL) {
      return 'confirma por email com ' + deal.contactName;
    }
    return 'com ' + deal.contactName;
  }

  // ─── Detail lines ────────────────────────────────────────────────────

  /** "Oportunidade: <name> · Proposta · 45 000 € · fecho 20/11/2026." */
  private static String dealLine(LOBA_PlanoSemanaFactos.Deal deal) {
    List<String> parts = new List<String>{ deal.name };
    if (String.isNotBlank(deal.stage)) {
      parts.add(deal.stage);
    }
    if (deal.amount != null) {
      parts.add(LOBA_OpportunityContextFormatter.formatMoney(deal.amount));
    }
    if (deal.closeDate != null) {
      parts.add(
        'fecho ' + LOBA_OpportunityContextFormatter.formatDate(deal.closeDate)
      );
    }
    return 'Oportunidade: ' + String.join(parts, ' · ') + '.';
  }

  /** "Risco Alto 60, alerta por tratar: Sem atividade há 24 dias (limite 14); Os 2 últimos … ." */
  private static String riskLine(LOBA_PlanoSemanaFactos.Deal deal) {
    String text =
      'Risco ' +
      (deal.riskLabel ?? deal.riskLevel) +
      ' ' +
      deal.riskScore;
    if (deal.alertEscalated == true) {
      text += ', alerta escalado ao gestor';
    } else if (deal.alertOpen == true) {
      text += ', alerta por tratar';
    }
    List<String> reasons = deal.riskReasons.isEmpty() && deal.riskReason != null
      ? new List<String>{ deal.riskReason }
      : deal.riskReasons;
    return reasons.isEmpty()
      ? text + '.'
      : text + ': ' + String.join(reasons, '; ') + '.';
  }

  /** "Decisor: Rui Matos, prefere telefone: liga antes a confirmar a visita." */
  private static String decisionMakerLine(
    LOBA_PlanoSemanaFactos.Deal deal,
    Boolean visit
  ) {
    if (deal.contactName == null) {
      return visit
        ? 'Sem decisor identificado: identifica-o no local.'
        : 'Sem decisor identificado: descobre quem decide.';
    }
    String text = 'Decisor: ' + deal.contactName;
    if (deal.channel == null) {
      return text + '.';
    }
    text += ', prefere ' + channelWord(deal.channel);
    if (!visit) {
      return text + '.';
    }
    if (deal.channel == LOBA_PlaneadorSemana.CHANNEL_IN_PERSON) {
      return text + '.';
    }
    return text +
      ': confirma a visita antes por ' +
      channelWord(deal.channel) +
      '.';
  }

  private static Boolean isSurvey(LOBA_PlanoSemanaFactos.Deal deal) {
    return deal.stage == LOBA_PlaneadorSemana.SURVEY_STAGE;
  }

  private static Boolean isIsland(
    LOBA_PlanoSemanaFactos.Deal deal,
    Integer priority
  ) {
    return LOBA_PlaneadorSemana.ISLANDS.contains(deal.region) &&
      priority <= LOBA_PlaneadorSemana.GROUP_HIGH;
  }

  /** "telefone", "email", "WhatsApp", "presencial". */
  private static String channelWord(String channel) {
    return channel == LOBA_PlaneadorSemana.CHANNEL_WHATSAPP
      ? channel
      : channel.toLowerCase();
  }

  /** "fecho previsto a … já passou: …" → "Fecho previsto a … já passou: … ." */
  private static String sentence(String text) {
    return String.isBlank(text)
      ? null
      : text.left(1).toUpperCase() + text.substring(1) + '.';
  }

  private static String join(List<String> parts) {
    List<String> kept = new List<String>();
    for (String part : parts) {
      if (String.isNotBlank(part)) {
        kept.add(part);
      }
    }
    return kept.isEmpty() ? null : String.join(kept, '; ');
  }
}
