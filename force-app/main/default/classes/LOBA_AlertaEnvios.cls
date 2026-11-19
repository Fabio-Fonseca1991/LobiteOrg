/** Shared, bulk dispatch for the ladder and reviewed recovery. No automatic retries or public invocable entry. */
public without sharing class LOBA_AlertaEnvios {
  public static final String EMAIL = 'Email';
  public static final String BELL = 'Notificacao';
  public static final String STATE = 'Estado';
  @TestVisible
  private static LOBA_AlertaTransport transport = new LOBA_AlertaTransport();
  @TestVisible
  private static List<Messaging.SingleEmailMessage> sentEmails = new List<Messaging.SingleEmailMessage>();

  public class Entrega {
    public Id alertaId;
    public String passo;
    public Id destinatarioId;
    public String canal;
    public Entrega(Id alertaId, String passo, Id destinatarioId, String canal) {
      this.alertaId = alertaId;
      this.passo = passo;
      this.destinatarioId = destinatarioId;
      this.canal = canal;
    }
    public String chave() {
      return String.valueOf(alertaId) +
        ':' +
        passo +
        ':' +
        destinatarioId +
        ':' +
        canal;
    }
    public String passoChave() {
      return String.valueOf(alertaId) + ':' + passo;
    }
  }
  public class Resultado {
    public Entrega entrega;
    public Boolean aceite = false;
    public StatusCode codigo;
    public Resultado(Entrega entrega, LOBA_AlertaTransport.Resultado outcome) {
      this.entrega = entrega;
      aceite = outcome?.aceite == true;
      codigo = aceite
        ? null
        : (outcome?.codigo ?? StatusCode.UNKNOWN_EXCEPTION);
    }
  }

  public static List<Resultado> enviar(
    List<Entrega> deliveries,
    Map<Id, LOBA_Alerta__c> alerts
  ) {
    List<Resultado> results = new List<Resultado>();
    List<Entrega> mailTargets = new List<Entrega>();
    List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
    Map<Id, List<Entrega>> bells = new Map<Id, List<Entrega>>();
    Set<String> seen = new Set<String>();
    for (Entrega delivery : deliveries) {
      if (!seen.add(delivery.chave()))
        continue;
      if (delivery.canal == EMAIL) {
        mailTargets.add(delivery);
        emails.add(email(alerts.get(delivery.alertaId), delivery));
      } else if (delivery.canal == BELL) {
        if (!bells.containsKey(delivery.alertaId))
          bells.put(delivery.alertaId, new List<Entrega>());
        bells.get(delivery.alertaId).add(delivery);
      }
    }
    if (!emails.isEmpty()) {
      sentEmails.addAll(emails);
      List<LOBA_AlertaTransport.Resultado> outcomes;
      try {
        outcomes = transport.emails(emails);
      } catch (Exception failure) {
        outcomes = new List<LOBA_AlertaTransport.Resultado>();
      }
      for (Integer i = 0; i < mailTargets.size(); i++)
        results.add(
          new Resultado(
            mailTargets[i],
            outcomes != null && i < outcomes.size() ? outcomes[i] : null
          )
        );
    }
    for (Id alertId : bells.keySet()) {
      Set<Id> recipients = new Set<Id>();
      for (Entrega delivery : bells.get(alertId))
        recipients.add(delivery.destinatarioId);
      LOBA_AlertaTransport.Resultado outcome;
      try {
        outcome = transport.notificar(alerts.get(alertId), recipients);
      } catch (Exception failure) {
        outcome = new LOBA_AlertaTransport.Resultado(
          false,
          StatusCode.UNKNOWN_EXCEPTION
        );
      }
      for (Entrega delivery : bells.get(alertId))
        results.add(new Resultado(delivery, outcome));
    }
    return results;
  }

  public static LOBA_FalhasTecnicas.Falha falha(
    Entrega delivery,
    StatusCode code
  ) {
    LOBA_FalhasTecnicas.Falha failure = new LOBA_FalhasTecnicas.Falha(
      delivery.canal == EMAIL
        ? LOBA_FalhasTecnicas.ALERTA_EMAIL
        : (delivery.canal == BELL
            ? LOBA_FalhasTecnicas.ALERTA_NOTIFICACAO
            : LOBA_FalhasTecnicas.ALERTA_ESTADO),
      delivery.alertaId,
      code
    );
    failure.passo = delivery.passo;
    failure.destinatarioId = delivery.destinatarioId;
    failure.canal = delivery.canal;
    return failure;
  }

  public static Boolean passoValido(String step) {
    return step == LOBA_AvancarAlerta.STEP_EMAIL ||
      step == LOBA_AvancarAlerta.STEP_ESCALATE;
  }
  public static Datetime stamp(LOBA_Alerta__c alert, String step) {
    return step == LOBA_AvancarAlerta.STEP_ESCALATE
      ? alert.LOBA_Escalado_Em__c
      : alert.LOBA_Email_Enviado_Em__c;
  }
  public static void stamp(
    LOBA_Alerta__c alert,
    String step,
    Datetime acceptedAt
  ) {
    if (step == LOBA_AvancarAlerta.STEP_ESCALATE)
      alert.LOBA_Escalado_Em__c = acceptedAt;
    else if (step == LOBA_AvancarAlerta.STEP_EMAIL)
      alert.LOBA_Email_Enviado_Em__c = acceptedAt;
  }
  public static Set<Id> destinatarios(
    LOBA_Alerta__c alert,
    String step,
    Set<Id> groupIds
  ) {
    if (step == LOBA_AvancarAlerta.STEP_EMAIL)
      return alert.LOBA_Comercial__r?.IsActive == true
        ? new Set<Id>{ alert.LOBA_Comercial__c }
        : new Set<Id>();
    if (step == LOBA_AvancarAlerta.STEP_ESCALATE)
      return alert.LOBA_Gestor__r?.IsActive == true
        ? new Set<Id>{ alert.LOBA_Gestor__c }
        : groupIds;
    return new Set<Id>();
  }
  public static Set<Id> grupo() {
    Set<Id> ids = new Set<Id>();
    for (GroupMember member : [
      SELECT UserOrGroupId
      FROM GroupMember
      WHERE Group.DeveloperName = :LOBA_AvancarAlerta.MANAGERS_GROUP
      WITH SYSTEM_MODE
    ])
      ids.add(member.UserOrGroupId);
    return new Map<Id, User>(
        [
          SELECT Id
          FROM User
          WHERE Id IN :ids AND IsActive = TRUE
          WITH SYSTEM_MODE
        ]
      )
      .keySet();
  }
  public static Map<Id, LOBA_Alerta__c> carregar(Set<Id> ids) {
    return new Map<Id, LOBA_Alerta__c>(
      [
        SELECT
          Id,
          CreatedDate,
          LOBA_Estado__c,
          LOBA_Oportunidade__c,
          LOBA_Oportunidade__r.Name,
          LOBA_Oportunidade__r.IsClosed,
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
        WHERE Id IN :ids
        WITH SYSTEM_MODE
        FOR UPDATE
      ]
    );
  }
  public static Boolean aberto(LOBA_Alerta__c alert) {
    return alert != null &&
      alert.LOBA_Estado__c == LOBA_RiskAlertCheck.STATE_OPEN &&
      alert.LOBA_Oportunidade__r.IsClosed != true;
  }

  private static Messaging.SingleEmailMessage email(
    LOBA_Alerta__c alert,
    Entrega delivery
  ) {
    String rep = alert.LOBA_Comercial__r?.Name ?? 'O comercial';
    Boolean escalation = delivery.passo == LOBA_AvancarAlerta.STEP_ESCALATE;
    Messaging.SingleEmailMessage message = new Messaging.SingleEmailMessage();
    message.setTargetObjectId(delivery.destinatarioId);
    message.setSaveAsActivity(false);
    message.setSubject(
      escalation
        ? 'ALERTA escalado: ' +
          rep +
          ' não tratou · ' +
          alert.LOBA_Oportunidade__r.Name
        : 'ALERTA: oportunidade em risco · ' + alert.LOBA_Oportunidade__r.Name
    );
    String reminder =
      (escalation
        ? rep + ' recebeu este alerta em '
        : 'Ainda não há nenhuma ação registada desde o alerta de ') +
      alert.CreatedDate.format('dd/MM/yyyy HH:mm', LOBA_Config.timeZoneId()) +
      '.\n';
    message.setPlainTextBody(
      alert.LOBA_Texto__c +
        '\n\n' +
        reminder +
        'Conta como tratado: registar uma chamada, reunião ou email, agendar o próximo passo, mudar a fase, corrigir a data de fecho, adicionar o decisor ou usar "Marcar como tratado".\n\nAbrir a oportunidade: ' +
        URL.getOrgDomainUrl().toExternalForm() +
        '/' +
        alert.LOBA_Oportunidade__c
    );
    return message;
  }
}
