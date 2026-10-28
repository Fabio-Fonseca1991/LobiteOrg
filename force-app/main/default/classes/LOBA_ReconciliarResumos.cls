/**
 * Explicit, synchronous administrator recovery. Accepts existing failure IDs, never arbitrary business updates.
 * No scheduling, automatic retries, outbound notifications or agent exposure. The permission set is not assigned
 * by deployment; the administrator must review each failure and the cause before running this operation.
 */
public without sharing class LOBA_ReconciliarResumos {
  public class RecoveryException extends Exception {
  }
  public static final Integer MAX_FAILURES = 20;

  public class Resultado {
    public Id falhaId;
    public Boolean resolvida;
    public String mensagem;
  }

  public static List<Resultado> reconciliar(List<Id> falhaIds) {
    if (!FeatureManagement.checkPermission('LOBA_Gerir_Falhas_Tecnicas')) {
      throw new RecoveryException(
        'Sem autorização para recuperar falhas técnicas LOBA.'
      );
    }
    Set<Id> ids = new Set<Id>(falhaIds == null ? new List<Id>() : falhaIds);
    ids.remove(null);
    if (ids.size() > MAX_FAILURES) {
      throw new RecoveryException(
        'Seleciona no máximo 20 falhas por recuperação.'
      );
    }
    List<LOBA_Falha_Tecnica__c> failures = [
      SELECT Id, LOBA_Operacao__c, LOBA_Registo_Id__c, LOBA_Estado__c
      FROM LOBA_Falha_Tecnica__c
      WHERE Id IN :ids
      WITH SYSTEM_MODE
      FOR UPDATE
    ];
    Map<String, Set<Id>> targets = new Map<String, Set<Id>>{
      LOBA_FalhasTecnicas.PROPOSTAS_OPORTUNIDADE => new Set<Id>(),
      LOBA_FalhasTecnicas.PROPOSTAS_CONTA => new Set<Id>(),
      LOBA_FalhasTecnicas.REUNIOES => new Set<Id>()
    };
    Set<Id> eligibleFailures = new Set<Id>();
    for (LOBA_Falha_Tecnica__c failure : failures) {
      if (failure.LOBA_Estado__c == 'Resolvida') {
        continue;
      }
      Id target = eligibleTarget(failure);
      if (target != null) {
        targets.get(failure.LOBA_Operacao__c).add(target);
        eligibleFailures.add(failure.Id);
      }
    }
    // One recalculation per operation, regardless of the number of selected failure records/duplicate targets.
    Map<String, Boolean> successful = new Map<String, Boolean>();
    Set<Id> proposalDeals = targets.get(
      LOBA_FalhasTecnicas.PROPOSTAS_OPORTUNIDADE
    );
    Set<Id> proposalAccounts = targets.get(LOBA_FalhasTecnicas.PROPOSTAS_CONTA);
    Set<Id> meetingDeals = targets.get(LOBA_FalhasTecnicas.REUNIOES);
    if (!proposalDeals.isEmpty()) {
      successful.put(
        LOBA_FalhasTecnicas.PROPOSTAS_OPORTUNIDADE,
        LOBA_ResumoPropostas.refresh(proposalDeals)
      );
    }
    if (!proposalAccounts.isEmpty()) {
      successful.put(
        LOBA_FalhasTecnicas.PROPOSTAS_CONTA,
        LOBA_ResumoPropostas.refreshAccounts(proposalAccounts)
      );
    }
    if (!meetingDeals.isEmpty()) {
      successful.put(
        LOBA_FalhasTecnicas.REUNIOES,
        LOBA_ResumoReunioes.refresh(meetingDeals, Datetime.now())
      );
    }
    List<Resultado> responses = new List<Resultado>();
    List<LOBA_Falha_Tecnica__c> updates = new List<LOBA_Falha_Tecnica__c>();
    for (LOBA_Falha_Tecnica__c failure : failures) {
      Resultado response = new Resultado();
      response.falhaId = failure.Id;
      response.resolvida = failure.LOBA_Estado__c == 'Resolvida';
      if (response.resolvida) {
        response.mensagem = 'A falha já está resolvida; não foi repetida.';
      } else {
        // Conservative group outcome: if any derived write fails, every selected failure in that group stays open.
        response.resolvida =
          eligibleFailures.contains(failure.Id) &&
          successful.get(failure.LOBA_Operacao__c) == true;
        failure.LOBA_Ultima_Tentativa__c = Datetime.now();
        if (response.resolvida) {
          failure.LOBA_Estado__c = 'Resolvida';
          failure.LOBA_Resolvida_Em__c = Datetime.now();
        }
        response.mensagem = response.resolvida
          ? 'Resumo recalculado a partir dos dados atuais.'
          : 'O grupo não foi resolvido. Verifica a operação, os registos e as falhas abertas.';
        updates.add(failure);
      }
      responses.add(response);
    }
    // Recovery is an explicit admin operation: an inability to save its outcome must be visible to the caller.
    Database.update(updates, AccessLevel.SYSTEM_MODE);
    return responses;
  }

  private static Id eligibleTarget(LOBA_Falha_Tecnica__c failure) {
    Id target;
    try {
      target = Id.valueOf(failure.LOBA_Registo_Id__c);
    } catch (Exception invalidId) {
      return null;
    }
    if (target == null) {
      return null;
    }
    String operation = failure.LOBA_Operacao__c;
    if (
      operation == LOBA_FalhasTecnicas.PROPOSTAS_CONTA &&
      target.getSObjectType() == Account.SObjectType
    ) {
      return target;
    }
    if (target.getSObjectType() != Opportunity.SObjectType) {
      return null;
    }
    if (operation == LOBA_FalhasTecnicas.PROPOSTAS_OPORTUNIDADE) {
      return target;
    }
    if (operation == LOBA_FalhasTecnicas.REUNIOES) {
      return target;
    }
    return null;
  }
}
