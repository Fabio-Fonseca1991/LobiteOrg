/**
 * Alert ladder. A step completes when at least one planned email or notification is accepted by Salesforce.
 * Remaining failures stay recoverable individually. Acceptance never proves mailbox delivery or reading.
 * Alert rows are locked before dispatch; no automatic retry and no timestamp for an entirely failed attempt.
 */
public with sharing class LOBA_AvancarAlerta {
  public static final String STEP_EMAIL = 'Email';
  public static final String STEP_ESCALATE = 'Escalar';
  public static final String RESULT_SENT = 'Enviado';
  public static final String RESULT_TREATED = 'Tratado';
  public static final String RESULT_CLOSED = 'Encerrado';
  public static final String RESULT_ALREADY_SENT = 'Ja enviado';
  public static final String RESULT_FAILED = 'Falhou';
  public static final String RESULT_STATE_PENDING = 'Estado pendente de recuperação';
  public static final String MANAGERS_GROUP = 'LOBA_Gestores';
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
  public class Response {
    @InvocableVariable(
      label='Resultado'
      description='Enviado significa pelo menos um aviso aceite pela API; pode haver falhas pendentes.'
    )
    public String resultado;
  }
  @InvocableMethod(
    label='LOBA Avançar alerta'
    description='Email ao comercial ou escalada ao gestor. Conclui após pelo menos um aviso aceite; regista falhas para recuperação manual.'
    category='LOBA'
  )
  public static List<Response> avancar(List<Request> requests) {
    if (requests == null)
      return new List<Response>();
    Set<Id> ids = new Set<Id>();
    for (Request request : requests)
      if (request != null && request.alertaId != null)
        ids.add(request.alertaId);
    Map<Id, LOBA_Alerta__c> alerts = LOBA_AlertaEnvios.carregar(ids);
    LOBA_RiskAlertCheck.markTreated(alerts.values());
    alerts = LOBA_AlertaEnvios.carregar(ids);
    Set<String> pendingStates = new Set<String>();
    List<LOBA_Falha_Tecnica__c> previousFailures = [
      SELECT
        Id,
        LOBA_Operacao__c,
        LOBA_Registo_Id__c,
        LOBA_Passo__c,
        LOBA_Destinatario_Id__c,
        LOBA_Canal__c
      FROM LOBA_Falha_Tecnica__c
      WHERE LOBA_Registo_Id__c IN :ids AND LOBA_Estado__c = 'Aberta'
      WITH SYSTEM_MODE
      FOR UPDATE
    ];
    for (LOBA_Falha_Tecnica__c failure : previousFailures) {
      if (failure.LOBA_Operacao__c == LOBA_FalhasTecnicas.ALERTA_ESTADO)
        pendingStates.add(
          failure.LOBA_Registo_Id__c + ':' + failure.LOBA_Passo__c
        );
    }
    Set<Id> groupIds = LOBA_AlertaEnvios.grupo();
    Map<String, String> outcomes = new Map<String, String>();
    List<LOBA_AlertaEnvios.Entrega> deliveries = new List<LOBA_AlertaEnvios.Entrega>();
    List<LOBA_FalhasTecnicas.Falha> failures = new List<LOBA_FalhasTecnicas.Falha>();
    for (Request request : requests) {
      String key = chave(request);
      if (outcomes.containsKey(key))
        continue;
      LOBA_Alerta__c alert = request == null
        ? null
        : alerts.get(request.alertaId);
      String immediate = initial(request, alert, pendingStates);
      outcomes.put(key, immediate ?? RESULT_FAILED);
      if (immediate != null)
        continue;
      Set<Id> recipients = LOBA_AlertaEnvios.destinatarios(
        alert,
        request.passo,
        groupIds
      );
      if (recipients.isEmpty())
        failures.add(
          LOBA_AlertaEnvios.falha(
            new LOBA_AlertaEnvios.Entrega(
              alert.Id,
              request.passo,
              null,
              LOBA_AlertaEnvios.EMAIL
            ),
            StatusCode.INVALID_CROSS_REFERENCE_KEY
          )
        );
      for (Id recipient : recipients) {
        deliveries.add(
          new LOBA_AlertaEnvios.Entrega(
            alert.Id,
            request.passo,
            recipient,
            LOBA_AlertaEnvios.EMAIL
          )
        );
        if (request.passo == STEP_ESCALATE)
          deliveries.add(
            new LOBA_AlertaEnvios.Entrega(
              alert.Id,
              request.passo,
              recipient,
              LOBA_AlertaEnvios.BELL
            )
          );
      }
    }
    Map<String, LOBA_AlertaEnvios.Entrega> acceptedSteps = new Map<String, LOBA_AlertaEnvios.Entrega>();
    Set<String> acceptedChannels = new Set<String>();
    for (
      LOBA_AlertaEnvios.Resultado result : LOBA_AlertaEnvios.enviar(
        deliveries,
        alerts
      )
    ) {
      if (result.aceite) {
        acceptedSteps.put(result.entrega.passoChave(), result.entrega);
        acceptedChannels.add(result.entrega.chave());
      } else
        failures.add(LOBA_AlertaEnvios.falha(result.entrega, result.codigo));
    }
    Map<Id, LOBA_Alerta__c> updates = new Map<Id, LOBA_Alerta__c>();
    Datetime acceptedAt = Datetime.now();
    for (LOBA_AlertaEnvios.Entrega delivery : acceptedSteps.values()) {
      if (!updates.containsKey(delivery.alertaId))
        updates.put(
          delivery.alertaId,
          new LOBA_Alerta__c(Id = delivery.alertaId)
        );
      LOBA_AlertaEnvios.stamp(
        updates.get(delivery.alertaId),
        delivery.passo,
        acceptedAt
      );
    }
    List<LOBA_Alerta__c> stamped = updates.values();
    List<Database.SaveResult> saved = Database.update(
      stamped,
      false,
      AccessLevel.SYSTEM_MODE
    );
    for (Integer i = 0; i < stamped.size(); i++) {
      for (String step : new List<String>{ STEP_EMAIL, STEP_ESCALATE }) {
        String key = String.valueOf(stamped[i].Id) + ':' + step;
        if (!acceptedSteps.containsKey(key))
          continue;
        outcomes.put(
          key,
          saved[i].isSuccess() ? RESULT_SENT : RESULT_STATE_PENDING
        );
        if (!saved[i].isSuccess()) {
          LOBA_FalhasTecnicas.Falha failure = LOBA_AlertaEnvios.falha(
            new LOBA_AlertaEnvios.Entrega(
              stamped[i].Id,
              step,
              null,
              LOBA_AlertaEnvios.STATE
            ),
            saved[i].getErrors()[0].getStatusCode()
          );
          failure.aceiteEm = acceptedAt;
          failures.add(failure);
        }
      }
    }
    // A later normal attempt can succeed after an entirely failed one. Close only the exact channels accepted
    // now, so an administrator cannot replay an old diagnostic for an already accepted recipient/channel.
    List<LOBA_Falha_Tecnica__c> resolved = new List<LOBA_Falha_Tecnica__c>();
    for (LOBA_Falha_Tecnica__c previous : previousFailures) {
      String key =
        previous.LOBA_Registo_Id__c +
        ':' +
        previous.LOBA_Passo__c +
        ':' +
        previous.LOBA_Destinatario_Id__c +
        ':' +
        previous.LOBA_Canal__c;
      if (acceptedChannels.contains(key))
        resolved.add(
          new LOBA_Falha_Tecnica__c(
            Id = previous.Id,
            LOBA_Estado__c = 'Resolvida',
            LOBA_Resolvida_Em__c = acceptedAt
          )
        );
    }
    Database.update(resolved, AccessLevel.SYSTEM_MODE);
    LOBA_FalhasTecnicas.registar(failures);
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      Response response = new Response();
      response.resultado = outcomes.get(chave(request));
      responses.add(response);
    }
    return responses;
  }
  private static String initial(
    Request request,
    LOBA_Alerta__c alert,
    Set<String> pendingStates
  ) {
    if (
      request == null ||
      request.alertaId == null ||
      !LOBA_AlertaEnvios.passoValido(request.passo)
    )
      return RESULT_FAILED;
    if (
      alert == null ||
      alert.LOBA_Estado__c == LOBA_RiskAlertCheck.STATE_CLOSED ||
      alert.LOBA_Oportunidade__r.IsClosed
    )
      return RESULT_CLOSED;
    if (alert.LOBA_Estado__c == LOBA_RiskAlertCheck.STATE_TREATED)
      return RESULT_TREATED;
    if (LOBA_AlertaEnvios.stamp(alert, request.passo) != null)
      return RESULT_ALREADY_SENT;
    if (pendingStates.contains(chave(request)))
      return RESULT_STATE_PENDING;
    return null;
  }
  private static String chave(Request request) {
    return request == null
      ? 'null'
      : String.valueOf(request.alertaId) + ':' + request.passo;
  }
}
