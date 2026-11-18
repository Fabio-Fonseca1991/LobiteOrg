/**
 * The kitchen against all the proposed lines together (Quotation Manager, Passo 7): the power of every unit against
 * the power available (a warning from LOBA_Regra_Proposta__mdt's share, a risk above it all), the floor the
 * equipment takes, and any gas product in an electric kitchen. Each product alone may fit while the whole doesn't.
 * Clone of LOBA_CozinhaTotais (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_CozinhaTotais {
  private static final String GAS = 'Gas';
  private static final String ELECTRIC = 'Eletrica';

  /** The totals and what they mean. */
  public class Totais {
    public Decimal kw = 0;
    public Decimal kwDisponivel;
    public Decimal m2 = 0;
    public Decimal m2Cozinha;
    public List<String> avisos = new List<String>();
    public List<String> riscos = new List<String>();

    /**
     * The totals in one line.
     * @return E.g. "43,3 kW de 60 kW disponíveis · 2,8 m² de equipamento em 48 m²"
     */
    public String linha() {
      List<String> parts = new List<String>();
      parts.add(
        LOBA_PR_PropostaContexto.num(kw) +
          ' kW' +
          (kwDisponivel == null
            ? ' (potência disponível sem dados)'
            : ' de ' +
              LOBA_PR_PropostaContexto.num(kwDisponivel) +
              ' kW disponíveis')
      );
      parts.add(
        LOBA_PR_PropostaContexto.num(m2) +
          ' m² de equipamento' +
          (m2Cozinha == null
            ? ''
            : ' em ' + LOBA_PR_PropostaContexto.num(m2Cozinha) + ' m²')
      );
      return String.join(parts, ' · ');
    }
  }

  /**
   * Adds up the lines.
   * @param lines Proposed lines
   * @param deal The deal's kitchen (energy, kW, m²)
   * @param avisoPct Share of the available power that brings a warning, in %
   * @return Totals, warnings and risks
   */
  public static Totais of(
    List<LOBA_PR_Quantidades.Linha> lines,
    Opportunity deal,
    Decimal avisoPct
  ) {
    Totais totals = new Totais();
    totals.kwDisponivel = deal.LOBA_Potencia_Disponivel_kW__c;
    totals.m2Cozinha = deal.LOBA_Area_Cozinha_m2__c;
    for (LOBA_PR_Quantidades.Linha line : lines) {
      Product2 product = line.entrada.Product2;
      totals.kw += (product.LOBA_Potencia_kW__c ?? 0) * line.quantidade;
      totals.m2 += (product.LOBA_Area_Ocupada_m2__c ?? 0) * line.quantidade;
      if (deal.LOBA_Energia__c == ELECTRIC && product.LOBA_Energia__c == GAS) {
        totals.riscos.add('gás numa cozinha elétrica: ' + product.Name);
      }
    }
    if (totals.kwDisponivel != null && totals.kwDisponivel > 0) {
      Decimal share = (totals.kw /
        totals.kwDisponivel *
        100)
        .setScale(0, System.RoundingMode.DOWN);
      String power =
        LOBA_PR_PropostaContexto.num(totals.kw) +
        ' kW de ' +
        LOBA_PR_PropostaContexto.num(totals.kwDisponivel) +
        ' kW disponíveis';
      if (totals.kw > totals.kwDisponivel) {
        totals.riscos.add('falta potência: ' + power);
      } else if (share >= avisoPct) {
        totals.avisos.add(
          'perto do limite de potência: ' + power + ' (' + share + ' %)'
        );
      }
    }
    if (totals.m2Cozinha != null && totals.m2 > totals.m2Cozinha) {
      totals.riscos.add(
        'o equipamento ocupa ' +
          LOBA_PR_PropostaContexto.num(totals.m2) +
          ' m² e a cozinha tem ' +
          LOBA_PR_PropostaContexto.num(totals.m2Cozinha) +
          ' m²'
      );
    }
    return totals;
  }
}
