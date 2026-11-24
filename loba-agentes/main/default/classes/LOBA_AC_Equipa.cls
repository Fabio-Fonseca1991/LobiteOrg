/**
 * Who sees the whole team's records in the agents' lists (deals, proposals): a user with the custom permission
 * LOBA_AC_Ver_Equipa (permission set LOBA_Assistente_Comercial_Equipa, assigned to nobody by default); everyone else
 * is a rep and sees his own. View All Data is not the rule: in a client org most full users may have it, and it says
 * what a user can read, not that he manages a team. The permission only widens the lists from "mine" to "all I can
 * see": every query stays in user mode, so sharing still decides which records come.
 */
public with sharing class LOBA_AC_Equipa {
  /** API name of the custom permission that gives the team view. */
  public static final String TEAM_PERMISSION = 'LOBA_AC_Ver_Equipa';

  /**
   * @return True when the running user lists the team's records, false for a rep
   */
  public static Boolean seesTheTeam() {
    return FeatureManagement.checkPermission(TEAM_PERMISSION);
  }
}
