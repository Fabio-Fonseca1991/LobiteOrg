# Passo 2 · build notes (Opportunity model and catalogue)

What is built for the Opportunity side of the F&B model and the product catalogue for the Quotation Manager. **Deployed to LobiteOrg and catalogue loaded on 2026-10-15** (see "Checked after deploy").

Design approved by Fábio on 2026-10-14: Claude Doc [Passo 2 · Oportunidade e catálogo](https://claude.ai/code/artifact/d39b8c34-0e59-48b5-bda1-763ac3f84aef) (Portuguese). It starts from the "Modelo de dados F&B" tab of Fábio's Claude Doc [Roadmap — Agente Comercial & Quotation Manager](https://claude.ai/code/artifact/2a170f53-f7bc-4eeb-aa66-982fd2c53441) and adapts it to what Passo 1 built. The five decisions taken with the approval:

1. Catalogue of 34 products in 6 families (not ~20 in 4).
2. Four additions to the roadmap tab: `LOBA_Familia_Substituir__c`, `LOBA_Tipo_Contrato__c`, `LOBA_Fim_Contrato_Atual__c` and the rule `LOBA_Registo_Cancelado`.
3. The standard Opportunity `Type` is left off the LOBA layouts and page (the Account `Type` already says Prospect / Cliente / Ex-cliente).
4. The Quote validation and risk fields are built now, not in Fase 4.
5. Prices are simulated (EUR, sem IVA) and flagged in each product's description.

## What is built

| Area                        | Components                                                                                                                                                                                                                                                                                                                                                                  |
| --------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Record types (Opportunity)  | `LOBA_Projeto_Cozinha`, `LOBA_Substituicao_Equipamento`, `LOBA_Contrato`, each with its Sales Process (`LOBA_Processo_Projeto`, `LOBA_Processo_Substituicao`, `LOBA_Processo_Contrato`)                                                                                                                                                                                     |
| Stages (`OpportunityStage`) | Qualificação 10 %, Levantamento técnico 25 %, Proposta 50 %, Renovação 60 %, Negociação 75 % (Commit), Ganha 100 % (won), Perdida 0 % (lost). The English stages stay in the value set but are in no LOBA process                                                                                                                                                           |
| Value sets                  | Global `LOBA_Motivo_Perda`; `Product2Family` gets the 6 catalogue families; `ContactRole` gets Decisor, Influenciador técnico, Compras, Utilizador                                                                                                                                                                                                                          |
| Opportunity fields (21)     | 14 filled by the rep (data de abertura, refeições previstas, tipo de serviço, energia, potência kW, área m², orçamento, equipamento e família a substituir, RFP, concorrente, motivo de perda, tipo e fim do contrato) and 7 written by automation or the agent (risco score/nível/motivos, último alerta, necessidades validadas e data, fórmula `LOBA_Etapa_Proposta__c`) |
| Other fields                | Contact `LOBA_Funcao_FB__c`, `LOBA_Canal_Preferido__c`; Activity (tasks) `LOBA_Email_Aberto__c`; Quote `LOBA_Riscos__c`, `LOBA_Duvidas__c`, `LOBA_Validada__c`, `LOBA_Validada_Por__c`, `LOBA_Validada_Em__c`; Product2: 8 catalogue fields (gama, tipos plausíveis, energia, kW, refeições mín/máx, m², prazo)                                                             |
| Validation rules            | Opportunity: `LOBA_Projeto_Dados_Tecnicos`, `LOBA_Orcamento_Em_Proposta`, `LOBA_Motivo_Perda_Obrigatorio`, `LOBA_Registo_Cancelado`, `LOBA_Contrato_Exige_Tipo` (plus the existing `LOBA_Conta_Com_Tipologia`). Quote: `LOBA_Proposta_Validada`                                                                                                                             |
| Page layouts                | `Opportunity-LOBA Projeto de cozinha`, `-LOBA Substituicao de equipamento`, `-LOBA Contrato` for the New/Edit forms, assigned per record type for Admin and Standard. LOBA sections added to the standard `Contact-Contact Layout`, `Product2-Product Layout` and `Quote-Quote Layout`                                                                                      |
| Record page                 | `LOBA_Oportunidade_Record_Page` (Dynamic Forms) with the stage path; sections shown per record type; _Assistente LOBA_ section read-only and hidden until it has a risk level or validated needs. Assigned in the Lobite app for the 3 record types, Admin and Standard, desktop and phone                                                                                  |
| App                         | Lobite gets the Quotes and Products tabs                                                                                                                                                                                                                                                                                                                                    |
| Permission set              | `LOBA_Agentes_Vendas`: Contact, Opportunity, Quote read/create/edit; Product2 and Pricebook2 read; all 37 new fields (the stage formula read-only); the 3 Opportunity record types                                                                                                                                                                                          |
| Catalogue (data)            | 34 products, Standard Price Book and `LOBA Tabela 2026`, see [catalogo.md](../../data/passo2/catalogo.md)                                                                                                                                                                                                                                                                   |

## Deviations and choices made while building

- **Automation fields are read-only on the page and layouts, editable in the permission set**, as the roadmap tab recommends, so the agent's own actions can write them.
- **Quote validation fields are read-only on the Quote layout** until the Fase 4 _Validar proposta_ screen flow exists. Until then no one can set a Quote to Approved, Presented or Accepted from the UI (that is the rule working).
- **English contact roles and the `None` product family are set inactive** so reps only see the Portuguese values. The English stages are left active (they are simply outside the LOBA sales processes).
- **The stage path uses the standard Path component**; Path Settings (`pathAssistantEnabled`) are not changed and no guidance is configured.
- **Record type visibility on the page** uses `{!Record.RecordType.DeveloperName}`.
- Layout API names are ASCII, labels Portuguese (same convention as Passo 1). **Stage API names are the Portuguese names with accents**: Opportunity Stage values can't have a label different from the API name (see below).

## First validate (2026-10-15)

The first dry-run failed on 9 components; fixed, and `npm run validate:passo2` now passes 62/62.

- **Task field moved to Activity:** custom fields for tasks are created on `Activity` (`objects/Activity/fields/LOBA_Email_Aberto__c`). The permission set still grants it as `Task.LOBA_Email_Aberto__c`, which is how Salesforce names it there.
- **Sales processes can't set a default stage** on Opportunity: every value is `default false`.
- **The three Opportunity layouts include `Probability`** (Salesforce requires it on every Opportunity layout), right after Stage.
- **Assistente LOBA section** is shown when `LOBA_Risco_Score__c >= 0`. Visibility rules can't test a blank picklist, a date-time or a long text, so the risk level and "necessidades validadas" can't drive it. The risk batch scores every open opportunity, so the section appears as soon as there is assistant data.
- The formula `LOBA_Etapa_Proposta__c` accepts `SyncedQuoteId` and `HasOpportunityLineItem`, and the single deploy had no ordering problem.
- **The org currency is USD, not EUR.** Change it before loading the catalogue: Setup → Company Information → Currency Locale → Portuguese (Portugal) - EUR. It can't be deployed.

## Deploy

As in Passo 1, **never deploy `force-app` wholesale**:

```bash
npm run validate:passo2   # dry-run of manifest/passo2.xml
npm run deploy:passo2     # manifest/passo2.xml + Opportunity layout assignments (deploy/passo2-layout-assignments)
```

The Opportunity layout assignments are also mirrored in `force-app/.../profiles/Admin` and `Standard`, so a retrieve shows no drift.

## Catalogue data

- **Source:** `scripts/passo2/build_catalogo.py` holds the 34 products (codes `LOBA-CF/FR/LV/CB/CS/AT-nn`). `npm run data:passo2` rebuilds `data/passo2/catalogo.json`, `catalogo.md` and the loaders.
- **Load (after the metadata deploy):** run `data/passo2/apex/1-produtos.apex` to `4-precos.apex` in order with `sf apex run --file`. The last one activates the Standard Price Book if needed, creates `LOBA Tabela 2026` and adds the same list price to both.
- **Reset:** `0-limpar.apex` deletes the LOBA products and the LOBA price book; it fails once a product is on an opportunity or quote line.
- **Specs (2026-10-20, Passo 6 version 7):** four fields for the Agente Comercial's product recommendations, **Capacidade**, **Eficiência energética**, **Garantia (anos)** and **Nível de ruído (dB)**, simulated for the 25 pieces of equipment (consumables and services have none). `5-especificacoes.apex` writes them on products already loaded, by product code (safe to run again). The specs are also on Product2's search layout, which the standard Query Records action reads.

- **Quotes (2026-10-22, Passo 7):** 38 products. Two Product2 fields, **Classe da linha** (`LOBA_Classe_Linha__c`: Equipamento, Contrato, Consumível, Serviço; decides which lines a discount touches) and **Químico de oferta** (`LOBA_Quimico_Oferta__c`: the chemical given with each Premium piece on a client's replacement); four simulated chemicals, CS-05 to CS-08 (coffee machine tablets and descaler, kettle degreaser, cold room sanitiser); Hotel rural added to the 10 GN electric oven (CF-02) and the blast chiller (FR-04), which the Vila Galé RFP asks for. On an org loaded before Passo 7, `7-quotation.apex` adds the chemicals to both price books and sets types, class and gift by product code (safe to run again). The loaders were renumbered (four product chunks now): `1-…4-produtos`, `5-precos`, `6-especificacoes`, `7-quotation`.

## Checked after deploy (2026-10-15)

- Org currency switched to EUR by Fábio before the load.
- In the org: 3 Opportunity record types, each on its own sales process; 37 new fields (Opportunity 21, Contact 2, Quote 5, Product2 8, tasks 1); 6 Opportunity rules + 1 Quote rule active.
- Catalogue: 34 products (Confeção 10, Frio 7, Lavagem 4, Cafetaria e bar 4, Consumíveis 4, Assistência 5), each in the Standard Price Book and `LOBA Tabela 2026` with the same price (total 181 793 €).
- New forms per record type: Projeto 6 sections / 16 LOBA fields, Substituição 5 / 13, Contrato 5 / 10.
- Rules, tested with inserts rolled back afterwards (0 leftovers): the 5 valid cases saved and the 7 invalid ones were blocked with their Portuguese message (technical data, budget before Proposta for Projeto and Substituição, contract type, loss reason, cancelled registration, unvalidated Quote). Probability follows the stage (10 / 50 / 60 %); `LOBA_Etapa_Proposta__c` is blank on Contrato by design.

## Stage names with accents (2026-10-15)

The first deploy used ASCII stage API names with accented labels, but Salesforce kept label = API name, so the org showed _Qualificacao, Levantamento tecnico, Negociacao, Renovacao_. Opportunity Stage values can't be renamed either: not in Setup (the Edit page doesn't save a new name) and not by deploy (the label is ignored).

Fix, approved by Fábio:

- The four stages now have accented API names: **Qualificação, Levantamento técnico, Renovação, Negociação**, in the value set, the 3 sales processes, the rules `LOBA_Projeto_Dados_Tecnicos` and `LOBA_Orcamento_Em_Proposta`, the Apex test data and the Passo 3 generator.
- Deployed with the Passo 4 tests (9 components, 44/44). The deploy made the four old values inactive.
- Passo 3 cleared and reloaded with the new names (150 opportunities, 47 contacts). The showcases are unchanged: reloaded records keep their created dates and no stage change is recorded.
- Last step, by hand: delete the four inactive old values in Setup → Object Manager → Opportunity → Fields & Relationships → Stage (section _Inactive Values_, **Del**). No record uses them.

## Not built here (later phases)

Risk batch and its `LOBA_Regra_Risco__mdt` records (Fase 2), alert flow, context service, prompts and agent (Fases 2 to 4), _Validar proposta_ screen flow and Quote template (Fase 4), and the opportunity history and hero records (roadmap Fase 1.3 and 1.4), which are the natural next step now that the model and catalogue exist.
