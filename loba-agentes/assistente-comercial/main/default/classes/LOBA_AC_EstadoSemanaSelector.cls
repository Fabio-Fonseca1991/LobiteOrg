/**
 * Queries behind the week status («Como vai a minha semana?», Passo 6): the rep's own tasks of the week, without the
 * tasks Salesforce creates for emails (emails are counted apart), and his own client meetings (linked to an account,
 * opportunity or contact; not all-day, not an invitee's copy). User mode.
 */
public inherited sharing class LOBA_AC_EstadoSemanaSelector {
  private static final Integer MAX_ROWS = 500;

  /**
   * The owner's tasks due in a range, without those of emails.
   * @param ownerId The rep
   * @param firstDay First due date
   * @param lastDay Last due date
   * @return Tasks with subject, due date, status, related records and plan week, by due date
   */
  public static List<Task> selectTasks(
    Id ownerId,
    Date firstDay,
    Date lastDay
  ) {
    return [
      SELECT
        Id,
        Subject,
        ActivityDate,
        IsClosed,
        Status,
        WhatId,
        What.Name,
        WhoId,
        Who.Name,
        LOBA_Plano_Semana__c,
        LastModifiedDate
      FROM Task
      WHERE
        OwnerId = :ownerId
        AND ActivityDate >= :firstDay
        AND ActivityDate <= :lastDay
        AND Id NOT IN (SELECT ActivityId FROM EmailMessage)
      WITH USER_MODE
      ORDER BY ActivityDate, CreatedDate
      LIMIT :MAX_ROWS
    ];
  }

  /**
   * The owner's client meetings starting in a range.
   * @param ownerId The rep
   * @param starts Start of the range
   * @param ends End of the range (excluded)
   * @return Events with subject, times, location, description, related records, Resultado and plan week, by start
   */
  public static List<Event> selectClientEvents(
    Id ownerId,
    Datetime starts,
    Datetime ends
  ) {
    return [
      SELECT
        Id,
        Subject,
        StartDateTime,
        EndDateTime,
        DurationInMinutes,
        Location,
        Description,
        WhatId,
        What.Name,
        WhoId,
        Who.Name,
        LOBA_Resultado__c,
        LOBA_Plano_Semana__c
      FROM Event
      WHERE
        OwnerId = :ownerId
        AND StartDateTime >= :starts
        AND StartDateTime < :ends
        AND IsAllDayEvent = FALSE
        AND IsChild = FALSE
        AND (WhatId != NULL
        OR WhoId != NULL)
      WITH USER_MODE
      ORDER BY StartDateTime
      LIMIT :MAX_ROWS
    ];
  }
}
