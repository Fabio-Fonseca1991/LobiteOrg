/**
 * "LOBA Marcar alerta como tratado" (roadmap Fase 2.3): the sales rep says he already acted outside
 * Salesforce, with a mandatory note. Called by the screen flow behind the "Marcar como tratado" button.
 *
 * The rep must be able to see the opportunity (checked in user mode); the alert log itself is read-only for
 * users, so the alert is updated in system mode.
 */
public with sharing class LOBA_MarcarAlertaTratado {
  public static final String MESSAGE_DONE = 'Alerta marcado como tratado.';
  public static final String MESSAGE_NONE = 'Esta oportunidade não tem alertas por tratar.';
  public static final String MESSAGE_NO_NOTE = 'Escreve uma nota.';
  public static final String MESSAGE_NO_ACCESS = 'Oportunidade não encontrada ou sem acesso.';

  private static final Integer MAX_NOTE = 2000;

  /**
   * The opportunity and the rep's note.
   */
  public class Request {
    @InvocableVariable(label='Oportunidade' required=true)
    public Id opportunityId;
    @InvocableVariable(
      label='Nota'
      description='O que o comercial fez'
      required=true
    )
    public String nota;
  }

  /**
   * Message for the rep.
   */
  public class Response {
    @InvocableVariable(label='Mensagem')
    public String mensagem;
  }

  /**
   * Marks the open alerts of each opportunity as treated, with the note.
   * @param requests Opportunities and notes
   * @return One message per request, in the same order
   */
  @InvocableMethod(
    label='LOBA Marcar alerta como tratado'
    description='Marca os alertas de risco por tratar da oportunidade como tratados, com a nota do comercial.'
    category='LOBA'
  )
  public static List<Response> marcar(List<Request> requests) {
    Set<Id> requested = new Set<Id>();
    for (Request request : requests) {
      if (String.isNotBlank(request.nota)) {
        requested.add(request.opportunityId);
      }
    }
    Set<Id> visible = new Set<Id>();
    try {
      visible = new Map<Id, Opportunity>(
          [SELECT Id FROM Opportunity WHERE Id IN :requested WITH USER_MODE]
        )
        .keySet();
    } catch (QueryException e) {
      // The user can't read opportunities at all: every request gets MESSAGE_NO_ACCESS.
      visible.clear();
    }
    Map<Id, List<LOBA_Alerta__c>> openByOpportunity = new Map<Id, List<LOBA_Alerta__c>>();
    for (LOBA_Alerta__c alert : [
      SELECT Id, LOBA_Oportunidade__c
      FROM LOBA_Alerta__c
      WHERE
        LOBA_Oportunidade__c IN :visible
        AND LOBA_Estado__c = :LOBA_RiskAlertCheck.STATE_OPEN
      WITH SYSTEM_MODE
    ]) {
      if (!openByOpportunity.containsKey(alert.LOBA_Oportunidade__c)) {
        openByOpportunity.put(
          alert.LOBA_Oportunidade__c,
          new List<LOBA_Alerta__c>()
        );
      }
      openByOpportunity.get(alert.LOBA_Oportunidade__c).add(alert);
    }

    Datetime now = Datetime.now();
    List<LOBA_Alerta__c> treated = new List<LOBA_Alerta__c>();
    List<Response> responses = new List<Response>();
    for (Request request : requests) {
      Response response = new Response();
      if (String.isBlank(request.nota)) {
        response.mensagem = MESSAGE_NO_NOTE;
      } else if (!visible.contains(request.opportunityId)) {
        response.mensagem = MESSAGE_NO_ACCESS;
      } else if (!openByOpportunity.containsKey(request.opportunityId)) {
        response.mensagem = MESSAGE_NONE;
      } else {
        for (
          LOBA_Alerta__c alert : openByOpportunity.remove(request.opportunityId)
        ) {
          treated.add(
            new LOBA_Alerta__c(
              Id = alert.Id,
              LOBA_Estado__c = LOBA_RiskAlertCheck.STATE_TREATED,
              LOBA_Como_Tratado__c = LOBA_RiskAlertCheck.HOW_MARKED,
              LOBA_Nota__c = request.nota.abbreviate(MAX_NOTE),
              LOBA_Tratado_Em__c = now
            )
          );
        }
        response.mensagem = MESSAGE_DONE;
      }
      responses.add(response);
    }
    update as system treated;
    return responses;
  }
}
