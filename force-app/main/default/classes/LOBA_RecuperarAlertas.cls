/**
 * Administrator-triggered recovery of individual failed channels. No automatic retry or agent/Flow exposure.
 * A resolved diagnostic is never replayed; accepted channels from a partial attempt were never failures.
 * Pending stamp failures are repaired without sending. If both dispatch and diagnostic storage fail, exactly-once
 * delivery is not guaranteed; the administrator must investigate before initiating a new ladder attempt.
 */
public without sharing class LOBA_RecuperarAlertas {
  public class RecoveryException extends Exception {
  }
  public class Resultado {
    public Id falhaId;
    public Boolean resolvida = false;
    public String mensagem;
  }

  public static List<Resultado> recuperar(List<Id> failureIds) {
    if (!FeatureManagement.checkPermission('LOBA_Gerir_Falhas_Tecnicas'))
      throw new RecoveryException(
        'Sem autorização para recuperar falhas técnicas LOBA.'
      );
    Set<Id> ids = new Set<Id>(failureIds == null ? new List<Id>() : failureIds);
    ids.remove(null);
    if (ids.size() > 20)
      throw new RecoveryException(
        'Seleciona no máximo 20 falhas por recuperação.'
      );
    // Discover targets without locking diagnostics. Every dispatch entry point locks alerts first, then
    // diagnostics, so two administrators recovering different failures of one alert cannot invert locks.
    List<LOBA_Falha_Tecnica__c> initialFailures = [
      SELECT
        Id,
        LOBA_Operacao__c,
        LOBA_Registo_Id__c,
        LOBA_Passo__c,
        LOBA_Destinatario_Id__c,
        LOBA_Canal__c,
        LOBA_Aceite_Em__c,
        LOBA_Estado__c
      FROM LOBA_Falha_Tecnica__c
      WHERE Id IN :ids
      WITH SYSTEM_MODE
    ];
    Map<Id, LOBA_AlertaEnvios.Entrega> originalEntries = new Map<Id, LOBA_AlertaEnvios.Entrega>();
    Set<Id> alertIds = new Set<Id>();
    for (LOBA_Falha_Tecnica__c failure : initialFailures) {
      if (failure.LOBA_Estado__c == 'Resolvida')
        continue;
      LOBA_AlertaEnvios.Entrega entry = entry(failure);
      if (entry != null) {
        originalEntries.put(failure.Id, entry);
        alertIds.add(entry.alertaId);
      }
    }
    Map<Id, LOBA_Alerta__c> alerts = LOBA_AlertaEnvios.carregar(alertIds);
    List<LOBA_Falha_Tecnica__c> lockedFailures = [
      SELECT
        Id,
        LOBA_Operacao__c,
        LOBA_Registo_Id__c,
        LOBA_Passo__c,
        LOBA_Destinatario_Id__c,
        LOBA_Canal__c,
        LOBA_Aceite_Em__c,
        LOBA_Estado__c
      FROM LOBA_Falha_Tecnica__c
      WHERE
        Id IN :ids
        OR (LOBA_Registo_Id__c IN :alertIds
        AND LOBA_Estado__c = 'Aberta')
      WITH SYSTEM_MODE
      FOR UPDATE
    ];
    List<LOBA_Falha_Tecnica__c> failures = new List<LOBA_Falha_Tecnica__c>();
    Map<Id, LOBA_AlertaEnvios.Entrega> entries = new Map<Id, LOBA_AlertaEnvios.Entrega>();
    for (LOBA_Falha_Tecnica__c failure : lockedFailures) {
      if (!ids.contains(failure.Id))
        continue;
      failures.add(failure);
      LOBA_AlertaEnvios.Entrega fresh = entry(failure);
      LOBA_AlertaEnvios.Entrega original = originalEntries.get(failure.Id);
      if (
        failure.LOBA_Estado__c != 'Resolvida' &&
        fresh != null &&
        original != null &&
        fresh.chave() == original.chave()
      )
        entries.put(failure.Id, fresh);
    }
    LOBA_RiskAlertCheck.markTreated(alerts.values());
    alerts = LOBA_AlertaEnvios.carregar(alertIds);
    Set<Id> groupIds = LOBA_AlertaEnvios.grupo();
    List<LOBA_AlertaEnvios.Entrega> deliveries = new List<LOBA_AlertaEnvios.Entrega>();
    Map<String, Datetime> acceptedSteps = new Map<String, Datetime>();
    Set<Id> eligible = new Set<Id>();
    for (LOBA_Falha_Tecnica__c failure : failures) {
      LOBA_AlertaEnvios.Entrega entry = entries.get(failure.Id);
      if (
        entry == null || !LOBA_AlertaEnvios.aberto(alerts.get(entry.alertaId))
      )
        continue;
      if (entry.canal == LOBA_AlertaEnvios.STATE) {
        if (failure.LOBA_Aceite_Em__c != null) {
          eligible.add(failure.Id);
          acceptedSteps.put(entry.passoChave(), failure.LOBA_Aceite_Em__c);
        }
      } else if (
        LOBA_AlertaEnvios.destinatarios(
            alerts.get(entry.alertaId),
            entry.passo,
            groupIds
          )
          .contains(entry.destinatarioId)
      ) {
        eligible.add(failure.Id);
        deliveries.add(entry);
      }
    }
    Map<String, Boolean> accepted = new Map<String, Boolean>();
    Map<String, StatusCode> codes = new Map<String, StatusCode>();
    for (
      LOBA_AlertaEnvios.Resultado result : LOBA_AlertaEnvios.enviar(
        deliveries,
        alerts
      )
    ) {
      accepted.put(result.entrega.chave(), result.aceite);
      codes.put(result.entrega.chave(), result.codigo);
      if (
        result.aceite &&
        LOBA_AlertaEnvios.stamp(
          alerts.get(result.entrega.alertaId),
          result.entrega.passo
        ) == null
      )
        acceptedSteps.put(result.entrega.passoChave(), Datetime.now());
    }
    Map<Id, LOBA_Alerta__c> stamps = new Map<Id, LOBA_Alerta__c>();
    for (LOBA_AlertaEnvios.Entrega item : entries.values()) {
      if (
        !acceptedSteps.containsKey(item.passoChave()) ||
        LOBA_AlertaEnvios.stamp(alerts.get(item.alertaId), item.passo) != null
      )
        continue;
      if (!stamps.containsKey(item.alertaId))
        stamps.put(item.alertaId, new LOBA_Alerta__c(Id = item.alertaId));
      LOBA_AlertaEnvios.stamp(
        stamps.get(item.alertaId),
        item.passo,
        acceptedSteps.get(item.passoChave())
      );
    }
    List<LOBA_Alerta__c> stampRows = stamps.values();
    List<Database.SaveResult> stampResults = Database.update(
      stampRows,
      false,
      AccessLevel.SYSTEM_MODE
    );
    Map<Id, Boolean> stampSaved = new Map<Id, Boolean>();
    List<LOBA_FalhasTecnicas.Falha> stateFailures = new List<LOBA_FalhasTecnicas.Falha>();
    for (Integer i = 0; i < stampRows.size(); i++) {
      stampSaved.put(stampRows[i].Id, stampResults[i].isSuccess());
      if (stampResults[i].isSuccess())
        continue;
      for (
        String step : new List<String>{
          LOBA_AvancarAlerta.STEP_EMAIL,
          LOBA_AvancarAlerta.STEP_ESCALATE
        }
      ) {
        String key = String.valueOf(stampRows[i].Id) + ':' + step;
        if (!acceptedSteps.containsKey(key))
          continue;
        LOBA_FalhasTecnicas.Falha failure = LOBA_AlertaEnvios.falha(
          new LOBA_AlertaEnvios.Entrega(
            stampRows[i].Id,
            step,
            null,
            LOBA_AlertaEnvios.STATE
          ),
          stampResults[i].getErrors()[0].getStatusCode()
        );
        failure.aceiteEm = acceptedSteps.get(key);
        stateFailures.add(failure);
      }
    }
    LOBA_FalhasTecnicas.registar(stateFailures);
    List<Resultado> responses = new List<Resultado>();
    List<LOBA_Falha_Tecnica__c> updates = new List<LOBA_Falha_Tecnica__c>();
    for (LOBA_Falha_Tecnica__c failure : failures) {
      Resultado response = new Resultado();
      response.falhaId = failure.Id;
      if (failure.LOBA_Estado__c == 'Resolvida') {
        response.resolvida = true;
        response.mensagem = 'A falha já está resolvida; não foi repetida.';
      } else {
        LOBA_AlertaEnvios.Entrega item = entries.get(failure.Id);
        Boolean stateOnly = item?.canal == LOBA_AlertaEnvios.STATE;
        response.resolvida =
          eligible.contains(failure.Id) &&
          (stateOnly
            ? (LOBA_AlertaEnvios.stamp(alerts.get(item.alertaId), item.passo) !=
              null ||
              stampSaved.get(item.alertaId) == true)
            : accepted.get(item.chave()) == true);
        failure.LOBA_Ultima_Tentativa__c = Datetime.now();
        if (response.resolvida) {
          failure.LOBA_Estado__c = 'Resolvida';
          failure.LOBA_Resolvida_Em__c = Datetime.now();
        } else if (item != null && codes.get(item.chave()) != null)
          failure.LOBA_Codigo__c = String.valueOf(codes.get(item.chave()));
        response.mensagem = response.resolvida
          ? 'Aviso aceite ou estado recuperado; nenhum canal já aceite foi reenviado.'
          : 'Falha não resolvida. Confirma o estado do alerta e a elegibilidade do destinatário original.';
        updates.add(failure);
      }
      responses.add(response);
    }
    // Earlier wholly failed attempts can have duplicate diagnostics for the same channel. Once that exact
    // channel is accepted, close its other open diagnostics too, so selecting one later cannot resend it.
    Set<Id> selectedIds = new Map<Id, LOBA_Falha_Tecnica__c>(failures).keySet();
    for (LOBA_Falha_Tecnica__c duplicate : lockedFailures) {
      if (selectedIds.contains(duplicate.Id))
        continue;
      LOBA_AlertaEnvios.Entrega previous = entry(duplicate);
      if (previous != null && accepted.get(previous.chave()) == true)
        updates.add(
          new LOBA_Falha_Tecnica__c(
            Id = duplicate.Id,
            LOBA_Estado__c = 'Resolvida',
            LOBA_Resolvida_Em__c = Datetime.now(),
            LOBA_Ultima_Tentativa__c = Datetime.now()
          )
        );
    }
    Database.update(updates, AccessLevel.SYSTEM_MODE);
    return responses;
  }

  private static LOBA_AlertaEnvios.Entrega entry(
    LOBA_Falha_Tecnica__c failure
  ) {
    if (!LOBA_AlertaEnvios.passoValido(failure.LOBA_Passo__c))
      return null;
    String channel = failure.LOBA_Canal__c;
    String operation = channel == LOBA_AlertaEnvios.EMAIL
      ? LOBA_FalhasTecnicas.ALERTA_EMAIL
      : (channel == LOBA_AlertaEnvios.BELL
          ? LOBA_FalhasTecnicas.ALERTA_NOTIFICACAO
          : (channel == LOBA_AlertaEnvios.STATE
              ? LOBA_FalhasTecnicas.ALERTA_ESTADO
              : null));
    if (
      operation == null ||
      failure.LOBA_Operacao__c != operation ||
      (channel == LOBA_AlertaEnvios.BELL &&
      failure.LOBA_Passo__c != LOBA_AvancarAlerta.STEP_ESCALATE)
    )
      return null;
    try {
      Id alertId = Id.valueOf(failure.LOBA_Registo_Id__c);
      Id recipient = String.isBlank(failure.LOBA_Destinatario_Id__c)
        ? null
        : Id.valueOf(failure.LOBA_Destinatario_Id__c);
      if (
        alertId == null ||
        alertId.getSObjectType() != LOBA_Alerta__c.SObjectType ||
        (channel != LOBA_AlertaEnvios.STATE &&
        (recipient == null ||
        recipient.getSObjectType() != User.SObjectType))
      )
        return null;
      return new LOBA_AlertaEnvios.Entrega(
        alertId,
        failure.LOBA_Passo__c,
        recipient,
        channel
      );
    } catch (Exception malformed) {
      return null;
    }
  }
}
