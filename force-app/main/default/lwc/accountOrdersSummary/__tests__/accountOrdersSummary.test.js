import { createElement } from "lwc";
import AccountOrdersSummary from "c/accountOrdersSummary";
import getSumOrdersByAccount from "@salesforce/apex/MyTeamOrdersController.getSumOrdersByAccount";

// Adaptateur de test : permet d'émettre des données ou une erreur comme le ferait Apex.
jest.mock(
  "@salesforce/apex/MyTeamOrdersController.getSumOrdersByAccount",
  () => {
    const { createApexTestWireAdapter } = require("@salesforce/sfdx-lwc-jest");
    return { default: createApexTestWireAdapter(jest.fn()) };
  },
  { virtual: true }
);

const getSumOrdersByAccountAdapter = getSumOrdersByAccount;

const ACCOUNT_ID = "001000000000001AAA";

function createComponent() {
  const element = createElement("c-account-orders-summary", {
    is: AccountOrdersSummary
  });
  element.recordId = ACCOUNT_ID;
  document.body.appendChild(element);
  return element;
}

// Laisse le moteur LWC rafraîchir le DOM après l'émission d'une donnée.
const flushPromises = () => Promise.resolve();

describe("c-account-orders-summary", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
  });

  it("n'affiche rien avant la réponse d'Apex", () => {
    const element = createComponent();

    expect(element.shadowRoot.querySelector('[data-id="error"]')).toBeNull();
    expect(element.shadowRoot.querySelector('[data-id="total"]')).toBeNull();
  });

  it("transmet l'Id du compte courant à la méthode Apex", async () => {
    createComponent();
    await flushPromises();

    expect(getSumOrdersByAccountAdapter.getLastConfig()).toEqual({
      accountId: ACCOUNT_ID
    });
  });

  it("affiche le total des commandes lorsqu'il est strictement positif", async () => {
    const element = createComponent();
    getSumOrdersByAccountAdapter.emit(1500);
    await flushPromises();

    const total = element.shadowRoot.querySelector('[data-id="total"]');
    expect(total).not.toBeNull();
    expect(element.shadowRoot.querySelector('[data-id="error"]')).toBeNull();
    expect(total.querySelector("lightning-formatted-number").value).toBe(1500);
  });

  it("affiche l'erreur lorsque le total est égal à 0 (aucune commande activée)", async () => {
    const element = createComponent();
    getSumOrdersByAccountAdapter.emit(0);
    await flushPromises();

    expect(
      element.shadowRoot.querySelector('[data-id="error"]')
    ).not.toBeNull();
    expect(element.shadowRoot.querySelector('[data-id="total"]')).toBeNull();
  });

  it("affiche l'erreur lorsque le total est négatif", async () => {
    const element = createComponent();
    getSumOrdersByAccountAdapter.emit(-20);
    await flushPromises();

    expect(
      element.shadowRoot.querySelector('[data-id="error"]')
    ).not.toBeNull();
  });

  it("affiche l'erreur lorsque l'appel Apex échoue", async () => {
    const element = createComponent();
    getSumOrdersByAccountAdapter.error();
    await flushPromises();

    expect(
      element.shadowRoot.querySelector('[data-id="error"]')
    ).not.toBeNull();
    expect(element.shadowRoot.querySelector('[data-id="total"]')).toBeNull();
  });

  it("repasse de l'erreur au total lorsqu'une nouvelle valeur valide arrive", async () => {
    const element = createComponent();
    getSumOrdersByAccountAdapter.error();
    await flushPromises();
    getSumOrdersByAccountAdapter.emit(250);
    await flushPromises();

    expect(
      element.shadowRoot.querySelector('[data-id="total"]')
    ).not.toBeNull();
    expect(element.shadowRoot.querySelector('[data-id="error"]')).toBeNull();
  });
});
