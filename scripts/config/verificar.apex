// Lists what is wrong with this org's LOBA configuration (LOBA_Config_Org__mdt), one line per problem.
// Run: sf apex run --file scripts/config/verificar.apex --target-org <alias>
List<String> problems = LOBA_ConfigVerificar.problems();
System.debug(LoggingLevel.ERROR, 'LOBA_CONFIG problemas: ' + problems.size());
for (String problem : problems) {
  System.debug(LoggingLevel.ERROR, 'LOBA_CONFIG ' + problem);
}
