/**
 * Tests for the test users' permissions (LOBA_AC_TestPerfis, through LOBA_AC_TestData).
 */
@IsTest
private class LOBA_AC_TestPerfisTest {
  @IsTest
  static void shouldLetATestUserCreateEditAndDeleteTasksAndEvents() {
    User rep = LOBA_AC_TestData.createUser(
      'Standard User',
      'LOBA_Assistente_Comercial'
    );

    LOBA_AC_TestData.grantActivities(rep.Id);

    Integer granted = [
      SELECT COUNT()
      FROM PermissionSetAssignment
      WHERE
        AssigneeId = :rep.Id
        AND PermissionSet.PermissionsEditTask = TRUE
        AND PermissionSet.PermissionsEditEvent = TRUE
        AND PermissionSet.Name LIKE 'LOBA_AC_Teste_Atividades%'
    ];
    Assert.areEqual(1, granted, 'The test-only set is assigned');
    System.runAs(rep) {
      Task task = new Task(Subject = 'Tarefa de teste');
      insert task;
      task.Subject = 'Tarefa alterada';
      update task;
      delete task;
      Event meeting = new Event(
        Subject = 'Reunião de teste',
        ActivityDateTime = Datetime.now().addDays(1),
        DurationInMinutes = 30
      );
      insert meeting;
      meeting.Subject = 'Reunião alterada';
      update meeting;
      delete meeting;
      Assert.areEqual(0, [SELECT COUNT() FROM Task WHERE OwnerId = :rep.Id]);
      Assert.areEqual(0, [SELECT COUNT() FROM Event WHERE OwnerId = :rep.Id]);
    }
  }

  @IsTest
  static void shouldFindAProfileByItsTranslatedName() {
    Assert.isNotNull(LOBA_AC_TestData.profileId('Standard User'));
    Assert.isNotNull(LOBA_AC_TestData.profileId('System Administrator'));
    try {
      LOBA_AC_TestData.profileId('Perfil Que Nao Existe');
      Assert.fail('An unknown profile must throw');
    } catch (IllegalArgumentException e) {
      Assert.isTrue(e.getMessage().contains('Perfil'), e.getMessage());
    }
  }
}
