# LOBA Agentes · the product

**LOBA Agentes** is a set of Salesforce code and settings that lets one pair of Agentforce agents (a sales assistant and a proposals assistant that reads and, since 0.2.0, writes) run in any client org. The code is the same for every client; each client's own words (stage names, record types, the decision-maker's role) live in configuration records. It was built from Lobite's two agents. On 2026-11-24 its contents were deployed to a second org, Lobauto, and the two agents were published there and activated by the owner (see "State on 2026-11-24", updated 2026-11-25).

Terms used here. **Package**: a versioned bundle of Salesforce metadata that can be installed in an org. **Unlocked package, no namespace**: the type chosen; the components keep their plain `LOBA_` names. **Dev Hub**: the org that owns the package and its versions (here a free Developer Edition, CLI alias `LobaDevHub`). **Agent Script**: the `.agent` text file that defines an agent. **CMDT**: Custom Metadata Type, a table whose rows are metadata and deploy like code.

## The three layers

| Layer                             | What it is                                                                                                                                                                                            | Where it lives                                                                                       | How it reaches an org                                                                            |
| --------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------ |
| 1. Product package "LOBA Agentes" | Apex classes `LOBA_AC_*` (sales assistant) and `LOBA_PR_*` (read-only proposals) with their tests; the CMDT `LOBA_Config_Org__mdt`; three neutral fields; five permission sets; one custom permission | This repo, directory `loba-agentes/`, package id `0Hoak0000007pIjCAI` (alias in `sfdx-project.json`) | Installed as a package version, or (until a released version exists) deployed from the directory |
| 2. Client layer                   | The `LOBA_Config_Org` records, the client's own permission sets (field access the rep lacks, access to the agents)                                                                                    | The client's own repo, never in the package                                                          | `sf project deploy start --manifest ...` from the client repo                                    |
| 3. Agent scripts                  | The two `.agent` files, with the client's vocabulary and the client's own actions as extra tools                                                                                                      | The client's own repo                                                                                | `sf agent publish authoring-bundle`, per org                                                     |

Why the scripts are not in the package: Salesforce's packaging guide says "You can't create packageable agent templates from agents that use Agent Script as their blueprint". So the script is source, published org by org. Details of the packaging choice are in `pacote.md`.

## What is in version 0.1.0

### Sales assistant (`LOBA_AC_*`)

| Capability                                                                                             | Action class                                     | Needs                                                                        |
| ------------------------------------------------------------------------------------------------------ | ------------------------------------------------ | ---------------------------------------------------------------------------- |
| Greeting by first name and the moment (day, holidays)                                                  | `LOBA_AC_UtilizadorAtual`                        | Business Hours (key `Horario_Empresa`, or the org default)                   |
| Open deals by period, ordered by value, close date or probability; per-stage totals, weighted forecast | `LOBA_AC_ListarOportunidades`                    | Stage names, record types, value field (see `configuracao.md`)               |
| One deal's summary: stage, value, next step, decision-maker, last contact, proposal, what is missing   | `LOBA_AC_ResumoNegocio`                          | The decision-maker role value                                                |
| Client emails still to answer, ranked by urgency and importance                                        | `LOBA_AC_EmailsPorResponder`                     | Enhanced Email (saved as `EmailMessage`); Account type for "existing client" |
| Week status: tasks, meetings and emails done, missed, to do                                            | `LOBA_AC_EstadoSemana`                           | Field `Activity.LOBA_Resultado__c`; the rep can read `Event.Location`        |
| Record the result of an ended meeting; move what was missed after the rep's yes                        | `LOBA_AC_RegistarResultado`, `LOBA_AC_Reagendar` | Same field                                                                   |
| Tasks, meetings and logs from the rep's words, after a preview and a confirmation                      | `LOBA_AC_CriarTarefa`                            | Rep can create Tasks and Events                                              |

### Proposals assistant (`LOBA_PR_*`, read-only)

| Capability                                                       | Action class                 | Needs                                                         |
| ---------------------------------------------------------------- | ---------------------------- | ------------------------------------------------------------- |
| List proposals, all or by the org's own status words             | `LOBA_PR_ConsultarPropostas` | Quotes; optional extra Quote fields (`Campos_Extra_Proposta`) |
| Read one proposal; with `soAprovacao`, only its approval history | `LOBA_PR_VerProposta`        | Quotes; approval history if the org uses approvals            |

In version 0.1.0 a request to create or change a proposal gets one sentence saying it is done in Salesforce for now. The writing side is below.

## What is not in it yet

Later phases, not built: risk, probability and the rich deal analysis (an optional pack with a field map); account summary, signals, pitch and role-play and the week planner (to become rule rows in configuration); moving Lobite itself onto the package after its demo of 27 November 2026. Configuration cannot add any of these (see `configuracao.md`, last sections).

### The writing side of the proposals assistant (released in 0.2.0)

Built and tested in a scratch org on 2026-11-24 and 25. Every write is shown first and saved only after the user's plain yes; every save runs as the user, so the client's own rules, flows and approval process decide. Details per action: `propostas-acoes.md`.

| Capability                                                                             | Action class               | Needs                                                    |
| -------------------------------------------------------------------------------------- | -------------------------- | -------------------------------------------------------- |
| The products a deal can take, with price and stock                                     | `LOBA_PR_Catalogo`         | The deal's price book; optional stock field              |
| Create a proposal with its lines, conditions and discount                              | `LOBA_PR_CriarProposta`    | User can create Quotes and lines                         |
| Change lines, quantities, discounts and conditions of a proposal that can still change | `LOBA_PR_AlterarProposta`  | Editable statuses                                        |
| Send for approval, take back                                                           | `LOBA_PR_Aprovacao`        | The org's own approval process, with automatic approvers |
| The approver lists what waits for him and decides                                      | `LOBA_PR_DecidirAprovacao` | The step is assigned to him (a user, a group or a queue) |
| Mark as presented; record that the client accepted or refused, with the reason         | `LOBA_PR_EstadoProposta`   | Status roles; optional refusal fields                    |
| Show the PDF, or generate it                                                           | `LOBA_PR_Pdf`              | To generate: the client's Visualforce page               |
| Move the deal's stage, write deal fields, close as won or lost                         | `LOBA_PR_AtualizarNegocio` | Optional deal fields and loss fields                     |
| See the asset on each deal line, swap one                                              | `LOBA_PR_AtivosNegocio`    | A lookup to Asset on the deal's lines                    |
| Self-check of the settings, and what the agent can do with them                        | `LOBA_AC_VerificarConfig`  | Nothing                                                  |

**What the proposals assistant does not do:** send anything to a client; change a price (only discounts); create deals or accounts; reopen a closed deal; approve in someone else's name; cancel an order; work with an approval process that asks the sender to choose the approver.

Underneath: the token (`LOBA_PR_Pedido`), the org's own error wording (`LOBA_PR_Erros`), the rehearsal (`LOBA_PR_Ensaio`), field values from words (`LOBA_PR_CamposEscrita`), the read-back of what the org's automation did (`LOBA_PR_Resultado`) and every sentence as a Custom Label (`traduzir.md`).

## State on 2026-11-24

| Item                             | State                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| -------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Package version                  | **0.3.0 is released** (2026-11-26): build 0.3.0.1 (`04tak000000xqfJAAQ`, alias `LOBA Agentes@0.3.0-1`), built from the committed source, coverage 95 %. 0.2.0 was build 0.2.0.1 (`04tak000000xnBBAAY`), released on 2026-11-25, and 0.1.0 build 0.1.0.2 (`04tak000000xNBtAAM`), on 2026-11-24 (`notas-de-versao.md`)                                                                                                                                                                    |
| Clean-org test                   | Deployed to an empty scratch org: 278 tests passed, lowest class coverage 79 %                                                                                                                                                                                                                                                                                                                                                                                                          |
| Install over deployed components | Proven twice: 0.1.0.1 into a scratch org and 0.1.0.2 into Lobauto, both over the same components deployed unpackaged. The install succeeded and adopted them (all 64 `LOBA_` classes became `installedEditable`)                                                                                                                                                                                                                                                                        |
| Not tested                       | Whether a beta (not promoted) version installs in a Developer Edition org; the released one does                                                                                                                                                                                                                                                                                                                                                                                        |
| Lobauto                          | Package 0.3.0 installed on 2026-11-26 (0.2.0 on 2026-11-25, with the source of 0.3.0 deployed over it the same day); client config deployed; sample data added. On 2026-11-26 `Gestor_de_Propostas` version 7 and `Assistente_Comercial` version 10 are the active ones (the numbers are `BotVersion`'s; check it in the org for the current state). Details: `../lobauto/migracao-2026-11-24.md`, `../lobauto/propostas-escrita-lobauto.md` and the client repo's `docs/agentes-loba/` |

## Index of the other docs

| Doc                                         | Read it to                                                                                                                                                                                                                                              |
| ------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `instalar-num-cliente.md`                   | Install the product in a client org, step by step, with the traps found so far                                                                                                                                                                          |
| `configuracao.md`                           | Set the client's words: every key, its default, how to check it                                                                                                                                                                                         |
| `pacote.md`                                 | Build, version, promote and install the package; why unlocked and why no namespace                                                                                                                                                                      |
| `adaptar-a-um-cliente.md`                   | Fit the proposals agent to a client's own quote process: the questionnaire, the settings, the values file, generating the agent script, the checks                                                                                                      |
| `modelos/agente-propostas.agent`            | The neutral agent script every client starts from, with `modelos/agente-propostas.valores.json` (example values). A client's script is generated from them by `scripts/produto/gerar_agente.py`, never edited by hand                                   |
| `propostas-escrita.md`                      | Understand the design of the proposals agent's writing side, the mechanisms proven in a scratch org and the foundation classes                                                                                                                          |
| `propostas-acoes.md`                        | Know each write action: what it takes, returns and refuses, and which settings decide it                                                                                                                                                                |
| `modelos-prompt.md`                         | Let the agent run the client's own prompt templates: how to register one, the action's two modes, what the rep needs, how to check it                                                                                                                   |
| `guia-migracao-passo-a-passo.md`            | The whole migration to a new org, step by step and by hand, with every command, what success looks like, the traps met and a log to fill in. Start here when there is no one to ask                                                                     |
| `traduzir.md`                               | Translate the agents' sentences (Custom Labels), and what cannot be translated                                                                                                                                                                          |
| `testes.md`                                 | Run the package's Apex tests in a scratch org; what the fixtures are for                                                                                                                                                                                |
| `notas-de-versao.md`                        | See what each package version contains                                                                                                                                                                                                                  |
| `../lobauto/migracao-2026-11-24.md`         | Follow the first client migration, with what remains open                                                                                                                                                                                               |
| `../loba-sandbox/adaptar-a-novo-cliente.md` | Older, longer guide (2026-11-18, written before the package existed; its "today's state" is out of date). **Still the reference for the discovery checklist (section 2) and the never-deploy list (section 7.11).** For the rest, prefer the docs above |

In the client repo (`LOBAUTO-agentes`): `docs/agentes-loba/configuracao.md`, `assistente-comercial-v2.md`, `gestor-de-propostas.md`.

## The tools in `scripts/produto/`

| Script             | What it does                                                                                                                                                                                                                                                                                                        |
| ------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `propor_config.py` | Reads a client's org (read-only) and writes a first draft of its settings: a report with what it found and every guess marked REVER, and a record only for the keys the org answers exactly (the won and lost stages, the lookup to Asset on a deal's line); a match by a field's name is never written as a record |
| `gerar_agente.py`  | Writes a client's agent script from the template and the client's values file; `--check` tells whether the script in the repo is still what they generate. The yes key is built from one list of phrases                                                                                                            |
| `rotulos.py`       | Adds a Custom Label, or checks the labels against the classes that use them (`traduzir.md`)                                                                                                                                                                                                                         |

Each has `--selftest` (no org needed), except `rotulos.py`, whose `check` is its test.

## Next

1. Merge the three pushed branches, none of which is on `main` yet, and correct the migration guide from the owner's trial of it on a new org. On Lobauto's sales assistant, a day move saved after a «sim» is still to be proven (a task created after a bare «sim» is, on version 10). Give the sales assistant an area that lists and runs the registered templates (`modelos-prompt.md`). (Release 0.3.0, which stood here, was built, promoted and installed in Lobauto on 2026-11-26.)
2. A template for the sales assistant, like the proposals agent's: its script is still derived by hand from the nearest worked example. (The writing side of the proposals agent, which stood here, shipped in 0.2.0.)
3. The package's tests in a client org. An unlocked package without a namespace brings its tests as local tests of the client's org, where the client's own rules apply to the records they create: in Lobauto 492 of the 1 024 fail (run of all local tests, 2026-11-26), 474 of them on one of Lobauto's validation rules (a private sale needs its price book). They pass where the version is built. A client that deploys to production with all local tests would be blocked: to decide (tests that set what the client's rules need from the configuration, or a namespace).
4. The other later phases above.
5. Guided "plug and play" pipeline: discover the org read-only, propose the mapping, the owner confirms, generate the client layer, validate, publish inactive, the owner activates. Discovery, generation and validation would be scripts; the mapping and the agent's wording would be AI steps with human review. Idea only, nothing built.
6. Move Lobite itself onto the package after the academic delivery.
