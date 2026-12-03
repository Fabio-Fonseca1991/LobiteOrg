// Empties from the Recycle Bin what a demo reload deleted: the opportunities flagged 'Histórico simulado (Passo 3)'
// (their lines, quotes, roles, tasks, meetings and alerts go with them), the fictional contacts and the emails with
// them (@exemplo.invalid). Nothing else in the bin is touched.
// PERMANENT. The deleted history is the way back after a failed reload: run this only before a reload (to free the
// storage the reload needs) or after the new load has passed its checks.
// Usage: sf apex run --file scripts/demo/esvaziar-reciclagem.apex --target-org <alias>
List<Opportunity> os = new List<Opportunity>();
for (Opportunity o : [SELECT Id, Description FROM Opportunity WHERE IsDeleted = true ALL ROWS]) {
    if (o.Description != null && o.Description.startsWith('Histórico simulado (Passo 3)')) { os.add(o); }
}
List<Contact> cs = [SELECT Id FROM Contact WHERE IsDeleted = true AND Email LIKE '%@exemplo.invalid' ALL ROWS];
List<EmailMessage> es = [SELECT Id FROM EmailMessage WHERE IsDeleted = true
    AND (FromAddress LIKE '%@exemplo.invalid' OR ToAddress LIKE '%@exemplo.invalid') ALL ROWS];
// A row already emptied from the bin stays listed by ALL ROWS until Salesforce removes it physically, and is refused
// here: so the count that matters is the one purged now. Storage (sf org list limits) also catches up later.
Integer feitos = 0;
Integer recusados = 0;
for (List<SObject> lote : new List<List<SObject>>{ os, cs, es }) {
    if (lote.isEmpty()) { continue; }
    for (Database.EmptyRecycleBinResult r : Database.emptyRecycleBin(lote)) {
        if (r.isSuccess()) { feitos++; } else { recusados++; }
    }
}
System.debug(LoggingLevel.ERROR, 'RESULT purged ' + feitos + ' records now (' + os.size() + ' oportunidades, '
    + cs.size() + ' contactos, ' + es.size() + ' emails listed; ' + recusados + ' refused, already purged before)');
