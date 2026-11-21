/**
 * Who sees the whole team's records in the agents' lists (deals, proposals): a user with View All Data, a System
 * Administrator; a rep sees his own. The check reads only the running user's own assignments, in system mode: a rep
 * without View Setup and Configuration (the Minimum Access rep) gets «no», not a refusal, and the catch below keeps
 * the old way out if Salesforce ever refuses the query.
 */
public with sharing class LOBA_Equipa {
  /**
   * @return True when the running user lists the team's records, false for a rep
   */
  public static Boolean seesTheTeam() {
    try {
      // System mode: a fact about the running user only (his own assignments, nothing is returned), which a rep
      // without View Setup could not read in user mode.
      return [
          SELECT COUNT()
          FROM PermissionSetAssignment
          WHERE
            AssigneeId = :UserInfo.getUserId()
            AND PermissionSet.PermissionsViewAllData = TRUE
          WITH SYSTEM_MODE
        ] > 0;
    } catch (System.SecurityException e) {
      return false;
    }
  }
}
