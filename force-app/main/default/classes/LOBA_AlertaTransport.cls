/** Platform adapter. Acceptance means the API accepted a request, never proof of delivery or reading. */
public inherited sharing virtual class LOBA_AlertaTransport {
  public class Resultado {
    public Boolean aceite;
    public StatusCode codigo;
    public Resultado(Boolean aceite, StatusCode codigo) {
      this.aceite = aceite;
      this.codigo = codigo;
    }
  }

  /** One result per message; batches prevent an excessively large sendEmail payload. */
  public virtual List<Resultado> emails(
    List<Messaging.SingleEmailMessage> messages
  ) {
    List<Resultado> results = new List<Resultado>();
    for (Integer offset = 0; offset < messages.size(); offset += 100) {
      List<Messaging.SingleEmailMessage> chunk = new List<Messaging.SingleEmailMessage>();
      for (Integer i = offset; i < Math.min(offset + 100, messages.size()); i++)
        chunk.add(messages[i]);
      try {
        for (
          Messaging.SendEmailResult sent : Messaging.sendEmail(chunk, false)
        ) {
          results.add(
            new Resultado(
              sent.isSuccess(),
              sent.isSuccess() || sent.getErrors().isEmpty()
                ? null
                : sent.getErrors()[0].getStatusCode()
            )
          );
        }
      } catch (Exception failure) {
        for (Integer i = 0; i < chunk.size(); i++)
          results.add(new Resultado(false, StatusCode.UNKNOWN_EXCEPTION));
      }
    }
    return results;
  }

  /** CustomNotification has a group-level result: no exception is API acceptance of that call. */
  public virtual Resultado notificar(LOBA_Alerta__c alert, Set<Id> recipients) {
    try {
      Messaging.CustomNotification notification = new Messaging.CustomNotification();
      notification.setNotificationTypeId(
        LOBA_RiskAlertService.notificationTypeId()
      );
      notification.setTitle(
        ('Alerta escalado: ' +
          (alert.LOBA_Comercial__r?.Name ?? 'O comercial') +
          ' não tratou')
          .abbreviate(LOBA_RiskAlertText.MAX_TITLE)
      );
      notification.setBody(
        (alert.LOBA_Oportunidade__r.Name +
          '\n' +
          alert.LOBA_Motivos__c)
          .abbreviate(LOBA_RiskAlertText.MAX_BODY)
      );
      notification.setTargetId(alert.LOBA_Oportunidade__c);
      Set<String> ids = new Set<String>();
      for (Id recipient : recipients)
        ids.add(String.valueOf(recipient));
      notification.send(ids);
      return new Resultado(true, null);
    } catch (Exception failure) {
      return new Resultado(false, StatusCode.UNKNOWN_EXCEPTION);
    }
  }
}
