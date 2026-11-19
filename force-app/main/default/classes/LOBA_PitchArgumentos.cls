/**
 * The arguments of a sales pitch (Passo 6): the facts that give a client a reason to say yes, in four kinds (a
 * deadline that makes deciding now worth it, the fit to what he asked, his trust in LOBA, his need), each with why it
 * matters to him. Pure rules, no queries; LOBA_Pitch picks three and orders them.
 *
 * @example
 * List<LOBA_PitchArgumentos.Argument> found = LOBA_PitchArgumentos.all(context, record, Date.today());
 */
public with sharing class LOBA_PitchArgumentos {
  /** A deadline further away than this does not make a client decide now. */
  public static final Integer DEADLINE_DAYS = 180;
  /** The low season before a high season is the window to install, up to this far ahead. */
  public static final Integer SEASON_DAYS = 240;
  /** Up to this distance, the warehouse is an argument for quick assistance. */
  public static final Decimal WAREHOUSE_KM = 50;
  /** Similar deals count as proof only with at least this many closed and this win rate. */
  public static final Integer MIN_SIMILAR_CLOSED = 3;
  public static final Integer MIN_SIMILAR_WIN_RATE = 50;

  private static String RT_CONTRACT {
    get {
      return LOBA_Config.contractRecordType();
    }
  }
  private static String RT_REPLACEMENT {
    get {
      return LOBA_Config.replacementRecordType();
    }
  }
  private static final String NO_SUPPORT = 'Nenhum';

  /**
   * What an argument rests on, in the order LOBA_Pitch picks them.
   */
  public enum ArgumentKind {
    DEADLINE,
    FIT,
    TRUST,
    NEED
  }

  /**
   * One argument: the fact and why it matters to the client.
   */
  public class Argument implements Comparable {
    /** What it rests on. */
    public ArgumentKind kind;
    /** The fact, in pt-PT. */
    public String fact;
    /** Why it matters to the client, in pt-PT. */
    public String reason;
    /** Days to the deadline (deadlines only). */
    public Integer days;
    /** The order the rules found it, for ties inside a kind. */
    public Integer position;

    /**
     * Creates an argument.
     * @param kind What it rests on
     * @param fact The fact
     * @param reason Why it matters
     */
    public Argument(ArgumentKind kind, String fact, String reason) {
      this.kind = kind;
      this.fact = fact;
      this.reason = reason;
    }

    /**
     * By kind, then the nearest deadline, then the order found.
     * @param other Another argument
     * @return Negative, zero or positive
     */
    public Integer compareTo(Object other) {
      Argument that = (Argument) other;
      if (this.kind != that.kind) {
        return this.kind.ordinal() - that.kind.ordinal();
      }
      if (this.days != null && that.days != null && this.days != that.days) {
        return this.days - that.days;
      }
      return this.position - that.position;
    }
  }

  private LOBA_PitchArgumentos() {
    // Static methods only.
  }

  /**
   * Every argument the facts support, by kind; deadlines nearest first.
   * @param context The deal's context
   * @param record The deal with LOBA_Necessidades_Validadas__c and its Account's season, closed months, supplier,
   *        contract end, renovation year, financial support (also the Parent's) and warehouse distance
   * @param today Reference day
   * @return Arguments; empty when the facts give none
   */
  public static List<Argument> all(
    LOBA_OpportunityContext context,
    Opportunity record,
    Date today
  ) {
    List<Argument> found = new List<Argument>();
    Account establishment = record?.Account;
    addDeadlines(found, context, establishment, today);
    addFit(found, context, record);
    addTrust(found, context, establishment);
    addNeed(found, context, establishment, today);
    for (Integer index = 0; index < found.size(); index++) {
      found[index].position = index;
    }
    found.sort();
    return found;
  }

  // ─── Deadlines ───────────────────────────────────────────────────────

  private static void addDeadlines(
    List<Argument> found,
    LOBA_OpportunityContext context,
    Account establishment,
    Date today
  ) {
    Boolean isContract = context.recordTypeName == RT_CONTRACT;
    if (establishment != null) {
      addSupport(found, establishment, today);
      if (!isContract) {
        addWorksWindow(found, establishment.LOBA_Meses_Fechado__c, today);
      }
    }
    addOpening(found, context.openingDate, today);
    if (isContract) {
      addDeadline(
        found,
        context.currentContractEnd,
        today,
        DEADLINE_DAYS,
        'o ' +
          (context.contractType == null
            ? 'contrato'
            : context.contractType.toLowerCase()) +
          ' atual acaba a ',
        'decidir antes evita ficar sem contrato um único dia'
      );
    } else if (establishment != null) {
      addAssistanceEnd(found, establishment, today);
    }
    if (establishment != null) {
      addHighSeason(
        found,
        establishment.LOBA_Meses_Epoca_Alta__c,
        isContract,
        today
      );
    }
  }

  /** The establishment's own support, else its group's (support is often decided by the Conta-mãe). */
  private static void addSupport(
    List<Argument> found,
    Account establishment,
    Date today
  ) {
    String support = establishment.LOBA_Apoio_Financeiro__c;
    Date deadline = establishment.LOBA_Prazo_Apoio__c;
    if (
      (String.isBlank(support) || support == NO_SUPPORT) &&
      establishment.Parent != null
    ) {
      support = establishment.Parent.LOBA_Apoio_Financeiro__c;
      deadline = establishment.Parent.LOBA_Prazo_Apoio__c;
    }
    if (String.isBlank(support) || support == NO_SUPPORT) {
      return;
    }
    addDeadline(
      found,
      deadline,
      today,
      DEADLINE_DAYS,
      'o apoio financeiro ' +
        LOBA_PicklistLabels.labelOf(Account.LOBA_Apoio_Financeiro__c, support) +
        ' tem prazo a ',
      'decidir antes do prazo permite usar o apoio neste investimento'
    );
  }

  private static void addWorksWindow(
    List<Argument> found,
    String closedMonths,
    Date today
  ) {
    if (String.isBlank(closedMonths)) {
      return;
    }
    String reason = 'instalar com a casa fechada não para o serviço';
    if (LOBA_HighSeason.isInSeason(closedMonths, today)) {
      Argument closedNow = new Argument(
        ArgumentKind.DEADLINE,
        'a casa está fechada agora',
        reason
      );
      closedNow.days = 0;
      found.add(closedNow);
      return;
    }
    Integer days = LOBA_HighSeason.daysUntil(closedMonths, today);
    if (days != null) {
      addDeadline(
        found,
        today.addDays(days),
        today,
        LOBA_SinaisConta.WORKS_DAYS,
        'a casa fecha a ',
        reason
      );
    }
  }

  private static void addOpening(
    List<Argument> found,
    Date openingDate,
    Date today
  ) {
    addDeadline(
      found,
      openingDate,
      today,
      DEADLINE_DAYS,
      'a cozinha abre a ',
      'decidir agora garante a entrega e a instalação a tempo da abertura'
    );
  }

  private static void addAssistanceEnd(
    List<Argument> found,
    Account establishment,
    Date today
  ) {
    String supplier = establishment.LOBA_Fornecedor_Atual__c;
    Boolean hasSupplier = String.isNotBlank(supplier);
    addDeadline(
      found,
      establishment.LOBA_Fim_Contrato_Assistencia__c,
      today,
      DEADLINE_DAYS,
      hasSupplier
        ? 'o contrato de assistência com ' + supplier + ' acaba a '
        : 'o contrato de assistência atual acaba a ',
      hasSupplier
        ? 'é o momento de mudar para a LOBA sem ficar sem assistência'
        : 'o equipamento novo e a assistência começam no mesmo momento'
    );
  }

  private static void addHighSeason(
    List<Argument> found,
    String months,
    Boolean isContract,
    Date today
  ) {
    if (String.isBlank(months) || LOBA_HighSeason.isInSeason(months, today)) {
      return;
    }
    Integer days = LOBA_HighSeason.daysUntil(months, today);
    if (days == null) {
      return;
    }
    addDeadline(
      found,
      today.addDays(days),
      today,
      SEASON_DAYS,
      'a época alta começa a ',
      isContract
        ? 'chega à época alta com a assistência garantida'
        : 'decidir agora deixa a instalação para a época baixa, sem parar a cozinha na época alta'
    );
  }

  /** Adds "<lead>dd/mm/aaaa (daqui a N dias)" when the day is between today and the limit. */
  private static void addDeadline(
    List<Argument> found,
    Date day,
    Date today,
    Integer limitDays,
    String lead,
    String reason
  ) {
    if (day == null || day < today || today.daysBetween(day) > limitDays) {
      return;
    }
    Integer days = today.daysBetween(day);
    Argument deadline = new Argument(
      ArgumentKind.DEADLINE,
      lead +
        LOBA_OpportunityContextFormatter.formatDate(day) +
        ' (' +
        (days == 0 ? 'hoje' : 'daqui a ' + daysText(days)) +
        ')',
      reason
    );
    deadline.days = days;
    found.add(deadline);
  }

  // ─── Fit ─────────────────────────────────────────────────────────────

  private static void addFit(
    List<Argument> found,
    LOBA_OpportunityContext context,
    Opportunity record
  ) {
    String needs = record?.LOBA_Necessidades_Validadas__c;
    if (String.isNotBlank(needs)) {
      found.add(
        new Argument(
          ArgumentKind.FIT,
          'necessidades validadas: ' + LOBA_Pitch.shorten(needs),
          'mostra que a solução foi feita à medida do que pediram'
        )
      );
    }
    Decimal value = LOBA_Pitch.offeredValue(context);
    if (
      value != null &&
      context.clientBudget != null &&
      value <= context.clientBudget
    ) {
      found.add(
        new Argument(
          ArgumentKind.FIT,
          LOBA_Pitch.offeredName(context) +
            ' (' +
            LOBA_OpportunityContextFormatter.formatMoney(value) +
            ') está dentro do orçamento indicado (' +
            LOBA_OpportunityContextFormatter.formatMoney(context.clientBudget) +
            ')',
          'é o que pediram, no valor que definiram'
        )
      );
    }
  }

  // ─── Trust ───────────────────────────────────────────────────────────

  private static void addTrust(
    List<Argument> found,
    LOBA_OpportunityContext context,
    Account establishment
  ) {
    addPurchase(found, context);
    LOBA_OpportunityContext.SimilarDeals similar = context.similarDeals;
    if (
      similar != null &&
      similar.closedCount >= MIN_SIMILAR_CLOSED &&
      similar.winRatePercent >= MIN_SIMILAR_WIN_RATE
    ) {
      found.add(
        new Argument(
          ArgumentKind.TRUST,
          'a LOBA ganhou ' +
            similar.wonCount +
            ' de ' +
            similar.closedCount +
            ' negócios semelhantes (' +
            similar.scope +
            ') nos últimos 12 meses',
          'clientes como este já escolheram a LOBA'
        )
      );
    }
    Decimal distance = establishment?.LOBA_Distancia_Armazem_km__c;
    if (distance != null && distance <= WAREHOUSE_KM) {
      found.add(
        new Argument(
          ArgumentKind.TRUST,
          'o armazém da LOBA fica a ' + kilometres(distance),
          'a assistência e as peças chegam depressa'
        )
      );
    }
  }

  /** The purchase of the same family when there is one, else the newest. */
  private static void addPurchase(
    List<Argument> found,
    LOBA_OpportunityContext context
  ) {
    if (context.purchases.isEmpty()) {
      return;
    }
    LOBA_OpportunityContext.Purchase chosen = context.purchases[0];
    for (LOBA_OpportunityContext.Purchase purchase : context.purchases) {
      if (purchase.sameFamily) {
        chosen = purchase;
        break;
      }
    }
    List<String> parts = new List<String>();
    if (chosen.recordTypeLabel != null) {
      parts.add(chosen.recordTypeLabel);
    }
    parts.addAll(chosen.families);
    if (chosen.amount != null) {
      parts.add(LOBA_OpportunityContextFormatter.formatMoney(chosen.amount));
    }
    String fact =
      'já comprou à LOBA a ' +
      LOBA_OpportunityContextFormatter.formatDate(chosen.closeDate) +
      (parts.isEmpty() ? '' : ' (' + String.join(parts, ', ') + ')') +
      (chosen.sameFamily ? ', da mesma família' : '');
    if (context.purchaseCount > 1) {
      fact += '; ' + context.purchaseCount + ' compras em 12 meses';
    }
    found.add(
      new Argument(
        ArgumentKind.TRUST,
        fact,
        chosen.sameFamily
          ? 'já conhece este equipamento e a assistência da LOBA'
          : 'já conhece a LOBA e a sua assistência'
      )
    );
  }

  // ─── Need ────────────────────────────────────────────────────────────

  private static void addNeed(
    List<Argument> found,
    LOBA_OpportunityContext context,
    Account establishment,
    Date today
  ) {
    if (
      context.recordTypeName == RT_REPLACEMENT &&
      String.isNotBlank(context.equipmentToReplace)
    ) {
      found.add(
        new Argument(
          ArgumentKind.NEED,
          'o equipamento a substituir: ' + context.equipmentToReplace,
          'resolve o problema que levou o cliente a pedir a proposta'
        )
      );
    }
    Decimal renovated = establishment?.LOBA_Ano_Ultima_Remodelacao__c;
    if (
      renovated != null &&
      today.year() - renovated >= LOBA_SinaisConta.RENOVATION_YEARS
    ) {
      found.add(
        new Argument(
          ArgumentKind.NEED,
          'a cozinha foi remodelada em ' +
            renovated.intValue() +
            ' (há ' +
            (today.year() - renovated.intValue()) +
            ' anos)',
          context.recordTypeName == RT_CONTRACT
            ? 'equipamento com esta idade precisa de assistência regular'
            : 'equipamento novo avaria menos e gasta menos energia'
        )
      );
    }
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  /** 1,3 km under 10 km; whole km from there. */
  private static String kilometres(Decimal distance) {
    Decimal rounded = distance < 10
      ? distance.setScale(1, System.RoundingMode.HALF_UP)
      : distance.setScale(0, System.RoundingMode.HALF_UP);
    return rounded.stripTrailingZeros().toPlainString().replace('.', ',') +
      ' km';
  }

  private static String daysText(Integer days) {
    return days == 1 ? '1 dia' : days + ' dias';
  }
}
