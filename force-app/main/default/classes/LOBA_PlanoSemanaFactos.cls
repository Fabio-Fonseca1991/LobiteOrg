/**
 * The facts the Agente Comercial's week plan is built from (LOBA_PlaneadorSemana.plan): the rep's open deals with
 * risk, alert and decision-maker, his establishments that may be visited as nearby prospects, the times he is busy,
 * the holidays and the deals that already have something that week. Loaded by LOBA_PlanearSemana; built by hand in
 * the planner's tests.
 */
public with sharing class LOBA_PlanoSemanaFactos {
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
}
