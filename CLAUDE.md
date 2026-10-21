# CLAUDE.md · Lobite / LOBA Agentes Salesforce

Context for Claude Code working in this repo. Read this first, then `docs/README.md`.

## What this project is

- **Goal:** build two Agentforce agents on Salesforce for LOBA, which sells professional kitchen equipment and assistance contracts to Portuguese food & beverage clients (hotels, alojamento local, cafés, bars, take-away).
  - **Agente Comercial:** helps sales reps qualify accounts, prioritise the pipeline and prepare visits/objections.
  - **Quotation Manager:** builds quotes, filtering plausible products by establishment type and potential.
- **Owner:** Fábio (GitHub `Fabio-Fonseca1991`).
- **Academic project, taken very seriously.** Deadline for delivery: **27 November 2026**. Prefer the most important, practical scope over completeness; a working, demoable flow beats breadth.
- **Language:** the domain docs, field labels, picklist values and validation error messages are in **Portuguese (pt-PT)**. Code, API names and commits can stay in English. All custom metadata uses the `LOBA_` prefix.

## Where the work happens

Work is shared between this VS Code setup and a **Claude project ("Lobite")** where other Claude sessions plan, write documents and open PRs against this repo. To stay in sync:

- Always `git pull` before starting; the cloud sessions push to `claude/*` branches and open PRs.
- Decisions made in either place should land in `docs/` (or this file) so the other side sees them.
- Don't rewrite history on `main`; open PRs.

## Current state (2026-10-20)

- The repo is a **raw `sf project retrieve`** of a Developer Edition org (API 67.0, ~4.9k files under `force-app/main/default`): standard objects, layouts, profiles, settings. Only ~100 files are ours. **Never deploy `force-app` wholesale**; use `npm run validate:passo1` / `npm run deploy:passo1` (manifest + layout assignments).
- **The Lobite Lightning app is where all work happens** (`applications/Lobite.app-meta.xml`, utility bar `Lobite_UtilityBar`, created by Fábio 2026-10-14). New tabs, record pages and agent surfaces go into this app; `LOBA_Agentes_Vendas` grants its visibility.
- **Passo 1 data model is deployed to LobiteOrg** (record types, value sets, 31 Account fields, formulas, CMDTs, validation rules, permission set `LOBA_Agentes_Vendas`). See `docs/passo1/build-notes.md`. One LWC (`lobaEstabelecimentos`); Apex since Passo 4.
- **Org My Domain is `lobite-dev-ed.develop.my.salesforce.com`** (renamed 2026-10-14; the old `orgfarm-a425c923a4` URL redirects and breaks CLI writes). Log in with `--instance-url https://lobite-dev-ed.develop.my.salesforce.com`.
- **Sample data: 15 Entidades + 55 Estabelecimentos** (5 per tipo) built from real public registers with simulated commercial fields; see `data/passo1/contas-exemplo.md`. Reload with the scripts in `data/passo1/apex/` (`0-limpar` removes them).
- Agent metadata: the Agente Comercial's source is its Agent Script bundle (`aiAuthoringBundles/LOBA_Agente_Comercial`, in `manifest/passo6.xml`); `sf agent publish` generates the runtime metadata (`aiAgents/`, `aiAgentDefinitionVersions/`, git-ignored). No prompt templates yet.
- Org has AgentPlatform and EinsteinGpt enabled; EinsteinCopilot and Bot settings disabled. Permission set `AgentforceComercial` and PSG `Agentforce_Permissions` exist.
- **Record pages deployed** (Dynamic Forms): `LOBA_Estabelecimento_Record_Page` and `LOBA_Entidade_Record_Page`, assigned in the Lobite app per record type for profiles Admin and Standard (desktop and phone). Visibility: registo/quartos only for alojamento, lugares/refeições only for restauração, meses only when sazonal, Empresa section only when `Parent.Name` is blank (lookups can't use EQUAL in visibility rules). Lobite uses the org theme `LobiteBranding` (app override off).
- The Entidade page lists its Estabelecimentos with the LWC `lobaEstabelecimentos` (Lightning has no child-Account related list).
- **Review fixes (2026-10-14):** LOBA page layouts for the New/Edit forms (assigned per record type), Dimensão UE reads the Conta-mãe, three extra data-quality rules (closed months, Conta-mãe must be Entidade, NIF check digit), 4 Account list views, Lobite tabs tidied, regional reference filled from INE 2025, sample-data sources in `data/passo1/fontes/`. Details in `docs/passo1/build-notes.md`.
- **Passo 2 (Opportunity model + catalogue) deployed and catalogue loaded** (2026-10-15; design approved by Fábio 2026-10-14; org currency is EUR): 3 Opportunity record types with sales processes (Projeto de cozinha, Substituição de equipamento, Contrato), 21 Opportunity fields, Contact/Activity/Quote fields, 6 validation rules, record page `LOBA_Oportunidade_Record_Page`, and a 34-product F&B catalogue with 8 Product2 filter fields (data in `data/passo2/`). The source of the design is the "Modelo de dados F&B" tab of Fábio's Claude Doc _Roadmap — Agente Comercial & Quotation Manager_ (not in the repo). See `docs/passo2/build-notes.md`; deploy with `npm run validate:passo2` / `deploy:passo2`.
- **Passo 3 (sales history + showcase records) loaded** (2026-10-15, roadmap Fase 1.3–1.4): 47 fictional contacts (`@exemplo.invalid`), 120 closed + 30 open opportunities with lines, tasks, meetings and contact roles, on 30 Passo 1 accounts, and **139 proposals as Quotes synced to their deals** (Presented / Accepted / Denied, added 2026-10-16). Showcases: Comercial (Grande Real, 45 000 €, risco Alto), Role-play (Cervejaria Ramiro), Quotation (Vila Galé Ponte de Lima, RFP + 2 meetings), Controlo (A Brasileira). Permission set `LOBA_Carga_Dados` (Set Audit Fields) is assigned to Fábio. **Before a demo, rebuild with the day's date and reload** (risk signals are "days since"). See `docs/passo3/build-notes.md`.
- **Passo 4 (context service, roadmap 1.5) deployed** (2026-10-15): `LOBA_OpportunityContextService` (+ Selector, Formatter, `LOBA_OpportunityContext`, `LOBA_PicklistLabels`) builds, read-only and in user mode, the facts both agents and the risk engine read: activity, decision-maker and last emails, purchases, similar deals (same record type + tipo, widened to categoria under 5), the proposal (Quote), "sem dados". 7 queries for any number of opportunities (similar deals in `LOBA_SimilarDeals`, gaps in `LOBA_OpportunityContextGaps`). 44 tests, 96 % coverage; `LOBA_TestDataFactory.createShowcases()` builds the four showcases for later tests. Report **LOBA Relatórios / Oportunidades fechadas por mês** (Gate F1). See `docs/passo4/build-notes.md`.
- **Opportunity stage API names carry accents** (Qualificação, Levantamento técnico, Renovação, Negociação; fixed 2026-10-15): Salesforce keeps a stage's label equal to its API name and can't rename stages, so use the accented names in formulas, Apex and data. See `docs/passo2/build-notes.md`.
- **Passo 5 (risk engine, roadmap Fase 2.1–2.2) deployed** (2026-10-15, rules approved by Fábio): same signals and levels as the roadmap (Alto ≥ 60, Médio 30–59), but each signal's limit and weight come from `LOBA_Regra_Risco__mdt` per record type, **segment (the account's Potencial A/B/C)** and stage, most specific rule wins. New signal "Época alta a chegar"; alert minimum per segment (10 000 / 5 000 / 1 500 €). `LOBA_RiskScoringService` reads the Passo 4 context; batch **LOBA Risco diário** at 06:30 writes score, level and reasons; invocable "LOBA Calcular risco" for Flows and the agent. 77 tests, 97 %. Sample data: 6 Alto, 10 Médio, 14 Baixo; Grande Real Alto 60. "Fase parada" only fires after a real stage change. See `docs/passo5/regras-risco.md`.
- **Passo 5 alert ladder (roadmap Fase 2.3) deployed** (2026-10-15, design approved by Fábio): after the 06:30 risk batch, open Alto deals at or above their segment minimum get an alert (`LOBA_Alerta__c`) and a bell notification to the owner; if the rep hasn't acted, an "ALERTA" email at +6 h and an escalation to his manager (or group **LOBA Gestores**) at +24 h (Flow **LOBA Escada de alertas**). "Treated" = activity, next step, stage/close date change, Decisor added, or the **Marcar como tratado** button with a note. Report **Alertas por estado e tempo de reação**. See `docs/passo5/alertas-design.md` (demo steps at the end).
- **Deploying risk classes:** Setup → Deployment Settings allows deployments with pending Apex jobs (ticked by Fábio 2026-10-15), so the scheduled job **LOBA Risco diário** no longer blocks `deploy:passo5`.
- **Passo 6 (Agente Comercial, roadmap Fase 3) in progress** (design and plan approved by Fábio 2026-10-15: `docs/passo6/agente-comercial-design.md`, `agente-comercial-plano.md`): done so far, the 6 real prospect hotels (Passo 1 loader `8-prospects-passo6`), the probability of success (`LOBA_Probabilidade`, an estimate by rules with its factors), the name search (`LOBA_Pesquisa`) and the actions **LOBA Contexto da oportunidade**, **LOBA Listar oportunidades** (by period and probability, with the weighted forecast), **LOBA Resumo da conta** (profile, signals, deals, purchases, INE reference vs Portugal) and **LOBA Sinais de oportunidade** (where to create deals; rules in `LOBA_SinaisConta`); deploy with `npm run validate:passo6` / `deploy:passo6`. Also the daily season batch **LOBA Época diária** (06:00).
- **Agente Comercial live as version 14** (2026-10-21, at Fábio's request; versions 1–13 inactive): `LOBA_Agente_Comercial` (Agent Script, `aiAuthoringBundles/`), employee agent, the week plan and calendar + the four read actions + the emails to answer + the sales pitch + role-play + record cards + product recommendations, in the Agentforce panel via `LOBA_Agentes_Vendas`. Every user turn starts at the start block; Agentforce has no pt_PT agent language (pt_BR declared, the instructions keep pt-PT); draft preview needs a temporary `default_agent_user` (CLI bug). Publish and activate only with Fábio's OK. See `docs/passo6/build-notes.md`.
- **Week plan (Passo 6 task 4) live in the agent's version 2** (2026-10-16): action **LOBA Planear semana** (`LOBA_PlanearSemana`, rules in `LOBA_PlaneadorSemana`) builds the rep's week (visits by region, tasks by channel, nearby prospects in free slots, Portuguese holidays from Business Hours **LOBA Portugal**) and saves nothing; every Alto deal gets a visit (Fábio, 2026-10-16). The agent calls it through `planear_semana`, `planear_proxima_semana` (next week as its own tool, the flag bound, so a Monday request never plans next week) and `ajustar_plano`. Optional agent date inputs are `String` (the model sends "" and a `Date` input fails). Next: the calendar writes (task 5), version 3 and the agent tests.
- **Calendar writes (Passo 6 task 5) live in version 3** (2026-10-16): after the rep's OK, **LOBA Agendar semana** puts the plan in his Calendar and Tasks (address, decision-maker, full why; Activity field `LOBA_Plano_Semana__c` tags it), **LOBA Criar tarefa** creates a task, meeting or log from his words ("amanhã às 10h", parsed in Apex by `LOBA_DataHora`), **LOBA Anular plano** takes back the agent's open items. Re-planning only adds; the chat plan is short, the records carry the detail; the agent gates every write on a turn counter (Fábio, 2026-10-16). Calendar and Tasks tabs in Lobite. Next: the agent tests (task 7: 20–30 utterances with `sf agent test`).
- **Sales pitch (Passo 6, asked and approved by Fábio 2026-10-16) live in versions 4–5:** `LOBA_Pitch` / `LOBA_PitchArgumentos` pick, from the deal's facts only, three arguments (a deadline, the fit, trust in LOBA, the need), the likely objections, the ask for the stage and what to fix before calling; **LOBA Contexto da oportunidade** returns it (always in Proposta, or with `pitch`), the agent's `preparar_pitch` shows it and the practice raises its objections and checks its arguments. Salesforce's prompt-injection check can block an in-character line in the practice: the rep says it again. See `docs/passo6/build-notes.md`.
- **Emails to answer (Passo 6, asked by Fábio 2026-10-19, route approved by his team 2026-10-20) live in version 6:** client emails are standard EmailMessage records (Enhanced Email, as Einstein Activity Capture and the Outlook/Gmail integrations save them); **LOBA Emails por responder** (`LOBA_EmailsPorResponder`, rules in `LOBA_EmailsPrioridade`) ranks the unanswered ones as Urgente e importante / Urgente / Importante / Pode esperar with the reasons; answered = Replied or the rep reached the sender later. Read-only: the agent never sends emails, it may draft a reply. Received-email tasks don't count as the rep's activity (risk, alerts, week plan). Demo emails: Passo 3 `25-emails.apex`, timed from when it runs. See `docs/passo6/build-notes.md`.
- **Standard actions first (Fábio, 2026-10-20):** use Salesforce's default agent actions or subagents whenever possible; custom Apex only where none does the job. Versions 7–9: record cards (Identify Record by Name, and the LOBA actions return their deals as records), product recommendations through one action (`LOBA_AvaliarProdutos`: suggests from the deal or finds by name or family, rules for pros and cons, never prices) and Query Records for other records (contacts, proposals). Check answers with cards on the published agent: there the model may shorten its text. Clickable cards are a must in every opportunity answer (Fábio, 2026-10-21): **the panel shows cards only when the model calls the platform tool `__show_tool_results__`**, which ends the turn with a caption (found 2026-10-21 in the traces; versions 10–13 told the model to write every line, so it skipped the tool). Since version 14 opportunity lists, `abrir_registo` and `consultar_registos` call it with a short caption (count, order, total, weighted forecast); only a list asked by risk ("Dá-me as Opps por Risco") comes as text without cards (tool `listar_com_risco`); analyses, emails and products stay full text. At most 5 cards per answer. Copy standard declarations from an Agent Builder agent (see `docs/passo6/build-notes.md`).
- **Review fixes (2026-10-20, all approved by Fábio; Apex deployed and the agent published as versions 10–14 with Fábio's OK, 2026-10-20/21):** "anula o plano" keeps the visits and tasks the rep changed after scheduling; Criar tarefa finds contacts with a role on the deal and at the Conta-mãe; email urgency ignores negated words ("sem urgência"); the pitch practice reads the deal facts without the client's email text (input `treino`); a day's visits stay within 50 km, in driving order; days and times in more of the rep's words ("10 e meia", "30 de novembro"); same-name records as candidates; next week/month/quarter in the pipeline list; no class over 500 lines; the Task 7 agent tests drafted in `specs/LOBA_Agente_Comercial-testSpec.yaml`. The scheduling gate `ultimo_resumo` of part 2 was taken out after the draft preview: with it, "põe o plano no calendário" after another question answered "Plano agendado!" and wrote nothing; version 9's turn gate stays. See `docs/passo6/build-notes.md`.
- **Daily jobs:** **LOBA Época diária** 06:00 (`LOBA_AccountSeasonBatch`: the Passo 1 fields days to high season and works window) and **LOBA Risco diário** 06:30 (risk, then the alerts).
- **Follow Salesforce standards** (Fábio, 2026-10-16): every business step gets its standard record and lifecycle, sample data included (proposals are synced Quotes, not just a stage and an email).

## Passo 1 · Account data model for F&B (v3, cut scope)

Full spec: `docs/passo1/Passo1_Modelo_Dados_FB_v3.pdf` (Portuguese, 22 pages). Rationale for the cut: `docs/passo1/scope-cut-proposal.md`.

Core idea: **facts in, profile calculated, agent acts on the profile.** Reps fill factual indicators; formulas and a daily batch compute the profile (`LOBA_Perfil__c`, `LOBA_Potencial__c` A/B/C, dimension class, days to high season, works window). Agents always start from Perfil and Potencial; if they're empty, the agent says the account is incomplete before recommending.

Account has two record types: **Entidade** (legal entity / group) and **Estabelecimento** (the physical site).

### Kept tipologia (decided by Fábio, 2026-10-14)

| Categoria                       | Tipo                                                                    | CAE-Rev.4          | Stars  |
| ------------------------------- | ----------------------------------------------------------------------- | ------------------ | ------ |
| Empreendimento turístico (RNET) | Hotel                                                                   | 55101              | 1–5    |
| Empreendimento turístico (RNET) | Pousada                                                                 | 55103              | 3 or 4 |
| Empreendimento turístico (RNET) | Hotel rural                                                             | 55106              | 3–5    |
| Empreendimento turístico (RNET) | Turismo no espaço rural (casa de campo, agroturismo, turismo de aldeia) | 55202              | none   |
| Alojamento local (RNAL)         | AL Moradia, AL Apartamento                                              | 55201              | none   |
| Restauração e bebidas           | Take-away / refeições prontas                                           | 56116              | —      |
| Restauração e bebidas           | Café 56301, Bar 56302, Pastelaria / casa de chá 56303                   | 563xx              | —      |
| Restauração e bebidas           | Restaurante (added by Fábio, 2026-10-14)                                | 56111–56115, 56117 | —      |

So `LOBA_Categoria__c` has 3 values and `LOBA_Tipo_Estabelecimento__c` 11. Everything else (hotel-apartamento, aldeamento, AL hostel, restauração coletiva, catering, cantinas) is **out**.

Restaurante playbook (adds a row to PDF p. 9): buys full kitchens (fogões, fornos combinados, frio, lavagem) and assistance; decided by the owner or chef, or by the group's operations when there's a Conta-mãe; cycle is short for breakdowns and long for remodelações; main playbook Substituição + Projeto de cozinha.

### Indicadores fortes da conta: 29 of 39 fields kept

Rule: a field stays if a formula, a validation rule or one of the two agents reads it.

| Group                    | Fields                                                                                                                    |
| ------------------------ | ------------------------------------------------------------------------------------------------------------------------- |
| Identidade e registo (8) | Registo_Turismo, Estado_Registo, Classificacao, NIF, CAE, Gestao, Compras_Centralizadas, Num_Unidades                     |
| Dimensão (7)             | NumberOfEmployees, Dimensao_UE (formula), AnnualRevenue, Colaboradores, Num_Quartos, Lugares, Refeicoes_Dia               |
| Sazonalidade (3)         | Sazonalidade, Meses_Epoca_Alta, Meses_Fechado                                                                             |
| Geolocalização (4)       | Billing address + geocode, Regiao, Zona, Distancia_Armazem_km                                                             |
| Cozinha e sinais (7)     | Ano_Ultima_Remodelacao, Fornecedor_Atual, Fim_Contrato_Assistencia, Apoio_Financeiro, Prazo_Apoio, Type, Ultima_Encomenda |

Cut (do not build): Operador_Concessionario, Fim_Concessao, Compra_Publica, Registo_Verificado_Em, Publico_Principal, Colaboradores_Epoca_Alta, Ocupacao_Media, Pontos_FB, Certificacao_Sustentavel, Intervalo_Encomendas_Dias.

Also in scope: batch fields `LOBA_Dias_Ate_Epoca__c`, `LOBA_Em_Janela_Obras__c`; CMDTs `LOBA_Regra_Risco__mdt`, `LOBA_Referencia_Regional__mdt` (optional `LOBA_Limiar_Potencial__mdt`); permission set `LOBA_Agentes_Vendas`; ten sample accounts. Implementation order is on page 21 of the PDF.

## Ideas to make it stand out (ranked, effort in brackets)

1. **One end-to-end demo story** (medium): e.g. a 4-star RNET pousada; Agente Comercial qualifies it, Quotation Manager builds the quote, quote ends as a PDF on the Opportunity.
2. **Portuguese legal data drives the agent** (low–medium): agent reasons with CAE and tipologia ("Hotel rural, CAE 55106, 4 stars, so offer this range").
3. **Agentforce Testing Center results** (low): 20–30 test utterances with expected topic/action, show the pass rate.
4. **Human in the loop** (low–medium): discounts above a threshold go to an approval process; agent escalates when unsure.
5. **Before/after metrics** (low): dashboard with quotes by agent, time to quote, conversion.
6. **Clean repo + automated deploy checks** (medium): tidy SFDX project, GitHub Action validating deploys, README with architecture diagram. Drop first if time is short.

Avoid: voice channels, Data Cloud, extra agents beyond the two. Testing Center and approval-process availability in the org are not yet confirmed.

## Working rules

- Don't deploy to or change the org without Fábio's say-so; build metadata in source, validate, open a PR.
- Keep scope tight: anything not in the kept lists above needs Fábio's approval.
- Validation error messages short and clear, in Portuguese.
- Commands: `npm run validate:passoN` / `npm run deploy:passoN` for N = 1–5 (never `-d force-app`; Passo 4 runs its Apex tests), `npm run data:passo1` / `data:passo2` / `data:passo3` (rebuild sample data), `npm test` (LWC Jest), `npm run lint`, `npm run prettier`, `sf project retrieve start --metadata …` for single components.
- On Windows PowerShell 5.1, pass multi-line commit messages with `git commit -F <file>`: embedded double quotes get mangled.
