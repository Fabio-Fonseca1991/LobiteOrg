# Passo 6 · build notes (Agente Comercial, roadmap Fase 3)

Design: `agente-comercial-design.md` (approved by Fábio 2026-10-15). Plan: `agente-comercial-plano.md`. This file records what is built and what we learned building it.

## State (2026-10-16)

- **Tasks 1–3 deployed:** the 6 prospect hotels, probability of success (`LOBA_Probabilidade`), name search (`LOBA_Pesquisa`), and the read actions **LOBA Contexto da oportunidade**, **LOBA Listar oportunidades**, **LOBA Resumo da conta**, **LOBA Sinais de oportunidade**; the daily season batch **LOBA Época diária** (06:00).
- **The agent, first version, published and active** (Fábio's OK, 2026-10-16): `LOBA_Agente_Comercial`, label **Agente Comercial LOBA**, employee agent, version 1 active. It reads only; the week plan (Task 4) and the calendar writes (Task 5) are added to it later and the agent is published again.
- `LOBA_Agentes_Vendas` grants the agent (`agentAccesses`), so it shows in the Agentforce panel of the Lobite app for users with that permission set and `CopilotSalesforceUser`.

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

## Demo (first version)

1. Open the Lobite app, the Agentforce panel, pick **Agente Comercial LOBA**.
2. "Analisa a oportunidade do Grande Real e diz-me os próximos passos."
3. "Quais são as oportunidades com maior probabilidade de fechar este trimestre?"
4. "Onde devo criar novas oportunidades?" then "Faz-me um resumo da conta Holiday Inn Algarve."
5. "Quero treinar o pitch para a Cervejaria Ramiro", two or three lines as the rep, then "terminar".

Rebuild Passo 3 and run the risk batch on the demo day first (dates are "days since").
