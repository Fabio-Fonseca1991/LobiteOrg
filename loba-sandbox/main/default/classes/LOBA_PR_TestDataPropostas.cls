/**
 * Test data for the Quotation Manager (Passo 7): a small catalogue with the real product codes, a rural hotel project
 * like Vila Galé Ponte de Lima (RFP with six requirements, two meetings, a call, three denied quotes) and a hotel
 * client like Grande Real (first purchase in 2021, a replacement with a presented quote). The factory is over 500
 * lines, so the Passo 7 builders live here.
 * Clone of LOBA_TestDataPropostas (Quotation Manager v28), 2026-11-18.
 */
@IsTest
public class LOBA_PR_TestDataPropostas {
  public static final String OPP_RURAL = 'Teste Proposta Rural';
  public static final String OPP_CLIENTE = 'Teste Proposta Cliente';
  public static final String ACCOUNT_RURAL = 'Hotel Rural Proposta';
  public static final String ACCOUNT_CLIENTE = 'Hotel Cliente Proposta';
  public static final Date CLIENTE_FIRST_WON = Date.newInstance(2021, 6, 15);
  public static final Integer CLIENTE_LAST_WON_DAYS_AGO = 240;
  public static final String RFP =
    'Caderno de encargos: remodelação da cozinha do restaurante.\n' +
    '1. Forno combinado elétrico de 10 GN 1/1 para banquetes e eventos (até 250 refeições por dia).\n' +
    '2. Placa de indução de 4 zonas para a linha quente.\n' +
    '3. Abatedor de temperatura para produção antecipada.\n' +
    '4. Máquina de lavar louça de capota para cerca de 200 refeições por dia.\n' +
    '5. Contrato de assistência técnica com resposta em 24 horas e 2 visitas por ano.\n' +
    '6. Sistema de extração e tratamento de fumos (hotte de 3 m), incluindo instalação.\n' +
    'Condições: 60 kW disponíveis, sem gás; entrega e instalação até 31 de janeiro de 2027.';

  /** code → name, family, gama, energy, kW, meals min, meals max, m², delivery days, price, types, class */
  private static final Map<String, List<Object>> CATALOGUE = new Map<String, List<Object>>{
    'LOBA-CF-01' => new List<Object>{
      'Forno combinado 6 GN 1/1 elétrico',
      'Confecao',
      'Profissional',
      'Eletrica',
      10.8,
      50,
      150,
      0.7,
      21,
      11900,
      'Hotel;Pousada;Hotel rural;Restaurante;Take-away',
      'Equipamento'
    },
    'LOBA-CF-02' => new List<Object>{
      'Forno combinado 10 GN 1/1 elétrico',
      'Confecao',
      'Premium',
      'Eletrica',
      18.9,
      150,
      400,
      0.8,
      30,
      17800,
      'Hotel;Pousada;Hotel rural;Restaurante',
      'Equipamento'
    },
    'LOBA-CF-03' => new List<Object>{
      'Forno combinado 10 GN 1/1 a gás',
      'Confecao',
      'Premium',
      'Gas',
      0.9,
      150,
      400,
      0.8,
      30,
      18900,
      'Hotel;Pousada;Restaurante',
      'Equipamento'
    },
    'LOBA-CF-06' => new List<Object>{
      'Placa de indução 4 zonas',
      'Confecao',
      'Profissional',
      'Eletrica',
      14.0,
      30,
      200,
      0.6,
      14,
      5200,
      'Hotel;Pousada;Hotel rural;Restaurante;Take-away',
      'Equipamento'
    },
    'LOBA-CF-07' => new List<Object>{
      'Fritadeira elétrica 2 × 10 L',
      'Confecao',
      'Profissional',
      'Eletrica',
      18.0,
      40,
      300,
      0.4,
      10,
      2900,
      'Hotel;Restaurante;Take-away;Bar',
      'Equipamento'
    },
    'LOBA-FR-04' => new List<Object>{
      'Abatedor de temperatura 5 GN',
      'Frio e conservacao',
      'Profissional',
      'Eletrica',
      1.4,
      50,
      300,
      0.6,
      21,
      6800,
      'Hotel;Pousada;Hotel rural;Restaurante;Take-away;Pastelaria',
      'Equipamento'
    },
    'LOBA-LV-03' => new List<Object>{
      'Máquina de lavar louça de capota 50 × 50',
      'Lavagem',
      'Profissional',
      'Eletrica',
      9.0,
      80,
      400,
      0.8,
      14,
      5900,
      'Hotel;Pousada;Hotel rural;Restaurante;Take-away',
      'Equipamento'
    },
    'LOBA-AT-02' => new List<Object>{
      'Contrato de assistência Profissional, anual: 2 visitas, resposta em 24 h',
      'Assistencia tecnica',
      'Profissional',
      'Nao aplicavel',
      null,
      null,
      null,
      null,
      null,
      1650,
      'Hotel;Pousada;Hotel rural;Restaurante;Take-away',
      'Contrato'
    },
    'LOBA-AT-04' => new List<Object>{
      'Instalação e arranque, por equipamento',
      'Assistencia tecnica',
      null,
      'Nao aplicavel',
      null,
      null,
      null,
      null,
      null,
      250,
      'Hotel;Pousada;Hotel rural;Restaurante;Take-away',
      'Servico'
    },
    'LOBA-AT-05' => new List<Object>{
      'Transporte e deslocação para as Regiões Autónomas',
      'Assistencia tecnica',
      null,
      'Nao aplicavel',
      null,
      null,
      null,
      null,
      7,
      450,
      'Hotel;Pousada;Hotel rural;Restaurante;Take-away',
      'Servico'
    },
    'LOBA-CB-02' => new List<Object>{
      'Máquina de café espresso 3 grupos, multicaldeira',
      'Cafetaria e bar',
      'Premium',
      'Eletrica',
      6.8,
      null,
      null,
      0.5,
      21,
      10900,
      'Hotel;Pousada;Cafe',
      'Equipamento'
    },
    'LOBA-CS-05' => new List<Object>{
      'Pastilhas de limpeza para máquina de café, 100 unidades',
      'Consumiveis',
      null,
      'Nao aplicavel',
      null,
      null,
      null,
      null,
      3,
      45,
      'Hotel;Pousada;Cafe',
      'Consumivel'
    },
    'LOBA-AT-03' => new List<Object>{
      'Contrato de assistência Premium, anual: 4 visitas, resposta em 8 h, peças incluídas',
      'Assistencia tecnica',
      'Premium',
      'Nao aplicavel',
      null,
      null,
      null,
      null,
      null,
      3900,
      'Hotel;Pousada;Restaurante',
      'Contrato'
    },
    'LOBA-CS-03' => new List<Object>{
      'Kit de limpeza para forno combinado (pastilhas e descalcificante)',
      'Consumiveis',
      null,
      'Nao aplicavel',
      null,
      null,
      null,
      null,
      3,
      89,
      'Hotel;Pousada;Hotel rural;Restaurante;Take-away',
      'Consumivel'
    }
  };

  /**
   * Inserts the catalogue with standard price book entries, and the oven-to-kit gift links.
   * @return Price book entries by product code
   */
  public static Map<String, PricebookEntry> createCatalogue() {
    Map<String, Product2> products = new Map<String, Product2>();
    for (String code : CATALOGUE.keySet()) {
      List<Object> p = CATALOGUE.get(code);
      products.put(
        code,
        new Product2(
          ProductCode = code,
          Name = (String) p[0],
          Family = (String) p[1],
          LOBA_Gama__c = (String) p[2],
          LOBA_Energia__c = (String) p[3],
          LOBA_Potencia_kW__c = (Decimal) p[4],
          LOBA_Refeicoes_Dia_Min__c = (Integer) p[5],
          LOBA_Refeicoes_Dia_Max__c = (Integer) p[6],
          LOBA_Area_Ocupada_m2__c = (Decimal) p[7],
          LOBA_Prazo_Entrega_Dias__c = (Integer) p[8],
          LOBA_Tipos_Plausiveis__c = (String) p[10],
          LOBA_Classe_Linha__c = (String) p[11],
          IsActive = true
        )
      );
    }
    insert products.values();
    Id kit = products.get('LOBA-CS-03').Id;
    products.get('LOBA-CF-02').LOBA_Quimico_Oferta__c = kit;
    products.get('LOBA-CF-03').LOBA_Quimico_Oferta__c = kit;
    products.get('LOBA-CB-02').LOBA_Quimico_Oferta__c = products.get(
        'LOBA-CS-05'
      )
      .Id;
    update products.values();

    Map<String, PricebookEntry> entries = new Map<String, PricebookEntry>();
    for (String code : products.keySet()) {
      entries.put(
        code,
        new PricebookEntry(
          Pricebook2Id = Test.getStandardPricebookId(),
          Product2Id = products.get(code).Id,
          UnitPrice = (Integer) CATALOGUE.get(code)[9],
          IsActive = true
        )
      );
    }
    insert entries.values();
    return entries;
  }

  /**
   * The rural hotel project, ready for needs: RFP, kitchen facts, two meetings, a call, three denied quotes
   * (two «Projeto adiado», one «Eficiência energética» with the 6 GN oven), no lines.
   * @param entries The catalogue from createCatalogue
   * @return The open project
   */
  public static Opportunity createRuralProject(
    Map<String, PricebookEntry> entries
  ) {
    Account hotel = LOBA_PR_TestDataFactory.newEstablishment(
      ACCOUNT_RURAL,
      'Empreendimento turistico',
      'Hotel rural'
    );
    hotel.LOBA_Regiao__c = 'Norte';
    insert hotel;
    Contact decisor = LOBA_PR_TestDataFactory.newContact(
      hotel.Id,
      'Helena Cardoso',
      'Email'
    );
    insert decisor;

    Date today = Date.today();
    Opportunity project = LOBA_PR_TestDataFactory.newOpportunity(
      OPP_RURAL,
      hotel.Id,
      LOBA_PR_TestDataFactory.RT_PROJECT,
      'Levantamento técnico',
      today.addDays(61)
    );
    project.Pricebook2Id = Test.getStandardPricebookId();
    project.LOBA_Data_Abertura__c = today.addDays(130);
    project.LOBA_Refeicoes_Dia_Previstas__c = 220;
    project.LOBA_Potencia_Disponivel_kW__c = 60;
    project.LOBA_Area_Cozinha_m2__c = 48;
    project.LOBA_Orcamento_Indicado__c = 75000;
    project.LOBA_RFP_Texto__c = RFP;

    List<Opportunity> lost = new List<Opportunity>{
      lostDeal(hotel.Id, 'Perdida projeto 1', 'Projeto adiado', 300),
      lostDeal(hotel.Id, 'Perdida projeto 2', 'Eficiencia energetica', 200),
      lostDeal(hotel.Id, 'Perdida substituicao', 'Projeto adiado', 100)
    };
    List<Opportunity> all = new List<Opportunity>{ project };
    all.addAll(lost);
    insert all;

    Event first = LOBA_PR_TestDataFactory.newMeeting(
      project.Id,
      decisor.Id,
      21
    );
    first.Subject = 'Reunião: levantamento de necessidades';
    first.Description = 'Querem uma cozinha só elétrica e produzir com antecedência para os eventos.';
    Event second = LOBA_PR_TestDataFactory.newMeeting(
      project.Id,
      decisor.Id,
      7
    );
    second.Subject = 'Reunião: visita técnica à cozinha';
    second.Description = 'Cozinha com 48 m² e 60 kW; o edifício não tem gás.';
    insert new List<Event>{ first, second };
    Task call = LOBA_PR_TestDataFactory.newTask(
      project.Id,
      decisor.Id,
      'Call',
      5,
      null
    );
    call.Subject = 'Chamada: confirmar a receção do RFP';
    call.Description = 'A Diretora de F&B enviou o RFP e pediu proposta até ao fim do mês.';
    insert call;

    insertDeniedQuote(
      lost[0],
      entries,
      new List<String>{ 'LOBA-CF-02', 'LOBA-LV-03' },
      '(simulado) O grupo adiou a obra.'
    );
    insertDeniedQuote(
      lost[1],
      entries,
      new List<String>{ 'LOBA-CF-01' },
      '(simulado) O forno gasta demasiado.'
    );
    insertDeniedQuote(
      lost[2],
      entries,
      new List<String>{ 'LOBA-CF-06' },
      '(simulado) Ficou para o próximo ano.'
    );
    return project;
  }

  /**
   * The hotel client: a first purchase in 2021, another 240 days ago, and an open replacement of its cooking line
   * in Proposta with a presented, validated quote (version 1) of one 10 GN electric oven.
   * @param entries The catalogue from createCatalogue
   * @return The open replacement
   */
  public static Opportunity createClientReplacement(
    Map<String, PricebookEntry> entries
  ) {
    Account hotel = LOBA_PR_TestDataFactory.newEstablishment(
      ACCOUNT_CLIENTE,
      'Empreendimento turistico',
      'Hotel'
    );
    hotel.Type = 'Cliente';
    hotel.LOBA_Regiao__c = 'Algarve';
    insert hotel;
    Date today = Date.today();
    Opportunity firstWon = LOBA_PR_TestDataFactory.newOpportunity(
      'Primeira compra',
      hotel.Id,
      LOBA_PR_TestDataFactory.RT_REPLACEMENT,
      'Ganha',
      CLIENTE_FIRST_WON
    );
    Opportunity lastWon = LOBA_PR_TestDataFactory.newOpportunity(
      'Compra recente',
      hotel.Id,
      LOBA_PR_TestDataFactory.RT_REPLACEMENT,
      'Ganha',
      today.addDays(-CLIENTE_LAST_WON_DAYS_AGO)
    );
    Opportunity replacement = LOBA_PR_TestDataFactory.newOpportunity(
      OPP_CLIENTE,
      hotel.Id,
      LOBA_PR_TestDataFactory.RT_REPLACEMENT,
      'Proposta',
      today.addDays(30)
    );
    replacement.Pricebook2Id = Test.getStandardPricebookId();
    replacement.LOBA_Familia_Substituir__c = 'Confecao';
    replacement.LOBA_Orcamento_Indicado__c = 45000;
    insert new List<Opportunity>{ firstWon, lastWon, replacement };

    Quote first = LOBA_PR_TestDataFactory.newProposal(replacement.Id, 20);
    first.Pricebook2Id = Test.getStandardPricebookId();
    LOBA_PR_TestDataFactory.insertHistoricalQuotes(new List<Quote>{ first });
    PricebookEntry oven = entries.get('LOBA-CF-02');
    System.runAs(LOBA_PR_TestDataFactory.historicalLoader()) {
      Database.insert(
        new QuoteLineItem(
          QuoteId = first.Id,
          PricebookEntryId = oven.Id,
          Product2Id = oven.Product2Id,
          Quantity = 2,
          UnitPrice = oven.UnitPrice
        ),
        AccessLevel.SYSTEM_MODE
      );
    }
    return replacement;
  }

  private static Opportunity lostDeal(
    Id accountId,
    String name,
    String reason,
    Integer daysAgo
  ) {
    Opportunity deal = LOBA_PR_TestDataFactory.newOpportunity(
      name,
      accountId,
      LOBA_PR_TestDataFactory.RT_PROJECT,
      'Perdida',
      Date.today().addDays(-daysAgo)
    );
    deal.LOBA_Motivo_Perda__c = reason;
    deal.Pricebook2Id = Test.getStandardPricebookId();
    return deal;
  }

  private static void insertDeniedQuote(
    Opportunity deal,
    Map<String, PricebookEntry> entries,
    List<String> codes,
    String words
  ) {
    Quote denied = new Quote(
      Name = 'Proposta · ' + deal.Name,
      OpportunityId = deal.Id,
      Pricebook2Id = Test.getStandardPricebookId(),
      Status = 'Denied',
      LOBA_Validada__c = true,
      LOBA_Motivo_Recusa__c = deal.LOBA_Motivo_Perda__c,
      LOBA_Palavras_Cliente__c = words,
      LOBA_Data_Resposta__c = deal.CloseDate
    );
    LOBA_PR_TestDataFactory.insertHistoricalQuotes(new List<Quote>{ denied });
    List<QuoteLineItem> lines = new List<QuoteLineItem>();
    for (String code : codes) {
      PricebookEntry entry = entries.get(code);
      lines.add(
        new QuoteLineItem(
          QuoteId = denied.Id,
          PricebookEntryId = entry.Id,
          Product2Id = entry.Product2Id,
          Quantity = 1,
          UnitPrice = entry.UnitPrice
        )
      );
    }
    // Historical contents are loaded in the same transaction, using the same authorised loader.
    System.runAs(LOBA_PR_TestDataFactory.historicalLoader()) {
      Database.insert(lines, AccessLevel.SYSTEM_MODE);
    }
  }
}
