/**
 * The queries the week plan's schedule and cancel need: the events and tasks the planner created, found by the ISO week
 * written in LOBA_Plano_Semana__c, always the running rep's own and always in user mode. A selector only reads: the rules
 * (what may be deleted, what the rep changed) are the callers'.
 *
 * @example
 * List<Event> planned = LOBA_AC_PlanoSelector.selectPlanEvents(UserInfo.getUserId(), new Set<String>{ '2026-W50' });
 */
public inherited sharing class LOBA_AC_PlanoSelector {
  private static final Integer MAX_ROWS = 2000;

  private LOBA_AC_PlanoSelector() {
    // Static methods only.
  }

  /**
   * Events a user owns that the week plans created.
   * @param owner User Id
   * @param weeks Plan weeks (e.g. 2026-W50)
   * @return Events with subject, links, start, the week, and when each was created and last changed, by start
   */
  public static List<Event> selectPlanEvents(Id owner, Set<String> weeks) {
    return [
      SELECT
        Id,
        Subject,
        WhatId,
        WhoId,
        ActivityDate,
        StartDateTime,
        OwnerId,
        LOBA_Plano_Semana__c,
        CreatedDate,
        LastModifiedDate
      FROM Event
      WHERE
        OwnerId = :owner
        AND IsChild = FALSE
        AND LOBA_Plano_Semana__c IN :weeks
      WITH USER_MODE
      ORDER BY StartDateTime
      LIMIT :MAX_ROWS
    ];
  }

  /**
   * Tasks a user owns that the week plans created.
   * @param owner User Id
   * @param weeks Plan weeks (e.g. 2026-W50)
   * @return Tasks with subject, links, due date, whether closed, the week, and when each was created and last changed
   */
  public static List<Task> selectPlanTasks(Id owner, Set<String> weeks) {
    return [
      SELECT
        Id,
        Subject,
        WhatId,
        WhoId,
        ActivityDate,
        IsClosed,
        OwnerId,
        LOBA_Plano_Semana__c,
        CreatedDate,
        LastModifiedDate
      FROM Task
      WHERE OwnerId = :owner AND LOBA_Plano_Semana__c IN :weeks
      WITH USER_MODE
      ORDER BY ActivityDate NULLS LAST, CreatedDate
      LIMIT :MAX_ROWS
    ];
  }

  /**
   * Events read again by Id for a cancel confirmation: only the user's own and only those tagged by a plan.
   * @param owner User Id
   * @param ids Event Ids
   * @return The events that still exist, are the user's and carry a plan week
   */
  public static List<Event> selectPlanEventsById(Id owner, Set<Id> ids) {
    return [
      SELECT
        Id,
        Subject,
        WhatId,
        WhoId,
        ActivityDate,
        StartDateTime,
        OwnerId,
        LOBA_Plano_Semana__c,
        CreatedDate,
        LastModifiedDate
      FROM Event
      WHERE
        Id IN :ids
        AND OwnerId = :owner
        AND IsChild = FALSE
        AND LOBA_Plano_Semana__c != NULL
      WITH USER_MODE
      LIMIT :MAX_ROWS
    ];
  }

  /**
   * Tasks read again by Id for a cancel confirmation: only the user's own and only those tagged by a plan.
   * @param owner User Id
   * @param ids Task Ids
   * @return The tasks that still exist, are the user's and carry a plan week
   */
  public static List<Task> selectPlanTasksById(Id owner, Set<Id> ids) {
    return [
      SELECT
        Id,
        Subject,
        WhatId,
        WhoId,
        ActivityDate,
        IsClosed,
        OwnerId,
        LOBA_Plano_Semana__c,
        CreatedDate,
        LastModifiedDate
      FROM Task
      WHERE Id IN :ids AND OwnerId = :owner AND LOBA_Plano_Semana__c != NULL
      WITH USER_MODE
      LIMIT :MAX_ROWS
    ];
  }

  /**
   * The latest plan week that still has something to cancel. On a Friday the rep's latest plan is often next week's.
   * @param owner User Id
   * @param now Now: an event that has started is not ahead
   * @return The week (e.g. 2026-W50); null when no plan has a future event or an open task
   */
  public static String selectLatestOpenPlanWeek(Id owner, Datetime now) {
    String latest = null;
    for (Event planned : [
      SELECT LOBA_Plano_Semana__c
      FROM Event
      WHERE
        OwnerId = :owner
        AND IsChild = FALSE
        AND LOBA_Plano_Semana__c != NULL
        AND StartDateTime >= :now
      WITH USER_MODE
      ORDER BY LOBA_Plano_Semana__c DESC
      LIMIT 1
    ]) {
      latest = planned.LOBA_Plano_Semana__c;
    }
    for (Task planned : [
      SELECT LOBA_Plano_Semana__c
      FROM Task
      WHERE
        OwnerId = :owner
        AND LOBA_Plano_Semana__c != NULL
        AND IsClosed = FALSE
      WITH USER_MODE
      ORDER BY LOBA_Plano_Semana__c DESC
      LIMIT 1
    ]) {
      if (latest == null || planned.LOBA_Plano_Semana__c > latest) {
        latest = planned.LOBA_Plano_Semana__c;
      }
    }
    return latest;
  }
}
