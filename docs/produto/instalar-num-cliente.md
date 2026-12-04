# Installing the LOBA agents in a new client org

A runbook, built from what was done for Lobauto on 2026-11-24. Follow the steps in order. Every command names its org with `--target-org`; nothing here relies on the CLI's default org.

Words used below: the **product packages** are `LOBA Agentes Base`, which every client gets, and one per agent, `LOBA Assistente Comercial` and `LOBA Gestor de Propostas` (the Apex classes, the config types and the permission sets; section 2). The **client layer** is what belongs to one client only (config records, the client's permission sets and the agent scripts); it lives in the client's own repo and is never packaged. A **rep** is a salesperson who uses the agents. An **employee agent** runs as the logged-in rep, so Salesforce's own sharing and field access apply.

State at the time of writing (2026-11-24): package version 0.1.0 is released (build 0.1.0.2) and installed in Lobauto over the contents deployed earlier that day. Fábio activated both agents there. This guide records the steps as they were done; the current state of a client org is always what its `BotVersion` records say. Since then version 0.2.0 was released and installed in Lobauto (2026-11-25, `notas-de-versao.md`). For a migration done by hand from start to finish, with every command and trap, follow `guia-migracao-passo-a-passo.md`; this document stays as the record of the first install. Since 0.5.0 (2026-12-04) the engine is three packages instead of one; sections 0, 2, 3 and 8 say what that changes.

Long reference to keep open: [adaptar-a-novo-cliente.md](../loba-sandbox/adaptar-a-novo-cliente.md). It was written before the package existed, so its "today's state" is partly out of date; its checklist and never-deploy list are current. The client-side worked example is in the Lobauto repo: `docs/agentes-loba/configuracao.md`, `assistente-comercial-v2.md`, `gestor-de-propostas.md`.

## 0. Before you start

**The client org must have**

| Need                                                               | Why                                                                                                      | How to check                                                                    |
| ------------------------------------------------------------------ | -------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------- |
| Employee agents available (Agentforce Employee Agent template)     | Both agents are employee agents. LOBA's sandbox `agentsdev` could not publish them without Flex Credits. | Adaptar guide, section 2.0. Do this first: no permission or deploy replaces it. |
| An Agentforce seat and the Agentforce permission sets for each rep | The rep must open the agent panel.                                                                       | Setup, Permission Sets, or ask the owner.                                       |
| Salesforce's permission set **Prompt Template User** for each rep  | Without it the standard actions Draft or Revise Email and Summarize Record are silently dropped.         | Assign it; test as the rep.                                                     |
| Quotes enabled, **for every install**                              | The base's name search and the sales agent's self-check name the Quote object in their Apex, and Apex that names an object the org lacks does not compile: no package installs while Quotes are off. The proposals agent reads Quote and QuoteLineItem. | Setup, Quote Settings. Turn it on before the first install.                     |
| Enhanced Email, for the sales agent                                | Its emails answer and week status read EmailMessage and EmailMessageRelation; its package names them in Apex.                         | Setup, Enhanced Email.                                                          |

**You need:** the CLI logged in to the client org (alias `<client-org-alias>`) and to the Dev Hub (alias `LobaDevHub`, only to create package versions); this repo; the client's own project folder (a git repo of its own) for its layer. On Fábio's Windows machine run `sf` from PowerShell: Git Bash fails on the path with a space.

**Three rules**

1. Adapt, never impose: the agents read what the client org has; they never change its stages, rules or automation.
2. Standard first: use Salesforce's standard actions and subagents; custom Apex only where none does the job.
3. Every write to the client org is a named OK from the owner (deploy, publish, activate, data change). Ask for them all up front.

## 1. Discover the org (read-only)

Follow the checklist in [adaptar-a-novo-cliente.md](../loba-sandbox/adaptar-a-novo-cliente.md), section 2, and write the answers in a one-page org profile. Use `COUNT()` and `GROUP BY`; never copy personal data. The ten findings that mattered most in Lobauto, as an example of what to look for:

| #   | Finding                                                                                  | What it decided in Lobauto                                                                                         |
| --- | ---------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------ |
| 1   | Opportunity stages (own Portuguese names, no demonstration stage)                        | The four stage config keys; `Etapa_Demo` takes the nearest stage, `Proposta de Valor` (it only affects test data). |
| 2   | Record types on Opportunity                                                              | `Tipos_Registo` = the two in use (`Frota_B2B`, `Venda_B2C`).                                                       |
| 3   | Person Accounts (private buyers) next to company accounts                                | Private-sale deals have no contact roles and no quotes, so the agent cannot show them as it shows fleet deals.     |
| 4   | Quote statuses, and whether quotes are synced to their deals                             | Quotes are not synced here: the deal summary shows no proposal line; the proposals agent reads the latest quote.   |
| 5   | Approval processes                                                                       | Lobauto has its own (`Aprovacao_da_Cotacao`); the read-only proposals agent only reads its history.                |
| 6   | Validation rules and flows on the objects we write                                       | A rule rejected the package tests' sample deals (section 8). Check them before the agent writes a task or event.   |
| 7   | Existing agents and what calls them                                                      | `Assistente_Comercial` is called by name by two Lead-button flows, so we published as version 2 of the same agent. |
| 8   | The rep's field access                                                                   | The rep could not read `Event.Location`: the week status and every meeting write failed.                           |
| 9   | Account types (Person Accounts have no `Type`; company accounts use `Customer - Direct`) | `Tipo_Cliente` = `Customer - Direct`.                                                                              |
| 10  | Business Hours (one, `Default`, no holidays)                                             | `Horario_Empresa` = `Default`; holidays are a data gap.                                                            |

Also note what the org lacks as data, so nobody blames the agent: Lobauto had no incoming client emails, no meetings for the rep, no contact role with a role, no holidays in its Business Hours, and 12 expired quotes.

## 2. Get the engine into the org

Since 0.5.0 the engine is **three packages** (`pacote.md`, «The three packages»): `LOBA Agentes Base`, which every client needs, and one per agent. Decide first which agents this client has:

| The client has       | Install, in this order                                                  |
| -------------------- | ----------------------------------------------------------------------- |
| Both agents          | Base, then `LOBA Assistente Comercial`, then `LOBA Gestor de Propostas` |
| Only the sales agent | Base, then `LOBA Assistente Comercial`                                  |
| Only proposals       | Base, then `LOBA Gestor de Propostas`                                   |

A second agent bought later is one more install; nothing else changes.

**A. Install the released versions** (the normal route). The ids of the current release are in `notas-de-versao.md`:

```powershell
sf package install --package <base 04t id> --target-org <client-org-alias> --security-type AdminsOnly --wait 30 --no-prompt
sf package install --package <agent 04t id> --target-org <client-org-alias> --security-type AdminsOnly --wait 30 --no-prompt
```

**Install for administrators only.** `AdminsOnly` is the CLI's default, written out above so that nobody changes it. Never choose «Install for All Users» on the browser's install page: every profile would get the team view and the packages' field access (section 3). An agent package refuses to install in an org without the base. Installing does not run the packages' tests. A released version installs in a Developer Edition org (proven in Lobauto with 0.1.0); whether a beta does was not tested.

**B. Deploy the folders** (for a first try before a version is released, or to test a fix). Name only the folders of the agents the client has, the base always. Dry run first, deploy after the owner's OK:

```powershell
sf project deploy start --source-dir loba-agentes/base --source-dir loba-agentes/assistente-comercial --source-dir loba-agentes/gestor-propostas --target-org <client-org-alias> --dry-run --test-level NoTestRun --wait 30
```

(the same line without `--dry-run` deploys). For Lobauto, which has both agents, these are `npm run validate:lobauto` and `npm run deploy:lobauto`.

**Why both end the same:** installing a version over components that were deployed unpackaged adopts them (proven in the scratch org `pacoteTeste` with 0.1.0: all 64 `LOBA_` classes became `installedEditable`). So deploy today, install later, nothing to undo.

**An org that already has the single package (0.4.0 or older)** is upgraded, not installed afresh: `pacote.md`, «Upgrade an org from 0.4.0». The first command there needs `--upgrade-type DeprecateOnly`; without it the upgrade deletes the agents' classes.

## 3. Assign the product's permission sets

```powershell
sf org assign permset --name <permission-set> --target-org <client-org-alias>
```

That assigns to the CLI's logged-in user. For the reps, use Setup, Permission Sets, Manage Assignments.

Each set comes with one package, so an org without the sales agent has no `LOBA_AC_Campos` or `LOBA_Assistente_Comercial`, and an org without the proposals agent has neither of the two proposals sets. `LOBA_Assistente_Comercial_Equipa` comes with the base. Since 0.5.0 the two proposals sets also open the greeting action (`LOBA_AC_UtilizadorAtual`, a class of the base), so a rep of a proposals-only org needs no sales-agent set.

| Permission set                     | Give it to                                              | Why                                                                                                                                                                                                                                             |
| ---------------------------------- | ------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `LOBA_AC_Campos`                   | Every rep                                               | Access to the three neutral fields (`Activity.LOBA_Resultado__c`, `Activity.LOBA_Plano_Semana__c`, `Contact.LOBA_Canal_Preferido__c`). The package tests run with it too.                                                                       |
| `LOBA_Assistente_Comercial`        | Every rep                                               | The sales assistant's Apex classes, read access to the config type and the three fields.                                                                                                                                                        |
| `LOBA_Assistente_Comercial_Equipa` | Managers only                                           | Carries the custom permission `LOBA_AC_Ver_Equipa` (team view).                                                                                                                                                                                 |
| `LOBA_Gestor_Propostas`            | Reps and approvers who use the proposals agent          | Every action of the proposals agent: the nine write actions (`propostas-acoes.md`, since 0.2.0), and since 0.5.0 the two read actions and the greeting. Class access only: the right to create and edit Quotes, their lines, the deal, the fields named in the settings and the PDF page stays in the client's own permission sets. |
| `LOBA_Leitura_Propostas`           | People who only read proposals through the agent        | The two read actions (`LOBA_PR_ConsultarPropostas`, `LOBA_PR_VerProposta`) and the greeting. Not needed next to `LOBA_Gestor_Propostas`, which holds them.                                                                                  |

**The install option decides who gets the team view.** Installing the base switches its custom permission `LOBA_AC_Ver_Equipa` on in profiles, together with the packages' field access: an install for administrators only gives both to the System Administrator profile, an install for all users to every profile (read on 2026-12-04 in a test client org and in scratch orgs: Setup, Profiles, the profile, Enabled Custom Permissions). Hence section 2's rule: administrators only. An administrator's lists then show every deal and proposal he can see, with or without the team set. A client who wants an administrator to see only his own switches it off in that profile (removing it and adding it back was tried in a scratch org on 2026-12-04). The upgrade from 0.4.0 left it as it was: off in a scratch org where it had been switched off, on in a test client org where it was on (2026-12-04); check it again after each upgrade.

After assigning them, run the action «LOBA Verificar configuração» as a rep. A rep cannot run anonymous Apex (it needs Author Apex), so call the action through the REST API with his login, which needs only API Enabled: `sf api request rest "/services/data/v67.0/actions/custom/apex/LOBA_AC_VerificarConfig" --method POST --body '{"inputs":[{"chave":""}]}' --target-org <the rep's alias>` (as an administrator, `LOBA_AC_VerificarConfig.verify` in anonymous Apex does the same for the administrator). In the answer, `texto` lists the settings that name something the org does not have or the rep cannot use, and `capacidades` says what the proposals agent can do for him, with the key or the permission behind each «não». The action comes with the sales agent's package: an org with only the proposals agent has no self-check yet, so there each setting is checked against the org by hand (`notas-de-versao.md`, 0.5.0, «Known limits»).

Add Salesforce's own **Prompt Template User** for every rep (section 0).

## 4. Write the client layer: configuration and permission sets

In the **client's repo**, not here.

1. **Config records.** One `LOBA_Config_Org__mdt` record per key (field `LOBA_Valor__c`, text 255; lists separated by `;`, no spaces; a blank counts as no record and the code default applies). The keys and their defaults are in `loba-agentes/base/main/default/classes/LOBA_AC_Config.cls`: the four stage names, `Tipos_Registo`, `Papel_Decisor`, `Campo_Valor`, `Tipo_Cliente`, `Horario_Empresa`, `Tipo_Registo_Contacto_Cliente`, `Campos_Extra_Oportunidade` and `Campos_Extra_Proposta` (long lists continue in `_2` to `_5`). Fill each from the org profile and write down how you verified it. Worked example: the Lobauto repo, `docs/agentes-loba/configuracao.md` and `manifest/agentes-loba.xml` (11 records plus the permission set). Deploy from the client repo:

```powershell
sf project deploy start --manifest manifest/agentes-loba.xml --target-org <client-org-alias>
```

2. **The client's own permission sets**, for what the rep lacks on standard objects. Actions run as the rep in user mode, and a query fails whole if the rep cannot read one selected field. In Lobauto: `Agentes_LOBA` (read and edit on `Event.Location`). The extra-fields helper skips fields the rep cannot read; the fixed ones are not skipped.
3. **The agent access permission set** (in Lobauto `Agentes_LOBA_Acesso`, with an `agentAccesses` element). It can only be deployed **after** the agent exists, so it waits for section 7.

## 5. Derive the agent scripts

Agent scripts (`.agent` files) are **source, not package content**. Salesforce's packaging guide says "You can't create packageable agent templates from agents that use Agent Script as their blueprint". Each client project keeps its own scripts and publishes them with `sf agent publish authoring-bundle`. That command looks for the bundle in the project's **default package directory** only, so the scripts live in the client's own project.

**Both agents are generated, not written.** Each script comes from the product's template (`docs/produto/modelos/agente-propostas.agent`, `agente-comercial.agent`) and the client's values file, through `scripts/produto/gerar_agente.py`; `adaptar-a-um-cliente.md` has the steps for the proposals agent and `guia-migracao-passo-a-passo.md`, section 7, for the sales assistant (`--config` the client's `customMetadata` folder: the week planner follows `Capacidade_Planeador`). The starting points below are the worked examples the templates were made from.

Starting points:

| Script                                   | Where                                                                                                                                                                                                |
| ---------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Sales assistant, kitchen-free reference  | `loba-sandbox/main/default/aiAuthoringBundles/LOBA_Assistente_Comercial/`                                                                                                                            |
| Proposals assistant, read-only reference | `loba-sandbox/main/default/aiAuthoringBundles/LOBA_Assistente_Propostas/`                                                                                                                            |
| Newest worked example (Lobauto)          | Lobauto repo, `force-app/main/default/aiAuthoringBundles/Assistente_Comercial/` and `Gestor_de_Propostas/`, explained in `docs/agentes-loba/assistente-comercial-v2.md` and `gestor-de-propostas.md` |

Always client-specific: the persona sentence; the examples; the other agent's name; the client's own actions as extra tools (Lobauto: `falta_para_cpcv` on its own `EstadoDoNegocio`, `LeadsMaisImportantes`, `ProximosTestDrives`); and any **one-shot route that existing automation calls** (Lobauto: `pesquisa_de_empresa` and `sugestao_de_frota`, copied verbatim from version 1 because the flows `Pesquisar_Empresa` and `Sugerir_Frota` called the agent by API name; since 2026-11-25 those buttons call two prompt templates directly, because the agent's classifier router refused the button's message when it carried free text. Prefer that shape for any automation that sends long text). If the client already has an agent, publish yours as the next version of the same agent, so its buttons, access and panel entry stay.

Do not write negative lists such as «Não inclui …» in a router's route descriptions (see the traps table).

## 6. Validate

```powershell
python -I specs/conversas/lint_agent.py <path-to-.agent-file>
sf agent validate authoring-bundle --api-name <agent-api-name> --target-org <client-org-alias>
```

Then a **draft preview** with live READ actions. Never confirm a write in a preview: it writes real records. Try every route, including the one-shot ones, with the exact message the client's automation sends. A draft preview shows **no record cards**; check cards on the published agent.

## 7. Publish inactive, give access, activate, smoke test

1. Publish **inactive** (owner's OK first):

```powershell
sf agent publish authoring-bundle --api-name <agent-api-name> --target-org <client-org-alias> --skip-retrieve
```

2. Run `git status`: publishing rewrites `bundle-meta.xml` (a `target` element) and, without `--skip-retrieve`, pulls runtime metadata and Apex classes into the project.
3. Deploy the agent access permission set (section 4, item 3) and assign it to the reps.
4. **The owner activates** (Setup, Agentforce Agents). Not you.
5. Smoke test **as a rep** on the published agent in the panel: greeting, pipeline list with cards, a deal summary, the emails answer, the week status. A draft preview runs as an admin and misses access problems.
6. **Rollback**, with Lobauto's names (use the old version number):

```powershell
sf agent activate --api-name Assistente_Comercial --version 1 --target-org LobautoOrg
```

For full removal see section 7.13 of the Adaptar guide.

## 8. Tests

The reference test run is the **package build in a clean org**: build 0.1.0.2 passed its coverage check at 93 %, and a scratch org run passed all 278 tests (0.2.0: build 0.2.0.1 at 94 %, 1 052 tests). The client org is not the reference. Since 0.5.0 the tests no longer depend on how the base was installed or on the org's own settings records (`testes.md`), and a client's own deploys never run them: `RunLocalTests` leaves out the tests of installed packages (proven on 2026-12-04 with a check-only deploy in a scratch org holding the three packages: only the deployed class's own test ran). They can fail in a client org only when someone runs them there on purpose and the client's own rules refuse their sample records: in Lobauto (0.1.0) the package's tests gave 151 of 224 passing; 66 of the 73 failures were Lobauto's own validation rule rejecting the tests' sample deals (the other 7 were not analysed) ("a private sale must be on a person account"). That is expected: do not "fix" the client's rule. For a client, the proof is the smoke test in section 7 and, if wanted, the conversation checks in `specs/conversas/`. To check what the rep himself can read and do without his login, run a throwaway test class with `System.runAs(<the rep>)` as a check-only deploy (`--dry-run --test-level RunSpecifiedTests`): nothing is deployed or saved.

## Traps we hit

| Trap                                                                                    | Symptom                                                                                                                                                                | What to do                                                                                                                                                                              |
| --------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| The CLI default org is the wrong one                                                    | A command reads or changes another org                                                                                                                                 | Name `--target-org` on every command.                                                                                                                                                   |
| `sf` in Git Bash on this machine                                                        | Path-with-space errors                                                                                                                                                 | Run `sf` from PowerShell.                                                                                                                                                               |
| Rep cannot read one selected field                                                      | A whole action fails (week status, every meeting write)                                                                                                                | Check the rep's field access in discovery; grant it in the client permission set.                                                                                                       |
| Rep lacks Prompt Template User                                                          | Draft or Revise Email and Summarize Record silently missing                                                                                                            | Assign it; test published as the rep.                                                                                                                                                   |
| Negative list in a route description («Não inclui …»)                                   | The classifier sends a normal request to the inappropriate-content route; the answer is "Sorry, I can't assist with that" in English                                   | Describe what a route covers, never what it excludes; test with the real message.                                                                                                       |
| Draft preview shows no cards                                                            | Cards missing                                                                                                                                                          | Check cards on the published agent.                                                                                                                                                     |
| `sf agent publish` rewrites files                                                       | `bundle-meta.xml` changed; classes and runtime metadata pulled in                                                                                                      | Use `--skip-retrieve`; check `git status`.                                                                                                                                              |
| The script you published is not what answers                                            | The version was made live with «new version» in Agent Builder, which copies an existing version (in Lobauto, versions 6 and 8 of the sales assistant were such copies) | Activate the CLI-published version from the version list. To see what a version holds, retrieve `AiAuthoringBundle:<Agent>*` into a folder inside the project and compare with the repo |
| Agent access permission set deployed too early                                          | Deploy fails: the agent does not exist yet                                                                                                                             | Deploy it after publishing.                                                                                                                                                             |
| Bundle not found on publish                                                             | Publish cannot find the agent                                                                                                                                          | Keep the scripts in the client's own project, default package directory.                                                                                                                |
| Git worktree without `node_modules`                                                     | The commit hook (lint-staged) fails                                                                                                                                    | Link `node_modules` into the worktree.                                                                                                                                                  |
| Scratch org deployed from another project folder                                        | Source-tracking conflicts                                                                                                                                              | Add `--ignore-conflicts`.                                                                                                                                                               |
| GitHub connector token                                                                  | Could not create pull requests                                                                                                                                         | Open them by hand.                                                                                                                                                                      |
| A subagent that only asks the model to call an action first                             | Once, the live agent answered Lobauto's fleet-suggestion button without reading the catalogue and wrote models and prices that are not in it                           | When an answer must come from an action, run it in the subagent's `before_reasoning` and put its output in the instructions; do not leave the call to the model.                        |
| Checking a rep's field access in `FieldPermissions` by the field's API name             | `Event.Location` is stored there as `Event.LocationId`, so the check reports "no access" when the grant exists                                                         | Prove access with a check-only test run as the rep (`System.runAs`).                                                                                                                    |
| Editing an Apex data script with Windows PowerShell 5.1 (`Get-Content` / `Set-Content`) | The file is re-encoded: accents are stored garbled in the org, or a byte-order mark stops it compiling                                                                 | Edit such files as UTF-8 without a byte-order mark (a byte-level replace, or .NET `WriteAllText` with `UTF8Encoding($false)`).                                                          |
| Client rules reject the package tests                                                   | Failing tests in the client org                                                                                                                                        | Expected; see section 8.                                                                                                                                                                |

## Never deploy to a client org

The full list is section 7.11 of [adaptar-a-novo-cliente.md](../loba-sandbox/adaptar-a-novo-cliente.md). In short:

- Triggers, validation rules, record-triggered flows and workflow of the source org (Lobite).
- Standard value sets (stages, contact roles, product families, quote statuses, account types).
- Layouts, profile layout assignments, record pages, Lightning apps and static resources of Lobite.
- Any Settings file (Business Hours, deployment, email).
- Approval processes and flows of the Quotation Manager, and anything that overwrites the client's own.
- The source org's kitchen fields and rule records (risk rules, products).
- `manifest/package.xml`, `--source-dir force-app`, and any `passoN` script or manifest of the source org.

## Not built yet

Risk, probability, pitch, role-play and the week planner as config-driven rows; and the guided "plug and play" pipeline (discover, propose a mapping, owner confirms, generate the client layer, validate, publish inactive, owner activates).

## Unverified

- Whether an unlocked package can carry an Agent Script agent at all (assumed no).
- Whether a beta (not promoted) package version installs in a Developer Edition org. The released version does.
- Whether package upgrades overwrite edited shipped config records (so the type ships and the records stay in the client's repo).
- Whether standard-object permissions inside an unlocked package's permission set are honoured (hence the client's own permission set for `Event.Location`).
