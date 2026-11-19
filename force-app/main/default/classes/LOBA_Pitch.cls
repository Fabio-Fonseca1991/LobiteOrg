/**
 * The sales pitch for one deal (Passo 6, approved by Fábio 2026-10-16): the three strongest reasons for the client
 * to say yes, the objections the rep will most likely hear, the ask for the deal's stage and what to fix before
 * calling. Every line comes from Salesforce facts; the agent turns them into sentences the rep can say, and the
 * pitch practice uses the same lines. Pure rules, no queries.
 *
 * @example
 * String text = LOBA_Pitch.build(context, record, quoteDoubts, Date.today()).text();
 */
public with sharing class LOBA_Pitch {
  public static final Integer MAX_ARGUMENTS = 3;
  public static final Integer MAX_OBJECTIONS = 2;
  /** Free text (validated needs, doubts) is cut to this length. */
  public static final Integer MAX_TEXT = 140;
  public static String STAGE_QUALIFICATION {
    get {
      return LOBA_Config.qualificationStage();
    }
  }
  public static String STAGE_SURVEY {
    get {
      return LOBA_Config.surveyStage();
    }
  }
  public static String STAGE_PROPOSAL {
    get {
      return LOBA_Config.proposalStage();
    }
  }
  public static String STAGE_NEGOTIATION {
    get {
      return LOBA_Config.negotiationStage();
    }
  }
  public static String STAGE_RENEWAL {
    get {
      return LOBA_Config.renewalStage();
    }
  }
  public static final String CLOSED_TEXT = 'PITCH — oportunidade fechada: sem pitch';

  private static String RT_PROJECT {
    get {
      return LOBA_Config.projectRecordType();
    }
  }
  private static final String COMPETITION = 'Concorrência';
  private static final String EX_CLIENT = 'Ex-cliente';
  private static final String IN_PERSON = 'Presencial';
  private static final String DENIED = 'Denied';
  private static final Set<String> FINAL_QUOTE_STATUSES = new Set<String>{
    'Accepted',
    DENIED
  };
  /** What to do first with a proposal the client hasn't received yet, by status (Passo 7). */
  private static final Map<String, String> UNSENT_STEP = new Map<String, String>{
    'Draft' => 'valida-a no Quotation Manager antes de a apresentar',
    'In Review' => 'espera pela aprovação do teu gestor antes de a apresentar',
    'Approved' => 'apresenta-a e regista a entrega no Quotation Manager'
  };
  /** The pitch tells what they asked for, why LOBA, then why now, and ends with the ask. */
  private static final List<LOBA_PitchArgumentos.ArgumentKind> DISPLAY_ORDER = new List<LOBA_PitchArgumentos.ArgumentKind>{
    LOBA_PitchArgumentos.ArgumentKind.FIT,
    LOBA_PitchArgumentos.ArgumentKind.NEED,
    LOBA_PitchArgumentos.ArgumentKind.TRUST,
    LOBA_PitchArgumentos.ArgumentKind.DEADLINE
  };

  /** Stage label. */
  public String stage { get; private set; }
  /** True when the deal is won or lost: no pitch. */
  public Boolean closed { get; private set; }
  /** Up to three arguments, in the order to say them. */
  public List<LOBA_PitchArgumentos.Argument> arguments { get; private set; }
  /** Up to two objections, most likely first. */
  public List<String> objections { get; private set; }
  /** Who to ask, how, and what. */
  public String ask { get; private set; }
  /** What to fix before calling. */
  public List<String> preparation { get; private set; }

  private LOBA_Pitch() {
    this.closed = false;
    this.arguments = new List<LOBA_PitchArgumentos.Argument>();
    this.objections = new List<String>();
    this.preparation = new List<String>();
  }

  /**
   * Builds the pitch of one deal.
   * @param context The deal's context (LOBA_OpportunityContextService)
   * @param record The deal with the fields LOBA_PitchArgumentos reads; null when it could not be read
   * @param doubts The proposal's doubts (Quote.LOBA_Duvidas__c), or null
   * @param today Reference day
   * @return The pitch
   */
  public static LOBA_Pitch build(
    LOBA_OpportunityContext context,
    Opportunity record,
    String doubts,
    Date today
  ) {
    LOBA_Pitch pitch = new LOBA_Pitch();
    pitch.stage = context.stage;
    if (context.isClosed == true) {
      pitch.closed = true;
      return pitch;
    }
    pitch.arguments = pick(LOBA_PitchArgumentos.all(context, record, today));
    pitch.objections = objectionsOf(context, doubts);
    pitch.ask = askOf(context, today);
    pitch.preparation = preparationOf(context);
    return pitch;
  }

  /**
   * The pitch as the agent reads it: one labelled line per item.
   * @return PITCH, ARGUMENTO n, OBJEÇÃO n, PEDIDO and ANTES lines
   */
  public String text() {
    if (this.closed) {
      return CLOSED_TEXT;
    }
    List<String> lines = new List<String>{ 'PITCH (fase ' + this.stage + ')' };
    if (this.arguments.isEmpty()) {
      lines.add('ARGUMENTOS nenhum facto forte nesta oportunidade');
    }
    for (Integer index = 0; index < this.arguments.size(); index++) {
      LOBA_PitchArgumentos.Argument argument = this.arguments[index];
      lines.add(
        'ARGUMENTO ' +
          (index + 1) +
          ': ' +
          argument.fact +
          ' — porque ' +
          argument.reason
      );
    }
    if (this.objections.isEmpty()) {
      lines.add('OBJEÇÕES nenhuma prevista nos factos');
    }
    for (Integer index = 0; index < this.objections.size(); index++) {
      lines.add('OBJEÇÃO ' + (index + 1) + ': ' + this.objections[index]);
    }
    lines.add('PEDIDO ' + this.ask);
    for (String step : this.preparation) {
      lines.add('ANTES ' + step);
    }
    return String.join(lines, '\n');
  }

  // ─── Arguments ───────────────────────────────────────────────────────

  /**
   * One argument of each kind first (the nearest deadline, the fit, the trust, the need), so the pitch is not three
   * deadlines; then the next ones in the same order; then in the order to say them.
   */
  @TestVisible
  private static List<LOBA_PitchArgumentos.Argument> pick(
    List<LOBA_PitchArgumentos.Argument> candidates
  ) {
    List<LOBA_PitchArgumentos.Argument> picked = new List<LOBA_PitchArgumentos.Argument>();
    Set<Integer> used = new Set<Integer>();
    for (
      LOBA_PitchArgumentos.ArgumentKind kind : LOBA_PitchArgumentos.ArgumentKind.values()
    ) {
      for (Integer index = 0; index < candidates.size(); index++) {
        if (picked.size() < MAX_ARGUMENTS && candidates[index].kind == kind) {
          picked.add(candidates[index]);
          used.add(index);
          break;
        }
      }
    }
    for (
      Integer index = 0;
      index < candidates.size() &&
      picked.size() < MAX_ARGUMENTS;
      index++
    ) {
      if (!used.contains(index)) {
        picked.add(candidates[index]);
      }
    }
    List<LOBA_PitchArgumentos.Argument> ordered = new List<LOBA_PitchArgumentos.Argument>();
    for (LOBA_PitchArgumentos.ArgumentKind kind : DISPLAY_ORDER) {
      for (LOBA_PitchArgumentos.Argument argument : picked) {
        if (argument.kind == kind) {
          ordered.add(argument);
        }
      }
    }
    return ordered;
  }

  // ─── Objections ──────────────────────────────────────────────────────

  /** The client's own doubts, the price against his budget, the competitor, why similar deals were lost, a past exit. */
  private static List<String> objectionsOf(
    LOBA_OpportunityContext context,
    String doubts
  ) {
    List<String> found = new List<String>();
    if (String.isNotBlank(doubts)) {
      found.add('dúvida registada na proposta: ' + shorten(doubts));
    }
    Decimal value = offeredValue(context);
    Decimal budget = context.clientBudget;
    if (value != null && budget != null && value > budget) {
      found.add(
        offeredName(context) +
          ' (' +
          LOBA_OpportunityContextFormatter.formatMoney(value) +
          ') está ' +
          LOBA_OpportunityContextFormatter.formatMoney(value - budget) +
          ' acima do orçamento indicado (' +
          LOBA_OpportunityContextFormatter.formatMoney(budget) +
          ')'
      );
    }
    Boolean competitorRaised = addCompetitor(found, context);
    String lossReason = topLossReason(context.similarDeals, competitorRaised);
    if (lossReason != null) {
      found.add(
        'motivo mais comum de perda em negócios semelhantes: ' + lossReason
      );
    }
    if (context.customerType == EX_CLIENT) {
      found.add('já foi cliente da LOBA e deixou de comprar');
    }
    while (found.size() > MAX_OBJECTIONS) {
      found.remove(found.size() - 1);
    }
    return found;
  }

  private static Boolean addCompetitor(
    List<String> found,
    LOBA_OpportunityContext context
  ) {
    String dealCompetitor = context.competitor;
    String supplier = context.currentCompetitor;
    if (String.isNotBlank(dealCompetitor)) {
      found.add(
        'estão a comparar com ' +
          dealCompetitor +
          (dealCompetitor == supplier ? ', o fornecedor atual' : '')
      );
      return true;
    }
    if (String.isNotBlank(supplier)) {
      found.add('já trabalham com ' + supplier);
      return true;
    }
    return false;
  }

  /** "Preço (2)" from "Preço 2", the most frequent first; the competition only when no competitor was raised. */
  private static String topLossReason(
    LOBA_OpportunityContext.SimilarDeals similar,
    Boolean competitorRaised
  ) {
    if (similar == null) {
      return null;
    }
    for (String reason : similar.lossReasons) {
      Integer lastSpace = reason.lastIndexOf(' ');
      String label = lastSpace > 0 ? reason.left(lastSpace) : reason;
      if (competitorRaised && label == COMPETITION) {
        continue;
      }
      return lastSpace > 0
        ? label + ' (' + reason.substring(lastSpace + 1) + ')'
        : label;
    }
    return null;
  }

  // ─── Ask ─────────────────────────────────────────────────────────────

  private static String askOf(LOBA_OpportunityContext context, Date today) {
    LOBA_OpportunityContext.Person person = context.decisionMaker;
    String who = person == null
      ? 'quem decide'
      : person.name + (String.isBlank(person.title) ? '' : ', ' + person.title);
    String how = person?.preferredChannel == IN_PERSON
      ? 'numa visita'
      : 'numa chamada';
    return how + ' com ' + who + ': ' + requestFor(context, today);
  }

  private static String requestFor(
    LOBA_OpportunityContext context,
    Date today
  ) {
    if (
      (context.stage == STAGE_PROPOSAL || context.stage == STAGE_NEGOTIATION) &&
      context.proposal?.notYetSent() == true
    ) {
      String untilClose = closeDateLimit(context, today);
      return 'apresentar a proposta' +
        (String.isBlank(untilClose)
          ? ' e combinar a data da decisão'
          : ' e pedir a decisão' + untilClose);
    }
    if (context.stage == STAGE_PROPOSAL || context.stage == STAGE_NEGOTIATION) {
      Boolean newVersion = needsNewProposal(context.proposal);
      return (context.stage == STAGE_NEGOTIATION
          ? 'fechar os termos e aceitar '
          : 'aceitar ') +
        (newVersion ? 'a nova versão da proposta' : 'a proposta') +
        decisionDate(context, newVersion, today);
    }
    if (context.stage == STAGE_QUALIFICATION) {
      return context.recordTypeName == RT_PROJECT
        ? 'marcar o levantamento técnico da cozinha'
        : 'confirmar o equipamento a substituir e o prazo para receber a proposta';
    }
    if (context.stage == STAGE_SURVEY) {
      return 'validar as necessidades e marcar a apresentação da proposta';
    }
    if (context.stage == STAGE_RENEWAL) {
      if (
        context.currentContractEnd != null &&
        context.currentContractEnd >= today
      ) {
        return 'renovar o contrato até ' +
          LOBA_OpportunityContextFormatter.formatDate(
            context.currentContractEnd
          ) +
          ', o fim do contrato atual';
      }
      return 'renovar o contrato' + closeDateLimit(context, today);
    }
    return 'combinar o próximo passo e a data da decisão';
  }

  /** The earlier of the proposal's validity and the expected close date that are still ahead. */
  private static String decisionDate(
    LOBA_OpportunityContext context,
    Boolean newVersion,
    Date today
  ) {
    Date validUntil = newVersion ? null : context.proposal?.expirationDate;
    Date closeDate = context.closeDate;
    Boolean validAhead = validUntil != null && validUntil >= today;
    Boolean closeAhead = closeDate != null && closeDate >= today;
    if (validAhead && (!closeAhead || validUntil <= closeDate)) {
      return ' até ' +
        LOBA_OpportunityContextFormatter.formatDate(validUntil) +
        ', a validade da proposta';
    }
    String untilClose = closeDateLimit(context, today);
    return String.isBlank(untilClose)
      ? ' e combinar a data da decisão'
      : untilClose;
  }

  private static String closeDateLimit(
    LOBA_OpportunityContext context,
    Date today
  ) {
    if (context.closeDate == null || context.closeDate < today) {
      return '';
    }
    return ' até ' +
      LOBA_OpportunityContextFormatter.formatDate(context.closeDate) +
      ', a data de fecho prevista';
  }

  private static Boolean needsNewProposal(
    LOBA_OpportunityContext.Proposal proposal
  ) {
    // An unsent proposal can't have expired: its validity starts when it is presented.
    return proposal == null ||
      proposal.statusValue == DENIED ||
      (proposal.daysToExpiry != null &&
      proposal.daysToExpiry < 0 &&
      !proposal.notYetSent() &&
      !FINAL_QUOTE_STATUSES.contains(proposal.statusValue));
  }

  // ─── Shared with the arguments ───────────────────────────────────────

  /**
   * What the client is asked to pay: the proposal's total, else the deal's amount (a proposal without lines
   * totals 0).
   * @param context The deal's context
   * @return The value, or null when there is none
   */
  public static Decimal offeredValue(LOBA_OpportunityContext context) {
    return hasProposalTotal(context) ? context.proposal.total : context.amount;
  }

  /**
   * How to name that value: "a proposta" or "o valor".
   * @param context The deal's context
   * @return The words
   */
  public static String offeredName(LOBA_OpportunityContext context) {
    return hasProposalTotal(context) ? 'a proposta' : 'o valor';
  }

  private static Boolean hasProposalTotal(LOBA_OpportunityContext context) {
    return context.proposal?.total != null && context.proposal.total > 0;
  }

  /**
   * Cuts free text at a word, with "…", and keeps it on one line.
   * @param text The text
   * @return At most MAX_TEXT characters plus "…"
   */
  public static String shorten(String text) {
    String flat = text.normalizeSpace();
    if (flat.length() <= MAX_TEXT) {
      return flat;
    }
    String cut = flat.left(MAX_TEXT);
    Integer lastSpace = cut.lastIndexOf(' ');
    return (lastSpace > 0 ? cut.left(lastSpace) : cut) + '…';
  }

  // ─── Before calling ──────────────────────────────────────────────────

  private static List<String> preparationOf(LOBA_OpportunityContext context) {
    List<String> steps = new List<String>();
    LOBA_OpportunityContext.Proposal proposal = context.proposal;
    if (context.stage == STAGE_PROPOSAL || context.stage == STAGE_NEGOTIATION) {
      if (proposal == null) {
        steps.add('não há proposta registada: prepara-a antes');
      } else if (proposal.notYetSent()) {
        steps.add(
          'a proposta ainda não foi enviada ao cliente (' +
            proposal.status.toLowerCase() +
            '): ' +
            UNSENT_STEP.get(proposal.statusValue)
        );
      } else if (proposal.statusValue == DENIED) {
        steps.add('a última proposta foi recusada: prepara uma nova versão');
      } else if (needsNewProposal(proposal)) {
        steps.add(
          'a proposta expirou a ' +
            LOBA_OpportunityContextFormatter.formatDate(
              proposal.expirationDate
            ) +
            ': prepara uma nova versão antes de falar com o cliente'
        );
      }
    }
    if (context.decisionMaker == null) {
      steps.add('não há decisor registado: descobre quem decide');
    }
    if (context.closeDatePassed == true) {
      steps.add(
        'a data de fecho (' +
          LOBA_OpportunityContextFormatter.formatDate(context.closeDate) +
          ') já passou: atualiza-a'
      );
    }
    if (context.lastEmailsUnopened == true) {
      steps.add(
        'os 2 últimos emails ao decisor estão por abrir: fala com ele de viva voz'
      );
    }
    return steps;
  }
}
