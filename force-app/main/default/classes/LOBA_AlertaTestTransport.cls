/** Deterministic adapter used only in Apex tests; it never calls an outbound API. */
@IsTest
public class LOBA_AlertaTestTransport extends LOBA_AlertaTransport {
  public Boolean falharEmails = false;
  public Boolean falharNotificacoes = false;
  public Boolean lancarEmails = false;
  public Boolean lancarNotificacoes = false;
  public Set<Id> falharDestinatarios = new Set<Id>();
  public Integer emailCalls = 0;
  public Integer notificationCalls = 0;
  public Id apagarAlerta;
  public List<Id> emailTargets = new List<Id>();
  public List<Set<Id>> notificationTargets = new List<Set<Id>>();
  public class SimulatedFailureException extends Exception {
  }

  public override List<LOBA_AlertaTransport.Resultado> emails(
    List<Messaging.SingleEmailMessage> messages
  ) {
    emailCalls++;
    if (lancarEmails)
      throw new SimulatedFailureException('Simulated transport exception');
    if (apagarAlerta != null)
      delete as system new LOBA_Alerta__c(Id = apagarAlerta);
    List<LOBA_AlertaTransport.Resultado> results = new List<LOBA_AlertaTransport.Resultado>();
    for (Messaging.SingleEmailMessage message : messages) {
      Id target = message.getTargetObjectId();
      emailTargets.add(target);
      Boolean accepted = !falharEmails && !falharDestinatarios.contains(target);
      results.add(
        new LOBA_AlertaTransport.Resultado(
          accepted,
          accepted ? null : StatusCode.UNKNOWN_EXCEPTION
        )
      );
    }
    return results;
  }
  public override LOBA_AlertaTransport.Resultado notificar(
    LOBA_Alerta__c alert,
    Set<Id> recipients
  ) {
    notificationCalls++;
    notificationTargets.add(recipients.clone());
    if (lancarNotificacoes)
      throw new SimulatedFailureException('Simulated notification exception');
    return new LOBA_AlertaTransport.Resultado(
      !falharNotificacoes,
      falharNotificacoes ? StatusCode.UNKNOWN_EXCEPTION : null
    );
  }
}
