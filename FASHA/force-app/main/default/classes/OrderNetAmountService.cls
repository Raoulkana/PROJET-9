/**
 * Service de calcul du montant net des commandes.
 *
 * Règle métier : NetAmount__c = TotalAmount - ShipmentCost__c.
 * Une valeur nulle (TotalAmount ou ShipmentCost__c) est traitée comme 0.
 *
 * Cette classe est appelée par le trigger OrderNetAmountTrigger. Elle ne
 * contient ni SOQL ni DML : elle traite toute la liste reçue, quelle que soit
 * sa taille (insertion ou mise à jour en masse, Data Loader inclus).
 */
public with sharing class OrderNetAmountService {
  /**
   * Renseigne NetAmount__c sur chacune des commandes fournies.
   *
   * @param orders Commandes du contexte de trigger (Trigger.new).
   */
  public static void calculateNetAmount(List<Order> orders) {
    for (Order orderRecord : orders) {
      Decimal totalAmount = orderRecord.TotalAmount == null
        ? 0
        : orderRecord.TotalAmount;
      Decimal shipmentCost = orderRecord.ShipmentCost__c == null
        ? 0
        : orderRecord.ShipmentCost__c;

      orderRecord.NetAmount__c = totalAmount - shipmentCost;
    }
  }
}
