/**
 * The manager's decision reaches the rep (Passo 7, 2026-11-23, Fábio): when a quote in approval is approved or
 * rejected, its owner gets a bell notification that opens the quote. Until then nothing told him: he had to ask the
 * Quotation Manager or open the quote, and the agent's offer to «avisar» was a promise nothing kept.
 * - In Review → Approved: approved.
 * - In Review → Draft by someone who is not the quote's owner: rejected. Only the submitter recalls
 *   (LOBA_SubmeterAprovacao); his manager rejects.
 * - In Review → Draft by the owner: he recalled it himself, no bell.
 * Called by LOBA_QuoteHandler after update: the approval process's field updates run the Quote trigger. A bell that
 * cannot be sent never blocks the decision; the quote and its approval history still show it.
 */
public with sharing class LOBA_DecisaoAprovacao {
  public static final String APROVADA = 'APROVADA';
  public static final String REJEITADA = 'REJEITADA';
  private static final String NOTIFICATION_TYPE = 'LOBA_Proposta_Decisao';

  /** One bell: who gets it, about which quote and what it says. */
  public class Aviso {
    public Id destinatario;
    public Id propostaId;
    public String decisao;
    public String titulo;
    public String corpo;
  }

  /** The bells decided in this transaction, in order: a test cannot read sent notifications. */
  @TestVisible
  private static List<Aviso> avisos = new List<Aviso>();
  /**
   * Quote and decision already told in this transaction: when the trigger runs again after a field update, the
   * platform hands it the values from before the first save, and the same decision would ring twice.
   */
  private static Set<String> told = new Set<String>();

  /**
   * What the manager decided, from the change of status and who made it.
   * @param antes The quote before the save (null when there is none)
   * @param depois The quote after the save
   * @param quemAlterou The user whose save this is
   * @return APROVADA, REJEITADA, or null when the change is not a decision of the manager
   */
  public static String decisao(Quote antes, Quote depois, Id quemAlterou) {
    if (antes == null || antes.Status != LOBA_QuoteStatus.IN_REVIEW) {
      return null;
    }
    if (depois.Status == LOBA_QuoteStatus.APPROVED) {
      return APROVADA;
    }
    if (
      depois.Status == LOBA_QuoteStatus.DRAFT &&
      depois.OwnerId != quemAlterou
    ) {
      return REJEITADA;
    }
    return null;
  }

  /**
   * Rings the owner of each quote the manager has just decided.
   * @param news Trigger.new
   * @param olds Trigger.oldMap
   */
  public static void avisar(List<Quote> news, Map<Id, Quote> olds) {
    List<Aviso> decided = new List<Aviso>();
    for (Quote q : news) {
      String decision = decisao(olds.get(q.Id), q, UserInfo.getUserId());
      if (decision != null && told.add(String.valueOf(q.Id) + decision)) {
        decided.add(bellFor(q, decision));
      }
    }
    if (decided.isEmpty()) {
      return;
    }
    avisos.addAll(decided);
    enviar(decided);
  }

  /** Not «aviso»: Apex names ignore case, and the class is Aviso. */
  private static Aviso bellFor(Quote q, String decision) {
    Aviso bell = new Aviso();
    bell.destinatario = q.OwnerId;
    bell.propostaId = q.Id;
    bell.decisao = decision;
    if (decision == APROVADA) {
      bell.titulo = 'Proposta nº ' + q.QuoteNumber + ' aprovada';
      bell.corpo =
        UserInfo.getName() +
        ' aprovou a proposta «' +
        q.Name +
        '». Já a podes apresentar ao cliente.';
    } else {
      bell.titulo = 'Proposta nº ' + q.QuoteNumber + ' rejeitada';
      bell.corpo =
        UserInfo.getName() +
        ' rejeitou a proposta «' +
        q.Name +
        '»: voltou a Rascunho. Vê o comentário no histórico de aprovação ou pergunta ao Quotation Manager.';
    }
    return bell;
  }

  private static void enviar(List<Aviso> bells) {
    try {
      Id type = [
        SELECT Id
        FROM CustomNotificationType
        WHERE DeveloperName = :NOTIFICATION_TYPE
        WITH SYSTEM_MODE
        LIMIT 1
      ]
      .Id;
      for (Aviso bell : bells) {
        Messaging.CustomNotification notification = new Messaging.CustomNotification();
        notification.setNotificationTypeId(type);
        notification.setTitle(bell.titulo);
        notification.setBody(bell.corpo);
        notification.setTargetId(bell.propostaId);
        notification.send(new Set<String>{ bell.destinatario });
      }
    } catch (Exception e) {
      // The decision stands whether or not the bell rings (as the PDF bell of LOBA_GerarPdf).
      System.debug(
        LoggingLevel.WARN,
        'LOBA aprovação: notificação não enviada: ' + e.getTypeName()
      );
    }
  }
}
