/**
 * Who sees the whole team's records in the agents' lists (deals, proposals): a user with View All Data, a System
 * Administrator; a rep sees his own. A user who may not read permission assignments (no View Setup and Configuration,
 * as the Minimum Access rep: Salesforce refuses him the query itself) is a rep.
 * Clone of LOBA_Equipa (Quotation Manager v28), 2026-11-18.
 */
public with sharing class LOBA_PR_Equipa {
  /**
   * @return True when the running user lists the team's records, false for a rep
   */
  public static Boolean seesTheTeam() {
    try {
      return [
          SELECT COUNT()
          FROM PermissionSetAssignment
          WHERE
            AssigneeId = :UserInfo.getUserId()
            AND PermissionSet.PermissionsViewAllData = TRUE
        ] > 0;
    } catch (System.SecurityException e) {
      return false;
    }
  }
}
