/**
 * "LOBA Avançar alerta": one step of the risk alert ladder (roadmap Fase 2.3), called by the Flow
 * LOBA_Escada_Alertas at LOBA_Email_Em__c (step Email) and LOBA_Escalar_Em__c (step Escalar).
 * It first checks whether the rep treated the alert (LOBA_RiskAlertCheck); if the alert is still Por tratar:
 * - Email: "ALERTA" email to the rep;
 * - Escalar: bell notification and email to the rep's manager, or to the LOBA Gestores group without one.
 *
 * The Flow's scheduled paths run as the Automated Process user, which has no object permissions, so this
 * class reads and writes in system mode; it only touches the alerts it is given.
 */
public with sharing class LOBA_AvancarAlerta {
  /** Steps. */
  public static final String STEP_EMAIL = 'Email';
  public static final String STEP_ESCALATE = 'Escalar';
  /** Results. */
  public static final String RESULT_SENT = 'Enviado';
  public static final String RESULT_TREATED = 'Tratado';
  public static final String RESULT_CLOSED = 'Encerrado';
  public static final String RESULT_ALREADY_SENT = 'Ja enviado';
  /** Developer name of the group escalated to when the rep has no manager. */
  public static final String MANAGERS_GROUP = 'LOBA_Gestores';

  private static final String LISBON = 'Europe/Lisbon';
  private static final String TREATED_HINT =
    'Conta como tratado: registar uma chamada, reunião ou email, agendar o próximo passo, mudar a fase, ' +
    'corrigir a data de fecho, adicionar o decisor ou usar "Marcar como tratado".';

  /** Emails built in this transaction, for tests. */
  @TestVisible
  private static List<Messaging.SingleEmailMessage> sentEmails = new List<Messaging.SingleEmailMessage>();

  /**
   * One alert and the step to run.
   */
  public class Request {
    @InvocableVariable(label='Alerta' required=true)
    public Id alertaId;
    @InvocableVariable(
      label='Passo'
      description='Email ou Escalar'
      required=true
    )
    public String passo;
  }

  /**
   * What the step did.
   */
  public class Response {
    @InvocableVariable(
      label='Resultado'
      description='Enviado, Tratado, Encerrado ou Ja enviado'
    )
    public String resultado;
  }

  /**
   * Runs one ladder step per request.
   * @param requests Alerts and steps
   * @return One response per request, in the same order
   */
  @InvocableMethod(
    label='LOBA Avançar alerta'
    description='Passo da escada de alertas de risco: email ao comercial ou escalar ao gestor, se o alerta ainda não foi tratado.'
    category='LOBA'
  )
  public static List<Response> avancar(List<Request> requests) {
    Set<Id> alertIds = new Set<Id>();
    for (Request request : requests) {
      alertIds.add(request.alertaId);
    }
    LOBA_RiskAlertCheck.markTreated(load(alertIds).values());
    Map<Id, LOBA_Alerta__c> alerts = load(alertIds);

    List<LOBA_Alerta__c> stamped = new List<LOBA_Alerta__c>();
    List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      LOBA_Alerta__c alert = alerts.get(request.alertaId);
      Response response = new Response();
      response.resultado = run(request.passo, alert, emails, stamped);
      responses.add(response);
    }
    send(emails);
    update as system stamped;
    return responses;
  }

  private static String run(
    String step,
    LOBA_Alerta__c alert,
    List<Messaging.SingleEmailMessage> emails,
    List<LOBA_Alerta__c> stamped
  ) {
    if (
      alert == null ||
      alert.LOBA_Estado__c == LOBA_RiskAlertCheck.STATE_CLOSED
    ) {
      return RESULT_CLOSED;
    }
    if (alert.LOBA_Estado__c == LOBA_RiskAlertCheck.STATE_TREATED) {
      return RESULT_TREATED;
    }
    if (step == STEP_ESCALATE) {
      if (alert.LOBA_Escalado_Em__c != null) {
        return RESULT_ALREADY_SENT;
      }
      escalate(alert, emails);
      stamped.add(
        new LOBA_Alerta__c(Id = alert.Id, LOBA_Escalado_Em__c = Datetime.now())
      );
      return RESULT_SENT;
    }
    if (alert.LOBA_Email_Enviado_Em__c != null) {
      return RESULT_ALREADY_SENT;
    }
    if (alert.LOBA_Comercial__r?.IsActive == true) {
      emails.add(
        email(
          alert.LOBA_Comercial__c,
          'ALERTA: oportunidade em risco · ' + alert.LOBA_Oportunidade__r.Name,
          alert.LOBA_Texto__c +
            '\n\nAinda não há nenhuma ação registada desde o alerta de ' +
            when(alert.CreatedDate) +
            '.\n' +
            TREATED_HINT +
            '\n\n' +
            link(alert)
        )
      );
    }
    stamped.add(
      new LOBA_Alerta__c(
        Id = alert.Id,
        LOBA_Email_Enviado_Em__c = Datetime.now()
      )
    );
    return RESULT_SENT;
  }

  private static void escalate(
    LOBA_Alerta__c alert,
    List<Messaging.SingleEmailMessage> emails
  ) {
    Set<Id> recipients = alert.LOBA_Gestor__r?.IsActive == true
      ? new Set<Id>{ alert.LOBA_Gestor__c }
      : groupMembers();
    String rep = alert.LOBA_Comercial__r?.Name ?? 'O comercial';
    String opportunity = alert.LOBA_Oportunidade__r.Name;
    for (Id recipient : recipients) {
      emails.add(
        email(
          recipient,
          'ALERTA escalado: ' + rep + ' não tratou · ' + opportunity,
          rep +
            ' recebeu este alerta em ' +
            when(alert.CreatedDate) +
            ' e ainda não há nenhuma ação registada.\n\n' +
            alert.LOBA_Texto__c +
            '\n\n' +
            link(alert)
        )
      );
    }
    if (recipients.isEmpty()) {
      return;
    }
    try {
      Messaging.CustomNotification notification = new Messaging.CustomNotification();
      notification.setNotificationTypeId(
        LOBA_RiskAlertService.notificationTypeId()
      );
      notification.setTitle(
        ('Alerta escalado: ' +
          rep +
          ' não tratou')
          .abbreviate(LOBA_RiskAlertText.MAX_TITLE)
      );
      notification.setBody(
        (opportunity +
          '\n' +
          alert.LOBA_Motivos__c)
          .abbreviate(LOBA_RiskAlertText.MAX_BODY)
      );
      notification.setTargetId(alert.LOBA_Oportunidade__c);
      Set<String> recipientIds = new Set<String>();
      for (Id recipient : recipients) {
        recipientIds.add(recipient);
      }
      notification.send(recipientIds);
    } catch (Exception e) {
      System.debug(
        LoggingLevel.WARN,
        'LOBA alerta: escalada sem notificação ' +
          alert.Id +
          ': ' +
          e.getMessage()
      );
    }
  }

  /** Active users in the LOBA Gestores group. */
  private static Set<Id> groupMembers() {
    Set<Id> memberIds = new Set<Id>();
    for (GroupMember member : [
      SELECT UserOrGroupId
      FROM GroupMember
      WHERE Group.DeveloperName = :MANAGERS_GROUP
      WITH SYSTEM_MODE
    ]) {
      memberIds.add(member.UserOrGroupId);
    }
    return new Map<Id, User>(
        [
          SELECT Id
          FROM User
          WHERE Id IN :memberIds AND IsActive = TRUE
          WITH SYSTEM_MODE
        ]
      )
      .keySet();
  }

  private static Messaging.SingleEmailMessage email(
    Id userId,
    String subject,
    String body
  ) {
    Messaging.SingleEmailMessage message = new Messaging.SingleEmailMessage();
    message.setTargetObjectId(userId);
    message.setSaveAsActivity(false);
    message.setSubject(subject);
    message.setPlainTextBody(body);
    return message;
  }

  /** Sends what it can; a failure (e.g. email deliverability off) doesn't stop the ladder. */
  private static void send(List<Messaging.SingleEmailMessage> emails) {
    sentEmails.addAll(emails);
    if (emails.isEmpty()) {
      return;
    }
    try {
      Messaging.sendEmail(emails, false);
    } catch (Exception e) {
      System.debug(
        LoggingLevel.WARN,
        'LOBA alerta: emails não enviados: ' + e.getMessage()
      );
    }
  }

  private static String when(Datetime moment) {
    return moment.format('dd/MM/yyyy HH:mm', LISBON);
  }

  private static String link(LOBA_Alerta__c alert) {
    return 'Abrir a oportunidade: ' +
      URL.getOrgDomainUrl().toExternalForm() +
      '/' +
      alert.LOBA_Oportunidade__c;
  }

  private static Map<Id, LOBA_Alerta__c> load(Set<Id> alertIds) {
    return new Map<Id, LOBA_Alerta__c>(
      [
        SELECT
          Id,
          CreatedDate,
          LOBA_Estado__c,
          LOBA_Oportunidade__c,
          LOBA_Oportunidade__r.Name,
          LOBA_Fase_No_Alerta__c,
          LOBA_Fecho_No_Alerta__c,
          LOBA_Texto__c,
          LOBA_Motivos__c,
          LOBA_Comercial__c,
          LOBA_Comercial__r.Name,
          LOBA_Comercial__r.IsActive,
          LOBA_Gestor__c,
          LOBA_Gestor__r.IsActive,
          LOBA_Email_Enviado_Em__c,
          LOBA_Escalado_Em__c
        FROM LOBA_Alerta__c
        WHERE Id IN :alertIds
        WITH SYSTEM_MODE
      ]
    );
  }
}
