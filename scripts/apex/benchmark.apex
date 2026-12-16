// Benchmark de performance : à exécuter dans Developer Console > Debug > Open Execute Anonymous Apex
// (ou : sf apex run --file scripts/apex/benchmark.apex). Modifier N (1, 50, 100, 200) et relever les
// valeurs affichées dans le log (filtre "BENCH"). Les données créées sont annulées à la fin (rollback).
Integer N = 200;

Savepoint sp = Database.setSavepoint();
Account acc = new Account(Name = 'BENCH ' + N);
insert acc;
Product2 prod = new Product2(Name = 'BENCH Produit', IsActive = true);
insert prod;
PricebookEntry pbe = new PricebookEntry(
    Pricebook2Id = Test.isRunningTest() ? Test.getStandardPricebookId() : [SELECT Id FROM Pricebook2 WHERE IsStandard = true LIMIT 1].Id,
    Product2Id = prod.Id, UnitPrice = 100, IsActive = true);
insert pbe;

List<Order> orders = new List<Order>();
for (Integer i = 0; i < N; i++) {
    orders.add(new Order(AccountId = acc.Id, Status = 'Draft', EffectiveDate = Date.today(),
        Pricebook2Id = pbe.Pricebook2Id));
}
insert orders;
List<OrderItem> items = new List<OrderItem>();
for (Order o : orders) {
    items.add(new OrderItem(OrderId = o.Id, PricebookEntryId = pbe.Id, Quantity = 1, UnitPrice = 100));
}
insert items;

// Mesure : activation + mise à jour de ShipmentCost__c sur N commandes (comme Data Loader).
Integer q0 = Limits.getQueries(), d0 = Limits.getDmlStatements(), r0 = Limits.getDmlRows(), c0 = Limits.getCpuTime();
Long t0 = System.currentTimeMillis();
for (Order o : orders) { o.Status = 'Activated'; o.ShipmentCost__c = 10; }
update orders;
Long elapsed = System.currentTimeMillis() - t0;

System.debug('BENCH N=' + N
    + ' | SOQL=' + (Limits.getQueries() - q0) + '/' + Limits.getLimitQueries()
    + ' | DML=' + (Limits.getDmlStatements() - d0) + '/' + Limits.getLimitDmlStatements()
    + ' | DML rows=' + (Limits.getDmlRows() - r0)
    + ' | CPU ms=' + (Limits.getCpuTime() - c0) + '/' + Limits.getLimitCpuTime()
    + ' | Elapsed ms=' + elapsed);
Account result = [SELECT Chiffre_d_affaire__c FROM Account WHERE Id = :acc.Id];
System.debug('BENCH CA compte = ' + result.Chiffre_d_affaire__c + ' (attendu ' + (N * 100) + ')');
Database.rollback(sp);
