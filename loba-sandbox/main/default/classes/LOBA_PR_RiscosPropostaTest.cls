/**
 * Tests for LOBA_PR_RiscosProposta (what can go wrong with a quote), LOBA_PR_Quantidades.fromItems (the saved lines read
 * back) and LOBA_PR_AceitacaoPropostas (how often similar quotes and this client's were accepted).
 * Clone of LOBA_RiscosPropostaTest (Quotation Manager v28), 2026-11-18.
 */
@IsTest
private class LOBA_PR_RiscosPropostaTest {
  private static final Date TODAY = Date.newInstance(2026, 10, 22);

  @IsTest
  static void shouldListTheHoodAndTheRecordedRefusals_WhenRuralShowcase() {
    Opportunity rural = LOBA_PR_TestDataPropostas.createRuralProject(
      LOBA_PR_TestDataPropostas.createCatalogue()
    );
    rural.LOBA_Necessidades_Validadas__c =
      '1. forno combinado elétrico 10 GN · 1 · RFP\n2. placa de indução 4 zonas · 1 · RFP\n' +
      '3. abatedor de temperatura · ? · RFP\n6. extração de fumos hotte 3 m · 1 · RFP\nPRAZO 31/01/2027';
    update rural;
    LOBA_PR_GravarProdutos.Request save = new LOBA_PR_GravarProdutos.Request();
    save.oportunidade = rural.Id;
    LOBA_PR_ProporProdutos.Request propose = new LOBA_PR_ProporProdutos.Request();
    propose.oportunidade = rural.Id;
    save.linhasJson = LOBA_PR_ProporProdutos.propor(
        new List<LOBA_PR_ProporProdutos.Request>{ propose }
      )[0]
      .linhasJson;
    LOBA_PR_GravarProdutos.gravar(
      new List<LOBA_PR_GravarProdutos.Request>{ save }
    );

    LOBA_PR_PropostaContexto.Contexto c = LOBA_PR_PropostaContexto.build(
      rural.Id,
      Date.today()
    );
    List<LOBA_PR_Quantidades.Linha> lines = LOBA_PR_Quantidades.fromItems(
      c.deal.OpportunityLineItems,
      c.catalogo
    );
    LOBA_PR_RiscosProposta.Lista found = LOBA_PR_RiscosProposta.of(
      c,
      lines,
      30800,
      Date.today()
    );

    String risks = String.join(found.riscos, '\n');
    String doubts = String.join(found.duvidas, '\n');
    Assert.areEqual(
      4,
      lines.size(),
      'Three products and the installation read back'
    );
    Assert.isTrue(
      risks.contains(
        'Requisito 6 (extração de fumos hotte 3 m): sem produto no catálogo'
      ),
      risks
    );
    Assert.isTrue(
      risks.contains(
        '3 propostas recusadas: 2 por projeto adiado, 1 por eficiência energética (com Forno combinado 6 GN 1/1 elétrico)'
      ),
      risks
    );
    Assert.isTrue(
      risks.contains('«(simulado) O forno gasta demasiado.»'),
      'The client words quoted: ' + risks
    );
    Assert.isFalse(
      risks.toLowerCase().contains('preço'),
      'No price reason was recorded: ' + risks
    );
    Assert.isTrue(
      doubts.contains(
        'Requisito 3 (abatedor de temperatura): quantidade estimada: confirmar com o cliente'
      ),
      doubts
    );
    Assert.isTrue(
      doubts.contains('abaixo de metade do orçamento indicado'),
      doubts
    );
  }

  @IsTest
  static void shouldNotRiskTheDelivery_When30DaysAfterTheCloseDateFitTheDeadline() {
    LOBA_PR_RiscosProposta.Lista found = LOBA_PR_RiscosProposta.of(
      delivery(30),
      lines(delivery(30)),
      18000,
      TODAY
    );

    Assert.isFalse(
      String.join(found.riscos, '\n').contains('Entrega'),
      String.join(found.riscos, '\n')
    );
  }

  @IsTest
  static void shouldRiskTheDelivery_When60DaysMissTheDeadline() {
    LOBA_PR_PropostaContexto.Contexto c = delivery(60);

    LOBA_PR_RiscosProposta.Lista found = LOBA_PR_RiscosProposta.of(
      c,
      lines(c),
      18000,
      TODAY
    );

    String risks = String.join(found.riscos, '\n');
    Assert.isTrue(
      risks.contains(
        'Entrega de Forno de teste a 13/02/2027, depois do prazo de 31/01/2027'
      ),
      risks
    );
  }

  @IsTest
  static void shouldDoubtTheProducts_WhenNoNeedsWereConfirmed() {
    LOBA_PR_PropostaContexto.Contexto c = delivery(30);
    c.deal.LOBA_Necessidades_Validadas__c = null;
    LOBA_PR_PropostaContexto.Contexto garbled = delivery(30);
    garbled.deal.LOBA_Necessidades_Validadas__c = 'texto sem requisitos';

    LOBA_PR_RiscosProposta.Lista none = LOBA_PR_RiscosProposta.of(
      c,
      lines(c),
      18000,
      TODAY
    );
    LOBA_PR_RiscosProposta.Lista unreadable = LOBA_PR_RiscosProposta.of(
      garbled,
      lines(garbled),
      18000,
      TODAY
    );

    Assert.isTrue(
      none.duvidas.contains(LOBA_PR_RiscosProposta.DOUBT_NO_NEEDS),
      String.join(none.duvidas, '\n')
    );
    Assert.isTrue(
      String.join(unreadable.duvidas, '\n')
        .startsWith('Necessidades gravadas que não se leem: '),
      String.join(unreadable.duvidas, '\n')
    );
  }

  @IsTest
  static void shouldRiskTheBudget_WhenTheTotalIsAboveIt() {
    LOBA_PR_PropostaContexto.Contexto c = delivery(30);
    c.deal.LOBA_Orcamento_Indicado__c = 15000;

    LOBA_PR_RiscosProposta.Lista found = LOBA_PR_RiscosProposta.of(
      c,
      lines(c),
      18000,
      TODAY
    );

    Assert.isTrue(
      String.join(found.riscos, '\n')
        .contains('Total de 18 000 € acima do orçamento indicado (15 000 €)'),
      String.join(found.riscos, '\n')
    );
  }

  @IsTest
  static void shouldGiveTheSimilarWinRate_WhenEveryClosedDealHasOneQuote() {
    Opportunity deal = LOBA_PR_TestDataPropostas.createRuralProject(
      LOBA_PR_TestDataPropostas.createCatalogue()
    );
    Id accountId = [SELECT AccountId FROM Opportunity WHERE Id = :deal.Id]
    .AccountId;
    List<Opportunity> similar = new List<Opportunity>();
    for (Integer i = 0; i < 5; i++) {
      similar.add(
        LOBA_PR_TestDataFactory.newOpportunity(
          'Semelhante ' + i,
          accountId,
          LOBA_PR_TestDataFactory.RT_PROJECT,
          i == 0 ? 'Ganha' : 'Perdida',
          Date.today().addDays(-10 - i)
        )
      );
    }
    insert similar;
    Opportunity record = LOBA_PR_PropostaSelector.selectDeal(deal.Id);
    List<Opportunity> closed = LOBA_PR_OpportunityContextSelector.selectClosedOpportunities(
      new Set<Id>{ record.RecordTypeId },
      new Set<Id>{ record.Id },
      Date.today().addDays(-365),
      Date.today()
    );

    LOBA_PR_AceitacaoPropostas.Taxas rates = LOBA_PR_AceitacaoPropostas.of(
      record,
      closed,
      new List<Quote>()
    );

    Assert.areEqual(
      new LOBA_PR_SimilarDeals(closed).forOpportunity(record).winRatePercent,
      rates.pctSemelhantes,
      'Same rate'
    );
    Assert.isTrue(rates.texto().contains('aceites'), rates.texto());
  }

  @IsTest
  static void shouldGiveTheClientsCountsWithoutPercent_WhenFewerThan5Quotes() {
    List<Quote> quotes = new List<Quote>{
      quote('Accepted', null),
      quote('Denied', 'Projeto adiado'),
      quote('Denied', 'Projeto adiado'),
      quote('Denied', 'Eficiencia energetica')
    };

    LOBA_PR_AceitacaoPropostas.Taxas rates = LOBA_PR_AceitacaoPropostas.of(
      new Opportunity(),
      new List<Opportunity>(),
      quotes
    );

    Assert.isTrue(
      rates.textoCliente.startsWith('Este cliente: 1 aceite, 3 recusadas'),
      rates.textoCliente
    );
    Assert.isTrue(
      rates.textoCliente.contains(
        '2 por projeto adiado (não é recusa da oferta)'
      ),
      rates.textoCliente
    );
    Assert.isFalse(
      rates.textoCliente.contains('%'),
      'No % under 5 quotes: ' + rates.textoCliente
    );
  }

  private static Quote quote(String status, String reason) {
    return new Quote(
      Status = status,
      LOBA_Motivo_Recusa__c = reason,
      LOBA_Substituida__c = false
    );
  }

  private static LOBA_PR_PropostaContexto.Contexto delivery(Integer days) {
    LOBA_PR_PropostaContexto.Contexto c = new LOBA_PR_PropostaContexto.Contexto();
    c.deal = new Opportunity(
      Name = 'Teste entrega',
      RecordType = new RecordType(DeveloperName = 'LOBA_Projeto_Cozinha'),
      CloseDate = Date.newInstance(2026, 12, 15),
      LOBA_Data_Abertura__c = Date.newInstance(2027, 3, 1),
      LOBA_Necessidades_Validadas__c = '1. forno de teste · 1 · RFP\nPRAZO 31/01/2027'
    );
    c.catalogo = new List<PricebookEntry>{
      new PricebookEntry(
        UnitPrice = 18000,
        Product2 = new Product2(
          Name = 'Forno de teste',
          LOBA_Prazo_Entrega_Dias__c = days,
          LOBA_Classe_Linha__c = 'Equipamento'
        )
      )
    };
    return c;
  }

  private static List<LOBA_PR_Quantidades.Linha> lines(
    LOBA_PR_PropostaContexto.Contexto c
  ) {
    LOBA_PR_Quantidades.Linha line = new LOBA_PR_Quantidades.Linha();
    line.requisito = 1;
    line.entrada = c.catalogo[0];
    line.quantidade = 1;
    line.fonte = 'RFP';
    return new List<LOBA_PR_Quantidades.Linha>{ line };
  }
}
