/**
 * Agent action "LOBA Ler proposta": one proposal (Quote) in a few lines, read-only, in user mode, from standard fields
 * plus the org's extra Quote fields (LOBA_Config_Org__mdt Campos_Extra_Proposta). The rep says a deal, an account or a
 * quote number, or the agent passes the record open on his page; the answer is the deal's current proposal (the synced
 * one, else the most recently created: the answer says so when the deal has several), with status (the org's label),
 * total, validity (flagged when it has passed), the deal and its stage, the account, the lines, the other proposals of
 * the deal and one approval line (LOBA_PR_HistoricoAprovacao).
 *
 * With soAprovacao the answer is only the proposal's full approval history, so one class serves two agent tools
 * («lê a proposta» and «o gestor já aprovou?»).
 *
 * @example
 * "Mostra-me a proposta da Transportes Norte Interior" → proposta "Transportes Norte Interior"
 * "O gestor já aprovou?" (on a proposal's page) → proposta = the page's record Id, soAprovacao = true
 */
public with sharing class LOBA_PR_VerProposta {
  public static final String ERROR_ONE_AT_A_TIME = 'Uma proposta de cada vez.';
  private static final Integer MAX_LINES = 20;
  private static final String SEP = ' · ';

  /** Which proposal. */
  public class Request {
    @InvocableVariable(
      label='Proposta'
      required=true
      description='O que o comercial disse: o número da proposta, o nome da oportunidade ou do cliente, ou o Id da proposta, da oportunidade ou da conta (o do registo aberto no ecrã)'
    )
    public String proposta;
    @InvocableVariable(
      label='Registo aberto'
      description='O Id do registo aberto no ecrã do comercial (proposta, oportunidade ou conta), quando existe; usado se as palavras de «proposta» não encontrarem nada'
    )
    public String registoAberto;
    @InvocableVariable(
      label='Escolha'
      description='O nome da oportunidade que o comercial escolheu da lista de candidatas (o texto antes do parêntese), quando a pergunta anterior devolveu candidatas'
    )
    public String escolha;
    @InvocableVariable(
      label='Só aprovação'
      description='Verdadeiro para devolver só o histórico completo de aprovação da proposta (quem decidiu, quando e o comentário; se está à espera de alguém)'
    )
    public Boolean soAprovacao;
  }

  /** The reading, or why there is none. */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso = false;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(
      label='Candidatas'
      description='Quando as palavras servem a várias oportunidades: uma por linha, para o comercial escolher'
    )
    public String candidatas = '';
    @InvocableVariable(
      label='Texto'
      description='A proposta em poucas linhas (estado, total, validade, oportunidade, cliente, linhas, outras propostas, aprovação), ou só o histórico de aprovação com «só aprovação»'
    )
    public String texto;
    @InvocableVariable(
      label='Aprovação'
      description='Uma linha com o estado da aprovação; «aprovada» só quando o processo de aprovação terminou aprovado'
    )
    public String aprovacao;
    @InvocableVariable(label='Id da proposta')
    public String propostaId = '';
    @InvocableVariable(label='Id da oportunidade')
    public String oportunidadeId = '';
    @InvocableVariable(label='Nome da oportunidade')
    public String oportunidadeNome = '';
    @InvocableVariable(
      label='Estado da proposta'
      description='O estado da proposta com o nome que a organização lhe dá'
    )
    public String estado = '';
    @InvocableVariable(
      label='Proposta'
      description='A proposta, que o painel mostra como cartão'
    )
    public List<Quote> registos;
  }

  /**
   * Reads each proposal asked for.
   * @param requests The proposals (one at a time)
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA Ler proposta'
    description='Lê uma proposta (Quote): estado, total, validade, oportunidade e cliente, linhas, outras propostas da oportunidade e a aprovação do gestor. Com «só aprovação» devolve o histórico completo de aprovação. Só leitura.'
    category='LOBA'
  )
  public static List<Response> ler(List<Request> requests) {
    List<Response> responses = new List<Response>();
    for (Integer i = 0; i < requests.size(); i++) {
      if (i > 0) {
        Response extra = new Response();
        extra.erro = ERROR_ONE_AT_A_TIME;
        responses.add(extra);
      } else {
        responses.add(readOne(requests[0]));
      }
    }
    return responses;
  }

  private static Response readOne(Request request) {
    Response response = new Response();
    String term = String.isBlank(request.escolha)
      ? request.proposta
      : request.escolha;
    Id page = LOBA_AC_Pesquisa.recordId(request.registoAberto);
    LOBA_PR_PropostaLeitura.Encontrada found = LOBA_PR_PropostaLeitura.find(
      term,
      page
    );
    if (found.proposta == null) {
      response.erro = found.erro;
      response.candidatas = found.candidatos;
      nameTheDeal(response, found);
      return response;
    }
    Quote proposal = found.proposta;
    response.sucesso = true;
    response.propostaId = proposal.Id;
    response.oportunidadeId = proposal.OpportunityId;
    response.oportunidadeNome = proposal.Opportunity?.Name;
    response.estado = LOBA_AC_PicklistLabels.labelOf(
      Quote.Status,
      proposal.Status
    ) ?? '';
    response.registos = new List<Quote>{
      new Quote(
        Id = proposal.Id,
        Name = proposal.Name,
        Status = proposal.Status,
        OpportunityId = proposal.OpportunityId,
        ExpirationDate = proposal.ExpirationDate
      )
    };
    if (request.soAprovacao == true) {
      String history = LOBA_PR_HistoricoAprovacao.historyOfQuote(proposal);
      response.aprovacao = LOBA_PR_HistoricoAprovacao.lineOfQuote(proposal);
      response.texto = 'Proposta nº ' + proposal.QuoteNumber + '\n' + history;
      return response;
    }
    response.aprovacao = LOBA_PR_HistoricoAprovacao.lineOfQuote(proposal);
    List<QuoteLineItem> items;
    try {
      items = selectLines(proposal.Id);
    } catch (QueryException e) {
      items = new List<QuoteLineItem>();
    }
    response.texto = render(
      proposal,
      items,
      found,
      LOBA_AC_CamposExtra.lines(proposal, LOBA_PR_PropostaLeitura.extras()),
      response.aprovacao,
      LOBA_AC_DataHora.today()
    );
    return response;
  }

  /**
   * A deal that was found but has no proposal to read: the answer carries its Id and name, and «ainda não tem
   * proposta» names it with its client and stage, so the agent can say which deal is open on the page and offer to
   * create its proposal. A deal the user cannot read leaves the answer as it was.
   */
  private static void nameTheDeal(
    Response response,
    LOBA_PR_PropostaLeitura.Encontrada found
  ) {
    Opportunity deal = selectDeal(found.negocioId);
    if (deal == null) {
      return;
    }
    response.oportunidadeId = deal.Id;
    response.oportunidadeNome = deal.Name ?? '';
    if (
      found.erro != LOBA_PR_PropostaLeitura.ERROR_NONE ||
      String.isBlank(deal.Name)
    ) {
      return;
    }
    List<String> details = new List<String>();
    if (deal.isSet('AccountId') && deal.Account?.Name != null) {
      details.add('cliente ' + deal.Account.Name);
    }
    String stage = LOBA_AC_PicklistLabels.labelOf(
      Opportunity.StageName,
      deal.StageName
    );
    if (String.isNotBlank(stage)) {
      details.add('fase ' + stage);
    }
    response.erro =
      'A oportunidade «' +
      deal.Name +
      '»' +
      (details.isEmpty() ? '' : ' (' + String.join(details, SEP) + ')') +
      ' ainda não tem proposta.';
  }

  /** The deal with its client, in user mode; without the client when the user cannot read accounts; else null. */
  private static Opportunity selectDeal(Id dealId) {
    if (dealId == null) {
      return null;
    }
    for (
      String fields : new List<String>{
        'Id, Name, StageName, AccountId, Account.Name',
        'Id, Name, StageName'
      }
    ) {
      try {
        List<Opportunity> deals = (List<Opportunity>) Database.queryWithBinds(
          'SELECT ' + fields + ' FROM Opportunity WHERE Id = :dealId LIMIT 1',
          new Map<String, Object>{ 'dealId' => dealId },
          AccessLevel.USER_MODE
        );
        return deals.isEmpty() ? null : deals[0];
      } catch (QueryException e) {
        continue;
      }
    }
    return null;
  }

  /**
   * The proposal as text. Public for the tests: it needs no query.
   * @param proposal The proposal, read with the standard fields
   * @param items Its lines
   * @param found The result of the search (the other proposals and the rule that chose the current one)
   * @param extraLines The org's extra Quote fields, already as «Label: value»
   * @param approvalLine The one-line approval answer
   * @param today The reference day (for the validity flag)
   * @return The text
   */
  public static String render(
    Quote proposal,
    List<QuoteLineItem> items,
    LOBA_PR_PropostaLeitura.Encontrada found,
    List<String> extraLines,
    String approvalLine,
    Date today
  ) {
    List<String> lines = new List<String>();
    lines.add(
      'Proposta nº ' +
        proposal.QuoteNumber +
        (String.isBlank(proposal.Name) ? '' : SEP + proposal.Name)
    );
    lines.add(
      'Estado: ' +
        (LOBA_AC_PicklistLabels.labelOf(Quote.Status, proposal.Status) ??
          'sem estado') +
        SEP +
        'Total: ' +
        (money(proposal.TotalPrice) ?? 'sem valor') +
        ' (total da proposta, sem impostos nem portes)' +
        (proposal.GrandTotal == null ||
          proposal.GrandTotal == proposal.TotalPrice
          ? ''
          : SEP + 'com impostos e portes: ' + money(proposal.GrandTotal))
    );
    lines.add(validityLine(proposal, today));
    lines.add(
      'Oportunidade: ' +
        proposal.Opportunity?.Name +
        (proposal.Opportunity?.StageName == null
          ? ''
          : SEP +
            'fase ' +
            LOBA_AC_PicklistLabels.labelOf(
              Opportunity.StageName,
              proposal.Opportunity.StageName
            )) +
        (proposal.Opportunity?.Account?.Name == null
          ? ''
          : SEP + 'Cliente: ' + proposal.Opportunity.Account.Name)
    );
    if (proposal.Owner?.Name != null) {
      lines.add('Comercial: ' + proposal.Owner.Name);
    }
    lines.addAll(lineItems(items));
    if (!extraLines.isEmpty()) {
      lines.add('Mais dados:');
      for (String extra : extraLines) {
        lines.add('- ' + extra);
      }
    }
    if (found != null && !found.outras.isEmpty()) {
      lines.add('Outras propostas desta oportunidade:');
      for (Quote other : found.outras) {
        lines.add(
          '- nº ' +
            other.QuoteNumber +
            SEP +
            'estado ' +
            (LOBA_AC_PicklistLabels.labelOf(Quote.Status, other.Status) ??
              'sem estado') +
            SEP +
            (money(other.TotalPrice) ?? 'sem valor') +
            SEP +
            'criada a ' +
            LOBA_AC_OpportunityContextFormatter.formatDate(
              LOBA_PR_ConsultarPropostas.createdDay(other.CreatedDate)
            )
        );
      }
      if (String.isNotBlank(found.regra)) {
        lines.add(found.regra);
      }
    }
    lines.add(approvalLine);
    return String.join(lines, '\n');
  }

  /** "Validade: 04/11/2026 (expirada: validade terminou em 04/11/2026)", or just the date, or «sem data de validade». */
  private static String validityLine(Quote proposal, Date today) {
    if (proposal.ExpirationDate == null) {
      return 'Validade: sem data de validade';
    }
    String expired = LOBA_PR_PropostaLeitura.expiredNote(proposal, today);
    return 'Validade: ' +
      LOBA_AC_OpportunityContextFormatter.formatDate(proposal.ExpirationDate) +
      (expired == null ? '' : ' (expirada: ' + expired + ')');
  }

  private static List<String> lineItems(List<QuoteLineItem> items) {
    List<String> lines = new List<String>();
    if (items.isEmpty()) {
      lines.add('Linhas: a proposta não tem linhas.');
      return lines;
    }
    lines.add('Linhas:');
    for (Integer i = 0; i < Math.min(items.size(), MAX_LINES); i++) {
      QuoteLineItem item = items[i];
      List<String> parts = new List<String>{
        item.Product2?.Name ?? 'Produto sem nome',
        'qtd ' +
        (item.Quantity == null
          ? '?'
          : item.Quantity.stripTrailingZeros().toPlainString()),
        'preço unitário ' + (money(item.UnitPrice) ?? '?')
      };
      if (item.Discount != null && item.Discount != 0) {
        parts.add(
          'desconto ' +
            item.Discount.stripTrailingZeros().toPlainString() +
            ' %'
        );
      }
      parts.add('total ' + (money(item.TotalPrice) ?? '?'));
      lines.add((i + 1) + '. ' + String.join(parts, SEP));
    }
    if (items.size() > MAX_LINES) {
      lines.add('… e mais ' + (items.size() - MAX_LINES) + ' linhas');
    }
    return lines;
  }

  /**
   * An amount with its cents when it has them («36 000 €», «12,50 €»), so a unit price is never rounded.
   * @param value The amount
   * @return The text; null for null
   */
  @TestVisible
  private static String money(Decimal value) {
    if (value == null) {
      return null;
    }
    Decimal rounded = value.setScale(2, System.RoundingMode.HALF_UP);
    if (rounded == rounded.setScale(0, System.RoundingMode.HALF_UP)) {
      return LOBA_AC_OpportunityContextFormatter.formatMoney(rounded);
    }
    Decimal positive = rounded.abs();
    Long whole = positive.longValue();
    Long cents = ((positive - whole) * 100)
      .setScale(0, System.RoundingMode.HALF_UP)
      .longValue();
    return (rounded < 0 ? '-' : '') +
      LOBA_AC_OpportunityContextFormatter.formatMoney(Decimal.valueOf(whole))
        .removeEnd(' €') +
      ',' +
      String.valueOf(cents).leftPad(2, '0') +
      ' €';
  }

  private static List<QuoteLineItem> selectLines(Id quoteId) {
    return [
      SELECT
        Product2.Name,
        Quantity,
        UnitPrice,
        Discount,
        TotalPrice,
        LineNumber
      FROM QuoteLineItem
      WHERE QuoteId = :quoteId
      WITH USER_MODE
      ORDER BY LineNumber
      LIMIT 50
    ];
  }
}
