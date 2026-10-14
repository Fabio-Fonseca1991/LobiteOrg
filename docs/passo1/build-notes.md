# Passo 1 · build notes (v3 scope)

What is in source for the Passo 1 Account data model, how to deploy it and what is still manual. Spec: [Passo1_Modelo_Dados_FB_v3.pdf](Passo1_Modelo_Dados_FB_v3.pdf).

## What is built

| Area                   | Components                                                                                                                                                                                                                                                                            |
| ---------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Record types (Account) | `LOBA_Entidade` (conta-mãe), `LOBA_Estabelecimento` (conta-filha)                                                                                                                                                                                                                     |
| Global value sets      | `LOBA_Regiao` (NUTS II 2024), `LOBA_Zona`, `LOBA_Meses`                                                                                                                                                                                                                               |
| Standard value set     | `AccountType`: adds `Cliente` and `Ex-cliente` (record types show Prospect, Cliente, Ex-cliente)                                                                                                                                                                                      |
| Account fields (31)    | The 25 kept custom indicators, plus `LOBA_Categoria__c`, `LOBA_Tipo_Estabelecimento__c` (dependent), `LOBA_Perfil__c`, `LOBA_Potencial__c`, `LOBA_Dias_Ate_Epoca__c`, `LOBA_Em_Janela_Obras__c`. Standard ones reused: `NumberOfEmployees`, `AnnualRevenue`, `BillingAddress`, `Type` |
| Formulas               | `LOBA_Dimensao_UE__c`, `LOBA_Distancia_Armazem_km__c`, `LOBA_Perfil__c`, `LOBA_Potencial__c`                                                                                                                                                                                          |
| Custom metadata        | `LOBA_Regra_Risco__mdt` (1 example record), `LOBA_Referencia_Regional__mdt` (9 regions + Portugal reference)                                                                                                                                                                          |
| Validation rules       | Account: `LOBA_Registo_Obrigatorio`, `LOBA_Estrelas_Por_Tipo`, `LOBA_Capacidade_Por_Categoria`, `LOBA_Sazonal_Exige_Calendario`, `LOBA_NIF_Valido`. Opportunity: `LOBA_Conta_Com_Tipologia`                                                                                           |
| Permission set         | `LOBA_Agentes_Vendas`: Account read/create/edit, both record types, all 31 fields (formulas and batch fields read-only), both CMDTs                                                                                                                                                   |

## Deviations from the PDF (decided 2026-10-14)

- **Single-site businesses** are one `LOBA_Estabelecimento` with no Conta-mãe; the entity fields (NIF, CAE, Gestão, NumberOfEmployees…) are filled on it. An Entidade is created only for groups (2+ sites or central purchasing).
- **`LOBA_Conta_Com_Tipologia`** only applies to Estabelecimento accounts, so group deals (e.g. a contrato-quadro) can be opened on the Entidade.
- **`LOBA_Perfil__c`** leaves the seasonality part out while `LOBA_Sazonalidade__c` is blank, instead of showing "sazonal".
- **`LOBA_Fornecedor_Atual__c` is labelled "Concorrente atual"**: the competitor that still supplies equipment or assistance to the establishment (blank if it only buys from LOBA). A LOBA client can still have one for the part of the kitchen LOBA does not supply yet. API name unchanged.
- **Restaurante** added as an 11th Tipo under "Restauração e bebidas" (CAE 56111–56115, 56117). Potencial, Perfil, the capacity rule and the stars rule already cover it; no formula changed.

## Convention: picklist API names are ASCII

Picklist values use an ASCII API name and a Portuguese label, e.g. `Turismo no espaco rural` / “Turismo no espaço rural”, `Restauracao e bebidas` / “Restauração e bebidas”, `RA Acores` / “R. A. Açores”. This keeps record type XML, formulas and validation rules free of encoding problems. Formulas and Apex must compare against the **API name**; `LOBA_Perfil__c` maps the few accented ones back to Portuguese.

## Deploy

```bash
sf project deploy start --manifest manifest/passo1.xml --dry-run   # validate first
sf project deploy start --manifest manifest/passo1.xml
sf org assign permset --name LOBA_Agentes_Vendas
```

## Manual steps after deploy

1. Setup → Data Integration Rules → activate **Geocodes for Account Billing Address** (fills the coordinates `LOBA_Distancia_Armazem_km__c` needs).
2. Assign `LOBA_Agentes_Vendas` to the users (and later to the agent user).
3. ~~Dynamic Forms pages~~ Done: `LOBA_Estabelecimento_Record_Page` and `LOBA_Entidade_Record_Page`, assigned in the Lobite app (Admin and Standard profiles). Lightning has no related list for child Accounts (App Builder only offers "Accounts for Parent D&B Company", a Data.com list), so the Entidade page uses the LWC `lobaEstabelecimentos` (GraphQL, no Apex) to list its Estabelecimentos with Tipo, Potencial, Perfil and distância.
4. ~~Create the ten sample accounts (PDF p. 18)~~ Done differently, see below.

## Sample accounts (replaces the ten fictitious ones on PDF p. 18)

Decided 2026-10-14: real businesses, 5 per tipo (55 Estabelecimentos + 15 Entidades), see [data/passo1/contas-exemplo.md](../../data/passo1/contas-exemplo.md).

- **Real, from public sources:** name, tipo, stars, rooms, address, coordinates and registration nº, from Turismo de Portugal open data (RNET CSV, RNAL ArcGIS layer), Visit Portugal (Madeira hotel), OpenStreetMap and press for restauração e bebidas and group sizes. INE was checked first but only publishes aggregates.
- **Simulated and flagged** in each account's Description: cliente/prospect, concorrente atual (field `LOBA_Fornecedor_Atual__c`, fictitious competitor names), assistance contract, last order, remodelação, colaboradores, sazonalidade, lugares, refeições, compras centralizadas, apoio financeiro.
- **Privacy:** no names or NIF of private individuals; AL and small businesses are stored by their commercial name only. NIF is left blank everywhere (not verified).
- **AL rooms** are estimated as half the guest capacity (the register only has guests).
- **Not covered:** the "registo cancelado" case, since the open AL layer only lists active registrations; pousadas have no stars in the register, so Classificação is blank for them.
- Build: `python -I scripts/passo1/build_contas_exemplo.py <et.csv> <al_picks.json> data/passo1`. Load: run `data/passo1/apex/1-…` to `7-…` in order with `sf apex run`; `0-limpar.apex` deletes the whole set. Anonymous Apex rejects one big script, hence the chunks.
- Checked after load: Potencial matched the expected value for all 50 (first load, before Restaurante). Five accounts without source coordinates get their distance once the geocode rule is active and the record is saved again.

## Not built on purpose

- `LOBA_Limiar_Potencial__mdt` (optional in the spec; thresholds stay in the Potencial formula).
- The daily batch that fills `LOBA_Dias_Ate_Epoca__c` and `LOBA_Em_Janela_Obras__c` (Fase 2).
- The cut tipologias and fields (see [scope-cut-proposal.md](scope-cut-proposal.md)).
