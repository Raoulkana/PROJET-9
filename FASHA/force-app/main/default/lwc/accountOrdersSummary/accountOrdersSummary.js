import { LightningElement, api, wire } from "lwc";
import CURRENCY from "@salesforce/i18n/currency";
import getSumOrdersByAccount from "@salesforce/apex/MyTeamOrdersController.getSumOrdersByAccount";

/**
 * Affiche le montant total des commandes "Activated" du compte courant.
 *
 * L'Id du compte vient de recordId (page d'enregistrement Account) et
 * MyTeamOrdersController.getSumOrdersByAccount est appelée via @wire.
 * Un message d'erreur est affiché si l'appel Apex échoue, si le compte n'a
 * aucune commande activée ou si le total est inférieur ou égal à 0.
 */
export default class AccountOrdersSummary extends LightningElement {
  @api recordId;

  currencyCode = CURRENCY;
  totalAmount;
  isLoaded = false;
  hasApexError = false;

  @wire(getSumOrdersByAccount, { accountId: "$recordId" })
  wiredTotalAmount({ data, error }) {
    if (data !== undefined) {
      this.totalAmount = data;
      this.hasApexError = false;
      this.isLoaded = true;
    } else if (error) {
      this.totalAmount = undefined;
      this.hasApexError = true;
      this.isLoaded = true;
    }
  }

  /** Vrai lorsqu'il faut afficher le message d'erreur. */
  get showError() {
    return this.isLoaded && (this.hasApexError || !(this.totalAmount > 0));
  }

  /** Vrai lorsqu'un total valide est disponible. */
  get showTotal() {
    return this.isLoaded && !this.showError;
  }
}
