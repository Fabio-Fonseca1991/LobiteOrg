/**
 * How often quotes like this one are accepted (decided with Fábio, 2026-10-22: similar quotes plus the client's own).
 * Similar: the closed deals LOBA_PR_SimilarDeals calls similar (12 months, same record type and tipo, widened under 5);
 * each closed deal counts once, by its final quote (won = accepted, lost = denied), so replaced versions never count
 * twice. The client's own record is given as counts with reasons, a % only from 5 quotes up, and «Projeto adiado» and
 * «Sem orçamento» are told apart from refusals of the offer.
 * Clone of LOBA_AceitacaoPropostas (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_AceitacaoPropostas {
  private static final Integer MIN_FOR_PERCENT = 5;
  private static final String STATUS_ACCEPTED = 'Accepted';
  private static final String STATUS_DENIED = 'Denied';
  private static final Set<String> NOT_THE_OFFER = new Set<String>{
    'Projeto adiado',
    'Sem orcamento'
  };

  /** The rates and their text. */
  public class Taxas {
    /** Accepted % of similar quotes; null under 5 closed. */
    public Integer pctSemelhantes;
    public Integer fechadasSemelhantes = 0;
    public String textoSemelhantes = '';
    public String textoCliente = '';

    /**
     * Both lines.
     * @return pt-PT text
     */
    public String texto() {
      return textoSemelhantes + '\n' + textoCliente;
    }
  }

  /**
   * Computes the rates.
   * @param deal The deal (RecordTypeId, RecordType.Name, the account's tipo and categoria)
   * @param closedSimilar Closed deals of its record type in the last 12 months (LOBA_PR_OpportunityContextSelector)
   * @param clientQuotes The establishment's quotes
   * @return Rates
   */
  public static Taxas of(
    Opportunity deal,
    List<Opportunity> closedSimilar,
    List<Quote> clientQuotes
  ) {
    Taxas t = new Taxas();
    if (closedSimilar.isEmpty()) {
      t.textoSemelhantes = 'Propostas semelhantes: nenhuma fechada nos últimos 12 meses.';
    } else {
      LOBA_PR_OpportunityContext.SimilarDeals similar = new LOBA_PR_SimilarDeals(
          closedSimilar
        )
        .forOpportunity(deal);
      t.fechadasSemelhantes = similar.closedCount;
      t.pctSemelhantes = similar.closedCount >= LOBA_PR_SimilarDeals.MIN_CLOSED
        ? similar.winRatePercent
        : null;
      t.textoSemelhantes =
        'Propostas semelhantes (' +
        similar.scope +
        ', 12 meses): ' +
        similar.wonCount +
        ' de ' +
        similar.closedCount +
        ' aceites' +
        (t.pctSemelhantes == null
          ? ', poucas para uma percentagem.'
          : ' (' + t.pctSemelhantes + ' %).');
    }
    t.textoCliente = client(clientQuotes);
    return t;
  }

  private static String client(List<Quote> quotes) {
    Integer accepted = 0;
    Integer denied = 0;
    Map<String, Integer> byReason = new Map<String, Integer>();
    for (Quote proposal : quotes) {
      if (proposal.LOBA_Substituida__c == true) {
        continue;
      }
      if (proposal.Status == STATUS_ACCEPTED) {
        accepted++;
      } else if (proposal.Status == STATUS_DENIED) {
        denied++;
        String reason = proposal.LOBA_Motivo_Recusa__c ?? '';
        byReason.put(reason, (byReason.get(reason) ?? 0) + 1);
      }
    }
    if (accepted + denied == 0) {
      return 'Este cliente: sem propostas respondidas.';
    }
    List<String> reasons = new List<String>();
    List<String> keys = new List<String>(byReason.keySet());
    keys.sort();
    for (String reason : keys) {
      reasons.add(
        byReason.get(reason) +
          ' ' +
          (reason == ''
            ? 'sem motivo registado'
            : 'por ' +
              LOBA_PR_PicklistLabels.labelOf(
                  Quote.LOBA_Motivo_Recusa__c,
                  reason
                )
                .toLowerCase()) +
          (NOT_THE_OFFER.contains(reason) ? ' (não é recusa da oferta)' : '')
      );
    }
    Integer answered = accepted + denied;
    return 'Este cliente: ' +
      accepted +
      (accepted == 1 ? ' aceite, ' : ' aceites, ') +
      denied +
      (denied == 1 ? ' recusada' : ' recusadas') +
      (reasons.isEmpty() ? '' : ' — ' + String.join(reasons, ', ')) +
      (answered >= MIN_FOR_PERCENT
        ? ' (' + Math.round(accepted * 100.0 / answered) + ' % aceites)'
        : '') +
      '.';
  }
}
