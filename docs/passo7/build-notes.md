# Passo 7 · build notes (Quotation Manager, roadmap Fase 4)

Design: `quotation-manager-design.md` (approved by Fábio 2026-10-22). This file records what is built and what we learned.

## Slice 0 · Ricardo's access (2026-10-22, deployed with Fábio's OK)

Ricardo Quaresma is the sales rep, on the **Minimum Access - Salesforce** profile (Fábio's choice), with Fábio as his Manager. That profile grants almost nothing (5 user permissions, 1 readable standard field on the sales objects, no layouts for them, the LOBA record types hidden), so everything a rep needs now comes from `LOBA_Agentes_Vendas`, plus a small profile deploy.

| Piece                          | What changed                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| ------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `LOBA_Agentes_Vendas`          | **Class access for `LOBA_EstadoSemana`, `LOBA_Reagendar`, `LOBA_RegistarResultado`** (version 15's actions were missing: they only worked for Fábio because he is admin); field access to the 127 standard fields the Standard User profile can read on Account, Contact, Lead, Opportunity, OpportunityLineItem, Quote, QuoteLineItem, Product2, Event and Task, with the same edit rights, plus `OpportunityLineItem.Discount` (Passo 7 discounts); Lead read/create/edit; the 10 Lobite tabs visible; 19 user permissions (Lightning Experience, edit tasks and events, reports, list views, send email, convert leads, mass inline edit, Chatter and files basics) |
| Lobite app                     | The 10 record page assignments of Standard copied for the Minimum Access profile                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| `deploy/passo7-minimum-access` | Profile `Minimum Access - Salesforce`: layouts for Account, Contact, Event, Lead, Opportunity, Product2, Task (LOBA layouts per record type); the 5 LOBA record types visible, defaults Estabelecimento and Projeto de cozinha                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| Assignments (org)              | Ricardo: permission set licence **Agentforce (Default)**, permission sets `LOBA_Agentes_Vendas` and `CopilotSalesforceUser`. Manager Fábio and time zone Europe/Lisbon were already set by Fábio                                                                                                                                                                                                                                                                                                                                                                                                                                                                       |

Deploy: `npm run validate:passo7` / `npm run deploy:passo7` (`manifest/passo7.xml`, then the profile folder). Both passed and deployed on 2026-10-22.

**Left out on purpose:** View Setup, View Roles, API access (since 2026-10-26 only in the test-only set `LOBA_Testes_CLI`, below) and the setup audit trail (admin powers), and **Edit Product Sales Price**: the rep changes prices only through the Passo 7 discount rules, so a hand-typed lower price can't slip under the approval limit. The custom permission set `AgentforceComercial` and the group `Agentforce_Permissions` are builder and admin sets (Customize Application, View Setup), not for a rep.

**Standard permission sets checked and not used:** Salesforce's **Sales Cloud User** (`SalesUserPsl`, 2 licences) and **CRM User** (`CRMUserPsl`, 1 licence) are meant for Minimum Access users, but their contents can't be read (no object, field or setup-entity rows in SOQL, not retrievable), so we couldn't check what they grant; our permission set lists every permission in the repo.

**Checked in the org:** Ricardo's effective object access (`UserEntityAccess`): read, create and edit on Account, Contact, Lead, Opportunity, Quote, Event, Task and EmailMessage; read on Product2, Pricebook2 and `LOBA_Alerta__c` (alert updates run as system). Field access on the fields the agents read (Amount, Probability, NextStep, Type, Description, the LOBA risk, result and catalogue fields, both Discount fields): readable, and editable where the Standard User can edit.

**How:** the field list is the Standard User profile's readable standard fields from `FieldPermissions`, filtered to names that appear in the retrieved `Standard.profile-meta.xml` (SOQL returns `Event.LocationId`, which metadata doesn't accept).

**Still to check, logged in as Ricardo:** the Agentforce panel shows the Agente Comercial; a week plan, a deal analysis and the week status run; his own Task calendar on Due Date (Calendar → gear → New Calendar → Task → Start: Due Date → Open Tasks), as in Passo 6.

## Tasks 1–14 · what is built (2026-10-22 to 2026-10-26)

Plan: `quotation-manager-plano.md`; every task test-first (dry-run RED, then GREEN), deployed after a green `validate:passo7` (Fábio's standing OK for Passo 7), and recorded with its rulings in `.superpowers/sdd/quotation-manager-plano/progress.md`.

| Task  | What                                                                                                                      | Main pieces                                                                                                                                                                                                           |
| ----- | ------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1     | Catalogue for quotes: 4 chemicals for the gift, line class, gift map, Hotel rural on the 10 GN oven and the blast chiller | Product2 `LOBA_Classe_Linha__c`, `LOBA_Quimico_Oferta__c`; loader `data/passo2/apex/7-quotation.apex` (run 2026-10-23)                                                                                                |
| 2     | Quote, line, deal and account fields; the rules in custom metadata                                                        | `LOBA_Regra_Proposta__mdt.Padrao` (40 000 €, 5 %, 10 %, 10 000 €, 3 years/5 %/24 months, contracts 2 years/5 %, 30 days); roll-ups of denied quotes; `LOBA_Etapa_Proposta__c` (1 to 8)                                |
| 3     | Sample data owned by Ricardo, quotes with their answers                                                                   | `scripts/passo3/build_historico.py`; see `docs/passo3/build-notes.md` (2026-10-23)                                                                                                                                    |
| 4–5   | What the agent reads and the confirmed needs                                                                              | `LOBA_LerProposta`, `LOBA_PropostaContexto`, `LOBA_GuardarNecessidades`                                                                                                                                               |
| 6     | Products for the needs, the rep's changes, «porquê», cheaper alternatives                                                 | `LOBA_ProporProdutos`, `LOBA_CorresponderProdutos`, `LOBA_AjustesProdutos`, `LOBA_GravarProdutos`                                                                                                                     |
| 7–8   | Discounts, gift, risks and acceptance rates                                                                               | `LOBA_DescontosProposta`, `LOBA_OfertaQuimico`, `LOBA_RiscosProposta`, `LOBA_AceitacaoPropostas`                                                                                                                      |
| 9     | The draft quote (lines, discounts, gift, risks, doubts, synced)                                                           | `LOBA_PrepararProposta`, `LOBA_CriarProposta`, `LOBA_PropostaResumo`                                                                                                                                                  |
| 10–11 | Lifecycle: validation, approval by the rep's manager, presented, accepted or denied, the deal's stage                     | Approval process `LOBA_Aprovacao_Proposta`, Quote validation rules, `LOBA_QuoteHandler`, `LOBA_ValidarProposta`, `LOBA_SubmeterAprovacao`, `LOBA_ComentarioAprovacao`, `LOBA_EstadoProposta`, `LOBA_FaseOportunidade` |
| 12    | Meeting numbers on the deal and the agent's summary of the notes                                                          | Event and Task triggers, `LOBA_ResumoReunioes`, `LOBA_ResumirReunioes`; page sections                                                                                                                                 |
| 13    | Agente Comercial follow-ups (published as version 16)                                                                     | New statuses and «ainda não enviada ao cliente» in the context and the pitch; prices → «muda de agente no seletor do painel»                                                                                          |
| 14    | The Quotation Manager agent and its tests                                                                                 | `aiAuthoringBundles/LOBA_Quotation_Manager`, `specs/LOBA_Quotation_Manager-testSpec.yaml`                                                                                                                             |

## The Quotation Manager agent (Task 14)

`LOBA_Quotation_Manager`, label **Quotation Manager LOBA**, employee agent, one start block (`propostas`). Apex picks products, quantities, prices, discounts, the gift, risks and rates; the model reads the RFP and the notes, talks with the rep and copies Apex's lines. Tools:

- **Read:** `ler_proposta`, `propor_produtos` (also `recomecar_produtos` and `porque`), `preparar_proposta`, `comentario_aprovacao`, `propor_fase`, standard `abrir_registo` (Identify Record by Name) and `consultar_registos` (Query Records), cards through `__show_tool_results__`.
- **Write, each offered only in a turn after its summary:** `guardar_necessidades` (1), `gravar_produtos` (2), `criar_proposta` (3), `validar_proposta`, `submeter_aprovacao` / `retirar_aprovacao`, `apresentar` / `aceitar` / `recusar`, `mudar_fase`, `resumir_reunioes`.
- **Bound from action outputs, never retyped by the model:** the deal (`oportunidadeId` of Ler proposta), the product lines and the rep's earlier changes (`linhasJson`, `ajustes` → input `anteriores`, so «requisito 2 com 2» keeps an earlier «tira o 5»), the percentage as read (`percentagem` of Preparar proposta → Criar proposta), the proposal step (`etapa_proposta`: each lifecycle tool exists only at its step) and the stage an answer proposes (`fase` of Estado da proposta → `mudar_fase`).

## Release (2026-10-26, with Fábio's OK)

- **Quotation Manager v1 → v6** published and activated (v6 active); `LOBA_Agentes_Vendas` gives it to the rep (`agentAccesses`; a published preview as Ricardo worked a few minutes after the deploy). **Agente Comercial v16** published and activated (Task 13).
- **`LOBA_Testes_CLI`** (API Enabled), assigned to Ricardo only: the CLI login (`sf org login web --alias ricardo`), previews and checks as the rep. Not for real users: the panel doesn't need API.

### Previews

- **Draft, as Fábio, live actions.** A rep gets 404 from the authoring API, and the CLI then falls back to `test.api.salesforce.com`, unreachable here («fetch failed»). Story: needs → products → «tira o 5» then «requisito 2 com 2» (both kept) → 8 % → quote (8 % on equipment only) → validate → submit refused («Não tens gestor definido»). The traces show each write offered only in the turn after its summary. Found and fixed before publishing: lifecycle tools offered before any quote (now gated by step), product lines without their requirement numbers, a validated draft offered for validation again (the context now says «por validar» / «validada pelo comercial» and «precisa de aprovação do gestor»).
- **Published, as Ricardo, the whole Vila Galé story:** needs → products (blast chiller, contract, «sem produto» for the hood; 38 350 €, 43,3 kW of 60) → «porque sugeres o forno?» → «8» → quote 35 494 € (approval: 8 % > 5 %) → validated → submitted → **approved by Fábio** in Salesforce → «o Fábio já aprovou?» → presented (valid 30 days) → stage Proposta; on v2, accepted → stage Ganha. Found and fixed: «abatedor de temperatura, com registo HACCP» matched no product (the matcher now counts only the words some product name has, and the first word must name the product, so the hood still has none); the stage proposal came only when asked (Estado da proposta now returns it, bound for the next turn); the model dropped «(simulado)» from the client's words (instruction).

### Agent tests (`sf agent test`, Testing Center)

26 single-turn utterances, none writes (`specs/LOBA_Quotation_Manager-testSpec.yaml`, suite `LOBA_Quotation_Manager_Testes`). The suite runs as Fábio: Ricardo can't see the test definition (setup metadata). Partial names resolve word by word only among the user's own deals, so the utterances use a contiguous part of the deal's name.

| Run (version) | Topic     | Actions   | Outcome   | Fixed after                                                                                                                                    |
| ------------- | --------- | --------- | --------- | ---------------------------------------------------------------------------------------------------------------------------------------------- |
| 1 (v1)        | 1/26      | 22/26     | 23/26     | runtime topic is `topic_selector` (card answers record `propostas`); refusal history went to Query Records; a % asked early got no explanation |
| 2 (v3)        | 24/26     | 24/26     | 26/26     | «que desconto tem direito?» gave a generic sentence instead of the rule                                                                        |
| 3 (v4)        | 25/26     | 25/26     | 25/26     | totals answered by the step guide («qual foi a resposta do cliente?»)                                                                          |
| 4 (v5)        | 25/26     | 25/26     | 25/26     | two expectations misread by the judge, made precise                                                                                            |
| 5 (v5)        | 25/26     | 26/26     | 24/26     | price change not refused; products asked at step 1 without «primeiro as necessidades»                                                          |
| **6 (v6)**    | **25/26** | **26/26** | **26/26** | — (the topic miss is the off-topic case, which has no topic by design)                                                                         |

Each run judges free text with an LLM, so a case can flip between runs; the fixes went into the agent's routing, not into looser expectations, except where the judge misread a correct answer.

### Release steps

```bash
node <agentforce-generate skill>/scripts/index-agent.mjs force-app/main/default/aiAuthoringBundles/LOBA_Quotation_Manager/LOBA_Quotation_Manager.agent
sf agent validate authoring-bundle --json --api-name LOBA_Quotation_Manager
npm run deploy:passo7          # Apex, metadata and the bundle (draft)
sf agent publish authoring-bundle --json --api-name LOBA_Quotation_Manager   # with Fábio's OK
sf data query --json -q "SELECT VersionNumber, Status FROM BotVersion WHERE BotDefinition.DeveloperName = 'LOBA_Quotation_Manager'"
sf agent activate --json --api-name LOBA_Quotation_Manager --version <new>
sf agent preview start --json --api-name LOBA_Quotation_Manager --target-org ricardo   # published, as the rep
sf agent test create --json --spec specs/LOBA_Quotation_Manager-testSpec.yaml --api-name LOBA_Quotation_Manager_Testes --force-overwrite
sf agent test run --json --api-name LOBA_Quotation_Manager_Testes --wait 40 --result-format json
```

Draft preview: add `default_agent_user: "<your username>"` under `config`, preview with `--authoring-bundle … --use-live-actions`, and **remove it before deploying or publishing**. Previews and the story write data: reload the Passo 3 history afterwards (`0-limpar` and the loaders, then the risk batch).

**Still to do:** Task 15 (the PDF from Fábio's template «LOBA Proposta», Id `0EHbm00000RXYrN`) and Task 16 (demo script, README, CLAUDE.md, final review).
