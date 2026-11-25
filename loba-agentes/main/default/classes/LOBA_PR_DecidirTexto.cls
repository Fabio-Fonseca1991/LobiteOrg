/**
 * The texts of LOBA_PR_DecidirAprovacao: a line of the list of what waits for the user, the review that asks for his yes
 * (the proposal's summary, who sent it, the step, the decision and the comment) and the plain-words reason when the
 * platform refuses a decision. Split from the action to keep each class short; it writes nothing.
 */
public with sharing class LOBA_PR_DecidirTexto {
  private static final String SEP = ' · ';

  private LOBA_PR_DecidirTexto() {
    // Static methods only.
  }

  /** «Proposta nº 31, Frota (Cliente), 36 000 € · enviada por Rita a 12/11/2026 · passo «Direção»». */
  public static String lineOf(
    LOBA_PR_AprovacaoPlataforma.Item item,
    Quote proposal
  ) {
    List<String> parts = new List<String>{
      String.format(
        System.Label.LOBA_PR_Decidir_LinhaProposta,
        new List<String>{
          proposal.QuoteNumber,
          proposal.Opportunity?.Name,
          proposal.Opportunity?.Account?.Name,
          LOBA_AC_OpportunityContextFormatter.formatMoney(
            proposal.TotalPrice
          ) ?? System.Label.LOBA_PR_Resultado_SemValor
        }
      )
    };
    if (String.isNotBlank(item.enviadoPorNome)) {
      parts.add(
        String.format(
          System.Label.LOBA_PR_Decidir_EnviadaPor,
          new List<String>{ item.enviadoPorNome, dayOf(item.criado) }
        )
      );
    }
    if (String.isNotBlank(item.passo)) {
      parts.add(
        String.format(
          System.Label.LOBA_PR_Decidir_NoPasso,
          new List<String>{ item.passo }
        )
      );
    }
    return String.join(parts, SEP);
  }

  public static String dayOf(Datetime moment) {
    return moment == null
      ? System.Label.LOBA_PR_Resultado_SemData
      : LOBA_AC_OpportunityContextFormatter.formatDate(
          LOBA_AC_DataHora.lisbonDay(moment)
        );
  }

  /** The proposal's summary, who sent it, the step, the decision and the comment, and the line that asks for the yes. */
  public static String reviewText(
    Quote proposal,
    LOBA_PR_AprovacaoPlataforma.Item item,
    String decision,
    String comment
  ) {
    List<String> lines = new List<String>();
    LOBA_PR_VerProposta.Request read = new LOBA_PR_VerProposta.Request();
    read.proposta = proposal.Id;
    String summary = LOBA_PR_VerProposta.ler(
        new List<LOBA_PR_VerProposta.Request>{ read }
      )[0]
      .texto;
    if (String.isNotBlank(summary)) {
      lines.add(summary);
    }
    if (item.enviadoPorId == UserInfo.getUserId()) {
      lines.add(System.Label.LOBA_PR_Decidir_EnviadaPorTi);
    } else if (String.isNotBlank(item.enviadoPorNome)) {
      lines.add(
        String.format(
          System.Label.LOBA_PR_Decidir_EnviadaPorLinha,
          new List<String>{ item.enviadoPorNome, dayOf(item.criado) }
        )
      );
    }
    lines.add(
      String.isBlank(item.passo)
        ? System.Label.LOBA_PR_Decidir_PassoSemNome
        : String.format(
            System.Label.LOBA_PR_Decidir_PassoLinha,
            new List<String>{ item.passo }
          )
    );
    Boolean approve = decision == LOBA_PR_DecidirAprovacao.DECISION_APPROVE;
    lines.add(
      approve
        ? System.Label.LOBA_PR_Decidir_DecisaoAprovar
        : System.Label.LOBA_PR_Decidir_DecisaoRejeitar
    );
    lines.add(
      comment == null
        ? System.Label.LOBA_PR_Decidir_SemComentario
        : String.format(
            System.Label.LOBA_PR_Decidir_ComentarioLinha,
            new List<String>{ comment }
          )
    );
    lines.add(
      String.format(
        approve
          ? System.Label.LOBA_PR_Decidir_PedeOkAprovar
          : System.Label.LOBA_PR_Decidir_PedeOkRejeitar,
        new List<String>{ proposal.QuoteNumber }
      )
    );
    return String.join(lines, '\n');
  }

  /** What the platform's refusal of a decision means, in plain words. */
  public static String refusalOfPlatform(
    Quote proposal,
    LOBA_PR_AprovacaoPlataforma.Resultado result
  ) {
    String code = (result.codigo ?? '').toUpperCase();
    List<String> numbers = new List<String>{ proposal.QuoteNumber };
    if (code == 'INSUFFICIENT_ACCESS_ON_CROSS_REFERENCE_ENTITY') {
      return String.format(System.Label.LOBA_PR_Decidir_SemAcesso, numbers);
    }
    if (code == 'INVALID_CROSS_REFERENCE_KEY') {
      return String.format(System.Label.LOBA_PR_Decidir_JaDecidida, numbers);
    }
    return String.format(
      System.Label.LOBA_PR_Decidir_NaoGravada,
      new List<String>{
        proposal.QuoteNumber,
        LOBA_PR_Erros.fromText(code, result.mensagem, null)
      }
    );
  }
}
