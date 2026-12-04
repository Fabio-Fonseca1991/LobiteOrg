/**
 * Test users' profiles and permissions for the Assistente Comercial: the profile by its English name or its translation,
 * and the permissions to create, edit and delete tasks and events. LOBA_AC_TestData hands both on, so the tests keep
 * calling it.
 */
@IsTest
public class LOBA_AC_TestPerfis {
  /** Profile names Salesforce shows for a standard profile in English, European and Brazilian Portuguese. */
  private static final Map<String, Set<String>> TRANSLATED = new Map<String, Set<String>>{
    'Standard User' => new Set<String>{
      'Standard User',
      'Utilizador padrão',
      'Usuário padrão'
    },
    'System Administrator' => new Set<String>{
      'System Administrator',
      'Administrador do sistema'
    }
  };

  /**
   * A profile's Id by its English name or its translation; for Standard User, any standard Salesforce profile without
   * admin permissions when no name matches.
   * @param profileName English profile name
   * @return The profile Id
   */
  public static Id profileId(String profileName) {
    Set<String> names = TRANSLATED.get(profileName) ??
      new Set<String>{ profileName };
    List<Profile> profiles = [
      SELECT Id
      FROM Profile
      WHERE Name IN :names
      LIMIT 1
    ];
    if (profiles.isEmpty() && profileName == 'Standard User') {
      profiles = [
        SELECT Id
        FROM Profile
        WHERE
          UserType = 'Standard'
          AND UserLicense.Name = 'Salesforce'
          AND PermissionsModifyAllData = FALSE
          AND PermissionsViewAllData = FALSE
          AND PermissionsCustomizeApplication = FALSE
        ORDER BY CreatedDate
        LIMIT 1
      ];
    }
    if (profiles.isEmpty()) {
      throw new IllegalArgumentException(
        'Perfil não encontrado: ' + profileName
      );
    }
    return profiles[0].Id;
  }

  /**
   * Makes sure a test user can create, edit and delete tasks and events, whatever its profile gives: a test-only
   * permission set with Edit Tasks and Edit Events, assigned inside System.runAs (a user and a setup record in one
   * transaction would be MIXED_DML otherwise). The package's own permission sets carry no user permissions.
   * @param userId The test user
   */
  public static void grantActivities(Id userId) {
    String unique = String.valueOf(Crypto.getRandomInteger()).remove('-');
    PermissionSet grant = new PermissionSet(
      Name = 'LOBA_AC_Teste_Atividades_' + unique,
      Label = 'LOBA AC Teste Atividades ' + unique,
      PermissionsEditTask = true,
      PermissionsEditEvent = true
    );
    System.runAs(new User(Id = UserInfo.getUserId())) {
      insert grant;
      insert new PermissionSetAssignment(
        AssigneeId = userId,
        PermissionSetId = grant.Id
      );
    }
  }
}
