/**
 * Tests for LOBA_AC_AnularPlano, the action «LOBA AC Anular plano», as a rep, on events and tasks tagged with a plan
 * week and inserted by hand: the switch reads nothing; the week asked for (blank or «esta», «próxima», an ISO week, a
 * day); R29 (other weeks, done tasks, past visits and what the rep made or changed stay, the changed ones counted with the
 * 60 seconds); R30 (confirmar false deletes nothing and returns the token; a confirm without a token, with the token
 * of another kind or another user, or an unreadable one is refused with its own label; Ids that no longer qualify are not
 * deleted and are counted; the token never reaches a record by the week's name); the 250 Ids a token holds.
 */
@IsTest
private class LOBA_AC_AnularPlanoTest {
  private static final Date TODAY = LOBA_AC_DataHora.localDay(Datetime.now());
  private static final Date MONDAY = LOBA_AC_PlanoSemana.mondayOf(TODAY)
    .addDays(7);
  private static final String WEEK = LOBA_AC_PlanoSemana.isoWeek(MONDAY);
  private static final String NEXT_WEEK = LOBA_AC_PlanoSemana.isoWeek(
    MONDAY.addDays(7)
  );

  @TestSetup
  static void setup() {
    LOBA_AC_PlanoTestApoio.criarRep();
  }

  // ─── The switch and the limit ────────────────────────────────────────

  @IsTest
  static void shouldAnswerNotSwitchedOn_ReadingNothing_WhenTheSwitchIsOff() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.CAPABILITY_PLANNER, 'não');

    List<LOBA_AC_AnularPlano.Response> responses;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Integer queries = Limits.getQueries();
      responses = LOBA_AC_AnularPlano.anular(
        new List<LOBA_AC_AnularPlano.Request>{
          request(null, false, null),
          request(WEEK, true, 'x'),
          request(null, null, null),
          request(null, false, null),
          request(null, false, null)
        }
      );
      Assert.areEqual(queries, Limits.getQueries(), 'Nothing is read');
    }

    Assert.areEqual(5, responses.size(), 'One response per request');
    for (LOBA_AC_AnularPlano.Response response : responses) {
      Assert.isFalse(response.sucesso, 'Nothing cancelled');
      Assert.areEqual(
        System.Label.LOBA_AC_Plano_Desligado,
        response.erro,
        'The switch answer'
      );
      Assert.areEqual('', response.pedido, 'No token');
    }
  }

  @IsTest
  static void shouldAnswerOnlyThreeRequests_AndAskTheRestToRepeat() {
    switchOn();

    List<LOBA_AC_AnularPlano.Response> responses;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      responses = LOBA_AC_AnularPlano.anular(
        new List<LOBA_AC_AnularPlano.Request>{
          request(null, false, null),
          request(null, false, null),
          request(null, false, null),
          request(null, false, null),
          request(null, false, null)
        }
      );
    }

    Assert.areEqual(5, responses.size(), 'One response per request, in order');
    for (Integer i = 0; i < 3; i++) {
      Assert.areEqual(
        System.Label.LOBA_AC_Anular_SemPlanos,
        responses[i].resumo,
        'Answered'
      );
    }
    for (Integer i = 3; i < 5; i++) {
      Assert.areEqual(
        System.Label.LOBA_AC_Plano_PedidosDemais,
        responses[i].erro,
        'Asked to repeat'
      );
    }
  }

  // ─── The week asked for ──────────────────────────────────────────────

  @IsTest
  static void shouldFindTheWeek_FromTheRepsWords() {
    Date today = Date.newInstance(2030, 3, 6);

    Assert.areEqual('latest', LOBA_AC_AnularPlano.weekOf(null, today), 'Blank');
    Assert.areEqual(
      'latest',
      LOBA_AC_AnularPlano.weekOf('esta semana', today),
      'Esta'
    );
    Assert.areEqual(
      'latest',
      LOBA_AC_AnularPlano.weekOf('Esta', today),
      'Esta, any case'
    );
    Assert.areEqual(
      '2030-W11',
      LOBA_AC_AnularPlano.weekOf('a próxima semana', today),
      'Próxima'
    );
    Assert.areEqual(
      '2030-W10',
      LOBA_AC_AnularPlano.weekOf('semana de 07/03', today),
      'The words the assistant says: «semana de dd/MM»'
    );
    Assert.areEqual(
      '2030-W10',
      LOBA_AC_AnularPlano.weekOf('da semana de 2030-03-07', today),
      'The same with an ISO day'
    );
    Assert.areEqual(
      '2030-W11',
      LOBA_AC_AnularPlano.weekOf('proxima', today),
      'Without the accent'
    );
    Assert.areEqual(
      '2031-W02',
      LOBA_AC_AnularPlano.weekOf('2031-W02', today),
      'An ISO week as it is'
    );
    Assert.areEqual(
      '2030-W12',
      LOBA_AC_AnularPlano.weekOf('2030-03-20', today),
      'A day'
    );
    try {
      LOBA_AC_AnularPlano.weekOf('quando calhar', today);
      Assert.fail('Not a week');
    } catch (TypeException e) {
      Assert.isNotNull(e.getMessage(), 'The text is not a week or a day');
    }
  }

  @IsTest
  static void shouldAnswerTheWeekIsNotReadable_WithTheWordsTheRepSaid() {
    switchOn();

    LOBA_AC_AnularPlano.Response response;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      response = ask('quando calhar', false, null);
    }

    Assert.isFalse(response.sucesso, 'Not a week');
    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Anular_SemanaInvalida,
        new List<String>{ 'quando calhar' }
      ),
      response.erro,
      'Quoted'
    );
  }

  @IsTest
  static void shouldPreviewTheLatestPlanWithSomethingLeft_WhenNoWeekIsSaid() {
    switchOn();
    LOBA_AC_AnularPlano.Response blank;
    LOBA_AC_AnularPlano.Response esta;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      task('Esta semana', WEEK, MONDAY, 'Not Started');
      task('Semana seguinte', NEXT_WEEK, MONDAY.addDays(7), 'Not Started');
      blank = ask(null, false, null);
      esta = ask('esta semana', false, null);
    }

    Assert.areEqual(1, blank.tarefas, 'One task');
    Assert.isTrue(
      blank.resumo.contains(weekLabel(MONDAY.addDays(7))),
      'The later plan: ' + blank.resumo
    );
    Assert.areEqual(blank.resumo, esta.resumo, '«Esta semana» is the same');
  }

  @IsTest
  static void shouldFindThePlanOfADayAndOfNextWeek() {
    switchOn();
    LOBA_AC_AnularPlano.Response byDay;
    LOBA_AC_AnularPlano.Response byIso;
    LOBA_AC_AnularPlano.Response next;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      task('Desta', WEEK, MONDAY, 'Not Started');
      task('Da seguinte', NEXT_WEEK, MONDAY.addDays(7), 'Not Started');
      byDay = ask(String.valueOf(MONDAY.addDays(2)), false, null);
      byIso = ask(NEXT_WEEK, false, null);
      next = ask('próxima semana', false, null);
    }

    Assert.isTrue(byDay.resumo.contains(weekLabel(MONDAY)), byDay.resumo);
    Assert.isTrue(
      byIso.resumo.contains(weekLabel(MONDAY.addDays(7))),
      byIso.resumo
    );
    Assert.isTrue(
      next.resumo.contains(weekLabel(MONDAY)),
      'Next week is the week of today plus seven: ' + next.resumo
    );
  }

  // ─── R29 and R30: the preview ────────────────────────────────────────

  @IsTest
  static void shouldSayWhatWouldGo_DeleteNothing_AndReturnTheToken() {
    switchOn();
    LOBA_AC_AnularPlano.Response response;
    User rep = LOBA_AC_PlanoTestApoio.rep();
    System.runAs(rep) {
      visit('Visita futura', WEEK, MONDAY);
      task('Por fazer', WEEK, MONDAY, 'Not Started');
      task('Por fazer 2', WEEK, MONDAY.addDays(1), 'In Progress');

      response = ask(WEEK, false, null);
    }

    Assert.isTrue(response.sucesso, response.erro);
    Assert.areEqual(1, response.visitas, 'One visit would go');
    Assert.areEqual(2, response.tarefas, 'Two tasks would go');
    Assert.areEqual(
      String.format(
          System.Label.LOBA_AC_Anular_Previa,
          new List<String>{
            weekLabel(MONDAY),
            String.format(
              System.Label.LOBA_AC_Anular_E,
              new List<String>{
                String.format(
                  System.Label.LOBA_AC_Anular_VisitaFutura,
                  new List<String>{ '1' }
                ),
                String.format(
                  System.Label.LOBA_AC_Plano_Tarefas,
                  new List<String>{ '2' }
                )
              }
            )
          }
        ) +
        ' ' +
        System.Label.LOBA_AC_Anular_Confirmas,
      response.resumo,
      'The preview text'
    );
    LOBA_PR_Pedido.Partes parts = LOBA_PR_Pedido.parse(response.pedido);
    Assert.isTrue(parts.ok(), 'A readable token: ' + parts.erro);
    Assert.areEqual(LOBA_PR_Pedido.ANULAR_PLANO, parts.acao, 'Its own kind');
    Assert.areEqual(rep.Id, parts.utilizador, 'Made by this user');
    Assert.areEqual(
      1,
      ((List<Object>) parts.carga.get('e')).size(),
      'The visit Id'
    );
    Assert.areEqual(
      2,
      ((List<Object>) parts.carga.get('t')).size(),
      'The task Ids'
    );
    Assert.areEqual(
      WEEK,
      (String) ((List<Object>) parts.carga.get('s'))[0],
      'The week'
    );
    Assert.areEqual(
      1,
      [SELECT COUNT() FROM Event WHERE Subject = 'Visita futura'],
      'Nothing deleted'
    );
    Assert.areEqual(
      2,
      [SELECT COUNT() FROM Task WHERE LOBA_Plano_Semana__c = :WEEK],
      'Nothing deleted'
    );
  }

  @IsTest
  static void shouldKeepWhatIsNotTheAgentsToCancel() {
    switchOn();
    LOBA_AC_AnularPlano.Response response;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      visit('Vai', WEEK, MONDAY);
      task('Vai também', WEEK, MONDAY, 'Not Started');
      task('Feita', WEEK, MONDAY, 'Completed');
      visit('Visita passada', WEEK, TODAY.addDays(-3));
      task('Outra semana', NEXT_WEEK, MONDAY.addDays(7), 'Not Started');
      insert new Task(
        Subject = 'À mão',
        ActivityDate = MONDAY,
        Status = 'Not Started'
      );
      insert new Event(
        Subject = 'Reunião à mão',
        StartDateTime = LOBA_AC_DataHora.inZone(
          MONDAY,
          Time.newInstance(15, 0, 0, 0)
        ),
        DurationInMinutes = 30
      );

      response = ask(WEEK, false, null);
    }

    Assert.areEqual(1, response.visitas, 'Only the future visit');
    Assert.areEqual(1, response.tarefas, 'Only the open task');
    Assert.isFalse(
      response.resumo.contains(
        System.Label.LOBA_AC_Anular_AlteradoUm.substringBefore('{0}')
      ),
      'Nothing the rep changed'
    );
  }

  @IsTest
  static void shouldCountWhatTheRepChangedAfterTheSchedule_AndKeepIt() {
    switchOn();
    LOBA_AC_AnularPlano.Response response;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      visit('Intacta', WEEK, MONDAY);
      Event moved = visit('Mexida', WEEK, MONDAY.addDays(1));
      Task edited = task('Editada', WEEK, MONDAY, 'Not Started');
      Test.setCreatedDate(moved.Id, Datetime.now().addMinutes(-30));
      Test.setCreatedDate(edited.Id, Datetime.now().addMinutes(-30));

      response = ask(WEEK, false, null);
    }

    Assert.areEqual(1, response.visitas, 'Only the intact visit');
    Assert.areEqual(0, response.tarefas, 'The edited task stays');
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_AC_Anular_AlteradoVarios,
          new List<String>{
            String.format(
              System.Label.LOBA_AC_Anular_E,
              new List<String>{
                String.format(
                  System.Label.LOBA_AC_Plano_Visita,
                  new List<String>{ '1' }
                ),
                String.format(
                  System.Label.LOBA_AC_Plano_Tarefa,
                  new List<String>{ '1' }
                )
              }
            )
          }
        )
      ),
      response.resumo
    );
  }

  @IsTest
  static void shouldSayThereIsNothingToCancel_WhenOnlyWhatTheRepChangedIsLeft() {
    switchOn();
    LOBA_AC_AnularPlano.Response one;
    LOBA_AC_AnularPlano.Response several;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      Task edited = task(
        'Editada',
        NEXT_WEEK,
        MONDAY.addDays(7),
        'Not Started'
      );
      Test.setCreatedDate(edited.Id, Datetime.now().addMinutes(-30));
      Task alsoEdited = task('Mexida', WEEK, MONDAY, 'Not Started');
      Task another = task('Outra', WEEK, MONDAY, 'Not Started');
      Test.setCreatedDate(alsoEdited.Id, Datetime.now().addMinutes(-30));
      Test.setCreatedDate(another.Id, Datetime.now().addMinutes(-30));

      one = ask(NEXT_WEEK, false, null);
      several = ask(WEEK, false, null);
    }

    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Anular_SoAlterado,
        new List<String>{
          weekLabel(MONDAY.addDays(7)),
          String.format(
            System.Label.LOBA_AC_Plano_Tarefa,
            new List<String>{ '1' }
          )
        }
      ),
      one.resumo,
      'One stays'
    );
    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Anular_SoAlterados,
        new List<String>{
          weekLabel(MONDAY),
          String.format(
            System.Label.LOBA_AC_Plano_Tarefas,
            new List<String>{ '2' }
          )
        }
      ),
      several.resumo,
      'Several stay'
    );
    Assert.areEqual('', one.pedido, 'Nothing to confirm');
    Assert.areEqual('', several.pedido, 'Nothing to confirm');
  }

  @IsTest
  static void shouldSayThereIsNothingToCancel_WhenTheWeekHasNothingLeft() {
    switchOn();
    LOBA_AC_AnularPlano.Response response;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      task('Feita', WEEK, MONDAY, 'Completed');
      response = ask(WEEK, false, null);
    }

    Assert.isTrue(response.sucesso, 'Not an error');
    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Anular_NadaAAnular,
        new List<String>{ weekLabel(MONDAY) }
      ),
      response.resumo,
      'Nothing left'
    );
    Assert.areEqual('', response.pedido, 'No token');
  }

  @IsTest
  static void shouldTellTheRepThereIsNoPlan_WhenNoPlanHasAnythingLeft() {
    switchOn();
    LOBA_AC_AnularPlano.Response response;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      response = ask(null, false, null);
    }

    Assert.isTrue(response.sucesso, 'Not an error');
    Assert.areEqual(
      System.Label.LOBA_AC_Anular_SemPlanos,
      response.resumo,
      'No plan'
    );
  }

  @IsTest
  static void shouldHoldAtMost250Ids_AndSayTheRestIsLeft() {
    switchOn();
    LOBA_AC_AnularPlano.Response response;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      List<Task> many = new List<Task>();
      for (Integer i = 0; i < 251; i++) {
        many.add(
          new Task(
            Subject = 'T' + i,
            ActivityDate = MONDAY,
            Status = 'Not Started',
            LOBA_Plano_Semana__c = WEEK
          )
        );
      }
      insert many;

      response = ask(WEEK, false, null);
    }

    Assert.areEqual(250, response.tarefas, 'The token holds 250');
    Assert.isTrue(
      response.resumo.contains(
        String.format(
          System.Label.LOBA_AC_Anular_Limite,
          new List<String>{ '250' }
        )
      ),
      response.resumo
    );
    Assert.areEqual(
      250,
      ((List<Object>) LOBA_PR_Pedido.parse(response.pedido).carga.get('t'))
        .size(),
      'Ids in the token'
    );
  }

  // ─── R30: the confirmation ───────────────────────────────────────────

  @IsTest
  static void shouldDeleteWhatThePreviewShowed_AndAnswerWithTheCounts() {
    switchOn();
    LOBA_AC_AnularPlano.Response preview;
    LOBA_AC_AnularPlano.Response done;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      visit('Visita', WEEK, MONDAY);
      task('Por fazer', WEEK, MONDAY, 'Not Started');
      task('Feita', WEEK, MONDAY, 'Completed');
      task('Outra semana', NEXT_WEEK, MONDAY.addDays(7), 'Not Started');
      insert new Task(
        Subject = 'À mão',
        ActivityDate = MONDAY,
        Status = 'Not Started'
      );
      preview = ask(WEEK, false, null);

      done = ask(null, true, preview.pedido);

      Assert.areEqual(
        0,
        [SELECT COUNT() FROM Event WHERE Subject = 'Visita'],
        'The visit is gone'
      );
      Assert.areEqual(
        0,
        [SELECT COUNT() FROM Task WHERE Subject = 'Por fazer'],
        'The task is gone'
      );
      Assert.areEqual(
        1,
        [SELECT COUNT() FROM Task WHERE Subject = 'Feita'],
        'Done stays'
      );
      Assert.areEqual(
        1,
        [SELECT COUNT() FROM Task WHERE Subject = 'Outra semana'],
        'Another week stays'
      );
      Assert.areEqual(
        1,
        [SELECT COUNT() FROM Task WHERE Subject = 'À mão'],
        'His own stays'
      );
    }

    Assert.isTrue(done.sucesso, done.erro);
    Assert.areEqual(1, done.visitas, 'One visit deleted');
    Assert.areEqual(1, done.tarefas, 'One task deleted');
    Assert.areEqual('', done.pedido, 'No token after a confirm');
    Assert.areEqual(
      String.format(
        System.Label.LOBA_AC_Anular_Apaguei,
        new List<String>{
          weekLabel(MONDAY),
          String.format(
            System.Label.LOBA_AC_Anular_E,
            new List<String>{
              String.format(
                System.Label.LOBA_AC_Anular_VisitaFutura,
                new List<String>{ '1' }
              ),
              String.format(
                System.Label.LOBA_AC_Plano_Tarefa,
                new List<String>{ '1' }
              )
            }
          )
        }
      ),
      done.resumo,
      'What was deleted'
    );
  }

  @IsTest
  static void shouldRefuseAConfirmWithoutAToken_OrWithOneOfAnotherKindOrUser() {
    switchOn();
    User rep = LOBA_AC_PlanoTestApoio.rep();
    User other = LOBA_AC_PlanoTestApoio.outro();
    List<LOBA_AC_AnularPlano.Response> answers = new List<LOBA_AC_AnularPlano.Response>();
    System.runAs(rep) {
      String otherKind = LOBA_PR_Pedido.build(
        LOBA_PR_Pedido.APAGAR,
        null,
        null,
        null
      );
      String otherUser = LOBA_PR_Pedido.build(
        LOBA_PR_Pedido.ANULAR_PLANO,
        null,
        null,
        other.Id,
        new Map<String, Object>{
          's' => new List<String>{ WEEK },
          'e' => new List<String>(),
          't' => new List<String>()
        },
        null
      );
      task('Por fazer', WEEK, MONDAY, 'Not Started');
      answers.add(ask(WEEK, true, null));
      answers.add(ask(WEEK, true, otherKind));
      answers.add(ask(WEEK, true, otherUser));
      answers.add(ask(WEEK, true, 'isto não é um pedido'));
      Assert.areEqual(
        1,
        [SELECT COUNT() FROM Task WHERE Subject = 'Por fazer'],
        'Nothing deleted by the week name'
      );
    }

    Assert.areEqual(
      System.Label.LOBA_AC_Anular_PedidoNenhum,
      answers[0].erro,
      'No token'
    );
    Assert.areEqual(
      System.Label.LOBA_AC_Anular_PedidoOutraCoisa,
      answers[1].erro,
      'Another kind'
    );
    Assert.areEqual(
      System.Label.LOBA_AC_Anular_PedidoOutraPessoa,
      answers[2].erro,
      'Another user'
    );
    Assert.areEqual(
      System.Label.LOBA_AC_Anular_PedidoInvalido,
      answers[3].erro,
      'Unreadable'
    );
    for (LOBA_AC_AnularPlano.Response answer : answers) {
      Assert.isFalse(answer.sucesso, 'Refused');
      Assert.areEqual('', answer.pedido, 'No token back');
    }
  }

  @IsTest
  static void shouldRefuseATokenWithoutAWeekOrWithAnIdThatIsNotOne() {
    switchOn();
    LOBA_AC_AnularPlano.Response first;
    LOBA_AC_AnularPlano.Response second;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      String noWeek = LOBA_PR_Pedido.build(
        LOBA_PR_Pedido.ANULAR_PLANO,
        null,
        null,
        new Map<String, Object>{
          'e' => new List<String>(),
          't' => new List<String>()
        }
      );
      String badId = LOBA_PR_Pedido.build(
        LOBA_PR_Pedido.ANULAR_PLANO,
        null,
        null,
        new Map<String, Object>{
          's' => new List<String>{ WEEK },
          'e' => new List<String>{ 'não-é-um-id' },
          't' => new List<String>()
        }
      );
      first = ask(null, true, noWeek);
      second = ask(null, true, badId);
    }

    Assert.areEqual(
      System.Label.LOBA_AC_Anular_PedidoInvalido,
      first.erro,
      'No week'
    );
    Assert.areEqual(
      System.Label.LOBA_AC_Anular_PedidoInvalido,
      second.erro,
      'Not an Id'
    );
  }

  @IsTest
  static void shouldDeleteOnlyTheIdsThatStillQualify_AndCountTheOthers() {
    switchOn();
    LOBA_AC_AnularPlano.Response done;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      task('Vai 1', WEEK, MONDAY, 'Not Started');
      task('Vai 2', WEEK, MONDAY, 'Not Started');
      Task finished = task('Entretanto feita', WEEK, MONDAY, 'Not Started');
      Task edited = task('Entretanto mexida', WEEK, MONDAY, 'Not Started');
      Task vanished = task('Entretanto apagada', WEEK, MONDAY, 'Not Started');
      Event passed = visit('Entretanto passou', WEEK, MONDAY);
      LOBA_AC_AnularPlano.Response preview = ask(WEEK, false, null);
      Assert.areEqual(5, preview.tarefas, 'Five tasks in the token');
      // After the preview: one is done, one edited, one deleted, one visit already started, one new task arrives.
      finished.Status = 'Completed';
      update finished;
      Test.setCreatedDate(edited.Id, Datetime.now().addMinutes(-30));
      delete vanished;
      passed.DurationInMinutes = null;
      passed.StartDateTime = Datetime.now().addHours(-3);
      passed.EndDateTime = Datetime.now().addHours(-2);
      update passed;
      task('Chegou depois', WEEK, MONDAY, 'Not Started');

      done = ask(null, true, preview.pedido);

      Assert.areEqual(
        0,
        [SELECT COUNT() FROM Task WHERE Subject IN ('Vai 1', 'Vai 2')],
        'The two that still qualify go'
      );
      Assert.areEqual(
        1,
        [SELECT COUNT() FROM Task WHERE Subject = 'Entretanto feita'],
        'Done stays'
      );
      Assert.areEqual(
        1,
        [SELECT COUNT() FROM Task WHERE Subject = 'Entretanto mexida'],
        'Edited stays'
      );
      Assert.areEqual(
        1,
        [SELECT COUNT() FROM Task WHERE Subject = 'Chegou depois'],
        'Not in the token: stays'
      );
      Assert.areEqual(
        1,
        [SELECT COUNT() FROM Event WHERE Subject = 'Entretanto passou'],
        'Past visit stays'
      );
    }

    Assert.isTrue(done.sucesso, done.erro);
    Assert.areEqual(2, done.tarefas, 'Two deleted');
    Assert.areEqual(0, done.visitas, 'No visit deleted');
    Assert.isTrue(
      done.resumo.contains(
        String.format(
          System.Label.LOBA_AC_Anular_JaNaoServem,
          new List<String>{ '4' }
        )
      ),
      'Four no longer qualified: ' + done.resumo
    );
  }

  @IsTest
  static void shouldNotDeleteWhatIsNotTheRepsOrNotTagged_EvenWhenTheTokenNamesIt() {
    switchOn();
    User rep = LOBA_AC_PlanoTestApoio.rep();
    User other = LOBA_AC_PlanoTestApoio.outro();
    Task others;
    LOBA_AC_AnularPlano.Response done;
    System.runAs(rep) {
      Task untagged = new Task(
        Subject = 'Sem etiqueta',
        ActivityDate = MONDAY,
        Status = 'Not Started'
      );
      insert untagged;
      Task otherWeek = task(
        'De outra semana',
        NEXT_WEEK,
        MONDAY.addDays(7),
        'Not Started'
      );
      others = new Task(
        Subject = 'Do colega',
        ActivityDate = MONDAY,
        Status = 'Not Started',
        OwnerId = other.Id,
        LOBA_Plano_Semana__c = WEEK
      );
      System.runAs(other) {
        insert others;
      }
      String forged = LOBA_PR_Pedido.build(
        LOBA_PR_Pedido.ANULAR_PLANO,
        null,
        null,
        new Map<String, Object>{
          's' => new List<String>{ WEEK },
          'e' => new List<String>(),
          't' => new List<String>{
            String.valueOf(untagged.Id),
            String.valueOf(otherWeek.Id),
            String.valueOf(others.Id)
          }
        }
      );

      done = ask(null, true, forged);

      Assert.areEqual(
        1,
        [SELECT COUNT() FROM Task WHERE Subject = 'Sem etiqueta'],
        'Untagged stays'
      );
      Assert.areEqual(
        1,
        [SELECT COUNT() FROM Task WHERE Subject = 'De outra semana'],
        'A week the token does not name stays'
      );
    }

    Assert.areEqual(
      1,
      [SELECT COUNT() FROM Task WHERE Id = :others.Id],
      'A colleague task stays'
    );
    Assert.isTrue(done.sucesso, done.erro);
    Assert.areEqual(0, done.tarefas, 'Nothing deleted');
    Assert.isTrue(
      done.resumo.startsWith(System.Label.LOBA_AC_Anular_NadaParaApagar),
      done.resumo
    );
    Assert.isTrue(
      done.resumo.contains(
        String.format(
          System.Label.LOBA_AC_Anular_JaNaoServem,
          new List<String>{ '3' }
        )
      ),
      'Counts what no longer qualified: ' + done.resumo
    );
  }

  @IsTest
  static void shouldSayOneIdNoLongerQualifies_InTheSingular() {
    switchOn();
    LOBA_AC_AnularPlano.Response done;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      task('Fica', WEEK, MONDAY, 'Not Started');
      Task finished = task('Feita entretanto', WEEK, MONDAY, 'Not Started');
      LOBA_AC_AnularPlano.Response preview = ask(WEEK, false, null);
      finished.Status = 'Completed';
      update finished;

      done = ask(null, true, preview.pedido);
    }

    Assert.isTrue(
      done.resumo.contains(System.Label.LOBA_AC_Anular_JaNaoServe),
      done.resumo
    );
    Assert.areEqual(1, done.tarefas, 'One deleted');
  }

  @IsTest
  static void shouldDeleteForTwoRequestsInOneCall_EachWithItsOwnToken() {
    switchOn();
    List<LOBA_AC_AnularPlano.Response> done;
    System.runAs(LOBA_AC_PlanoTestApoio.rep()) {
      task('Desta', WEEK, MONDAY, 'Not Started');
      task('Da seguinte', NEXT_WEEK, MONDAY.addDays(7), 'Not Started');
      String first = ask(WEEK, false, null).pedido;
      String second = ask(NEXT_WEEK, false, null).pedido;

      Integer statements = Limits.getDmlStatements();
      done = LOBA_AC_AnularPlano.anular(
        new List<LOBA_AC_AnularPlano.Request>{
          request(null, true, first),
          request(null, true, second)
        }
      );

      Assert.areEqual(
        statements + 1,
        Limits.getDmlStatements(),
        'One delete for both'
      );
    }

    Assert.areEqual(1, done[0].tarefas, 'First');
    Assert.areEqual(1, done[1].tarefas, 'Second');
    Assert.isTrue(done[0].resumo.contains(weekLabel(MONDAY)), done[0].resumo);
    Assert.isTrue(
      done[1].resumo.contains(weekLabel(MONDAY.addDays(7))),
      done[1].resumo
    );
  }

  // ─── changedByRep ────────────────────────────────────────────────────

  @IsTest
  static void shouldTreatASaveWithin60SecondsAsTheAgentsOwn() {
    Datetime created = Datetime.newInstanceGmt(2030, 3, 4, 10, 0, 0);

    Assert.isFalse(
      LOBA_AC_AnularPlano.changedByRep(created, created),
      'Same save'
    );
    Assert.isFalse(
      LOBA_AC_AnularPlano.changedByRep(created, created.addSeconds(60)),
      '60 seconds is still the agent'
    );
    Assert.isTrue(
      LOBA_AC_AnularPlano.changedByRep(created, created.addSeconds(61)),
      '61 seconds is the rep'
    );
    Assert.isFalse(
      LOBA_AC_AnularPlano.changedByRep(null, created),
      'No creation date'
    );
    Assert.isFalse(
      LOBA_AC_AnularPlano.changedByRep(created, null),
      'No change date'
    );
  }

  // ─── Helpers ─────────────────────────────────────────────────────────

  private static void switchOn() {
    LOBA_AC_Config.overrides.put(LOBA_AC_Config.CAPABILITY_PLANNER, 'sim');
  }

  private static LOBA_AC_AnularPlano.Request request(
    String week,
    Boolean confirm,
    String token
  ) {
    LOBA_AC_AnularPlano.Request request = new LOBA_AC_AnularPlano.Request();
    request.semana = week;
    request.confirmar = confirm;
    request.pedido = token;
    return request;
  }

  private static LOBA_AC_AnularPlano.Response ask(
    String week,
    Boolean confirm,
    String token
  ) {
    return LOBA_AC_AnularPlano.anular(
      new List<LOBA_AC_AnularPlano.Request>{ request(week, confirm, token) }
    )[0];
  }

  /** «semana 50 · 07 a 11/12/2026» for the week that starts on a Monday. */
  private static String weekLabel(Date monday) {
    LOBA_AC_PlanoSemana stub = new LOBA_AC_PlanoSemana();
    stub.semana = LOBA_AC_PlanoSemana.isoWeek(monday);
    stub.inicio = monday;
    stub.fim = monday.addDays(4);
    return LOBA_AC_PlanoSemanaTexto.weekLabel(stub);
  }

  /** A future visit of the rep on a day, tagged with a plan week (inserted). */
  private static Event visit(String subject, String week, Date day) {
    Event meeting = new Event(
      Subject = subject,
      StartDateTime = LOBA_AC_DataHora.inZone(
        day,
        Time.newInstance(10, 0, 0, 0)
      ),
      DurationInMinutes = 60,
      LOBA_Plano_Semana__c = week
    );
    insert meeting;
    return meeting;
  }

  /** A task of the rep, tagged with a plan week (inserted). */
  private static Task task(
    String subject,
    String week,
    Date due,
    String status
  ) {
    Task planned = new Task(
      Subject = subject,
      ActivityDate = due,
      Status = status,
      LOBA_Plano_Semana__c = week
    );
    insert planned;
    return planned;
  }
}
