/**
 * Tests for the week status rules (LOBA_AC_EstadoSemanaRegras): the week, and which tasks and meetings are done,
 * missed, still to do or to confirm. Records built in memory.
 */
@IsTest
private class LOBA_AC_EstadoSemanaRegrasTest {
  private static final Date WEDNESDAY = Date.newInstance(2026, 10, 21);
  private static final Datetime WEDNESDAY_NOON = Datetime.newInstanceGmt(
    2026,
    10,
    21,
    11,
    0,
    0
  );

  @IsTest
  static void shouldStartOnMonday_OnAWednesday() {
    Assert.areEqual(
      new List<Date>{
        Date.newInstance(2026, 10, 19),
        Date.newInstance(2026, 10, 25)
      },
      LOBA_AC_EstadoSemanaRegras.weekOf(WEDNESDAY),
      'Monday to Sunday'
    );
  }

  @IsTest
  static void shouldUseTheWeekJustEnded_OnSunday() {
    Assert.areEqual(
      new List<Date>{
        Date.newInstance(2026, 10, 19),
        Date.newInstance(2026, 10, 25)
      },
      LOBA_AC_EstadoSemanaRegras.weekOf(Date.newInstance(2026, 10, 25)),
      'The week ending, not the coming one'
    );
  }

  @IsTest
  static void shouldClassifyTasks() {
    List<Task> tasks = new List<Task>{
      task('Feita', WEDNESDAY.addDays(-2), true),
      task('Falhada', WEDNESDAY.addDays(-1), false),
      task('Hoje', WEDNESDAY, false)
    };

    Map<String, String> states = statesBySubject(
      LOBA_AC_EstadoSemanaRegras.classify(
        tasks,
        new List<Event>(),
        WEDNESDAY,
        WEDNESDAY_NOON
      )
    );

    Assert.areEqual(
      LOBA_AC_EstadoSemanaRegras.FEITA,
      states.get('Feita'),
      'Done'
    );
    Assert.areEqual(
      LOBA_AC_EstadoSemanaRegras.FALHADA,
      states.get('Falhada'),
      'Due yesterday, open'
    );
    Assert.areEqual(
      LOBA_AC_EstadoSemanaRegras.POR_FAZER,
      states.get('Hoje'),
      'Due today: still to do'
    );
  }

  @IsTest
  static void shouldAskAboutEndedMeetingsWithoutResultado() {
    List<Event> events = new List<Event>{
      meeting('Futura', WEDNESDAY_NOON.addDays(1), null),
      meeting('Nao foi', WEDNESDAY_NOON.addDays(-2), 'Nao realizada'),
      meeting('Por confirmar', WEDNESDAY_NOON.addDays(-1), null)
    };

    List<LOBA_AC_EstadoSemanaRegras.Item> items = LOBA_AC_EstadoSemanaRegras.classify(
      new List<Task>(),
      events,
      WEDNESDAY,
      WEDNESDAY_NOON
    );
    Map<String, String> states = statesBySubject(items);

    Assert.areEqual(
      LOBA_AC_EstadoSemanaRegras.POR_CONFIRMAR,
      states.get('Por confirmar'),
      'Ended, no Resultado'
    );
    Assert.areEqual(
      LOBA_AC_EstadoSemanaRegras.NAO_REALIZADA,
      states.get('Nao foi'),
      'Marked as not held'
    );
    Assert.areEqual(
      LOBA_AC_EstadoSemanaRegras.POR_FAZER,
      states.get('Futura'),
      'Not ended yet'
    );
    Assert.areEqual('Por confirmar', items[0].assunto, 'Asked about first');
    Assert.areEqual(1, items[0].numero, 'Numbered from 1');
    Assert.areEqual(
      LOBA_AC_EstadoSemanaRegras.TIPO_REUNIAO,
      items[0].tipo,
      'A meeting'
    );
  }

  @IsTest
  static void shouldMissNothing_OnMondayMorning() {
    Date monday = Date.newInstance(2026, 10, 19);
    Datetime mondayMorning = Datetime.newInstanceGmt(2026, 10, 19, 7, 0, 0);
    List<Task> tasks = new List<Task>{ task('Hoje', monday, false) };
    List<Event> events = new List<Event>{
      meeting('Tarde', mondayMorning.addHours(6), null)
    };

    List<LOBA_AC_EstadoSemanaRegras.Item> items = LOBA_AC_EstadoSemanaRegras.classify(
      tasks,
      events,
      monday,
      mondayMorning
    );

    Assert.areEqual(2, items.size(), 'The task and the meeting');
    for (LOBA_AC_EstadoSemanaRegras.Item item : items) {
      Assert.areEqual(
        LOBA_AC_EstadoSemanaRegras.POR_FAZER,
        item.estado,
        'Nothing is missed yet: ' + item.assunto
      );
    }
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static Map<String, String> statesBySubject(
    List<LOBA_AC_EstadoSemanaRegras.Item> items
  ) {
    Map<String, String> states = new Map<String, String>();
    for (LOBA_AC_EstadoSemanaRegras.Item item : items) {
      states.put(item.assunto, item.estado);
    }
    return states;
  }

  /** A task as queried (IsClosed is read-only, so it comes from JSON). */
  private static Task task(String subject, Date due, Boolean closed) {
    return (Task) JSON.deserialize(
      JSON.serialize(
        new Map<String, Object>{
          'attributes' => new Map<String, Object>{ 'type' => 'Task' },
          'Subject' => subject,
          'ActivityDate' => due,
          'IsClosed' => closed
        }
      ),
      Task.class
    );
  }

  private static Event meeting(String subject, Datetime starts, String result) {
    return new Event(
      Subject = subject,
      StartDateTime = starts,
      EndDateTime = starts.addHours(1),
      LOBA_Resultado__c = result
    );
  }
}
