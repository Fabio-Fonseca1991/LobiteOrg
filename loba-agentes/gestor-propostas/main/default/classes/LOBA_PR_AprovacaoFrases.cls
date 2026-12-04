/**
 * The sentences of LOBA_PR_Aprovacao that explain what the platform answered, in plain pt-PT: why a submission was
 * refused (above all «no applicable approval process», which the platform answers both when the proposal is outside what
 * the approval takes and when the user may not send it), who a sent proposal waits for, and why a take-back was refused.
 * Split from the action to keep each class short; it reads records in user mode and writes nothing.
 */
public with sharing class LOBA_PR_AprovacaoFrases {
  private LOBA_PR_AprovacaoFrases() {
    // Static methods only.
  }

  /** What the platform's refusal of a submission means, in plain words. */
  public static String refusalOfSending(
    Quote proposal,
    LOBA_PR_AprovacaoPlataforma.Resultado result,
    LOBA_PR_Resultado.PropostaFoto seen
  ) {
    String code = (result.codigo ?? '').toUpperCase();
    List<String> numbers = new List<String>{ proposal.QuoteNumber };
    if (code == 'NO_APPLICABLE_PROCESS') {
      return noProcess(proposal, seen);
    }
    if (code == 'ALREADY_IN_PROCESS') {
      return String.format(
        System.Label.LOBA_PR_Aprovacao_JaEmAprovacao,
        numbers
      );
    }
    return String.format(
      System.Label.LOBA_PR_Aprovacao_NaoEnviada,
      new List<String>{
        proposal.QuoteNumber,
        LOBA_PR_Erros.fromText(code, result.mensagem, null)
      }
    );
  }

  /**
   * «No applicable process» means the proposal is outside what the approval takes, or the user may not send it: the
   * platform does not say which. Says both, names the owners when they are someone else, and adds what the org says is
   * missing.
   */
  public static String noProcess(
    Quote proposal,
    LOBA_PR_Resultado.PropostaFoto seen
  ) {
    List<String> parts = new List<String>{
      String.format(
        System.Label.LOBA_PR_Aprovacao_SemProcesso,
        new List<String>{ proposal.QuoteNumber }
      )
    };
    Id me = UserInfo.getUserId();
    Boolean quoteIsOther = proposal.OwnerId != me;
    LOBA_PR_NegocioAlvo.Alvo deal = LOBA_PR_NegocioAlvo.find(
      String.valueOf(proposal.OpportunityId),
      null
    );
    Id dealOwner = deal.negocio?.OwnerId;
    String dealOwnerName = deal.negocio?.Owner?.Name;
    Boolean dealIsOther = dealOwner != null && dealOwner != me;
    if (quoteIsOther && dealIsOther && proposal.OwnerId == dealOwner) {
      parts.add(
        String.format(
          System.Label.LOBA_PR_Aprovacao_PropostaENegocioDe,
          new List<String>{ dealOwnerName ?? proposal.Owner?.Name }
        )
      );
    } else {
      if (quoteIsOther && proposal.Owner?.Name != null) {
        parts.add(
          String.format(
            System.Label.LOBA_PR_Aprovacao_PropostaDe,
            new List<String>{ proposal.Owner.Name }
          )
        );
      }
      if (dealIsOther && dealOwnerName != null) {
        parts.add(
          String.format(
            System.Label.LOBA_PR_Aprovacao_NegocioDe,
            new List<String>{ dealOwnerName }
          )
        );
      }
    }
    if (seen != null && String.isNotBlank(seen.falta)) {
      parts.add(
        String.format(
          System.Label.LOBA_PR_Aprovacao_FaltaSegundoOrg,
          new List<String>{ seen.falta }
        )
      );
    }
    return String.join(parts, ' ');
  }

  /** «Enviei … Está à espera de X», or the one that says the sender is the approver, or the plain one. */
  public static String sentenceSent(
    Quote proposal,
    List<LOBA_PR_AprovacaoPlataforma.Item> items
  ) {
    List<String> numbers = new List<String>{ proposal.QuoteNumber };
    LOBA_PR_AprovacaoPlataforma.Item waiting = items.isEmpty()
      ? null
      : items[0];
    if (waiting == null) {
      waiting = pendingFromHistory(proposal.Id);
    }
    if (waiting == null || String.isBlank(waiting.atorNome)) {
      return String.format(System.Label.LOBA_PR_Aprovacao_Enviada, numbers);
    }
    return waiting.paraMim
      ? String.format(System.Label.LOBA_PR_Aprovacao_EnviadaParaTi, numbers)
      : String.format(
          System.Label.LOBA_PR_Aprovacao_EnviadaPara,
          new List<String>{ proposal.QuoteNumber, waiting.atorNome }
        );
  }

  /** Who the approval history says it waits for, when the work item itself could not be read; null when unknown. */
  private static LOBA_PR_AprovacaoPlataforma.Item pendingFromHistory(
    Id quoteId
  ) {
    try {
      return waitingIn(
        LOBA_PR_HistoricoAprovacao.processesOf(new Set<Id>{ quoteId })
          .get(quoteId)
      );
    } catch (Exception e) {
      return null;
    }
  }

  /**
   * The first pending step with a name of who decides in the latest process, as a work item without Id.
   * @param processes A proposal's approval processes, newest first; may be null
   * @return The pending step; null when none is pending or it names nobody
   */
  @TestVisible
  private static LOBA_PR_AprovacaoPlataforma.Item waitingIn(
    List<LOBA_PR_HistoricoAprovacao.Processo> processes
  ) {
    if (processes == null || processes.isEmpty()) {
      return null;
    }
    for (LOBA_PR_HistoricoAprovacao.Passo step : processes[0].passos) {
      if (step.pendente == true && String.isNotBlank(step.quem)) {
        LOBA_PR_AprovacaoPlataforma.Item item = new LOBA_PR_AprovacaoPlataforma.Item();
        item.atorNome = step.quem;
        item.passo = step.nome;
        return item;
      }
    }
    return null;
  }

  /** What the platform's refusal of a take-back means, in plain words. */
  public static String refusalOfRecall(
    Quote proposal,
    LOBA_PR_AprovacaoPlataforma.Item waiting,
    LOBA_PR_AprovacaoPlataforma.Resultado result
  ) {
    String code = (result.codigo ?? '').toUpperCase();
    if (code == 'INSUFFICIENT_ACCESS_ON_CROSS_REFERENCE_ENTITY') {
      return String.isBlank(waiting.enviadoPorNome)
        ? String.format(
            System.Label.LOBA_PR_Aprovacao_SoQuemEnviouSemNome,
            new List<String>{ proposal.QuoteNumber }
          )
        : String.format(
            System.Label.LOBA_PR_Aprovacao_SoQuemEnviou,
            new List<String>{ proposal.QuoteNumber, waiting.enviadoPorNome }
          );
    }
    if (code == 'INVALID_CROSS_REFERENCE_KEY') {
      return String.format(
        System.Label.LOBA_PR_Aprovacao_JaDecididaOuRetirada,
        new List<String>{ proposal.QuoteNumber }
      );
    }
    return String.format(
      System.Label.LOBA_PR_Aprovacao_NaoRetirada,
      new List<String>{
        proposal.QuoteNumber,
        LOBA_PR_Erros.fromText(code, result.mensagem, null)
      }
    );
  }
}
