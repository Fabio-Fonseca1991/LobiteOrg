# Lobite · Agentforce agents for LOBA

Two Salesforce Agentforce agents for **LOBA**, which sells professional kitchen equipment and assistance contracts to Portuguese food and beverage clients: hotels, pousadas, alojamento local, restaurants, cafés, bars and take-away. Academic project, delivered on 27 November 2026. The business language is Portuguese (pt-PT); code, API names and these docs are in English, and every custom component has the `LOBA_` prefix.

- **Agente Comercial LOBA** helps the sales rep run their week: what to do first (deals at risk, emails to answer, the week's status), a week plan put in their calendar after their OK, the analysis of a deal with a sales pitch and a practice conversation, product suggestions, where to open new deals and an account's summary against the INE regional reference.
- **Quotation Manager LOBA** builds the proposal with the rep: the client's needs, the products that fit the establishment, quantities, discounts within LOBA's rules, the rep's validation, the manager's approval above the limits, the PDF and the client's answer, all as standard Quotes.

Both agents only read until the rep says yes: every write is offered in the turn after its summary, in Apex, in the rep's own permissions.

## How it fits together

```mermaid
flowchart LR
  rep["Sales rep<br/>(Lobite app, Agentforce panel)"] --> ac["Agente Comercial<br/>(Agent Script)"]
  rep --> qm["Quotation Manager<br/>(Agent Script)"]
  ac --> actions["Invocable Apex actions<br/>LOBA_*"]
  qm --> actions
  qm --> flow["Flow LOBA_Submeter_Aprovacao<br/>(standard Submit for Approval)"]
  actions --> context["Opportunity context service<br/>(Passo 4)"]
  actions --> rules["Rules in Apex and custom metadata<br/>(risk, discounts, holidays)"]
  context --> records[("Standard records: Account (Entidade, Estabelecimento),<br/>Opportunity, Quote, Product2, Task, Event, EmailMessage")]
  jobs["Daily jobs 06:00 · 06:15 · 06:30<br/>season, meetings, risk"] --> records
  jobs --> alerts["Risk alerts: bell, email at +6 h,<br/>escalation to the manager at +24 h"]
  flow --> manager["Manager approves<br/>(Approval Process)"]
```

The data model follows one idea: **facts in, profile calculated, agent acts on the profile.** Reps fill factual indicators (rooms, seats, seasonality, current supplier, contract end); formulas and a daily batch compute the profile and the potential (A, B, C); the agents start from them.

| Step    | What it built                                                                                                                                                  |
| ------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Passo 1 | Account model for F&B (Entidade and Estabelecimento, legal tipologia and CAE, 29 indicator fields, profile and potential), sample accounts from real registers |
| Passo 2 | Opportunity model (Projeto de cozinha, Substituição de equipamento, Contrato), the product catalogue and its filter fields                                     |
| Passo 3 | The simulated sales history: contacts, deals, synced quotes, tasks, meetings and client emails, rebuilt for the demo day                                       |
| Passo 4 | The opportunity context service both agents and the risk engine read                                                                                           |
| Passo 5 | The risk engine (rules per record type, segment and stage) and the alert ladder                                                                                |
| Passo 6 | The Agente Comercial                                                                                                                                           |
| Passo 7 | The Quotation Manager, the approval and the proposal PDF                                                                                                       |

## The repository

- `force-app/main/default/`: a raw retrieve of the org (about 4 900 files: standard objects, layouts, profiles, settings). About 200 classes and every `LOBA_` component are ours.
- `manifest/passoN.xml` and `deploy/`: what each step deploys. **Never deploy `force-app` whole.**
- `force-app/main/default/aiAuthoringBundles/`: the two agents' Agent Script source (`sf agent publish` generates the runtime metadata).
- `specs/`: the Testing Center suites (4, about 140 cases) and `scripts/testes/Testar-Agentes.ps1`, which runs them N times and reports the unstable cases.
- `data/passoN/` and `scripts/passoN/`: the sample data and the generators that build it.
- `docs/`: designs, build notes per step, reviews (`docs/auditoria/`) and the demo runbook ([`docs/demo.md`](docs/demo.md)). Start at [`docs/README.md`](docs/README.md); the project's current state is in [`CLAUDE.md`](CLAUDE.md).

## Commands

| Command                                               | What it does                                                                                   |
| ----------------------------------------------------- | ---------------------------------------------------------------------------------------------- |
| `npm run validate:passoN` / `npm run deploy:passoN`   | Dry-run or deploy step N (1 to 7) from its manifest; from Passo 4 on they run their Apex tests |
| `npm run demo:reset`                                  | Rebuild the sample history for today, reload it and recalculate the risk (`docs/demo.md`)      |
| `npm run test:agentes`                                | Run the agent test suites in Testing Center, repeatedly, with a storage guard                  |
| `npm run data:passo1` / `data:passo2` / `data:passo3` | Rebuild the sample data files                                                                  |
| `npm test` / `npm run lint` / `npm run prettier`      | LWC Jest tests, ESLint, formatting                                                             |

Log in with `sf org login web --instance-url https://lobite-dev-ed.develop.my.salesforce.com`. Changes to the org, and publishing or activating an agent, happen only with the project owner's OK: build in source, validate, open a pull request.
