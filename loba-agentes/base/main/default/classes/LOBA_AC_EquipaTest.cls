/**
 * Who lists the team's records (LOBA_AC_Equipa): the user who holds the custom permission LOBA_AC_Ver_Equipa,
 * through the permission set LOBA_Assistente_Comercial_Equipa or a profile the install gave it to. Both agents read
 * this rule, so it is tested in the base, without either of them. The profiles' grant depends on how the base was
 * installed (for admins only: System Administrator; for all users: every profile; deployed from source: none), so the
 * tests compare with what the user's profile grants: where nothing grants it (the base's own build, a source deploy)
 * they prove that a user without the set, an administrator included, has no team view.
 */
@IsTest
private class LOBA_AC_EquipaTest {
  /** The permission set that grants the custom permission LOBA_AC_Ver_Equipa. */
  private static final String TEAM_PERMISSION_SET = 'LOBA_Assistente_Comercial_Equipa';

  @IsTest
  static void shouldSeeOnlyHisOwn_WhenUserHasNoTeamPermission() {
    User rep = LOBA_AC_TestData.createUser('Standard User', null);
    Boolean profileGrants = LOBA_AC_TestPerfis.profileGrants(
      rep.ProfileId,
      LOBA_AC_Equipa.TEAM_PERMISSION
    );

    System.runAs(rep) {
      Assert.areEqual(
        profileGrants,
        LOBA_AC_Equipa.seesTheTeam(),
        'Without the permission set, only his profile can give the team view'
      );
    }
  }

  @IsTest
  static void shouldNotSeeTheTeam_FromViewAllDataAlone() {
    // View All Data lets an administrator read every record; it does not make him the team's manager.
    User administrator = LOBA_AC_TestData.createUser(
      'System Administrator',
      null
    );
    Boolean profileGrants = LOBA_AC_TestPerfis.profileGrants(
      administrator.ProfileId,
      LOBA_AC_Equipa.TEAM_PERMISSION
    );

    System.runAs(administrator) {
      Assert.areEqual(
        profileGrants,
        LOBA_AC_Equipa.seesTheTeam(),
        'View All Data alone is not the team view: only the custom permission is'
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

  @IsTest
  static void shouldGiveTheTestsAnswer_WhenATestFixesIt() {
    User manager = LOBA_AC_TestData.createUser(
      'Standard User',
      TEAM_PERMISSION_SET
    );

    System.runAs(manager) {
      LOBA_AC_Equipa.teamViewForTests = false;
      Assert.isFalse(LOBA_AC_Equipa.seesTheTeam(), 'Fixed to no');
      LOBA_AC_Equipa.teamViewForTests = null;
      Assert.isTrue(LOBA_AC_Equipa.seesTheTeam(), 'The platform again');
    }
  }
}
