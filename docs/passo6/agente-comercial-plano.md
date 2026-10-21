# Agente Comercial (Passo 6, Fase 3) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** An Agentforce employee agent that plans the rep's week, analyses deals and accounts with a probability of success, suggests next steps, role-plays the client, and writes tasks and meetings only after the rep's OK, using only org data.

**Architecture:** Invocable Apex actions compute every fact (on top of the Passo 4 context service and the Passo 5 risk engine); an Agent Script bundle (`LOBA_Agente_Comercial`, two execution blocks: `comercial` and `roleplay`) explains, asks and calls them. Writes are gated by an explicit OK and, for the week plan, by a plan variable bound to the plan action's output.

**Tech Stack:** Apex API 67.0, Agent Script (`AiAuthoringBundle`), `sf agent validate / preview / test`, Custom Field on Activity, Python + Anonymous Apex data loaders.

**Spec:** `docs/passo6/agente-comercial-design.md` (approved by Fábio 2026-10-15, completed from his flow image).

## Global Constraints

- API 67.0; `LOBA_` prefix; everything the rep reads in pt-PT (European), addressing the rep as "tu"; picklist API names ASCII except the Opportunity stages (accented).
- Classes declare sharing; read actions query `WITH USER_MODE` (the agent runs as the rep); writes `AccessLevel.USER_MODE` (the rep creates his own tasks and events).
- Each action: `@InvocableMethod` with `label` and `description` in pt-PT, `Request`/`Response` inner classes, every output also returned as one pt-PT text the agent can show, plus `sucesso` / `erro`.
- Agent rules: only facts from action outputs; "sem dados" when missing; no product or price; no record written without an explicit OK; no claim that an action ran unless its output says so.
- Numbers from the design: 3 visits/day, max 4; slots 10:00, 11:30, 14:30, 16:30 Europe/Lisbon; ≤ 6 tasks/day; 50 km; signals 90/120/60 days, 10 years, 18 months; probability limits 5–95 %.
- Tests: `Assert`, `should…_When…`, `LOBA_TestDataFactory`; no class over 500 lines; Code Analyzer 0 sev 1–2.
- Deploy only through `manifest/passo6.xml` (`npm run validate:passo6` / `deploy:passo6`, RunSpecifiedTests); agent publish and activation only with Fábio's OK.

## Review Focus

1. **The rep owns no open deals, or none at Alto/Médio**: the plan says so and offers prospects with signals, no error → test in Task 4.
2. **A name matches several deals or accounts** ("Vila Galé"): the action returns the candidates and the agent asks → test in Task 2.
3. **The rep's calendar is already full on a day**: visits move to free slots or the next day, never overlap → test in Task 4.
4. **"Agenda" twice for the same week**: no duplicates without "substituir" → test in Task 5.
5. **A user without access to a deal asks about it**: "não encontrada ou sem acesso", nothing leaked → test in Task 2.

---

### Task 1: Prospects (data) — done 2026-10-15

**Files:** Modify `scripts/passo1/build_contas_exemplo.py` (6 new `RNET_ROWS`, keys `H6`–`H11`, Type Prospect, simulated fields flagged as today); create a loader `data/passo1/apex/8-prospects.apex` that inserts only those 6 (skips any already present by `LOBA_Registo_Turismo__c`); regenerate `data/passo1/*`.

- [ ] Step 1: choose 3 Algarve hotels within 50 km of Grande Real (candidates in `rnet_selecionados.csv`: INATEL Albufeira 4292, INATEL Albufeira Praia 4087, Holiday Inn Algarve 983), 2 Lisbon hotels and 1 Porto/Gaia hotel from the same CSV, else from the RNET open data, with coordinates.
- [ ] Step 2: `npm run data:passo1`; diff shows only the 6 new accounts.
- [ ] Step 3: run `8-prospects.apex`; query: 61 establishments, the 6 with geocode and Potencial; rerunning inserts nothing.
- [ ] Step 4: commit.

### Task 2: Probability and deal context — done 2026-10-16

Also done before Task 3 (Fábio, 2026-10-16): proposals as synced Quotes in the Passo 3 history and a PROPOSTA line in the context; see `docs/passo3/build-notes.md` and `docs/passo4/build-notes.md`.

**Files:** Create `LOBA_Probabilidade.cls`, `LOBA_Pesquisa.cls` (name lookup), `LOBA_ContextoOportunidade.cls` (+ tests). Modify `LOBA_OpportunityContext` / service only if a needed fact is missing (high-season months for "low season").

**Interfaces:**

- `LOBA_Probabilidade.Result LOBA_Probabilidade.estimate(LOBA_OpportunityContext context, LOBA_RiskScoringService.Result risk, Map<String, Decimal> stageProbability)`; `Result { Integer percent; List<String> factors; }` (factors like `+10 Potencial A`, `−15 risco Alto: …`); `Map<String, Decimal> LOBA_Probabilidade.stageProbabilities()` (from `OpportunityStage.DefaultProbability`).
- `LOBA_Pesquisa.Matches LOBA_Pesquisa.opportunities(String idOrName)` / `accounts(String idOrName)`; `Matches { List<Id> ids; List<String> labels; }` over the rep's visible records, open deals only for opportunities.
- Invocable "LOBA Contexto da oportunidade": `Request { String oportunidade; }` → `Response { Boolean sucesso; String erro; String contexto; String candidatos; Id opportunityId; }`; `contexto` = Passo 4 text + `RISCO …` + `ALERTA …` + `PROBABILIDADE 45 %: …factors`.

- [ ] Tests: base by stage; averaged with similar win rate only from 5 closed; each factor; clamp 5/95; Grande Real showcase gives the exact % and factors; lookup one / several / none / no access (Minimum Access user); text contains the four parts. Implement, run, commit.

### Task 3: Pipeline list, account summary, signals — done 2026-10-16

**Files:** `LOBA_ListarOportunidades.cls`, `LOBA_SinaisConta.cls` (pure signal rules), `LOBA_ResumoConta.cls`, `LOBA_SinaisOportunidade.cls` (+ tests).

**Interfaces:**

- "LOBA Listar oportunidades": `Request { String periodo; String ordenar; Integer limite; }` (`semana|mes|trimestre|todas`, `probabilidade|risco|valor|fecho`, default `todas`/`probabilidade`/10) → `Response { sucesso; erro; String lista; Integer total; }`.
- `List<String> LOBA_SinaisConta.signals(Account account, Date today)` (Account with the signal fields; pt-PT phrases).
- "LOBA Resumo da conta": `Request { String conta; }` → `Response { sucesso; erro; String resumo; String candidatos; Id accountId; }`.
- "LOBA Sinais de oportunidade": `Request { Integer limite; }` → `Response { sucesso; erro; String lista; }`.

- [ ] Tests: each period and order; each signal at and just past its limit; summary includes regional reference with source and "sem dados"; signals list excludes accounts with an open deal and Potencial C. Implement, run, commit.

### Task 4: Week plan — done 2026-10-16 (deployed; live in the agent's version 2)

**Files:** `LOBA_PlanoSemana.cls` (DTO + JSON), `LOBA_PlaneadorSemana.cls` (rules), `LOBA_PlanearSemana.cls` (invocable) (+ tests). Also built: `LOBA_PlanoSemanaFactos` (planner input), `LOBA_PlanoSemanaMotivos` / `LOBA_PlanoSemanaTexto` (wording and summary), `LOBA_ProspectosPerto` (nearby prospects), `LOBA_Feriados` + Business Hours **LOBA Portugal** with the national holidays; the agent's `planear_semana` / `ajustar_plano` actions (`plano_semana` variable).

**Interfaces:** "LOBA Planear semana": `Request { Date inicio; String remover; String planoAnterior; }` → `Response { sucesso; erro; String resumo; String plano; }` (`plano` = JSON of `LOBA_PlanoSemana { String semana; List<Item> itens; }`, `Item { Integer numero; String tipo (Visita|Ligar|WhatsApp|Confirmar fecho); Date dia; String hora; Id oportunidadeId; Id contaId; Id contactoId; String assunto; String motivo; Integer grupo; }`).

- [x] Tests (fixed week and fixed data): priority groups order; channel per preferred channel; Levantamento técnico visit; islands never visited; 3 per day, 4th only when needed; busy slots skipped; one region per day; prospects within 50 km, same category, A/B, no deal, no purchase 12 months, signals first; free days stay free; "remover 3,7" drops exactly those; same input → same JSON; no open deals → message + signals. Implement, run, commit.

### Task 5: Calendar writes — done 2026-10-16 (live in the agent's version 3)

**Files:** Activity field `LOBA_Plano_Semana__c` (Text 20); `LOBA_AgendarSemana.cls`, `LOBA_AnularPlano.cls`, `LOBA_CriarTarefa.cls` (+ tests).

Built as designed, with Fábio's decisions of 2026-10-16 (re-planning only adds, short chat lines, confirmation gated by turns; see the design). Also built: `LOBA_DataHora` (days and hours in the rep's words, Lisbon time), `LOBA_CalendarSelector`, `LOBA_PedidoRegisto` (the prepared request), Calendar and Tasks tabs in Lobite. Details and the live test in `build-notes.md`.

**Interfaces (as first planned):** "LOBA Agendar semana": `Request { String plano; Boolean substituir; }` → `Response { sucesso; erro; String mensagem; Integer eventos; Integer tarefas; }`. "LOBA Anular plano": `Request { String semana; }` → `Response { sucesso; erro; String mensagem; }`. "LOBA Criar tarefa": `Request { String tipo (Tarefa|Reunião|Registo); String assunto; Date data; String hora; String relacionado; String contacto; String nota; }` → `Response { sucesso; erro; String mensagem; Id registoId; }`.

- [ ] Tests: events/tasks match the plan (subjects, times Lisbon, WhatId/WhoId, tag); second run refused, replaced with `substituir`; undo deletes only future/open tagged records of that week; single task/meeting/log; past date refused for open tasks; rep with `LOBA_Agentes_Vendas` can create on his deal. Implement, run, commit.

### Task 6: The agent — version 12 live 2026-10-21

Built ahead of Tasks 4–5 at Fábio's request (2026-10-16), published and activated with his OK: version 1 with `comercial` (the four read actions), `roleplay` and agent access in `LOBA_Agentes_Vendas`; **version 2** (same day, Fábio's OK) adds the week plan (`planear_semana`, `planear_proxima_semana`, `ajustar_plano`). **Version 3** (same day, Fábio's OK) adds the calendar: `agendar_semana`, `preparar_registo` / `criar_registo` and `preparar_anulacao` / `anular_plano`, each write gated on a turn counter. **Versions 8–9** (same day) make products one action that suggests from the deal or finds by name and evaluates, keep Query Records for other records, and write answers in full even with cards. **Version 7** (asked by Fábio 2026-10-20) puts Salesforce's standard actions first: record cards for the deals of every answer, and the `produtos` subagent (Query Records + `LOBA_AvaliarProdutos`). **Version 6** (asked by Fábio 2026-10-19, route approved by his team 2026-10-20) adds the emails to answer: `emails_por_responder`, the waiting email in the analysis and the pitch (`LOBA_EmailsPorResponder`, `LOBA_EmailsPrioridade`, `LOBA_EmailSelector`). **Versions 4–5** (asked and approved by Fábio 2026-10-16, activated 2026-10-19) add the sales pitch: `preparar_pitch`, the pitch with the analysis of a deal in Proposta, the practice built on the pitch (`LOBA_Pitch`, `LOBA_PitchArgumentos`; details in `build-notes.md`). What was learned (every turn starts at `comercial`, no pt_PT agent language, the CLI preview workaround) is in `build-notes.md`.

**Files:** `aiAuthoringBundles/LOBA_Agente_Comercial/LOBA_Agente_Comercial.agent` + `.bundle-meta.xml` (scaffold with `sf agent generate authoring-bundle`), `manifest/passo6.xml`, `package.json` scripts, `LOBA_Agentes_Vendas` (class access + agent access + Activity field).

- [ ] Use skill **agentforce-generate**: Agent Spec from the design; `start_agent comercial` with all read actions, `Criar tarefa`, `Agendar semana` (`available when @variables.plano_semana != ""`), `Anular plano`; `subagent roleplay` (context action only, exit on "terminar"); `plano_semana` set from `Planear semana` output.
- [ ] Local compile, `sf agent validate`, deploy actions then bundle, `sf agent preview` the four demo scenarios and the guardrails; fix until clean. Commit.

### Task 7: Agent tests

Draft spec (2026-10-20): `specs/LOBA_Agente_Comercial-testSpec.yaml`, 29 single-turn utterances, read-only; create it, run it and record the pass rate.

- [ ] Use skill **agentforce-test**: 20–30 pt-PT utterances (week plan, adjust, confirm, list by probability this quarter, analyse deal, account summary, signals, create task, log interaction, role-play start/exit, guardrails); run `sf agent test`; record the pass rate in the docs. Commit.

### Task 8: Docs and release

- [ ] `docs/passo6/build-notes.md` (what is built, demo script, numbers), `CLAUDE.md`, memory; push and PR link.
- [ ] Ask Fábio before `sf agent publish` / activate; then add the agent to the Lobite app's Agentforce panel and check it as a Standard User with `LOBA_Agentes_Vendas`.
