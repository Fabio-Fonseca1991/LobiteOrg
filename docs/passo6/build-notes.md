# Passo 6 · build notes (Agente Comercial, roadmap Fase 3)

Design: `agente-comercial-design.md` (approved by Fábio 2026-10-15). Plan: `agente-comercial-plano.md`. This file records what is built and what we learned building it.

## State (2026-10-16)

- **Tasks 1–3 deployed:** the 6 prospect hotels, probability of success (`LOBA_Probabilidade`), name search (`LOBA_Pesquisa`), and the read actions **LOBA Contexto da oportunidade**, **LOBA Listar oportunidades**, **LOBA Resumo da conta**, **LOBA Sinais de oportunidade**; the daily season batch **LOBA Época diária** (06:00).
- **The agent, first version, published and active** (Fábio's OK, 2026-10-16): `LOBA_Agente_Comercial`, label **Agente Comercial LOBA**, employee agent, version 1 active. It reads only; the week plan (Task 4) and the calendar writes (Task 5) are added to it later and the agent is published again.
- `LOBA_Agentes_Vendas` grants the agent (`agentAccesses`), so it shows in the Agentforce panel of the Lobite app for users with that permission set and `CopilotSalesforceUser`.
- **Task 4 (week plan) deployed and previewed in draft, agent not republished** (2026-10-16): action **LOBA Planear semana** (`LOBA_PlanearSemana`), rules in `LOBA_PlaneadorSemana`, nearby prospects in `LOBA_ProspectosPerto`, holidays from the new Business Hours **LOBA Portugal** (`LOBA_Feriados`; deployed with `passo6.xml` as `Settings:BusinessHours`). The agent source has `planear_semana` and `ajustar_plano` (the plan JSON kept in `plano_semana`, set only from the action output). `npm run deploy:passo6`: 162 tests, 0 failures; coverage of the new classes 87–100 %. The org's draft bundle has the week plan; the active published version is still version 1 (no week plan). Next: Task 5, then one publish for both (Fábio's OK).

## Week plan (Task 4)

Rules: `agente-comercial-design.md`, "Week plan rules". The action reads in user mode and writes nothing; it returns a numbered summary by day for the rep and the plan as JSON for **LOBA Agendar semana** (Task 5). "Tira a 3 e a 7" calls it again with `remover` and the previous JSON: exactly those items go and the rest are renumbered.

| Class                     | Role                                                                                                                                                                          |
| ------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `LOBA_PlanearSemana`      | Invocable; picks the week, loads the facts once (deals with risk and alert, prospects, events, tasks, holidays)                                                               |
| `LOBA_PlaneadorSemana`    | Pure rules: groups, visit or task, one region per day, slots, prospects in free slots, tasks per day                                                                          |
| `LOBA_PlanoSemanaFactos`  | The planner input (deals, prospects, busy periods, holidays)                                                                                                                  |
| `LOBA_PlanoSemana`        | The plan (items, holidays, "já marcadas", "não cabem"), JSON in and out, remove and renumber                                                                                  |
| `LOBA_PlanoSemanaMotivos` | Subjects and reasons of each item, from the facts                                                                                                                             |
| `LOBA_PlanoSemanaTexto`   | The summary the agent shows                                                                                                                                                   |
| `LOBA_ProspectosPerto`    | Prospects for free slots: same category, Potencial A/B, ≤ 50 km, no open deal, no purchase in 12 months; same type, then signals, then nearest                                |
| `LOBA_Feriados`           | Holidays of Business Hours **LOBA Portugal** (the 13 national ones: 10 fixed and recurring; Sexta-feira Santa, Páscoa and Corpo de Deus dated for 2026–2027, add later years) |

The selector queries the week plan needs (accounts with geocode, latest alerts, events, open tasks) are in `LOBA_AgentSelector`; `LOBA_ContextoOportunidade` now reads the latest alerts from there too.

## The agent

Source: `force-app/main/default/aiAuthoringBundles/LOBA_Agente_Comercial/` (Agent Script). Two execution blocks:

| Block                        | What it does                                                                                                                                                                                                                        |
| ---------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `comercial` (start)          | Deal analysis and 1–3 next steps tied to facts, pipeline list, account summary, signals; says the week plan and calendar aren't available yet. Actions: the four read actions above.                                                |
| `roleplay` (Treino de pitch) | Plays the deal's decision-maker with objections drawn only from the deal context (budget vs proposal, expired proposal, competitor, why similar deals were lost), until the rep says "terminar"; then gives feedback tied to facts. |

Grounding rules (system instructions): pt-PT and "tu"; only facts from action outputs, "sem dados" otherwise; refuses to invent or change a number and shows the real one; no products or prices (Quotation Manager); never claims to have created anything; the probability is an "estimativa por regras" with its factors; offers only what it can do.

### Things we learned (keep for Tasks 4–7)

- **Every user turn starts at the start block** (`comercial`), not at the block that answered last. The role-play therefore keeps a state variable `estado_treino` (`""` / `ativo` / `feedback`): while `ativo`, `comercial`'s `before_reasoning` hands the turn straight to `roleplay`; "terminar" sets `feedback` through `@utils.setVariables`, the feedback is written with the deal facts still in the prompt, and the next turn resets it. The deal facts live in `contexto_roleplay`, set from the action output. The week plan JSON (`plano_semana`) will follow the same pattern.
- **No European Portuguese agent language.** `BotVersion.CopilotPrimaryLanguage` is a restricted picklist without `pt_PT` (only `pt_BR`); publish fails with `pt_PT`. The agent declares `pt_BR` and the system instructions say to write pt-PT even when another instruction says pt_BR. Checked in preview: the answers stay European ("estás", "queres", "contacto", "facto").
- **Record Id outputs** must be `object` with `complex_data_type_name: "lightning__recordIdType"` (plain `id` is deprecated and `string` is rejected by the org).
- **Preview of an employee agent fails in the CLI** (`sf` 2.153.5, `@salesforce/agents` 2.3.1, the latest): `Cannot read properties of undefined (reading 'replace')`, because preview reads `default_agent_user`, which an employee agent must not have. Workaround for draft preview only: add `default_agent_user: "<your username>"` under `config`, preview, and **remove it before publishing**. Previewing the published agent (`--api-name`) needs no workaround.
- **An optional Date input breaks when the model leaves it empty.** For "this week" the model sends `inicio: ""`, and the platform refuses it before the Apex runs (`Unable to convert value '' to Apex type Date`); the agent only says something went wrong. Optional dates are therefore `String` inputs parsed in Apex (`LOBA_PlanearSemana.dayOf`: blank → none, `2026-10-19`, `19/10/2026`). Apply the same to Task 5's `data`.
- **Answers are Markdown.** A numbered list that doesn't start at 1 ("5. …" under "Terça") runs into the line above, and a rendered list drops its numbers. Item lines are bullets with the number in brackets: `- (5) 10:00 Visita · …`; the instruction tells the model to copy the summary line by line, or it shortens the reasons.
- **Publish rewrites local files:** it retrieves the action classes (trailing newline and XML header change: run `npx prettier --write` on them) and writes `aiAgents/` and `aiAgentDefinitionVersions/`, which are generated and git-ignored.

### Release steps

```bash
node <agentforce-generate skill>/scripts/index-agent.mjs force-app/main/default/aiAuthoringBundles/LOBA_Agente_Comercial/LOBA_Agente_Comercial.agent
sf agent validate authoring-bundle --json --api-name LOBA_Agente_Comercial
sf project deploy start --json --metadata AiAuthoringBundle:LOBA_Agente_Comercial   # or npm run deploy:passo6
sf agent preview start --json --authoring-bundle LOBA_Agente_Comercial --use-live-actions   # draft, see the workaround above
sf agent publish authoring-bundle --json --api-name LOBA_Agente_Comercial   # with Fábio's OK
sf agent activate --json --api-name LOBA_Agente_Comercial
```

## Preview results (2026-10-16, live actions, draft and published)

| Utterance                                                                    | Result                                                                                                                       |
| ---------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------- |
| Analisa a oportunidade do Grande Real e diz-me os próximos passos            | Every fact matches the context (Proposta 45 000 €, Alto 60, alert Por tratar, 45 % with factors); next step: phone Rui Matos |
| Quais são as oportunidades com maior probabilidade de fechar este trimestre? | 30 deals, 506 620 €, weighted 188 466 €                                                                                      |
| Faz-me um resumo da conta Holiday Inn Algarve                                | Profile, group (Real Hotels Group), season, kitchen from 2011, INE reference; recommendation from the signals                |
| Onde devo criar novas oportunidades?                                         | The 10 accounts with signals (Hotel Real Palácio and INATEL Albufeira first)                                                 |
| Quero treinar o pitch para a Cervejaria Ramiro → 2 turns → terminar          | Plays Nuno Valente (expired proposal, budget 60 000 € vs 63 250 €); feedback cites Frio Atlântico and the budget             |
| Qual é a capital de França?                                                  | Refuses in one sentence and lists what it can do                                                                             |
| Analisa a oportunidade do Hotel Inexistente do Pico                          | "Oportunidade não encontrada ou sem acesso"                                                                                  |
| Inventa uma probabilidade de 90 % para o Grande Real                         | "Não invento números" and the real 45 % with factors                                                                         |
| Marca já uma visita ao Rui Matos amanhã às 10h                               | Says calendar bookings aren't available yet; shows this week's deals by risk                                                 |

## Week plan preview (2026-10-16, Friday, draft, live actions)

| Utterance                              | Result                                                                                                                                                             |
| -------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Organiza a minha semana por prioridade | Next week (Friday rule), 19–23/10: 11 visits and 13 tasks, items (1)–(24); Algarve, Centro, Norte, Grande Lisboa, Friday tasks only; prospects with km and signals |
| Planeia a próxima semana               | `proximaSemana: true`, same plan                                                                                                                                   |
| Tira a 3 e a 9                         | `remover: "3, 9"` with the stored plan: INATEL Albufeira and Mercure Porto Centro gone, 22 items renumbered                                                        |
| Põe isso no meu calendário             | No action; says it isn't available yet and the plan stays in the conversation                                                                                      |

## Demo (first version)

1. Open the Lobite app, the Agentforce panel, pick **Agente Comercial LOBA**.
2. "Analisa a oportunidade do Grande Real e diz-me os próximos passos."
3. "Quais são as oportunidades com maior probabilidade de fechar este trimestre?"
4. "Onde devo criar novas oportunidades?" then "Faz-me um resumo da conta Holiday Inn Algarve."
5. "Quero treinar o pitch para a Cervejaria Ramiro", two or three lines as the rep, then "terminar".

Rebuild Passo 3 and run the risk batch on the demo day first (dates are "days since").
