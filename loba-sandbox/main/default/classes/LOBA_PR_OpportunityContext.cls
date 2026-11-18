/**
 * Snapshot of everything the LOBA agents need to know about one opportunity (roadmap 1.5).
 * Built by LOBA_PR_OpportunityContextService and turned into prompt text by LOBA_PR_OpportunityContextFormatter.
 * Every number is computed once, in Apex, so prompts read facts instead of calculating or inventing them.
 * Picklist values are already pt-PT labels.
 *
 * @example
 * LOBA_PR_OpportunityContext context = LOBA_PR_OpportunityContextService.getContext(opportunityId);
 * Boolean ignored = context.lastEmailsUnopened;
 * Clone of LOBA_OpportunityContext (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_OpportunityContext {
  /** Quote statuses of a proposal the client hasn't received yet (Passo 7: the rep validates, the manager approves). */
  public static final Set<String> QUOTE_NOT_SENT = new Set<String>{
    'Draft',
    'In Review',
    'Approved'
  };

  // ─── Opportunity ─────────────────────────────────────────────────────

  /** Opportunity Id. */
  public Id opportunityId { get; set; }
  /** Opportunity name. */
  public String name { get; set; }
  /** Record type developer name, e.g. LOBA_Substituicao_Equipamento. */
  public String recordTypeName { get; set; }
  /** Record type label, e.g. "Substituição de equipamento". */
  public String recordTypeLabel { get; set; }
  /** Stage label, e.g. "Proposta". */
  public String stage { get; set; }
  /** True when the opportunity is won or lost. */
  public Boolean isClosed { get; set; }
  /** Opportunity amount (the sum of the product lines when there are lines). */
  public Decimal amount { get; set; }
  /** Expected close date. */
  public Date closeDate { get; set; }
  /** Days until the close date; negative once it has passed. */
  public Integer daysToClose { get; set; }
  /** True when the close date has passed and the opportunity is still open. */
  public Boolean closeDatePassed { get; set; }
  /** Budget the client indicated (LOBA_Orcamento_Indicado__c). */
  public Decimal clientBudget { get; set; }
  /** Competitor on this opportunity (LOBA_Concorrente__c). */
  public String competitor { get; set; }

  // Substituição de equipamento
  /** Equipment to replace. */
  public String equipmentToReplace { get; set; }
  /** Family of the equipment to replace (label). */
  public String equipmentFamily { get; set; }

  // Projeto de cozinha
  /** Opening (or reopening) date of the kitchen. */
  public Date openingDate { get; set; }
  /** Energy (label). */
  public String energy { get; set; }
  /** Planned meals per day. */
  public Decimal plannedMealsPerDay { get; set; }
  /** Service types (labels). */
  public List<String> serviceTypes { get; set; }
  /** Available electrical power in kW. */
  public Decimal availablePowerKw { get; set; }
  /** Kitchen area in m². */
  public Decimal kitchenAreaM2 { get; set; }

  // Contrato
  /** Contract type (label). */
  public String contractType { get; set; }
  /** End date of the contract the client has today. */
  public Date currentContractEnd { get; set; }

  // ─── Account ─────────────────────────────────────────────────────────

  /** Account Id. */
  public Id accountId { get; set; }
  /** Account name. */
  public String accountName { get; set; }
  /** LOBA_Perfil__c, e.g. "Hotel · 5 estrelas · grupo · sazonal · Algarve". */
  public String accountProfile { get; set; }
  /** LOBA_Potencial__c: A, B or C. */
  public String accountPotential { get; set; }
  /** Account Type label: Prospect, Cliente or Ex-cliente. */
  public String customerType { get; set; }
  /** The competitor that supplies the account today (LOBA_Fornecedor_Atual__c). */
  public String currentCompetitor { get; set; }
  /** Last order date (LOBA_Ultima_Encomenda__c). */
  public Date lastOrderDate { get; set; }
  /**
   * Days until the next high season starts, from LOBA_Meses_Epoca_Alta__c; null when the account has no
   * high-season months or is busy all year. Inside a season it counts to the start of the next one.
   */
  public Integer daysToHighSeason { get; set; }
  /** High-season months of the account (LOBA_Meses_Epoca_Alta__c API values, e.g. "Junho;Julho"); null when none. */
  public String highSeasonMonths { get; set; }

  // ─── Activity ────────────────────────────────────────────────────────

  /** Date of the most recent completed task or past meeting on the opportunity. */
  public Date lastActivityDate { get; set; }
  /** Days since that activity; null when there is none. */
  public Integer daysSinceLastActivity { get; set; }
  /** Days in the current stage. */
  public Integer daysInStage { get; set; }
  /** True when Salesforce has no stage change date, so days in stage count from creation. */
  public Boolean stageSinceCreation { get; set; }
  /** Days since the opportunity was created. */
  public Integer daysSinceCreated { get; set; }

  // ─── Decision-maker ──────────────────────────────────────────────────

  /** Contact with the Decisor role (primary first); null when there is none. */
  public Person decisionMaker { get; set; }
  /** Dates of the last two emails to the decision-maker, newest first. */
  public List<Date> lastEmailDates { get; set; }
  /** How many of those emails are unopened. */
  public Integer unopenedEmails { get; set; }
  /** True when the last two emails to the decision-maker are both unopened (Fase 2 risk signal). */
  public Boolean lastEmailsUnopened { get; set; }

  // ─── History ─────────────────────────────────────────────────────────

  /** Won opportunities on the account in the last 12 months. */
  public Integer purchaseCount { get; set; }
  /** The most recent of those purchases, newest first. */
  public List<Purchase> purchases { get; set; }
  /** How similar opportunities closed in the last 12 months. */
  public SimilarDeals similarDeals { get; set; }
  /** The deal's proposal (Quote): the synced one, else the latest, skipping replaced versions; null when there is none. */
  public Proposal proposal { get; set; }
  /** How many proposals (Quote versions) the deal has. */
  public Integer proposalCount { get; set; }
  /** What is missing (pt-PT), so the agent says "sem dados" instead of guessing. */
  public List<String> missingData { get; set; }

  /**
   * Creates an empty context with empty lists and zero counters.
   */
  public LOBA_PR_OpportunityContext() {
    this.isClosed = false;
    this.closeDatePassed = false;
    this.stageSinceCreation = false;
    this.serviceTypes = new List<String>();
    this.lastEmailDates = new List<Date>();
    this.unopenedEmails = 0;
    this.lastEmailsUnopened = false;
    this.purchaseCount = 0;
    this.purchases = new List<Purchase>();
    this.proposalCount = 0;
    this.missingData = new List<String>();
  }

  /**
   * A contact on the opportunity.
   */
  public class Person {
    /** Contact Id. */
    public Id contactId { get; set; }
    /** Full name. */
    public String name { get; set; }
    /** Job title. */
    public String title { get; set; }
    /** Preferred channel (label). */
    public String preferredChannel { get; set; }
  }

  /**
   * A won opportunity on the same account.
   */
  public class Purchase {
    /** Opportunity Id. */
    public Id opportunityId { get; set; }
    /** Close date. */
    public Date closeDate { get; set; }
    /** Record type label. */
    public String recordTypeLabel { get; set; }
    /** Product families on its lines (labels). */
    public List<String> families { get; set; }
    /** Amount. */
    public Decimal amount { get; set; }
    /** True when it included the family this replacement is about. */
    public Boolean sameFamily { get; set; }

    /**
     * Creates an empty purchase.
     */
    public Purchase() {
      this.families = new List<String>();
      this.sameFamily = false;
    }
  }

  /**
   * The proposal: a Quote on the opportunity, sent to the client or still being prepared.
   */
  public class Proposal {
    /** Quote Id. */
    public Id quoteId { get; set; }
    /** Quote number, e.g. "00000012". */
    public String quoteNumber { get; set; }
    /** Status in pt-PT, e.g. "Apresentada", with ", substituída" when every version was replaced. */
    public String status { get; set; }
    /** Status API value, e.g. "Presented". */
    public String statusValue { get; set; }
    /** Day it was created (sent); null while the client hasn't received it. */
    public Date sentDate { get; set; }
    /** Valid until. */
    public Date expirationDate { get; set; }
    /** Days until it expires; negative when it has expired; null without an expiration date. */
    public Integer daysToExpiry { get; set; }
    /** Grand total. */
    public Decimal total { get; set; }
    /** True when it is synced with the opportunity. */
    public Boolean synced { get; set; }

    /**
     * Whether the client hasn't received it yet (Draft, In Review or Approved).
     * @return True before it is presented
     */
    public Boolean notYetSent() {
      return QUOTE_NOT_SENT.contains(statusValue);
    }
  }

  /**
   * Outcome of similar opportunities closed in the last 12 months.
   */
  public class SimilarDeals {
    /** What counted as similar, e.g. "Substituição de equipamento em Hotel". */
    public String scope { get; set; }
    /** Closed (won or lost). */
    public Integer closedCount { get; set; }
    /** Won. */
    public Integer wonCount { get; set; }
    /** Won / closed, in percent; null when none closed. */
    public Integer winRatePercent { get; set; }
    /** Average days from creation to close of the won ones; null when none won. */
    public Integer averageCycleDays { get; set; }
    /** Top loss reasons with counts, e.g. "Preço 2". */
    public List<String> lossReasons { get; set; }

    /**
     * Creates an empty summary.
     */
    public SimilarDeals() {
      this.closedCount = 0;
      this.wonCount = 0;
      this.lossReasons = new List<String>();
    }
  }
}
