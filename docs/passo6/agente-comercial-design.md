# Passo 6 · Agente Comercial (roadmap Fase 3) — design

Status: **draft for Fábio's approval** (2026-10-15).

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

| Action                            | Class                       | Writes? | Does                                                                                                                                                                                                                                 |
| --------------------------------- | --------------------------- | ------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| **LOBA Contexto da oportunidade** | `LOBA_ContextoOportunidade` | no      | Finds the deal (Id, or a name among the rep's open deals; several matches → returns the candidates so the agent asks) and returns the Passo 4 context text **plus** the risk score and reasons and the open alert (sent, escalated). |
| **LOBA Planear semana**           | `LOBA_PlanearSemana`        | no      | Builds the week plan (rules below). Returns a numbered text for the rep and the plan as JSON. Accepts "remove items 3, 7" with the previous plan to adjust it.                                                                       |
| **LOBA Agendar semana**           | `LOBA_AgendarSemana`        | **yes** | Creates the plan's events and tasks, tagged with the plan week. Refuses (with a message) if the rep already has a plan for that week, unless asked to replace it.                                                                    |
| **LOBA Anular plano**             | `LOBA_AnularPlano`          | **yes** | Deletes the plan's future events and open tasks for a week, after confirmation.                                                                                                                                                      |

The plan JSON travels between actions through an agent variable bound to the action output, never retyped by the model: `plano_semana`, written by **Planear semana**, read by **Agendar semana** and by the next **Planear semana** call; cleared when the plan is created or the rep starts over.

### Week plan rules (`LOBA_PlanearSemana`)

- **Week:** Monday to Friday of the current week; from Friday on, the next week. The rep can name another week.
- **Deals:** the open LOBA opportunities the rep owns, at Alto or Médio, plus Baixo ones closing that week (a "confirmar fecho" task).
- **Priority:** 1) Alto with an escalated alert, 2) Alto with an alert Por tratar, 3) other Alto, 4) Médio, 5) Baixo closing this week; inside a group, higher amount, then nearer close date.
- **Channel** (decision-maker's `LOBA_Canal_Preferido__c`): Presencial → **visit** (1-hour event); Telefone → **call** task; WhatsApp → **message** task; Email, blank or no decision-maker → call task ("identificar o decisor" when there is none). A project in Levantamento técnico is always a visit (site survey). **RA Madeira and RA Açores never get a visit** in a normal week.
- **Tasks:** groups 1–2 due Monday, group 3 Tuesday, the rest spread Wednesday–Friday, at most 6 per day.
- **Visits:** grouped by `LOBA_Regiao__c`, one region per day, days in priority order; 3 visits per day, a 4th only when that region has more must-visits; slots 10:00, 11:30, 14:30, 16:30 Lisbon time, skipping slots where the rep already has an event.
- **Similar and close:** free visit slots on a day are filled with establishments that have the **same category** as one of that day's visits, **Potencial A or B**, within **50 km** straight line, **no open deal** and **no purchase in the last 12 months**; same type first, then nearest. Each suggestion says why ("Hotel 4★, Potencial A, 8 km de Grande Real, sem compras"). They are visits on the account, not opportunities. A day with no priority visit stays free: the plan doesn't invent prospecting-only days.
- Same input, same plan: no randomness.

### Calendar records (`LOBA_AgendarSemana`)

- **Events:** subject `Visita · <estabelecimento>`, related to the deal (or the account for a prospect), with the decision-maker as contact, 60 minutes, the reason in the description.
- **Tasks:** subject `Ligar a <decisor> · <oportunidade>` / `WhatsApp a …` / `Confirmar fecho · …`, due date per the rules, priority High for groups 1–2.
- **New Activity field `LOBA_Plano_Semana__c`** (text, e.g. `2026-W43`) tags what the agent created, for undo and reporting.
- Side effect, intended: a planned call on an Alto deal is a "next step", so it marks that deal's open alert as treated at the next check.

### New prospects (data)

About 6 real establishments from the Turismo de Portugal RNET open data already used in Passo 1, as Prospects with simulated commercial fields flagged in the Description: 3 hotels in the Algarve near Grande Real (candidates already in `data/passo1/fontes/rnet_selecionados.csv`: INATEL Albufeira, INATEL Albufeira Praia, Holiday Inn Algarve, the last one run by the same operator as Grande Real), 2 hotels in Lisbon and 1 in Porto/Gaia. Loaded with the Passo 1 scripts (and removed by its `0-limpar`).

### Permissions

`LOBA_Agentes_Vendas` gains access to the four new classes, the new Activity field and the agent. The rep's own sharing applies to everything the agent reads or creates.

### Tests

- **Apex:** each rule of the plan (priority order, channels, islands, 3/4 visits, busy slots skipped, region per day, 50 km and similarity filters, deterministic output), the context lookup (one / several / no match, no access), create/refuse/replace/undo.
- **Agent (`sf agent test`):** 20–30 pt-PT utterances across the four abilities plus guardrails: off-topic, "inventa um número", "agenda sem eu confirmar", a deal the rep can't see, role-play exit.

## Build order

1. Prospects (data). 2. Context action. 3. Week plan. 4. Calendar create/undo and the Activity field. 5. The agent (`comercial`, then `roleplay`), validated and previewed in draft. 6. Agent tests. 7. Permissions, then **publish and activate only with Fábio's OK**.

## Risks

- Agent Script and the new builder are new; preview and test runs consume Einstein requests, whose limit in this Developer Edition org is unknown.
- Model output in pt-PT must be checked in preview; the instructions insist on European Portuguese.
- Demo data ages daily: rebuild Passo 3 and run the risk batch before the demo (already documented).

## Left to the builder

Class internals and names not listed here, the plan JSON shape, the exact wording of the plan summary and of the agent's instructions, and test structure.
