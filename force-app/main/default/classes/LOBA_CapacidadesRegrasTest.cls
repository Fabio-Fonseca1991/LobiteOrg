/**
 * The three capabilities that are rules, not actions (LOBA_Capacidades): discounts, gifts and conta corrente are
 * neither computed nor shown when off, in the rules and in the texts the agent reads. With no record every
 * capability is on and nothing changes (the other tests).
 */
@IsTest
private class LOBA_CapacidadesRegrasTest {
  private static final Id SOME_ID = '01t000000000001AAA';

  @TestSetup
  static void setup() {
    Map<String, PricebookEntry> entries = LOBA_TestDataPropostas.createCatalogue();
    Opportunity replacement = LOBA_TestDataPropostas.createClientReplacement(
      entries
    );
    PricebookEntry oven = entries.get('LOBA-CF-02');
    insert new OpportunityLineItem(
      OpportunityId = replacement.Id,
      PricebookEntryId = oven.Id,
      Quantity = 2,
      UnitPrice = oven.UnitPrice,
      Description = 'Requisito 1 · comercial'
    );
  }

  // ─── The three rules ─────────────────────────────────────────────────

  @IsTest
  static void discountRulesAreOnByDefault() {
    LOBA_DescontosProposta.Decisao d = loyalDecision();

    Assert.areEqual('Fidelização', d.regra, d.explicacao);
    Assert.areEqual(5, d.pct);
  }

  @IsTest
  static void noDiscountRuleAppliesWhenOff() {
    LOBA_Config.setSwitch(LOBA_Capacidades.DISCOUNTS, false);

    LOBA_DescontosProposta.Decisao d = loyalDecision();
    List<QuoteLineItem> lines = new List<QuoteLineItem>{
      new QuoteLineItem(Product2Id = SOME_ID, Quantity = 1, UnitPrice = 100)
    };
    LOBA_DescontosProposta.apply(
      d,
      lines,
      new Map<Id, Product2>{
        SOME_ID => new Product2(LOBA_Classe_Linha__c = 'Equipamento')
      }
    );

    Assert.isNull(d.regra, 'No rule');
    Assert.areEqual(0, d.pct, 'No discount');
    Assert.isFalse(d.pedePercentagem, 'The rep is not asked for a percentage');
    Assert.areEqual('', d.explicacao, 'Nothing to say');
    Assert.isNull(lines[0].Discount, 'No discount on the line');
  }

  @IsTest
  static void aNewClientIsNotAskedForAPercentageWhenOff() {
    LOBA_Config.setSwitch(LOBA_Capacidades.DISCOUNTS, false);

    // A new client over 10 000 € would be asked «Quanto?» with the rules on.
    LOBA_DescontosProposta.Decisao d = LOBA_DescontosProposta.decide(
      new Opportunity(
        RecordType = new RecordType(DeveloperName = 'LOBA_Projeto_Cozinha')
      ),
      new LOBA_Comprador(),
      10500,
      null,
      new LOBA_RegrasProposta.Limites(),
      Date.newInstance(2026, 10, 22)
    );

    Assert.isFalse(d.pedePercentagem);
    Assert.isNull(d.regra);
  }

  @IsTest
  static void giftsAreOnByDefault() {
    Assert.areEqual(1, gifts().size(), 'One kit for the Premium oven');
  }

  @IsTest
  static void noGiftLineWhenOff() {
    LOBA_Config.setSwitch(LOBA_Capacidades.GIFTS, false);

    Assert.isTrue(gifts().isEmpty(), 'No gift line');
  }

  @IsTest
  static void currentAccountShowsAndCountsByDefault() {
    LOBA_ContaCorrente.Estado state = blockedClient();

    Assert.areEqual(LOBA_ContaCorrente.BLOQUEADO, state.nivel);
    Assert.areEqual(
      1,
      LOBA_ContaCorrente.linhas(accountOf(), LOBA_RegrasProposta.get()).size()
    );
    Assert.areEqual(
      'P100',
      LOBA_PagamentoRegras.plan(null, null, 8000, 'A', state).condicao,
      'A blocked client pays on adjudication'
    );
  }

  @IsTest
  static void currentAccountIsNeitherShownNorCountedWhenOff() {
    LOBA_Config.setSwitch(LOBA_Capacidades.CURRENT_ACCOUNT, false);

    LOBA_ContaCorrente.Estado state = blockedClient();
    LOBA_PagamentoRegras.Plano plan = LOBA_PagamentoRegras.plan(
      null,
      null,
      8000,
      'A',
      state
    );
    LOBA_PagamentoRegras.Plano withoutData = LOBA_PagamentoRegras.plan(
      null,
      null,
      8000,
      'A',
      new LOBA_ContaCorrente.Estado()
    );

    Assert.isNull(state.nivel, 'No credit state');
    Assert.isTrue(
      LOBA_ContaCorrente.linhas(accountOf(), LOBA_RegrasProposta.get())
        .isEmpty(),
      'No CONTA CORRENTE line'
    );
    Assert.areEqual(
      withoutData.condicao,
      plan.condicao,
      'No effect on the default'
    );
    Assert.isFalse(plan.texto().contains('Bloqueado'), plan.texto());
  }

  // ─── What the agent reads ────────────────────────────────────────────

  @IsTest
  static void thePreviewShowsTheDiscountAndTheBalanceLinesByDefault() {
    String preview = LOBA_PropostaResumo.build(dealId(), null, Date.today())
      .texto();

    Assert.isTrue(preview.contains('\nDESCONTO '), preview);
    Assert.isTrue(preview.contains('\nCONTA CORRENTE '), preview);
  }

  @IsTest
  static void thePreviewHasNoDiscountLineWhenDiscountsAreOff() {
    LOBA_Config.setSwitch(LOBA_Capacidades.DISCOUNTS, false);

    String preview = LOBA_PropostaResumo.build(dealId(), null, Date.today())
      .texto();

    Assert.isFalse(preview.contains('DESCONTO '), preview);
    Assert.isTrue(preview.contains('\nTOTAL '), preview);
  }

  @IsTest
  static void thePreviewHasNoBalanceLineWhenCurrentAccountIsOff() {
    LOBA_Config.setSwitch(LOBA_Capacidades.CURRENT_ACCOUNT, false);

    String preview = LOBA_PropostaResumo.build(dealId(), null, Date.today())
      .texto();

    Assert.isFalse(preview.contains('CONTA CORRENTE'), preview);
    Assert.isTrue(preview.contains('\nPAGAMENTO '), preview);
  }

  @IsTest
  static void theDealContextShowsTheBalanceLineByDefault() {
    Assert.isTrue(contextText().contains('\nCONTA CORRENTE '), contextText());
  }

  @IsTest
  static void theDealContextHasNoBalanceLineWhenCurrentAccountIsOff() {
    LOBA_Config.setSwitch(LOBA_Capacidades.CURRENT_ACCOUNT, false);

    Assert.isFalse(contextText().contains('CONTA CORRENTE'), contextText());
  }

  private static Id dealId() {
    return [
      SELECT Id
      FROM Opportunity
      WHERE Name = :LOBA_TestDataPropostas.OPP_CLIENTE
    ]
    .Id;
  }

  private static String contextText() {
    return LOBA_PropostaContexto.text(
      LOBA_PropostaContexto.build(dealId(), Date.today())
    );
  }

  /** A client since 2021 that bought this year: loyalty 5 % on a replacement. */
  private static LOBA_DescontosProposta.Decisao loyalDecision() {
    LOBA_Comprador buyer = new LOBA_Comprador();
    buyer.primeiraGanha = Date.newInstance(2021, 6, 15);
    buyer.ultimaGanha = Date.newInstance(2026, 2, 25);
    buyer.temGanha = true;
    return LOBA_DescontosProposta.decide(
      new Opportunity(
        RecordType = new RecordType(
          DeveloperName = 'LOBA_Substituicao_Equipamento'
        )
      ),
      buyer,
      30000,
      null,
      new LOBA_RegrasProposta.Limites(),
      Date.newInstance(2026, 10, 22)
    );
  }

  private static List<QuoteLineItem> gifts() {
    Map<Id, PricebookEntry> entries = new Map<Id, PricebookEntry>();
    for (
      PricebookEntry entry : LOBA_PropostaSelector.selectCatalogue(
        Test.getStandardPricebookId()
      )
    ) {
      entries.put(entry.Product2Id, entry);
    }
    Id oven = [SELECT Id FROM Product2 WHERE ProductCode = 'LOBA-CF-02'].Id;
    LOBA_Comprador client = new LOBA_Comprador();
    client.temGanha = true;
    return LOBA_OfertaQuimico.lines(
      new Opportunity(
        RecordType = new RecordType(
          DeveloperName = 'LOBA_Substituicao_Equipamento'
        )
      ),
      client,
      new List<QuoteLineItem>{
        new QuoteLineItem(
          Product2Id = oven,
          Quantity = 1,
          PricebookEntryId = entries.get(oven).Id
        )
      },
      entries
    );
  }

  private static Account accountOf() {
    return new Account(
      Name = 'Cliente',
      LOBA_Limite_Credito__c = 25000,
      LOBA_Saldo_Aberto__c = 9800,
      LOBA_Valor_Vencido__c = 9800,
      LOBA_Dias_Atraso_Max__c = 120,
      LOBA_Saldo_Atualizado_Em__c = Datetime.now()
    );
  }

  private static LOBA_ContaCorrente.Estado blockedClient() {
    return LOBA_ContaCorrente.of(accountOf(), LOBA_RegrasProposta.get());
  }
}
