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
3. Page layouts or Dynamic Forms for the two record types (section _Perfil LOBA_ on top, read-only). Not in this change; until then, add the fields to the Account layout by hand to see them in the UI.
4. Create the ten sample accounts (PDF p. 18) and check Perfil and Potencial for each.

## Not built on purpose

- `LOBA_Limiar_Potencial__mdt` (optional in the spec; thresholds stay in the Potencial formula).
- The daily batch that fills `LOBA_Dias_Ate_Epoca__c` and `LOBA_Em_Janela_Obras__c` (Fase 2).
- Restaurante and the other cut tipologias and fields (see [scope-cut-proposal.md](scope-cut-proposal.md)).
