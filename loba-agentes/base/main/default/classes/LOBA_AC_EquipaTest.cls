/**
 * Who lists the team's records (LOBA_AC_Equipa): the user who holds the custom permission LOBA_AC_Ver_Equipa,
 * through the permission set LOBA_Assistente_Comercial_Equipa. Both agents read this rule, so it is tested in the
 * base, without either of them.
 */
@IsTest
private class LOBA_AC_EquipaTest {
  /** The permission set that grants the custom permission LOBA_AC_Ver_Equipa. */
  private static final String TEAM_PERMISSION_SET = 'LOBA_Assistente_Comercial_Equipa';

  @IsTest
  static void shouldSeeOnlyHisOwn_WhenUserHasNoTeamPermission() {
    User rep = LOBA_AC_TestData.createUser('Standard User', null);

    System.runAs(rep) {
      Assert.isFalse(
        LOBA_AC_Equipa.seesTheTeam(),
        'A rep without the permission set lists his own records'
      );
    }
  }

  @IsTest
  static void shouldSeeTheTeam_WhenUserHoldsTheTeamPermissionSet() {
    User manager = LOBA_AC_TestData.createUser(
      'Standard User',
      TEAM_PERMISSION_SET
    );

    System.runAs(manager) {
      Assert.isTrue(
        LOBA_AC_Equipa.seesTheTeam(),
        'The permission set grants ' + LOBA_AC_Equipa.TEAM_PERMISSION
      );
    }
  }
}
