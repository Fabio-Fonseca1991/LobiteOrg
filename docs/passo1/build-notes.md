# Passo 1 · build notes (v3 scope)

What is built for the Passo 1 Account data model, how to deploy it and what is still manual. Spec: [Passo1_Modelo_Dados_FB_v3.pdf](Passo1_Modelo_Dados_FB_v3.pdf). Everything below is deployed to LobiteOrg (state of 2026-10-14).

## What is built

| Area                   | Components                                                                                                                                                                                                                                                                                      |
| ---------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Record types (Account) | `LOBA_Entidade` (conta-mãe), `LOBA_Estabelecimento` (conta-filha)                                                                                                                                                                                                                               |
| Global value sets      | `LOBA_Regiao` (NUTS II 2024), `LOBA_Zona`, `LOBA_Meses`                                                                                                                                                                                                                                         |
| Standard value set     | `AccountType`: adds `Cliente` and `Ex-cliente` (record types show Prospect, Cliente, Ex-cliente)                                                                                                                                                                                                |
| Account fields (31)    | The 25 kept custom indicators, plus `LOBA_Categoria__c`, `LOBA_Tipo_Estabelecimento__c` (dependent, 11 tipos), `LOBA_Perfil__c`, `LOBA_Potencial__c`, `LOBA_Dias_Ate_Epoca__c`, `LOBA_Em_Janela_Obras__c`. Standard ones reused: `NumberOfEmployees`, `AnnualRevenue`, `BillingAddress`, `Type` |
| Formulas               | `LOBA_Dimensao_UE__c`, `LOBA_Distancia_Armazem_km__c`, `LOBA_Perfil__c`, `LOBA_Potencial__c`                                                                                                                                                                                                    |
| Custom metadata        | `LOBA_Regra_Risco__mdt` (1 example record), `LOBA_Referencia_Regional__mdt` (9 NUTS II regions + Portugal, filled from INE 2025, see below)                                                                                                                                                     |
| Validation rules       | Account: `LOBA_Registo_Obrigatorio`, `LOBA_Estrelas_Por_Tipo`, `LOBA_Capacidade_Por_Categoria`, `LOBA_Sazonal_Exige_Calendario`, `LOBA_Fechado_Exige_Meses`, `LOBA_Conta_Mae_Entidade`, `LOBA_NIF_Valido` (with check digit). Opportunity: `LOBA_Conta_Com_Tipologia`                           |
| Page layouts           | `Account-LOBA Entidade`, `Account-LOBA Estabelecimento`: drive the **New/Edit forms**; same sections as the record pages. Assigned per record type for Admin and Standard profiles                                                                                                              |
| Record pages           | `LOBA_Estabelecimento_Record_Page`, `LOBA_Entidade_Record_Page` (Dynamic Forms), assigned in the Lobite app per record type for Admin and Standard, desktop and phone                                                                                                                           |
| LWC                    | `lobaEstabelecimentos`: lists an Entidade's Estabelecimentos (Lightning has no related list for child Accounts). GraphQL, no Apex; 5 Jest tests                                                                                                                                                 |
| List views (Account)   | Estabelecimentos LOBA, Entidades LOBA, Estabelecimentos com Potencial A, Clientes sem encomenda há 90+ dias                                                                                                                                                                                     |
| App                    | `Lobite`: tabs Accounts, Contacts, Leads, Opportunities, Reports, Dashboards; uses the org theme `LobiteBranding`                                                                                                                                                                               |
| Permission set         | `LOBA_Agentes_Vendas`: Account read/create/edit, both record types, all 31 fields (formulas and batch fields read-only), both CMDTs, Lobite app                                                                                                                                                 |

## Deviations from the PDF (decided 2026-10-14)

- **Single-site businesses** are one `LOBA_Estabelecimento` with no Conta-mãe; the entity fields (NIF, CAE, Gestão, NumberOfEmployees…) are filled on it. An Entidade is created only for groups (2+ sites or central purchasing).
- **`LOBA_Conta_Com_Tipologia`** only applies to Estabelecimento accounts, so group deals (e.g. a contrato-quadro) can be opened on the Entidade.
- **`LOBA_Perfil__c`** leaves the seasonality part out while `LOBA_Sazonalidade__c` is blank, instead of showing "sazonal".
- **`LOBA_Dimensao_UE__c`** uses the Conta-mãe's `NumberOfEmployees` when there is one (the decision-making entity), falling back to the record's own.
- **`LOBA_Fornecedor_Atual__c` is labelled "Concorrente atual"**: the competitor that still supplies equipment or assistance to the establishment (blank if it only buys from LOBA). A LOBA client can still have one for the part of the kitchen LOBA does not supply yet. API name unchanged.
- **Restaurante** added as an 11th Tipo under "Restauração e bebidas" (CAE 56111–56115, 56117). Potencial, Perfil, the capacity rule and the stars rule already cover it; no formula changed.
- **Extra data-quality rules:** "Fecha parte do ano" requires the closed months (the works window); a Conta-mãe must be an Entidade; the NIF must pass the official check digit (mod 11, weights 9 to 2).
- **Batch fields are hidden on the record page** (`LOBA_Dias_Ate_Epoca__c`, `LOBA_Em_Janela_Obras__c`) until they have a value; nothing fills them before Fase 2. **Filled since 2026-10-16** by the daily job **LOBA Época diária** (`LOBA_AccountSeasonBatch`, 06:00, before the 06:30 risk run): days until the next high season (0 while in season, empty for establishments open all year) and "em janela de obras" while the current month is one of the closed months.

## Convention: picklist API names are ASCII

Picklist values use an ASCII API name and a Portuguese label, e.g. `Turismo no espaco rural` / “Turismo no espaço rural”, `Restauracao e bebidas` / “Restauração e bebidas”, `RA Acores` / “R. A. Açores”. This keeps record type XML, formulas and validation rules free of encoding problems. Formulas and Apex must compare against the **API name**; `LOBA_Perfil__c` maps the few accented ones back to Portuguese.

## Deploy

**Never run `sf project deploy start -d force-app`**: the repo also holds ~4,900 retrieved standard files (profiles, settings…) that would be pushed back to the org. Deploy through the manifest:

```bash
npm run validate:passo1   # dry-run of manifest/passo1.xml
npm run deploy:passo1     # manifest/passo1.xml + layout assignments (deploy/passo1-layout-assignments)
sf org assign permset --name LOBA_Agentes_Vendas
```

The layout assignments live in a minimal metadata-format package (`deploy/passo1-layout-assignments/`, two profiles with only `layoutAssignments`), so the full retrieved profiles are never redeployed. The same entries are also in `force-app/.../profiles/Admin` and `Standard` so a retrieve shows no drift.

## Manual steps after deploy

1. Setup → Data Integration Rules → activate **Geocodes for Account Billing Address** (fills the coordinates `LOBA_Distancia_Armazem_km__c` needs). It cannot be deployed: the retrieved `CleanDataService` has Salesforce-generated mapping names with spaces that the org rejects.
2. Assign `LOBA_Agentes_Vendas` to the users (and later to the agent user).

## Sample accounts (replaces the ten fictitious ones on PDF p. 18)

Decided 2026-10-14: real businesses, 5 per tipo (55 Estabelecimentos + 15 Entidades), see [data/passo1/contas-exemplo.md](../../data/passo1/contas-exemplo.md).

- **Real, from public sources:** name, tipo, stars, rooms, address, coordinates and registration nº, from Turismo de Portugal open data (RNET CSV, RNAL ArcGIS layer), Visit Portugal (Madeira hotel), OpenStreetMap and press for restauração e bebidas and group sizes.
- **Simulated and flagged** in each account's Description: cliente/prospect, concorrente atual (field `LOBA_Fornecedor_Atual__c`, fictitious competitor names), assistance contract, last order, remodelação, colaboradores, sazonalidade, lugares, refeições, compras centralizadas, apoio financeiro.
- **Privacy:** no names or NIF of private individuals; AL and small businesses are stored by their commercial name only. NIF is left blank everywhere (not verified). The GitHub repo is private.
- **AL rooms** are estimated as half the guest capacity (the register only has guests).
- **Not covered:** the "registo cancelado" case, since the open AL layer only lists active registrations; pousadas have no stars in the register, so Classificação is blank for them.
- **Sources in the repo** (`data/passo1/fontes/`): `rnet_selecionados.csv` (the 19 chosen RNET rows plus every row of the four operators whose unit counts are used) and `rnal_selecionados.json` (the 10 chosen RNAL records). To refresh them, download the RNET CSV (`https://dadosabertos.turismodeportugal.pt/api/download/v1/items/84912bbcfc7041eba5722a6f52b6bddf/csv?layers=0`) and query the RNAL layer (`https://geo.turismodeportugal.pt/server/rest/services/TDP/OpenData_AL/MapServer/6/query`).
- **Build:** `npm run data:passo1` (rebuilds the JSON, the review table and the loaders; the pre-commit hook formats the JSON and Markdown). **Load:** run `data/passo1/apex/1-…` to `8-…` in order with `sf apex run` (`8-prospects-passo6` adds the 6 hotels the Agente Comercial suggests as similar and close, Passo 6; it skips any already loaded); `0-limpar.apex` deletes the whole set. Anonymous Apex rejects one big script, hence the chunks.
- **Checked after load:** Potencial matched the expected value for all 55; distance is filled for all 55.

## Regional reference (`LOBA_Referencia_Regional__mdt`)

Filled on 2026-10-14 from INE's open API (`https://www.ine.pt/ine/json_indicador/pindica.jsp`), year 2025, scope "estabelecimentos de alojamento turístico" (hotelaria, AL with 10+ beds, TER). Raw extract: `data/passo1/fontes/ine_regional_2025.json`.

- **RevPAR:** INE series `0013207` (annual, NUTS 2024, tipo Total).
- **Taxa de sazonalidade:** INE's definition (dormidas July–September / year), computed from the monthly series `0012092` (NUTS 2024, tipo Total). It runs ~1.7 points below INE's headline national rate (36.4 % in 2025) because the headline also includes campsites; on 2024 data this method lands within 0.2 points of INE's published Madeira figure. Campsites are not LOBA customers, so this scope fits better.
- Update once a year when INE publishes the next annual series.

## Not built on purpose

- `LOBA_Limiar_Potencial__mdt` (optional in the spec; thresholds stay in the Potencial formula).
- ~~The daily batch that fills `LOBA_Dias_Ate_Epoca__c` and `LOBA_Em_Janela_Obras__c`~~: built in Passo 6 as a batch (a formula can't find the next block of months in a multi-select picklist).
- The cut tipologias and fields (see [scope-cut-proposal.md](scope-cut-proposal.md)).
