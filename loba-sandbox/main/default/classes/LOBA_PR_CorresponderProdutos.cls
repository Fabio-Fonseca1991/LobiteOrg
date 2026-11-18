/**
 * Turns one requirement, in the RFP's or the rep's words, into one catalogue product (Quotation Manager, Passo 7).
 * A requirement the client or the rep names explicitly is matched against the whole price book: the tipo filter only
 * limits unsolicited suggestions (Agente Comercial), so a Hotel rural still gets the 10 GN oven its RFP asks for.
 * "Sem produto" means no catalogue product has that function, never that one was filtered out.
 *
 * Among the products whose name has every word of the requirement (else its first word and half of the others):
 * the energy the requirement says (gás, elétrico) or that suits the kitchen first, then those whose meal range covers
 * the kitchen, then fewest cons in LOBA_PR_ProdutosRegras, then the lower price.
 * Clone of LOBA_CorresponderProdutos (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_CorresponderProdutos {
  public static final String NO_PRODUCT = 'sem produto no catálogo';
  private static final String GAS = 'Gas';
  private static final String ELECTRIC = 'Eletrica';
  private static final Map<String, String> ENERGY_WORDS = new Map<String, String>{
    'gas' => GAS,
    'eletrico' => ELECTRIC,
    'eletrica' => ELECTRIC
  };
  /** Words that link others («com», «para») and name nothing, even when a product name has them. */
  private static final Set<String> LINK_WORDS = new Set<String>{
    'com',
    'sem',
    'para',
    'por',
    'pelo',
    'pela',
    'dos',
    'das',
    'nos',
    'nas',
    'uma',
    'que',
    'ate'
  };

  /** The product for a requirement, or why there is none. */
  public class Resultado {
    public LOBA_PR_Necessidades.Requisito requisito;
    public PricebookEntry entrada;
    /** Null when no catalogue product has that function. */
    public Product2 produto;
    /** The other products that would do, best first. */
    public List<Product2> alternativas = new List<Product2>();
    public String motivo;
  }

  /** A cheaper product for the same need, or none. */
  public class Alternativa {
    public PricebookEntry entrada;
    /** Null when nothing cheaper serves the kitchen. */
    public Product2 produto;
    /** The differences in numbers, e.g. "6 vs 10 tabuleiros GN 1/1 · até 150 vs 400 refeições/dia · −5 900 €". */
    public String diferencas = '';
  }

  /**
   * Finds the product for a requirement.
   * @param r Requirement
   * @param catalogue Price book entries of the deal (LOBA_PR_PropostaSelector.selectCatalogue)
   * @param facts Kitchen facts (LOBA_PR_AvaliarProdutos.factsOf)
   * @param today Today, for the delivery rule
   * @return The product and its alternatives, or why there is none
   */
  public static Resultado match(
    LOBA_PR_Necessidades.Requisito r,
    List<PricebookEntry> catalogue,
    LOBA_PR_ProdutosRegras.Facts facts,
    Date today
  ) {
    Resultado result = new Resultado();
    result.requisito = r;
    String saidEnergy;
    List<String> words = new List<String>();
    for (String word : LOBA_PR_ProdutoPesquisa.tokens(r.funcao)) {
      if (ENERGY_WORDS.containsKey(word)) {
        saidEnergy = ENERGY_WORDS.get(word);
      } else {
        words.add(word);
      }
    }
    List<PricebookEntry> candidates = candidates(words, catalogue);
    if (saidEnergy != null) {
      List<PricebookEntry> sameEnergy = new List<PricebookEntry>();
      for (PricebookEntry entry : candidates) {
        if (entry.Product2.LOBA_Energia__c == saidEnergy) {
          sameEnergy.add(entry);
        }
      }
      if (!sameEnergy.isEmpty()) {
        candidates = sameEnergy;
      }
    }
    if (candidates.isEmpty()) {
      result.motivo = NO_PRODUCT;
      return result;
    }
    List<Ranked> ranked = new List<Ranked>();
    for (PricebookEntry entry : candidates) {
      ranked.add(new Ranked(entry, facts, today));
    }
    ranked.sort();
    result.entrada = ranked[0].entry;
    result.produto = ranked[0].entry.Product2;
    for (Integer i = 1; i < ranked.size(); i++) {
      result.alternativas.add(ranked[i].entry.Product2);
    }
    return result;
  }

  /**
   * The cheapest product of the same function (family and first two name words) and energy whose meal range covers
   * the kitchen, cheaper than the chosen.
   * @param chosen The product proposed
   * @param catalogue Price book entries
   * @param facts Kitchen facts
   * @return The cheaper product with the differences in numbers, or none
   */
  public static Alternativa alternativa(
    PricebookEntry chosen,
    List<PricebookEntry> catalogue,
    LOBA_PR_ProdutosRegras.Facts facts
  ) {
    Alternativa result = new Alternativa();
    Product2 product = chosen.Product2;
    Decimal meals = facts?.mealsPerDay;
    String function = head(product.Name);
    for (PricebookEntry entry : catalogue) {
      Product2 other = entry.Product2;
      Boolean serves =
        meals == null ||
        other.LOBA_Refeicoes_Dia_Max__c == null ||
        (meals <= other.LOBA_Refeicoes_Dia_Max__c &&
        meals >= (other.LOBA_Refeicoes_Dia_Min__c ?? 0));
      if (
        other.Id != product.Id &&
        other.Family == product.Family &&
        head(other.Name) == function &&
        other.LOBA_Energia__c == product.LOBA_Energia__c &&
        other.LOBA_Classe_Linha__c == product.LOBA_Classe_Linha__c &&
        entry.UnitPrice < chosen.UnitPrice &&
        serves &&
        (result.entrada == null ||
        entry.UnitPrice < result.entrada.UnitPrice)
      ) {
        result.entrada = entry;
        result.produto = other;
      }
    }
    if (result.produto != null) {
      result.diferencas = differences(result.entrada, chosen);
    }
    return result;
  }

  /** What a product is, from the first two words of its name: "forno combinado", "maquina lavar". */
  private static String head(String name) {
    List<String> words = LOBA_PR_ProdutoPesquisa.tokens(name);
    return words.size() < 2
      ? String.join(words, ' ')
      : words[0] + ' ' + words[1];
  }

  /**
   * The first word names the function and must be in the product's name («sistema de extração…, instalação» never
   * becomes the installation). Of the other words only those some product name has count, since words no name has
   * («com registo HACCP») can't tell products apart: all of them, else half.
   */
  private static List<PricebookEntry> candidates(
    List<String> words,
    List<PricebookEntry> catalogue
  ) {
    List<PricebookEntry> all = new List<PricebookEntry>();
    List<PricebookEntry> some = new List<PricebookEntry>();
    if (words.isEmpty()) {
      return all;
    }
    Map<Id, Set<String>> names = new Map<Id, Set<String>>();
    Set<String> known = new Set<String>();
    for (PricebookEntry entry : catalogue) {
      Set<String> name = new Set<String>(
        LOBA_PR_ProdutoPesquisa.tokens(entry.Product2.Name)
      );
      names.put(entry.Id, name);
      known.addAll(name);
    }
    List<String> telling = new List<String>();
    for (Integer i = 1; i < words.size(); i++) {
      if (known.contains(words[i]) && !LINK_WORDS.contains(words[i])) {
        telling.add(words[i]);
      }
    }
    Integer needed = (telling.size() + 1) / 2;
    for (PricebookEntry entry : catalogue) {
      Set<String> name = names.get(entry.Id);
      if (!name.contains(words[0])) {
        continue;
      }
      Integer found = 0;
      for (String word : telling) {
        if (name.contains(word)) {
          found++;
        }
      }
      if (found == telling.size()) {
        all.add(entry);
      } else if (found >= needed) {
        some.add(entry);
      }
    }
    return all.isEmpty() ? some : all;
  }

  private static String differences(
    PricebookEntry cheaper,
    PricebookEntry chosen
  ) {
    Product2 small = cheaper.Product2;
    Product2 big = chosen.Product2;
    List<String> parts = new List<String>();
    if (small.LOBA_Capacidade__c != null && big.LOBA_Capacidade__c != null) {
      parts.add(small.LOBA_Capacidade__c + ' vs ' + big.LOBA_Capacidade__c);
    }
    if (
      small.LOBA_Refeicoes_Dia_Max__c != null &&
      big.LOBA_Refeicoes_Dia_Max__c != null
    ) {
      parts.add(
        'até ' +
          LOBA_PR_PropostaContexto.num(small.LOBA_Refeicoes_Dia_Max__c) +
          ' vs ' +
          LOBA_PR_PropostaContexto.num(big.LOBA_Refeicoes_Dia_Max__c) +
          ' refeições/dia'
      );
    }
    if (
      small.LOBA_Garantia_Anos__c != null &&
      big.LOBA_Garantia_Anos__c != null &&
      small.LOBA_Garantia_Anos__c != big.LOBA_Garantia_Anos__c
    ) {
      parts.add(
        'garantia de ' +
          LOBA_PR_PropostaContexto.num(small.LOBA_Garantia_Anos__c) +
          ' vs ' +
          LOBA_PR_PropostaContexto.num(big.LOBA_Garantia_Anos__c) +
          ' anos'
      );
    }
    parts.add(
      '−' +
      LOBA_PR_OpportunityContextFormatter.formatMoney(
        chosen.UnitPrice - cheaper.UnitPrice
      )
    );
    return small.Name + ': ' + String.join(parts, ' · ');
  }

  /** A candidate with the facts that order it. */
  private class Ranked implements Comparable {
    PricebookEntry entry;
    Integer energyFit;
    Integer mealsFit;
    Integer cons;

    Ranked(
      PricebookEntry entry,
      LOBA_PR_ProdutosRegras.Facts facts,
      Date today
    ) {
      this.entry = entry;
      Product2 product = entry.Product2;
      String kitchen = facts?.energy;
      energyFit = kitchen == ELECTRIC && product.LOBA_Energia__c == GAS ? 1 : 0;
      Decimal meals = facts?.mealsPerDay;
      mealsFit = meals == null ||
        product.LOBA_Refeicoes_Dia_Max__c == null ||
        (meals <= product.LOBA_Refeicoes_Dia_Max__c &&
        meals >= (product.LOBA_Refeicoes_Dia_Min__c ?? 0))
        ? 0
        : 1;
      cons = facts == null
        ? 0
        : LOBA_PR_ProdutosRegras.evaluate(product, facts, today).cons.size();
    }

    public Integer compareTo(Object other) {
      Ranked that = (Ranked) other;
      if (energyFit != that.energyFit) {
        return energyFit - that.energyFit;
      }
      if (mealsFit != that.mealsFit) {
        return mealsFit - that.mealsFit;
      }
      if (cons != that.cons) {
        return cons - that.cons;
      }
      return entry.UnitPrice == that.entry.UnitPrice
        ? 0
        : (entry.UnitPrice < that.entry.UnitPrice ? -1 : 1);
    }
  }
}
