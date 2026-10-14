// Deletes every Passo 1 sample account (both LOBA record types).
List<Account> accs = [SELECT Id FROM Account WHERE RecordType.DeveloperName IN ('LOBA_Entidade', 'LOBA_Estabelecimento')];
delete accs;
System.debug('RESULT deleted ' + accs.size());
