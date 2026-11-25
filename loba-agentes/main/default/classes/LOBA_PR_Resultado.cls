/**
 * What the org's own automation did after a save, read back so the agent can say it. A client's rules, flows and Apex
 * react to a save (other proposals turn refused, totals and a validity date appear, the deal's lines are rebuilt, assets
 * get reserved, a factory order is created), and the product does not own any of that. So every write takes a picture
 * of the deal and what hangs from it before it saves (fotografar), saves, takes a picture after, and reports the
 * differences in short pt-PT sentences (relatar, or relatarDepois for the common case).
 *
 * A picture is read in user mode by LOBA_PR_ResultadoFoto, in at most four queries, and is tolerant: what the user cannot
 * read is remembered as not visible (the *Visivel flags) and reported once, never thrown. Nothing here names a client's
 * field: the optional proposal fields (needs approval, what is missing), the line-to-asset lookup and the asset state
 * come from LOBA_AC_Config, and the stages and statuses are shown with the org's own labels.
 *
 * @example
 * LOBA_PR_Resultado.Foto antes = LOBA_PR_Resultado.fotografar(dealId);
 * // ... the save ...
 * List<String> sentences = LOBA_PR_Resultado.relatarDepois(antes, dealId, quoteId);
 */
public with sharing class LOBA_PR_Resultado {
  private static final String SEM_ATIVO = '\u0001sem-ativo';
  private static final String COM_ATIVO = '\u0001com-ativo';
  private static final String SEM_ESTADO = '\u0001sem-estado';

  /** One proposal of the deal as a picture saw it. */
  public class PropostaFoto {
    /** The quote's Id. */
    public Id id;
    /** Quote.QuoteNumber. */
    public String numero;
    /** Quote.Name. */
    public String nome;
    /** Quote.Status, the API value. */
    public String estado;
    /** Quote.TotalPrice. */
    public Decimal total;
    /** Quote.ExpirationDate. */
    public Date validade;
    /** Quote.LineItemCount. */
    public Integer linhas;
    /** Quote.SystemModstamp, for the token of a preview. */
    public Datetime carimbo;
    /** The org's «needs approval» field (LOBA_AC_Config.QUOTE_NEEDS_APPROVAL_FIELD) as a yes or no; false when none. */
    public Boolean precisaAprovacao = false;
    /** The org's «what is missing» text (LOBA_AC_Config.QUOTE_MISSING_FIELD); null when none or blank. */
    public String falta;
  }

  /** One line of the deal and the asset on it (null when none). */
  public class AtivoLinha {
    /** The OpportunityLineItem's Id. */
    public Id linhaId;
    /** The Asset's Id; null for a line without one. */
    public Id ativoId;
    /** The Asset's name. */
    public String ativoNome;
    /** The Asset's state, the API value of LOBA_AC_Config.ASSET_STATE_FIELD; null when none. */
    public String estado;
  }

  /** One order of the deal. */
  public class EncomendaFoto {
    /** The Order's Id. */
    public Id id;
    /** Order.OrderNumber. */
    public String numero;
    /** Order.Status, the API value. */
    public String estado;
  }

  /** A picture of a deal and what hangs from it. Each *Visivel flag says whether that part could be read. */
  public class Foto {
    /** The deal. */
    public Id negocioId;
    /** The deal could be read. */
    public Boolean negocioVisivel = false;
    /** Opportunity.StageName, the API value. */
    public String etapa;
    /** The deal's value (LOBA_AC_Config.value). */
    public Decimal valor;
    /** Opportunity.CloseDate. */
    public Date fecho;
    /** Opportunity.IsClosed. */
    public Boolean fechado = false;
    /** Opportunity.SystemModstamp, for the token of a preview. */
    public Datetime negocioCarimbo;
    /** The proposals could be read. */
    public Boolean propostasVisiveis = false;
    /** The deal's proposals, oldest first. */
    public List<PropostaFoto> propostas = new List<PropostaFoto>();
    /** The deal's lines could be read. */
    public Boolean linhasVisiveis = false;
    /** How many lines the deal has. */
    public Integer linhasNumero = 0;
    /** The quantity on the lines, by product. */
    public Map<Id, Decimal> quantidades = new Map<Id, Decimal>();
    /** The org keeps an asset on the deal's line (LOBA_AC_Config.LINE_ASSET_FIELD) and it was read. */
    public Boolean ativosLidos = false;
    /** The Asset field that holds the state (LOBA_AC_Config.ASSET_STATE_FIELD), when usable; null otherwise. */
    public String estadoCampo;
    /** One entry per line when ativosLidos. */
    public List<AtivoLinha> ativos = new List<AtivoLinha>();
    /** The deal's orders could be read (the org has an Order link to deals and the user can read it). */
    public Boolean encomendasVisiveis = false;
    /** The deal's orders, oldest first. */
    public List<EncomendaFoto> encomendas = new List<EncomendaFoto>();
  }

  private LOBA_PR_Resultado() {
    // Static methods only.
  }

  /**
   * The picture of a deal and what hangs from it, read in user mode (at most four queries: the deal, its proposals, its
   * lines, its orders). Never throws: what cannot be read is flagged.
   * @param dealId The deal; null gives a picture where nothing could be read
   * @return The picture
   */
  public static Foto fotografar(Id dealId) {
    return LOBA_PR_ResultadoFoto.take(dealId);
  }

  /**
   * The sentences of what changed between two pictures, in this order, each only when it applies: the proposal named
   * (as it is now), the other proposals whose status changed, the deal's stage, value and close date, its lines, the
   * assets on the lines by state, new orders; and one sentence for each part the user could not read in the picture
   * after. Nothing changed: an empty list. A part that could not be read before is not compared.
   * @param antes The picture before the save
   * @param depois The picture after the save
   * @param propostaId The proposal the save was about; null for a save on the deal only
   * @return The sentences
   */
  public static List<String> relatar(Foto antes, Foto depois, Id propostaId) {
    List<String> sentences = new List<String>();
    if (antes == null || depois == null) {
      return sentences;
    }
    reportProposals(antes, depois, propostaId, sentences);
    reportDeal(antes, depois, sentences);
    reportLines(antes, depois, sentences);
    reportOrders(antes, depois, sentences);
    return sentences;
  }

  /**
   * The common case of a save: takes the picture after and gives the report of what changed since the one before.
   * @param antes The picture taken before the save
   * @param dealId The deal
   * @param propostaId The proposal the save was about; null for a save on the deal only
   * @return As relatar
   */
  public static List<String> relatarDepois(
    Foto antes,
    Id dealId,
    Id propostaId
  ) {
    return relatar(antes, fotografar(dealId), propostaId);
  }

  /**
   * The stamp of a proposal in a picture, for the token of a preview.
   * @param foto A picture
   * @param quoteId The quote
   * @return Its SystemModstamp; null when the picture does not hold it
   */
  public static Datetime carimboProposta(Foto foto, Id quoteId) {
    return proposalIn(foto, quoteId)?.carimbo;
  }

  /**
   * The stamp of the deal in a picture, for the token of a preview.
   * @param foto A picture
   * @return The deal's SystemModstamp; null when the picture does not hold it
   */
  public static Datetime carimboNegocio(Foto foto) {
    return foto?.negocioCarimbo;
  }

  // ─── Proposals ───────────────────────────────────────────────────────

  private static void reportProposals(
    Foto antes,
    Foto depois,
    Id propostaId,
    List<String> sentences
  ) {
    if (!depois.propostasVisiveis) {
      sentences.add(System.Label.LOBA_PR_Resultado_NaoVisivelPropostas);
      return;
    }
    PropostaFoto named = proposalIn(depois, propostaId);
    if (named != null) {
      describeProposal(named, sentences);
    }
    if (!antes.propostasVisiveis) {
      return;
    }
    for (PropostaFoto now : depois.propostas) {
      PropostaFoto before = proposalIn(antes, now.id);
      if (
        before != null &&
        now.id != propostaId &&
        before.estado != now.estado
      ) {
        sentences.add(
          String.format(
            System.Label.LOBA_PR_Resultado_PropostaPassouA,
            new List<String>{
              now.numero,
              LOBA_AC_PicklistLabels.labelOf(Quote.Status, now.estado)
            }
          )
        );
      }
    }
  }

  /** The proposal as it is now: status and total, validity, and what the org says about approval and what is missing. */
  private static void describeProposal(
    PropostaFoto proposal,
    List<String> sentences
  ) {
    String status = LOBA_AC_PicklistLabels.labelOf(
      Quote.Status,
      proposal.estado
    );
    Boolean hasTotal =
      proposal.total != null &&
      !(proposal.total == 0 &&
      (proposal.linhas ?? 0) == 0);
    sentences.add(
      hasTotal
        ? String.format(
            System.Label.LOBA_PR_Resultado_PropostaAgora,
            new List<String>{
              proposal.numero,
              status,
              LOBA_AC_OpportunityContextFormatter.formatMoney(proposal.total)
            }
          )
        : String.format(
            System.Label.LOBA_PR_Resultado_PropostaAgoraSemTotal,
            new List<String>{ proposal.numero, status }
          )
    );
    if (proposal.validade != null) {
      sentences.add(
        String.format(
          System.Label.LOBA_PR_Resultado_Validade,
          new List<String>{
            proposal.numero,
            LOBA_AC_OpportunityContextFormatter.formatDate(proposal.validade)
          }
        )
      );
    }
    // «Needs approval» is only news while the proposal can still change: once it is in approval, presented or
    // answered, the org's field is still true and the sentence would contradict «foi aprovada».
    if (
      proposal.precisaAprovacao == true &&
      LOBA_AC_Config.editableStatuses().contains(proposal.estado)
    ) {
      sentences.add(
        String.format(
          System.Label.LOBA_PR_Resultado_PrecisaAprovacao,
          new List<String>{ proposal.numero }
        )
      );
    }
    if (String.isNotBlank(proposal.falta)) {
      sentences.add(
        String.format(
          System.Label.LOBA_PR_Resultado_Falta,
          new List<String>{ proposal.numero, proposal.falta }
        )
      );
    }
  }

  private static PropostaFoto proposalIn(Foto foto, Id quoteId) {
    if (foto == null || quoteId == null) {
      return null;
    }
    for (PropostaFoto proposal : foto.propostas) {
      if (proposal.id == quoteId) {
        return proposal;
      }
    }
    return null;
  }

  // ─── The deal ────────────────────────────────────────────────────────

  private static void reportDeal(
    Foto antes,
    Foto depois,
    List<String> sentences
  ) {
    if (!depois.negocioVisivel) {
      sentences.add(System.Label.LOBA_PR_Resultado_NaoVisivelNegocio);
      return;
    }
    if (!antes.negocioVisivel) {
      return;
    }
    if (antes.etapa != depois.etapa) {
      sentences.add(
        String.format(
          System.Label.LOBA_PR_Resultado_EtapaPassou,
          new List<String>{
            LOBA_AC_PicklistLabels.labelOf(Opportunity.StageName, antes.etapa),
            LOBA_AC_PicklistLabels.labelOf(Opportunity.StageName, depois.etapa)
          }
        )
      );
    }
    if (antes.valor != depois.valor) {
      sentences.add(
        String.format(
          System.Label.LOBA_PR_Resultado_ValorPassou,
          new List<String>{ money(antes.valor), money(depois.valor) }
        )
      );
    }
    if (antes.fecho != depois.fecho) {
      sentences.add(
        String.format(
          System.Label.LOBA_PR_Resultado_FechoPassou,
          new List<String>{ day(antes.fecho), day(depois.fecho) }
        )
      );
    }
  }

  private static String money(Decimal value) {
    return LOBA_AC_OpportunityContextFormatter.formatMoney(value) ??
      System.Label.LOBA_PR_Resultado_SemValor;
  }

  private static String day(Date value) {
    return LOBA_AC_OpportunityContextFormatter.formatDate(value) ??
      System.Label.LOBA_PR_Resultado_SemData;
  }

  // ─── Lines and assets ────────────────────────────────────────────────

  private static void reportLines(
    Foto antes,
    Foto depois,
    List<String> sentences
  ) {
    if (!depois.linhasVisiveis) {
      sentences.add(System.Label.LOBA_PR_Resultado_NaoVisivelLinhas);
      return;
    }
    if (antes.linhasVisiveis && antes.linhasNumero != depois.linhasNumero) {
      sentences.add(
        String.format(
          System.Label.LOBA_PR_Resultado_LinhasPassaram,
          new List<String>{
            String.valueOf(antes.linhasNumero),
            String.valueOf(depois.linhasNumero)
          }
        )
      );
    }
    if (
      antes.ativosLidos &&
      depois.ativosLidos &&
      !depois.ativos.isEmpty() &&
      assetSignature(antes) != assetSignature(depois)
    ) {
      sentences.add(
        String.format(
          System.Label.LOBA_PR_Resultado_Ativos,
          new List<String>{ String.join(assetCounts(depois), ', ') }
        )
      );
    }
  }

  /** The assets and their states with no regard to which line holds them, so a rebuilt line is not a change. */
  private static String assetSignature(Foto foto) {
    List<String> parts = new List<String>();
    for (AtivoLinha line : foto.ativos) {
      parts.add(line.ativoId + '|' + line.estado);
    }
    parts.sort();
    return String.join(parts, ';');
  }

  /** «3 Reservado» per state, the biggest group first; lines without an asset or a state after the named states. */
  private static List<String> assetCounts(Foto foto) {
    Map<String, Integer> counts = new Map<String, Integer>();
    for (AtivoLinha line : foto.ativos) {
      String key = line.ativoId == null
        ? SEM_ATIVO
        : foto.estadoCampo == null
            ? COM_ATIVO
            : String.isBlank(line.estado) ? SEM_ESTADO : line.estado;
      counts.put(key, (counts.get(key) ?? 0) + 1);
    }
    Schema.SObjectField stateField = foto.estadoCampo == null
      ? null
      : Schema.SObjectType.Asset.fields.getMap().get(foto.estadoCampo);
    List<String> sortKeys = new List<String>();
    Map<String, String> textByKey = new Map<String, String>();
    for (String key : counts.keySet()) {
      String count = String.valueOf(counts.get(key));
      Boolean special = key.startsWith('\u0001');
      String text = key == SEM_ATIVO
        ? String.format(
            System.Label.LOBA_PR_Resultado_SemAtivo,
            new List<String>{ count }
          )
        : key == COM_ATIVO
            ? String.format(
                System.Label.LOBA_PR_Resultado_ComAtivo,
                new List<String>{ count }
              )
            : key == SEM_ESTADO
                ? String.format(
                    System.Label.LOBA_PR_Resultado_SemEstado,
                    new List<String>{ count }
                  )
                : String.format(
                    System.Label.LOBA_PR_Resultado_ContagemEstado,
                    new List<String>{
                      count,
                      stateField == null
                        ? key
                        : LOBA_AC_PicklistLabels.labelOf(stateField, key)
                    }
                  );
      String sortKey =
        String.valueOf(1000000 - counts.get(key)) +
        (special ? '1' : '0') +
        text;
      sortKeys.add(sortKey);
      textByKey.put(sortKey, text);
    }
    sortKeys.sort();
    List<String> texts = new List<String>();
    for (String sortKey : sortKeys) {
      texts.add(textByKey.get(sortKey));
    }
    return texts;
  }

  // ─── Orders ──────────────────────────────────────────────────────────

  private static void reportOrders(
    Foto antes,
    Foto depois,
    List<String> sentences
  ) {
    Set<String> before = new Set<String>();
    for (EncomendaFoto order : antes.encomendas) {
      before.add(order.numero);
    }
    for (EncomendaFoto order : depois.encomendas) {
      if (before.contains(order.numero)) {
        continue;
      }
      sentences.add(
        String.isBlank(order.estado)
          ? String.format(
              System.Label.LOBA_PR_Resultado_EncomendaSemEstado,
              new List<String>{ order.numero }
            )
          : String.format(
              System.Label.LOBA_PR_Resultado_Encomenda,
              new List<String>{
                order.numero,
                LOBA_PR_ResultadoFoto.orderStateLabel(order.estado)
              }
            )
      );
    }
  }
}
