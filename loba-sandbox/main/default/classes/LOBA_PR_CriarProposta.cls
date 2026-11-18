/**
 * Agent action "LOBA Criar proposta" (Quotation Manager, confirmation 3): after the rep's OK, creates the quote
 * LOBA_PR_PropostaResumo computed as a standard Quote in Draft (the deal's price book, Bill To from the account, the
 * decision-maker as contact), its lines at list price with the rule's discount and the gift lines, the rule and the %,
 * the risks and doubts; syncs it to the deal (its Amount then follows the quote) and marks a presented earlier version
 * as replaced. All or nothing, as the rep.
 * Clone of LOBA_CriarProposta (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_CriarProposta {
  private static final String STATUS_PRESENTED = 'Presented';

  /** The deal and, for a first purchase, the rep's %. */
  public class Request {
    @InvocableVariable(
      label='Oportunidade'
      description='Id ou nome da oportunidade'
      required=true
    )
    public String oportunidade;
    @InvocableVariable(
      label='Percentagem'
      description='Só na primeira compra de um cliente novo: a percentagem que o comercial disse, nas palavras dele'
    )
    public String percentagem;
  }

  /** The quote created, or why not. */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso = false;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(
      label='Resumo'
      description='O que foi criado, para mostrar ao comercial'
    )
    public String resumo;
    @InvocableVariable(label='Precisa de percentagem')
    public Boolean precisaPercentagem = false;
    @InvocableVariable(label='Precisa de aprovação')
    public Boolean precisaAprovacao = false;
    @InvocableVariable(label='Id da proposta')
    public Id quoteId;
    @InvocableVariable(
      label='Proposta'
      description='A proposta, que o painel mostra como cartão'
    )
    public Quote registo;
  }

  /**
   * Creates each deal's quote.
   * @param requests Deals
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA PR Criar proposta'
    description='Cria a proposta (Quote em Rascunho) com os produtos da oportunidade, o desconto da regra, a oferta, os riscos e as dúvidas, e sincroniza-a com a oportunidade. Só depois do OK do comercial.'
    category='LOBA'
  )
  public static List<Response> criar(List<Request> requests) {
    // The agent sends one request at a time; a Flow that sends more gets the rule's answer for the others.
    if (requests.size() > 1) {
      List<Response> responses = criar(new List<Request>{ requests[0] });
      for (Integer i = 1; i < requests.size(); i++) {
        Response extra = new Response();
        extra.sucesso = false;
        extra.erro = LOBA_PR_UmaDeCadaVez.ERROR;
        responses.add(extra);
      }
      return responses;
    }
    List<String> terms = new List<String>();
    for (Request request : requests) {
      terms.add(request.oportunidade);
    }
    Map<String, LOBA_PR_Pesquisa.Matches> matches = LOBA_PR_Pesquisa.opportunities(
      terms
    );
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      responses.add(create(request, matches.get(request.oportunidade)));
    }
    return responses;
  }

  private static Response create(
    Request request,
    LOBA_PR_Pesquisa.Matches match
  ) {
    Response response = new Response();
    if (match == null || match.ids.size() != 1) {
      response.erro = match != null &&
        match.ids.size() > 1
        ? LOBA_PR_LerProposta.ERROR_SEVERAL
        : LOBA_PR_LerProposta.ERROR_NOT_FOUND +
          (request.oportunidade ?? '').trim() +
          '.';
      return response;
    }
    LOBA_PR_PropostaResumo built = LOBA_PR_PropostaResumo.build(
      match.ids[0],
      request.percentagem,
      Date.today()
    );
    if (built.erro != null) {
      response.erro = built.erro;
      return response;
    }
    if (built.emAprovacao != null) {
      response.erro = LOBA_PR_PropostaResumo.ERROR_IN_REVIEW;
      return response;
    }
    if (built.pedePercentagem) {
      response.precisaPercentagem = true;
      response.erro = built.decisao.explicacao;
      return response;
    }
    Savepoint before = Database.setSavepoint();
    try {
      Quote created = insertQuote(built);
      response.sucesso = true;
      response.quoteId = created.Id;
      response.registo = created;
      response.precisaAprovacao = built.precisaAprovacao;
      response.resumo =
        'Proposta nº ' +
        created.QuoteNumber +
        ' criada em Rascunho e sincronizada com a oportunidade: ' +
        LOBA_PR_OpportunityContextFormatter.formatMoney(created.TotalPrice) +
        ' sem IVA' +
        (built.decisao.regra == null
          ? ', sem desconto'
          : ', ' +
            built.decisao.regra +
            ' ' +
            LOBA_PR_PropostaContexto.num(built.decisao.pct) +
            ' %') +
        '. ' +
        built.aprovacao() +
        ' Riscos: ' +
        built.riscos.riscos.size() +
        '; dúvidas: ' +
        built.riscos.duvidas.size() +
        '. Próximo passo: validar a proposta.';
    } catch (DmlException e) {
      Database.rollback(before);
      response.erro =
        'Não foi possível criar a proposta: ' + e.getDmlMessage(0);
    }
    return response;
  }

  private static Quote insertQuote(LOBA_PR_PropostaResumo built) {
    Opportunity deal = built.c.deal;
    OpportunityContactRole decider = LOBA_PR_PropostaSelector.selectDecisionMaker(
      deal.Id
    );
    LOBA_PR_DescontosProposta.Decisao d = built.decisao;
    Quote proposal = new Quote(
      Name = ('Proposta · ' + deal.Name).left(255),
      OpportunityId = deal.Id,
      Pricebook2Id = deal.Pricebook2Id ?? built.c.catalogo[0].Pricebook2Id,
      Status = 'Draft',
      ContactId = decider?.ContactId,
      Email = decider?.Contact.Email,
      BillingName = deal.Account.Name,
      BillingStreet = deal.Account.BillingStreet,
      BillingCity = deal.Account.BillingCity,
      BillingPostalCode = deal.Account.BillingPostalCode,
      BillingCountry = deal.Account.BillingCountry,
      Description = 'Valores sem IVA.',
      LOBA_Desconto_Regra__c = d.regra,
      LOBA_Desconto_Pct__c = d.regra == null ? null : d.pct,
      LOBA_Desconto_Comercial__c = d.pctDoComercial ? d.pct : null,
      LOBA_Riscos__c = String.join(built.riscos.riscos, '\n'),
      LOBA_Duvidas__c = String.join(built.riscos.duvidas, '\n')
    );
    Database.insert(proposal, AccessLevel.USER_MODE);
    for (QuoteLineItem line : built.linhas) {
      line.QuoteId = proposal.Id;
    }
    Database.insert(built.linhas, AccessLevel.USER_MODE);
    List<Quote> replaced = new List<Quote>();
    for (Quote earlier : built.c.propostasDeal) {
      if (earlier.Status == STATUS_PRESENTED && !earlier.LOBA_Substituida__c) {
        replaced.add(new Quote(Id = earlier.Id, LOBA_Substituida__c = true));
      }
    }
    // Replaced is a control field (it takes a refusal out of the rates): reps read it, only this action sets it.
    Database.update(replaced, AccessLevel.SYSTEM_MODE);
    Database.update(
      new Opportunity(Id = deal.Id, SyncedQuoteId = proposal.Id),
      AccessLevel.USER_MODE
    );
    return [
      SELECT Id, Name, QuoteNumber, TotalPrice, Status, OpportunityId
      FROM Quote
      WHERE Id = :proposal.Id
      WITH USER_MODE
    ];
  }
}
