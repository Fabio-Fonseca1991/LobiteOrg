// Deletes the Passo 2 catalogue: LOBA products (and their price book entries) and the LOBA Tabela 2026 price book.
// Fails if a product is already on an opportunity or quote line: delete those first.
List<Product2> prods = [SELECT Id FROM Product2 WHERE ProductCode LIKE 'LOBA-%'];
delete prods;
List<Pricebook2> pbs = [SELECT Id FROM Pricebook2 WHERE Name = 'LOBA Tabela 2026'];
delete pbs;
System.debug('RESULT deleted ' + prods.size() + ' produtos e ' + pbs.size() + ' tabela');
