/**
 * The establishment as a buyer: its first and last won deal, with no date window and never the group's (Fábio,
 * 2026-10-22: loyalty and "new client" are per establishment). Read by the quote context and the discount rules.
 * Clone of LOBA_Comprador (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_Comprador {
  /** Close date of the establishment's first won deal; null when it never won one. */
  public Date primeiraGanha;
  /** Close date of its latest won deal. */
  public Date ultimaGanha;
  /** At least one won deal: a LOBA client (Cliente or Ex-cliente). */
  public Boolean temGanha = false;

  /**
   * Reads the establishment's won deals.
   * @param accountId Establishment
   * @return The buyer
   */
  public static LOBA_PR_Comprador of(Id accountId) {
    LOBA_PR_Comprador buyer = new LOBA_PR_Comprador();
    List<Date> range = LOBA_PR_PropostaSelector.selectWonRange(accountId);
    buyer.primeiraGanha = range[0];
    buyer.ultimaGanha = range[1];
    buyer.temGanha = buyer.primeiraGanha != null;
    return buyer;
  }

  /**
   * The buyer line of the quote context.
   * @return E.g. "COMPRADOR cliente desde 15/06/2021 · última compra ganha 25/02/2026"
   */
  public String texto() {
    if (!temGanha) {
      return 'COMPRADOR sem compras ganhas neste estabelecimento (cliente novo)';
    }
    return 'COMPRADOR cliente desde ' +
      LOBA_PR_OpportunityContextFormatter.formatDate(primeiraGanha) +
      ' · última compra ganha ' +
      LOBA_PR_OpportunityContextFormatter.formatDate(ultimaGanha);
  }
}
