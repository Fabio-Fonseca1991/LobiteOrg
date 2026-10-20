/**
 * One deal in the Agente Comercial's week plan (LOBA_PlaneadorSemana): its priority group, whether it gets a visit or
 * a task, and its plan item, worded by LOBA_PlanoSemanaMotivos. Ordem puts deals in priority order.
 */
public with sharing class LOBA_PlanoSemanaEntrada {
  public LOBA_PlanoSemanaFactos.Deal deal;
  /** LOBA_PlaneadorSemana.GROUP_ESCALATED to GROUP_CLOSING. */
  public Integer priority;
  public Boolean visit;
  /** A visit that did not fit: a call to book it. */
  public Boolean bookVisit = false;
  public Date firstDay;
  /** Day the plan is built. */
  public Date today;

  /**
   * A deal with its group and what it gets.
   * @param deal The deal
   * @param priority Its priority group
   * @param visit True when it gets a visit (LOBA_PlaneadorSemana.needsVisit)
   * @param firstDay First day of the plan
   * @param today Day the plan is built
   */
  public LOBA_PlanoSemanaEntrada(
    LOBA_PlanoSemanaFactos.Deal deal,
    Integer priority,
    Boolean visit,
    Date firstDay,
    Date today
  ) {
    this.deal = deal;
    this.priority = priority;
    this.visit = visit;
    this.firstDay = firstDay;
    this.today = today;
  }

  private String taskType() {
    if (priority == LOBA_PlaneadorSemana.GROUP_CLOSING) {
      return LOBA_PlanoSemana.TYPE_CONFIRM_CLOSE;
    }
    return deal.channel == LOBA_PlaneadorSemana.CHANNEL_WHATSAPP && !bookVisit
      ? LOBA_PlanoSemana.TYPE_WHATSAPP
      : LOBA_PlanoSemana.TYPE_CALL;
  }

  /**
   * The visit item.
   * @param day Its day
   * @param slot Its start, "HH:mm"
   * @return The item
   */
  public LOBA_PlanoSemana.Item visitItem(Date day, String slot) {
    LOBA_PlanoSemana.Item item = baseItem(day);
    item.tipo = LOBA_PlanoSemana.TYPE_VISIT;
    item.hora = slot;
    item.assunto = LOBA_PlanoSemanaMotivos.visitSubject(deal);
    item.motivo = LOBA_PlanoSemanaMotivos.visitReason(deal, priority);
    item.detalhe = LOBA_PlanoSemanaMotivos.detail(
      deal,
      priority,
      true,
      false,
      firstDay,
      today
    );
    return item;
  }

  /**
   * The task item (a call, a WhatsApp, a call to book the visit, or a close to confirm).
   * @param day Its day
   * @return The item
   */
  public LOBA_PlanoSemana.Item taskItem(Date day) {
    LOBA_PlanoSemana.Item item = baseItem(day);
    item.tipo = taskType();
    item.assunto = LOBA_PlanoSemanaMotivos.taskSubject(
      deal,
      item.tipo,
      bookVisit
    );
    item.motivo = LOBA_PlanoSemanaMotivos.taskReason(
      deal,
      priority,
      bookVisit,
      firstDay,
      today
    );
    item.detalhe = LOBA_PlanoSemanaMotivos.detail(
      deal,
      priority,
      false,
      bookVisit,
      firstDay,
      today
    );
    return item;
  }

  private LOBA_PlanoSemana.Item baseItem(Date day) {
    LOBA_PlanoSemana.Item item = new LOBA_PlanoSemana.Item();
    item.dia = day;
    item.grupo = priority;
    item.prospecao = false;
    item.oportunidadeId = deal.opportunityId;
    item.oportunidade = deal.name;
    item.contaId = deal.accountId;
    item.conta = deal.accountName;
    item.regiao = deal.regionLabel;
    item.contactoId = deal.contactId;
    item.contacto = deal.contactName;
    item.alerta = deal.alertOpen == true;
    return item;
  }

  /**
   * Priority order: group, higher amount, nearer close date, name.
   */
  public class Ordem implements Comparator<LOBA_PlanoSemanaEntrada> {
    /**
     * @param left One entry
     * @param right Another entry
     * @return Negative when left comes first
     */
    public Integer compare(
      LOBA_PlanoSemanaEntrada left,
      LOBA_PlanoSemanaEntrada right
    ) {
      if (left.priority != right.priority) {
        return left.priority - right.priority;
      }
      Decimal leftAmount = left.deal.amount ?? -1;
      Decimal rightAmount = right.deal.amount ?? -1;
      if (leftAmount != rightAmount) {
        return leftAmount > rightAmount ? -1 : 1;
      }
      Date farAway = Date.newInstance(4000, 1, 1);
      Date leftClose = left.deal.closeDate ?? farAway;
      Date rightClose = right.deal.closeDate ?? farAway;
      if (leftClose != rightClose) {
        return leftClose < rightClose ? -1 : 1;
      }
      return (left.deal.name ?? '').compareTo(right.deal.name ?? '');
    }
  }
}
