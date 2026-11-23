/**
 * Read-only Agentforce action that exposes the same AI Consumption summaries shown on the
 * Opportunity and Account Lightning tabs. The existing controllers remain the single source
 * for scope, filtering, aggregation and EUR conversion.
 */
public with sharing class LOBA_ConsultarConsumoIA {
  public class Request {
    @InvocableVariable(
      label='Registo'
      description='Id ou nome da Opportunity ou Account cujo consumo deve ser consultado'
      required=true
    )
    public String registo;

    @InvocableVariable(
      label='Tipo de registo'
      description='Opportunity ou Account'
      required=false
    )
    public String tipo;
  }

  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso;
    @InvocableVariable(
      label='Erro'
      description='Porque não foi possível consultar o consumo'
    )
    public String erro;
    @InvocableVariable(
      label='Resumo do consumo'
      description='Totais estimados, cenários, custo em euros e detalhe disponível, calculados pelas mesmas regras dos separadores AI Consumption'
    )
    public String resumo;
    @InvocableVariable(
      label='Candidatos'
      description='Registos possíveis quando o nome não é único'
    )
    public String candidatos;
  }

  @InvocableMethod(
    label='LOBA Consultar consumo de IA'
    description='Consulta, sem alterar dados, o consumo estimado de IA mostrado no separador AI Consumption de uma Opportunity, Entidade ou Estabelecimento.'
    category='LOBA'
  )
  public static List<Response> consultar(List<Request> requests) {
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      responses.add(consultarUm(request));
    }
    return responses;
  }

  private static Response consultarUm(Request request) {
    Response response = new Response();
    response.sucesso = false;
    if (request == null || String.isBlank(request.registo)) {
      response.erro = 'Indica uma oportunidade, entidade ou estabelecimento.';
      return response;
    }

    String typeName = normalizedType(request.tipo, request.registo);
    if (typeName == null) {
      response.erro = 'Indica se o registo é uma Opportunity ou uma Account.';
      return response;
    }

    LOBA_Pesquisa.Matches matches = typeName == 'Opportunity'
      ? LOBA_Pesquisa.opportunities(new List<String>{ request.registo })
          .get(request.registo)
      : LOBA_Pesquisa.accounts(new List<String>{ request.registo })
          .get(request.registo);
    if (matches == null || matches.ids.isEmpty()) {
      response.erro =
        (typeName == 'Opportunity' ? 'Oportunidade' : 'Conta') +
        ' não encontrada ou sem acesso: ' +
        request.registo.trim() +
        '.';
      return response;
    }
    if (matches.ids.size() > 1) {
      response.erro = 'Há vários registos com esse nome. Qual deles?';
      response.candidatos = String.join(matches.labels, '\n');
      return response;
    }

    try {
      response.resumo = typeName == 'Opportunity'
        ? opportunityText(
            LOBA_AIConsumptionController.getSummary(matches.ids[0])
          )
        : accountText(
            LOBA_AccountAIConsumptionController.getSummary(matches.ids[0])
          );
      response.sucesso = true;
    } catch (Exception e) {
      response.erro =
        'Não foi possível consultar o consumo de IA: ' + e.getMessage();
    }
    return response;
  }

  private static String normalizedType(
    String requested,
    String recordReference
  ) {
    String plain = LOBA_Pesquisa.plain(requested);
    if (plain.contains('opportun') || plain.contains('oportun')) {
      return 'Opportunity';
    }
    if (
      plain.contains('account') ||
      plain.contains('conta') ||
      plain.contains('entidade') ||
      plain.contains('estabelecimento')
    ) {
      return 'Account';
    }
    Id recordId = LOBA_Pesquisa.recordId(recordReference);
    if (
      recordId != null &&
      recordId.getSObjectType() == Opportunity.SObjectType
    ) {
      return 'Opportunity';
    }
    if (recordId != null && recordId.getSObjectType() == Account.SObjectType) {
      return 'Account';
    }
    return null;
  }

  private static String opportunityText(
    LOBA_AIConsumptionController.Summary value
  ) {
    List<String> lines = new List<String>{
      'Consumo estimado da oportunidade:',
      'Tokens centrais estimados: ' + number(value.estimatedTotalTokens),
      'Flex Credits estimados: ' + number(value.estimatedFlexCredits),
      'Valor total estimado: ' + euro(value.estimatedActionCostEur),
      'Interações contabilizadas: ' + value.interactions,
      'Ações de negócio observadas: ' + value.observedActions,
      'Cenário inferior: ' + number(value.internalLower),
      'Cenário central: ' + number(value.internalCentral),
      'Cenário de stress: ' + number(value.internalStress),
      'Último cálculo: ' + dateTime(value.lastUpdated)
    };
    if (value.events == null || value.events.isEmpty()) {
      lines.add('Eventos de consumo: nenhum evento calculado ou corrigido.');
    } else {
      lines.add('Eventos de consumo:');
      Integer position = 0;
      for (LOBA_AI_Consumption__c event : value.events) {
        position++;
        String quote = event.LOBA_Quote__r == null
          ? 'sem proposta'
          : 'proposta ' + event.LOBA_Quote__r.QuoteNumber;
        lines.add(
          position +
            '. ' +
            dateTime(event.LOBA_Occurred_At__c) +
            ' · ' +
            quote +
            ' · ' +
            number(event.LOBA_Estimated_Total_Tokens__c) +
            ' tokens' +
            ' · ' +
            number(event.LOBA_Estimated_Flex_Credits__c) +
            ' Flex Credits' +
            ' · ' +
            number(event.LOBA_Observed_Action_Count__c) +
            ' ações' +
            ' · ' +
            event.LOBA_Status__c +
            ' · método ' +
            event.LOBA_Method_Version__c
        );
      }
    }
    lines.add(disclaimer());
    return String.join(lines, '\n');
  }

  private static String accountText(
    LOBA_AccountAIConsumptionController.Summary value
  ) {
    List<String> lines = new List<String>{
      value.isEntity
        ? 'Consumo estimado da entidade e dos seus estabelecimentos:'
        : 'Consumo estimado do estabelecimento:',
      'Tokens centrais estimados: ' + number(value.estimatedTotalTokens),
      'Flex Credits estimados: ' + number(value.estimatedFlexCredits),
      'Valor total estimado: ' + euro(value.estimatedActionCostEur),
      'Interações contabilizadas: ' + value.interactions,
      'Ações de negócio observadas: ' + value.observedActions,
      'Oportunidades com consumo: ' + value.opportunities,
      'Cenário inferior: ' + number(value.internalLower),
      'Cenário central: ' + number(value.internalCentral),
      'Cenário de stress: ' + number(value.internalStress),
      'Último cálculo: ' + dateTime(value.lastUpdated)
    };
    if (
      value.opportunitySummaries == null || value.opportunitySummaries.isEmpty()
    ) {
      lines.add(
        'Detalhe por oportunidade: nenhuma oportunidade com consumo calculado ou corrigido.'
      );
    } else {
      lines.add('Detalhe por oportunidade:');
      Integer position = 0;
      for (
        LOBA_AccountAIConsumptionController.OpportunitySummary item : value.opportunitySummaries
      ) {
        position++;
        lines.add(
          position +
            '. ' +
            item.opportunityName +
            (value.isEntity ? ' · ' + item.establishmentName : '') +
            ' · ' +
            number(item.estimatedTotalTokens) +
            ' tokens' +
            ' · ' +
            number(item.estimatedFlexCredits) +
            ' Flex Credits' +
            ' · ' +
            euro(item.estimatedActionCostEur) +
            ' · ' +
            item.interactions +
            ' interações' +
            ' · ' +
            item.observedActions +
            ' ações' +
            ' · último cálculo ' +
            dateTime(item.lastUpdated)
        );
      }
    }
    lines.add(disclaimer());
    return String.join(lines, '\n');
  }

  private static String number(Decimal value) {
    return String.valueOf(value == null ? 0 : value);
  }

  private static String euro(Decimal value) {
    return String.valueOf((value == null ? 0 : value).setScale(2)) + ' €';
  }

  private static String dateTime(Datetime value) {
    return value == null ? 'sem dados' : value.format('dd/MM/yyyy HH:mm');
  }

  private static String disclaimer() {
    return 'Estes valores são estimativas, não medições nativas de tokens nem faturação da Salesforce.';
  }
}
