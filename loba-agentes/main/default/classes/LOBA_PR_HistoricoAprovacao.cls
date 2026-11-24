/**
 * The approval history of a record, read from Salesforce's standard approval objects (ProcessInstance and its steps and
 * work items): the process's status (Pending, Approved, Rejected, Removed) and each step in order, with the step's
 * name, who acted, when and the comment. A proposal is read first; when it has no approval of its own, its opportunity's.
 *
 * A proposal is said approved ONLY when the process status is Approved: in a two-step approval (a commercial director,
 * then a CEO above a limit) the first step's approval leaves the process Pending, and the answer says which step is
 * waited on, by whom and since when. Never read the quote's own status for this: the org's statuses differ.
 *
 * Sharing and mode: with sharing and user mode, as the Lobite original (LOBA_ComentarioAprovacao): a rep reads the
 * approval history of the records he can see, with his own access, never more; the history of an approver's step is
 * visible to whoever sees the record. The text is built from a small DTO (Processo), so the wording is testable
 * without an approval process.
 */
public with sharing class LOBA_PR_HistoricoAprovacao {
  public static final String NO_HISTORY = 'Sem histórico de aprovação: esta proposta nunca foi submetida a aprovação.';
  /** The same as one line of a proposal's summary. */
  public static final String NO_HISTORY_LINE = 'Aprovação: sem histórico, esta proposta nunca foi submetida a aprovação.';
  private static final Integer MAX_PROCESSES = 5;
  /** How a process's status reads. */
  private static final Map<String, String> PROCESS_WORDS = new Map<String, String>{
    'Pending' => 'em aprovação',
    'Approved' => 'aprovada',
    'Rejected' => 'rejeitada',
    'Removed' => 'retirada (recolhida pelo comercial)'
  };
  /** How a step's status reads (past tense, for the person who acted). */
  private static final Map<String, String> STEP_WORDS = new Map<String, String>{
    'Started' => 'submetida',
    'Approved' => 'aprovado',
    'Rejected' => 'rejeitado',
    'Removed' => 'retirado',
    'Reassigned' => 'reatribuído',
    'NoResponse' => 'sem resposta'
  };

  /** One step of an approval: a decision taken, the submission, or the decision still waited on. */
  public class Passo implements Comparable {
    /** ProcessInstanceHistory.StepStatus: Started, Approved, Rejected, Removed, Reassigned, NoResponse or Pending. */
    public String estado;
    /** The step's name in the process (blank for the submission). */
    public String nome;
    /** Who acted, or who is asked to decide. */
    public String quem;
    public Datetime quando;
    public String comentario;
    public Boolean pendente = false;

    /** Oldest first; at the same second the submission, then the decisions, then what is still pending. */
    public Integer compareTo(Object other) {
      Passo that = (Passo) other;
      if (quando != that.quando) {
        // A step without a date goes first; otherwise the older one does.
        return quando == null || (that.quando != null && quando < that.quando)
          ? -1
          : 1;
      }
      return rank() - that.rank();
    }

    private Integer rank() {
      return estado == 'Started' ? 0 : (pendente ? 2 : 1);
    }
  }

  /** One approval process of a record. */
  public class Processo {
    /** ProcessInstance.Status. */
    public String estado;
    public Datetime iniciado;
    public Id alvo;
    public List<Passo> passos = new List<Passo>();
  }

  private LOBA_PR_HistoricoAprovacao() {
    // Static methods only.
  }

  /**
   * The approval processes of records, newest first.
   * @param recordIds The records (proposals, opportunities)
   * @return The processes by record (at most five each); a record without approval has none
   */
  public static Map<Id, List<Processo>> processesOf(Set<Id> recordIds) {
    Map<Id, List<Processo>> byRecord = new Map<Id, List<Processo>>();
    if (recordIds.isEmpty()) {
      return byRecord;
    }
    for (ProcessInstance instance : [
      SELECT
        Id,
        Status,
        CreatedDate,
        TargetObjectId,
        (
          SELECT
            StepStatus,
            Comments,
            Actor.Name,
            CreatedDate,
            ProcessNode.Name,
            IsPending
          FROM StepsAndWorkitems
        )
      FROM ProcessInstance
      WHERE TargetObjectId IN :recordIds
      WITH USER_MODE
      ORDER BY CreatedDate DESC
      LIMIT 200
    ]) {
      if (!byRecord.containsKey(instance.TargetObjectId)) {
        byRecord.put(instance.TargetObjectId, new List<Processo>());
      }
      List<Processo> own = byRecord.get(instance.TargetObjectId);
      if (own.size() < MAX_PROCESSES) {
        own.add(toProcesso(instance));
      }
    }
    return byRecord;
  }

  /**
   * The approval history of a proposal as text: the latest process with each step, then the earlier ones in a line each.
   * Falls back to the proposal's opportunity when the proposal has no approval of its own.
   * @param proposal A proposal read with OpportunityId and QuoteNumber
   * @return The history; NO_HISTORY when neither has one; a short note when it can't be read
   */
  public static String historyOfQuote(Quote proposal) {
    Map<Id, List<Processo>> found;
    try {
      found = processesOf(new Set<Id>{ proposal.Id, proposal.OpportunityId });
    } catch (QueryException e) {
      return 'Não foi possível ler o histórico de aprovação: ' + e.getMessage();
    }
    return historyText(
      found.get(proposal.Id),
      found.get(proposal.OpportunityId)
    );
  }

  /**
   * A one-line approval answer for a proposal, to sit in its summary.
   * @param proposal A proposal read with OpportunityId
   * @return The line; the history's note when there is none
   */
  public static String lineOfQuote(Quote proposal) {
    Map<Id, List<Processo>> found;
    try {
      found = processesOf(new Set<Id>{ proposal.Id, proposal.OpportunityId });
    } catch (QueryException e) {
      return 'Aprovação: não foi possível ler o histórico (' +
        e.getMessage() +
        ').';
    }
    return summaryText(
      found.get(proposal.Id),
      found.get(proposal.OpportunityId)
    );
  }

  /**
   * The full history from the proposal's processes, else the opportunity's.
   * @param ofQuote The proposal's processes, newest first; null or empty for none
   * @param ofDeal The opportunity's processes, newest first; null or empty for none
   * @return The text
   */
  public static String historyText(
    List<Processo> ofQuote,
    List<Processo> ofDeal
  ) {
    Boolean own = ofQuote != null && !ofQuote.isEmpty();
    List<Processo> processes = own ? ofQuote : ofDeal;
    if (processes == null || processes.isEmpty()) {
      return NO_HISTORY;
    }
    List<String> lines = new List<String>();
    if (!own) {
      lines.add(
        'A proposta não tem aprovação própria; a oportunidade tem esta:'
      );
    }
    lines.add(statusLine(processes[0]));
    for (Passo step : processes[0].passos) {
      lines.add('- ' + stepLine(step));
    }
    if (processes.size() > 1) {
      lines.add('Submissões anteriores (da mais recente):');
      for (Integer i = 1; i < processes.size(); i++) {
        lines.add(
          '- ' +
            date(processes[i].iniciado) +
            ': ' +
            (PROCESS_WORDS.get(processes[i].estado) ?? processes[i].estado)
        );
      }
    }
    return String.join(lines, '\n');
  }

  /**
   * The one-line answer from the proposal's processes, else the opportunity's.
   * @param ofQuote The proposal's processes, newest first; null or empty for none
   * @param ofDeal The opportunity's processes, newest first; null or empty for none
   * @return One line starting "Aprovação:"
   */
  public static String summaryText(
    List<Processo> ofQuote,
    List<Processo> ofDeal
  ) {
    Boolean own = ofQuote != null && !ofQuote.isEmpty();
    List<Processo> processes = own ? ofQuote : ofDeal;
    if (processes == null || processes.isEmpty()) {
      return NO_HISTORY_LINE;
    }
    Processo latest = processes[0];
    String prefix = own ? 'Aprovação: ' : 'Aprovação (da oportunidade): ';
    List<Passo> decided = new List<Passo>();
    Passo waiting;
    for (Passo step : latest.passos) {
      if (step.pendente == true) {
        waiting = waiting ?? step;
      } else if (step.estado != 'Started') {
        decided.add(step);
      }
    }
    Passo last = decided.isEmpty() ? null : decided[decided.size() - 1];
    if (latest.estado == 'Approved') {
      return prefix +
        'aprovada' +
        (last == null ? '.' : ' (' + decisionOf(last) + ').');
    }
    if (latest.estado == 'Pending') {
      return prefix +
        'em curso desde ' +
        date(latest.iniciado) +
        (waiting == null
          ? ''
          : ', à espera de ' +
            (waiting.quem ?? 'um aprovador') +
            (String.isBlank(waiting.nome)
              ? ''
              : ' no passo «' + waiting.nome + '»')) +
        (last == null ? '' : '; já decidido: ' + decisionOf(last)) +
        '. Ainda não está aprovada.';
    }
    String word = PROCESS_WORDS.get(latest.estado) ?? latest.estado;
    return prefix +
      word +
      (last == null ? '.' : ' (' + decisionOf(last) + ').') +
      ' Não está aprovada.';
  }

  // ─── Text ────────────────────────────────────────────────────────────

  /** "Em aprovação desde 05/10/2026: à espera de Ana Gestora no passo «Direção Comercial». Ainda não está aprovada." */
  private static String statusLine(Processo process) {
    String word = PROCESS_WORDS.get(process.estado) ?? process.estado;
    String line =
      'Estado da aprovação: ' +
      word +
      ' (submetida a ' +
      date(process.iniciado) +
      ').';
    for (Passo step : process.passos) {
      if (step.pendente == true) {
        line +=
          ' À espera de ' +
          (step.quem ?? 'um aprovador') +
          (String.isBlank(step.nome) ? '' : ' no passo «' + step.nome + '»') +
          ' desde ' +
          date(step.quando) +
          '.';
        break;
      }
    }
    return process.estado == 'Approved'
      ? line
      : line + ' A proposta não está aprovada.';
  }

  private static String stepLine(Passo step) {
    if (step.pendente == true) {
      return (String.isBlank(step.nome) ? 'Passo' : step.nome) +
        ': à espera de ' +
        (step.quem ?? 'um aprovador') +
        ' desde ' +
        date(step.quando);
    }
    String word = STEP_WORDS.get(step.estado) ?? step.estado;
    List<String> parts = new List<String>();
    if (step.estado == 'Started') {
      parts.add('Submetida por ' + (step.quem ?? 'alguém'));
    } else {
      parts.add(
        (String.isBlank(step.nome) ? 'Passo' : step.nome) +
          ': ' +
          word +
          ' por ' +
          (step.quem ?? 'alguém')
      );
    }
    parts.add(date(step.quando));
    String line = String.join(parts, ' a ');
    return String.isBlank(step.comentario)
      ? line + ', sem comentário'
      : line + ': «' + step.comentario + '»';
  }

  /** "aprovado por Fábio Fonseca a 08/10/2026: «pode seguir»". */
  private static String decisionOf(Passo step) {
    String word = STEP_WORDS.get(step.estado) ?? step.estado;
    return word +
      ' por ' +
      (step.quem ?? 'alguém') +
      ' a ' +
      date(step.quando) +
      (String.isBlank(step.comentario) ? '' : ': «' + step.comentario + '»');
  }

  private static String date(Datetime moment) {
    return moment == null
      ? 'data desconhecida'
      : LOBA_AC_OpportunityContextFormatter.formatDate(
          LOBA_AC_DataHora.lisbonDay(moment)
        );
  }

  private static Processo toProcesso(ProcessInstance instance) {
    Processo process = new Processo();
    process.estado = instance.Status;
    process.iniciado = instance.CreatedDate;
    process.alvo = instance.TargetObjectId;
    for (ProcessInstanceHistory row : instance.StepsAndWorkitems) {
      Passo step = new Passo();
      step.estado = row.StepStatus;
      step.nome = row.ProcessNode?.Name;
      step.quem = row.Actor?.Name;
      step.quando = row.CreatedDate;
      step.comentario = row.Comments;
      step.pendente = row.IsPending;
      process.passos.add(step);
    }
    process.passos.sort();
    return process;
  }
}
