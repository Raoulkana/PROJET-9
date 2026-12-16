/**
 * Calcule NetAmount__c (TotalAmount - ShipmentCost__c) avant l'insertion
 * et avant la modification des commandes.
 *
 * Ce trigger remplace l'ancien trigger CalculMontant, qui ne traitait que
 * Trigger.new[0] : lors d'une mise à jour en masse (Data Loader), seule la
 * première ligne était recalculée. Il ne porte aucune logique : tout le
 * traitement est délégué à OrderNetAmountService.
 */
trigger OrderNetAmountTrigger on Order(before insert, before update) {
  OrderNetAmountService.calculateNetAmount(Trigger.new);
}
