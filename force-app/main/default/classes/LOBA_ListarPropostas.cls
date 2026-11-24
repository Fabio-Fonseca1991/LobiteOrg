/**
 * Agent action "LOBA Listar propostas" (Quotation Manager): the rep's proposals (Quotes), all or of one status, biggest
 * first, with each status's count and total, so the agent never counts or adds them up itself. Read-only, user mode.
 * Versions replaced by a newer one are left out, as in the client's history. A user with View All Data lists the
 * team's, each with its owner (LOBA_Equipa).
 * Built because Salesforce's standard Query Records and Query Records with Aggregate find no Quotes: the agent
 * answered «não encontrei propostas apresentadas» with 25 in the org (review of 2026-11-11).
 */
public with sharing class LOBA_ListarPropostas {
  /** Names the statuses in the rep's words (LOBA_QuoteStatus.rotulo), in the quote's order. */
  public static String ERROR_STATUS {
    get {
      List<String> words = new List<String>();
      for (String status : LOBA_QuoteStatus.path()) {
        words.add(LOBA_QuoteStatus.rotulo(status).toLowerCase());
      }
      String last = words.remove(words.size() - 1);
      return 'Não conheço esse estado. Diz ' +
        String.join(words, ', ') +
        ' ou ' +
        last +
        ', ou nenhum para todas.';
    }
  }
  private static final Integer DEFAULT_LIMIT = 10;
  private static final Integer MAX_LIMIT = 50;
  private static final Integer MAX_ROWS = 2000;
  private static final String SEP = ' · ';
  // Lobite's words (matched inside what the rep said, without case or accents: LOBA_Pesquisa.plain).
  private static final Map<String, String> DEFAULT_FILTER_WORDS = new Map<String, String>{
    'in review' => LOBA_QuoteStatus.IN_REVIEW,
    'em aprovacao' => LOBA_QuoteStatus.IN_REVIEW,
    'por aprovar' => LOBA_QuoteStatus.IN_REVIEW,
    'aprovacao' => LOBA_QuoteStatus.IN_REVIEW,
    'rascunho' => LOBA_QuoteStatus.DRAFT,
    'draft' => LOBA_QuoteStatus.DRAFT,
    'approved' => LOBA_QuoteStatus.APPROVED,
    'aprovad' => LOBA_QuoteStatus.APPROVED,
    'presented' => LOBA_QuoteStatus.PRESENTED,
    'apresentad' => LOBA_QuoteStatus.PRESENTED,
    'accepted' => LOBA_QuoteStatus.ACCEPTED,
    'aceit' => LOBA_QuoteStatus.ACCEPTED,
    'denied' => LOBA_QuoteStatus.DENIED,
    'recusad' => LOBA_QuoteStatus.DENIED,
    'rejeitad' => LOBA_QuoteStatus.DENIED
  };
  private static final List<String> DEFAULT_ALL_WORDS = new List<String>{
    'todas',
    'todos',
    'todas as propostas',
    'all'
  };

  public class Request {
    @InvocableVariable(
      label='Estado'
      description='Vazio para todas; ou um estado: Draft (rascunho), In Review (em aprovação), Approved (aprovada), Presented (apresentada), Accepted (aceite) ou Denied (recusada)'
    )
    public String estado;
    @InvocableVariable(
      label='Limite'
      description='Quantas propostas mostrar (10 por omissão, 50 no máximo)'
    )
    public Integer limite;
  }

  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(
      label='Lista'
      description='Uma proposta por linha: número, oportunidade, estado, valor sem IVA e data; no fim, quantas e quanto por estado e o total'
    )
    public String lista;
    @InvocableVariable(
      label='Total'
      description='Quantas propostas a lista tem'
    )
    public Integer total;
    @InvocableVariable(
      label='Registos'
      description='As primeiras propostas da lista (até 5), que o painel mostra como cartões'
    )
    public List<Quote> registos;
  }

  @InvocableMethod(
    label='LOBA Listar propostas'
    description='Lista as propostas (Quotes) do comercial, todas ou de um estado, da maior para a menor, com quantas são e quanto valem em cada estado. Só leitura. As versões substituídas não contam.'
    category='LOBA'
  )
  public static List<Response> listar(List<Request> requests) {
    Boolean team = LOBA_Equipa.seesTheTeam();
    List<Quote> proposals = selectProposals(team ? null : UserInfo.getUserId());
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      responses.add(respond(request, proposals, team));
    }
    return responses;
  }

  private static Response respond(
    Request request,
    List<Quote> proposals,
    Boolean team
  ) {
    Response response = new Response();
    String status = statusOf(request.estado);
    if (status == null) {
      response.sucesso = false;
      response.erro = ERROR_STATUS;
      return response;
    }
    List<Quote> listed = new List<Quote>();
    for (Quote proposal : proposals) {
      if (status == '' || proposal.Status == status) {
        listed.add(proposal);
      }
    }
    Integer maxLines = limitOf(request.limite);
    response.sucesso = true;
    response.total = listed.size();
    response.lista = text(listed, proposals, status, team, maxLines);
    response.registos = new List<Quote>();
    for (Quote proposal : listed) {
      if (
        response.registos.size() == Math.min(maxLines, LOBA_Cartoes.MAX_CARDS)
      ) {
        break;
      }
      response.registos.add(proposal);
    }
    return response;
  }

  /**
   * The status the rep meant: '' for all, null when the words name none.
   */
  private static String statusOf(String text) {
    String plain = LOBA_Pesquisa.plain(text ?? '').trim();
    if (plain == '') {
      return '';
    }
    for (
      String all : LOBA_Config.wordsOf(
        LOBA_Config.ALL_PROPOSALS_WORDS,
        DEFAULT_ALL_WORDS
      )
    ) {
      if (plain == LOBA_Pesquisa.plain(all)) {
        return '';
      }
    }
    // The longest filter word the rep said wins, so the answer never depends on the order of the words.
    Map<String, String> byWord = LOBA_Config.mapOf(
      LOBA_Config.STATUS_FILTER_WORDS,
      DEFAULT_FILTER_WORDS
    );
    String found = null;
    Integer longest = 0;
    for (String word : byWord.keySet()) {
      String said = LOBA_Pesquisa.plain(word);
      if (
        said != '' &&
        plain.contains(said) &&
        (said.length() > longest ||
        (said.length() == longest &&
        byWord.get(word) < found))
      ) {
        found = byWord.get(word);
        longest = said.length();
      }
    }
    if (found != null) {
      return found;
    }
    // The word the rep reads for a status (the error message invites it): «minuta» when Draft is called Minuta.
    for (String status : LOBA_QuoteStatus.path()) {
      String word = LOBA_Pesquisa.plain(LOBA_QuoteStatus.rotulo(status));
      if (word != '' && plain.contains(word)) {
        return status;
      }
    }
    return null;
  }

  @TestVisible
  private static Integer limitOf(Integer asked) {
    Integer max = Math.max(
      1,
      LOBA_Config.integerOf(LOBA_Config.LIST_MAX, MAX_LIMIT)
    );
    if (asked == null || asked < 1) {
      return Math.min(
        max,
        Math.max(
          1,
          LOBA_Config.integerOf(LOBA_Config.LIST_LIMIT, DEFAULT_LIMIT)
        )
      );
    }
    return Math.min(asked, max);
  }

  private static String text(
    List<Quote> listed,
    List<Quote> proposals,
    String status,
    Boolean team,
    Integer maxLines
  ) {
    String scope =
      (team ? ' da equipa' : '') +
      (status == '' ? '' : ' no estado ' + LOBA_QuoteStatus.rotulo(status));
    List<String> lines = new List<String>();
    if (listed.isEmpty()) {
      lines.add('Nenhuma proposta' + scope + '.');
    } else {
      lines.add(
        listed.size() +
          (listed.size() == 1 ? ' proposta' : ' propostas') +
          scope +
          ', por valor:'
      );
    }
    Decimal total = 0;
    for (Integer i = 0; i < listed.size(); i++) {
      total += listed[i].TotalPrice ?? 0;
      if (i < maxLines) {
        lines.add((i + 1) + '. ' + line(listed[i], team));
      }
    }
    if (listed.size() > maxLines) {
      lines.add('… e mais ' + (listed.size() - maxLines));
    }
    if (!proposals.isEmpty()) {
      lines.add(byStatus(proposals));
    }
    if (!listed.isEmpty()) {
      lines.add(
        'Valor total ' +
          LOBA_OpportunityContextFormatter.formatMoney(total) +
          ' (sem IVA; as versões substituídas não contam)'
      );
    }
    return String.join(lines, '\n');
  }

  /** E.g. "Proposta nº 00002252 · Cervejaria Ramiro · Projeto de cozinha · 2026-07 · estado Apresentada · 63 250 € · 07/10/2026". */
  private static String line(Quote proposal, Boolean team) {
    List<String> parts = new List<String>{
      'Proposta nº ' + proposal.QuoteNumber,
      proposal.Opportunity.Name
    };
    if (team && proposal.OwnerId != UserInfo.getUserId()) {
      parts.add(proposal.Owner.Name);
    }
    parts.add('estado ' + LOBA_QuoteStatus.rotulo(proposal.Status));
    parts.add(
      LOBA_OpportunityContextFormatter.formatMoney(proposal.TotalPrice ?? 0)
    );
    parts.add(
      LOBA_OpportunityContextFormatter.formatDate(
        proposal.LOBA_Data_Resposta__c ?? proposal.CreatedDate.date()
      )
    );
    return String.join(parts, SEP);
  }

  /** E.g. "Por estado: Apresentada 19 · 191 204 €; Aceite 29 · 198 446 €; Recusada 34 · 310 650 €". */
  private static String byStatus(List<Quote> proposals) {
    Map<String, Integer> counts = new Map<String, Integer>();
    Map<String, Decimal> totals = new Map<String, Decimal>();
    for (Quote proposal : proposals) {
      String status = proposal.Status;
      counts.put(status, (counts.get(status) ?? 0) + 1);
      totals.put(
        status,
        (totals.get(status) ?? 0) + (proposal.TotalPrice ?? 0)
      );
    }
    List<String> order = LOBA_QuoteStatus.path();
    for (String status : counts.keySet()) {
      if (!order.contains(status)) {
        order.add(status);
      }
    }
    List<String> parts = new List<String>();
    for (String status : order) {
      if (counts.containsKey(status)) {
        parts.add(
          LOBA_QuoteStatus.rotulo(status) +
            ' ' +
            counts.get(status) +
            SEP +
            LOBA_OpportunityContextFormatter.formatMoney(totals.get(status))
        );
      }
    }
    return 'Por estado: ' + String.join(parts, '; ');
  }

  /**
   * The proposals that count (no replaced versions), biggest first: one owner's, or every one the user can see when
   * ownerId is null (the team view).
   */
  private static List<Quote> selectProposals(Id ownerId) {
    String ownerFilter = ownerId == null ? '' : ' AND OwnerId = :ownerId';
    return (List<Quote>) Database.queryWithBinds(
      'SELECT Id, Name, QuoteNumber, Status, TotalPrice, CreatedDate, LOBA_Data_Resposta__c,' +
        ' OpportunityId, Opportunity.Name, OwnerId, Owner.Name' +
        ' FROM Quote WHERE LOBA_Substituida__c = FALSE' +
        ownerFilter +
        ' ORDER BY TotalPrice DESC NULLS LAST, CreatedDate DESC, QuoteNumber DESC LIMIT :maxRows',
      new Map<String, Object>{ 'ownerId' => ownerId, 'maxRows' => MAX_ROWS },
      AccessLevel.USER_MODE
    );
  }
}
