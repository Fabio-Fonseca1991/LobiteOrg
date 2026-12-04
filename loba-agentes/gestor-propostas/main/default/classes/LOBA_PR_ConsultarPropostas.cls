/**
 * Agent action "LOBA Listar propostas": the user's proposals (Quotes), all or of the statuses the rep names, biggest
 * first, with each status's count and total, so the agent never counts or adds up itself. Read-only, user mode.
 * Salesforce's standard Query Records finds no Quotes, which is why this exists.
 *
 * The status words are matched, without case or accents, against the org's own Quote.Status picklist (its labels and API
 * values), so nothing about the org's statuses is written in code: «em aprovação» finds In Review where the label is
 * «Em Aprovação», «aceites» finds Accepted. A word that fits no status (or two without saying which) gets an answer
 * that lists the org's statuses.
 *
 * Values: the proposal's TotalPrice (the total of its lines after discount, without taxes and shipping; GrandTotal adds
 * those and is shown by the single-proposal reading). Whose proposals: a rep's own; a user with the team permission
 * (LOBA_AC_Equipa) the ones he can see, each with its owner. Expired proposals (validity passed, client not yet answered)
 * are flagged, never hidden.
 */
public with sharing class LOBA_PR_ConsultarPropostas {
  private static final Integer DEFAULT_LIMIT = 10;
  private static final Integer MAX_LIMIT = 50;
  private static final Integer STEM = 5;
  private static final String SEP = ' · ';
  /** The words that mean "no status filter". */
  private static final Set<String> ALL_WORDS = new Set<String>{
    'todas',
    'todos',
    'tudo',
    'all',
    'propostas',
    'todas as propostas',
    'as propostas',
    'as minhas propostas',
    'minhas propostas'
  };

  /** A status of the org: its API value and its label. */
  public class Estado {
    public String valor;
    public String rotulo;

    public Estado(String valor, String rotulo) {
      this.valor = valor;
      this.rotulo = rotulo;
    }
  }

  /** What the rep asked. */
  public class Request {
    @InvocableVariable(
      label='Estado'
      description='Vazio para todas as propostas; ou o estado nas palavras do comercial (por exemplo «em aprovação», «aceites», «apresentadas», «recusadas», «rascunho»): são comparadas com os estados da organização'
    )
    public String estado;
    @InvocableVariable(
      label='Limite'
      description='Quantas propostas mostrar (10 por omissão, 50 no máximo)'
    )
    public Integer limite;
  }

  /** The list, or why there is none. */
  public class Response {
    @InvocableVariable(label='Sucesso')
    public Boolean sucesso;
    @InvocableVariable(label='Erro')
    public String erro;
    @InvocableVariable(
      label='Lista'
      description='Uma proposta por linha: número, oportunidade, cliente, estado, valor (total da proposta sem impostos), data e aviso de validade terminada; no fim, quantas e quanto por estado e o valor total'
    )
    public String lista;
    @InvocableVariable(
      label='Total'
      description='Quantas propostas a lista tem'
    )
    public Integer total;
    @InvocableVariable(
      label='Propostas'
      description='As primeiras propostas da lista (até 5), que o painel mostra como cartões para as abrir'
    )
    public List<Quote> registos;
  }

  /**
   * Lists the user's proposals.
   * @param requests Status and limit
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA Listar propostas'
    description='Lista as propostas (Quotes) do comercial, todas ou de um ou mais estados, da maior para a menor, com quantas são e quanto valem em cada estado. Só leitura.'
    category='LOBA'
  )
  public static List<Response> listar(List<Request> requests) {
    Boolean team = LOBA_AC_Equipa.seesTheTeam();
    List<Quote> proposals;
    String error;
    try {
      proposals = selectProposals(team ? null : UserInfo.getUserId());
    } catch (QueryException e) {
      error = 'Não foi possível ler as propostas: ' + e.getMessage();
    }
    List<Estado> statuses = orgStatuses();
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      responses.add(respond(request, proposals, error, statuses, team));
    }
    return responses;
  }

  private static Response respond(
    Request request,
    List<Quote> proposals,
    String error,
    List<Estado> statuses,
    Boolean team
  ) {
    Response response = new Response();
    response.sucesso = false;
    if (error != null) {
      response.erro = error;
      return response;
    }
    Set<String> wanted = statusesOf(request.estado, statuses);
    if (wanted == null) {
      response.erro = unknownStatus(statuses);
      return response;
    }
    List<Quote> listed = new List<Quote>();
    for (Quote proposal : proposals) {
      if (wanted.isEmpty() || wanted.contains(proposal.Status)) {
        listed.add(proposal);
      }
    }
    listed.sort(new ByValue());
    Integer maxLines = limitOf(request.limite);
    response.sucesso = true;
    response.total = listed.size();
    response.lista = text(
      listed,
      proposals,
      wanted,
      statuses,
      team,
      maxLines,
      LOBA_AC_DataHora.today()
    );
    response.registos = new List<Quote>();
    for (Quote proposal : listed) {
      if (
        response.registos.size() ==
        Math.min(maxLines, LOBA_AC_Cartoes.MAX_CARDS)
      ) {
        break;
      }
      response.registos.add(proposal);
    }
    return response;
  }

  // ─── Status words ────────────────────────────────────────────────────

  /**
   * The org's active Quote.Status values with their labels, in the picklist's order.
   * @return The statuses
   */
  public static List<Estado> orgStatuses() {
    List<Estado> statuses = new List<Estado>();
    for (
      Schema.PicklistEntry entry : Quote.Status.getDescribe()
        .getPicklistValues()
    ) {
      if (entry.isActive()) {
        statuses.add(new Estado(entry.getValue(), entry.getLabel()));
      }
    }
    return statuses;
  }

  /**
   * The statuses the rep's words name, matched without case or accents against the labels and API values.
   * @param text What the rep said; blank for all
   * @param statuses The org's statuses
   * @return The API values named (several when he names several); an empty set for all proposals; null when the words
   * fit no status, or fit two without saying which (stem match)
   */
  public static Set<String> statusesOf(String text, List<Estado> statuses) {
    String said = LOBA_AC_Pesquisa.plain(text).trim();
    if (said == '' || ALL_WORDS.contains(said)) {
      return new Set<String>();
    }
    // 1. Whole label or API value inside the words; a longer one swallows a shorter one inside it
    //    («não aprovada» swallows «aprovada»).
    Map<String, String> hits = new Map<String, String>();
    for (Estado status : statuses) {
      for (
        String candidate : new List<String>{
          LOBA_AC_Pesquisa.plain(status.rotulo),
          LOBA_AC_Pesquisa.plain(status.valor)
        }
      ) {
        if (candidate != '' && said.contains(candidate)) {
          String longest = hits.get(status.valor);
          if (longest == null || candidate.length() > longest.length()) {
            hits.put(status.valor, candidate);
          }
        }
      }
    }
    Set<String> named = new Set<String>();
    for (String value : hits.keySet()) {
      Boolean swallowed = false;
      for (String other : hits.keySet()) {
        if (
          other != value &&
          hits.get(other).length() > hits.get(value).length() &&
          hits.get(other).contains(hits.get(value))
        ) {
          swallowed = true;
        }
      }
      if (!swallowed) {
        named.add(value);
      }
    }
    if (!named.isEmpty()) {
      return named;
    }
    // 2. A word that starts like a label's word («aceites» for «Aceite» is step 1; «aprovar» for «Aprovação» is here).
    Set<String> byStem = new Set<String>();
    for (String word : said.split('[^a-z0-9]+')) {
      if (word.length() < STEM) {
        continue;
      }
      for (Estado status : statuses) {
        for (
          String labelWord : LOBA_AC_Pesquisa.plain(status.rotulo)
            .split('[^a-z0-9]+')
        ) {
          if (
            labelWord.length() >= STEM &&
            labelWord.left(STEM) == word.left(STEM)
          ) {
            byStem.add(status.valor);
          }
        }
      }
    }
    return byStem.size() == 1 ? byStem : null;
  }

  /** «Não conheço esse estado. Diz Rascunho, Em Aprovação ou Aceite, ou nenhum para todas.», with the org's labels. */
  @TestVisible
  private static String unknownStatus(List<Estado> statuses) {
    List<String> labels = new List<String>();
    for (Estado status : statuses) {
      labels.add(status.rotulo);
    }
    if (labels.isEmpty()) {
      return 'Não conheço esse estado. Pede todas as propostas, sem estado.';
    }
    String last = labels.remove(labels.size() - 1);
    return 'Não conheço esse estado. Diz ' +
      (labels.isEmpty() ? '' : String.join(labels, ', ') + ' ou ') +
      last +
      ', ou nenhum para todas.';
  }

  @TestVisible
  private static Integer limitOf(Integer asked) {
    return asked == null ||
      asked < 1
      ? DEFAULT_LIMIT
      : Math.min(asked, MAX_LIMIT);
  }

  // ─── Text ────────────────────────────────────────────────────────────

  /**
   * The answer in text. Public for the tests: it needs no org data.
   * @param listed The proposals asked for, biggest first
   * @param all Every proposal the user lists (for the per-status line)
   * @param wanted The statuses asked for; empty for all
   * @param statuses The org's statuses, in order
   * @param team True when the list is the team's
   * @param maxLines How many lines to show
   * @param today The reference day (for the validity flag)
   * @return The text
   */
  public static String text(
    List<Quote> listed,
    List<Quote> all,
    Set<String> wanted,
    List<Estado> statuses,
    Boolean team,
    Integer maxLines,
    Date today
  ) {
    List<String> asked = new List<String>();
    for (Estado status : statuses) {
      if (wanted.contains(status.valor)) {
        asked.add(status.rotulo);
      }
    }
    String scope =
      (team ? ' da equipa' : '') +
      (asked.isEmpty()
        ? ''
        : (asked.size() == 1 ? ' no estado ' : ' nos estados ') +
          String.join(asked, ' ou '));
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
    Integer expired = 0;
    for (Integer i = 0; i < listed.size(); i++) {
      total += listed[i].TotalPrice ?? 0;
      if (LOBA_PR_PropostaLeitura.expiredNote(listed[i], today) != null) {
        expired++;
      }
      if (i < maxLines) {
        lines.add((i + 1) + '. ' + line(listed[i], team, today));
      }
    }
    if (listed.size() > maxLines) {
      lines.add('… e mais ' + (listed.size() - maxLines));
    }
    if (!all.isEmpty()) {
      lines.add(byStatus(all, statuses));
    }
    if (!listed.isEmpty()) {
      lines.add(
        'Valor total ' +
          LOBA_AC_OpportunityContextFormatter.formatMoney(total) +
          ' (soma do total de cada proposta, sem impostos nem portes)' +
          (expired == 0
            ? ''
            : '. Com a validade terminada e o cliente sem responder: ' +
              expired)
      );
    }
    return String.join(lines, '\n');
  }

  /** E.g. "Proposta nº 00000017 · Transportes Norte … · Transportes Norte Interior · estado Em Aprovação · 216 000 € · criada a 05/10/2026". */
  private static String line(Quote proposal, Boolean team, Date today) {
    List<String> parts = new List<String>{
      'Proposta nº ' + proposal.QuoteNumber,
      proposal.Opportunity?.Name
    };
    String account = proposal.Opportunity?.Account?.Name;
    if (account != null && proposal.Opportunity?.Name != account) {
      parts.add(account);
    }
    if (team && proposal.OwnerId != UserInfo.getUserId()) {
      parts.add(proposal.Owner?.Name);
    }
    parts.add(
      'estado ' +
      (LOBA_AC_PicklistLabels.labelOf(Quote.Status, proposal.Status) ??
        'sem estado')
    );
    parts.add(
      LOBA_AC_OpportunityContextFormatter.formatMoney(proposal.TotalPrice ?? 0)
    );
    parts.add(
      'criada a ' +
      LOBA_AC_OpportunityContextFormatter.formatDate(
        createdDay(proposal.CreatedDate)
      )
    );
    String expired = LOBA_PR_PropostaLeitura.expiredNote(proposal, today);
    if (expired != null) {
      parts.add(expired);
    }
    List<String> shown = new List<String>();
    for (String part : parts) {
      if (String.isNotBlank(part)) {
        shown.add(part);
      }
    }
    return String.join(shown, SEP);
  }

  /** The day a proposal was created, in Lisbon like the neighbours' dates; null for none. */
  public static Date createdDay(Datetime created) {
    return created == null ? null : LOBA_AC_DataHora.localDay(created);
  }

  /** E.g. "Por estado: Em Aprovação 1 · 216 000 €; Apresentada 3 · 407 126 €; Aceite 8 · 1 662 000 €". */
  private static String byStatus(List<Quote> proposals, List<Estado> statuses) {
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
    List<Estado> order = new List<Estado>(statuses);
    for (String status : counts.keySet()) {
      Boolean known = false;
      for (Estado one : statuses) {
        known = known || one.valor == status;
      }
      if (!known) {
        order.add(new Estado(status, status));
      }
    }
    List<String> parts = new List<String>();
    for (Estado status : order) {
      if (counts.containsKey(status.valor)) {
        parts.add(
          status.rotulo +
            ' ' +
            counts.get(status.valor) +
            SEP +
            LOBA_AC_OpportunityContextFormatter.formatMoney(
              totals.get(status.valor)
            )
        );
      }
    }
    return 'Por estado: ' + String.join(parts, '; ');
  }

  // ─── Query ───────────────────────────────────────────────────────────

  /** The proposals the list works on: one owner's, or every one the user can see when ownerId is null. */
  private static List<Quote> selectProposals(Id ownerId) {
    return ownerId == null
      ? LOBA_PR_PropostaLeitura.selectQuotes(
          '',
          new Map<String, Object>(),
          false
        )
      : LOBA_PR_PropostaLeitura.selectQuotes(
          'OwnerId = :ownerId',
          new Map<String, Object>{ 'ownerId' => ownerId },
          false
        );
  }

  /** Biggest total first (a proposal without total last), then the newest. */
  private class ByValue implements Comparator<Quote> {
    public Integer compare(Quote first, Quote second) {
      Decimal a = first.TotalPrice;
      Decimal b = second.TotalPrice;
      if (a != b) {
        if (a == null) {
          return 1;
        }
        if (b == null) {
          return -1;
        }
        return a > b ? -1 : 1;
      }
      Datetime x = first.CreatedDate;
      Datetime y = second.CreatedDate;
      if (x == y || x == null || y == null) {
        return 0;
      }
      return x > y ? -1 : 1;
    }
  }
}
