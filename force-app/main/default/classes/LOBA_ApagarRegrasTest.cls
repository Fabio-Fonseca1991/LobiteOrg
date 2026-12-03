/**
 * Tests for the rules of «LOBA Apagar tarefa ou reunião» (LOBA_ApagarRegras) on records built in memory, so the
 * fields Salesforce will not let a test write (IsChild, IsGroupEvent, a recurring series) can be exercised: every
 * refusal and its order, what the rep's words match, the order of the candidates and how a record is described.
 */
@IsTest
private class LOBA_ApagarRegrasTest {
  private static final Datetime NOW = Datetime.newInstanceGmt(
    2026,
    12,
    1,
    12,
    0,
    0
  );

  private static Task task(String extra) {
    return (Task) JSON.deserialize(
      '{"attributes":{"type":"Task"},"Subject":"Ligar","OwnerId":"' +
        UserInfo.getUserId() +
        '","IsClosed":false' +
        (String.isBlank(extra) ? '' : ',' + extra) +
        '}',
      Task.class
    );
  }

  private static Event meeting(String extra) {
    return (Event) JSON.deserialize(
      '{"attributes":{"type":"Event"},"Subject":"Visita","OwnerId":"' +
        UserInfo.getUserId() +
        '","StartDateTime":"2026-12-03T10:00:00.000+0000","EndDateTime":"2026-12-03T11:00:00.000+0000"' +
        (String.isBlank(extra) ? '' : ',' + extra) +
        '}',
      Event.class
    );
  }

  private static String refusal(SObject record) {
    return LOBA_ApagarRegras.refusal(record, NOW);
  }

  private static String expected(String label, String subject) {
    return String.format(label, new List<String>{ subject });
  }

  // ─── Refusals ────────────────────────────────────────────────────────

  @IsTest
  static void shouldAllowAnOpenTaskAndAFutureMeetingOfTheUser() {
    Assert.isNull(refusal(task(null)));
    Assert.isNull(refusal(meeting(null)));
  }

  @IsTest
  static void shouldRefuseWhatIsNotTheUsers() {
    Task theirs = (Task) JSON.deserialize(
      '{"attributes":{"type":"Task"},"Subject":"Ligar","OwnerId":"005000000000001AAA","IsClosed":false}',
      Task.class
    );

    Assert.areEqual(LOBA_ApagarTextos.REFUSE_NOT_YOURS, refusal(theirs));
  }

  @IsTest
  static void shouldRefuseAnInviteesCopyBeforeTheOtherReasons() {
    Event copy = meeting(
      '"IsChild":true,"IsGroupEvent":true,"IsRecurrence":true'
    );

    Assert.areEqual(
      expected(LOBA_ApagarTextos.REFUSE_INVITEE_COPY, 'Visita'),
      refusal(copy)
    );
  }

  @IsTest
  static void shouldRefuseAMeetingWithInvitees_UnlessTheSwitchIsOn() {
    Event group1 = meeting('"IsGroupEvent":true');

    Assert.areEqual(
      expected(LOBA_ApagarTextos.REFUSE_GUESTS, 'Visita'),
      refusal(group1)
    );

    LOBA_Config.setText(LOBA_ApagarRegras.KEY_MEETING_WITH_GUESTS, 'sim');
    Assert.isNull(refusal(group1));
  }

  @IsTest
  static void shouldRefuseARecurringSeries() {
    String recurring = expected(LOBA_ApagarTextos.REFUSE_RECURRING, 'Visita');

    Assert.areEqual(recurring, refusal(meeting('"IsRecurrence":true')));
    Assert.areEqual(
      recurring,
      refusal(meeting('"RecurrenceActivityId":"00U000000000001AAA"'))
    );
    Assert.areEqual(
      expected(LOBA_ApagarTextos.REFUSE_RECURRING, 'Ligar'),
      refusal(task('"IsRecurrence":true'))
    );
    Assert.areEqual(
      expected(LOBA_ApagarTextos.REFUSE_RECURRING, 'Ligar'),
      refusal(task('"RecurrenceActivityId":"00T000000000001AAA"'))
    );
  }

  @IsTest
  static void shouldRefuseAMeetingOfLightningRecurrence_WhenTheOrgHasThatField() {
    if (
      !Schema.SObjectType.Event.fields.getMap().containsKey('IsRecurrence2')
    ) {
      return; // Orgs without Lightning recurrence have no such field: nothing to prove there.
    }

    Assert.areEqual(
      expected(LOBA_ApagarTextos.REFUSE_RECURRING, 'Visita'),
      refusal(meeting('"IsRecurrence2":true'))
    );
  }

  @IsTest
  static void shouldRefuseATaskWithALinkedEmail_WhenItsSubtypeIsNotEmail() {
    Account client = new Account(Name = 'Hotel Email');
    insert client;
    // Salesforce saves the email as an activity of the account.
    insert new EmailMessage(
      Subject = 'Pedido',
      TextBody = 'Olá',
      Incoming = true,
      Status = '0',
      FromAddress = 'cliente@exemplo.invalid',
      ToAddress = 'comercial@exemplo.invalid',
      MessageDate = Datetime.now(),
      RelatedToId = client.Id
    );
    Id logged = [SELECT ActivityId FROM EmailMessage LIMIT 1].ActivityId;
    Task plain = task('"TaskSubtype":"Task","Id":"' + logged + '"');
    String message = expected(LOBA_ApagarTextos.REFUSE_EMAIL, 'Ligar');

    Assert.isTrue(LOBA_CalendarSelector.hasEmail(logged));
    Assert.areEqual(message, LOBA_ApagarRegras.refusal(plain, NOW, true));
    Assert.isNull(
      LOBA_ApagarRegras.refusal(plain, NOW, false),
      'a list of candidates already left such tasks out'
    );
  }

  @IsTest
  static void shouldRefuseTheTaskOfAnEmail_ByItsSubtype() {
    String message = expected(LOBA_ApagarTextos.REFUSE_EMAIL, 'Ligar');

    Assert.areEqual(message, refusal(task('"TaskSubtype":"Email"')));
    Assert.areEqual(message, refusal(task('"TaskSubtype":"ListEmail"')));
    Assert.isNull(refusal(task('"TaskSubtype":"Call"')));
  }

  @IsTest
  static void shouldRefuseAFinishedTaskAndAMeetingThatEnded() {
    Assert.areEqual(
      expected(LOBA_ApagarTextos.REFUSE_DONE, 'Ligar'),
      refusal(
        (Task) JSON.deserialize(
          '{"attributes":{"type":"Task"},"Subject":"Ligar","OwnerId":"' +
            UserInfo.getUserId() +
            '","IsClosed":true}',
          Task.class
        )
      )
    );
    Assert.areEqual(
      expected(LOBA_ApagarTextos.REFUSE_ENDED, 'Visita'),
      LOBA_ApagarRegras.refusal(meeting(null), NOW.addDays(5))
    );
  }

  @IsTest
  static void shouldRefuseAProtectedSubject_WithoutCaseOrAccents() {
    LOBA_Config.setText(
      LOBA_ApagarRegras.KEY_PROTECTED_SUBJECTS,
      'Outro assunto; VISITA'
    );

    Assert.areEqual(
      expected(LOBA_ApagarTextos.REFUSE_PROTECTED, 'Visita'),
      refusal(meeting(null))
    );
    Assert.isNull(refusal(task(null)));
  }

  // ─── What the words match ────────────────────────────────────────────

  @IsTest
  static void shouldReadTheKindFromTheWordsOfTheRep() {
    Date today = Date.newInstance(2026, 12, 1);

    Assert.areEqual(
      LOBA_ApagarRegras.KIND_TASK,
      LOBA_ApagarRegras.criteria('Tarefas', null, null, null, today).kind
    );
    Assert.areEqual(
      LOBA_ApagarRegras.KIND_MEETING,
      LOBA_ApagarRegras.criteria('reunião', null, null, null, today).kind
    );
    Assert.areEqual(
      LOBA_ApagarRegras.KIND_MEETING,
      LOBA_ApagarRegras.criteria('evento', null, null, null, today).kind
    );
    LOBA_ApagarRegras.Criteria unknown = LOBA_ApagarRegras.criteria(
      'coisa',
      null,
      null,
      null,
      today
    );
    Assert.isNull(unknown.kind);
    Assert.isFalse(
      unknown.any(),
      'An unknown kind is not something to look for'
    );
  }

  @IsTest
  static void shouldKeepOnlyWordsOfThreeLettersOrMore_WithoutAccentsOrPunctuation() {
    LOBA_ApagarRegras.Criteria wanted = LOBA_ApagarRegras.criteria(
      null,
      null,
      null,
      'Ligar à Pousada, do São João!',
      Date.newInstance(2026, 12, 1)
    );

    Assert.areEqual(
      new List<String>{ 'ligar', 'pousada', 'sao', 'joao' },
      wanted.words
    );
  }

  @IsTest
  static void shouldMatchTheNextAndTheLastWeekday_WhenOnlyAWeekdayIsSaid() {
    Date today = Date.newInstance(2026, 12, 2); // Wednesday

    LOBA_ApagarRegras.Criteria wanted = LOBA_ApagarRegras.criteria(
      null,
      'quinta',
      '10h',
      null,
      today
    );

    Assert.isTrue(wanted.days.contains(Date.newInstance(2026, 12, 3)));
    Assert.isTrue(wanted.days.contains(Date.newInstance(2026, 11, 26)));
    Assert.areEqual(Time.newInstance(10, 0, 0, 0), wanted.clock);
  }

  @IsTest
  static void shouldMatchOnKindDayHourAndWords() {
    Task call = task(
      '"ActivityDate":"2026-12-03","What":{"attributes":{"type":"Account"},"Name":"Pousada São João"}'
    );
    Event visit = meeting(
      '"Who":{"attributes":{"type":"Contact"},"Name":"Rita Sousa"}'
    );
    Date today = Date.newInstance(2026, 12, 1);

    Assert.isTrue(matches(call, 'tarefa', null, null, 'pousada sao', today));
    Assert.isFalse(matches(call, 'reunião', null, null, null, today));
    Assert.isFalse(matches(visit, 'tarefa', null, null, null, today));
    Assert.isTrue(matches(call, null, '03/12', null, null, today));
    Assert.isFalse(matches(call, null, '04/12', null, null, today));
    Assert.isFalse(
      matches(call, null, null, '10h', null, today),
      'A task without a reminder has no time'
    );
    Assert.isTrue(matches(visit, 'reunião', '03/12', '10h', 'rita', today));
    Assert.isFalse(matches(visit, null, null, '11h', null, today));
    Assert.isFalse(matches(visit, null, null, null, 'rita pousada', today));
  }

  @IsTest
  static void shouldMatchATasksHour_ByItsReminder() {
    // LOBA Criar tarefa sets the reminder at the hour the rep said («amanhã às 9h00»).
    Task call = task(
      '"ActivityDate":"2026-12-03","IsReminderSet":true,"ReminderDateTime":"2026-12-03T09:00:00.000+0000"'
    );
    Task unset = task(
      '"ActivityDate":"2026-12-03","IsReminderSet":false,"ReminderDateTime":"2026-12-03T09:00:00.000+0000"'
    );
    Date today = Date.newInstance(2026, 12, 1);

    Assert.isTrue(matches(call, 'tarefa', '03/12', '9h00', null, today));
    Assert.isFalse(matches(call, 'tarefa', '03/12', '10h', null, today));
    Assert.isFalse(
      matches(unset, null, null, '9h', null, today),
      'A reminder that is off is no hour'
    );
    Assert.areEqual(
      new List<String>{ 'para quinta 03/12 às 09:00' },
      LOBA_ApagarRegras.details(call),
      'The rep sees the hour he gave'
    );
    Assert.areEqual(
      new List<String>{ 'para quinta 03/12' },
      LOBA_ApagarRegras.details(unset)
    );
    Assert.areEqual(
      LOBA_ApagarRegras.KIND_TASK,
      LOBA_ApagarRegras.criteria('Task', null, null, null, today).kind
    );
    Assert.areEqual(
      LOBA_ApagarRegras.KIND_MEETING,
      LOBA_ApagarRegras.criteria('meeting', null, null, null, today).kind
    );
  }

  @IsTest
  static void shouldReadATasksReminderInTheZoneOfTheOrganisation() {
    LOBA_Config.setText(LOBA_Config.TIME_ZONE, 'America/New_York');
    // 14:00 UTC is 09:00 in New York; a reminder on another day than the due date shows no hour.
    Task call = task(
      '"ActivityDate":"2026-12-03","IsReminderSet":true,"ReminderDateTime":"2026-12-03T14:00:00.000+0000"'
    );
    Task dayBefore = task(
      '"ActivityDate":"2026-12-03","IsReminderSet":true,"ReminderDateTime":"2026-12-02T14:00:00.000+0000"'
    );
    Date today = Date.newInstance(2026, 12, 1);

    Assert.isTrue(matches(call, null, '03/12', '9h', null, today));
    Assert.isFalse(matches(call, null, '03/12', '14h', null, today));
    Assert.areEqual(
      new List<String>{ 'para quinta 03/12 às 09:00' },
      LOBA_ApagarRegras.details(call)
    );
    Assert.areEqual(
      new List<String>{ 'para quinta 03/12' },
      LOBA_ApagarRegras.details(dayBefore)
    );
  }

  @IsTest
  static void shouldReadTheWeekHeNamed() {
    Date wednesday = Date.newInstance(2026, 12, 2);

    Assert.areEqual(
      Date.newInstance(2026, 11, 23),
      firstOf(LOBA_ApagarRegras.weekOf('a semana passada', wednesday))
    );
    Assert.areEqual(
      Date.newInstance(2026, 12, 7),
      firstOf(LOBA_ApagarRegras.weekOf('para semana', wednesday)),
      'The words without «a», as the search keeps them'
    );
    Assert.areEqual(
      Date.newInstance(2026, 11, 30),
      firstOf(LOBA_ApagarRegras.weekOf('nesta semana', wednesday))
    );
    Assert.isNull(LOBA_ApagarRegras.weekOf('quinta', wednesday));
    Assert.isNull(LOBA_ApagarRegras.weekOf(null, wednesday));
  }

  private static Date firstOf(Set<Date> days) {
    Date first;
    for (Date day : days) {
      first = first == null || day < first ? day : first;
    }
    return first;
  }

  @IsTest
  static void shouldMatchTheMeetingsHourInTheZoneOfTheOrganisation() {
    LOBA_Config.setText(LOBA_Config.TIME_ZONE, 'America/New_York');
    Event visit = meeting(null);
    Date today = Date.newInstance(2026, 12, 1);

    Assert.isTrue(
      matches(visit, null, '03/12', '5h', null, today),
      '10:00 UTC is 05:00 in New York'
    );
    Assert.isFalse(matches(visit, null, null, '10h', null, today));
  }

  @IsTest
  static void shouldPutTheSoonestFirstAndATaskWithNoDateLast() {
    Task late = task('"ActivityDate":"2026-12-05"');
    Task none = task(null);
    Event early = meeting(null);
    Event later = meeting('"StartDateTime":"2026-12-04T09:00:00.000+0000"');

    List<SObject> merged = LOBA_AgendaProcura.byMoment(
      new List<Task>{ late, none },
      new List<Event>{ early, later }
    );

    Assert.areEqual(4, merged.size());
    Assert.isTrue(merged[0] === early, 'Thursday 10:00 first');
    Assert.isTrue(merged[1] === later, 'then Friday 09:00');
    Assert.isTrue(merged[2] === late, 'then the task due Saturday');
    Assert.isTrue(merged[3] === none, 'no date last');
  }

  // ─── How a record is described ───────────────────────────────────────

  @IsTest
  static void shouldDescribeATaskAndAMeeting_WithClientContactAndPlan() {
    Task call = task(
      '"ActivityDate":"2026-12-03","LOBA_Plano_Semana__c":"2026-W49",' +
        '"What":{"attributes":{"type":"Account"},"Name":"Hotel Sol"},' +
        '"Who":{"attributes":{"type":"Contact"},"Name":"Rita Sousa"}'
    );
    Event visit = meeting('"LOBA_Plano_Semana__c":"semana x"');

    Assert.areEqual(
      new List<String>{
        'para quinta 03/12',
        'cliente Hotel Sol',
        'contacto Rita Sousa',
        'do plano da semana de 30/11'
      },
      LOBA_ApagarRegras.details(call)
    );
    Assert.areEqual(
      new List<String>{ 'quinta 03/12 às 10:00' },
      LOBA_ApagarRegras.details(visit)
    );
    Assert.areEqual(
      new List<String>{ LOBA_ApagarTextos.NO_DATE },
      LOBA_ApagarRegras.details(task(null))
    );
  }

  @IsTest
  static void shouldNameTheKindInWords() {
    Assert.areEqual('a tarefa', LOBA_ApagarRegras.article(task(null)));
    Assert.areEqual('a reunião', LOBA_ApagarRegras.article(meeting(null)));
    Assert.areEqual('tarefa', LOBA_ApagarRegras.noun(task(null)));
    Assert.areEqual('reunião', LOBA_ApagarRegras.noun(meeting(null)));
    Assert.areEqual('', LOBA_ApagarRegras.subject(new Task()));
  }

  private static Boolean matches(
    SObject record,
    String tipo,
    String dia,
    String hora,
    String palavras,
    Date today
  ) {
    return LOBA_ApagarRegras.matches(
      record,
      LOBA_ApagarRegras.criteria(tipo, dia, hora, palavras, today)
    );
  }

  @IsTest
  static void shouldTakeAWholeWeek_WhenTheRepNamesAWeekInsteadOfADay() {
    // Wednesday 2 December 2026: its week starts on Monday 30 November, the next one on Monday 7 December.
    Date today = Date.newInstance(2026, 12, 2);

    LOBA_ApagarRegras.Criteria thisWeek = LOBA_ApagarRegras.criteria(
      null,
      'desta semana',
      null,
      null,
      today
    );
    LOBA_ApagarRegras.Criteria nextWeek = LOBA_ApagarRegras.criteria(
      'reunião',
      'da próxima semana',
      null,
      null,
      today
    );
    LOBA_ApagarRegras.Criteria oneDay = LOBA_ApagarRegras.criteria(
      null,
      'próxima segunda',
      null,
      null,
      today
    );

    Assert.areEqual(7, thisWeek.days.size());
    Assert.isTrue(thisWeek.days.contains(Date.newInstance(2026, 11, 30)));
    Assert.isTrue(thisWeek.days.contains(Date.newInstance(2026, 12, 6)));
    Assert.areEqual(7, nextWeek.days.size());
    Assert.isTrue(nextWeek.days.contains(Date.newInstance(2026, 12, 7)));
    Assert.isTrue(nextWeek.days.contains(Date.newInstance(2026, 12, 13)));
    Assert.isFalse(nextWeek.days.contains(Date.newInstance(2026, 12, 6)));
    Assert.isTrue(oneDay.days.contains(Date.newInstance(2026, 12, 7)));
    Assert.isFalse(oneDay.days.contains(Date.newInstance(2026, 12, 8)));
  }
}
