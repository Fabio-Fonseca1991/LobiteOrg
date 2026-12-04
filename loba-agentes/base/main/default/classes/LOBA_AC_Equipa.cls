/**
 * Who sees the whole team's records in the agents' lists (deals, proposals): a user with the custom permission
 * LOBA_AC_Ver_Equipa (permission set LOBA_Assistente_Comercial_Equipa); everyone else is a rep and sees his own. The
 * package install also gives the permission to profiles: for admins only (the CLI default, the one to use) to System
 * Administrator, for all users to every profile; an org that wants its administrators to see their own takes it off
 * that profile (docs/produto/instalar-num-cliente.md). View All Data is not the rule: in a client org most full users
 * may have it, and it says what a user can read, not that he manages a team. The permission only widens the lists
 * from "mine" to "all I can see": every query stays in user mode, so sharing still decides which records come.
 */
public with sharing class LOBA_AC_Equipa {
  /** API name of the custom permission that gives the team view. */
  public static final String TEAM_PERMISSION = 'LOBA_AC_Ver_Equipa';

  /**
   * Tests only: fixes the answer of seesTheTeam. Null (always outside tests): the platform decides. The custom
   * permission does not depend on the test alone: an install for admins only gives it to the System Administrator
   * profile, an install for all users to every profile (and the build of a package that depends on the base installs
   * it that way). A test whose premise is "this user has no team view" sets false, so it gives the same result in every
   * org; LOBA_AC_EquipaTest proves the platform rule itself.
   */
  @TestVisible
  private static Boolean teamViewForTests;

  /**
   * @return True when the running user lists the team's records, false for a rep
   */
  public static Boolean seesTheTeam() {
    if (teamViewForTests != null) {
      return teamViewForTests;
    }
    return FeatureManagement.checkPermission(TEAM_PERMISSION);
  }
}
