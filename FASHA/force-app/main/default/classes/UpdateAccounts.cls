/**
 * Service centralisant le recalcul du chiffre d'affaires des comptes.
 *
 * Règle métier : le chiffre d'affaires d'un compte est la somme du
 * TotalAmount de ses commandes au statut "Activated". Une commande activée
 * est considérée comme finalisée : un changement de prix catalogue
 * (PricebookEntry) ne modifie jamais ses lignes (OrderItem.UnitPrice) ni,
 * par conséquent, le chiffre d'affaires.
 *
 * Utilisée par :
 * - le trigger UpdateAccountCA (recalcul ciblé) ;
 * - le batch UpdateAllAccounts (reprise de données).
 */
public without sharing class UpdateAccounts {
  private static final String STATUS_ACTIVATED = 'Activated';

  /**
   * Détermine les comptes dont le chiffre d'affaires doit être recalculé.
   *
   * Un compte est impacté lorsqu'une commande change de statut, de montant
   * total ou de compte. L'ancien et le nouveau compte sont alors retenus.
   * Les mises à jour sans effet sur le chiffre d'affaires sont ignorées.
   *
   * @param newOrders Commandes après modification (Trigger.new).
   * @param oldOrders Commandes avant modification (Trigger.oldMap).
   * @return Identifiants des comptes à recalculer.
   */
  public static Set<Id> getImpactedAccountIds(
    List<Order> newOrders,
    Map<Id, Order> oldOrders
  ) {
    Set<Id> accountIds = new Set<Id>();

    for (Order newOrder : newOrders) {
      Order oldOrder = oldOrders == null ? null : oldOrders.get(newOrder.Id);

      if (oldOrder != null && !hasRevenueRelevantChange(newOrder, oldOrder)) {
        continue;
      }

      addIfNotNull(accountIds, newOrder.AccountId);

      if (oldOrder != null) {
        addIfNotNull(accountIds, oldOrder.AccountId);
      }
    }

    return accountIds;
  }

  /**
   * Recalcule le chiffre d'affaires des comptes fournis.
   *
   * Une seule requête SOQL agrégée récupère le total des commandes
   * "Activated" de tous les comptes ; un seul DML met les comptes à jour.
   * Les comptes sans commande activée sont remis à 0.
   *
   * @param accountIds Identifiants des comptes à recalculer.
   */
  public static void recalculateChiffreAffaires(Set<Id> accountIds) {
    if (accountIds == null || accountIds.isEmpty()) {
      return;
    }

    Map<Id, Decimal> totalByAccountId = new Map<Id, Decimal>();

    for (AggregateResult result : [
      SELECT AccountId accId, SUM(TotalAmount) total
      FROM Order
      WHERE AccountId IN :accountIds AND Status = :STATUS_ACTIVATED
      GROUP BY AccountId
    ]) {
      totalByAccountId.put(
        (Id) result.get('accId'),
        (Decimal) result.get('total')
      );
    }

    List<Account> accountsToUpdate = new List<Account>();

    for (Id accountId : accountIds) {
      accountsToUpdate.add(
        new Account(
          Id = accountId,
          Chiffre_d_affaire__c = totalByAccountId.containsKey(accountId)
            ? totalByAccountId.get(accountId)
            : 0
        )
      );
    }

    update accountsToUpdate;
  }

  private static Boolean hasRevenueRelevantChange(
    Order newOrder,
    Order oldOrder
  ) {
    return newOrder.Status != oldOrder.Status ||
      newOrder.TotalAmount != oldOrder.TotalAmount ||
      newOrder.AccountId != oldOrder.AccountId;
  }

  private static void addIfNotNull(Set<Id> ids, Id value) {
    if (value != null) {
      ids.add(value);
    }
  }
}
