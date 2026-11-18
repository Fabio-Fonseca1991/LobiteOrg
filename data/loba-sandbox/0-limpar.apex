// Assistente Comercial LOBA, sandbox agentsdev: removes ONLY the fictional demo records of 1-dados-exemplo.apex
// (accounts whose Site (Local da conta) is the marker below, and everything under them). Touches no LOBA record.
// Run: sf apex run --file data/loba-sandbox/0-limpar.apex --target-org loba
String MARCA = '[Demo Assistente Comercial]';
List<Account> contas = [SELECT Id FROM Account WHERE Site = :MARCA];
Set<Id> contaIds = new Map<Id, Account>(contas).keySet();
Set<Id> negocioIds = new Map<Id, Opportunity>(
    [SELECT Id FROM Opportunity WHERE AccountId IN :contaIds]
  )
  .keySet();
delete [SELECT Id FROM EmailMessage WHERE RelatedToId IN :negocioIds];
delete [SELECT Id FROM Task WHERE WhatId IN :negocioIds OR WhatId IN :contaIds];
delete [
  SELECT Id
  FROM Event
  WHERE WhatId IN :negocioIds OR WhatId IN :contaIds
];
delete [SELECT Id FROM Opportunity WHERE Id IN :negocioIds];
delete [SELECT Id FROM Contact WHERE AccountId IN :contaIds];
delete contas;
System.debug(
  LoggingLevel.ERROR,
  'RESULT removidas ' +
    contas.size() +
    ' contas de demonstração e ' +
    negocioIds.size() +
    ' oportunidades'
);
