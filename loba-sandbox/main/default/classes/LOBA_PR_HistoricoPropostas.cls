/**
 * The client's denied quotes in one line, as the record says them (Quotation Manager, Passo 7): how many, by reason,
 * and for the reasons that concern the offer itself (price, efficiency, delivery, competitor) the products that were
 * in it. Versions replaced by a newer one are left out. Nothing is inferred: a reason not recorded is not given.
 * Clone of LOBA_HistoricoPropostas (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_HistoricoPropostas {
  private static final String STATUS_DENIED = 'Denied';
  private static final Set<String> ABOUT_THE_OFFER = new Set<String>{
    'Preco',
    'Eficiencia energetica',
    'Prazo de entrega',
    'Concorrencia'
  };

  /**
   * E.g. «3 propostas recusadas: 2 por projeto adiado, 1 por eficiência energética (com Forno combinado 6 GN 1/1
   * elétrico)».
   * @param quotes Quotes with Status, LOBA_Motivo_Recusa__c, LOBA_Substituida__c and their lines' product names
   * @return The line, or null when none was denied
   */
  public static String resumo(List<Quote> quotes) {
    Map<String, Integer> countByReason = new Map<String, Integer>();
    Map<String, List<String>> productsByReason = new Map<String, List<String>>();
    Integer denied = 0;
    for (Quote proposal : quotes) {
      if (
        proposal.Status != STATUS_DENIED ||
        proposal.LOBA_Substituida__c == true
      ) {
        continue;
      }
      denied++;
      String reason = proposal.LOBA_Motivo_Recusa__c ?? '';
      countByReason.put(reason, (countByReason.get(reason) ?? 0) + 1);
      if (ABOUT_THE_OFFER.contains(reason)) {
        List<String> products = productsByReason.get(reason) ??
          new List<String>();
        for (QuoteLineItem line : proposal.QuoteLineItems) {
          if (!products.contains(line.Product2.Name)) {
            products.add(line.Product2.Name);
          }
        }
        productsByReason.put(reason, products);
      }
    }
    if (denied == 0) {
      return null;
    }
    List<String> reasons = new List<String>(countByReason.keySet());
    reasons.sort();
    List<String> ordered = new List<String>();
    for (Integer count = denied; count > 0; count--) {
      for (String reason : reasons) {
        if (countByReason.get(reason) == count) {
          ordered.add(reason);
        }
      }
    }
    List<String> parts = new List<String>();
    for (String reason : ordered) {
      String label = reason == ''
        ? 'sem motivo registado'
        : 'por ' +
          LOBA_PR_PicklistLabels.labelOf(Quote.LOBA_Motivo_Recusa__c, reason)
            .toLowerCase();
      List<String> products = productsByReason.get(reason);
      parts.add(
        countByReason.get(reason) +
          ' ' +
          label +
          (products == null || products.isEmpty()
            ? ''
            : ' (com ' + String.join(products, ', ') + ')')
      );
    }
    return denied +
      (denied == 1 ? ' proposta recusada: ' : ' propostas recusadas: ') +
      String.join(parts, ', ');
  }
}
