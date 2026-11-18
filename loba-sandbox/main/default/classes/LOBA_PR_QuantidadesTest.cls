/**
 * Tests for LOBA_PR_Quantidades (each line's quantity and its source) and LOBA_PR_CozinhaTotais (the kitchen's power,
 * area and gas over all the lines).
 * Clone of LOBA_QuantidadesTest (Quotation Manager v28), 2026-11-18.
 */
@IsTest
private class LOBA_PR_QuantidadesTest {
  @TestSetup
  static void setup() {
    LOBA_PR_TestDataPropostas.createCatalogue();
  }

  @IsTest
  static void shouldTakeTheStatedQuantity_WithItsSource() {
    LOBA_PR_Quantidades.Linha line = LOBA_PR_Quantidades.of(
      need('placa de indução · 2 · reunião'),
      entry('LOBA-CF-06'),
      220
    );

    Assert.areEqual(2, line.quantidade, 'Stated');
    Assert.areEqual('reunião', line.fonte, 'Source');
  }

  @IsTest
  static void shouldCountFromMeals_WhenOneUnitFallsShortAndQuantityUnknown() {
    LOBA_PR_Quantidades.Linha line = LOBA_PR_Quantidades.of(
      need('forno combinado 10 GN · ? · RFP'),
      entry('LOBA-CF-02'),
      600
    );

    Assert.areEqual(2, line.quantidade, '600 meals, 400 per oven');
    Assert.areEqual('regra', line.fonte, 'Rule');
  }

  @IsTest
  static void shouldBeOnePerYear_WhenAContractLineOnAContractDeal() {
    LOBA_PR_Quantidades.Linha years = LOBA_PR_Quantidades.of(
      need('contrato de assistência · 1 · RFP'),
      entry('LOBA-AT-02'),
      220,
      3
    );
    LOBA_PR_Quantidades.Linha said = LOBA_PR_Quantidades.of(
      need('contrato de assistência · 1 · comercial'),
      entry('LOBA-AT-02'),
      220,
      3
    );
    LOBA_PR_Quantidades.Linha oven = LOBA_PR_Quantidades.of(
      need('forno · 1 · RFP'),
      entry('LOBA-CF-02'),
      220,
      3
    );

    Assert.areEqual(3, years.quantidade, 'A 3-year contract: 3 years');
    Assert.areEqual(LOBA_PR_Quantidades.CONTRACT_YEARS, years.fonte, 'Source');
    Assert.areEqual(1, said.quantidade, 'The rep said one');
    Assert.areEqual(1, oven.quantidade, 'Not a contract line');
  }

  @IsTest
  static void shouldBeOne_WhenQuantityUnknownAndOneUnitServes() {
    LOBA_PR_Quantidades.Linha line = LOBA_PR_Quantidades.of(
      need('abatedor · ? · RFP'),
      entry('LOBA-FR-04'),
      220
    );

    Assert.areEqual(1, line.quantidade, 'One');
    Assert.areEqual('regra', line.fonte, 'Rule');
  }

  @IsTest
  static void shouldAddInstallationPerEquipmentUnit_AndNoTransportOnTheMainland() {
    List<LOBA_PR_Quantidades.Linha> lines = new List<LOBA_PR_Quantidades.Linha>{
      LOBA_PR_Quantidades.of(need('forno · 2 · RFP'), entry('LOBA-CF-02'), 220),
      LOBA_PR_Quantidades.of(need('placa · 1 · RFP'), entry('LOBA-CF-06'), 220),
      LOBA_PR_Quantidades.of(
        need('contrato · 1 · RFP'),
        entry('LOBA-AT-02'),
        220
      )
    };

    List<LOBA_PR_Quantidades.Linha> derived = LOBA_PR_Quantidades.derived(
      lines,
      'Norte',
      byCode()
    );

    Assert.areEqual(1, derived.size(), 'Installation only');
    Assert.areEqual(
      'LOBA-AT-04',
      derived[0].entrada.Product2.ProductCode,
      'Installation'
    );
    Assert.areEqual(
      3,
      derived[0].quantidade,
      'Two ovens and a hob; not the contract'
    );
  }

  @IsTest
  static void shouldAddTransport_WhenOnTheIslands() {
    List<LOBA_PR_Quantidades.Linha> lines = new List<LOBA_PR_Quantidades.Linha>{
      LOBA_PR_Quantidades.of(need('forno · 1 · RFP'), entry('LOBA-CF-02'), 220)
    };

    List<LOBA_PR_Quantidades.Linha> derived = LOBA_PR_Quantidades.derived(
      lines,
      'RA Madeira',
      byCode()
    );

    Assert.areEqual(2, derived.size(), 'Installation and transport');
    Assert.areEqual(
      'LOBA-AT-05',
      derived[1].entrada.Product2.ProductCode,
      'Transport'
    );
    Assert.areEqual(1, derived[1].quantidade, 'Once');
  }

  @IsTest
  static void shouldSayThePower_WithoutWarningAt43Of60() {
    LOBA_PR_CozinhaTotais.Totais totals = LOBA_PR_CozinhaTotais.of(
      ruralLines(false),
      kitchen(),
      90
    );

    Assert.areEqual(43.3, totals.kw, 'kW');
    Assert.isTrue(totals.avisos.isEmpty(), String.join(totals.avisos, '; '));
    Assert.isTrue(totals.riscos.isEmpty(), String.join(totals.riscos, '; '));
    Assert.areEqual(
      '43,3 kW de 60 kW disponíveis · 2,8 m² de equipamento em 48 m²',
      totals.linha(),
      'Line'
    );
  }

  @IsTest
  static void shouldRisk_WhenOneFryerTooManyAndTheRepAsksForGas() {
    List<LOBA_PR_Quantidades.Linha> lines = ruralLines(true);
    lines.add(
      LOBA_PR_Quantidades.of(
        need('forno a gás · 1 · comercial'),
        entry('LOBA-CF-03'),
        220
      )
    );

    LOBA_PR_CozinhaTotais.Totais totals = LOBA_PR_CozinhaTotais.of(
      lines,
      kitchen(),
      90
    );

    Assert.areEqual(62.2, totals.kw, 'kW');
    Assert.isTrue(
      String.join(totals.riscos, '; ').contains('62,2 kW de 60 kW disponíveis'),
      String.join(totals.riscos, '; ')
    );
    Assert.isTrue(
      String.join(totals.riscos, '; ')
        .contains('gás numa cozinha elétrica: Forno combinado 10 GN 1/1 a gás'),
      String.join(totals.riscos, '; ')
    );
  }

  @IsTest
  static void shouldWarn_WhenAt90PercentOrMore() {
    List<LOBA_PR_Quantidades.Linha> lines = ruralLines(false);
    lines.add(
      LOBA_PR_Quantidades.of(need('forno · 1 · RFP'), entry('LOBA-CF-01'), 220)
    );

    LOBA_PR_CozinhaTotais.Totais totals = LOBA_PR_CozinhaTotais.of(
      lines,
      kitchen(),
      90
    );

    Assert.areEqual(54.1, totals.kw, 'kW');
    Assert.isTrue(totals.riscos.isEmpty(), 'Below 60');
    Assert.isTrue(
      String.join(totals.avisos, '; ')
        .contains('54,1 kW de 60 kW disponíveis (90 %)'),
      String.join(totals.avisos, '; ')
    );
  }

  private static List<LOBA_PR_Quantidades.Linha> ruralLines(Boolean withFryer) {
    List<LOBA_PR_Quantidades.Linha> lines = new List<LOBA_PR_Quantidades.Linha>{
      LOBA_PR_Quantidades.of(need('forno · 1 · RFP'), entry('LOBA-CF-02'), 220),
      LOBA_PR_Quantidades.of(need('placa · 1 · RFP'), entry('LOBA-CF-06'), 220),
      LOBA_PR_Quantidades.of(
        need('abatedor · 1 · RFP'),
        entry('LOBA-FR-04'),
        220
      ),
      LOBA_PR_Quantidades.of(need('lavar · 1 · RFP'), entry('LOBA-LV-03'), 220),
      LOBA_PR_Quantidades.of(
        need('contrato · 1 · RFP'),
        entry('LOBA-AT-02'),
        220
      )
    };
    if (withFryer) {
      lines.add(
        LOBA_PR_Quantidades.of(
          need('fritadeira · 1 · comercial'),
          entry('LOBA-CF-07'),
          220
        )
      );
    }
    return lines;
  }

  private static Opportunity kitchen() {
    return new Opportunity(
      LOBA_Energia__c = 'Eletrica',
      LOBA_Potencia_Disponivel_kW__c = 60,
      LOBA_Area_Cozinha_m2__c = 48
    );
  }

  private static Map<String, PricebookEntry> byCode() {
    Map<String, PricebookEntry> entries = new Map<String, PricebookEntry>();
    for (
      PricebookEntry e : LOBA_PR_PropostaSelector.selectCatalogue(
        Test.getStandardPricebookId()
      )
    ) {
      entries.put(e.Product2.ProductCode, e);
    }
    return entries;
  }

  private static PricebookEntry entry(String code) {
    return byCode().get(code);
  }

  private static LOBA_PR_Necessidades.Requisito need(String line) {
    return LOBA_PR_Necessidades.parse('1. ' + line)[0];
  }
}
