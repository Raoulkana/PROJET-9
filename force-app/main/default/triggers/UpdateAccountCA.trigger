/**
 * Recalcule le chiffre d'affaires des comptes impactés par la modification
 * de commandes.
 *
 * L'ancienne version exécutait un SOQL et un DML par commande (erreur
 * "Too many SOQL queries: 101" au-delà de 100 commandes) et cumulait le
 * montant à chaque mise à jour. Le trigger délègue désormais à
 * UpdateAccounts : 1 SOQL agrégé + 1 DML pour tout le lot.
 */
trigger UpdateAccountCA on Order(after update) {
  Set<Id> impactedAccountIds = UpdateAccounts.getImpactedAccountIds(
    Trigger.new,
    Trigger.oldMap
  );

  UpdateAccounts.recalculateChiffreAffaires(impactedAccountIds);
}
