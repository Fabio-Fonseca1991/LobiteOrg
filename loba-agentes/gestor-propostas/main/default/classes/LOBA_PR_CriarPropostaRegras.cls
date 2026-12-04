/**
 * The rules of LOBA_PR_CriarProposta that are not the action itself: what stands in the way of a proposal on a deal (the
 * deal's refusals and its other live proposals) and the discount (reading the user's percentage, and the org's
 * proposal-level discount field). Split from the action to keep each class under 500 lines. Read-only, in user mode; no
 * client's stage, status or field is named here, they come from LOBA_AC_Config.
 */
public with sharing class LOBA_PR_CriarPropostaRegras {
  private static final Integer MAX_ALIVE = 200;

  /** What stands in the way of a proposal on a deal, and the deal's other proposals that are still alive. */
  public class Verificacao {
    /** The reason the deal takes no proposal, in pt-PT; null when it takes one. */
    public String erro;
    /** The stage to offer when only the stage blocks; null otherwise. */
    public String etapaSugerida;
    /** The deal's proposals that are neither accepted nor denied, oldest first (read only when there is no refusal). */
    public List<Quote> vivas = new List<Quote>();
  }

  private LOBA_PR_CriarPropostaRegras() {
    // Static methods only.
  }

  /**
   * The refusals of a deal, in order: closed, does not take proposals (with the stage to offer when only the stage blocks),
   * no price book, a proposal waiting for approval; and the deal's other proposals that are still alive (not accepted and
   * not denied) for the preview.
   */
  public static Verificacao verificar(Opportunity deal) {
    Verificacao check = new Verificacao();
    check.erro = LOBA_PR_NegocioAlvo.closedReason(deal);
    if (check.erro == null) {
      check.erro = LOBA_PR_NegocioAlvo.quoteReason(deal);
      check.etapaSugerida = check.erro == null
        ? null
        : LOBA_PR_NegocioAlvo.stageToPropose(deal);
    }
    if (check.erro == null && deal.Pricebook2Id == null) {
      check.erro = String.format(
        System.Label.LOBA_PR_CriarProposta_SemPrecos,
        new List<String>{ deal.Name }
      );
    }
    if (check.erro != null) {
      return check;
    }
    String accepted = LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_ACCEPTED);
    String denied = LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_DENIED);
    String inReview = LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_IN_REVIEW);
    for (Quote quote : [
      SELECT Id, QuoteNumber, Status, TotalPrice
      FROM Quote
      WHERE OpportunityId = :deal.Id
      WITH USER_MODE
      ORDER BY CreatedDate, Id
      LIMIT :MAX_ALIVE
    ]) {
      if (check.erro == null && quote.Status == inReview) {
        check.erro = String.format(
          System.Label.LOBA_PR_CriarProposta_EmAprovacao,
          new List<String>{ deal.Name, quote.QuoteNumber }
        );
      }
      if (quote.Status != accepted && quote.Status != denied) {
        check.vivas.add(quote);
      }
    }
    return check;
  }

  // ─── Discount ────────────────────────────────────────────────────────

  /**
   * The discount in percent from the user's words («4 %», «4», «4,5»).
   * @throws IllegalArgumentException when it is not a number from 0 to 100
   */
  public static Decimal lerDesconto(String raw) {
    if (String.isBlank(raw)) {
      return null;
    }
    Decimal value;
    try {
      value = Decimal.valueOf(raw.replace('%', '').replace(',', '.').trim());
    } catch (Exception e) {
      throw new IllegalArgumentException(raw);
    }
    if (value < 0 || value > 100) {
      throw new IllegalArgumentException(raw);
    }
    return value == 0 ? null : value;
  }

  public static String campoDescontoConfigurado() {
    return (LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_DISCOUNT_FIELD) ?? '')
      .trim();
  }

  /** The field's API name as the schema spells it when it exists on Quote and the user can fill it; null otherwise. */
  public static String campoUtilizavel(String name) {
    Schema.SObjectField token = Schema.SObjectType.Quote.fields.getMap()
      .get(name);
    return token != null && token.getDescribe().isCreateable()
      ? token.getDescribe().getName()
      : null;
  }
}
