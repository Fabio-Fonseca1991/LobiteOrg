/**
 * The facts the Agente Comercial's week plan is built from (LOBA_PlaneadorSemana.plan): the rep's open deals with
 * risk, alert and decision-maker, his establishments that may be visited as nearby prospects, the times he is busy,
 * the holidays and the deals that already have something that week. Loaded by LOBA_PlanearSemana, which maps its
 * records with the factories at the end; built by hand in the planner's tests.
 */
public with sharing class LOBA_PlanoSemanaFactos {
  private static final String ALERT_OPEN = 'Por tratar';

  /**
   * An open deal of the rep, with the facts the rules read.
   */
  public class Deal {
    public Id opportunityId;
    public String name;
    public Id accountId;
    public String accountName;
    /** Conta-mãe of the account, for "mesmo grupo". */
    public Id parentId;
    /** LOBA_Regiao__c API value, e.g. RA Madeira. */
    public String region;
    public String regionLabel;
    /** LOBA_Categoria__c API value. */
    public String category;
    /** LOBA_Tipo_Estabelecimento__c API value. */
    public String establishmentType;
    /** Account location; null without geocode. */
    public Location place;
    public Decimal amount;
    public Date closeDate;
    /** Stage, e.g. Levantamento técnico. */
    public String stage;
    /** LOBA_Risco_Nivel__c API value: Alto, Medio or Baixo. */
    public String riskLevel;
    public String riskLabel;
    public Integer riskScore;
    /** The heaviest risk reason. */
    public String riskReason;
    /** All risk reasons, heaviest first. */
    public List<String> riskReasons = new List<String>();
    /** An alert Por tratar. */
    public Boolean alertOpen = false;
    /** That alert was escalated to the manager. */
    public Boolean alertEscalated = false;
    /** Decision-maker; null when there is none. */
    public Id contactId;
    public String contactName;
    /** Decision-maker's preferred channel: Presencial, Telefone, WhatsApp, Email or null. */
    public String channel;
  }

  /**
   * An establishment of the rep that may fill a free visit slot (the caller keeps only those with no open deal and
   * no purchase in the last 12 months).
   */
  public class Prospect {
    public Id accountId;
    public String name;
    public Id parentId;
    public String regionLabel;
    public String category;
    public String establishmentType;
    /** E.g. "Hotel 4 estrelas". */
    public String description;
    /** LOBA_Potencial__c: A, B or C. */
    public String potential;
    public Location place;
    /** Account signals (LOBA_SinaisConta), pt-PT. */
    public List<String> signals = new List<String>();
  }

  /**
   * A time the rep is already busy (an event).
   */
  public class Busy {
    public Datetime starts;
    public Datetime ends;

    /**
     * @param starts Start
     * @param ends End
     */
    public Busy(Datetime starts, Datetime ends) {
      this.starts = starts;
      this.ends = ends;
    }
  }

  /**
   * Everything the plan is built from.
   */
  public class Input {
    /** First day to plan (Monday, or today when the week has started). */
    public Date firstDay;
    /** Last day to plan (Friday). */
    public Date lastDay;
    /** Now: earlier slots are skipped. */
    public Datetime now;
    public List<Deal> deals = new List<Deal>();
    public List<Prospect> prospects = new List<Prospect>();
    public List<Busy> busy = new List<Busy>();
    /** Holiday name by date. */
    public Map<Date, String> holidays = new Map<Date, String>();
    /** Deals that already have an open task or a meeting in the week. */
    public Set<Id> alreadyPlanned = new Set<Id>();
  }

  // ─── From the records (LOBA_PlanearSemana) ──────────────────────────

  /**
   * A deal as the planner reads it.
   * @param context Its context (LOBA_OpportunityContextService)
   * @param risk Its risk (LOBA_RiskScoringService)
   * @param alert Its latest risk alert, or null
   * @param record Its account with region, category, type and geocode, or null
   * @return The deal
   */
  public static Deal dealOf(
    LOBA_OpportunityContext context,
    LOBA_RiskScoringService.Result risk,
    LOBA_Alerta__c alert,
    Account record
  ) {
    Deal deal = new Deal();
    deal.opportunityId = context.opportunityId;
    deal.name = context.name;
    deal.accountId = context.accountId;
    deal.accountName = context.accountName;
    deal.amount = context.amount;
    deal.closeDate = context.closeDate;
    deal.stage = context.stage;
    deal.riskLevel = risk.level;
    deal.riskLabel = LOBA_PicklistLabels.labelOf(
      Opportunity.LOBA_Risco_Nivel__c,
      risk.level
    );
    deal.riskScore = risk.score;
    deal.riskReasons = risk.reasons ?? new List<String>();
    deal.riskReason = deal.riskReasons.isEmpty() ? null : deal.riskReasons[0];
    deal.alertOpen = alert != null && alert.LOBA_Estado__c == ALERT_OPEN;
    deal.alertEscalated = deal.alertOpen && alert.LOBA_Escalado_Em__c != null;
    if (context.decisionMaker != null) {
      deal.contactId = context.decisionMaker.contactId;
      deal.contactName = context.decisionMaker.name;
      deal.channel = context.decisionMaker.preferredChannel;
    }
    if (record != null) {
      deal.parentId = record.ParentId;
      deal.region = record.LOBA_Regiao__c;
      deal.regionLabel = LOBA_PicklistLabels.labelOf(
        Account.LOBA_Regiao__c,
        record.LOBA_Regiao__c
      );
      deal.category = record.LOBA_Categoria__c;
      deal.establishmentType = record.LOBA_Tipo_Estabelecimento__c;
      deal.place = place(record);
    }
    return deal;
  }

  /**
   * An establishment of the rep as a possible prospect visit.
   * @param record The account with region, category, type, stars, potential, geocode and signal fields
   * @param today Today, for its signals
   * @return The prospect
   */
  public static Prospect prospectOf(Account record, Date today) {
    Prospect prospect = new Prospect();
    prospect.accountId = record.Id;
    prospect.name = record.Name;
    prospect.parentId = record.ParentId;
    prospect.regionLabel = LOBA_PicklistLabels.labelOf(
      Account.LOBA_Regiao__c,
      record.LOBA_Regiao__c
    );
    prospect.category = record.LOBA_Categoria__c;
    prospect.establishmentType = record.LOBA_Tipo_Estabelecimento__c;
    prospect.description = description(record);
    prospect.potential = record.LOBA_Potencial__c;
    prospect.place = place(record);
    prospect.signals = LOBA_SinaisConta.signals(record, today);
    return prospect;
  }

  /** "Hotel 4 estrelas", or just the type when there are no stars. */
  private static String description(Account record) {
    String type = LOBA_PicklistLabels.labelOf(
      Account.LOBA_Tipo_Estabelecimento__c,
      record.LOBA_Tipo_Estabelecimento__c
    );
    String stars = record.LOBA_Classificacao__c;
    if (String.isBlank(stars) || stars.startsWith('Sem')) {
      return type;
    }
    return type +
      ' ' +
      LOBA_PicklistLabels.labelOf(Account.LOBA_Classificacao__c, stars);
  }

  private static Location place(Account record) {
    return record.BillingLatitude == null ||
      record.BillingLongitude == null
      ? null
      : Location.newInstance(record.BillingLatitude, record.BillingLongitude);
  }

  /**
   * An event as a busy period; an all-day event takes the whole day, Lisbon time.
   * @param meeting The event
   * @return The busy period
   */
  public static Busy busyOf(Event meeting) {
    if (meeting.IsAllDayEvent || meeting.StartDateTime == null) {
      Datetime starts = LOBA_DataHora.lisbon(
        meeting.ActivityDate,
        Time.newInstance(0, 0, 0, 0)
      );
      return new Busy(starts, starts.addDays(1));
    }
    return new Busy(
      meeting.StartDateTime,
      meeting.EndDateTime ?? meeting.StartDateTime.addHours(1)
    );
  }
}
