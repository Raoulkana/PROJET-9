/**
 * Tests du trigger UpdateAccountCA et de la classe de service UpdateAccounts.
 *
 * Vérifie le calcul du chiffre d'affaires d'un compte lors de l'activation
 * d'une commande et couvre notamment la non-régression liée à la
 * bulkification au-delà de 100 commandes.
 */
@isTest
private class testUpdateAccountCA {
  /**
   * Vérifie que le chiffre d'affaires du compte est correctement mis à jour
   * lorsqu'une commande est activée.
   */
  @isTest
  static void testChiffreAffairesUpdatedWhenOrderActivated() {
    Account acc = FashaTestDataFactory.createAccount('Client Test');
    PricebookEntry pbe = FashaTestDataFactory.createStandardPricebookEntry(150);

    Test.startTest();

    // Création et activation d'une commande de 10 unités à 150 €.
    // Le CA attendu pour le compte est donc de 1 500 €.
    FashaTestDataFactory.createOrdersWithItems(
      acc.Id,
      pbe.Id,
      1,
      150,
      10,
      true
    );

    Test.stopTest();

    Account refreshed = [
      SELECT Chiffre_d_affaire__c
      FROM Account
      WHERE Id = :acc.Id
    ];

    System.assertEquals(
      1500,
      refreshed.Chiffre_d_affaire__c,
      'Le chiffre d\'affaires doit correspondre au montant total de la commande activée.'
    );
  }

  /**
   * Vérifie que le calcul reste fonctionnel avec un volume important
   * de commandes activées sur un même compte.
   *
   * Ce test couvre la non-régression du problème de bulkification qui
   * provoquait auparavant une erreur "Too many SOQL queries: 101".
   */
  @isTest
  static void testChiffreAffairesBulkOver100Orders() {
    Account acc = FashaTestDataFactory.createAccount('Client Volume');
    PricebookEntry pbe = FashaTestDataFactory.createStandardPricebookEntry(100);

    Test.startTest();

    // Création de 150 commandes afin de reproduire une mise à jour bulk
    // supérieure à la limite de 100 requêtes SOQL.
    FashaTestDataFactory.createOrdersWithItems(
      acc.Id,
      pbe.Id,
      150,
      100,
      1,
      true
    );

    Test.stopTest();

    Account refreshed = [
      SELECT Chiffre_d_affaire__c
      FROM Account
      WHERE Id = :acc.Id
    ];

    System.assertEquals(
      15000,
      refreshed.Chiffre_d_affaire__c,
      'Le CA doit être correctement calculé même avec plus de 100 commandes.'
    );
  }

  /**
   * Vérifie qu'une modification ultérieure du catalogue ne modifie pas
   * le chiffre d'affaires d'une commande déjà activée.
   *
   * Salesforce ne permet pas de modifier directement le prix d'un
   * PricebookEntry dans ce scénario de test. Un second PricebookEntry
   * est donc créé avec un nouveau prix afin de simuler une évolution
   * du tarif catalogue.
   */
  @isTest
  static void testChiffreAffairesNotImpactedByLaterPriceChange() {
    Account acc = FashaTestDataFactory.createAccount('Client Prix');
    PricebookEntry pbe = FashaTestDataFactory.createStandardPricebookEntry(150);

    Test.startTest();

    // Activation de la commande avec un prix de 150 € et une quantité de 10.
    FashaTestDataFactory.createOrdersWithItems(
      acc.Id,
      pbe.Id,
      1,
      150,
      10,
      true
    );

    // Création d'un nouveau Price Book avec un prix différent pour
    // le même produit afin de simuler un changement de tarif catalogue.
    Pricebook2 newPricebook = new Pricebook2(
      Name = 'Nouveau Tarif',
      IsActive = true
    );

    insert newPricebook;

    insert new PricebookEntry(
      Pricebook2Id = newPricebook.Id,
      Product2Id = pbe.Product2Id,
      UnitPrice = 999,
      IsActive = true
    );

    Test.stopTest();

    Account refreshed = [
      SELECT Chiffre_d_affaire__c
      FROM Account
      WHERE Id = :acc.Id
    ];

    System.assertEquals(
      1500,
      refreshed.Chiffre_d_affaire__c,
      'Un nouveau prix catalogue ne doit pas modifier le CA d\'une commande déjà activée.'
    );
  }

  /**
   * Les commandes qui ne sont pas au statut "Activated" ne comptent pas
   * dans le chiffre d'affaires.
   */
  @isTest
  static void testDraftOrdersAreNotCountedInChiffreAffaires() {
    Account acc = FashaTestDataFactory.createAccount('Client Brouillon');
    PricebookEntry pbe = FashaTestDataFactory.createStandardPricebookEntry(100);

    FashaTestDataFactory.createOrdersWithItems(acc.Id, pbe.Id, 2, 100, 1, true);
    List<Order> drafts = FashaTestDataFactory.createOrdersWithItems(
      acc.Id,
      pbe.Id,
      3,
      100,
      1,
      false
    );

    Test.startTest();
    // Une mise à jour sans lien avec le statut ne doit rien changer.
    for (Order o : drafts) {
      o.ShipmentCost__c = 5;
    }
    update drafts;
    Test.stopTest();

    Account refreshed = [
      SELECT Chiffre_d_affaire__c
      FROM Account
      WHERE Id = :acc.Id
    ];

    System.assertEquals(
      200,
      refreshed.Chiffre_d_affaire__c,
      'Seules les 2 commandes activées comptent.'
    );
  }

  /**
   * Activation en masse de 200 commandes sur 2 comptes : un seul passage
   * du trigger, chaque compte reçoit son propre total.
   */
  @isTest
  static void testBulkActivationAcrossSeveralAccounts() {
    Account accountA = FashaTestDataFactory.createAccount('Compte A');
    Account accountB = FashaTestDataFactory.createAccount('Compte B');
    PricebookEntry pbe = FashaTestDataFactory.createStandardPricebookEntry(10);

    List<Order> ordersA = FashaTestDataFactory.createOrdersWithItems(
      accountA.Id,
      pbe.Id,
      100,
      10,
      2,
      false
    );
    List<Order> ordersB = FashaTestDataFactory.createOrdersWithItems(
      accountB.Id,
      pbe.Id,
      100,
      10,
      3,
      false
    );

    List<Order> allOrders = new List<Order>();
    allOrders.addAll(ordersA);
    allOrders.addAll(ordersB);

    for (Order o : allOrders) {
      o.Status = 'Activated';
    }

    Test.startTest();
    update allOrders;
    Integer soqlQueries = Limits.getQueries();
    Test.stopTest();

    Map<Id, Account> accounts = new Map<Id, Account>(
      [
        SELECT Chiffre_d_affaire__c
        FROM Account
        WHERE Id IN :new Set<Id>{ accountA.Id, accountB.Id }
      ]
    );

    System.assertEquals(
      2000,
      accounts.get(accountA.Id).Chiffre_d_affaire__c,
      '100 commandes x 2 x 10 €.'
    );
    System.assertEquals(
      3000,
      accounts.get(accountB.Id).Chiffre_d_affaire__c,
      '100 commandes x 3 x 10 €.'
    );
    System.assert(
      soqlQueries < 10,
      'Le nombre de requêtes SOQL ne doit pas dépendre du nombre de commandes.'
    );
  }

  /**
   * getImpactedAccountIds : seuls les changements de statut, de montant ou
   * de compte désignent des comptes à recalculer (ancien et nouveau compte).
   */
  @isTest
  static void testImpactedAccountIdsDetection() {
    Id accountA = fakeId(Account.SObjectType, 1);
    Id accountB = fakeId(Account.SObjectType, 2);

    Order oldOrder = new Order(
      Id = fakeId(Order.SObjectType, 1),
      AccountId = accountA,
      Status = 'Draft'
    );
    Map<Id, Order> oldMap = new Map<Id, Order>{ oldOrder.Id => oldOrder };

    // Aucun changement pertinent : aucun compte.
    Order unchanged = oldOrder.clone(true);
    System.assertEquals(
      0,
      UpdateAccounts.getImpactedAccountIds(new List<Order>{ unchanged }, oldMap)
        .size(),
      'Une commande inchangée ne doit déclencher aucun recalcul.'
    );

    // Changement de statut : le compte est impacté.
    Order activated = oldOrder.clone(true);
    activated.Status = 'Activated';
    System.assertEquals(
      new Set<Id>{ accountA },
      UpdateAccounts.getImpactedAccountIds(
        new List<Order>{ activated },
        oldMap
      ),
      'Un changement de statut impacte le compte.'
    );

    // Changement de compte : ancien et nouveau compte sont impactés.
    Order moved = oldOrder.clone(true);
    moved.AccountId = accountB;
    System.assertEquals(
      new Set<Id>{ accountA, accountB },
      UpdateAccounts.getImpactedAccountIds(new List<Order>{ moved }, oldMap),
      'Un changement de compte impacte l\'ancien et le nouveau compte.'
    );

    // Commande sans compte : aucun Id nul ne doit être retenu.
    Order withoutAccount = oldOrder.clone(true);
    withoutAccount.AccountId = null;
    System.assertEquals(
      new Set<Id>{ accountA },
      UpdateAccounts.getImpactedAccountIds(
        new List<Order>{ withoutAccount },
        oldMap
      ),
      'Seul l\'ancien compte est retenu, sans valeur nulle.'
    );
  }

  /**
   * Les paramètres vides ne provoquent ni erreur ni DML.
   */
  @isTest
  static void testRecalculateWithEmptyInput() {
    UpdateAccounts.recalculateChiffreAffaires(null);
    UpdateAccounts.recalculateChiffreAffaires(new Set<Id>());

    System.assertEquals(
      0,
      Limits.getDmlStatements(),
      'Aucun DML ne doit être exécuté.'
    );
  }

  /**
   * Fabrique un Id factice (15 caractères) pour les tests sans DML.
   */
  private static Id fakeId(Schema.SObjectType sObjectType, Integer index) {
    String prefix = sObjectType.getDescribe().getKeyPrefix();
    return Id.valueOf(prefix + String.valueOf(index).leftPad(12, '0'));
  }
}
