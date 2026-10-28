/**
 * The deal's meeting numbers (Passo 7; Salesforce has no roll-up on activities): client meetings held (past, not
 * all-day, not an invitee's copy, not marked Não realizada or Reagendada), the last contact (that, or a completed
 * call) and the next meeting booked. Kept by the Event and Task triggers on the deals they touch.
 *
 * Without sharing, by design: the numbers count every meeting on the deal and are written as system (reps read them,
 * never edit them). A deal another rule refuses is skipped (non-atomic), so an activity save never fails for it.
 */
public without sharing class LOBA_ResumoReunioes {
  private static final Set<String> NOT_HELD = new Set<String>{
    'Nao realizada',
    'Reagendada'
  };
  private static final String CALL = 'Call';
  private static final String COMPLETED = 'Completed';

  /**
   * Refreshes the deals the changed activities belong to (before and after the change).
   * @param records Trigger.new, or Trigger.old on delete (Events or Tasks)
   * @param olds Trigger.oldMap on update, else null
   */
  public static void onActivities(
    List<SObject> records,
    Map<Id, SObject> olds
  ) {
    Set<Id> deals = new Set<Id>();
    for (SObject record : records) {
      addDeal(deals, (Id) record.get('WhatId'));
      if (olds != null && olds.containsKey(record.Id)) {
        addDeal(deals, (Id) olds.get(record.Id).get('WhatId'));
      }
    }
    refresh(deals, Datetime.now());
  }

  /**
   * Recomputes the numbers of these deals.
   * @param opportunityIds Deals
   * @param now Now
   */
  public static Boolean refresh(Set<Id> opportunityIds, Datetime now) {
    opportunityIds = opportunityIds == null
      ? new Set<Id>()
      : opportunityIds.clone();
    opportunityIds.remove(null);
    if (opportunityIds.isEmpty()) {
      return true;
    }
    Map<Id, Opportunity> byId = new Map<Id, Opportunity>();
    for (Id dealId : opportunityIds) {
      byId.put(
        dealId,
        new Opportunity(
          Id = dealId,
          LOBA_Reunioes_Realizadas__c = 0,
          LOBA_Ultimo_Contacto__c = null,
          LOBA_Proxima_Reuniao__c = null
        )
      );
    }
    for (Event meeting : [
      SELECT WhatId, StartDateTime, ActivityDate, LOBA_Resultado__c
      FROM Event
      WHERE
        WhatId IN :opportunityIds
        AND IsAllDayEvent = FALSE
        AND IsChild = FALSE
      WITH SYSTEM_MODE
    ]) {
      Opportunity deal = byId.get(meeting.WhatId);
      if (meeting.StartDateTime >= now) {
        deal.LOBA_Proxima_Reuniao__c = earliest(
          deal.LOBA_Proxima_Reuniao__c,
          meeting.ActivityDate
        );
      } else if (!NOT_HELD.contains(meeting.LOBA_Resultado__c)) {
        deal.LOBA_Reunioes_Realizadas__c += 1;
        deal.LOBA_Ultimo_Contacto__c = latest(
          deal.LOBA_Ultimo_Contacto__c,
          meeting.ActivityDate
        );
      }
    }
    for (Task call : [
      SELECT WhatId, ActivityDate
      FROM Task
      WHERE
        WhatId IN :opportunityIds
        AND TaskSubtype = :CALL
        AND Status = :COMPLETED
      WITH SYSTEM_MODE
    ]) {
      Opportunity deal = byId.get(call.WhatId);
      deal.LOBA_Ultimo_Contacto__c = latest(
        deal.LOBA_Ultimo_Contacto__c,
        call.ActivityDate
      );
    }
    List<Opportunity> deals = byId.values();
    return LOBA_FalhasTecnicas.verificarResultados(
      LOBA_FalhasTecnicas.REUNIOES,
      deals,
      Database.update(deals, false, AccessLevel.SYSTEM_MODE)
    );
  }

  private static void addDeal(Set<Id> deals, Id whatId) {
    if (whatId != null && whatId.getSobjectType() == Opportunity.SObjectType) {
      deals.add(whatId);
    }
  }

  private static Date latest(Date current, Date candidate) {
    return current == null || (candidate != null && candidate > current)
      ? candidate
      : current;
  }

  private static Date earliest(Date current, Date candidate) {
    return current == null || (candidate != null && candidate < current)
      ? candidate
      : current;
  }
}
