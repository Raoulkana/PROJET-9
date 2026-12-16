# Fasha – Optimisation de l'organisation Salesforce

Projet Salesforce DX : correction des bugs de performance, refactorisation Apex/LWC et pipeline CI/CD GitHub Actions.

## Ce que fait l'application

| Composant | Rôle |
| --- | --- |
| `OrderNetAmountTrigger` + `OrderNetAmountService` | `Order.NetAmount__c = TotalAmount - ShipmentCost__c` pour **toutes** les commandes d'un lot (insert/update, Data Loader inclus). |
| `UpdateAccountCA` + `UpdateAccounts` | Recalcule `Account.Chiffre_d_affaire__c` = somme des commandes **Activated**, en 1 SOQL agrégé + 1 DML, quel que soit le volume. |
| `UpdateAllAccounts` | Batch de recalcul en masse (migration / reprise de données). |
| `MyTeamOrdersController` + LWC `accountOrdersSummary` | Affiche le total des commandes activées du compte courant (page Account). |

Règle métier : une commande activée est finalisée ; un changement de prix catalogue (`PricebookEntry`) ne modifie jamais le chiffre d'affaires.

## Installation

```bash
git clone https://github.com/Raoulkana/PROJET-9.git && cd PROJET-9
npm ci --ignore-scripts
sf org login web --alias my-org
sf project deploy start --target-org my-org
```

## Qualité et tests

```bash
npm run prettier:verify        # formatage (Apex, LWC)
npm run lint                   # ESLint LWC
npm run test:unit:coverage     # Jest LWC + couverture
sf apex run test --test-level RunLocalTests --code-coverage --result-format human --target-org my-org
sf apex run --file scripts/apex/benchmark.apex --target-org my-org   # mesures de performance
```

## Pipeline CI/CD (`.github/workflows/ci-cd.yml`)

1. **quality** : Prettier, ESLint, Jest + couverture (pull request et push).
2. **validate** (pull request) : delta `sfdx-git-delta`, validation check-only + tests Apex sur la sandbox.
3. **deploy-sandbox** (push sur `main`) : déploiement du delta + tests Apex.
4. **deploy-production** : après réussite sandbox et approbation manuelle.

Configuration requise dans GitHub (Settings > Environments) :

- environnement `sandbox` : secret `SF_AUTH_URL` (sortie de `sf org display --verbose --target-org <sandbox>`, champ *Sfdx Auth Url*) ;
- environnement `production` : secret `SF_AUTH_URL` de la production + *Required reviewers*.
