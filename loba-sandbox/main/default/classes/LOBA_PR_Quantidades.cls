/**
 * Each proposed line's quantity and where it comes from (Quotation Manager, Passo 7): the quantity in the validated
 * needs (the RFP's, a meeting's or the rep's), else a rule: one unit, or as many as the planned meals need when one
 * falls short. A rule quantity becomes a doubt to confirm with the client. Also the derived lines: installation per
 * piece of equipment, transport to the islands.
 * Clone of LOBA_Quantidades (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_Quantidades {
  public static final String RULE = 'regra';
  public static final String CONTRACT_YEARS = 'duração do contrato';
  public static final String INSTALLATION = 'LOBA-AT-04';
  public static final String TRANSPORT = 'LOBA-AT-05';
  private static final String EQUIPMENT = 'Equipamento';
  private static final String CONTRACT = 'Contrato';
  private static final String REP = 'comercial';
  private static final Pattern SAVED_DESCRIPTION = Pattern.compile(
    '^(?:Requisito (\\d+)|Linha derivada) · (.+)$'
  );
  private static final Set<String> ISLANDS = new Set<String>{
    'RA Madeira',
    'RA Acores'
  };

  /** One proposed line. */
  public class Linha {
    /** The requirement it answers; null for a derived line. */
    public Integer requisito;
    public PricebookEntry entrada;
    public Integer quantidade;
    /** RFP, reunião, comercial or regra. */
    public String fonte;
    /** A line already on the deal (fromItems): saved again as it was, with its own Description. */
    public Boolean naProposta = false;
    public String descricao;
  }

  /**
   * The line for a requirement's product on a deal with a contract length.
   * @param r Requirement
   * @param entry The product's price book entry
   * @param mealsPerDay The kitchen's planned meals per day, or null
   * @param contractYears The contract deal's length in years, or null
   * @return The line
   */
  public static Linha of(
    LOBA_PR_Necessidades.Requisito r,
    PricebookEntry entry,
    Decimal mealsPerDay,
    Integer contractYears
  ) {
    // Design: a contract line's quantity is the number of years, unless the rep said otherwise.
    if (
      contractYears != null &&
      contractYears > 0 &&
      entry.Product2.LOBA_Classe_Linha__c == CONTRACT &&
      r.fonte != REP
    ) {
      Linha line = new Linha();
      line.requisito = r.numero;
      line.entrada = entry;
      line.quantidade = contractYears;
      line.fonte = CONTRACT_YEARS;
      return line;
    }
    return of(r, entry, mealsPerDay);
  }

  /**
   * The line for a requirement's product.
   * @param r Requirement
   * @param entry The product's price book entry
   * @param mealsPerDay The kitchen's planned meals per day, or null
   * @return The line
   */
  public static Linha of(
    LOBA_PR_Necessidades.Requisito r,
    PricebookEntry entry,
    Decimal mealsPerDay
  ) {
    Linha line = new Linha();
    line.requisito = r.numero;
    line.entrada = entry;
    if (r.quantidade != null) {
      line.quantidade = r.quantidade;
      line.fonte = r.fonte;
      return line;
    }
    line.fonte = RULE;
    Decimal max = entry.Product2.LOBA_Refeicoes_Dia_Max__c;
    line.quantidade = mealsPerDay != null &&
      max != null &&
      max > 0 &&
      mealsPerDay > max
      ? (Integer) Math.ceil(mealsPerDay / max)
      : 1;
    return line;
  }

  /**
   * The lines the others bring: installation per unit of equipment, transport once to the islands.
   * @param lines Proposed lines
   * @param region Account.LOBA_Regiao__c API value
   * @param byCode The price book entries by product code
   * @return Derived lines (none when the price book lacks the products)
   */
  public static List<Linha> derived(
    List<Linha> lines,
    String region,
    Map<String, PricebookEntry> byCode
  ) {
    List<Linha> derived = new List<Linha>();
    Integer units = 0;
    for (Linha line : lines) {
      if (line.entrada.Product2.LOBA_Classe_Linha__c == EQUIPMENT) {
        units += line.quantidade;
      }
    }
    if (units > 0 && byCode.containsKey(INSTALLATION)) {
      derived.add(rule(byCode.get(INSTALLATION), units));
    }
    if (ISLANDS.contains(region) && byCode.containsKey(TRANSPORT)) {
      derived.add(rule(byCode.get(TRANSPORT), 1));
    }
    return derived;
  }

  private static Linha rule(PricebookEntry entry, Integer quantity) {
    Linha line = new Linha();
    line.entrada = entry;
    line.quantidade = quantity;
    line.fonte = RULE;
    return line;
  }

  /**
   * The deal's saved lines read back as proposed lines: «Requisito N · fonte» in their Description, as
   * LOBA_PR_GravarProdutos writes it; a derived line has no requirement.
   * @param items The deal's OpportunityLineItems with PricebookEntryId, Quantity and Description
   * @param catalogue The price book's entries
   * @return Lines (items whose entry isn't in the price book are left out)
   */
  public static List<Linha> fromItems(
    List<OpportunityLineItem> items,
    List<PricebookEntry> catalogue
  ) {
    Map<Id, PricebookEntry> byId = new Map<Id, PricebookEntry>(catalogue);
    List<Linha> lines = new List<Linha>();
    for (OpportunityLineItem item : items) {
      PricebookEntry entry = byId.get(item.PricebookEntryId);
      if (entry == null) {
        continue;
      }
      Linha line = new Linha();
      line.entrada = entry;
      line.quantidade = item.Quantity.intValue();
      line.naProposta = true;
      line.descricao = item.Description;
      Matcher saved = SAVED_DESCRIPTION.matcher(item.Description ?? '');
      if (saved.matches()) {
        line.requisito = saved.group(1) == null
          ? null
          : Integer.valueOf(saved.group(1));
        line.fonte = saved.group(2);
      } else {
        line.fonte = RULE;
      }
      lines.add(line);
    }
    return lines;
  }
}
