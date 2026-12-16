/**
 * Tests du trigger OrderNetAmountTrigger et du service OrderNetAmountService.
 *
 * Vérifie que NetAmount__c (TotalAmount - ShipmentCost__c) est calculé pour
 * TOUTES les commandes d'une opération DML, comme lors d'un traitement par
 * Data Loader (régression : seule la première ligne était recalculée).
 */
@isTest
private class testOrderNetAmountTrigger {
  /**
   * Mise à jour groupée de 200 commandes (taille de lot Data Loader par
   * défaut) : chaque commande doit recevoir son montant net.
   */
  @isTest
  static void testNetAmountCalculatedForAllOrdersInBulkUpdate() {
    Account acc = FashaTestDataFactory.createAccount('Client NetAmount');
    PricebookEntry pbe = FashaTestDataFactory.createStandardPricebookEntry(100);

    // 200 commandes de 100 € (1 ligne x 1 unité).
    List<Order> orders = FashaTestDataFactory.createOrdersWithItems(
      acc.Id,
      pbe.Id,
      200,
      100,
      1,
      false
    );

    for (Order o : orders) {
      o.ShipmentCost__c = 20;
    }

    Test.startTest();
    update orders;
    Test.stopTest();

    List<Order> refreshedOrders = [
      SELECT NetAmount__c, TotalAmount
      FROM Order
      WHERE Id IN :orders
    ];

    System.assertEquals(
      200,
      refreshedOrders.size(),
      'Les 200 commandes doivent exister.'
    );

    for (Order o : refreshedOrders) {
      System.assertEquals(
        100,
        o.TotalAmount,
        'Le montant total doit valoir 100.'
      );
      System.assertEquals(
        80,
        o.NetAmount__c,
        'Chaque commande du lot doit avoir NetAmount__c = 100 - 20, pas seulement la première.'
      );
    }
  }

  /**
   * Un frais de livraison vide est traité comme 0.
   */
  @isTest
  static void testNullShipmentCostIsTreatedAsZero() {
    Account acc = FashaTestDataFactory.createAccount('Client Sans Frais');
    PricebookEntry pbe = FashaTestDataFactory.createStandardPricebookEntry(100);

    List<Order> orders = FashaTestDataFactory.createOrdersWithItems(
      acc.Id,
      pbe.Id,
      1,
      100,
      3,
      false
    );

    orders[0].ShipmentCost__c = null;

    Test.startTest();
    update orders;
    Test.stopTest();

    Order refreshed = [SELECT NetAmount__c FROM Order WHERE Id = :orders[0].Id];

    System.assertEquals(
      300,
      refreshed.NetAmount__c,
      'Sans frais de livraison, net = total.'
    );
  }

  /**
   * Le trigger s'exécute aussi à l'insertion : le montant net est renseigné
   * dès la création (aucune ligne : total = 0).
   */
  @isTest
  static void testNetAmountIsSetOnInsert() {
    Account acc = FashaTestDataFactory.createAccount('Client Insertion');

    Order newOrder = new Order(
      AccountId = acc.Id,
      Status = 'Draft',
      EffectiveDate = Date.today(),
      ShipmentCost__c = 15
    );

    Test.startTest();
    insert newOrder;
    Test.stopTest();

    Order refreshed = [SELECT NetAmount__c FROM Order WHERE Id = :newOrder.Id];

    System.assertEquals(
      -15,
      refreshed.NetAmount__c,
      'Net = 0 - 15 lorsque la commande est vide.'
    );
  }

  /**
   * Test unitaire du service sans DML : la liste entière est traitée.
   */
  @isTest
  static void testServiceProcessesEveryOrderOfTheList() {
    List<Order> orders = new List<Order>();

    for (Integer i = 0; i < 300; i++) {
      orders.add(new Order(ShipmentCost__c = i));
    }

    OrderNetAmountService.calculateNetAmount(orders);

    for (Integer i = 0; i < 300; i++) {
      System.assertEquals(
        -i,
        orders[i].NetAmount__c,
        'Chaque élément de la liste doit être recalculé (index ' + i + ').'
      );
    }
  }
}
