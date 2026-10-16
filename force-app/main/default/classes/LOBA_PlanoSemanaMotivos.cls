/**
 * Subjects and reasons of the week plan's deal items (pt-PT): what the rep reads in the plan and, after his OK, in
 * the subject and description of the events and tasks. Prospect visits are worded by LOBA_ProspectosPerto.
 *
 * @example
 * String why = LOBA_PlanoSemanaMotivos.visitReason(deal, LOBA_PlaneadorSemana.GROUP_ESCALATED);
 * // "Alto 60, alerta escalado: Sem atividade há 24 dias (limite 14); Rui Matos prefere telefone: liga antes a confirmar"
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
   * Why a deal is visited: risk and alert, how to confirm the visit with the decision-maker, site survey.
   * @param deal The deal
   * @param priority Its group
   * @return The reason
   */
  public static String visitReason(
    LOBA_PlanoSemanaFactos.Deal deal,
    Integer priority
  ) {
    return join(
      new List<String>{
        riskText(deal, priority),
        visitChannelText(deal),
        deal.stage == LOBA_PlaneadorSemana.SURVEY_STAGE
          ? 'levantamento técnico no local'
          : null
      }
    );
  }

  /**
   * Subject of a task: "Ligar a <decisor> · <oportunidade>", "WhatsApp a …", "Identificar o decisor · …",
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
    if (type == LOBA_PlanoSemana.TYPE_CONFIRM_CLOSE) {
      return 'Confirmar fecho · ' + deal.name;
    }
    if (deal.contactName == null) {
      return (bookVisit ? 'Marcar visita' : 'Identificar o decisor') +
        ' · ' +
        deal.name;
    }
    if (bookVisit) {
      return 'Marcar visita com ' + deal.contactName + ' · ' + deal.name;
    }
    return (type == LOBA_PlanoSemana.TYPE_WHATSAPP
        ? 'WhatsApp a '
        : 'Ligar a ') +
      deal.contactName +
      ' · ' +
      deal.name;
  }

  /**
   * Why a deal gets a task: risk and alert, or the close date; islands, a visit that did not fit, the channel.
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
    return join(
      new List<String>{
        riskText(deal, priority),
        closeText(deal, priority, firstDay, today),
        taskChannelText(deal, priority, bookVisit)
      }
    );
  }

  /** "Alto 60, alerta escalado: Sem atividade há 24 dias (limite 14)"; null for a Baixo deal closing. */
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
      text += ', alerta por tratar';
    }
    return String.isBlank(deal.riskReason)
      ? text
      : text + ': ' + deal.riskReason;
  }

  /**
   * "fecho previsto a 21/10/2026"; before today, "… já passou: confirmar ou atualizar a data"; after today but before
   * the planned week, "…, antes desta semana: confirmar ou atualizar a data". Null unless the deal is a Baixo closing.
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
        ' já passou: confirmar ou atualizar a data';
    }
    if (deal.closeDate < firstDay) {
      return 'fecho previsto a ' +
        closeDate +
        ', antes desta semana: confirmar ou atualizar a data';
    }
    return 'fecho previsto a ' + closeDate;
  }

  private static String visitChannelText(LOBA_PlanoSemanaFactos.Deal deal) {
    if (deal.contactName == null) {
      return 'sem decisor identificado: identificar no local';
    }
    if (deal.channel == LOBA_PlaneadorSemana.CHANNEL_IN_PERSON) {
      return deal.contactName + ' prefere presencial';
    }
    if (deal.channel == LOBA_PlaneadorSemana.CHANNEL_PHONE) {
      return deal.contactName + ' prefere telefone: liga antes a confirmar';
    }
    if (deal.channel == LOBA_PlaneadorSemana.CHANNEL_WHATSAPP) {
      return deal.contactName +
        ' prefere WhatsApp: confirma antes por mensagem';
    }
    if (deal.channel == LOBA_PlaneadorSemana.CHANNEL_EMAIL) {
      return deal.contactName + ' prefere email: confirma antes por email';
    }
    return deal.contactName + ': confirma antes a visita';
  }

  private static String taskChannelText(
    LOBA_PlanoSemanaFactos.Deal deal,
    Integer priority,
    Boolean bookVisit
  ) {
    List<String> parts = new List<String>();
    if (
      LOBA_PlaneadorSemana.ISLANDS.contains(deal.region) &&
      priority <= LOBA_PlaneadorSemana.GROUP_HIGH
    ) {
      parts.add(deal.regionLabel + ': sem visita, contacto à distância');
    }
    if (bookVisit) {
      parts.add('a visita não coube nesta semana');
    }
    if (deal.contactName == null) {
      parts.add('sem decisor identificado');
    } else if (
      deal.channel != null &&
      priority != LOBA_PlaneadorSemana.GROUP_CLOSING
    ) {
      parts.add(channelText(deal));
    }
    return join(parts);
  }

  /** "Rui Matos prefere telefone", "… prefere WhatsApp", "… prefere email: liga e confirma por email". */
  private static String channelText(LOBA_PlanoSemanaFactos.Deal deal) {
    if (deal.channel == LOBA_PlaneadorSemana.CHANNEL_EMAIL) {
      return deal.contactName + ' prefere email: liga e confirma por email';
    }
    return deal.contactName +
      ' prefere ' +
      (deal.channel == LOBA_PlaneadorSemana.CHANNEL_WHATSAPP
        ? deal.channel
        : deal.channel.toLowerCase());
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
