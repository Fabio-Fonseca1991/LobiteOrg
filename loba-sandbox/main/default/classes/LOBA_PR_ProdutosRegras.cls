/**
 * Rules for the Agente Comercial's product recommendations (Passo 6): the pros and cons of a catalogue product,
 * from its specs and, when there is one, the facts of a deal. Each rule gives at most one pro or one con, with its
 * numbers, and nothing when a fact is missing: (a) meals per day against the product's range, (b) energy (cooking
 * equipment only: the kitchen's energy is its cooking line's), (c) kW
 * against the power available, (d) delivery against the opening or the high season, (e) the establishment types the
 * product suits, (f) range against the account's Potencial, (g) energy efficiency, (h) warranty, (i) noise. Without a
 * deal only (g) to (i) apply. Never prices. Pure rules, no queries.
 * Clone of LOBA_ProdutosRegras (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_ProdutosRegras {
  private static final String ENERGY_GAS = 'Gas';
  private static final String ENERGY_ELECTRIC = 'Eletrica';
  private static final String ENERGY_MIXED = 'Mista';
  private static final String FAMILY_COOKING = 'Confecao';
  private static final Integer LONG_WARRANTY = 3;
  private static final Integer SHORT_WARRANTY = 1;
  private static final Integer QUIET_DB = 50;
  private static final Integer LOUD_DB = 65;
  private static final Set<String> FRONT_OF_HOUSE = new Set<String>{
    'Cafe',
    'Bar',
    'Pastelaria'
  };
  /** Ranges that suit each Potencial (the Product2 field LOBA_Gama__c says so). */
  private static final Map<String, Set<String>> RANGES_BY_POTENTIAL = new Map<String, Set<String>>{
    'A' => new Set<String>{ 'Premium', 'Profissional' },
    'B' => new Set<String>{ 'Profissional', 'Essencial' },
    'C' => new Set<String>{ 'Essencial' }
  };

  /**
   * The deal facts a product is compared with; every field may be blank.
   */
  public class Facts {
    public String dealName;
    /** Opportunity.LOBA_Energia__c API value: Gas, Eletrica or Mista. */
    public String energy;
    public Decimal availableKw;
    public Decimal mealsPerDay;
    public Date openingDate;
    public Integer daysToHighSeason;
    /** Account.LOBA_Tipo_Estabelecimento__c API value, e.g. Restaurante. */
    public String establishmentType;
    public String potential;
  }

  /**
   * A product and its pros and cons.
   */
  public class Evaluation implements Comparable {
    public Product2 product;
    public List<String> pros = new List<String>();
    public List<String> cons = new List<String>();

    /**
     * Fewest cons first, then most pros, then by code.
     * @param other Another Evaluation
     * @return Negative when this one comes first
     */
    public Integer compareTo(Object other) {
      Evaluation that = (Evaluation) other;
      if (this.cons.size() != that.cons.size()) {
        return this.cons.size() - that.cons.size();
      }
      if (this.pros.size() != that.pros.size()) {
        return that.pros.size() - this.pros.size();
      }
      return (this.product.ProductCode ?? '')
        .compareTo(that.product.ProductCode ?? '');
    }
  }

  /**
   * Applies the rules to one product.
   * @param product The product with its specs
   * @param facts The deal's facts, or null without a deal
   * @param today Reference day for deliveries
   * @return The product's pros and cons
   */
  public static Evaluation evaluate(Product2 product, Facts facts, Date today) {
    Evaluation result = new Evaluation();
    result.product = product;
    if (facts != null) {
      meals(product, facts, result);
      energy(product, facts, result);
      power(product, facts, result);
      delivery(product, facts, today, result);
      establishmentType(product, facts, result);
      range(product, facts, result);
    }
    efficiency(product, result);
    warranty(product, result);
    noise(product, facts, result);
    return result;
  }

  // ─── Rules ───────────────────────────────────────────────────────────

  private static void meals(Product2 product, Facts facts, Evaluation result) {
    Decimal low = product.LOBA_Refeicoes_Dia_Min__c;
    Decimal high = product.LOBA_Refeicoes_Dia_Max__c;
    Decimal planned = facts.mealsPerDay;
    if (planned == null || high == null) {
      return;
    }
    String span = formatNumber(low ?? 0) + ' a ' + formatNumber(high);
    if (planned > high) {
      result.cons.add(
        'fica curto: serve até ' +
          formatNumber(high) +
          ' refeições/dia e a cozinha prevê ' +
          formatNumber(planned)
      );
    } else if (low != null && planned < low) {
      result.cons.add(
        'sobredimensionado: pensado a partir de ' +
          formatNumber(low) +
          ' refeições/dia e a cozinha prevê ' +
          formatNumber(planned)
      );
    } else {
      result.pros.add(
        'serve ' +
          span +
          ' refeições/dia; a cozinha prevê ' +
          formatNumber(planned)
      );
    }
  }

  /** The kitchen's energy is its cooking line's: only cooking equipment is compared (the rest is kW). */
  private static void energy(Product2 product, Facts facts, Evaluation result) {
    String needs = product.LOBA_Energia__c;
    String site = facts.energy;
    if (
      site == null ||
      product.Family != FAMILY_COOKING ||
      (needs != ENERGY_GAS &&
      needs != ENERGY_ELECTRIC)
    ) {
      return;
    }
    if (site == ENERGY_MIXED) {
      result.pros.add(
        (needs == ENERGY_GAS ? 'a gás' : 'elétrico') +
        '; a cozinha tem gás e eletricidade'
      );
    } else if (site == needs) {
      result.pros.add(
        (needs == ENERGY_GAS ? 'a gás' : 'elétrico') +
          ', como a energia da cozinha (' +
          energyName(site) +
          ')'
      );
    } else {
      result.cons.add(
        (needs == ENERGY_GAS ? 'precisa de gás' : 'é elétrico') +
          ' e a cozinha é ' +
          energyName(site)
      );
    }
  }

  private static void power(Product2 product, Facts facts, Evaluation result) {
    Decimal needs = product.LOBA_Potencia_kW__c;
    Decimal available = facts.availableKw;
    if (needs == null || needs == 0 || available == null) {
      return;
    }
    if (needs <= available) {
      result.pros.add(
        'pede ' +
          formatNumber(needs) +
          ' kW, dentro dos ' +
          formatNumber(available) +
          ' kW disponíveis'
      );
    } else {
      result.cons.add(
        'pede ' +
          formatNumber(needs) +
          ' kW e só há ' +
          formatNumber(available) +
          ' kW disponíveis'
      );
    }
  }

  private static void delivery(
    Product2 product,
    Facts facts,
    Date today,
    Evaluation result
  ) {
    Decimal days = product.LOBA_Prazo_Entrega_Dias__c;
    if (days == null) {
      return;
    }
    Date deadline;
    String event;
    if (facts.openingDate != null && facts.openingDate >= today) {
      deadline = facts.openingDate;
      event = 'da abertura a ' + formatDay(deadline);
    } else if (facts.daysToHighSeason != null && facts.daysToHighSeason > 0) {
      deadline = today.addDays(facts.daysToHighSeason);
      event = 'da época alta, a ' + formatDay(deadline);
    } else {
      return;
    }
    Date arrival = today.addDays(days.intValue());
    if (arrival <= deadline) {
      result.pros.add(
        'entrega em ' + formatNumber(days) + ' dias, antes ' + event
      );
    } else {
      result.cons.add(
        'entrega em ' +
          formatNumber(days) +
          ' dias, a ' +
          formatDay(arrival) +
          ', depois ' +
          event
      );
    }
  }

  private static void establishmentType(
    Product2 product,
    Facts facts,
    Evaluation result
  ) {
    String types = product.LOBA_Tipos_Plausiveis__c;
    String establishment = facts.establishmentType;
    if (String.isBlank(types) || String.isBlank(establishment)) {
      return;
    }
    String label = LOBA_PR_PicklistLabels.labelOf(
      Account.LOBA_Tipo_Estabelecimento__c,
      establishment
    );
    if (new Set<String>(types.split(';')).contains(establishment)) {
      result.pros.add('indicado para ' + label);
    } else {
      result.cons.add('não é dos indicados para ' + label);
    }
  }

  private static void range(Product2 product, Facts facts, Evaluation result) {
    String gama = product.LOBA_Gama__c;
    Set<String> suits = RANGES_BY_POTENTIAL.get(facts.potential);
    if (String.isBlank(gama) || suits == null) {
      return;
    }
    if (suits.contains(gama)) {
      result.pros.add(
        'gama ' + gama + ', à medida do Potencial ' + facts.potential
      );
    } else {
      result.cons.add('gama ' + gama + ' fora do Potencial ' + facts.potential);
    }
  }

  private static void efficiency(Product2 product, Evaluation result) {
    String efficiency = product.LOBA_Eficiencia_Energetica__c;
    if (efficiency == 'Alta') {
      result.pros.add('eficiência energética alta');
    } else if (efficiency == 'Baixa') {
      result.cons.add('eficiência energética baixa');
    }
  }

  private static void warranty(Product2 product, Evaluation result) {
    Decimal years = product.LOBA_Garantia_Anos__c;
    if (years == null) {
      return;
    }
    if (years >= LONG_WARRANTY) {
      result.pros.add('garantia de ' + formatNumber(years) + ' anos');
    } else if (years <= SHORT_WARRANTY) {
      result.cons.add('garantia de só ' + formatNumber(years) + ' ano');
    }
  }

  private static void noise(Product2 product, Facts facts, Evaluation result) {
    Decimal decibels = product.LOBA_Ruido_dB__c;
    if (decibels == null) {
      return;
    }
    if (decibels <= QUIET_DB) {
      result.pros.add('silencioso (' + formatNumber(decibels) + ' dB)');
    } else if (decibels >= LOUD_DB) {
      Boolean frontOfHouse = FRONT_OF_HOUSE.contains(facts?.establishmentType);
      result.cons.add(
        'ruidoso (' +
          formatNumber(decibels) +
          ' dB)' +
          (frontOfHouse ? ' numa sala com clientes' : '')
      );
    }
  }

  // ─── Text ────────────────────────────────────────────────────────────

  /**
   * The product's specs on one line, without price.
   * @param product The product
   * @return E.g. "Confeção · Premium · 10 tabuleiros GN 1/1 · gás · 0,9 kW · 150 a 400 refeições/dia · …"
   */
  public static String specs(Product2 product) {
    List<String> parts = new List<String>();
    add(parts, LOBA_PR_PicklistLabels.labelOf(Product2.Family, product.Family));
    add(parts, product.LOBA_Gama__c);
    add(parts, product.LOBA_Capacidade__c);
    if (
      product.LOBA_Energia__c == ENERGY_GAS ||
      product.LOBA_Energia__c == ENERGY_ELECTRIC
    ) {
      parts.add(energyName(product.LOBA_Energia__c));
    }
    if (
      product.LOBA_Potencia_kW__c != null &&
      product.LOBA_Potencia_kW__c > 0
    ) {
      parts.add(formatNumber(product.LOBA_Potencia_kW__c) + ' kW');
    }
    if (product.LOBA_Refeicoes_Dia_Max__c != null) {
      parts.add(
        formatNumber(product.LOBA_Refeicoes_Dia_Min__c ?? 0) +
          ' a ' +
          formatNumber(product.LOBA_Refeicoes_Dia_Max__c) +
          ' refeições/dia'
      );
    }
    if (product.LOBA_Area_Ocupada_m2__c != null) {
      parts.add(formatNumber(product.LOBA_Area_Ocupada_m2__c) + ' m²');
    }
    if (product.LOBA_Prazo_Entrega_Dias__c != null) {
      parts.add(
        'entrega em ' +
          formatNumber(product.LOBA_Prazo_Entrega_Dias__c) +
          ' dias'
      );
    }
    if (product.LOBA_Eficiencia_Energetica__c != null) {
      parts.add(
        'eficiência ' +
        LOBA_PR_PicklistLabels.labelOf(
            Product2.LOBA_Eficiencia_Energetica__c,
            product.LOBA_Eficiencia_Energetica__c
          )
          .toLowerCase()
      );
    }
    if (product.LOBA_Garantia_Anos__c != null) {
      parts.add(
        'garantia ' + formatNumber(product.LOBA_Garantia_Anos__c) + ' anos'
      );
    }
    if (product.LOBA_Ruido_dB__c != null) {
      parts.add(formatNumber(product.LOBA_Ruido_dB__c) + ' dB');
    }
    if (String.isNotBlank(product.LOBA_Tipos_Plausiveis__c)) {
      parts.add(
        'indicado para ' +
        String.join(
          LOBA_PR_PicklistLabels.labelsOf(
            Product2.LOBA_Tipos_Plausiveis__c,
            product.LOBA_Tipos_Plausiveis__c
          ),
          ', '
        )
      );
    }
    return String.join(parts, ' · ');
  }

  private static void add(List<String> parts, String part) {
    if (String.isNotBlank(part)) {
      parts.add(part);
    }
  }

  private static String energyName(String value) {
    if (value == ENERGY_GAS) {
      return 'gás';
    }
    if (value == ENERGY_ELECTRIC) {
      return 'elétrica';
    }
    return value == ENERGY_MIXED ? 'mista (gás e elétrica)' : value;
  }

  /** 18.9 → "18,9"; 400.0 → "400". */
  private static String formatNumber(Decimal value) {
    if (value == null) {
      return '';
    }
    Decimal plain = value.stripTrailingZeros();
    return (plain.scale() <= 0
        ? String.valueOf(plain.setScale(0))
        : plain.toPlainString())
      .replace('.', ',');
  }

  private static String formatDay(Date value) {
    return LOBA_PR_OpportunityContextFormatter.formatDate(value);
  }
}
