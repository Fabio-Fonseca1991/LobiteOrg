/**
 * Tests for the reads behind the plan's cancel and repeat check (LOBA_AC_PlanoSelector): what is the rep's own and what
 * is a copy of somebody else's meeting. Runs as the rep.
 */
@IsTest
private class LOBA_AC_PlanoSelectorTest {
  @TestSetup
  static void setup() {
    LOBA_AC_PlanoTestApoio.criarRep();
  }

  @IsTest
  static void shouldNotReadAnInviteesCopy_OfAPlannedMeeting() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    User invitee = LOBA_AC_PlanoTestApoio.outro();
    String week = '2026-W49';
    Datetime start = Datetime.now().addDays(2);
    Event parent = new Event(
      Subject = 'Visita planeada',
      StartDateTime = start,
      EndDateTime = start.addHours(1),
      OwnerId = rep.Id,
      LOBA_Plano_Semana__c = week
    );
    insert parent;
    insert new EventRelation(EventId = parent.Id, RelationId = invitee.Id);
    List<Event> copies = [
      SELECT Id
      FROM Event
      WHERE OwnerId = :invitee.Id AND IsChild = TRUE
    ];
    // The platform makes the invitee's copy (IsChild) as it commits: in a test it may not exist yet. Then this proves
    // the owner's read and the invitee's empty one; with a copy it also proves the copy is left out.

    System.runAs(invitee) {
      Assert.isTrue(
        LOBA_AC_PlanoSelector.selectPlanEvents(
            invitee.Id,
            new Set<String>{ week }
          )
          .isEmpty(),
        'Not in the weeks'
      );
      Assert.isTrue(
        LOBA_AC_PlanoSelector.selectPlanEventsById(
            invitee.Id,
            new Map<Id, Event>(copies).keySet()
          )
          .isEmpty(),
        'Not by Id'
      );
      Assert.isNull(
        LOBA_AC_PlanoSelector.selectLatestOpenPlanWeek(
          invitee.Id,
          Datetime.now()
        ),
        'Not a plan of his'
      );
    }
    System.runAs(rep) {
      Assert.areEqual(
        1,
        LOBA_AC_PlanoSelector.selectPlanEvents(rep.Id, new Set<String>{ week })
          .size(),
        'The owner still reads his own'
      );
    }
  }

  @IsTest
  static void shouldNotReadAColleaguesPlanRecords_EvenWhenTheyAreVisibleToTheRep() {
    User rep = LOBA_AC_PlanoTestApoio.rep();
    User colleague = LOBA_AC_PlanoTestApoio.outro();
    String week = '2026-W49';
    Datetime start = Datetime.now().addDays(2);
    Account shared = LOBA_AC_PlanoTestApoio.conta(
      'Cliente partilhado',
      'Porto',
      rep.Id
    );
    // Linked to an account the rep can read, the colleague's records are visible to him by sharing alone: only the
    // owner condition keeps them out of his plan.
    System.runAs(colleague) {
      insert new Event(
        Subject = 'Visita do colega',
        StartDateTime = start,
        EndDateTime = start.addHours(1),
        WhatId = shared.Id,
        LOBA_Plano_Semana__c = week
      );
      insert new Task(
        Subject = 'Tarefa do colega',
        ActivityDate = Date.today().addDays(2),
        WhatId = shared.Id,
        LOBA_Plano_Semana__c = week
      );
    }

    System.runAs(rep) {
      Assert.areEqual(
        2,
        [SELECT COUNT() FROM Event WHERE WhatId = :shared.Id] +
        [SELECT COUNT() FROM Task WHERE WhatId = :shared.Id],
        'The rep sees them by sharing'
      );
      Set<String> weeks = new Set<String>{ week };
      Assert.isTrue(
        LOBA_AC_PlanoSelector.selectPlanEvents(rep.Id, weeks).isEmpty(),
        'Events'
      );
      Assert.isTrue(
        LOBA_AC_PlanoSelector.selectPlanTasks(rep.Id, weeks).isEmpty(),
        'Tasks'
      );
      Assert.isNull(
        LOBA_AC_PlanoSelector.selectLatestOpenPlanWeek(rep.Id, Datetime.now()),
        'His latest plan is not the colleague’s'
      );
    }
  }
}
