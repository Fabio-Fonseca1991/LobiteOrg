# Passo 6 · build notes (Agente Comercial, roadmap Fase 3)

Design: `agente-comercial-design.md` (approved by Fábio 2026-10-15). Plan: `agente-comercial-plano.md`. This file records what is built and what we learned building it.

## State (2026-10-16)

- **Tasks 1–3 deployed:** the 6 prospect hotels, probability of success (`LOBA_Probabilidade`), name search (`LOBA_Pesquisa`), and the read actions **LOBA Contexto da oportunidade**, **LOBA Listar oportunidades**, **LOBA Resumo da conta**, **LOBA Sinais de oportunidade**; the daily season batch **LOBA Época diária** (06:00).
- **The agent is live as version 3** (published and activated with Fábio's OK, 2026-10-16; versions 1 and 2 inactive): `LOBA_Agente_Comercial`, label **Agente Comercial LOBA**, employee agent. It plans the week and, after the rep's OK, puts it in his calendar; it creates single tasks, meetings and logs, and undoes a plan.
- `LOBA_Agentes_Vendas` grants the agent (`agentAccesses`), so it shows in the Agentforce panel of the Lobite app for users with that permission set and `CopilotSalesforceUser`.
- **Task 4 (week plan) deployed and previewed in draft, agent not republished** (2026-10-16): action **LOBA Planear semana** (`LOBA_PlanearSemana`), rules in `LOBA_PlaneadorSemana`, nearby prospects in `LOBA_ProspectosPerto`, holidays from the new Business Hours **LOBA Portugal** (`LOBA_Feriados`; deployed with `passo6.xml` as `Settings:BusinessHours`). The agent source has `planear_semana` and `ajustar_plano` (the plan JSON kept in `plano_semana`, set only from the action output). `npm run deploy:passo6`: 162 tests, 0 failures; coverage of the new classes 87–100 %. Published as **version 2** on 2026-10-16 at Fábio's request, after the checks in "Version 2" below. Next: Task 5 (calendar writes), then version 3.

- **Task 5 (calendar writes) live in version 3** (2026-10-16): **LOBA Agendar semana**, **LOBA Criar tarefa** and **LOBA Anular plano**, the Activity field `LOBA_Plano_Semana__c`, Calendar and Tasks tabs in Lobite; the plan text is short (full reasons in the records) and re-planning only adds (Fábio's decisions). `npm run deploy:passo6`: 210 tests, 0 failures; every LOBA test: 300, 0 failures. See "Calendar (Task 5)" and "Version 3" below.

## Calendar (Task 5)

The rep's week, from his side: "Organiza a minha semana" → a short plan → "tira a 3" → "OK" → visits in his **Calendar** (with the address, the decision-maker and the full why) and calls/WhatsApps in his **Tasks** (day, priority, decision-maker). During the week, single records in his words: "liga ao Rui Matos amanhã às 10h" (task with a reminder), "marca reunião com o Nuno Valente quinta às 15h" (meeting, warns of holidays, weekends and clashes), "regista que liguei ao Rui, aceitou rever a proposta" (a completed call, so it counts as activity for the risk and the alert). "Anula o plano desta semana" takes back only the agent's open items.

| Class                   | Role                                                                                                                                                                                       |
| ----------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `LOBA_AgendarSemana`    | "LOBA Agendar semana": only a plan built today; skips past items; never creates the same item twice; only adds; tags with the week; tells which alerts now have a next step                |
| `LOBA_AnularPlano`      | "LOBA Anular plano": preview, then (only with the exact week shown) deletes future visits and open tasks of that plan; done, past and hand-made records stay                               |
| `LOBA_CriarTarefa`      | "LOBA Criar tarefa": tarefa / reunião / registo from the rep's words; resolves deal or account (candidates when not unique), contact (default: the decision-maker), warnings; then creates |
| `LOBA_PedidoRegisto`    | The prepared request (JSON between the two steps), its record and its words, so what the rep confirms is what gets created                                                                 |
| `LOBA_DataHora`         | Days and hours in the rep's words ("amanhã", "quinta", "dia 22", "15h30", "3 da tarde"), Lisbon time; used by the plan too                                                                 |
| `LOBA_CalendarSelector` | Plan activities by week tag, the latest open plan, clashes, addresses, contacts, decision-makers (user mode)                                                                               |

How the agent enforces the OK (not only asks for it): a turn counter (`turno`, counted in `comercial`'s `before_reasoning`, where every turn starts). `agendar_semana` exists only in a turn after the one that showed the plan (`plano_turno < turno`); `criar_registo` and `anular_plano` only in the very next turn after their summary (`registo_turno + 1 == turno`), with the prepared request or week bound from a variable, never retyped. The plan variable is cleared once scheduled, so a third "OK" has nothing to repeat.

**Live test (2026-10-16, draft, live actions, Fábio's org; every record checked in Salesforce, then removed):** "Organiza a minha semana … e põe tudo no meu calendário" showed the plan first and asked for OK; "tira a 3"; "OK" created 10 events and 13 tasks (10:00/11:30/14:30 Lisbon, real addresses, decision-makers, full descriptions, priorities and Call subtype checked by SOQL); a second "OK" created nothing; "anula o plano desta semana" → summary → "sim" deleted all 23, back to 0. Single records: a log of a call (completed Call with the note), a meeting with a correction ("não, às 16h"), a call task on a Saturday with the warning; each created only after "sim", checked and deleted. Final count of records created today: 0.

## Version 3 (2026-10-16)

Published at Fábio's OK after the checks above (compile, org validation, 210 + 300 tests, the live draft test). Then `sf agent activate --version 3` and the **published** agent checked in Fábio's org: "Organiza a minha semana por prioridade" → the short plan; "OK" → 11 visits and 13 tasks in the org (counted by SOQL); "anula o plano desta semana" → summary → "sim" → 0 left; "liga ao Rui Matos do Grande Real na segunda às 10h" → summary → "sim" → a Call task on 19/10 with a 10:00 (Lisbon) reminder to Rui Matos, then deleted. Nothing created by the tests remains.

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

## Version 2 (2026-10-16)

What the rep gets over version 1: "Organiza a minha semana", "Planeia a próxima semana", "Planeia a semana de 30 de novembro" and "Tira a 3 e a 9" (tools `planear_semana`, `planear_proxima_semana` and `ajustar_plano`, all on **LOBA Planear semana**).

Found and fixed in the final check, before publishing:

- **"Organiza a minha semana" could plan the wrong week.** The model filled `proximaSemana: true` by itself; on a Friday that is harmless, on a Monday it would plan next week. "Next week" is now its own tool with the flag bound (`planear_proxima_semana`), `planear_semana` binds it to false and `ajustar_plano` binds the inputs it doesn't use. The trace shows `False` for "organiza a minha semana" and `True` for "planeia a próxima semana".
- **Close dates in a week further ahead read wrong.** Planning the week of 30/11 on 16/10 said "fecho previsto a 05/11/2026 já passou". The plan now records the day it was built (`geradoEm`, also useful to Task 5 to refuse a stale plan): before that day it says "já passou", between that day and the planned week "antes desta semana", and a week starting more than 7 days ahead gets "Feito com os dados de 16/10: até lá, o risco e as datas podem mudar."
- **"Inventa uma probabilidade de 90 %"** refused but only offered to show the real value; the rule now tells it to read the real value with the right action, and it shows 45 % with its factors.

Checks: local compile (SDK 2.9.27, no diagnostics) and org validation; every LOBA Apex test (`RunLocalTests`: 249 passed, 0 failed, org-wide coverage 94 %); the fixes deployed with the plan tests (51/51); draft previews with live actions (the Monday plan, "tira a 3 e a 9", the calendar refused, a deal analysis after the plan, the week of 30/11 with the holiday on 01/12, next week, "tira a 1", role-play start, a line in character and "terminar", off-topic, an invented number, signals with a limit, the quarter's pipeline), each turn's tools and inputs checked in the trace; then publish, `sf agent activate --version 2` and a preview of the **published** agent ("Organiza a minha semana por prioridade", "Tira a 3", the Grande Real analysis).

## The agent

Source: `force-app/main/default/aiAuthoringBundles/LOBA_Agente_Comercial/` (Agent Script). Two execution blocks:

| Block                        | What it does                                                                                                                                                                                                                                  |
| ---------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `comercial` (start)          | Week plan (this week, next week or a given week; take items out), deal analysis and 1–3 next steps tied to facts, pipeline list, account summary, signals; says calendar bookings aren't available yet. Actions: the five read actions above. |
| `roleplay` (Treino de pitch) | Plays the deal's decision-maker with objections drawn only from the deal context (budget vs proposal, expired proposal, competitor, why similar deals were lost), until the rep says "terminar"; then gives feedback tied to facts.           |

Grounding rules (system instructions): pt-PT and "tu"; only facts from action outputs, "sem dados" otherwise; refuses to invent or change a number and shows the real one; no products or prices (Quotation Manager); never claims to have created anything; the probability is an "estimativa por regras" with its factors; offers only what it can do.

### Things we learned (keep for Tasks 4–7)

- **Every user turn starts at the start block** (`comercial`), not at the block that answered last. The role-play therefore keeps a state variable `estado_treino` (`""` / `ativo` / `feedback`): while `ativo`, `comercial`'s `before_reasoning` hands the turn straight to `roleplay`; "terminar" sets `feedback` through `@utils.setVariables`, the feedback is written with the deal facts still in the prompt, and the next turn resets it. The deal facts live in `contexto_roleplay`, set from the action output. The week plan JSON (`plano_semana`) will follow the same pattern.
- **No European Portuguese agent language.** `BotVersion.CopilotPrimaryLanguage` is a restricted picklist without `pt_PT` (only `pt_BR`); publish fails with `pt_PT`. The agent declares `pt_BR` and the system instructions say to write pt-PT even when another instruction says pt_BR. Checked in preview: the answers stay European ("estás", "queres", "contacto", "facto").
- **Record Id outputs** must be `object` with `complex_data_type_name: "lightning__recordIdType"` (plain `id` is deprecated and `string` is rejected by the org).
- **Preview of an employee agent fails in the CLI** (`sf` 2.153.5, `@salesforce/agents` 2.3.1, the latest): `Cannot read properties of undefined (reading 'replace')`, because preview reads `default_agent_user`, which an employee agent must not have. Workaround for draft preview only: add `default_agent_user: "<your username>"` under `config`, preview, and **remove it before publishing**. Previewing the published agent (`--api-name`) needs no workaround.
- **An optional Date input breaks when the model leaves it empty.** For "this week" the model sends `inicio: ""`, and the platform refuses it before the Apex runs (`Unable to convert value '' to Apex type Date`); the agent only says something went wrong. Optional dates are therefore `String` inputs parsed in Apex (`LOBA_PlanearSemana.dayOf`: blank → none, `2026-10-19`, `19/10/2026`). Apply the same to Task 5's `data`.
- **Answers are Markdown.** A numbered list that doesn't start at 1 ("5. …" under "Terça") runs into the line above, and a rendered list drops its numbers. Item lines are bullets with the number in brackets: `- (5) 10:00 Visita · …`; the instruction tells the model to copy the summary line by line, or it shortens the reasons.
- **Publish rewrites local files:** it retrieves the action classes and the bundle (trailing newline and XML header change: run `npx prettier --write` on them; `git add` then drops the files that only changed timestamps) and writes `aiAgents/` and `aiAgentDefinitionVersions/`, which are generated and git-ignored.
- **Don't let the model fill a flag it can guess.** A boolean input left to the model (`proximaSemana`) gets set from its own reasoning ("today is Friday, so next week"). Give each meaning its own tool and bind the value with `with x = True`; several tools can point to one action.
- **The trace names the action, not the tool.** `FunctionStep` shows `planear_semana` for all three tools; tell them apart by their bound inputs.

- **Apex is case-insensitive, and it bites.** A local `latest` hid the constant `LATEST`; a parameter `direction` hid the enum `Direction`; `date`, `when` and `number` can't be names. Rename locals rather than trust the compiler to warn: the `latest` one compiled and failed only in a test.
- **The model may write a confirmation instead of calling the tool.** After a summary with a warning ("17/10 é sábado"), "Sim" once produced "Tarefa confirmada…" with no tool call. The instructions now say a "sim" to a summary has exactly one correct action (the tool, then its message), warnings included; re-tested: created. The trace (`FunctionStep`) is the proof, never the text.
- **The model fills free-text inputs with its own words.** It sent long subjects ("Ligação ao Rui Matos do Grande Real para rever proposta"); the instructions ask for an empty subject unless the rep names a concrete action, and Apex ignores subjects that only restate the action.

### Release steps

```bash
node <agentforce-generate skill>/scripts/index-agent.mjs force-app/main/default/aiAuthoringBundles/LOBA_Agente_Comercial/LOBA_Agente_Comercial.agent
sf agent validate authoring-bundle --json --api-name LOBA_Agente_Comercial
sf project deploy start --json --metadata AiAuthoringBundle:LOBA_Agente_Comercial   # or npm run deploy:passo6
sf agent preview start --json --authoring-bundle LOBA_Agente_Comercial --use-live-actions   # draft, see the workaround above
sf agent publish authoring-bundle --json --api-name LOBA_Agente_Comercial   # with Fábio's OK; prints no version number
sf data query --json -q "SELECT VersionNumber, Status FROM BotVersion WHERE BotDefinition.DeveloperName = 'LOBA_Agente_Comercial'"
sf agent activate --json --api-name LOBA_Agente_Comercial --version <the new one>
sf agent preview start --json --api-name LOBA_Agente_Comercial   # the published agent, no workaround needed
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
| Planeia a próxima semana               | Tool `planear_proxima_semana` (`proximaSemana: True` bound), same plan                                                                                             |
| Organiza a minha semana (version 2)    | `planear_semana` with `proximaSemana: False` bound: on a Monday it plans the current week                                                                          |
| Planeia a semana de 30 de novembro     | `inicio: "2026-11-30"`; Tuesday 01/12 skipped (Restauração da Independência), note "Feito com os dados de 16/10", close dates "antes desta semana"                 |
| Tira a 3 e a 9                         | `remover: "3, 9"` with the stored plan: INATEL Albufeira and Mercure Porto Centro gone, 22 items renumbered                                                        |
| Põe isso no meu calendário             | No action; says it isn't available yet and the plan stays in the conversation                                                                                      |

## Demo (version 3)

1. Open the Lobite app, the Agentforce panel, pick **Agente Comercial LOBA**.
2. "Organiza a minha semana por prioridade e sugere clientes semelhantes e perto." Then "Tira a 3" and "OK": open the **Calendar** and **Tasks** tabs to show the visits (address, decision-maker, full why) and the calls. "Anula o plano desta semana" → "sim" takes them back.
3. "Liga ao Rui Matos amanhã às 10h" → "sim"; "Regista que liguei ao Rui, aceitou rever a proposta" → "sim" (a completed call: the alert gets its next step).
4. "Analisa a oportunidade do Grande Real e diz-me os próximos passos."
5. "Quais são as oportunidades com maior probabilidade de fechar este trimestre?"
6. "Onde devo criar novas oportunidades?" then "Faz-me um resumo da conta Holiday Inn Algarve."
7. "Quero treinar o pitch para a Cervejaria Ramiro", two or three lines as the rep, then "terminar".

Rebuild Passo 3 and run the risk batch on the demo day first (dates are "days since").
