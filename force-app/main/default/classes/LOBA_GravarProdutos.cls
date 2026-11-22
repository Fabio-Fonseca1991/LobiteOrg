/**
 * Agent action "LOBA Gravar produtos" (Quotation Manager, confirmation 2): after the rep's OK, replaces the deal's
 * product lines with the ones "LOBA Propor produtos" returned, re-checking every code and quantity against the deal's
 * price book and always at list price (the model never sets a price). The deal's Amount then follows its lines, as in
 * standard Salesforce. Refused while the synced quote is in approval or approved: that needs a new version.
 * Adding to a proposal (LOBA_AcrescentarProdutos): the added items join the saved needs in the same save.
 */
public with sharing class LOBA_GravarProdutos {
  public static final String ERROR_FORMAT = 'As linhas não vêm no formato de LOBA Propor produtos.';
  public static final String ERROR_LOCKED = 'A proposta desta oportunidade está em aprovação ou aprovada: cria uma nova versão antes de mudar os produtos.';
  private static final Set<String> LOCKED_STATUSES = new Set<String>{
    LOBA_QuoteStatus.IN_REVIEW,
    LOBA_QuoteStatus.APPROVED
  };

  /** The deal and the lines the rep confirmed. */
  public class Request {
    @InvocableVariable(
      label='Oportunidade'
      description='Id ou nome da oportunidade'
      required=true
    )
    public String oportunidade;
    @InvocableVariable(
      label='Linhas'
      description='As linhas devolvidas por LOBA Propor produtos, sem alterar'
      required=true
    )
    public String linhasJson;
    @InvocableVariable(
      label='Acrescentados'
      description='Os itens acrescentados, como LOBA Propor produtos os devolveu (Acrescentados): juntam-se às necessidades gravadas; vazio no resto'
    )
    public String acrescentar;
  }

  /** What was saved, or why not. */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(label='Resumo')
    public String resumo;
  }

  /**
   * Saves each deal's lines.
   * @param requests Deals and lines
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA Gravar produtos'
    description='Grava na oportunidade os produtos propostos (substitui as linhas existentes, a preço de tabela). Só depois do OK do comercial.'
    category='LOBA'
  )
  public static List<Response> gravar(List<Request> requests) {
    // The agent sends one request at a time; a Flow that sends more gets the rule's answer for the others.
    if (requests.size() > 1) {
      List<Response> responses = gravar(new List<Request>{ requests[0] });
      for (Integer i = 1; i < requests.size(); i++) {
        Response extra = new Response();
        extra.sucesso = false;
        extra.erro = LOBA_UmaDeCadaVez.ERROR;
        responses.add(extra);
      }
      return responses;
    }
    String off = LOBA_Capacidades.refusal(LOBA_Capacidades.PRODUCTS);
    if (off != null && !requests.isEmpty()) {
      Response refused = new Response();
      refused.sucesso = false;
      refused.erro = off;
      return new List<Response>{ refused };
    }
    List<String> terms = new List<String>();
    for (Request request : requests) {
      terms.add(request.oportunidade);
    }
    Map<String, LOBA_Pesquisa.Matches> matches = LOBA_Pesquisa.opportunities(
      terms
    );
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      responses.add(save(request, matches.get(request.oportunidade)));
    }
    return responses;
  }

  private static Response save(Request request, LOBA_Pesquisa.Matches match) {
    Response response = new Response();
    response.sucesso = false;
    if (match == null || match.ids.size() != 1) {
      response.erro = match != null &&
        match.ids.size() > 1
        ? LOBA_LerProposta.ERROR_SEVERAL
        : LOBA_LerProposta.ERROR_NOT_FOUND +
          (request.oportunidade ?? '').trim() +
          '.';
      return response;
    }
    Opportunity deal = LOBA_PropostaSelector.selectDeal(match.ids[0]);
    if (deal == null) {
      response.erro =
        LOBA_LerProposta.ERROR_NOT_FOUND +
        request.oportunidade.trim() +
        '.';
      return response;
    }
    if (deal.IsClosed) {
      response.erro = LOBA_GuardarNecessidades.ERROR_CLOSED.replace(
        'necessidades',
        'produtos'
      );
      return response;
    }
    if (
      deal.SyncedQuoteId != null &&
      LOCKED_STATUSES.contains(deal.SyncedQuote.Status)
    ) {
      response.erro = ERROR_LOCKED;
      return response;
    }
    Map<String, PricebookEntry> byCode = new Map<String, PricebookEntry>();
    for (
      PricebookEntry entry : LOBA_PropostaSelector.selectCatalogue(
        deal.Pricebook2Id
      )
    ) {
      byCode.put(entry.Product2.ProductCode, entry);
    }
    List<OpportunityLineItem> items = new List<OpportunityLineItem>();
    Decimal total = 0;
    try {
      for (
        Object raw : (List<Object>) JSON.deserializeUntyped(request.linhasJson)
      ) {
        Map<String, Object> row = (Map<String, Object>) raw;
        String code = (String) row.get('codigo');
        Integer quantity = (Integer) row.get('quantidade');
        PricebookEntry entry = byCode.get(code);
        if (entry == null) {
          response.erro =
            'Produto que não está na tabela de preços da oportunidade: ' +
            code +
            '.';
          return response;
        }
        if (quantity == null || quantity < 1) {
          response.erro = 'Quantidade inválida para ' + code + '.';
          return response;
        }
        Object requirement = row.get('requisito');
        // A current line kept while adding carries its own Description (a loaded line may have none).
        String description = row.containsKey('descricao')
          ? (String) row.get('descricao')
          : (requirement == null
              ? 'Linha derivada'
              : 'Requisito ' + requirement) +
            ' · ' +
            row.get('fonte');
        items.add(
          new OpportunityLineItem(
            OpportunityId = deal.Id,
            PricebookEntryId = entry.Id,
            Quantity = quantity,
            UnitPrice = entry.UnitPrice,
            Description = description
          )
        );
        total += entry.UnitPrice * quantity;
      }
    } catch (Exception e) {
      response.erro = ERROR_FORMAT;
      return response;
    }
    if (items.isEmpty()) {
      response.erro = ERROR_FORMAT;
      return response;
    }
    String needs;
    Integer addedCount = 0;
    if (String.isNotBlank(request.acrescentar)) {
      try {
        // Only the new ones join: a saved requirement said again is already there.
        List<LOBA_Necessidades.Requisito> added = LOBA_AcrescentarProdutos.itens(
            LOBA_AcrescentarProdutos.gravadas(deal),
            null,
            request.acrescentar
          )
          .novas;
        needs = added.isEmpty()
          ? null
          : LOBA_AcrescentarProdutos.juntas(deal, added);
        addedCount = added.size();
      } catch (LOBA_Necessidades.FormatoException e) {
        response.erro = 'As necessidades não se leem: ' + e.getMessage();
        return response;
      }
    }
    // All or nothing: a rule that refuses the deal must not leave it without its lines.
    Savepoint before = Database.setSavepoint();
    try {
      if (deal.Pricebook2Id == null) {
        Database.update(
          new Opportunity(
            Id = deal.Id,
            Pricebook2Id = byCode.values()[0].Pricebook2Id
          ),
          AccessLevel.USER_MODE
        );
      }
      // Quote sync would carry the new lines into the synced quote (one the client may already have): stop it
      // first; LOBA Criar proposta makes and syncs the next version.
      if (deal.SyncedQuoteId != null) {
        Database.update(
          new Opportunity(Id = deal.Id, SyncedQuoteId = null),
          AccessLevel.USER_MODE
        );
      }
      if (needs != null) {
        Database.update(
          new Opportunity(
            Id = deal.Id,
            LOBA_Necessidades_Validadas__c = needs,
            LOBA_Necessidades_Validadas_Em__c = Datetime.now()
          ),
          AccessLevel.USER_MODE
        );
      }
      Database.delete(deal.OpportunityLineItems, AccessLevel.USER_MODE);
      Database.insert(items, AccessLevel.USER_MODE);
    } catch (DmlException e) {
      Database.rollback(before);
      response.erro = e.getDmlMessage(0);
      return response;
    }
    response.sucesso = true;
    response.resumo =
      'Produtos gravados na oportunidade: ' +
      items.size() +
      ' linhas, ' +
      LOBA_OpportunityContextFormatter.formatMoney(total) +
      ' a preços de tabela, sem IVA.' +
      (addedCount == 0
        ? ''
        : ' ' +
          (addedCount == 1
            ? '1 necessidade acrescentada'
            : addedCount + ' necessidades acrescentadas') +
          ' às necessidades da oportunidade.');
    return response;
  }
}
