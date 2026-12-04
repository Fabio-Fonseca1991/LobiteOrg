/**
 * The rules of LOBA_PR_EstadoProposta that are not the action itself: which step the user means (present, accept,
 * refuse), the status each step writes and the configuration key that lists the fields it may fill, and the refusals
 * that stand in the way of a step. Split from the action to keep each class under 500 lines. Read-only, in user mode;
 * no client's status or field is named here: the statuses come from LOBA_AC_Config's roles.
 *
 * The refusals, in order: the deal is closed (nothing is written on a closed deal); the proposal is already in the
 * status asked for; presenting a proposal that waits for an approval, or that the org says needs one (only while it
 * is still editable: after the approval the org's own status has moved on); accepting or refusing a proposal that has
 * not been presented, or that already has the client's answer.
 */
public with sharing class LOBA_PR_EstadoPropostaRegras {
  public static final String PRESENT = 'apresentar';
  public static final String ACCEPT = 'aceitar';
  public static final String REFUSE = 'recusar';

  /** A step the user can ask for. */
  public class Passo {
    /** One of PRESENT, ACCEPT, REFUSE. */
    public String codigo;
    /** The Quote.Status API value the step writes (the org's, by its role). */
    public String estadoAlvo;
    /** The configuration key listing the fields the step may fill; null for none. */
    public String chaveCampos;
  }

  private LOBA_PR_EstadoPropostaRegras() {
    // Static methods only.
  }

  /**
   * The step the user's word means, without case or accents.
   * @param said «apresentar», «aceitar», «recusar» (or «apresentada», «aceite», «recusada»)
   * @return The step with its target status; null when the word is none of them
   */
  public static Passo passoDe(String said) {
    String word = LOBA_AC_Pesquisa.plain(said).trim();
    Passo step = new Passo();
    if (word == PRESENT || word == 'apresentada') {
      step.codigo = PRESENT;
      step.estadoAlvo = LOBA_AC_Config.get(
        LOBA_AC_Config.QUOTE_STATUS_PRESENTED
      );
    } else if (word == ACCEPT || word == 'aceite' || word == 'aceitada') {
      step.codigo = ACCEPT;
      step.estadoAlvo = LOBA_AC_Config.get(
        LOBA_AC_Config.QUOTE_STATUS_ACCEPTED
      );
      step.chaveCampos = LOBA_AC_Config.QUOTE_FIELDS_AFTER_PRESENTING;
    } else if (word == REFUSE || word == 'recusada') {
      step.codigo = REFUSE;
      step.estadoAlvo = LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_DENIED);
      step.chaveCampos = LOBA_AC_Config.QUOTE_REFUSAL_FIELDS;
    } else {
      return null;
    }
    return step;
  }

  /**
   * Why a step cannot be taken on a proposal, in pt-PT.
   * @param step The step
   * @param proposal The proposal read with its deal (LOBA_PR_PropostaLeitura)
   * @param seen The proposal as the picture of its deal saw it (the org's «needs approval» answer); may be null
   * @param items The proposal's pending approval work items (the first names who it waits for)
   * @return The reason; null when the step may be taken
   */
  public static String recusa(
    Passo step,
    Quote proposal,
    LOBA_PR_Resultado.PropostaFoto seen,
    List<LOBA_PR_AprovacaoPlataforma.Item> items
  ) {
    if (proposal.Opportunity?.IsClosed == true) {
      return String.format(
        System.Label.LOBA_PR_Geral_NegocioFechado,
        new List<String>{
          proposal.Opportunity.Name,
          LOBA_AC_PicklistLabels.labelOf(
            Opportunity.StageName,
            proposal.Opportunity.StageName
          )
        }
      );
    }
    List<String> numbers = new List<String>{ proposal.QuoteNumber };
    String status = LOBA_AC_PicklistLabels.labelOf(
      Quote.Status,
      proposal.Status
    );
    if (proposal.Status == step.estadoAlvo) {
      return String.format(
        System.Label.LOBA_PR_EstadoProposta_JaNoEstado,
        new List<String>{ proposal.QuoteNumber, status }
      );
    }
    return step.codigo == PRESENT
      ? presentRefusal(proposal, seen, items)
      : answerRefusal(proposal, status);
  }

  /** The labels of the fields a step's key lists that exist and the user can update, in the key's order. */
  public static List<String> rotulosDosCampos(String configKey) {
    List<String> labels = new List<String>();
    if (configKey == null) {
      return labels;
    }
    Map<String, Schema.SObjectField> fields = Schema.SObjectType.Quote.fields.getMap();
    for (String name : LOBA_AC_Config.getLongList(configKey)) {
      Schema.SObjectField token = fields.get(name);
      if (token != null && token.getDescribe().isUpdateable()) {
        labels.add(token.getDescribe().getLabel());
      }
    }
    return labels;
  }

  /**
   * The preview, in order: the proposal, the change, what the org says is missing, the fields, the hint, the ask.
   * @param step The step
   * @param proposal The proposal read with its deal
   * @param seen The proposal as the deal's picture saw it
   * @param fields The fields read from the user's words
   * @param fieldsAsked What the user said about fields; blank when nothing
   * @return The preview text
   */
  public static String previsao(
    Passo step,
    Quote proposal,
    LOBA_PR_Resultado.PropostaFoto seen,
    LOBA_PR_CamposEscrita.Result fields,
    String fieldsAsked
  ) {
    List<String> text = new List<String>{
      String.format(
        System.Label.LOBA_PR_EstadoProposta_PrevProposta,
        new List<String>{
          proposal.QuoteNumber,
          proposal.Opportunity?.Name ?? '',
          proposal.Opportunity?.Account?.Name ?? '',
          LOBA_AC_OpportunityContextFormatter.formatMoney(
            proposal.TotalPrice
          ) ?? System.Label.LOBA_PR_Resultado_SemValor
        }
      )
    };
    if (proposal.ExpirationDate != null) {
      text.add(
        String.format(
          System.Label.LOBA_PR_EstadoProposta_PrevValidade,
          new List<String>{
            LOBA_AC_OpportunityContextFormatter.formatDate(
              proposal.ExpirationDate
            )
          }
        )
      );
    }
    text.add(
      String.format(
        System.Label.LOBA_PR_EstadoProposta_PrevPassa,
        new List<String>{
          LOBA_AC_PicklistLabels.labelOf(Quote.Status, proposal.Status),
          LOBA_AC_PicklistLabels.labelOf(Quote.Status, step.estadoAlvo)
        }
      )
    );
    if (step.codigo == PRESENT && String.isNotBlank(seen?.falta)) {
      text.add(
        String.format(
          System.Label.LOBA_PR_EstadoProposta_PrevFalta,
          new List<String>{ seen.falta }
        )
      );
    }
    text.addAll(fields.lines);
    if (step.codigo == REFUSE && String.isBlank(fieldsAsked)) {
      List<String> labels = rotulosDosCampos(step.chaveCampos);
      if (!labels.isEmpty()) {
        text.add(
          String.format(
            System.Label.LOBA_PR_EstadoProposta_PrevCamposRecusa,
            new List<String>{ String.join(labels, ', ') }
          )
        );
      }
    }
    text.add(askOk(step.codigo));
    return String.join(text, '\n');
  }

  private static String askOk(String step) {
    return step == PRESENT
      ? System.Label.LOBA_PR_EstadoProposta_PrevOkApresentar
      : step == ACCEPT
          ? System.Label.LOBA_PR_EstadoProposta_PrevOkAceitar
          : System.Label.LOBA_PR_EstadoProposta_PrevOkRecusar;
  }

  // ─── Presenting ──────────────────────────────────────────────────────

  private static String presentRefusal(
    Quote proposal,
    LOBA_PR_Resultado.PropostaFoto seen,
    List<LOBA_PR_AprovacaoPlataforma.Item> items
  ) {
    if (
      !items.isEmpty() ||
      proposal.Status ==
      LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_IN_REVIEW)
    ) {
      String who = items.isEmpty() ? null : items[0].atorNome;
      return String.isBlank(who)
        ? String.format(
            System.Label.LOBA_PR_EstadoProposta_EmAprovacao,
            new List<String>{ proposal.QuoteNumber }
          )
        : String.format(
            System.Label.LOBA_PR_EstadoProposta_EmAprovacaoPara,
            new List<String>{ proposal.QuoteNumber, who }
          );
    }
    if (
      seen?.precisaAprovacao == true &&
      LOBA_AC_Config.editableStatuses().contains(proposal.Status)
    ) {
      return String.format(
        System.Label.LOBA_PR_EstadoProposta_PrecisaAprovacao,
        new List<String>{ proposal.QuoteNumber }
      );
    }
    return null;
  }

  // ─── The client's answer ─────────────────────────────────────────────

  private static String answerRefusal(Quote proposal, String status) {
    String presented = LOBA_AC_Config.get(
      LOBA_AC_Config.QUOTE_STATUS_PRESENTED
    );
    if (proposal.Status == presented) {
      return null;
    }
    Boolean answered =
      proposal.Status ==
      LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_ACCEPTED) ||
      proposal.Status == LOBA_AC_Config.get(LOBA_AC_Config.QUOTE_STATUS_DENIED);
    return answered
      ? String.format(
          System.Label.LOBA_PR_EstadoProposta_JaRespondida,
          new List<String>{ proposal.QuoteNumber, status }
        )
      : String.format(
          System.Label.LOBA_PR_EstadoProposta_NaoApresentada,
          new List<String>{
            proposal.QuoteNumber,
            status,
            LOBA_AC_PicklistLabels.labelOf(Quote.Status, presented)
          }
        );
  }
}
