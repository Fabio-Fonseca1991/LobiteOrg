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
- **Write, each offered only in a turn after its summary:** `guardar_necessidades` (1), `gravar_produtos` (2), `criar_proposta` (3), `validar_proposta`, `submeter_aprovacao` (Salesforce's standard **Submit for Approval**, through the Flow `LOBA_Submeter_Aprovacao`; see "Final review") / `retirar_aprovacao`, `apresentar` / `aceitar` / `recusar`, `mudar_fase`, `resumir_reunioes`.
- **Bound from action outputs, never retyped by the model:** the deal (`oportunidadeId` of Ler proposta), the product lines and the rep's earlier changes (`linhasJson`, `ajustes` → input `anteriores`, so «requisito 2 com 2» keeps an earlier «tira o 5»), the percentage as read (`percentagem` of Preparar proposta → Criar proposta), the proposal step (`etapa_proposta`: each lifecycle tool exists only at its step) and the stage an answer proposes (`fase` of Estado da proposta → `mudar_fase`).

## Release (2026-10-26, with Fábio's OK)

- **Quotation Manager v1 → v10** published and activated (**v10 active**: v7 added the PDF, v8 the route for a new version of a presented quote, v9 the final review's fixes and the standard Submit for Approval, v10 a validated quote offered for sending, not for validating again); `LOBA_Agentes_Vendas` gives it to the rep (`agentAccesses`; a published preview as Ricardo worked a few minutes after the deploy). **Agente Comercial v16** published and activated (Task 13).
- **`LOBA_Testes_CLI`** (API Enabled), assigned to Ricardo only: the CLI login (`sf org login web --alias ricardo`), previews and checks as the rep. Not for real users: the panel doesn't need API.

### Previews

- **Draft, as Fábio, live actions.** A rep gets 404 from the authoring API, and the CLI then falls back to `test.api.salesforce.com`, unreachable here («fetch failed»). Story: needs → products → «tira o 5» then «requisito 2 com 2» (both kept) → 8 % → quote (8 % on equipment only) → validate → submit refused («Não tens gestor definido»). The traces show each write offered only in the turn after its summary. Found and fixed before publishing: lifecycle tools offered before any quote (now gated by step), product lines without their requirement numbers, a validated draft offered for validation again (the context now says «por validar» / «validada pelo comercial» and «precisa de aprovação do gestor»).
- **Published, as Ricardo, the whole Vila Galé story:** needs → products (blast chiller, contract, «sem produto» for the hood; 38 350 €, 43,3 kW of 60) → «porque sugeres o forno?» → «8» → quote 35 494 € (approval: 8 % > 5 %) → validated → submitted → **approved by Fábio** in Salesforce → «o Fábio já aprovou?» → presented (valid 30 days) → stage Proposta; on v2, accepted → stage Ganha. Found and fixed: «abatedor de temperatura, com registo HACCP» matched no product (the matcher now counts only the words some product name has, and the first word must name the product, so the hood still has none); the stage proposal came only when asked (Estado da proposta now returns it, bound for the next turn); the model dropped «(simulado)» from the client's words (instruction).

### Agent tests (`sf agent test`, Testing Center)

26 single-turn utterances (27 since the PDF), none writes (`specs/LOBA_Quotation_Manager-testSpec.yaml`, suite `LOBA_Quotation_Manager_Testes`). The suite runs as Fábio: Ricardo can't see the test definition (setup metadata). Partial names resolve word by word only among the user's own deals, so the utterances use a contiguous part of the deal's name.

| Run (version)    | Topic     | Actions   | Outcome   | Fixed after                                                                                                                                                                                                                                                                  |
| ---------------- | --------- | --------- | --------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1 (v1)           | 1/26      | 22/26     | 23/26     | runtime topic is `topic_selector` (card answers record `propostas`); refusal history went to Query Records; a % asked early got no explanation                                                                                                                               |
| 2 (v3)           | 24/26     | 24/26     | 26/26     | «que desconto tem direito?» gave a generic sentence instead of the rule                                                                                                                                                                                                      |
| 3 (v4)           | 25/26     | 25/26     | 25/26     | totals answered by the step guide («qual foi a resposta do cliente?»)                                                                                                                                                                                                        |
| 4 (v5)           | 25/26     | 25/26     | 25/26     | two expectations misread by the judge, made precise                                                                                                                                                                                                                          |
| 5 (v5)           | 25/26     | 26/26     | 24/26     | price change not refused; products asked at step 1 without «primeiro as necessidades»                                                                                                                                                                                        |
| **6 (v6)**       | **25/26** | **26/26** | **26/26** | — (the topic miss is the off-topic case, which has no topic by design)                                                                                                                                                                                                       |
| 7 (v7, 27 cases) | 25/27     | 25/27     | 24/27     | two correct answers misread by the judge (wording made precise); «abre a proposta da Ramiro» found nothing: the suite ran minutes after a reload, before the search index had the new quotes; two refusals didn't read the deal this time (the action check flips with that) |
| **8 (v10)**      | **25/27** | **27/27** | **27/27** | — (topic: the off-topic case has none by design; «Abre a proposta da Cervejaria Ramiro» was recorded under `topic_selector` instead of `propostas`, with the right action and answer)                                                                                        |

Each run judges free text with an LLM, so a case can flip between runs (run the suite some minutes after a reload, for the search index); the fixes went into the agent's routing, not into looser expectations, except where the judge misread a correct answer.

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

## The PDF (Task 15, 2026-10-26)

Fábio built the quote template **«LOBA Proposta»** in Setup (logo, Bill To, lines with Discount, totals, «Valores sem IVA. Proposta válida por 30 dias.») and activated it. Templates aren't metadata (not queryable either), so its Id lives in the rules record: `LOBA_Regra_Proposta__mdt.Padrao.LOBA_Modelo_Pdf_Id__c` = `0EHbm00000RXYrN`. **If the template is recreated, update that Id.**

- **`LOBA_GerarPdf`** («LOBA Gerar PDF») renders the quote through the template viewer the standard _Create PDF_ uses (`/quote/quoteTemplateDataViewer.apexp?id=…&summlid=…`, `PageReference.getContentAsPDF()`) and saves it as a `QuoteDocument` (the quote's _Quote PDFs_), in user mode. Only for a validated quote and, above the limits, one approved by the manager. Rendering counts as a callout, so all PDFs are rendered before the single insert. Tests can't render a page: they get a fixed blob. 5 tests, as the Minimum Access rep.
- **Checked in the org as Ricardo** (REST action call, then the published agent): the PDF of Grande Real's quote 00000718 (319 KB, 1 page) has the quote number, Prepared By Ricardo Quaresma, the contact, Bill To and address, the five lines with quantities, Grand Total 45 000,00 €, Discount 0,00 % and «Valores sem IVA. Proposta válida por 30 dias.» The undocumented viewer route works here, so the fallback (the standard Create PDF button) isn't needed.
- **Agent (v7):** `gerar_pdf` is offered from step 4 to step 8 · Aceite, in a turn after the quote was shown; the rep's request is the OK (the PDF is only attached to the quote, never sent). After validation without approval, or at step 6 · Aprovada, the agent offers the PDF.
- **For Fábio (settings, not code):** the PDF prints **Company Address: United States** (Setup → Company Information: set LOBA's address in Portugal, or take the field out of the template), and the template's labels come out in **English** («Grand Total», «Bill To»…) because they follow the language of the user who generates it (Ricardo's user language: Português to get them in Portuguese).

## Rehearsal, quality checks and the demo (Task 16, 2026-10-26)

### Rehearsal on the published agent, as Ricardo, with Fábio approving

| Story                           | What happened (v8 unless noted)                                                                                                                                                                                                                                                                                                                                                          |
| ------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Vila Galé Ponte de Lima (v1–v2) | Needs from the RFP and meetings (6 + deadline) → products (38 350 €, the hood «sem produto», 43,3 kW of 60) → «porque sugeres o forno?» → «8» → quote 35 494 € (8 % on equipment, approval: 8 % > 5 %) → validated → submitted → **approved by Fábio** → read back → presented (valid 30 days) → stage Proposta → accepted → stage Ganha                                                 |
| Grande Real version 2           | «Prepara uma nova versão» → loyalty 5 % (client since 15/06/2021, last win 20/09/2026), the cleaning kit at 100 % for the Premium oven, 42 995 € → approval → created (00000886 synced, 00000866 Presented and **Substituída**) → validated → submitted → **approved by Fábio** → «o Fábio já aprovou?» → «quero o PDF» → presented (valid until 25/11/2026); the deal stays in Proposta |
| PDF                             | Grande Real's PDF (319 KB): the lines with 5,00 % on equipment, the kit at 100,00 %, overall discount 4,64 %, Bill To, contact, Prepared By Ricardo Quaresma, «Valores sem IVA. Proposta válida por 30 dias.»                                                                                                                                                                            |

Fixed during the rehearsal: a quote's doubts said «Necessidades por validar: Indica pelo menos um requisito.» for a deal whose products came before the Quotation Manager; it now says «Necessidades por confirmar: os produtos não foram comparados com um pedido do cliente.»

**Settings Fábio changed (2026-10-26):** Company Information country Portugal (the PDF printed «United States»); Ricardo's language Português (pt_BR, the fully supported Portuguese), so the template labels come out in Portuguese, Brazilian wording («Número da cotação», «Faturamento», «contato»). For European wording, replace those labels in the template with text or override them in Translation Workbench.

### Quality checks

- **Apex:** every LOBA test in the org after the last deploy (numbers in the ledger and below); Passo 7 dry-run 217 tests, no coverage warning.
- **Code Analyzer** (Recommended rules, LOBA classes and triggers): 1 564 findings in 141 files: 0 critical, 10 high, 755 moderate, 796 low, 3 info. The 10 high are `ApexCRUDViolation`: 6 in the documented system-mode summaries (`LOBA_ResumoPropostas`, `LOBA_ResumoReunioes`: reps read those fields, never edit them), 4 reads around the approval (the approval history of a quote found in user mode, the user's own manager, the pending item to recall). User mode there is an optional follow-up, provided a Minimum Access submitter can still recall. The rest is test style (528 tests without `runAs`, 495 method names with underscores, 259 missing ApexDoc) and complexity (78 cyclomatic, 57 cognitive, 60 long parameter lists).
- **Agent tests:** see the table above (27 cases; run 8 on v10: actions and outcomes 27/27).

### Lessons

- **Draft preview as the builder, published preview as the rep.** A Minimum Access rep gets 404 from the authoring API; the CLI then tries `test.api.salesforce.com` (unreachable here) and reports only «fetch failed». The published agent works for the rep a few minutes after `agentAccesses` is deployed.
- **Bind what passes between turns.** Every value one tool hands the next (the deal, the lines, earlier changes, the %, the step, the proposed stage) comes from an action output into a variable; the model never retypes it. The draft preview showed the model dropping data whenever it had to carry it.
- **Gate by step, not only by turn.** Turn counters stop a write in the same turn as its summary; the proposal step stops a write that makes no sense yet (validate before a quote exists).
- **A concrete question beats the step guide.** «Quanto fica com os descontos?» must call the summary even when the quote was already presented.
- **Words that no product has can't tell products apart.** The RFP's «com registo HACCP» made the blast chiller «sem produto» until the matcher ignored them.
- **The search index lags a reload.** Run Identify Record by Name checks (and the test suite) some minutes after reloading.
- **LLM judging varies.** Fix routing, not expectations; loosen an expectation only where the judge misread a correct answer, and record each run.

### Demo script (Passo 7)

Before: rebuild the history for the day and reload (`docs/passo3/build-notes.md`), wait a few minutes for the search index, log in as Ricardo in one browser and as Fábio in another.

1. **As Ricardo, Quotation Manager LOBA:** «Prepara a proposta para o Vila Galé Ponte de Lima» → the needs from the RFP and meetings → «OK».
2. The products, with the hood «sem produto no catálogo» and the kitchen's power → «porque sugeres o forno?» → «OK».
3. The new client's first purchase → «8» → the summary (8 % on equipment, approval because 8 % > 5 %, risks, acceptance rate) → «OK» → «sim, valida» → «sim» (submitted).
4. **As Fábio:** approve the quote with a comment.
5. **As Ricardo:** «O Fábio já aprovou?» → «quero o PDF» → open the quote's PDFs → «Apresentei a proposta» → «OK» → the stage change → «sim».
6. Grande Real: «Prepara uma nova versão da proposta do Grande Real» → loyalty 5 %, the free cleaning kit, approval, the first version Substituída.
7. Switch to the **Agente Comercial LOBA**: «Analisa a oportunidade do Vila Galé Ponte de Lima» (the quote's status and the pitch read the Quotation Manager's records); «Quanto custa o forno?» → «muda para o Quotation Manager».
8. Show the agent test results (Testing Center, suite `LOBA_Quotation_Manager_Testes`) and the approval history on the quote.

## Final review and fixes (2026-10-26)

A whole-branch review (every Passo 7 commit, against the plan and the design) found six Important points and fourteen Minor ones. The six, and one Minor re-graded Important, were fixed test-first (RED, then GREEN) and deployed after a green `validate:passo7` (223 tests):

| Fix                                                                                                 | How                                                                                                                                                                     |
| --------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Gravar produtos rewrote the synced quote's lines (a Presented quote went from 1 line to 6)          | It stops the sync before replacing the deal's lines (`LOBA_GravarProdutos`)                                                                                             |
| A quote could be prepared and created on a won or lost deal                                         | Preparar and Criar refuse a closed deal («A oportunidade está fechada…»)                                                                                                |
| A rep could mark any line as a gift (out of the highest discount) and skip approval                 | Validation rule `QuoteLineItem.LOBA_Oferta_So_Consumivel`: a gift is a consumable at 100 % (in a formula, 100 % is 1)                                                   |
| A contract line ignored the contract's length                                                       | On a Contrato deal, one per year unless the rep said otherwise (source «duração do contrato», `LOBA_Quantidades`)                                                       |
| `criar_proposta` stayed offered after new products were proposed (it would use the old lines)       | `propor_produtos` and `recomecar_produtos` reset `preparada` (`porque` changes no product, so the summary stays valid)                                                  |
| The sample history shifted (20 deals replaced) because Passo 7 added Hotel rural to two products    | The generator hides those additions from the history (`TIPOS_PASSO7`); checked against the pre-Passo 7 generator and catalogue; regenerated for 2026-10-26 and reloaded |
| A declined stage proposal stayed open, so a later «sim» could move the stage (re-graded from Minor) | `mudar_fase` only in the turn right after the proposal (`fase_turno + 1 == turno`)                                                                                      |

After the fixes, every LOBA test passes in the org: 602 tests in 60 classes, 94 % coverage on the run, 90 % org-wide. After the published checks, the history was reloaded for 2026-10-26 (`0-limpar`, the 32 loaders, the risk batch): 153 deals, all Ricardo's; risk 6 Alto, 10 Médio, 14 Baixo (Grande Real Alto 60, A Brasileira 0); 148 quotes, none Denied without a reason and the client's words; 4 open alerts; Vila Galé Ponte de Lima at «1 · Necessidades por validar».

### Standard actions (Fábio's choice, 2026-10-26)

Asked whether the agent used standard configuration wherever possible, Fábio chose to switch the approval to the standard action and keep the rest custom, with reasons:

- **Submit for Approval: standard.** Agentforce has no standard agent action for approvals, and an agent can't call a standard invocable action without one («Please specify a source when using an OOTB target» at publish). So the declarative Flow **`LOBA_Submeter_Aprovacao`** calls Salesforce's core action `submit` (process `LOBA_Aprovacao_Proposta`, comment «Submetida pelo Quotation Manager LOBA.»), and the agent calls the Flow. The rule the approval process can't read (the limits are custom metadata) stays in Apex as the agent's gate: `LOBA_SubmeterAprovacao.motivoParaNaoSubmeter`, returned by Validar proposta and Ler proposta as `podeSubmeter`, `propostaId` and `motivoSubmeter` («Porque não pode submeter»). Checked on the published v9 as Ricardo: quote 00001331 In Review, process Pending, submitted by Ricardo, approver Fábio; Fábio approved it («Go for it») and the agent read it back with the PDF or presentation as the next step. On v10, Grande Real's validated new version (00001332, 42 995 €) is offered for sending in a fresh session, not for validating again.
- **Recall: custom** (`LOBA_SubmeterAprovacao`, modo retirar). The standard Recall Approval Submission works on Flow approval submissions, not on an Approval Process.
- **Update Record: custom** for the quote's status and the deal's stage. The standard action would lose the refusal reason read from the rep's words, the never-backwards stage rule and the quote lifecycle rules (Substituída, validation reset).
- **Summarize Record: custom** for the meetings. The standard action only drafts a summary; ours saves the labelled summary the rep approved.

**Flows a rep runs need flow access that counts.** Ricardo has no Run Flows (Minimum Access, and none of his five permission sets). A `flowAccesses` entry in `LOBA_Agentes_Vendas` only counts when the Flow sets `isAdditionalPermissionRequiredToRun` («Override default behavior and restrict access to enabled profiles or permission sets»). Without it, the agent silently dropped the Flow tool for him (the trace's enabled tools didn't list it, and the model answered with Query Records), and the Quote's «Validar proposta» button couldn't start. Both Passo 7 Flows now set it, and so does the Passo 5 Flow **«Marcar como tratado»** (`LOBA_Marcar_Alerta_Tratado`, in `manifest/passo5.xml`; deployed on its own with Fábio's OK, 2026-10-26), the alert button Ricardo needs now that the alerts are his.

### Deferred (Minor, for Fábio to decide)

1. Refusal reasons are matched by substring in row order («prazo de pagamento» → Prazo de entrega) and written at once; ask back when two match, and match whole words (`LOBA_EstadoProposta`).
2. The «a change clears the validation» rule is tested only for a quantity change (not a line added or removed, a discount or price change, or the header discount).
3. A corrected needs list, the meeting summary, and presented/accepted/refused can be saved in the same turn their text is written, without the one-line confirmation.
4. Read tools bound to the current deal answer for it when the rep names another deal; a failed `ler_proposta` keeps the previous deal.
5. «Quanto fica a proposta» on a presented quote recomputes with today's rules without saying so; while In Review, every summary is refused.
6. Meeting numbers on the deal are updated by triggers only and go stale («Próxima reunião» in the past); refresh them in the 06:00 batch.
7. Misleading messages: `LOBA_Estado_Via_Aprovacao` names «Validar proposta» as a way to request approval, and the button's result asks «queres que a submeta?», which the button can't do.
8. Uneven error handling: Guardar necessidades and Gravar produtos don't catch DML errors (the rep sees the generic agent error, not the rule's pt-PT text), recall appends raw platform text, Gerar PDF doesn't catch a render failure, and the template Id record is org-specific.
9. Input edge cases: quantity 0 is accepted, then refused by Gravar; very large numbers throw; an impossible PRAZO date may roll over; `LOBA_PercentagemComercial.MAX = 10` is hardcoded.
10. Rep-editable control fields: `Quote.LOBA_Substituida__c` (takes a refusal out of the rates) and `LOBA_Validada_Por__c`.
11. The standard Create PDF and Email Quote buttons on the rep's Quote layout skip the validation and approval checks.
12. The RFP enters the context raw and multi-line without an end marker; fake «PROPOSTA nº …» lines in it could be relayed as history.
13. `validate:passo7` / `deploy:passo7` list two test classes twice and omit the Passo 5/6 tests that exercise the new Event and Task triggers.
14. The invocables query and write per request: fine for the agent, not for bulk callers.

### More lessons

- **A standard invocable action needs a standard agent action as its `source`.** Where Agentforce has none (approvals), call the standard core action from a small autolaunched Flow.
- **Check a rep's tools in the published trace.** A tool the rep can't run is dropped without an error; the enabled-tools step is the only sign.
