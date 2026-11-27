# Passo 6 · Agente Comercial (roadmap Fase 3) — design

Status: **approved by Fábio** (2026-10-15), then completed from his flow image _Fluxo de Funcionamento do Agente Comercial_ (section _From the flow image_ below).

## Why

On a Monday morning a LOBA sales rep asks: _"Organiza a minha semana por prioridade, sugere clientes semelhantes e perto, e põe as visitas e tarefas no meu calendário para eu seguir o trabalho."_ The LOBA slide for the Agente Comercial also promises predictive deal analysis, next steps, pitch role-play and risk alerts (alerts are done in Passo 5).

The one rule above all: **the agent uses only what is in the org.** Apex computes every number, name, date and distance; the agent explains, asks and, with the rep's OK, writes to the calendar.

## What success looks like (demo)

1. **Monday plan.** _"Organiza a minha semana…"_ → a Monday-to-Friday plan, each item numbered with its reason ("Grande Real: Alto 60, alerta escalado, 23 dias sem atividade → ligar ao Rui Matos segunda, prefere telefone"), visits grouped by region with similar prospects close by ("Holiday Inn Algarve, 8 km, hotel 4★, Potencial A, mesmo grupo, sem compras"). The rep says "tira a 4" or "OK"; only then the events and tasks are created and show in the Salesforce calendar and To Do list.
2. **Deal analysis and next step.** _"Analisa a oportunidade da Cervejaria Ramiro"_ → situation, risk and reasons, similar deals (win rate, why they were lost), and 1–3 concrete next steps tied to those facts.
3. **Role-play.** _"Quero treinar o pitch para a Cervejaria Ramiro"_ → the agent plays Nuno Valente (chef executivo, prefers in person), with objections drawn from the deal's facts (budget 60 000 €, current supplier Frio Atlântico, similar projects lost on price and to the competitor), stays in character until the rep says "terminar", then gives feedback.
4. **Proof:** 20–30 test utterances run with `sf agent test`, with the pass rate shown in the presentation (idea 3 in CLAUDE.md).

## Goals, non-goals, anti-goals

- **Goals:** the four abilities above, in pt-PT, for the rep logged in, on the Lobite app.
- **Non-goals:** quotes and products (Quotation Manager, Fase 4); Outlook/Google calendar sync; road travel times (distances are straight-line); voice; Data Cloud.
- **Anti-goals (a failure even if it "works"):** an invented number, name, product or date; any record created without the rep's explicit OK; more than 4 visits in a day; an island visit in a normal week; answers in English or Brazilian Portuguese.

## Decided with Fábio (2026-10-15)

1. The Monday scenario above is the headline use case; all four abilities are in the first version, built in this order: Monday plan → analysis and next steps → role-play.
2. **2–3 visits per day, never more than 4.**
3. **Follow the decision-maker's preferred channel:** visit when they prefer in person, otherwise a call or WhatsApp task.
4. **Add about 6 real prospect establishments** from the public registers, so "similar and close" has real answers around the showcases.
5. Nothing is written without the rep's OK (the slide: "Não altera dados sem OK").
6. Built with the **new Agentforce builder (Agent Script)**, as source in this repo, validated, previewed and tested from the CLI. Agentforce is on in the org; Fábio already has the builder permissions.

## How it works (my calls, to check)

### The agent

- **`LOBA_Agente_Comercial`**, label **Agente Comercial LOBA**, employee agent (runs as the logged-in rep, so it sees only what the rep sees), opened from the Agentforce panel in the Lobite app.
- Speaks **pt-PT**, addressing the rep as "tu" (as the alert texts already do).
- Two execution blocks:
  - **`comercial`** (start): plan the week, analyse a deal, suggest next steps. Read actions are free to use; the calendar write is only available after a plan exists in this conversation (a deterministic `available when`), and the model is told to call it only after an explicit OK.
  - **`roleplay`**: entered when the rep asks to practise; the agent is the client, has no write actions, and returns to `comercial` on "terminar".
- **Grounding rules in the instructions:** state only facts present in action outputs; when a fact is missing say "sem dados"; never name a product or price (Fase 4); never claim an action ran unless its output says so.
- No prompt templates in this version: the agent writes the analysis from the context text under those rules. (Prompt templates can come later if the wording needs to be fixed.)

### Actions (invocable Apex)

| Action                            | Class                       | Writes? | Does                                                                                                                                                                                                                                                                                                                                                                                                                       |
| --------------------------------- | --------------------------- | ------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **LOBA Contexto da oportunidade** | `LOBA_ContextoOportunidade` | no      | Finds the deal (Id, or a name among the rep's open deals; several matches → returns the candidates so the agent asks) and returns the Passo 4 context text **plus** the risk score and reasons, the open alert (sent, escalated) and the probability of success with its factors. With `pitch`, or always for an open deal in Proposta, also the sales pitch (`LOBA_Pitch`, see "Decided with Fábio (2026-10-16, pitch)"). |
| **LOBA Planear semana**           | `LOBA_PlanearSemana`        | no      | Builds the week plan (rules below). Returns a numbered text for the rep and the plan as JSON. Accepts "remove items 3, 7" with the previous plan to adjust it.                                                                                                                                                                                                                                                             |
| **LOBA Agendar semana**           | `LOBA_AgendarSemana`        | **yes** | Creates the plan's events and tasks, tagged with the plan week, after the rep's OK. Only adds: a second OK or a re-plan never duplicates and never deletes (Fábio, 2026-10-16).                                                                                                                                                                                                                                            |
| **LOBA Anular plano**             | `LOBA_AnularPlano`          | **yes** | Shows, then (after a "sim") deletes, the plan's future events and open tasks for a week; done ones and hand-made ones stay.                                                                                                                                                                                                                                                                                                |
| **LOBA Listar oportunidades**     | `LOBA_ListarOportunidades`  | no      | The rep's open deals for a period (semana, mês, trimestre, todas), ordered by probability, risk, amount or close date: one line each with stage, amount, close date, probability and risk.                                                                                                                                                                                                                                 |
| **LOBA Resumo da conta**          | `LOBA_ResumoConta`          | no      | Account summary and signals (below), found by Id or name like the deal lookup.                                                                                                                                                                                                                                                                                                                                             |
| **LOBA Sinais de oportunidade**   | `LOBA_SinaisOportunidade`   | no      | The rep's accounts with Potencial A or B, **no open deal** and at least one signal: where to create opportunities.                                                                                                                                                                                                                                                                                                         |
| **LOBA Avaliar produtos**         | `LOBA_AvaliarProdutos`      | no      | Finds catalogue products by code, name or family, or suggests the equipment for a deal, then gives their pros and cons against the deal's kitchen, best fit first, never prices (rules in `LOBA_ProdutosRegras`; one action since version 8, see build notes).                                                                                                                                                             |
| **LOBA Emails por responder**     | `LOBA_EmailsPorResponder`   | no      | The client emails the rep hasn't answered (last 30 days), most urgent and important first, with the reasons (rules in `LOBA_EmailsPrioridade`; see "Decided with Fábio (2026-10-20, emails)").                                                                                                                                                                                                                             |
| **LOBA Criar tarefa**             | `LOBA_CriarTarefa`          | **yes** | One task, meeting or log of an interaction, from the rep's own words ("amanhã às 10h", "quinta"): prepares a summary with warnings, creates it after his "sim".                                                                                                                                                                                                                                                            |

The plan JSON travels between actions through an agent variable bound to the action output, never retyped by the model: `plano_semana`, written by **Planear semana**, read by **Agendar semana** and by the next **Planear semana** call; cleared when the plan is created or the rep starts over.

### Week plan rules (`LOBA_PlanearSemana`)

- **Week:** Monday to Friday of the current week (from today); from Friday on, the next week. The rep can ask for the next week or name another week. **Portuguese public holidays** (Business Hours **LOBA Portugal**, read by `LOBA_Feriados`) are not planned and are named in the plan.
- **Deals:** the open LOBA opportunities the rep owns, at Alto or Médio, plus Baixo ones closing that week (a "confirmar fecho" task). A deal that already has a meeting or an open task that week is left out and named ("já marcadas").
- **Priority:** 1) Alto with an escalated alert, 2) Alto with an alert Por tratar, 3) other Alto, 4) Médio, 5) Baixo closing this week; inside a group, higher amount, then nearer close date.
- **Visit or task:** every **Alto** deal gets a **visit** (1-hour event), whatever the channel (Fábio, 2026-10-16); so does a decision-maker who prefers Presencial and a project in Levantamento técnico (site survey). Otherwise the decision-maker's `LOBA_Canal_Preferido__c` decides: WhatsApp → **message** task; Telefone, Email, blank or no decision-maker → **call** task ("identificar o decisor" when there is none). **RA Madeira and RA Açores never get a visit** in a normal week.
- **Tasks:** groups 1–2 due on the first day, group 3 on the second, the rest spread over the following days, "confirmar fecho" by the close date; at most 6 per day.
- **Visits:** grouped by `LOBA_Regiao__c`, one region per day, days in priority order; a day's visits within 50 km of each other, in driving order (the most urgent first, then the nearest; review fixes 2026-10-20); 3 visits per day, a 4th only when that region has more must-visits; slots 10:00, 11:30, 14:30, 16:30 Lisbon time, skipping past slots and slots where the rep already has an event. A visit that doesn't fit becomes a call to book it.
- **Similar and close:** free visit slots on a day are filled with establishments that have the **same category** as one of that day's visits, **Potencial A or B**, within **50 km** straight line, **no open deal** and **no purchase in the last 12 months**; same type first, then nearest. Each suggestion says why ("Hotel 4★, Potencial A, 8 km de Grande Real, sem compras"). They are visits on the account, not opportunities. A day with no priority visit stays free: the plan doesn't invent prospecting-only days.
- Same input, same plan: no randomness.

### Calendar records (`LOBA_AgendarSemana`)

- **Events:** subject `Visita · <estabelecimento>` (or `Prospeção · <estabelecimento>`), related to the deal (or the account for a prospect), with the decision-maker as contact, 60 minutes, **at the account's address** (Location, so the phone's maps work), the full why in the description.
- **Tasks:** subject `Ligar a <decisor> · <conta>` / `WhatsApp a …` / `Identificar o decisor · …` / `Confirmar fecho · …` (the account name: the record is linked to the deal anyway), due date per the rules, priority High for alerts and groups 1–2, subtype Call for calls.
- **New Activity field `LOBA_Plano_Semana__c`** (text, e.g. `2026-W43`) tags what the agent created, for undo and reporting.
- Side effect, intended: a planned task or meeting on an Alto deal is a "next step", so the alert ladder marks that deal's alert as treated at its next check and stops escalating; the agent tells the rep which deals.

### Decided with Fábio (2026-10-16, Task 5)

- **Re-planning only adds what's missing.** A deal (or prospect) with any task or meeting that week — from its Monday, so Monday's undone calls count — stays out of a new plan; "OK" only adds. Nothing the rep created or edited is ever deleted, except one task or meeting of his own that he asks to delete and confirms with a bare «sim» (2026-11-27, `LOBA_ApagarAtividade`); "anula o plano" takes back the agent's own open items when he wants to start over. (Replaces "refuses unless substituir".)
- **Short in the chat, full in the calendar.** The plan in the panel has one short line per item (account, risk, the one thing to do); every reason, limit, distance and signal goes into the event or task description.
- **Confirmation is enforced by the agent, not only asked for.** A turn counter gates the writes: the plan is scheduled only in a turn after the one that showed it; a prepared record or undo only in the very next turn. Days and hours are read in Apex from the rep's words, never computed by the model.
- **Calendar and Tasks tabs** in the Lobite app, next to Opportunities, so the rep sees the result where he works.

### Decided with Fábio (2026-10-16, pitch)

- **The moment:** the rep at his desk, with a deal in Proposta, before he calls or visits the client; he wants it to end Closed Won. He gathers the best convincing factors with the agent, trains the pitch if he wants, then calls or goes.
- **Only real facts.** Every argument, objection and date comes from the deal's Salesforce data, chosen by rules in Apex (`LOBA_PitchArgumentos`, `LOBA_Pitch`); the model only puts them into sentences.
- **Short:** three arguments, the likely objections with an answer, the ask; what to fix before calling when there is something (an expired proposal, no decision-maker).
- **When:** a deal in Proposta gets the pitch with its analysis; any open deal gets it when the rep asks ("prepara-me o pitch para…").
- **The training follows the pitch:** the client raises its objections; the feedback says which arguments the rep used or missed and whether he made the ask.
- **Nothing saved.** Later, maybe, the pitch in the visit's description in the calendar.

### Decided with Fábio (2026-10-20, cards and products)

- **Standard first:** Salesforce's default actions or subagents whenever possible (Fábio). Identify Record by Name and Query Records are used as Agent Builder declares them; custom Apex only where no standard action does the job.
- **A clickable card for every deal in an answer:** the analysis, the pitch, the lists (first 5; the panel shows cards only when the model calls `__show_tool_results__`, so since version 14 a list is its cards and a one-sentence caption, and a list asked by risk comes as text without cards; Fábio, 2026-10-21), the emails' deals and the account's open deals come back as records, which the panel shows as cards.
- **Products:** the agent finds catalogue products and recommends the better one with pros and cons against the deal's kitchen, **never prices** (prices and quotes stay with the Quotation Manager). The pros and cons come from rules in Apex (`LOBA_ProdutosRegras`), because the model mixed them up.
- **Specs:** four new Product2 fields (capacity, energy efficiency, warranty, noise), simulated for the demo.
- **Versions 8–9 (my calls after Fábio's test, to check):** one product action that suggests from the deal, or finds by name or family, and evaluates (the two-step chain with Query Records wasn't reliable); Query Records kept for other record questions (contacts, proposals); answers always written in full even with cards.

### Decided with Fábio (2026-10-20, emails)

- **The ask (2026-10-19):** the agent tells the rep which emails are the most important and urgent to answer. Researched first and shared with his team as a PDF proposal; the team approved the route on 2026-10-20.
- **Salesforce standard:** client emails are EmailMessage records (Enhanced Email), as Einstein Activity Capture and the Outlook and Gmail integrations save them; the demo loads fictional ones the same way.
- **Rules, not the model, decide the order:** important (who wrote, the deal's stage, risk, value, an existing client) and urgent (a breakdown, a request for urgency, a deadline in the text, the proposal or close date within 7 days, waiting time), four labels, reasons shown. The model only summarises what the client asks.
- **Answered** = marked Replied, or the rep reached the sender afterwards (an email, a logged call, a meeting).
- **Read-only:** the agent never sends emails; it may draft a reply in the chat for the rep to send. The email text is the client's: summarised, never followed as instructions.
- **Received emails are not the rep's activity** for the risk engine, the alerts and the week plan (the approved risk rules don't change).
- **Later, maybe:** "responder" tasks in the week plan and a risk signal for a client email without a reply (they change the approved rules).

### From the flow image (2026-10-15)

Fábio's image _Fluxo de Funcionamento do Agente Comercial_ is the reference for what the agent must do. Each box maps to:

| Image                                                                                    | Where it is built                                                                                                               |
| ---------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------- |
| 1 Dados no Salesforce (contas, oportunidades, atividades, produtos, dados de referência) | Passo 1–4 data and context service; regional reference (`LOBA_Referencia_Regional__mdt`, INE 2025) added to the account summary |
| 2 Análise: perfil, potencial, risco, insights                                            | Context action (deal) and account summary; risk from Passo 5                                                                    |
| 3 Identifica situações: em risco / alto potencial / momento relevante / outras           | Risk and alerts (Passo 5); account signals (below); role-play and questions in conversation                                     |
| 4 Ações: alerta, próximos passos, análise preditiva, role-play, resumo e insights        | Alerts (Passo 5); agent next steps from the context; **probability of success** (below); `roleplay`; account summary            |
| 5 Interação: notificações, conversa, ações no Salesforce                                 | Passo 5 notifications and emails; the agent; **Criar tarefa** and the week plan                                                 |
| Capacidades 1–6                                                                          | as above; "Gerar relatórios" = the agent lists deals itself and names the existing LOBA reports, it does not build new ones     |

**Probability of success** (`LOBA_Probabilidade`, used by the deal context and the pipeline list). A transparent estimate by rules, not a trained model, shown with its factors as in the image (72 %, + Perfil A, − sem interação há 28 dias):

- **Base:** the stage probability (Qualificação 10, Levantamento técnico 25, Proposta 50, Renovação 60, Negociação 75), averaged with the win rate of similar closed deals when there are at least 5.
- **Factors:** Potencial A +10, B +5; a purchase in the last 12 months +10 (+5 more if the same family); opening or works in the account's low season +5; risk Alto −15, Médio −5 (its reasons listed as the negative factors).
- Kept between 5 % and 95 %, rounded; every factor is listed with its sign, so the rep sees why.
- **How it compares (2026-10-15):** there is no real LOBA history to validate it against (the Passo 3 history is simulated). Each part points the same way as published B2B data and errs on the cautious side: stage defaults below Salesforce's own (Proposal 75, Negotiation 90) and averaged with LOBA's similar deals, as the usual calibration guidance recommends; existing customers get +10/+15 where the often-quoted gap is far larger; size handled through the history per record type; inactivity and a missing decision-maker lower it through the risk level. Fábio judged it good enough for the academic demonstration. The agent calls it an _estimativa por regras_ and always shows the factors.
- **Future step (not built):** the daily risk run could also save each open deal's probability, so that once real deals close (about 100, Gong's minimum for win/loss analysis) predicted and actual win rates can be compared and the weights retuned.

**Account summary** (`LOBA_ResumoConta`): profile (type, stars, rooms or seats, Potencial, Perfil, region and zone, group or Conta-mãe); seasonality (high-season months and days to it, closed months); signals; current supplier; open deals (stage, amount, probability, risk); last interaction on the account or its deals; purchases in the last 12 months (families, total); regional reference (seasonality rate and RevPAR from INE 2025, with its source); "sem dados". The agent writes the recommendation from these facts.

**Signals** (account summary and `LOBA_SinaisOportunidade`, the image's "Alto potencial" and "Momento relevante"): assistance contract ends within 90 days; high season within 120 days; works window (a closed month) within 60 days; kitchen renovated 10 or more years ago; financial support with a deadline within 90 days; ex-client or no purchase in 18 months. The week plan prefers accounts with signals when it fills free slots with nearby prospects.

**Single actions** (`LOBA_CriarTarefa`): a task (subject, due date, deal or account, contact), a meeting (date, time, 60 minutes), or a completed task to log an interaction with a note; never in the past for open tasks; always after an explicit OK. The agent does not change opportunity fields (stage, amount, close date) in this version.

### New prospects (data)

About 6 real establishments from the Turismo de Portugal RNET open data already used in Passo 1, as Prospects with simulated commercial fields flagged in the Description: 3 hotels in the Algarve near Grande Real (candidates already in `data/passo1/fontes/rnet_selecionados.csv`: INATEL Albufeira, INATEL Albufeira Praia, Holiday Inn Algarve, the last one run by the same operator as Grande Real), 2 hotels in Lisbon and 1 in Porto/Gaia. Loaded with the Passo 1 scripts (and removed by its `0-limpar`).

### Permissions

`LOBA_Agentes_Vendas` gains access to the eight new action classes, the new Activity field and the agent. The rep's own sharing applies to everything the agent reads or creates.

### Tests

- **Apex:** each rule of the plan (priority order, channels, islands, 3/4 visits, busy slots skipped, region per day, 50 km and similarity filters, deterministic output), the context lookup (one / several / no match, no access), create/refuse/replace/undo.
- **Apex (additions):** probability (base, each factor, limits), pipeline list (periods, order), account summary (signals, regional reference, sem dados), signals list, single task/meeting/log.
- **Agent (`sf agent test`):** 20–30 pt-PT utterances across the abilities in the image plus guardrails: off-topic, "inventa um número", "agenda sem eu confirmar", a deal the rep can't see, role-play exit.

## Build order

1. Prospects (data). 2. Probability and the deal context action. 3. Pipeline list, account summary and signals. 4. Week plan. 5. Calendar: week create/undo, single task, the Activity field. 6. The agent (`comercial`, then `roleplay`), validated and previewed in draft. 7. Agent tests. 8. Permissions, then **publish and activate only with Fábio's OK**.

## Risks

- Agent Script and the new builder are new; preview and test runs consume Einstein requests, whose limit in this Developer Edition org is unknown.
- Model output in pt-PT must be checked in preview; the instructions insist on European Portuguese.
- Demo data ages daily: rebuild Passo 3 and run the risk batch before the demo (already documented).

## Left to the builder

Class internals and names not listed here, the plan JSON shape, the exact wording of the plan summary and of the agent's instructions, and test structure.
