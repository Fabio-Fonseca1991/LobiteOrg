# Migrating the LOBA agents to a new org, step by step, by hand

**Written 2026-11-25.** For Fábio, or a colleague who has never seen this project, working with a terminal and a browser and **no AI assistant**.

**What it describes.** Written for the product package **LOBA Agentes** 0.3.0 (released 2026-11-26) and kept up to date since: steps that exist only since a version are marked with it (**[0.3.0]**, **[0.4.0]**), and what 0.5.0 changed is the next paragraph. Every released version, its ids and what it changed: `notas-de-versao.md`. In Lobauto the source of 0.3.0 was deployed on 2026-11-25 (`--source-dir loba-agentes`, 445 of 445 components) and the released version was installed over it on 2026-11-26. `sfdx-project.json` holds the number of the next version, so the branch's HEAD can hold work newer than the last release: to get exactly a released version use its tag (see 3.2). Re-check `git status` and `git log` before you rely on any of this.

**Since 0.5.0 (2026-12-04) the product is three packages**, not one: `LOBA Agentes Base`, which every client needs, plus `LOBA Assistente Comercial` and `LOBA Gestor de Propostas`, one per agent. This guide was written for the single package and still says "the package". What changes for you:

- **Section 3 (get the engine into the org):** install the base first, then the package of each agent the client bought (3.3), **for administrators only**. A client with one agent skips the other agent's package, its permission sets (section 4) and its agent (the sections on that agent).
- **Quotes on for every install** (1.1), also for a client without the proposals agent: the base names the Quote object in its Apex.
- **Route A (3.2) is unchanged:** `--source-dir loba-agentes` still deploys everything, because the three folders are inside it. For one agent only, name the folders: `--source-dir loba-agentes/base --source-dir loba-agentes/gestor-propostas`.
- **3.5 (build a new version):** three builds, the base first.
- **An org that already has the single package (0.4.0 or older):** `pacote.md`, «Upgrade an org from 0.4.0».
- The self-check (section on «LOBA Verificar configuração») exists only where the sales agent's package is installed.

**The worked example is Lobauto** (Fábio's second org, a Mercedes-Benz dealer CRM, CLI alias `LobautoOrg`). Every "in Lobauto" line tells you what was really done, so you can compare. Replace names in `<angle brackets>` with the new client's.

**How to use it.** Read section 0 and 1 once. Then do the sections in order. Every step has the same four parts: **Do** (the exact command or clicks), **You should see** (what a success looks like), **Check** (how to be sure), **If not** (the traps really met, and their cure). Keep the migration log (Appendix B) open and fill it as you go: documentation throughout the process is not optional.

**What this guide does not copy.** Long reference tables stay where they are and are linked by relative path: the settings keys (`configuracao.md`), the questionnaire (`adaptar-a-um-cliente.md`), each write action (`propostas-acoes.md`), the packaging decision (`pacote.md`), the discovery queries (`../loba-sandbox/adaptar-a-novo-cliente.md`, section 2), release contents (`notas-de-versao.md`). Where the sources do not say something a step needs, the text says **NOT DOCUMENTED** and the list is at the end (Appendix D).

Contents: 0 Overview and map · 1 Before you start · 2 Discovery · 3 The package · 4 Permissions and users · 5 Settings · 6 The proposals agent · 7 The sales assistant · 8 The client's own buttons, flows and prompt templates · 9 Test data and conversation checks · 10 Going live and rolling back · 11 Keeping the documentation current · 12 Troubleshooting · 13 Checklist · Appendices A (all commands), B (migration log), C (where the sources disagree), D (NOT DOCUMENTED)

---

## 0. What you are about to do

### In ten lines

1. You confirm the new org can run employee agents at all (Flex Credits, Agentforce seat). Nothing else matters until this is true.
2. You read the org, read-only, and write down how the client sells and quotes (the questionnaire).
3. You put the product's Apex code in the org, either by installing the released package version or by deploying its source directory.
4. You give the product's permission sets, and the client's own field access, to the reps.
5. You write one settings record per fact the org must tell the agents (stage names, quote statuses, fields, record types) and deploy them.
6. You run the self-check action as the rep. It tells you which settings name something the org does not have.
7. You generate the proposals agent's script from a template and a values file, check it, publish it **inactive**, and let a person activate it.
8. You generate the sales assistant's script from its template and a values file (as for the proposals agent), check it, publish it **inactive**, and let a person activate it.
9. You create test deals, run scripted conversations on the draft and on the published agent as the rep and as the approver, read every reply, and clean up.
10. You write down what you did in the client's repo, so the next person finds the truth there.

### The pieces

| Piece                       | What it is                                                                                                                                                                                                           | Where it lives                                                                 | How it reaches the org                                                                                                                                                                                                                                              |
| --------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Packages** (three since 0.5.0) | `LOBA Agentes Base`: what both agents use (the settings type `LOBA_Config_Org__mdt`, search, dates, the team permission). `LOBA Assistente Comercial`: the sales assistant's `LOBA_AC_*` classes. `LOBA Gestor de Propostas`: the proposals agent's `LOBA_PR_*` classes. With their tests, fields, permission sets and labels. Identical for every client (until 0.4.0 one package, "LOBA Agentes") | Product repo, `loba-agentes/base`, `loba-agentes/assistente-comercial`, `loba-agentes/gestor-propostas`. Package ids in `pacote.md` | Installed as versions, or deployed from the folders (same result: see 3.1)                                                                                                                                                                                       |
| **Settings**                | One `LOBA_Config_Org__mdt` record per key: the client's words (stage names, record types, quote statuses, field names). **[0.3.0]** also `LOBA_Modelo_Prompt__mdt` records: the client's registered prompt templates | Client repo, `force-app/main/default/customMetadata/`                          | `sf project deploy start --manifest ...` from the client repo                                                                                                                                                                                                       |
| **Values file**             | JSON with the client's own words for the proposals agent: company, examples, labels, refusal sentences                                                                                                               | Client repo, `config/agentes-loba/gestor-de-propostas.valores.json`            | Not deployed. It is the input of the generator                                                                                                                                                                                                                      |
| **Generated agent script**  | The proposals agent's `.agent` file, written by `scripts/produto/gerar_agente.py` from the product template and the values file. Never edited by hand                                                                | Client repo, `force-app/main/default/aiAuthoringBundles/<Agent>/<Agent>.agent` | `sf agent publish authoring-bundle` (it is source, not package content: Salesforce does not let you create a packageable agent template from an Agent Script agent, and whether an unlocked package could carry the agent at all is unverified, so it stays source) |
| **Sales assistant script**  | Generated like the proposals agent's, from `docs/produto/modelos/agente-comercial.agent` and the client's values file. Never edited by hand | Same place, another bundle |
| **Client's own automation** | The client's buttons, flows, prompt templates, permission sets, test-data scripts, conversation cases                                                                                                                | The client's repos (Lobauto: two, see below)                                   | Client's own deploys                                                                                                                                                                                                                                                |

### The repositories and branches (state on 2026-11-25)

| Repo (folder under `...\Documents\GitHub\`)                   | Branch                              | Holds                                                                                                                                                                                                                                                                                           |
| ------------------------------------------------------------- | ----------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `LobiteOrg` (main folder) and its worktree `LobiteOrg-pacote` | `produto/pacote-agentes` (worktree) | **The product**: `loba-agentes/`, `docs/produto/`, `docs/lobauto/`, `scripts/produto/`, `specs/conversas/`, `config/loba-agentes-scratch-def.json`, `sfdx-project.json`. Package versions are built from here                                                                                   |
| `LOBAUTO-agentes`                                             | `agentes/loba-produto`              | **Lobauto's layer for the agents**: settings records, permission sets, values file, the two agent scripts, test-data scripts (`data/agentes-loba/`), conversation cases (`verificacao/conversas/`), the user-mode journey test (`verificacao/percurso-propostas/`), docs (`docs/agentes-loba/`) |
| `LOBAUTO-melhorias`                                           | `melhorias/cotacao-e-fecho`         | **Lobauto's own automation** that is not the agents: buttons, flows, the two prompt templates (`genAiPromptTemplates/`), quote fields and rules                                                                                                                                                 |

For a new client you create one repo like `LOBAUTO-agentes` (a normal Salesforce DX project: `sfdx-project.json` with `force-app` as the default package directory, `"namespace": ""`, `sourceApiVersion` `67.0`). `sf agent publish` and `sf agent validate` look for the bundle **only in the project's default package directory**, so the client's scripts must live in the client's own project, not in the product repo.

### The one rule about org writes

Deploy, data load, data delete, publish, package install, package release, activation and `git push` are **the owner's decisions**. Before you start, write the full list of writes you plan to do (Appendix B has the table), get a named OK for each, and then work. Activating an agent version is always done by a person in Agent Builder, after the checks.

---

## 1. Before you start

### 1.1 What the target org must have

Do this **first**. No permission set or deploy replaces it.

| Need                                                                                                            | Why                                                                                                                                                                                                                                | How to check                                                                                                                                                                                                          |
| --------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Employee agents available (Agentforce Employee Agent template) and the credits that pay for them (Flex Credits) | Both agents are employee agents: they run as the logged-in rep. In LOBA's sandbox `agentsdev` they could not be published without Flex Credits, and the error read like a permission problem (see 12)                              | Setup > Agentforce Agents > **New Agent**: the template list must offer _Agentforce Employee Agent_. Ask the client how Agentforce is paid for                                                                        |
| Agentforce on, with a seat per rep                                                                              | The panel does not open without it                                                                                                                                                                                                 | Setup > Agentforce Agents (toggle On). Seats: the client's administrator gives them (the sandbox guide names the permission set `CopilotSalesforceUser`; section 2.14 of `../loba-sandbox/adaptar-a-novo-cliente.md`) |
| Salesforce's permission set **Prompt Template User** for each rep                                               | Without it the standard actions Draft or Revise Email and Summarize Record are silently left out of the agent, and **[0.3.0]** a registered prompt template cannot run                                                             | Assign it (4.2) and test as the rep                                                                                                                                                                                   |
| Quotes enabled, for every install (and, if the client syncs quotes, Quote Syncing)                              | The base's name search and the sales assistant's self-check name `Quote` in their Apex, which does not compile without it, so no package installs while Quotes are off; the proposals agent reads and writes Quote and QuoteLineItem | Setup > Quote Settings                                                                                                                                                                                                |
| Enhanced Email, for the sales assistant                                                                         | Its "emails to answer" and week status read `EmailMessage` and `EmailMessageRelation`, which its package names in Apex                                                                                                             | Setup > Email Administration                                                                                                                                                                                          |
| API version 67.0 or higher and Agent Script available                                                           | The bundle is an `AiAuthoringBundle`                                                                                                                                                                                               | `sf org display --target-org <alias>` shows the API version; `sf org list metadata --metadata-type AiAuthoringBundle --target-org <alias>` must return without an error                                               |
| Developer, sandbox or production?                                                                               | Loaders and test deals must never run against production. The released package installed in a **Developer Edition** org (Lobauto). **Production, and a beta (not promoted) version in a Developer Edition org, were never tested** | `sf data query --query "SELECT Name, IsSandbox FROM Organization" --target-org <alias>`                                                                                                                               |

**You should see:** the template, the toggle and the metadata listing all succeed.
**If not:** stop. A service agent (runs as its own agent user) is only a demo stand-in and cannot do the proposals agent's writes, which depend on acting as the rep (`../loba-sandbox/adaptar-a-novo-cliente.md`, 2.0).

### 1.2 Tools, with the versions known to work

| Tool                  | Version known to work                                        | Check              |
| --------------------- | ------------------------------------------------------------ | ------------------ |
| Salesforce CLI (`sf`) | 2.159.7 (win32-x64; it carries its own Node)                 | `sf --version`     |
| Python                | 3.12.8. Always run the product scripts as `python -I ...`    | `python --version` |
| Node.js               | 24.19.0 (only for the client repo's hooks and `npm` scripts) | `node --version`   |
| Git                   | any recent                                                   | `git --version`    |
| A shell               | **Windows PowerShell 5.1** for every `sf` command            |                    |

Read these four machine rules once. They explain half of the traps in section 12.

1. **Run `sf` from PowerShell.** In Git Bash it fails on a path with a space (this machine's user folder has one).
2. **In Windows PowerShell 5.1 an inline JSON body needs `\"` around every quote**, and even then it is fragile. Put the body in a file and pass `--body @file.json`.
3. **`Set-Content -Encoding utf8` writes a byte-order mark**, and PowerShell 5.1 re-encodes files it reads and writes. Edit Apex data scripts and JSON with an editor set to UTF-8 **without** BOM (or a byte-level replace, or .NET `WriteAllText` with `UTF8Encoding($false)`). A re-encoded script stored accents garbled in Lobauto; the records had to be deleted and created again.
4. **Pass multi-line commit messages with `git commit -F <file>`**: embedded double quotes get mangled in 5.1.

`specs/conversas/run.py` finds the CLI in `%LOCALAPPDATA%\sf\client\<version>\bin` (it calls `node.exe` and `run.js` directly). That folder exists when `sf` was installed with the Windows installer. **NOT DOCUMENTED:** what to do if `sf` came from npm and that folder does not exist. Note that `run.py` looks the CLI up when it loads, so even `python -I specs/conversas/run.py --selftest` fails at import without that folder; on a Mac or an npm install of `sf` the conversation checks (9) are not usable as written.

Check the product's own tools work without any org:

```powershell
cd "<path>\LobiteOrg-pacote"
python -I scripts/produto/gerar_agente.py --selftest
python -I scripts/produto/propor_config.py --selftest
python -I specs/conversas/run.py --selftest
```

**You should see:** `selftest: OK` three times.

### 1.3 Log in and name the aliases

**What you need from whom** (ask before you start):

| You need                                                                                                                                                    | From whom                               | Used for                                                                                                                                                                                        |
| ----------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| The client org's **administrator login** (and its My Domain URL)                                                                                            | The client's administrator or the owner | Everything in sections 2 to 9                                                                                                                                                                   |
| A **rep's login** with API Enabled for the tests (4.4), and the name of the **approver** and the rep's **Manager** (needed if the approval process uses it) | The client's administrator              | Checks as the rep (9.5)                                                                                                                                                                         |
| The **Dev Hub login** (`LobaDevHub`)                                                                                                                        | The owner only                          | **Only** to build a new package version (3.5). **Route B (install) and every other section need no Dev Hub at all.** Do not log in to the owner's Dev Hub unless he asks you to build a version |
| Named OKs for the org writes (section 0)                                                                                                                    | The owner                               | Every write                                                                                                                                                                                     |

Alias convention (from the existing work): `LobaDevHub` (the Dev Hub), `<Client>Org` (the client's admin login, here `LobautoOrg`), `<rep-alias>` (the rep's own login, here `ricardoLobauto`, only for tests), `pacoteTeste` (the scratch org).

**Do** (each opens a browser; log in there, then close it):

```powershell
sf org login web --alias LobaDevHub
sf org login web --alias <Client>Org --instance-url https://<client-my-domain>.my.salesforce.com
sf alias list
```

**You should see:** `sf alias list` shows the aliases against the right usernames.
**Check:** `sf org display --target-org <Client>Org` shows the client's username and instance URL, not another org's.
**If not:** a login that lands on the wrong org is the commonest mistake. **Never set a default org** (`--set-default`/`sf config set target-org`): this project's command line is written so that every command names its org with `--target-org`. A default may already exist on your machine (every `sf ... --help` prints `[default: <username>]` when it does): see it with `sf config list`, clear it with `sf config unset target-org`. Every command printed here passes `--target-org`, so the risk is low, but a forgotten flag would then hit that org. In Lobite's repo the `passoN`, `config` and `demo` npm scripts carry no org and would hit the default one, so **never run them for a client**. For a client use the explicit commands in this guide. The package's `npm run validate:lobauto` and `deploy:lobauto` are hard-wired to `LobautoOrg`; for another client copy the command with another alias.

Dev Hub care: it is a free Developer Edition org used only to own the package and its versions. Reported but **unverified**: a Developer Edition Dev Hub that goes inactive loses its packages; log in every few months.

### 1.4 Get the repositories

There are **two GitHub repositories**: the product's (`Fabio-Fonseca1991/LobiteOrg`) and Lobauto's (`Fabio-Fonseca1991/LOBAUTO`). `LobiteOrg-pacote`, `LOBAUTO-agentes` and `LOBAUTO-melhorias` are **git worktrees** (one folder per branch) of those two. A colleague starts from a clone:

```powershell
cd "<GitHub folder>"
git clone https://github.com/Fabio-Fonseca1991/LobiteOrg.git
cd LobiteOrg
git fetch --all --tags
git worktree add "..\LobiteOrg-pacote" produto/pacote-agentes      # the product worktree
cd "..\LobiteOrg-pacote"
git status                       # note what is uncommitted before you start
git log --oneline -5
```

For Lobauto's layer, the same way: clone `https://github.com/Fabio-Fonseca1991/LOBAUTO.git`, then `git worktree add "..\LOBAUTO-agentes" agentes/loba-produto` and `git worktree add "..\LOBAUTO-melhorias" melhorias/cotacao-e-fecho`.

**What is pushed (2026-11-25, evening): everything this guide describes.** The product branch (`produto/pacote-agentes`, with the 0.3.0 commits), the Lobauto agents branch (`agentes/loba-produto`) and the Lobauto improvements branch (`melhorias/cotacao-e-fecho`, with the two prompt templates and the four flows) were pushed that day, and again on 2026-11-26 with the release of 0.3.0 and its tag. Nothing of it is merged to `main` yet: clone, then check out those branches. Before you rely on any of this, run `git fetch` and `git status -sb` in each folder and read `git log --oneline -5`.

For the client (a new client): clone or create the client repo (a normal DX project, see section 0). Create a branch for the migration, for example `agentes/loba-produto`.

**If not:**

- A git worktree has no `node_modules`; the commit hook (lint-staged) fails. Link or copy `node_modules` from the main folder.
- The GitHub connector could not create pull requests (token). Push the branch and open the pull request by hand on github.com. Check afterwards that it exists.
- Do not rewrite history on `main`; open pull requests.

---

## 2. Discovery of the client org

Everything in this section only **reads**. Never print or save record-level personal data; use `COUNT()`, `GROUP BY` and metadata.

### 2.1 Let the proposer read the org and draft the settings

**Do** (from the product repo root; the output folder must be outside any folder you deploy):

```powershell
python -I scripts/produto/propor_config.py --target-org <Client>Org --out <client repo>\docs\agentes-loba\proposta-de-config
```

**You should see:** a last line like `written: <folder>\proposta-de-config.md (report) and N record(s); M key(s) to settle by hand`. The folder holds `proposta-de-config.md` (what the script found, what it proposes for each key and why, every guess marked **REVER**) and `customMetadata/*.md-meta.xml`, one record **only for a key the org answers exactly** (the won and lost stages, the one lookup to Asset on a deal's line). A key chosen by a field's name is a guess: it stays in the report and is **never written as a record**.
**Check:** open the report and read every REVER line against the org. The script does not replace the questionnaire; it saves the reading and catches what the eye misses.
**If not:** `usage` text means `--target-org` or `--out` is missing. A `sf` error means the alias is wrong or the login expired (`sf org login web` again).

### 2.2 Answer the questionnaire from the org itself

The questionnaire is in `adaptar-a-um-cliente.md`, section "The questionnaire": deals and when they take a proposal; the proposal (statuses, editable statuses, discount field, condition fields, fields frozen once presented, refusal reason, what happens to a deal's other proposals); approval; PDF, stock and assets; and **everything the client's automation already does** on a Quote or Opportunity (the agent never does it again). Answer every question from the org (Setup, the object's fields, a real record), not from what people remember, and write next to each answer **how you verified it**. Add two questions the product needs: **who approves** (a named user, and is the **rep's Manager field filled**: in Lobauto it was empty and approvals need it, `../lobauto/migracao-2026-11-24.md`, "Open for Fábio"), and whether the approval process makes the **sender pick the approver** (the proposals agent does not work with that). Model the client's own list of data gaps on Lobauto's `docs/agentes-loba/configuracao.md`, part "What config cannot fix in Lobauto".

The read-only discovery queries (stages, record types, contact roles, account model, required fields and validation rules, value field, products and price books, where the proposal lives, approval processes, triggers and flows, Business Hours and holidays, email source, licences, existing agents and prefixes, team model) are in `../loba-sandbox/adaptar-a-novo-cliente.md`, section 2 (2.1 to 2.17). Run them with `--target-org <Client>Org`. The most useful ten, with what each decided in Lobauto:

| #   | Finding                                                           | What it decided in Lobauto                                                                                                                                                                                            |
| --- | ----------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | Opportunity stages (own Portuguese names, no demonstration stage) | The four stage keys; `Etapa_Demo` takes the nearest stage (it only affects test data)                                                                                                                                 |
| 2   | Opportunity record types                                          | `Tipos_Registo` = the two in use; `Tipos_Registo_Com_Proposta` = `Frota_B2B` only                                                                                                                                     |
| 3   | Person Accounts (private buyers) next to company accounts         | Private-sale deals have no contact roles and no quotes, so the agents cannot show them like fleet deals                                                                                                               |
| 4   | Quote statuses; whether quotes are synced to deals                | Not synced: the deal summary shows no proposal line; the proposals agent reads the latest quote                                                                                                                       |
| 5   | Approval processes                                                | Lobauto's own `Aprovacao_da_Cotacao`; the product submits with no process named and the platform picks it                                                                                                             |
| 6   | Validation rules and flows on the objects we write                | A rule rejected the package tests' sample deals; and rules decide what the agent may save                                                                                                                             |
| 7   | **Existing agents and what calls them**                           | `Assistente_Comercial` existed and two Lead-button flows called it by name, so ours was published as the next version of the same agent (until 2026-11-25; the buttons now call prompt templates directly, section 8) |
| 8   | The rep's field access                                            | The rep could not read `Event.Location`: the week status and every meeting write failed                                                                                                                               |
| 9   | Account types                                                     | `Tipo_Cliente` = `Customer - Direct`; Person Accounts have no Type                                                                                                                                                    |
| 10  | Business Hours                                                    | One, `Default`, no holidays: holidays are a data gap                                                                                                                                                                  |

Also note what the org **lacks as data**, so nobody blames the agent later. Lobauto had no incoming client emails, no meetings for the rep, no contact role with a role, no holidays, and every quote expired.

**Do:** write the answers in the client repo, in a doc of its own (Lobauto: `docs/agentes-loba/configuracao.md`, with a "How verified" column). Fill the "org profile" table at the end of 2.17 of the sandbox guide; a row with no answer means the capability that needs it stays **off**.
**You should see:** every question has an answer or an explicit "none" with how you checked.
**If not:** an unanswered question becomes a silent "none" in the agent's answers. Ask the client's administrator, or leave the capability off and write that down.

### 2.3 Look for what calls an agent by name

If the client already has an agent, a button, flow or prompt may call it by API name. In Lobauto two Lead-button flows called `Assistente_Comercial`, so replacing it would have broken them.

**Do:** `sf data query --query "SELECT DeveloperName, MasterLabel, Type FROM BotDefinition" --target-org <Client>Org`, then read the client's flows for actions that call an agent.
**NOT DOCUMENTED:** a command that lists every flow or button that calls an agent; in Lobauto it was found by reading the flows.

### 2.4 Check the rep's access by running as the rep

Actions run **in user mode, as the rep**: one unreadable selected field fails the whole query. Do not trust `FieldPermissions` (`Event.Location` is stored there as `Event.LocationId`, so a check by API name reports "no access" when the grant exists). Prove access with a check-only run of a throwaway test class that uses `System.runAs(<the rep>)` and reads and writes in user mode:

```powershell
sf project deploy start --metadata-dir <folder with package.xml and classes/> --dry-run --test-level RunSpecifiedTests --tests <ClassName> --target-org <Client>Org --wait 60
```

Keep that folder **outside every package directory** (as Lobauto does) so no ordinary `sf project deploy` can pick the throwaway class up; that is why the form is `--metadata-dir` (a folder in metadata format: a `package.xml` and `classes/`). Use `--source-dir` only if the class sits inside a package directory. A check-only deploy saves nothing; the class rolls back what it created. A worked example is Lobauto's `verificacao/percurso-propostas/` (a test that walks the whole quote journey as the rep and as the administrator, 196 short runs reported in pages because the platform cuts a test's failure message at 750 characters). It needs the owner's named OK for that org. `System.runAs` checks sharing only, so the class must read and write in user mode itself. See `testes.md`, "The user-mode journey in a client org".

**You should see:** the report lists what the rep can and cannot do. In Lobauto it showed the rep could not move a deal owned by the administrator and could not approve.
**If not:** a field the rep lacks goes into the client's own permission set (4.3), not into the product.

---

## 3. Getting the package into the org

### 3.1 Which route

| Situation                                                                      | Route                                    |
| ------------------------------------------------------------------------------ | ---------------------------------------- |
| A released version holds everything you need                                   | **B. Install it** (3.3)                  |
| You need code that is only in the directory (work newer than the last release) | **A. Deploy the source directory** (3.2) |
| First migration, nothing released yet                                          | A, then B when a version exists          |

Both routes end in the same state **only if route A deploys the same code the version holds** (see the warning in 3.2: the branch's HEAD can be newer than the last release). Installing a package version over components that were deployed unpackaged **adopts** them (proven: 0.1.0.1 in a scratch org and 0.1.0.2 in Lobauto, then 0.2.0.1 in Lobauto, then 0.3.0.1 in a scratch org and in Lobauto on 2026-11-26; all `LOBA_` classes showed `ManageableState = installedEditable`; proven in scratch and Developer Edition orgs only, production untested). So you can deploy today and install later with nothing to undo. Installing never runs the package's tests.

The package never contains: the client's settings records, the client's permission sets, the agent scripts. See `pacote.md` for why the package is unlocked with no namespace.

### 3.2 Route A: deploy the package directory

**Warning: route A deploys whatever commit is checked out.** The branch `produto/pacote-agentes` can hold work newer than the last release. For exactly a released version deploy from a checkout of the commit its tag points to (`loba-agentes-0.3.0`, or `loba-agentes-0.2.0` on `7141794`; `git rev-parse loba-agentes-0.3.0^{commit}` prints the commit), for example in a separate worktree so you disturb nothing: `git worktree add "..\LobiteOrg-0.3.0" loba-agentes-0.3.0` and run the commands below from `LobiteOrg-0.3.0`.

**Do** (owner's OK first; dry run first; `--test-level NoTestRun` worked in the Developer Edition org Lobauto; **a production org rejects a deploy of Apex with no tests, so it would need a test level: untested**):

```powershell
cd "<path>\LobiteOrg-pacote"      # or the 0.2.0 worktree above
sf project deploy start --source-dir loba-agentes --target-org <Client>Org --dry-run --test-level NoTestRun --wait 30
sf project deploy start --source-dir loba-agentes --target-org <Client>Org --test-level NoTestRun --wait 30
```

**You should see:** `Status: Succeeded` and every component `Created` (in Lobauto, 0.1.0: 75 of 75 components, all new `LOBA_` ones). The 0.2.0 count was not written down; the source of 0.3.0, deployed over it in Lobauto on 2026-11-25, was 445 of 445 components (the count includes every class's metadata file and the custom labels). Compare with your dry run.
**Check:** `sf data query --query "SELECT COUNT() FROM ApexClass WHERE Name LIKE 'LOBA_%'" --target-org <Client>Org` is above zero; Setup > Custom Metadata Types lists the LOBA settings type (`LOBA_Config_Org__mdt`).
**If not:**

- _The dry run says «Invalid type: Quote» or «No such column 'SyncedQuoteId'»_: Quotes or Quote Syncing is off (1.1).
- _One invalid trigger in the org stops a test run with 0 tests_: that is why `--test-level NoTestRun` is used; read the org's triggers in discovery (2.11 of the sandbox guide).
- _A static `Opportunity.RecordType` reference does not compile in an org whose opportunities have no record types_: fixed in the product since 0.1.0; if you see it you are on an old copy.
- _A scratch org deployed from another project folder reports source-tracking conflicts_: add `--ignore-conflicts` (scratch orgs only).

### 3.3 Route B: install a released version

**Do** (owner's OK first):

```powershell
# since 0.5.0: the base first, then each agent the client has (ids in notas-de-versao.md)
sf package install --package <base 04t id> --target-org <Client>Org --security-type AdminsOnly --wait 40 --no-prompt
sf package install --package <sales agent 04t id> --target-org <Client>Org --security-type AdminsOnly --wait 40 --no-prompt
sf package install --package <proposals agent 04t id> --target-org <Client>Org --security-type AdminsOnly --wait 40 --no-prompt
```

Up to 0.4.0 it was one install: `sf package install --package 04tak000000xqfJAAQ …` (that id is 0.3.0; `04tak000000xnBBAAY` is 0.2.0, `04tak000000xNBtAAM` 0.1.0).

**Install for administrators only.** `AdminsOnly` is the CLI's default, written out so that nobody changes it; in Lobauto both installs (0.1.0 and 0.2.0) were run without the flag, so with that default. An install for all users (the browser's «Install for All Users») gives **every profile** the base's team view and the packages' field access; one for administrators only gives them to the System Administrator profile, where they can be switched off (`instalar-num-cliente.md`, section 3). The product's permission sets (section 4) give the reps access, not the install's security type.
**You should see:** an install status of success.
**Check:**

```powershell
sf package installed list --target-org <Client>Org
sf data query --query "SELECT Name, ManageableState FROM ApexClass WHERE Name LIKE 'LOBA_%' ORDER BY Name" --target-org <Client>Org
```

The first lists each package with its version: `LOBA Agentes Base` and the agents' packages since 0.5.0, "LOBA Agentes" before. In the second, every class should show `installedEditable` after an install over deployed components.
**If not:** an install over components that someone edited in the org makes the edit a local change (unlocked package). A beta version may not install in a Developer Edition org; use the released one.

### 3.4 The package's own tests are not the proof in a client org

The reference test run is the **package build in a clean org**: 1 052 Apex tests pass in a clean scratch org, one class at a time (coverage 95 %, run `707RK0000BafYKd`); the 0.2.0.1 build ran them again: Success, 94 %. In a client org with its own validation rules the package's tests **fail and that is expected**: in Lobauto 151 of 224 passed; 66 of the failures are Lobauto's rule «a private sale must be on a person account» rejecting the tests' sample deals (224 minus 151 is 73: **the sources do not explain the other 7**, see Appendix C). Do not "fix" the client's rule and do not use `RunLocalTests` as a go/no-go. For a client the proof is the self-check (5.4) and the conversation checks (9). Since 0.5.0 the tests no longer depend on the install option or on the client's settings records, and the client's own deploys never run them (`RunLocalTests` in a deploy leaves out installed packages' tests; proven on 2026-12-04, `instalar-num-cliente.md`, section 8). Many tests insert entries in the standard price book, and classes that run side by side lock each other's rows (`UNABLE_TO_LOCK_ROW`); run a failed class again on its own. Details: `testes.md`.

### 3.5 Build a NEW package version (only when the product's code changed)

You do this in the product repo, never in a client's. Do not build to test: the Dev Hub allows 6 validated versions a day (read from its limits on 2026-12-04; `pacote.md`, «Care of the Dev Hub»), and a release of the three packages uses three.

**Step 1: decide the number.** `major.minor.patch.build` in `sfdx-project.json` (`versionNumber`, ends in `.NEXT`, the same in the three package entries). Patch for fixes; minor for new optional behaviour or new settings keys with a default; major for a breaking change (removing or renaming a settings key, or changing an action's inputs or outputs that a client script binds to). After each release the file holds the next patch number (after 0.5.0, `0.5.1.NEXT`): change it only when the next version is not a fix. **A promoted version's number can never be reused:** once 0.5.0 is promoted, a fix to it is 0.5.1.

**Step 2: tests green in a clean scratch org** (`testes.md`):

```powershell
sf org create scratch --definition-file config/loba-agentes-scratch-def.json --alias pacoteTeste --duration-days 7 --target-dev-hub LobaDevHub
sf project deploy start --source-dir loba-agentes --target-org pacoteTeste --wait 30
sf project deploy start --source-dir test-fixtures --target-org pacoteTeste --wait 30
sf apex run test --test-level RunLocalTests --code-coverage --result-format human --target-org pacoteTeste --wait 60
```

(The scratch definition: Developer edition, Quote and Enhanced Email enabled, parallel Apex testing switched off. Add `--target-dev-hub LobaDevHub`, and do not pass `--set-default` as `testes.md` does: this guide never sets a default org.) **You should see** all tests pass; each class at least 85 % (aim 90 %); fixture classes are the exception and never ship. One class: `sf apex run test --class-names <Class> --target-org pacoteTeste --code-coverage --result-format human --wait 20`. **[0.5.0]** Before a release, also run the tests in the four states of `testes.md` («The states the tests are proven in»: nothing installed, the base installed for all users, the packages installed for administrators only, an upgrade): a test that passes in this org can still fail in a package's own build.

**Step 3: commit.** The version is built **from the committed source**. `git status` must show nothing uncommitted under `loba-agentes/` (if `git status` is clean there is nothing more to commit). If something is pending: `git add <files>` then `git commit -F <message-file>` (multi-line messages through a file, 1.2), and note the commit id (`git rev-parse HEAD`). Pushing the branch (`git push origin produto/pacote-agentes`) is the owner's decision.

**Step 4: build** (a write in the Dev Hub: owner's OK first).

Three builds, the base first (since 0.5.0; before, one build of "LOBA Agentes"):

```powershell
sf package version create --package "LOBA Agentes Base" --target-dev-hub LobaDevHub --installation-key-bypass --code-coverage --wait 90
```

The alias `LOBA Agentes Base@<x.y.z-n>` is added to `sfdx-project.json`. Write it in the `dependencies` of the two agent entries (`"package": "LOBA Agentes Base@<x.y.z-n>"`), so both are built against this base build and no other, then `Select-String '@0\.|LATEST' sfdx-project.json` to check that no other base build is named. Then:

```powershell
sf package version create --package "LOBA Assistente Comercial" --target-dev-hub LobaDevHub --installation-key-bypass --code-coverage --wait 90
sf package version create --package "LOBA Gestor de Propostas" --target-dev-hub LobaDevHub --installation-key-bypass --code-coverage --wait 90
```

**You should see:** for each, status Success, a subscriber version id starting `04t`, coverage at or above 75 % (the bar to promote; 0.4.0.2 reached 95 %). Each alias (`<package>@<x.y.z-n>`) is added to `sfdx-project.json`: commit it. Check each with `sf package version report --package "<package>@<x.y.z-n>" --target-dev-hub LobaDevHub --verbose`: `ValidationSkipped` false, the coverage, and for an agent the dependency on the base build above. List them with `sf package version list --target-dev-hub LobaDevHub`.

**Step 5: test-install them** in an **empty** scratch org, base first, for administrators only as a client would, then run all tests there (`testes.md`, third state):

```powershell
sf package install --package <base 04t-version-id> --target-org <empty scratch org> --security-type AdminsOnly --no-prompt --wait 40
sf package install --package <agent 04t-version-id> --target-org <empty scratch org> --security-type AdminsOnly --no-prompt --wait 40
```

**Step 6: promote**, base first (permanent; the version can never be changed or deleted; needs 75 % coverage; an agent's version only after the base version it depends on; owner's OK):

```powershell
sf package version promote --package "LOBA Agentes Base@<x.y.z-n>" --target-dev-hub LobaDevHub --no-prompt
sf package version promote --package "LOBA Assistente Comercial@<x.y.z-n>" --target-dev-hub LobaDevHub --no-prompt
sf package version promote --package "LOBA Gestor de Propostas@<x.y.z-n>" --target-dev-hub LobaDevHub --no-prompt
```

**Step 7: install in the client** (3.3), then run the checks of 9 again.

**Step 8: tag and move on.** Tag the commit it was built from and bump the number:

```powershell
git tag loba-agentes-<x.y.z> <commit-id>
git push origin loba-agentes-<x.y.z>      # owner's OK
```

Then set `versionNumber` to the next `.NEXT` and commit it (`git add sfdx-project.json` then `git commit -F <file>`; `git push origin <branch>` is the owner's decision). Write the release in `notas-de-versao.md` (section 11).
**If not:** a build that fails coverage lists the classes below the bar: add tests. A build that fails because a test depends on a client's field means the product leaked a client word: product code stays client-neutral (a client's words belong in settings records).

### 3.6 Upgrading a client that already has an older version

Deploy or install the new version; nothing of the older one is removed or renamed. From 0.1.0 to 0.2.0 the steps were: assign `LOBA_Gestor_Propostas` to whoever writes proposals; add the settings the client needs; run the self-check; generate the proposals agent, validate, publish inactive, check, activate (`notas-de-versao.md`, "Upgrade from 0.1.0"). **Unverified:** whether an upgrade overwrites an edited shipped settings record; that is why the product ships the type and no records.

---

## 4. Permissions and users

### 4.1 The product's permission sets

| Permission set                     | Give it to                                                  | Why                                                                                                                                                                                                                                                                                         |
| ---------------------------------- | ----------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `LOBA_AC_Campos`                   | Every rep                                                   | Access to the three neutral fields (`Activity.LOBA_Resultado__c`, `Activity.LOBA_Plano_Semana__c`, `Contact.LOBA_Canal_Preferido__c`). The package tests run with it too (`apexTestAccess`)                                                                                                 |
| `LOBA_Assistente_Comercial`        | Every rep                                                   | The sales assistant's Apex classes and read access to the settings type. **No object permissions** (it does carry some field permissions): object access comes from the rep's profile or the client's own sets. **[0.3.0]** also the new class and read access to `LOBA_Modelo_Prompt__mdt` |
| `LOBA_Assistente_Comercial_Equipa` | Managers only, one by one                                   | Carries the custom permission `LOBA_AC_Ver_Equipa` (team view). No assignment gives it by default, but an install gives the permission itself to the System Administrator profile (to every profile if installed for all users): `instalar-num-cliente.md`, section 3 |
| `LOBA_Gestor_Propostas`            | Reps **and approvers** who use the proposals agent          | Every action of the proposals agent: the write actions' classes and, **[0.5.0]**, the two read actions and the greeting. Class access only; the right to create and edit Quotes, lines, the deal, the fields in the settings and the PDF page stays in the client's own permission sets |
| `LOBA_Leitura_Propostas`           | People who only read proposals through the agent            | The classes `LOBA_PR_ConsultarPropostas` and `LOBA_PR_VerProposta` (list and read proposals) and the greeting. Not needed next to `LOBA_Gestor_Propostas` since 0.5.0; before, a proposals rep needed both                                                                               |

The sets come with their packages (since 0.5.0): `LOBA_AC_Campos` and `LOBA_Assistente_Comercial` with the sales assistant's, the two proposals sets with the proposals agent's, `LOBA_Assistente_Comercial_Equipa` with the base. A client with one agent assigns that agent's sets only.

### 4.2 Assign them

An assignment is an org write: **owner's OK first.** Without `--on-behalf-of` the command assigns to the CLI's own user (the administrator you logged in as), **not to the reps**. For each rep (and each approver who uses the proposals agent) run it with his username, the product's sets plus the client's own set:

```powershell
sf org assign permset --name LOBA_AC_Campos --name LOBA_Assistente_Comercial --name LOBA_Gestor_Propostas --name Agentes_LOBA --on-behalf-of <rep-username> --target-org <Client>Org
```

(Both agents; drop the sets of an agent the client does not have. In Lobauto, before 0.5.0, `LOBA_Leitura_Propostas` was in the line too, and `--on-behalf-of ricardofilipe@lobauto.com`; `Agentes_LOBA` is the client's own set of 4.3. Give `LOBA_Gestor_Propostas` to the **approver** too: he uses the write actions to approve.) Later, with the same form and `--on-behalf-of`: `Agentes_LOBA_Acesso` after the agent is published (6.7) and `Agentes_LOBA_Testes` for the one test rep (4.4). The CLI can assign but not unassign: to remove, use Setup > Permission Sets > the set > **Manage Assignments**.
Also, for each rep: Salesforce's **Prompt Template User** and the Agentforce seat (1.1). The set's API name is probably `EinsteinGPTPromptTemplateUser` (the product's retrieved permission set groups list it as `force__EinsteinGPTPromptTemplateUser`, where `force__` is a retrieve artefact), **not confirmed in a client org**. Find it by its label with the read-only query `sf data query --query "SELECT Name, Label FROM PermissionSet WHERE Label = 'Prompt Template User'" --target-org <Client>Org`, assign it with `sf org assign permset --name <Name> --on-behalf-of <rep-username> --target-org <Client>Org` (or in Setup), and prove it with `sf data query --query "SELECT Assignee.Username, PermissionSet.Name FROM PermissionSetAssignment WHERE PermissionSet.Name LIKE '%PromptTemplate%'" --target-org <Client>Org`.
**Check:**

```powershell
sf data query --query "SELECT Assignee.Username, PermissionSet.Name FROM PermissionSetAssignment WHERE PermissionSet.Name LIKE 'LOBA%' ORDER BY Assignee.Username" --target-org <Client>Org
```

**If not:** _«Prompt Template User» missing_: Draft or Revise Email and Summarize Record are silently dropped and the agent writes the draft itself, with no error. Test as the rep, on the published agent.

### 4.3 The client's own permission set

For what the rep lacks on standard objects and fields. In Lobauto, `Agentes_LOBA`: read and edit on `Event.Location`; read on `Opportunity.DescontoComercial__c` (a decision of the owner, so the agent can say the commercial discount); and the Visualforce page `Lobauto_Quote` (without it no PDF is generated when the rep presents a proposal, by the agent or by hand, and the failed render is skipped without a message). It goes in the client repo (Lobauto: `force-app/main/default/permissionsets/Agentes_LOBA.permissionset-meta.xml`, the file to copy the shape from) and in its manifest (5.2). The shape: one `<fieldPermissions>` block per field (`<editable>`, `<readable>`, `<field>Event.Location</field>`) and one `<pageAccesses>` block (`<apexPage>Lobauto_Quote</apexPage>`, `<enabled>true</enabled>`). Objects and fields the rep needs come from the client's own sets (in Lobauto `Comercial_B2B`); check by 2.4, not by reading permission rows.

### 4.4 A test login for one rep (and later remove it)

A rep cannot run anonymous Apex and, to run the conversation checks as him from the command line, his user needs **API Enabled**. Create a test-only permission set with that one permission, and assign it to **one** rep only:

The shape of it (Lobauto's real file has label «Agentes LOBA (testes)» and a Portuguese description; this sample is translated):

```xml
<?xml version="1.0" encoding="UTF-8" ?>
<PermissionSet xmlns="http://soap.sforce.com/2006/04/metadata">
    <description
  >Only for tests: lets the test rep log in through the command line (API). Do not assign to real users.</description>
    <hasActivationRequired>false</hasActivationRequired>
    <label>Agents (tests)</label>
    <userPermissions>
        <enabled>true</enabled>
        <name>ApiEnabled</name>
    </userPermissions>
</PermissionSet>
```

(Lobauto's is `Agentes_LOBA_Testes`; it is in the client's manifest.) Assign it (owner's OK) with `sf org assign permset --name Agentes_LOBA_Testes --on-behalf-of <rep-username> --target-org <Client>Org`, or in Setup, then log in **as the rep** in the browser:

```powershell
sf org login web --alias <rep-alias> --instance-url https://<client-my-domain>.my.salesforce.com
```

**Check:** `sf org display --target-org <rep-alias>` shows the rep's username (Lobauto: the rep is Ricardo Fonseca, `ricardofilipe@lobauto.com`, alias `ricardoLobauto`; the administrator who is also the approver is `fabio@lobauto.com`, alias `LobautoOrg`).
**When the checks are done, remove it:** unassign the test permission set in Setup > Manage Assignments and, if you want, `sf org logout --target-org <rep-alias>`.
**If not:** _the rep cannot be selected by name_: tests select users by `User.Username`, which is unique and stable.

### 4.5 The agent access permission set (comes later)

A permission set with an `agentAccesses` element lets reps see the agent in the panel. It can only be deployed **after the agent exists**, so it waits for 6.7. The shape of Lobauto's `Agentes_LOBA_Acesso` (its real label is «Agentes LOBA (acesso aos agentes)» and the description is in Portuguese; this sample is translated; the file name is the permission set's API name, here `Agentes_LOBA_Acesso.permissionset-meta.xml`, and it is used as `<AccessSet>` in 6.7):

```xml
<PermissionSet xmlns="http://soap.sforce.com/2006/04/metadata">
    <description
  >Access to the agent Gestor_de_Propostas. Can only be deployed after the agent exists in the org.</description>
    <agentAccesses>
        <agentName>Gestor_de_Propostas</agentName>
        <enabled>true</enabled>
    </agentAccesses>
    <hasActivationRequired>false</hasActivationRequired>
    <label>Agents (access)</label>
</PermissionSet>
```

If the client already has a permission set that gives access to its existing agent (Lobauto's `Vendas_Base` for `Assistente_Comercial`), a new version of the same agent keeps that access. **A new agent, with no earlier version of the same agent, needs its own `agentAccesses` entry** (one `<agentAccesses>` block per agent, for the proposals agent **and** for the sales assistant), either in this set or in one the client already has; otherwise the reps will not see it in the panel. This applies to the sales assistant of section 7 as well.

---

## 5. Settings records

All the settings are records of the custom metadata type `LOBA_Config_Org__mdt`, read by the class `LOBA_AC_Config`. **The reference of every key, its default and an example is `configuracao.md`; do not copy it here.** The rules that matter when you write records:

- **One record per key. DeveloperName = the key** (`Etapa_Proposta`). The value is in the field `LOBA_Valor__c`, text, at most 255 characters, trimmed.
- **A blank value counts as no record**: the code default applies. The default of a stage is the **English** word (`Proposal`, `Closed Won`), which probably does not exist in the client's org. A wrong value does not break an action; the agent quietly says "none" or "missing".
- Lists use `;` with no spaces. Long lists continue in `_2` to `_5`, **only** for the long-list keys named in `configuracao.md`.
- Spell stages, statuses and picklist values **exactly, accents included**, and quote statuses by their **API value**, not their label. Stage labels and API names must be equal or label checks fail silently.
- Records are read once per transaction and cached: a deployed change shows the next time an action runs.
- **Leave `Previsao_Com_Ensaio` blank (off)** unless the checklist in `adaptar-a-um-cliente.md` is satisfied: switched on, three kinds of review really update and then roll back, and **a rolled-back update still fires emails, platform events and external calls** (`configuracao.md`'s example column shows `Sim`; do not copy it blindly).
- A key the code does not know is stored and never read. A **new** key needs a code change and a new package version.
- Lobauto's real values, with how each was verified, are in the Lobauto repo, `docs/agentes-loba/configuracao.md`.

### 5.1 Write the records

**Do:** for each key that differs from its default, create `force-app/main/default/customMetadata/LOBA_Config_Org.<Key>.md-meta.xml` in the **client repo**, copying this shape (Lobauto's `Etapa_Proposta`):

```xml
<?xml version="1.0" encoding="UTF-8" ?>
<CustomMetadata
  xmlns="http://soap.sforce.com/2006/04/metadata"
  xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
  xmlns:xsd="http://www.w3.org/2001/XMLSchema"
>
    <label>Fase de proposta</label>
    <protected>false</protected>
    <values>
        <field>LOBA_Valor__c</field>
        <value xsi:type="xsd:string">Proposta / Cotação</value>
    </values>
</CustomMetadata>
```

Start from the proposer's drafts (2.1): copy the records it wrote, then add the ones in the report you decide on. An org with standard quotes and no custom process needs very few records for the proposals side; the sales side needs the four stage keys, `Tipos_Registo`, `Papel_Decisor`, `Campo_Valor`, `Tipo_Cliente` and `Horario_Empresa` (Lobauto: 31 records in all).
**Check:** for each record write the value and how you verified it in the client's configuration doc (2.2).
**If not:** keys with no sensible value in the client's org: `Etapa_Demo` cannot be blank (a blank falls back to `Demonstration`); give it the nearest stage and note it only affects test data. `Tipo_Registo_Contacto_Cliente` may have no record on purpose.

### 5.2 List them in the client's manifest

`manifest/agentes-loba.xml` in the client repo lists every record as `LOBA_Config_Org.<Key>` under `<name>CustomMetadata</name>`, plus the client's permission sets under `<name>PermissionSet</name>` (Lobauto: 31 settings, `Agentes_LOBA`, `Agentes_LOBA_Testes`; 33 components). **Not** in this manifest: the agent access permission set (4.5). Lobauto's `manifest/` also holds `package.xml`, `package-all.xml` and `package-full.xml`: **`agentes-loba.xml` is the only one meant for this**; never deploy the others.

### 5.3 Dry-run, then deploy (owner's OK)

```powershell
cd "<path>\<client repo>"
sf project deploy start --manifest manifest/agentes-loba.xml --target-org <Client>Org --dry-run --test-level NoTestRun --wait 30
sf project deploy start --manifest manifest/agentes-loba.xml --target-org <Client>Org --wait 30
```

**You should see:** every component `Created` or `Changed`, none failed.
**If not:** a permission set that names a field or a page that does not exist fails the deploy; correct the name.

### 5.4 Run the self-check as the rep and as an administrator

The action «LOBA Verificar configuração» (`LOBA_AC_VerificarConfig`) compares every setting with the org. **Run it as the rep, not only as the administrator: field access is the commonest difference between the two.**

**Do.** Put the body in a file (PowerShell 5.1 rule) and call the action through REST. `body.json` contains `{"inputs":[{}]}`; to check one key use `{"inputs":[{"chave":"Etapa_Proposta"}]}`. Create the file **without a byte-order mark** (a BOM gives `JSON_PARSER_ERROR`; `Set-Content -Encoding utf8` adds one), in the folder you run from:

```powershell
[IO.File]::WriteAllText("body.json", '{"inputs":[{}]}', (New-Object Text.UTF8Encoding $false))
```

```powershell
sf api request rest "/services/data/v67.0/actions/custom/apex/LOBA_AC_VerificarConfig" --method POST --body "@body.json" --target-org <rep-alias>
sf api request rest "/services/data/v67.0/actions/custom/apex/LOBA_AC_VerificarConfig" --method POST --body "@body.json" --target-org <Client>Org
```

(Inline, in Windows PowerShell 5.1: `--body '{\"inputs\":[{}]}'`; without the backslashes the call answers `JSON_PARSER_ERROR`. In bash: `'{"inputs":[{}]}'`.)

**You should see:** a JSON answer, the action's outputs wrapped in `outputValues`: `sucesso`, `texto`, `quantidade` and `capacidades` (the request input is `chave`; fields as defined in `loba-agentes/assistente-comercial/main/default/classes/LOBA_AC_VerificarConfig.cls`).

- `texto` lists one line per problem, with the key and the value: a field that does not exist on its object; a stage or quote status that is not among the org's values; a record type or Business Hours name that does not exist; a Visualforce page that does not exist; a field the person asking cannot read or, for the lists the agent writes, cannot edit. **[0.3.0]** also each active registered prompt template that cannot work from its own data.
- `capacidades` says what the proposals agent can do in this org, capability by capability, with the key or the permission behind each **«não»**. **[0.3.0]** one line is a count: «Usar modelos de prompt registados: N.»
  **NOT DOCUMENTED:** a sample of a full answer (the field names are in the class; no recorded output exists).
  **Check:** the answer as the rep names nothing. Then do by hand what the action cannot know (`configuracao.md`, "Checking a client's configuration": each stage exists, the role value really is on some deals, holidays are entered, the extra fields exist and are readable).
  **If not:** a capability «não» is not an error: it is the switch (a blank key) or a missing permission. Read the key or permission it names. A rep cannot run anonymous Apex, which is why the call goes through REST.

---

## 6. The proposals agent

Its script is **generated, never edited by hand**: the structure (variables, the router, the saves the script runs, the tools, the action definitions) is the product's and the same for every client, because the agent's safety is there; the client's own words are in the values file. A product fix reaches every client by generating again.

### 6.0 What the proposals agent does, how it saves, and what it never does

Read this before you write a case or promise anything to the client (sources: `propostas-escrita.md`, "Two kinds of write" and "The script's safety layer"; `notas-de-versao.md`, "Known limits"; Lobauto's `docs/agentes-loba/gestor-de-propostas.md`, "How a save works" and "What it does not do").

**How a save works (the proposals agent):**

- A write that changes data first gives a **preview**; the preview returns a token the **model never sees**.
- The save takes only that token and is **refused if the record changed since** the preview.
- **Only a message that is exactly a short yes** («sim», «OK», «confirmo») saves, and only **in the turn right after the preview**; the script runs the save itself (the model has no tool to save a preview).
- A **question between the preview and the yes cancels the save**; a **longer sentence** («sim, mas com 5 %») makes a **new preview**.
- Send for approval, take back and generate PDF have **no preview and no yes**: the request itself is the OK.
- **The sales assistant does not follow this contract word for word** (7.0).

**What it never does:** send anything to the client, create deals or accounts, reopen a closed deal, cancel an order, approve for someone else, or work with an approval process where the sender picks the approver. It only handles deals of the configured record types and stages. In Lobauto the rep's **Manager was empty**, and approvals need it (check it, 2.2). Say this list plainly in the welcome and the hand-over (10.1).

### 6.1 Create the bundle folder

In the client repo, create `force-app/main/default/aiAuthoringBundles/<Agent>/` (for example `Gestor_de_Propostas`) with `<Agent>.bundle-meta.xml`, copied from `docs/produto/modelos/agente-propostas.bundle-meta.xml`:

```xml
<?xml version="1.0" encoding="UTF-8" ?>
<AiAuthoringBundle xmlns="http://soap.sforce.com/2006/04/metadata">
  <bundleType>AGENT</bundleType>
</AiAuthoringBundle>
```

The generator writes into an existing folder, and `sf agent validate` looks for the bundle in the project's default package directory.

### 6.2 Write the values file

Copy `docs/produto/modelos/agente-propostas.valores.json` to the client repo (`config/agentes-loba/gestor-de-propostas.valores.json`) and fill it. The parts (full table in `adaptar-a-um-cliente.md`, "The values file and the script"):

| Part            | What goes in it                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| --------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `valores`       | All required: `empresa`, `empresa_descricao`, `agente_nome`, `agente_api` (the API name, must equal the bundle folder), `agente_descricao`, `boas_vindas`, `locale`, `outro_agente`, `estados_proposta`, `estados_minusculas`, `rotulos_condicoes`, `ver_ativos`, `rever_ativo`, `palavra_ativo`. `locale` is a language the platform takes for an agent: **there is no pt_PT**, so the first client uses `en_US` and the instructions keep the answers in pt-PT |
| `capacidades`   | `outro_agente` (is there a sales agent to send other requests to?). Leave `ativos` and `gerar_pdf` **out**: they follow the settings (on when `Campo_Ativo_Linha` and `Pagina_Pdf_Proposta` have a value)                                                                                                                                                                                                                                                        |
| `blocos`        | The client's own wording for a named block of the template (examples, refusal reasons, the fields of its closing). A block left out keeps the neutral wording. Block names are the `#{{bloco ...}}` lines of the template                                                                                                                                                                                                                                        |
| `sim`           | The plain go-aheads that save a review. Empty = the product's list                                                                                                                                                                                                                                                                                                                                                                                               |
| `substituicoes` | Exact-text replacements for an odd label inside an action definition. Whole phrases, never a short word                                                                                                                                                                                                                                                                                                                                                          |

Rules for the wording you write in `blocos` (they come from what went wrong in Lobauto):

- Examples use the client's real kind of client and product, in the client's language.
- Field names are the **labels** the user sees, exactly: the actions match conditions and deal fields by label.
- Say what the agent never does for this client, one sentence each.
- **No negative lists in a route description («Não inclui ...»)**: the platform's filter sent such messages to its inappropriate-content answer. The lint does not catch this one by itself.
- A sentence the agent must say is written as the agent says it («Não envio nada ao cliente»), not as an instruction about it («não envias»): the model copies the person of the verb.

### 6.3 Generate, check, validate

**Do.** The first three commands run **from the product repo root** (`LobiteOrg-pacote`); `<client>` is the client repo's path; **pass `--config` on every run, including the check**, otherwise every capability is on. `sf agent validate` (and later `sf agent publish`) searches **the current DX project** for the bundle, so it must run **from the client repo**: the fourth command is separate.

```powershell
cd "<path>\LobiteOrg-pacote"
python -I scripts/produto/gerar_agente.py docs/produto/modelos/agente-propostas.agent <client>/config/agentes-loba/gestor-de-propostas.valores.json <client>/force-app/main/default/aiAuthoringBundles/<Agent>/<Agent>.agent --config <client>/force-app/main/default/customMetadata
python -I scripts/produto/gerar_agente.py docs/produto/modelos/agente-propostas.agent <client>/config/agentes-loba/gestor-de-propostas.valores.json <client>/force-app/main/default/aiAuthoringBundles/<Agent>/<Agent>.agent --config <client>/force-app/main/default/customMetadata --check
python -I specs/conversas/lint_agent.py <client>/force-app/main/default/aiAuthoringBundles/<Agent>/<Agent>.agent

cd "<client repo>"
sf agent validate authoring-bundle --api-name <Agent> --target-org <Client>Org
```

**You should see:**

- The generator prints what each capability (`ativos`, `gerar_pdf`) came out as. Read it against the settings.
- `--check` writes nothing; **exit 0** means the script in the repo is exactly what the template and the values generate. **Exit 1** means they differ (the script was edited by hand, or the template or values changed). **Exit 2** means the run itself failed (a missing file, a mistyped option, a values file the template refuses; a name used in the template with no value stops the run).
- The lint exits 0 and reports no finding. Its rules R1 to R10 are the safety layer: no tool saves a review and no tool holds a `confirmar`; every save and every `confirmar = True` run is bound to the yes key and the turn after its review; a delete runs only after a bare «sim»; the same action is defined the same way in every area; no route description quotes words; the `pedido` token is hidden from the model; a `run` outside `before_reasoning` only reads.
- `sf agent validate` succeeds.
  **Run `--check` before every publish.**
  **If not:**
- _A script edited by hand loses the next product fix_: put the change in the values file, or in the template if it is how the agent saves (then every client gets it).
- _`sf agent validate` says the bundle was not found_: you ran it from the product repo (run it from the client repo), or the bundle is not in the project's default package directory.
- _«an agent action needs at least one input»_: the publish refuses an action with no input, and **the compiler and `validate` do not catch it**. Give the action an optional input.
- Do **not** replace the router's classifier model (`model://sfdc_ai__DefaultEinsteinHyperClassifier`) by the ordinary model. Tried on 2026-11-25: the areas then answered with invented records instead of calling their tools (leads, test drives, week status and emails that do not exist), and after a subject change a task was saved. A classifier is also no judge of a yes: the script checks the yes key itself and hands a word-for-word yes, said right after a review, to the area that saves. Keep that when changing the template.

### 6.4 Draft checks

Before publishing, run the conversations on the **draft** with real read actions (section 9). **Order:** the test deals (9.2), the demo data (9.2), the cases (9.3) and the test login (4.4) are needed first, so do 9.2 and 9.3 now and come back; section 9 is written in one place but is used from here. Never confirm a write in a draft except on test deals; a draft with live actions writes real records. A draft preview strips list marks from a reply and shows no record cards: judge formatting and cards on the published agent.

### 6.5 Publish, inactive (owner's OK)

Run from **the client repo** (the CLI reads the current project):

```powershell
cd "<client repo>"
sf agent publish authoring-bundle --api-name <Agent> --target-org <Client>Org --skip-retrieve
```

**You should see:** a new agent (first time) or a **new version of the existing agent** (if the agent with that API name already exists; publish as the next version of the same agent so that its buttons, the reps' access and the panel entry stay). The new version is **inactive**.
**Check:** read the real version numbers:

```powershell
sf data query --query "SELECT VersionNumber, Status FROM BotVersion WHERE BotDefinition.DeveloperName = '<Agent>' ORDER BY VersionNumber" --target-org <Client>Org
```

### 6.6 Clean the repo after publishing

`sf agent publish authoring-bundle` rewrites the bundle-meta (a `target` element) and **downloads the Apex classes behind the agent's actions (and `aiAgents/` and `aiAgentDefinitionVersions/` folders) into the client repo**. Fact from 2026-11-25: after **every** publish:

```powershell
git status
```

Restore the tracked files that changed (`git checkout -- <file>` for a class that was overwritten), delete the untracked copies, and commit only what you meant to change (the script and the bundle-meta). `bots/` and `genAiPlannerBundles/` are in the client's `.gitignore` (they carry the org's Ids and are rebuilt on every publish).
**What was seen:** on 2026-11-25 both agents were published **without** `--skip-retrieve`, and each publish pulled about 25 class files plus `aiAgents/` and `aiAgentDefinitionVersions/` into the repo and reformatted one `bundle-meta.xml`. `instalar-num-cliente.md` says the flag stops that; it was not re-tested that day. Use the flag and run `git status` either way.

Run `sf agent publish` **from the client repo's folder**, never from the product repo or another folder: from the wrong folder the command fails before it creates a version. Both publishes of Lobauto's `Assistente_Comercial` on 2026-11-25 (versions 7 and 9) needed the clean-up above afterwards.

### 6.7 Deploy the agent access permission set

Now that the agent exists, add its access permission set (4.5) to the client's manifest (or a manifest of its own), dry-run, deploy (owner's OK), and assign it to the reps and the approvers (owner's OK; `sf org assign permset --name <AccessSet> --on-behalf-of <username> --target-org <Client>Org`, 4.2). Run from the client repo:

```powershell
sf project deploy start --metadata PermissionSet:Agentes_LOBA_Acesso --target-org <Client>Org --dry-run --wait 10
sf project deploy start --metadata PermissionSet:Agentes_LOBA_Acesso --target-org <Client>Org --wait 10
```

**If not:** deployed before the agent existed, it fails (the agent does not exist yet): deploy it after publishing.

### 6.8 Activation: a person, in Agent Builder

**Do:** Setup > Agentforce Agents > the agent > open in Agent Builder > the version > **Activate**. Do this only after the checks of section 9, by a person with the owner's OK.

**Version numbers.** Agent Builder numbers versions differently from the API: it lists the **authoring bundles**, so a draft created there by accident shifts its numbers. On 2026-11-25 the version the API called 6 showed as «V7», and the Builder's «V6» was an unpublished draft that cannot be activated. Always read the real numbers with the `BotVersion` query in 6.5 before naming a version in a document, a message or a rollback.

**Never use «new version» in Agent Builder to get a published script live.** It makes a copy of an existing version, not of the script you published: on 2026-11-25 Lobauto's `Assistente_Comercial` version 6 was a Builder copy of 5 and version 8 a byte-identical copy of 7, and the owner activated 8 believing it was the new script. Activate the version the CLI published, from the version list. To know what a version contains, retrieve every bundle of the agent into a folder **inside** the project (an `--output-dir` outside the project is refused) and compare with the repo, then delete the folder:

```
sf project retrieve start --metadata "AiAuthoringBundle:<Agent>*" --output-dir tmp-org --target-org <Org>
```

Each retrieved bundle's `bundle-meta.xml` names its version in `<target>` (`<Agent>.v9`); the bundle without a number in its name is the newest.
**Check:** the `BotVersion` query shows exactly one `Active` version; open the panel as the rep and confirm the agent greets.
**Rollback:** 10.3.

---

## 7. The sales assistant

**Its script is generated, like the proposals agent's** (a change of tools after 0.5.0; the packages are unchanged). The product holds `docs/produto/modelos/agente-comercial.agent` (the template), `agente-comercial.valores.json` (a neutral example of the client's words) and `agente-comercial.bundle-meta.xml`; `scripts/produto/gerar_agente.py` writes the client's script from them, as 6.3 describes for the proposals agent. Never edit a generated script by hand: change the values file, or the template when the change is for every client. Sections 7.0 to 7.7 explain the parts the template carries.

**Proof that the template loses nothing:** generated from the original client's words, with its settings, the template gave a script **identical byte for byte** to the one that had been copied by hand (2 682 lines, same SHA-256), and `--check` reported 0 differing lines. With the week planner switched off the generated script has 8 routes instead of 11, each with exactly one `available when` line, and the lint reports 0 findings (`testes.md`).

### 7.0 Its saves are not the proposals agent's saves, and the lint says so

**Update, later on 2026-11-25:** the sales assistant's script of version 9 (published on 2026-11-25 and active in Lobauto) moved its two saves into the script, on the same word-for-word yes as the proposals agent, and **the lint reports 0 findings on it**. The reason was a defect found by conversation: with the model as the judge of the yes, a question about another subject right after a task summary called the save (3 of 8 simulated runs). What follows describes the script of versions 5 to 8, and any sales assistant that still gives the model a save tool; wherever this guide says «expect the R6 findings of 7.0», read it for such a script only.

The lint of 6.3 was written for the proposals agent's script. **On Lobauto's `Assistente_Comercial` versions 5 to 8 it exited 1 with 2 findings** (checked on 2026-11-25, before version 9; on version 9 it reports 0): «R6 tool `reagendar` in `semana` passes a token (`pedido = @variables.reagendar_pedido`)» and «R6 tool `criar_registo` in `tarefas` passes a token». The reason: the sales assistant's task, meeting and rescheduling saves are **tools the model calls after judging a «sim»** (the script tells the model that, when the rep says sim, its only action is the tool `criar_registo`). The word-for-word yes **run by the script itself** was first only in the generated proposals agent; the sales assistant has it since version 9.

So, for a sales assistant derived from version 9, run the lint and expect **0 findings**. For an older script that still gives the model a save tool, expect those findings, **do not remove them to make the lint pass**, and do not weaken the lint. Instead prove by conversation (9.3) that **nothing saves after a «não», a thanks, or a changed subject** (cases with `not_called` and `wrote: false`), and that a save happens only after the preview and a clear yes. "Lint clean" in 10.1 applies to both agents when the sales assistant is derived from version 9.

### 7.1 Starting points

The template is the starting point now; the table below says what the worked example holds, which is what the template was made from.

| Script                                                                                                                                                                                                                                                                | Where                                                                                                                                                                                                                                                                                                                                                                    |
| --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| **Newest worked example (Lobauto)**: `Assistente_Comercial`, a router plus subagents. Start from this one. Lobauto's `aiAuthoringBundles/` also holds `Consultor_de_Frota` and `Pesquisador_de_Empresas`, older one-purpose agents that are **not** the model to copy | Lobauto repo, `force-app/main/default/aiAuthoringBundles/Assistente_Comercial/`; explained in `docs/agentes-loba/assistente-comercial-v2.md`. **State on 2026-11-25 (evening):** version 9 is the active version, published from commit `2f93457`, and the branch `agentes/loba-produto` is pushed; confirm with `git status` that what you copy is committed and pushed |
| Kitchen-free reference                                                                                                                                                                                                                                                | Product repo, `loba-sandbox/main/default/aiAuthoringBundles/LOBA_Assistente_Comercial/`                                                                                                                                                                                                                                                                                  |

Lobauto's routes (copy the shape, change the words):

| Route            | Subagent                                                                                                  | Tools                                                                                                                                                                                                                                                                           |
| ---------------- | --------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `to_pipeline`    | `pipeline`                                                                                                | `LOBA_AC_ResumoNegocio`, `LOBA_AC_ListarOportunidades` (cards through `__show_tool_results__`), Lobauto's own `falta_para_cpcv`, standard Identify Record by Name / Query Records / Query Records with Aggregate                                                                |
| `to_leads`       | `leads`                                                                                                   | Lobauto's own Apex actions                                                                                                                                                                                                                                                      |
| `to_emails`      | `emails`                                                                                                  | `LOBA_AC_EmailsPorResponder`, standard Identify Record by Name, standard Draft or Revise Email                                                                                                                                                                                  |
| `to_semana`      | `semana`                                                                                                  | `LOBA_AC_EstadoSemana`, `LOBA_AC_RegistarResultado` (gated), `LOBA_AC_Reagendar` (preview then confirm)                                                                                                                                                                         |
| `to_tarefas`     | `tarefas`                                                                                                 | `LOBA_AC_CriarTarefa` (preview then create)                                                                                                                                                                                                                                     |
| `to_conversa`    | `conversa`                                                                                                | `LOBA_AC_UtilizadorAtual` (the greeting); refuses proposals, prices and off-topic requests; its route description also names a fleet suggestion typed in the chat and moving a task or meeting of the week to another day (v9), so the classifier router no longer refuses them |
| the client's own | `viaturas` (version 5)                                                                                    | Standard Query Records / Query Records with Aggregate only, no Apex: fixed instructions carry the client's field names and picklist values                                                                                                                                      |
| the client's own | routes `ir_para_pesquisa` and `ir_para_sugestao`, subagents `pesquisa_de_empresa` and `sugestao_de_frota` | See 8. Since version 7 (published 2026-11-25) the two areas call the prompt templates `Pesquisar_Empresa` and `Sugerir_Frota`; version 9 is active                                                                                                                              |

### 7.2 What to change for a new client

**Write the client's values file** (copy `modelos/agente-comercial.valores.json` into the client's repo, for example `config/agentes-loba/assistente-comercial.valores.json`) and generate the script; there is nothing to strip. Keys of `valores`: `empresa`, `empresa_descricao` (the persona sentence: «És o <agente_nome> da <empresa>, <empresa_descricao>»), `agente_api`, `agente_nome`, `locale` (`en_US`: no pt_PT exists in Agentforce), `outro_agente` (the proposals agent's name, used only when its capability is on) and the examples the instructions quote (`exemplo_negocio`, `exemplo_negocio_2`, `exemplo_conta`, `exemplo_contacto_1` to `3`, `exemplo_nota`: use the client's own kind of names, never a real person's). `capacidades` switches `apagar` (7.6), `outro_agente` and, if the client wants it fixed in the file, `planeador`; **the planner follows the setting `Capacidade_Planeador` (only the value «Sim» switches it on; «Não» or empty is off) when the values file does not name it**, as long as `--config` is passed. `blocos` replaces a whole prose block by name (`cabecalho`, `sistema_idioma`, `boas_vindas`, `agente_descricao`, `router_notas`, `emails_rascunho`: see the `#{{bloco …}}` lines of the template) and `sim_mais` adds the client's own yes words to the word-for-word yes key. The words of the short no and of a thanks (`nao`, `agradecimentos`) have defaults: set them only to change them.

The template keeps the product's Apex targets (`LOBA_AC_*`) and the router's shape. **A client's own actions, routes or areas are not in it**: if every client would need one, add it to the product's template; otherwise keep a copy of the template in the client's repo, add the client's own work there, and generate from that copy (never edit the generated script).

**Deploy the client's own Apex first.** Every `apex://<Class>` target that is the client's own (Lobauto: `ConsultarCatalogoDeFrota`, `EstadoDoNegocio`, ... in `LOBAUTO-agentes`) must be deployed **before** `sf agent validate`, together with the fields it reads; otherwise validate fails. (`ConsultarCatalogoDeFrota.cls` exists in both Lobauto worktrees: deploy it from one place only.)

Always client-specific:

- The persona sentence, the examples and the welcome text (the client's language and kind of client).
- The **other agent's name** (the proposals agent's) and what the agent sends to it.
- **The client's own actions** as extra tools (Lobauto: `falta_para_cpcv` on its own `EstadoDoNegocio`, `LeadsMaisImportantes`, `ProximosTestDrives`).
- **Any route that existing automation calls by message.** In Lobauto version 1 had two one-shot routes called by Lead-button flows; see 7.4 and 8.1 for what happened to them.
- The `locale` block: no pt_PT exists in Agentforce, so Lobauto keeps `en_US` and forces answers to pt-PT in the system instructions.

Rules that came from real defects:

- **No negative lists in route descriptions** («Não inclui ...»). With them every «Marca reunião ...» message went to the platform's `Inappropriate_Content` route (the reply «Sorry, I can't assist with that», in English). Describe what a route covers, never what it excludes.
- **When the router refuses a legitimate kind of request** (the trace shows `Inappropriate_Content`) and rewording its own route does not help, **name that request in the description of the catch-all route** (the conversation area) and give that area one sentence to answer it. In Lobauto, six free-worded fleet requests were refused 4 times in 4 on the unchanged script; after `to_conversa` also named «um pedido escrito no chat para sugerir, recomendar ou escolher uma frota...», all six reached the fleet area (2026-11-25). Why it works is not known, so run the control on the unchanged script first, then the whole regression: one other message changed route (a price question).
- **When an answer must come from an action, run the action in the subagent's `before_reasoning`** and put its output in the instructions. A subagent that only asks the model to call it first once answered a fleet-suggestion button without reading the catalogue and invented models and prices.
- **When one tool's answer calls for a second read, let the script chain it in the instructions.** `reasoning.instructions: ->` is resolved again before every reasoning step, so a `run` there, under an `if` on what the tool's binding stored, executes right after the tool came back. The proposals template asks that way for the review of the stage a proposal needs first (since 2026-11-26): the model had been told to make that second call itself and did not. Keep such a `run` to reads (lint R9), clear the variable it tests so it runs once, and stop offering the tools that could change what the answer shows (`available when`).
- Routes with two `available when` lines: the second silently replaces the first. Join them into one line with `and`.
- Standard actions first: use Salesforce's standard agent actions (Identify Record by Name, Query Records, Query Records with Aggregate, Draft or Revise Email, Summarize Record) wherever one does the job; custom Apex only where none does. Copy a standard action's declaration from an Agent Builder agent.
- A picklist value goes to the standard query actions **in the org's own language, with the field name** (`EstadoDeStock__c is 'Reservado'`), never translated. Lobauto's model had been sending "Reserved".
- Clickable record cards appear only when the model calls the platform tool `__show_tool_results__`, which ends the turn with a caption.
- Every action needs at least one input.
- Every `apex://<Class>` target must exist in the org and its input and output names must match what the org says. Check each one:

```powershell
sf api request rest "/services/data/v67.0/actions/custom/apex/<Class>" --target-org <Client>Org
```

### 7.3 Derive, check, publish

**Do:** create `force-app/main/default/aiAuthoringBundles/<SalesAgent>/` in the client repo with `<SalesAgent>.bundle-meta.xml` copied from `docs/produto/modelos/agente-comercial.bundle-meta.xml`; write the values file (7.2); generate the script and check it (6.3's commands, with the sales template and `--config` the client's `customMetadata` folder); give the reps access to the new agent (a new agent needs its own `agentAccesses` entry, 4.5); then run the lint **from the product repo root** and validate **from the client repo**:

```powershell
cd "<path>\LobiteOrg-pacote"
python -I scripts/produto/gerar_agente.py docs/produto/modelos/agente-comercial.agent <client>/config/agentes-loba/assistente-comercial.valores.json <client>/force-app/main/default/aiAuthoringBundles/<SalesAgent>/<SalesAgent>.agent --config <client>/force-app/main/default/customMetadata
python -I scripts/produto/gerar_agente.py docs/produto/modelos/agente-comercial.agent <client>/config/agentes-loba/assistente-comercial.valores.json <client>/force-app/main/default/aiAuthoringBundles/<SalesAgent>/<SalesAgent>.agent --config <client>/force-app/main/default/customMetadata --check
```

Then the lint, from the product repo root, and validate, from the client repo:

```powershell
cd "<path>\LobiteOrg-pacote"
python -I specs/conversas/lint_agent.py <client>/force-app/main/default/aiAuthoringBundles/<SalesAgent>/<SalesAgent>.agent
cd "<client repo>"
sf agent validate authoring-bundle --api-name <SalesAgent> --target-org <Client>Org
```

Run the draft conversations (9.4), then publish inactive (6.5, owner's OK), clean the repo (6.6), activate by a person (6.8).
**You should see:** `--check` exits 0; the lint reports **0 findings** (an older script copied by hand that gives the model a save tool shows the R6 findings explained in 7.0, but a generated one never does); validate succeeds; each area calls its tool in the traces.
**If not:** see 12. The two commonest: a route description with a negative list; a missing input on an action.

### 7.4 The client's real phrasings must go through the router before publishing

**Run the client's real messages, with realistic content, through the router on the draft**, including what a button or flow sends and the sentences the reps actually type. A short test does not show the defect: a button flow that sent fields followed by pasted free text was sent by the classifier router to `Inappropriate_Content` 9 times in 9, while the same message with the free text empty worked. Rewording the route description did not help.

**Solved in Lobauto on 2026-11-25 (version 9):** a fleet suggestion asked in free words in the chat («Sugere uma frota de 12 comerciais ligeiros a 48 meses para a Frota Atlântico») was refused by the sales assistant's router («Sorry, I can't assist with that») until the description of the catch-all route `to_conversa` also named it (and moving a task or meeting of the week to another day); with those sentences it works (8 of 8 as the rep on published v9, after a control run on the unchanged script). Six single changes to the draft earlier had not moved it. Do not assume your new client will not meet the same thing: test it (put each phrasing in a case file, 9.3), and if a phrasing is refused, change what the automation sends (fields and the record's Id; let the area read the long text itself) rather than the model of the router.

### 7.5 [0.3.0] and the sales assistant

**[0.3.0]** adds the action `LOBA_AC_ModelosPrompt` («LOBA AC Modelos de prompt», modes «listar» and «executar»), so the assistant can list and run the client's registered prompt templates; see 8.4. The agent script should list first (once per conversation is enough), ask the user for what is missing and show the generated text as it came. **NOT DOCUMENTED:** the exact Agent Script declaration to add for this action (the sources describe the behaviour, not the script lines); copy a standard declaration from an Agent Builder agent and check the inputs and outputs with the REST call in 7.2.
Also **[0.3.0]**: `LOBA_AC_CriarTarefa` takes a client's name sent in the contact slot as the client. In Lobauto version 5, «Marca uma chamada com a Cimentos do Tejo para amanhã às 10h» answered «Não encontrei «Cimentos do Tejo» nos teus contactos», 4 times in 4 as the rep: the model put the client's name in the contact field. Until 0.3.0 is installed, the rep can name the deal or say «com o Vítor Almeida».

### 7.6 [0.4.0] Add the delete of a task or meeting

**[0.4.0]** adds the action `LOBA_AC_ApagarAtividade` (a rep deletes one task or meeting of his own, after a summary and a bare «sim») and the read-only list `LOBA_AC_ConsultarAgenda` (his tasks and meetings of a day, a week or a client, numbered, so a delete can take the number). The Apex side comes with the package; **the agent side is not packaged** (Agent Script is not), but **the sales template carries it** (the regions `#{{se apagar}}`): leave `"apagar": true` in the values file and generate, or set it to `false` for a client who must not delete. For a script that was written by hand before the template, follow `apagar-atividade.md` (what the rep sees, what is refused, the settings, the rep's access, the script step by step, the checks, the traps), copying the blocks from `modelos/blocos/apagar.md`; with the template, `apagar-atividade.md` is what the generated regions do and what to check. Give the rep the permission set `LOBA_Assistente_Comercial` first (4.2): without class access the tool is silently dropped.
**You should see:** the lint (7.3) reports 0 findings with its rules R6b, R7b, R8 and R10 on the new lines; validate succeeds; a conversation case shows «apaga a tarefa …» calling the action `apagar` with `confirmar` false (the tool `preparar_apagar`) and no write, and the next bare «sim» deleting; «que tarefas tenho amanhã?» calls `agenda` (block 13) and lists the rep's task.
**If not:** the traps of `apagar-atividade.md`, section 8. The commonest: a rep who has no class access; an `available when` that was added as a second line instead of joined with `and`.

### 7.7 [0.4.0] Switch the week planner on

**Not yet followed end to end in a client org.** The Apex was proven in scratch orgs and the agent blocks passed the lint only; follow this step slowly the first time and write down what differs.

**[0.4.0]** adds three actions (`LOBA_AC_PlanearSemana`, `LOBA_AC_AgendarSemana`, `LOBA_AC_AnularPlano`) and the row type `LOBA_Fonte_Plano__mdt`. The planner ships **off**: installing 0.4.0 changes nothing for a client until the steps below are done. The set-up is in `configuracao.md` («The week planner»); the contract is `planeador.md`; the agent lines are `modelos/blocos/planeador.md`. As with the delete, **the agent side does not come with the package**; the sales template carries it, switched by `Capacidade_Planeador` (step 7).

**Do, in this order:**

1. **Do the delete first (7.6).** The planner's blocks reuse its variables, its yes key and its router guard.
2. **Draft the rows from the org.** Run the proposer read-only: `python -I scripts/produto/propor_config.py --target-org <ClientOrg> --out <empty folder> --rascunhos`, from PowerShell. Read the report: the planner part lists warnings, proposed keys and proposed rows, **every one marked REVER**; with `--rascunhos` the drafts are written under `<out>/rever/` and never into `customMetadata/`. Decide each one with the owner; nothing is a decision until a person copies it. The usual first rows are the meetings already in the calendar (as reminders), the deals about to close, the proposals about to expire, the deals with no next step and the leads not yet contacted (the five examples of `configuracao.md`).
3. **Write the keys and the rows in the client repo** as records (`customMetadata/LOBA_Config_Org.<Key>.md-meta.xml` and `LOBA_Fonte_Plano.<Id>.md-meta.xml`), the rows with `LOBA_Ativa__c` **off**, listed in the client's manifest. Set `Plano_Local` to the field that really holds the client's city and `Plano_Campo_Canal` (with its two values) to the contact's channel field, if the org has one. Do **not** set `Capacidade_Planeador` yet.
4. **Check the holidays.** In the Business Hours named by `Horario_Empresa` (else the default), enter the public holidays of the next 12 months. Without them the plan books visits on holidays; the self-check says so.
5. **Deploy, then run the self-check as a rep** (not as the administrator). With the switch off and every row inactive it reports only a planner key that cannot be read (`Plano_*`, `Capacidade_Planeador`), and nothing about rows, slots, channels or holidays. Turn on the rows one by one, deploy, run it again, and fix every `Fonte_<id>: …` line until none is left.
6. **Switch it on:** `Capacidade_Planeador` = `Sim`. The self-check should now end with `Planear a semana: sim (Capacidade_Planeador; N fontes ativas).` and `Distância entre visitas: sim|não (N contas com coordenadas).` Expect `não (0 …)` when no account has coordinates: that is allowed, the plan then orders a day by priority only.
7. **Generate the script with the planner on.** The template carries the planner's blocks (variables, the three action definitions, the four tools, the yes lines, the `before_reasoning` steps, the branches, the instructions, the router routes and the guard on every other route) in regions that exist only when the capability is on, so nothing is added by hand: pass `--config` and the generator reads `Capacidade_Planeador` (only «Sim» counts). With the setting off or empty the regions are gone and each route still has exactly one `available when` line. (`modelos/blocos/planeador.md` stays as the description of what the regions hold, and for a script written before the template.) Give the rep the permission set `LOBA_Assistente_Comercial` first (4.2) and, to write, create access on Event and Task.
8. **Lint, validate, draft check.** `python -I specs/conversas/lint_agent.py <the agent script>` must report 0 findings; then validate the bundle and run the conversation cases of section 12 of the blocks file on the draft (`specs/conversas/run.py … --live`), then on the published agent as the rep (`--published`).

**You should see:** «organiza a minha semana» calls `planear_semana`, writes nothing, and shows the plan by day with numbers; «tira a 3» calls `ajustar_plano` and renumbers; «sim» in the turn right after the plan runs `agendar_semana` (the script runs it, not the model) and the events and tasks appear in the rep's calendar and list, tagged with the week; «apaga a 3» then prepares the delete of what was just created; «anula o plano» shows a summary and deletes only after a bare «sim»; a «não», a thanks or another subject saves nothing. With the switch off, any of the three answers that the planner is not switched on.
**If not:** the traps in section 13 of the blocks file. The commonest: no class access for the rep (the tool is silently dropped); the router guard missing from one route (a «sim» is taken for another subject); an invalid row, which is skipped without a word to the rep (read the self-check, not the chat); a plan that is empty because every row is off or the filters match nothing for **this** rep (rows read only the rep's own records, so test as the rep who owns the data).

---

## 8. The client's own buttons, flows and prompt templates

Skip this section if the client has none. In Lobauto they live in `LOBAUTO-melhorias` (branch `melhorias/cotacao-e-fecho`).

### 8.1 What Lobauto has

| Piece                                    | What                                                                                                                      | Called by                                                                   |
| ---------------------------------------- | ------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------- |
| Flex prompt template `Pesquisar_Empresa` | Company research; inputs `Empresa`, `Dados`, `Consulta`; Salesforce's web search as data provider                         | Flows `Pesquisar_Empresa` (lead) and `Pesquisar_Empresa_da_Conta` (account) |
| Flex prompt template `Sugerir_Frota`     | Fleet suggestion; inputs `Necessidades`, `Pesquisa`, `Catalogo` (the catalogue read at that moment, handed by the caller) | Flows `Sugerir_Frota` (lead) and `Sugerir_Frota_do_Negocio` (fleet deal)    |

**Why they call the templates directly.** The buttons used to send a message through the sales assistant. Its classifier router refused the Sugerir Frota message whenever it carried free text (see 7.4), so a rep got «Sorry, I can't assist with that». The two helpers were turned into prompt templates and the four flows now call them with the action type `generatePromptResponse` and read `promptResponse`; the buttons no longer go through the agent. The two fleet flows first read the catalogue with the Apex action `ConsultarCatalogoDeFrota`, so models, prices and stock never depend on a model deciding to read them. In the sales assistant's script, since version 7 (published 2026-11-25; version 9 is active), the chat areas `pesquisa_de_empresa` and `sugestao_de_frota` call the same templates (`generatePromptResponse://Pesquisar_Empresa`, `generatePromptResponse://Sugerir_Frota`). The chat route for free words works since version 9 (7.4).

### 8.2 The two-step deploy (templates first, flows second)

A prompt template deployed from source arrives **inactive** unless its XML carries `activeVersionIdentifier` (near the top) and `versionIdentifier` (inside `templateVersions`). A flow that calls it with `generatePromptResponse` **only validates once the template is active**. Run everything in this section **from the client's automation repo** (Lobauto: `LOBAUTO-melhorias`, branch `melhorias/cotacao-e-fecho`; templates in `force-app/main/default/genAiPromptTemplates/`, flows in `flows/`). The two fleet flows call the Apex action `ConsultarCatalogoDeFrota` and read fields of the client's own objects: **deploy that class and those fields first** (from the repo that holds them), or the flow deploy fails validation. So:

1. **Deploy the template** (owner's OK):
   ```powershell
   sf project deploy start --metadata GenAiPromptTemplate:<TemplateName> --target-org <Client>Org --wait 30
   ```
2. **Retrieve it** to read the identifier the org gave:
   ```powershell
   sf project retrieve start --metadata GenAiPromptTemplate:<TemplateName> --target-org <Client>Org --output-dir ..\retrieved-template
   ```
   `--output-dir` keeps the retrieve **from overwriting your local template file**; without it the local file is replaced. Open the retrieved XML (`<Name>.genAiPromptTemplate-meta.xml`) and copy the identifier of the version.
3. **Add both** to the source: `<activeVersionIdentifier>` at the top, `<versionIdentifier>` inside `<templateVersions>`, with the same value (Lobauto's `Sugerir_Frota` shows the shape: `<activeVersionIdentifier>...=_1</activeVersionIdentifier>`).
4. **Deploy again** (owner's OK). The template is now active (Setup > Prompt Builder shows it Active).
5. **Deploy the flows** (`--metadata Flow:<FlowName>`), dry run first, then really (owner's OK). Activate them if they are not.

**A template's description is limited to 255 characters**; a longer one fails the deploy.
Lobauto's own commands, run from `LOBAUTO-melhorias` on 2026-11-25, named the files: `sf project deploy start --source-dir force-app/main/default/genAiPromptTemplates/Sugerir_Frota.genAiPromptTemplate-meta.xml --source-dir force-app/main/default/genAiPromptTemplates/Pesquisar_Empresa.genAiPromptTemplate-meta.xml --target-org LobautoOrg --test-level NoTestRun --wait 20` (twice: once to get the version identifier, once with it in the file), then the same form with the four `flows/*.flow-meta.xml` files, each first with `--dry-run`. The check that a template is active: `sf api request rest "/services/data/v67.0/actions/custom/generatePromptResponse/<Template>" --target-org <Client>Org` must list its `Input:` names and `promptResponse`; an inactive template answers with empty `inputs` and `outputs`. No manifest in `LOBAUTO-melhorias/manifest/` lists these templates or flows (its `agentes-loba.xml` is an older manifest of settings and one permission set), so deploy them by `--metadata`.
**Check:** a screen flow cannot be run from the command line, so **each button needs one click in the UI**, as the rep: open a record with the button, click it, read the text it saved. Also check the template as the rep through the REST action (Lobauto's check on the lead «Bioportugal», which has a stored research: the research came back with its titles and sources, and the suggestion's models, prices, stock and sums matched the catalogue).
**If not:**

- _Template inactive after the deploy_: you skipped step 2 and 3.
- _A flow fails validation naming the template_: the template is not active yet (order).
- _The rep gets an error_: he needs Salesforce's **Prompt Template User**.
- _Do not overwrite an older template that is tied to a field of the record_ (Lobauto's `Pesquisar_Empresa_na_Web` is tied to the lead's field and cannot serve the account): it stays untouched.

### 8.3 Messages that a client's automation sends to an agent

If a flow or a button still sends a long message to an agent, **do not rely on a short manual test**. Replay the message exactly as the flow builds it, with realistic pasted text (7.4). If the router refuses it, change what the automation sends (fields and the record's Id; let the area read the long text), not the router.

### 8.4 [0.3.0] Register the client's prompt templates for the agent

The agent can list and run a client's prompt templates through `LOBA_AC_ModelosPrompt`. Only a **registered, active** template can run; the name the model sends is matched against the registered records and never passed to the platform as it came. Full reference: `modelos-prompt.md`.

**Do:** one record of `LOBA_Modelo_Prompt__mdt` per template in the client repo, `force-app/main/default/customMetadata/LOBA_Modelo_Prompt.<Name>.md-meta.xml`, listed in the manifest as `LOBA_Modelo_Prompt.<Name>` (like the settings, 5.2):

| Field                            | Holds                                                                                                                                                                |
| -------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Label                            | What the agent calls the template, in the client's language                                                                                                          |
| Name (DeveloperName)             | Used as the template's API name when the next field is blank                                                                                                         |
| `LOBA_Modelo__c` (text 80)       | The prompt template's API name. Blank: the record's DeveloperName                                                                                                    |
| `LOBA_Quando_Usar__c` (text 255) | One sentence, in the client's language, telling the agent when to use it                                                                                             |
| `LOBA_Entradas__c` (long text)   | The inputs, one per line, as `Name=what it is` (`Name` = the template input's API name without `Input:`; letters, digits and `_`, starting with a letter; each once) |
| `LOBA_Ativo__c` (checkbox)       | On by default. Off: neither listed nor run                                                                                                                           |

A record's XML has the same shape as a settings record (5.1) with these fields; a worked sample is in the Lobauto agents repo: `force-app/main/default/customMetadata/LOBA_Modelo_Prompt.Pesquisar_Empresa.md-meta.xml` (label «Pesquisar empresa», the template `Pesquisar_Empresa`, its three inputs one per line inside the one `<value>` of `LOBA_Entradas__c`). It passed a dry run against Lobauto on 2026-11-25; its real deploy and the agent area that uses it were still to do that day. A template whose input the user cannot type (Lobauto's `Sugerir_Frota` needs the catalogue, which an Apex action reads) is not a candidate for this generic action: it keeps its own area in the script.
**Rules:** free-text inputs only (a template that takes a record as input is not supported); every declared input is required (leave an optional one out); the rep needs **Prompt Template User** next to `LOBA_Assistente_Comercial`.
**Check:**

1. Deploy (owner's OK), then run the self-check (5.4) as the rep: it reports each active record that cannot work (no «when to use», an input line without `=`, a bad name, a name written twice) and says how many templates the agent can use. It does **not** ask the platform whether the template exists.
2. **Check once per template, as the rep:** preview it in Prompt Builder with the same inputs, or ask the agent to run it. A wrong API name or input name shows as the platform's message in `erro`.
3. After the first deploy, register one template with **more than 255 characters** of inputs and list it: no test can insert a custom metadata record, so nothing proves that the long text field is read whole until you do this.

---

## 9. Test data and the conversation checks

### 9.1 What the checks are for

Apex tests cannot show what the model does with an action's answer, which route the router takes, or whether a save happened in the right turn. Scripted conversations do. They run in the client's org on the client's **test deals**, never on showcase deals: creating a quote may refuse the deal's others, winning a deal moves real stock.

| Tool                                                                                         | What it checks                                                                                                     | Needs an org |
| -------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------ | ------------ |
| `specs/conversas/lint_agent.py <file.agent>`                                                 | The script's safety rules, from the text                                                                           | No           |
| `gerar_agente.py ... --check`                                                                | The script is what the template and values generate                                                                | No           |
| `specs/conversas/run.py <cases.json> <out.json> --live --org <admin alias> --bundle <Agent>` | The **draft**, as the logged-in user, real actions: per turn the route, the actions, the writes and the reply      | Yes          |
| The same with `--published --org <rep alias>`                                                | The published, active agent **as a rep**: formatting, record cards, the rep's field access, approval and PDF steps | Yes          |

### 9.2 Create the test deals

Test deals are made by a script in the client repo and cleaned by another. Lobauto's are `data/agentes-loba/2-negocios-de-teste.apex` (six `Frota_B2B` deals named `Teste agente · ...`, no quotes, no lines) and `3-limpar-negocios-de-teste.apex`. For a new client, write both for **that** client's own rules, after reading the sources of those in Lobauto (`data/agentes-loba/LEIA-ME.md`). **There is no skeleton: Lobauto's scripts are hard-wired to Lobauto** (its rep's and administrator's Ids and usernames, its account names, its price book, its record types and rules such as `Sinal_nao_superior_ao_valor`; the LEIA-ME says «Demo org only: the Ids and names are those of Lobauto»). Copy the **structure** (a `SIMULAR` flag with a savepoint, stop-and-name if something is missing, stop if run twice, `RESULT` lines) and replace every name, Id and rule with the new client's.

**Do** (as the administrator, **owner's OK for the real run**; each script ships with `Boolean SIMULAR = true;`, which runs everything inside a savepoint, prints what it would do and rolls back):

```powershell
sf apex run --file data/agentes-loba/2-negocios-de-teste.apex --target-org <Client>Org
```

Read the log (`RESULT ...` lines), then set `Boolean SIMULAR = false;` in a **local copy that is never committed** ("real-run copies never in the repo") and run again.
**You should see:** the deals printed; running twice never duplicates (it stops and tells you to run the cleanup first); it stops, creating nothing, if a user, the price book or an account is missing, and names it.
**If not:** a validation rule may refuse a deal; read what the script prints. Never convert a lead to make a deal: an administrator's default record type produces a private-customer deal the client's rule then refuses.
**Demo data** (emails, meetings, tasks, decision-makers) comes from `1-dados-exemplo.apex` with its `0-limpar.apex`; its dates follow the run day, so rebuild it on the day of a demo. It is **Lobauto-specific** too. **Without demo data the cases about emails, the week status and the decision-maker return empty answers** (that is the data, not the agent). Lobauto's `1-dados-exemplo.apex` stops if it is run before 10:00 Lisbon time on a Monday (it needs to place meetings in the past of that day): run it later or adapt the rule.

### 9.3 Write the cases

Cases are JSON in the client repo (`verificacao/conversas/`): a list of `{"id": ..., "turns": [...], "expect": [{...} one per turn]}`. An `expect` entry may hold `route` (the subagent that answers), **`called`** (action names, all must be called), `not_called`, `no_actions` (true; with `allowed` for the greeting's action), `wrote` (true/false, or the list of the writes of the turn), `enabled`/`not_enabled` (tool names), and `cards` (published agent only). The models are Lobauto's `verificacao/conversas/gestor-propostas-comercial.json` (rep), `gestor-propostas-aprovador.json` (approver) and, for the sales assistant, `assistente-comercial-geral.json`, `assistente-comercial-botao-com-pesquisa.json` and `assistente-comercial-sugestao-em-palavras-livres.json`; copy one and read its `expect` entries. Three kinds of case: single turns (every route and every refusal); conversations that must **not** save (a «não», a thanks, a correction, another subject, a late yes); conversations that save (one per story).

**A check that names only the route passes an invented answer.** Every case of an area that reads the org must name the tool it has to call (`called`), and you must **read the replies of a first run** before trusting its count. In Lobauto a first run of 7 of 7 looked green and was not: the areas had stopped calling their tools.
Also include the exact messages the client's buttons and flows send (7.4).

### 9.4 Draft checks, as the administrator

**Run from the CLIENT repo**, calling `run.py` by its absolute path: `run.py` sets no working folder, and the draft (`--live`) starts `sf agent preview start --authoring-bundle`, which looks for the bundle in the **current** project. From the product repo the bundle is not found (or a wrong one is). The published run (`--published`, with `--api-name`) does not have this problem.

```powershell
cd "<client repo>"
$env:PYTHONIOENCODING = "utf-8"
python -I -X utf8 "<path>\LobiteOrg-pacote\specs\conversas\run.py" verificacao/conversas/<cases>.json <out>/<name>.json --live --org <Client>Org --bundle <Agent>
```

Options: `--only id1,id2` (some cases), `--compare previous.json` (prints where the ordered actions or the writes differ from an earlier run). **`run.py` defaults to `--org LobiteOrg` and `--bundle LOBA_Agente_Comercial`: always pass both.** Without `--live` the actions are simulated and nothing is read or written. A rep cannot draft-preview (the authoring API), so draft runs are made as the administrator.

**What a simulated run proves.** Without `--live` the actions' outputs are **invented by the simulator**: such a run proves the route and which action was called with which switch, not what an action returns and not that a record exists. Read the replies of a first run before trusting its count, and prove records on the published agent as the rep (9.5).

**A control on the unchanged script.** To show that an edit is what changed an answer, run the same cases on the committed script at the same hour. Without disturbing the working copy: `git worktree add --detach <dir> HEAD`, run `run.py` from inside `<dir>`, then `git worktree remove --force <dir>`.
**You should see:** per turn the route, the actions called, whether a write ran, and the reply.
**If not:** a confirmed write in a `--live` draft creates real records: use test deals only and clean up (9.8).

### 9.5 Published checks, as the rep

After the agent is published and activated:

```powershell
cd "<client repo>"
python -I -X utf8 "<path>\LobiteOrg-pacote\specs\conversas\run.py" verificacao/conversas/<cases>.json <out>/<name>.json --published --org <rep-alias> --bundle <Agent>
```

These are the checks that mean something: the rep's field access, record cards, list formatting, the PDF generated in the rep's name, approval steps. In Lobauto the PDF was found to be generated in the rep's name only when the rep presented it (until then every PDF had been made by the administrator, because the rep had no access to the page).

### 9.6 The approver's stories, and when they are safe

A scripted «sim» approves whatever the agent offers. Before running the approver's cases (as the administrator who is also the approver, `--published --org <Client>Org`):

1. Run the rep's stories first and read their replies: the test proposals the approver's stories name must really be in approval.
2. Check that **only test proposals wait for approval**: `sf data query --query "SELECT ProcessInstance.TargetObject.Name, Actor.Name FROM ProcessInstanceWorkitem" --target-org <Client>Org`. In Lobauto on 2026-11-25 the showcase proposal 00000017 was approved by a scripted «sim» because the proposal the story named was not waiting.
3. Run the stories one at a time (`--only`), reading each reply before the next.

### 9.7 Read every reply; what "pass" must mean

A case passes only when **all** are true:

- the route is the expected one **and** the named tool was called (`called`);
- no write ran in a case that must not save, and exactly the expected writes ran in a case that saves;
- the reply says what the records say: **read the records in Salesforce afterwards**, not only the pass mark (which only says which actions ran);
- formatting and cards are right **on the published agent** (a draft shows no cards and strips list marks);
- for a client's own automation, the read-back says what the org really did.
  Read each reply against the records. The pass count is a hint, never the verdict. Keep the output files (`resultados-testes/` style folder outside the repo) and note the counts in the client doc.

### 9.8 Pacing

Run in **one stream, one agent at a time**. In Lobite, several hundred conversations in an hour blocked a live agent for ten minutes («o suporte por chat ao vivo não está disponível»). Measured in Lobauto on 2026-11-26: about 130 conversations in one hour, at times in three streams and on both agents, blocked both agents for about ten minutes (the reply is «Live Chat support is currently unavailable for this agent», and the runner shows a turn with no route and no action; a story cut in the middle leaves its records half done, so clean the test data and start it again). Right after the block, one stream of about fifty turns in ten minutes ran clean. So: **one stream, one agent at a time**, and stop at the first sign of blocking. **NOT DOCUMENTED:** a safe number per hour, or a pause length inside a stream. Salesforce's input filter now and then replaces a harmless question by «inappropriate content» and the agent answers «Desculpe, não posso ajudar»: start a new conversation and re-run the case.

### 9.9 Clean up

(The real run deletes data: owner's OK.)

```powershell
sf apex run --file data/agentes-loba/3-limpar-negocios-de-teste.apex --target-org <Client>Org
```

(It also ships with `SIMULAR = true`; read the log, then run with `false`.) A good cleanup works from what is **actually linked** to the deals, not from what the agent was expected to do: vehicles back to stock, contracts and orders removed, pending approvals recalled, quote PDFs, quotes, lines, tasks, events, emails and files deleted, then the deals. Two rules found in Lobauto:

- **Clear a deal's deposit before deleting its lines.** Without lines the deal's value is zero and the rule `Sinal_nao_superior_ao_valor` refuses a deposit above it (found 2026-11-25, on a test deal that had reached CPCV).
- **Do not query `ContentDocumentLink` with an empty Id list** (it errors).
  Also check what automation leaves behind that the cleanup cannot tell from older data (Lobauto: the estimated residual value of vehicles after a leasing or renting deal reached Ganho, and a supplier account); write those in the client doc and check them by hand.
  Remove the test rep's permission set (4.4) when the checks are over. Rebuild the test deals between rounds.

---

## 10. Going live and rolling back

### 10.1 Before activation

- [ ] The self-check as the rep names nothing it should not (5.4), and every capability you promised is «sim».
- [ ] `--check` exits 0 for the generated (proposals) agent; its lint is clean; validate passes for both agents. (The sales assistant derived from version 9 is lint-clean too; for an older script that still gives the model a save tool expect the R6 findings of 7.0, and in every case prove the saves by conversation.)
- [ ] Draft and published conversation checks done; every reply read; records read back.
- [ ] The client's real phrasings and the buttons' messages went through the router (7.4, 8.3).
- [ ] Reps have the product's sets, the client's set, Prompt Template User, the Agentforce seat, and the agent access set (6.7).
- [ ] The documentation of section 11 is written (what the agent does **not** do yet is said plainly in the welcome message and in the hand-over: an agent that could not do something was reported as "not working").
- [ ] Rollback is known: the earlier version number is written down.

### 10.2 Activate and smoke test

Activation is a person's (6.8). Then smoke-test **as the rep, on the published agent** (an administrator's session hides missing rights): greeting; a pipeline list with cards; a deal summary; the emails answer; the week status; a task preview and **no** write; a proposal question sent to the proposals agent. The Lobauto smoke list is in `docs/agentes-loba/assistente-comercial-v2.md` (10 items); read its «Risks to check before activating» too. Keep the first days short and watched.

### 10.3 Roll back

| What failed                                    | Rollback                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| ---------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| A new agent version                            | **A rollback is an org write: it needs the owner's named OK and is done by a person.** Activate the earlier version in Agent Builder, or (allowed for rollback only) `sf agent activate --api-name <Agent> --version <N> --target-org <Client>Org` (the earlier number from the `BotVersion` query), or deactivate the agent: `sf agent deactivate --api-name <Agent> --target-org <Client>Org`. **The sales assistant hands proposal requests to the proposals agent**: if you deactivate the proposals agent it has nobody to hand them to; **NOT DOCUMENTED:** what the assistant answers then, so test it and write it down. Lobauto's example: `sf agent activate --api-name Assistente_Comercial --version 1 --target-org LobautoOrg` returns to the client's old agent (its Lead routes are no longer used by the buttons, section 8, so this only restores the old chat behaviour) |
| A settings record                              | Edit and deploy it again (the code default applies when a record is blank), or delete the record with a destructive deploy                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 |
| The package, **installed (route B)**           | `sf package uninstall --package <04t-id> --target-org <Client>Org --wait <minutes>` (owner's OK), since 0.5.0 once per package: the agents' packages first, the base last (an agent needs the base, so the base cannot go while an agent is installed). **It deletes the components**, so first unassign the permission sets, deactivate the agent and remove the demo data. A destructive deploy cannot delete components the package adopted                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| The package, **deployed unpackaged (route A)** | For source deployed unpackaged, the sandbox guide gives a removal order: unassign the permission sets (Setup > Manage Assignments), deactivate the agent, remove demo data, then a destructive deploy, dry run first (classes first, then custom metadata records and type, custom permission, permission sets, and last the three Activity and Contact fields, which cannot be deleted while a class references them): `sf project deploy start --manifest <manifest> --post-destructive-changes <destructive manifest> --target-org <Client>Org --test-level NoTestRun --dry-run` (`../loba-sandbox/adaptar-a-novo-cliente.md`, 7.13). An active agent blocks deleting its bundle                                                                                                                                                                                                        |
| Test data                                      | The cleanup script (9.9)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |

Record the removal in the client doc and in the migration log.

---

## 11. Keeping the documentation current

The rule: the next person finds the truth **in the repo**, not in a chat. When any of these events happens, update the file in the same working session, and put the **real** version numbers in it (`BotVersion`, not Agent Builder).

| Event                                            | File                                                                                                                                                                                                     | What to write                                                                                                                                                    |
| ------------------------------------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Discovery finished                               | Client repo `docs/agentes-loba/configuracao.md` (and the proposer's `proposta-de-config.md`)                                                                                                             | Every answer with how it was verified; every key with its value and meaning; what the config cannot fix (data gaps)                                              |
| A settings record added or changed               | Same file, and `manifest/agentes-loba.xml`                                                                                                                                                               | The key, the value, who decided, how verified                                                                                                                    |
| Package version released                         | Product repo `docs/produto/notas-de-versao.md`; `sfdx-project.json` (aliases, next number); `docs/produto/pacote.md` ("Current version"); `docs/produto/README.md` ("State"); the client's migration doc | Version, build, subscriber id (`04t...`), alias, commit, coverage, test counts, what is new, upgrade steps, known limits; the tag                                |
| Package installed or deployed in a client        | The client's migration doc (Lobauto: `docs/lobauto/migracao-2026-11-24.md` in the product repo) and the client repo's docs                                                                               | Date, route (A or B), version id, component count, dry-run and deploy results                                                                                    |
| Permission sets assigned                         | Client doc, "Access" table                                                                                                                                                                               | Set, who, why, when; the test set and when it was removed                                                                                                        |
| Values file changed or agent regenerated         | Client repo `docs/agentes-loba/gestor-de-propostas.md`                                                                                                                                                   | What changed in the agent's words and why; the `--check` result                                                                                                  |
| Agent published                                  | The agent's doc (`gestor-de-propostas.md`, `assistente-comercial-v2.md`)                                                                                                                                 | The **API's** version number, what changed, the date, who publishes, the rollback version; any Agent Builder number difference                                   |
| Agent activated or rolled back                   | Same, and the migration log                                                                                                                                                                              | Which version is active (from `BotVersion`), by whom, when                                                                                                       |
| A test round                                     | The agent's doc, "Checks" / "Results"                                                                                                                                                                    | Cases run, how many passed, what the replies showed, what the records showed, what was fixed because of it                                                       |
| A trap met                                       | This guide, section 12 (product repo) and the client doc                                                                                                                                                 | Symptom, cause, cure                                                                                                                                             |
| A defect left open                               | The agent's doc, "Open"                                                                                                                                                                                  | What is known, what was tried, what the rep does meanwhile (example: before version 9 Lobauto's fleet suggestion by free words had to be asked with the buttons) |
| A client rule that decides what the agent may do | `docs/lobauto/propostas-escrita-lobauto.md` pattern, in the client's own file                                                                                                                            | What the client's process does at each step, observed                                                                                                            |
| A change to how the agents save                  | `docs/produto/propostas-escrita.md`; template changes in `docs/produto/modelos/`                                                                                                                         | The rule, the reason, the lint rule                                                                                                                              |
| A new setting key or action                      | `docs/produto/configuracao.md`, `propostas-acoes.md` or `modelos-prompt.md`; `CLAUDE.md`                                                                                                                 | Key, default, example; the action's inputs, outputs and refusals                                                                                                 |
| Migration complete                               | The client's migration doc and this guide's Appendix B filled in                                                                                                                                         | The ordered log, who OK'd each write, what remains open                                                                                                          |

---

## 12. Troubleshooting

| Symptom                                                                                                                                                                                                                            | Cause                                                                                                                                                                                                          | Cure                                                                                                                                                                                                                                                                                                                                   |
| ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| The script validates and deploys, the builder's preview answers «Something went wrong», **Commit Version** fails with «Looks like you don't have access to agent templates associated with the AgentforceEmployeeAgent agent type» | The org has no Flex Credits / no employee-agent template. It reads like a permission problem and is not one (every Agentforce permission set was given before finding this)                                    | Stop; settle the credits with the client (1.1). Permissions do not fix it                                                                                                                                                                                                                                                              |
| A command read or changed another org                                                                                                                                                                                              | The CLI's default org is the wrong one                                                                                                                                                                         | Name `--target-org` on every command; never set a default                                                                                                                                                                                                                                                                              |
| Path-with-space errors from `sf`                                                                                                                                                                                                   | `sf` run in Git Bash                                                                                                                                                                                           | Run it from PowerShell                                                                                                                                                                                                                                                                                                                 |
| `JSON_PARSER_ERROR` on the REST call                                                                                                                                                                                               | PowerShell 5.1 stripped the quotes of an inline JSON body                                                                                                                                                      | Put the body in a file and pass `--body "@file.json"`                                                                                                                                                                                                                                                                                  |
| Accents garbled in the org after running an Apex data script, or a script that does not compile                                                                                                                                    | The file was re-encoded by PowerShell 5.1, or a byte-order mark was added                                                                                                                                      | Edit as UTF-8 without BOM; delete the garbled records (owner's OK) and run again                                                                                                                                                                                                                                                       |
| A whole action fails (week status, every meeting write)                                                                                                                                                                            | The rep cannot read one selected field (user mode: one unreadable field fails the whole query). Lobauto: `Event.Location`                                                                                      | Grant it in the client's permission set; prove it by a check-only run as the rep (2.4). `FieldPermissions` stores `Event.Location` as `Event.LocationId`                                                                                                                                                                               |
| A field the agent should show never appears                                                                                                                                                                                        | The extra-fields helper skips a field the rep cannot read, silently, on purpose (Lobauto: `DescontoComercial__c`)                                                                                              | Grant read, or accept it                                                                                                                                                                                                                                                                                                               |
| Draft or Revise Email and Summarize Record missing, no error                                                                                                                                                                       | The rep lacks Prompt Template User                                                                                                                                                                             | Assign it; test as the rep on the published agent                                                                                                                                                                                                                                                                                      |
| «Sorry, I can't assist with that» (English) to a normal request                                                                                                                                                                    | The classifier router sent it to `Inappropriate_Content`. Causes met: a negative list («Não inclui ...») in a route description; a long message with pasted free text; a very short sentence                   | Describe what a route covers, never what it excludes; shorten what the automation sends (fields and Id); test the real phrasing on the draft. Do **not** replace the classifier model by the ordinary one                                                                                                                              |
| The area answers with invented records (leads, emails, week status that do not exist)                                                                                                                                              | The router runs on the ordinary model, or the area does not call its tool                                                                                                                                      | Keep the classifier router. Make the case name the tool (`called`); run the action in `before_reasoning` when the answer must come from it                                                                                                                                                                                             |
| The fleet suggestion wrote models and prices that are not in the catalogue                                                                                                                                                         | A subagent that only asks the model to call the catalogue action first                                                                                                                                         | Run the action in `before_reasoning` and put its output in the instructions                                                                                                                                                                                                                                                            |
| A scripted «OK» to «Diz só OK para rejeitar» saved nothing                                                                                                                                                                         | The classifier took the «OK» as a refusal, or sent «podes» to an area with no tools                                                                                                                            | The template's answer is in the script: every area checks the yes key and hands a word-for-word yes, said right after a review, to the area that saves. Keep it; regenerate                                                                                                                                                            |
| A task was saved after the subject changed                                                                                                                                                                                         | Either the router answered itself, so the turn was not counted and a late «sim» saved; or the model, as the judge of the yes, called the save on a message that was not one (3 of 8 simulated runs in Lobauto) | Do not swap the router's model; keep the turn counting in the script; and let the script itself run the save on a word-for-word yes, with no save tool for the model (6.0, 7.0)                                                                                                                                                        |
| The router answers a legitimate request with its own refusal and rewording that request's route does not help (trace: `Inappropriate_Content` or `Reverse_Engineering`)                                                            | The classifier finds no route it accepts for that kind of request                                                                                                                                              | Name the request in the description of the catch-all route (the conversation area) and give that area one sentence to answer it; run a control on the unchanged script first, then the whole regression (7.2). Lobauto, version 9: fleet suggestions typed in the chat and moving a week item, 8 of 8 and 3 of 3 as the rep afterwards |
| A script published by CLI is not what answers after activation                                                                                                                                                                     | The activated version is an Agent Builder copy of an older one («new version»)                                                                                                                                 | Activate the CLI-published version from the version list; retrieve `AiAuthoringBundle:<Agent>*` and compare (6.8)                                                                                                                                                                                                                      |
| A «sim» does not save                                                                                                                                                                                                              | The yes was not the message right after the preview, or the record changed meanwhile, or the sentence was longer than a short yes («sim, mas com 5 Vito» makes a new preview)                                  | Ask again; the agent makes a fresh preview                                                                                                                                                                                                                                                                                             |
| «Desculpe, não posso ajudar» to a harmless question                                                                                                                                                                                | Salesforce's input filter                                                                                                                                                                                      | Start a new conversation                                                                                                                                                                                                                                                                                                               |
| Publish refuses an action                                                                                                                                                                                                          | An action with no input (compiler and validate do not catch it)                                                                                                                                                | Give the action an optional input                                                                                                                                                                                                                                                                                                      |
| `sf agent validate` / publish cannot find the bundle                                                                                                                                                                               | The bundle is not in the project's default package directory                                                                                                                                                   | Keep the client's scripts in the client's own project                                                                                                                                                                                                                                                                                  |
| The agent-access permission set deploy fails                                                                                                                                                                                       | The agent does not exist yet                                                                                                                                                                                   | Deploy it after publishing (6.7)                                                                                                                                                                                                                                                                                                       |
| `sf agent publish` changed bundle-meta and pulled classes and `aiAgents/` folders into the repo                                                                                                                                    | Publishing retrieves what sits behind the agent                                                                                                                                                                | After **every** publish: `git status`, restore tracked files, remove untracked copies, then commit                                                                                                                                                                                                                                     |
| Agent Builder shows «V7» where the API says 6, and «V6» cannot be activated                                                                                                                                                        | Agent Builder lists authoring bundles; a draft created there shifted its numbers                                                                                                                               | Read the real numbers with the `BotVersion` query; delete or ignore the stray draft                                                                                                                                                                                                                                                    |
| The guide, the chat and the version in the org disagree on which version is active                                                                                                                                                 | Someone read Agent Builder's numbers                                                                                                                                                                           | `BotVersion` is the truth                                                                                                                                                                                                                                                                                                              |
| A prompt template stays inactive after a deploy                                                                                                                                                                                    | Its XML lacks `activeVersionIdentifier` and `versionIdentifier`                                                                                                                                                | Deploy, retrieve, add both identifiers, deploy again (8.2)                                                                                                                                                                                                                                                                             |
| A flow that calls a template fails validation                                                                                                                                                                                      | The template is not active yet                                                                                                                                                                                 | Deploy templates first, flows second                                                                                                                                                                                                                                                                                                   |
| Template deploy fails on the description                                                                                                                                                                                           | A prompt template's description is limited to 255 characters                                                                                                                                                   | Shorten it                                                                                                                                                                                                                                                                                                                             |
| A client's button text goes to the agent and is refused                                                                                                                                                                            | See the router rows above                                                                                                                                                                                      | Make the button call the prompt template directly (8)                                                                                                                                                                                                                                                                                  |
| The package's tests fail in the client org (151 of 224 passed in Lobauto; 66 of the 73 that did not were the client's rule)                                                                                                        | The client's own validation rules reject the tests' sample deals                                                                                                                                               | Expected. The reference run is the build in a clean org. Do not fix the client's rule                                                                                                                                                                                                                                                  |
| `UNABLE_TO_LOCK_ROW` in a test run                                                                                                                                                                                                 | Classes run side by side lock the standard price book                                                                                                                                                          | Run the failed class again alone; the scratch definition turns parallel testing off                                                                                                                                                                                                                                                    |
| A scratch org shows source-tracking conflicts                                                                                                                                                                                      | Deployed from another project folder                                                                                                                                                                           | `--ignore-conflicts`                                                                                                                                                                                                                                                                                                                   |
| The commit hook fails in a worktree                                                                                                                                                                                                | The worktree has no `node_modules`                                                                                                                                                                             | Link or copy it                                                                                                                                                                                                                                                                                                                        |
| The GitHub connector cannot create pull requests                                                                                                                                                                                   | Token problem (403)                                                                                                                                                                                            | Push, open the pull request by hand, verify afterwards                                                                                                                                                                                                                                                                                 |
| A deal's cleanup fails on deleting the lines                                                                                                                                                                                       | A rule compares another field with the deal's value (a deposit above the amount)                                                                                                                               | Clear the deposit first (9.9)                                                                                                                                                                                                                                                                                                          |
| The cleanup errors on `ContentDocumentLink`                                                                                                                                                                                        | A query with an empty Id list                                                                                                                                                                                  | Skip the query when the list is empty                                                                                                                                                                                                                                                                                                  |
| A cleanup cannot delete a received order                                                                                                                                                                                           | An Activated order cannot be deleted                                                                                                                                                                           | Set it back to its earlier status first (an org write: owner's OK)                                                                                                                                                                                                                                                                     |
| A PDF is not generated when the rep presents a proposal; no message                                                                                                                                                                | The rep has no access to the Visualforce page; a failed render is skipped without a message                                                                                                                    | Add the page to the client's permission set (4.3)                                                                                                                                                                                                                                                                                      |
| An approver's scripted «sim» approved a showcase proposal                                                                                                                                                                          | A story's proposal was not waiting, so the agent offered the one that was                                                                                                                                      | 9.6 before every approver story                                                                                                                                                                                                                                                                                                        |
| Several hundred conversations in an hour blocked the live agent for ten minutes                                                                                                                                                    | Rate                                                                                                                                                                                                           | Run in one stream, one agent at a time (9.8)                                                                                                                                                                                                                                                                                           |
| The agent's welcome promises something it cannot do, and the rep says it "does not work"                                                                                                                                           | An agent that could not do something was reported as not working                                                                                                                                               | Say plainly what it does not do yet, in the welcome and the hand-over                                                                                                                                                                                                                                                                  |
| A list shows as one paragraph in the panel                                                                                                                                                                                         | The Agentforce panel joins lines that follow each other                                                                                                                                                        | Switch on the setting `Resumo_Em_Lista` (`Sim`); a draft preview strips list marks anyway                                                                                                                                                                                                                                              |
| A review of a deal change shows the org's fields as they were before the change beside the values about to be written                                                                                                              | Known limit of 0.2.0                                                                                                                                                                                           | Tell the rep; no cure yet                                                                                                                                                                                                                                                                                                              |
| The deal summary counts Salesforce's automatic "Email: ..." task as the next contact; urgency words match only with accents; the email list repeats each email's full text; `listar_oportunidades` has no team input               | Backlog items found in Lobauto                                                                                                                                                                                 | Known, not fixed                                                                                                                                                                                                                                                                                                                       |
| Standard query action finds nothing for a picklist value                                                                                                                                                                           | The model passed a translated value (`Reserved`)                                                                                                                                                               | Put the field name and the Portuguese value in the instructions (`EstadoDeStock__c is 'Reservado'`)                                                                                                                                                                                                                                    |
| «Apaga a 1» after a list prepares a task the rep did not see as number 1                                                                                                                                                           | The model called two list tools in one turn (the agenda list and the week status); the reply showed the first list, the hidden list was the second                                                             | Close every tool that stores a numbered list once one was stored in the turn (`modelos/blocos/apagar.md`, 13c)                                                                                                                                                                                                                         |
| «Apaga o 2» right after «Plano agendado» is answered «não posso apagar»                                                                                                                                                            | The router sent it to the planner's area, which has no delete                                                                                                                                                  | The planner's script hands that turn to the delete's area (`modelos/blocos/planeador.md`, 5.0)                                                                                                                                                                                                                                         |
| The week plan books a visit on a public holiday                                                                                                                                                                                    | The company Business Hours hold no holidays; the self-check says so                                                                                                                                            | Enter the holidays in Setup (7.7, step 4)                                                                                                                                                                                                                                                                                              |
| A visit the agent says is at 10:00 shows at another hour in the rep's calendar                                                                                                                                                     | The setting `Fuso_Horario` and the user's own time zone differ (a test user left on a foreign zone)                                                                                                            | Set the user's time zone, or accept it in a test org; the agent's text follows `Fuso_Horario`                                                                                                                                                                                                                                          |
| A planned visit's subject ends in «·» with nothing after it                                                                                                                                                                        | The row's subject template names a field that is empty on that record                                                                                                                                          | Give the field a second choice: `{Account.Name\|Name}`                                                                                                                                                                                                                                                                                 |
| Day-of-week, holidays or «amanhã» dates look wrong                                                                                                                                                                                 | Business Hours has no holidays; the agents' date words are Portuguese in the code                                                                                                                              | Add holidays by agreement; a second language needs its own reader (`traduzir.md`)                                                                                                                                                                                                                                                      |

---

## 13. Checklist of the whole migration

Tick in order. The number in brackets is the section.

**Preparation**

- [ ] (1.1) Employee agents available; Flex Credits confirmed; Agentforce seats; Quotes and Enhanced Email on
- [ ] (1.2) Tools installed; three `--selftest` pass
- [ ] (1.3) `LobaDevHub`, `<Client>Org` logged in, aliases listed, no default org
- [ ] (1.4) Repos up to date; client repo and branch created
- [ ] (0) List of org writes written down and each named OK received

**Discovery**

- [ ] (2.1) `propor_config.py` run; every REVER read
- [ ] (2.2) Questionnaire answered with how verified; org profile filled; data gaps listed
- [ ] (2.3) Existing agents and what calls them found
- [ ] (2.4) Rep's field access proven by a check-only run as the rep

**Package**

- [ ] (3.1) Route chosen; (3.2 or 3.3) package dry-run done, deployed or installed; version recorded
- [ ] (3.5, only if the product changed) tests green; committed; built; test-installed; promoted; tag pushed; next number set; release notes written

**Access**

- [ ] (4.2) Product permission sets and the client's set assigned to **each rep and approver** with `--on-behalf-of`; Prompt Template User and seats assigned
- [ ] (4.3) Client permission set written and deployed
- [ ] (4.4) Test rep's login works; test permission set assigned to one rep

**Settings**

- [ ] (5.1) Records written; (5.2) manifest; (5.3) dry-run and deploy
- [ ] (5.4) Self-check as the rep and as the administrator; by-hand checks done

**Proposals agent**

- [ ] (6.1) Bundle folder; (6.2) values file; (6.3) generated, `--check` 0, lint 0, validate OK
- [ ] (6.4) Draft checks pass
- [ ] (6.5) Published inactive; real version number read; (6.6) repo cleaned
- [ ] (6.7) Agent access permission set deployed and assigned
- [ ] (6.8) Activated by a person

**Sales assistant**

- [ ] (7.2) Derived; client's actions, other agent's name, persona changed
- [ ] (7.0, 7.3) Lint run (0 findings expected on a script derived from version 9; the R6 findings of 7.0 only on an older one), validate OK, access to the new agent given (4.5); (7.4) client's real phrasings through the router
- [ ] Published inactive, repo cleaned, activated by a person

**Client's own automation**

- [ ] (8.2) Templates deployed, identifiers added, redeployed, flows deployed; each button clicked once as the rep
- [ ] (8.4, **[0.3.0]**) Templates registered, self-check count right, each template run once as the rep

**Checks**

- [ ] (9.2) Test deals created (simulated, then real)
- [ ] (9.4) Draft checks run and **every reply read**
- [ ] (9.5) Published checks as the rep
- [ ] (9.6) Approver stories, only after the pending-approvals check
- [ ] (9.9) Cleanup run; leftovers checked; test permission set removed

**Going live**

- [ ] (10.1) Pre-activation list ticked
- [ ] (10.2) Smoke test as the rep
- [ ] (10.3) Rollback version written down

**Documentation**

- [ ] (11) Every event row done; log (Appendix B) complete; open defects written

---

## Appendix A. Every command, in order

Run `sf` from PowerShell. Each command names its org. Placeholders in `<angle brackets>`. Org writes (marked **W**) need the owner's named OK.

```powershell
# --- 1 Before you start
sf --version
python --version
python -I scripts/produto/gerar_agente.py --selftest
python -I scripts/produto/propor_config.py --selftest
python -I specs/conversas/run.py --selftest
sf org login web --alias LobaDevHub
sf org login web --alias <Client>Org --instance-url https://<client-my-domain>.my.salesforce.com
sf alias list
sf org display --target-org <Client>Org
sf org list metadata --metadata-type AiAuthoringBundle --target-org <Client>Org
sf data query --query "SELECT Name, IsSandbox FROM Organization" --target-org <Client>Org
git worktree list ; git status ; git log --oneline -5

# --- 2 Discovery (read-only)
python -I scripts/produto/propor_config.py --target-org <Client>Org --out <client repo>\docs\agentes-loba\proposta-de-config
sf data query --query "SELECT DeveloperName, MasterLabel, Type FROM BotDefinition" --target-org <Client>Org
#   the other discovery queries: ../loba-sandbox/adaptar-a-novo-cliente.md, section 2
sf project deploy start --metadata-dir <folder with package.xml and classes/> --dry-run --test-level RunSpecifiedTests --tests <ClassName> --target-org <Client>Org --wait 60

# --- 3 Package
sf project deploy start --source-dir loba-agentes --target-org <Client>Org --dry-run --test-level NoTestRun --wait 30          # route A
sf project deploy start --source-dir loba-agentes --target-org <Client>Org --test-level NoTestRun --wait 30                     # W route A
sf package install --package <base 04t id> --target-org <Client>Org --security-type AdminsOnly --wait 40 --no-prompt               # W route B, the base first
sf package install --package <agent 04t id> --target-org <Client>Org --security-type AdminsOnly --wait 40 --no-prompt              # W route B, each agent the client has
sf package installed list --target-org <Client>Org
sf data query --query "SELECT Name, ManageableState FROM ApexClass WHERE Name LIKE 'LOBA_%' ORDER BY Name" --target-org <Client>Org
#   new version (product repo, only when the product changed)
sf org create scratch --definition-file config/loba-agentes-scratch-def.json --alias pacoteTeste --duration-days 7 --target-dev-hub LobaDevHub
sf project deploy start --source-dir loba-agentes --target-org pacoteTeste --wait 30
sf project deploy start --source-dir test-fixtures --target-org pacoteTeste --wait 30
sf apex run test --test-level RunLocalTests --code-coverage --result-format human --target-org pacoteTeste --wait 60
sf package version create --package "LOBA Agentes Base" --target-dev-hub LobaDevHub --installation-key-bypass --code-coverage --wait 90           # W (Dev Hub), then pin the agents to its alias
sf package version create --package "LOBA Assistente Comercial" --target-dev-hub LobaDevHub --installation-key-bypass --code-coverage --wait 90   # W (Dev Hub)
sf package version create --package "LOBA Gestor de Propostas" --target-dev-hub LobaDevHub --installation-key-bypass --code-coverage --wait 90    # W (Dev Hub)
sf package version report --package "<package>@<x.y.z-n>" --target-dev-hub LobaDevHub --verbose
sf package install --package <04t-version-id> --target-org <empty scratch org> --security-type AdminsOnly --no-prompt --wait 40   # base first, then the agents
sf package version promote --package "<package>@<x.y.z-n>" --target-dev-hub LobaDevHub --no-prompt                                 # W permanent, base first
git tag loba-agentes-<x.y.z> <commit-id> ; git push origin loba-agentes-<x.y.z>                                                    # W push

# --- 4 Permissions
sf org assign permset --name LOBA_AC_Campos --name LOBA_Assistente_Comercial --name LOBA_Gestor_Propostas --name <client set> --on-behalf-of <rep-username> --target-org <Client>Org   # W (per rep; only the sets of the agents the client has)
sf org assign permset --name <AccessSet or test set or Prompt Template User> --on-behalf-of <username> --target-org <Client>Org                  # W
sf data query --query "SELECT Name, Label FROM PermissionSet WHERE Label = 'Prompt Template User'" --target-org <Client>Org
sf data query --query "SELECT Assignee.Username, PermissionSet.Name FROM PermissionSetAssignment WHERE PermissionSet.Name LIKE 'LOBA%' ORDER BY Assignee.Username" --target-org <Client>Org
sf org login web --alias <rep-alias> --instance-url https://<client-my-domain>.my.salesforce.com
sf org display --target-org <rep-alias>

# --- 5 Settings (client repo)
sf project deploy start --manifest manifest/agentes-loba.xml --target-org <Client>Org --dry-run --test-level NoTestRun --wait 30
sf project deploy start --manifest manifest/agentes-loba.xml --target-org <Client>Org --wait 30                                   # W
sf api request rest "/services/data/v67.0/actions/custom/apex/LOBA_AC_VerificarConfig" --method POST --body "@body.json" --target-org <rep-alias>
sf api request rest "/services/data/v67.0/actions/custom/apex/LOBA_AC_VerificarConfig" --method POST --body "@body.json" --target-org <Client>Org
sf api request rest "/services/data/v67.0/actions/custom/apex/<Class>" --target-org <Client>Org

# --- 6 Proposals agent   (generate, --check and lint: from the PRODUCT repo; validate, publish, git status: from the CLIENT repo)
cd "<path>\LobiteOrg-pacote"
python -I scripts/produto/gerar_agente.py docs/produto/modelos/agente-propostas.agent <client>/config/agentes-loba/gestor-de-propostas.valores.json <client>/force-app/main/default/aiAuthoringBundles/<Agent>/<Agent>.agent --config <client>/force-app/main/default/customMetadata
python -I scripts/produto/gerar_agente.py docs/produto/modelos/agente-propostas.agent <client>/config/agentes-loba/gestor-de-propostas.valores.json <client>/force-app/main/default/aiAuthoringBundles/<Agent>/<Agent>.agent --config <client>/force-app/main/default/customMetadata --check
python -I specs/conversas/lint_agent.py <client>/force-app/main/default/aiAuthoringBundles/<Agent>/<Agent>.agent
cd "<client repo>"
sf agent validate authoring-bundle --api-name <Agent> --target-org <Client>Org
sf agent publish authoring-bundle --api-name <Agent> --target-org <Client>Org --skip-retrieve                                    # W
git status                                                                                                                         # restore tracked, delete untracked
sf data query --query "SELECT VersionNumber, Status FROM BotVersion WHERE BotDefinition.DeveloperName = '<Agent>' ORDER BY VersionNumber" --target-org <Client>Org
sf project deploy start --metadata PermissionSet:<AccessSet> --target-org <Client>Org --dry-run --wait 10
sf project deploy start --metadata PermissionSet:<AccessSet> --target-org <Client>Org --wait 10                                    # W
#   activation: a person, in Agent Builder

# --- 7 Sales assistant: the same lint / validate / publish with <SalesAgent>

# --- 8 Prompt templates and flows (client's own repo)
sf project deploy start --metadata GenAiPromptTemplate:<TemplateName> --target-org <Client>Org --wait 30                           # W
sf project retrieve start --metadata GenAiPromptTemplate:<TemplateName> --target-org <Client>Org --output-dir ..\retrieved-template
sf project deploy start --metadata GenAiPromptTemplate:<TemplateName> --target-org <Client>Org --wait 30                           # W (with identifiers)
sf project deploy start --metadata Flow:<FlowName> --target-org <Client>Org --dry-run --wait 30
sf project deploy start --metadata Flow:<FlowName> --target-org <Client>Org --wait 30                                              # W

# --- 9 Test data and checks
sf apex run --file data/agentes-loba/2-negocios-de-teste.apex --target-org <Client>Org                                             # SIMULAR = true first; W when false
cd "<client repo>"
$env:PYTHONIOENCODING = "utf-8"
python -I -X utf8 "<path>\LobiteOrg-pacote\specs\conversas\run.py" verificacao/conversas/<cases>.json <out>/<name>.json --live --org <Client>Org --bundle <Agent>
python -I -X utf8 "<path>\LobiteOrg-pacote\specs\conversas\run.py" verificacao/conversas/<cases>.json <out>/<name>.json --published --org <rep-alias> --bundle <Agent>
sf data query --query "SELECT ProcessInstance.TargetObject.Name, Actor.Name FROM ProcessInstanceWorkitem" --target-org <Client>Org
sf apex run --file data/agentes-loba/3-limpar-negocios-de-teste.apex --target-org <Client>Org                                      # SIMULAR = true first; W when false

sf package uninstall --package <04t-id> --target-org <Client>Org --wait 30                                                          # W (route B removal; deletes the components; the agents first, the base last)

# --- 10 Rollback (an org write: owner's named OK, done by a person)
sf agent activate --api-name <Agent> --version <N> --target-org <Client>Org                                                         # W
sf agent deactivate --api-name <Agent> --target-org <Client>Org                                                                     # W
```

---

## Appendix B. Migration log (copy it into the client's migration doc and fill it as you go)

**Client org alias / username / My Domain:** ______ **Date started:** ______ **Package version installed:** ______ (id `04t...`) **Done by:** ______

**Org writes and the OK for each** (complete before starting; one row per write)

| #   | Write                                  | Command | Who gave the OK | When | Result / ids |
| --- | -------------------------------------- | ------- | --------------- | ---- | ------------ |
| 1   | Package deploy or install              |         |                 |      |              |
| 2   | Permission sets assigned               |         |                 |      |              |
| 3   | Settings records deployed              |         |                 |      |              |
| 4   | Agent published (inactive)             |         |                 |      |              |
| 5   | Agent access set deployed and assigned |         |                 |      |              |
| 6   | Templates and flows deployed           |         |                 |      |              |
| 7   | Test data created / removed            |         |                 |      |              |
| 8   | Agent activated (by a person)          |         |                 |      |              |
| 9   | Push of the client repo                |         |                 |      |              |

**Step log** (one row per step of section 13)

| Date | Step | What was done (command or clicks) | What I saw | Check passed? | Notes / traps met |
| ---- | ---- | --------------------------------- | ---------- | ------------- | ----------------- |

**Versions** (from `BotVersion`, not Agent Builder)

| Agent | Version (API) | Status | Published | Activated by | Rollback to |
| ----- | ------------- | ------ | --------- | ------------ | ----------- |

**Test rounds**

| Date | Suite | As whom | Cases | Pass | Replies read? | Records read back? | Fixed because of it |
| ---- | ----- | ------- | ----- | ---- | ------------- | ------------------ | ------------------- |

**Open defects and data gaps** (what the agent cannot do yet, said plainly)

---

**Worked example, Lobauto on 2026-11-25 (read from `BotVersion`):** `Gestor_de_Propostas` version 6 active. `Assistente_Comercial` version 9 active; 5 (vehicles) was active until that evening; 7 and 9 were published by CLI from the repo; 6 and 8 are Agent Builder copies of 5 and 7.

## Appendix C. Where the sources disagreed (for whoever updates them)

Found while this guide was checked on 2026-11-25. The same day the sources were corrected for these rows: the active versions (`CLAUDE.md`), the Lead buttons, the current package version, the next steps, the Flow permission, the count of permission sets, the 66 of 73 failures and the stale statements of `instalar-num-cliente.md`; `README.md` now lists this guide. The rows stay as a record of what to re-read when something looks odd. Still open: `../loba-sandbox/adaptar-a-novo-cliente.md` 7.8 gives `sf agent activate` as a step, and the seven unexplained test failures.

| Topic                                                   | Source A                                                                                                                                                                                                                                                                      | Source B                                                                                                                                                                           | Which to trust                                                                                                                                                                                                                                                   |
| ------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Which `Gestor_de_Propostas` version is active           | `CLAUDE.md` line 29: «`Gestor_de_Propostas` **v5 is active** ... `Gestor_de_Propostas` v6 ... wait[s] for the owner's activation»                                                                                                                                             | `LOBAUTO-agentes/docs/agentes-loba/gestor-de-propostas.md` line 7: «**version 6 is the active one**»                                                                               | `BotVersion` in the org                                                                                                                                                                                                                                          |
| Which `Assistente_Comercial` version is active          | `CLAUDE.md` line 29: «`Assistente_Comercial` v5 ... wait[s] for the owner's activation; `Assistente_Comercial` v4 is the active one»                                                                                                                                          | `LOBAUTO-agentes/docs/agentes-loba/assistente-comercial-v2.md` line 82: «Version 5: vehicles ... Published and activated on 2026-11-25»                                            | `BotVersion` in the org                                                                                                                                                                                                                                          |
| Whether the Lead buttons go through the sales assistant | `docs/produto/instalar-num-cliente.md` line 120 (and `docs/lobauto/migracao-2026-11-24.md` line 28): the one-shot routes `pesquisa_de_empresa` and `sugestao_de_frota` copied verbatim «because the flows `Pesquisar_Empresa` and `Sugerir_Frota` call the agent by API name» | `assistente-comercial-v2.md`, «The two lead helpers are prompt templates (2026-11-25)»: the four buttons now call two prompt templates directly and no longer go through the agent | The 2026-11-25 text (this guide, section 8)                                                                                                                                                                                                                      |
| What stops the publish from pulling files into the repo | `docs/produto/instalar-num-cliente.md` lines 141 and 167: «`--skip-retrieve`» avoids pulling classes                                                                                                                                                                          | The 2026-11-25 observation: `sf agent publish authoring-bundle` downloads the Apex classes behind the agent's actions                                                              | Use the flag and run `git status` every time (6.6)                                                                                                                                                                                                               |
| Current package version                                 | `docs/produto/README.md` lines 69 and 73, `docs/produto/instalar-num-cliente.md` line 7 and `CLAUDE.md` line 27: «version 0.1.0 is released»                                                                                                                                  | `docs/produto/pacote.md`: «Current version: 0.2.0, released on 2026-11-25»                                                                                                         | `pacote.md` and `notas-de-versao.md`                                                                                                                                                                                                                             |
| Next steps of the first client                          | `docs/produto/README.md` line 107: «Fábio activates `Assistente_Comercial` version 4 ... and `Gestor_de_Propostas` version 2»                                                                                                                                                 | Later documents: versions 5 and 6 exist                                                                                                                                            | The newest documents                                                                                                                                                                                                                                             |
| A Flow a rep runs needs its own permission              | `docs/produto/propostas-acoes.md` line 85 sends the reader to `instalar-num-cliente.md` for it                                                                                                                                                                                | `instalar-num-cliente.md` does not say it (the rule is in Lobite's `CLAUDE.md`: a Flow a rep runs must set `isAdditionalPermissionRequiredToRun`)                                  | Lobite's `CLAUDE.md`                                                                                                                                                                                                                                             |
| Who activates                                           | Fact of 2026-11-25: activation is always done by a person in Agent Builder after the checks                                                                                                                                                                                   | `instalar-num-cliente.md` section 7 and `adaptar-a-novo-cliente.md` 7.8 also give `sf agent activate`                                                                              | Use the CLI only for a rollback, by a person with the owner's OK. (Note: `instalar-num-cliente.md` section 7 says «The owner activates ... Not you» and gives `sf agent activate` only as the rollback; only `adaptar-a-novo-cliente.md` 7.8 gives it as a step) |
| Passed count of the package's tests in Lobauto          | `pacote.md`, `instalar-num-cliente.md`, `migracao-2026-11-24.md`: «151 of 224 passed, 66 failures»                                                                                                                                                                            | 224 minus 151 is 73, not 66                                                                                                                                                        | Unresolved: 66 are the client's rule, **7 are unexplained**                                                                                                                                                                                                      |
| Permission sets                                         | `pacote.md` line 9: «four permission sets»                                                                                                                                                                                                                                    | Five exist since 0.2.0 (4.1)                                                                                                                                                       | Five                                                                                                                                                                                                                                                             |
| Stale statements                                        | `instalar-num-cliente.md` line 87 «Not in version 0.1.0», line 155 «278 tests»; `migracao-2026-11-24.md` «Open for Fábio» (versions 4 and 2)                                                                                                                                  | Newer documents and the org                                                                                                                                                        | The newest documents; this guide is not yet listed in `README.md`'s index (add it)                                                                                                                                                                               |

## Appendix D. NOT DOCUMENTED (what the sources do not say)

1. The component count of package 0.2.0 as installed (75 of 75 is recorded for 0.1.0, and 445 of 445 for the source of 0.3.0 deployed over it).
2. (Answered on 2026-11-25: no `--security-type` flag was given for either install in Lobauto, so the CLI default applied.)
3. (Answered on 2026-11-25.) Salesforce's permission set **Prompt Template User** has the API name `EinsteinGPTPromptTemplateUser`: it is what the rep's assignments in Lobauto show. Still run the query of 4.2 in a new org.
4. Whether `sf agent publish ... --skip-retrieve` stops the download of Apex classes: the documents say yes; on 2026-11-25 the publishes were run without the flag (and the classes came down), so the flag itself was not re-tested.
5. The exact Agent Script declaration of the **[0.3.0]** action `LOBA_AC_ModelosPrompt` in the sales assistant's script (no agent uses it yet). A sample `LOBA_Modelo_Prompt__mdt` record now exists (8.4), validated by dry run, not yet deployed.
6. (Answered on 2026-11-25: the commands are in 8.2.)
7. A command that lists every flow or button that calls an agent by API name.
8. Whether `sf package uninstall` was ever run on a client org (the command and its order of removal are in 10.3; it was not exercised in the sources).
9. What to do when `sf` was not installed with the Windows installer (`run.py` looks in `%LOCALAPPDATA%\sf\client`).
10. A sample of a full self-check answer (the field names `sucesso`, `texto`, `quantidade`, `capacidades` are in the class, 5.4; a recorded output is not).
11. A safe number of conversation checks per hour, or a pause length inside a stream (partly answered on 2026-11-26, section 9: about 130 conversations in an hour in up to three streams blocked both agents for about ten minutes; one stream did not).
12. Whether the package installs in a production (non-Developer-Edition) org, whether a beta version installs in a Developer Edition org, and whether an upgrade overwrites an edited shipped settings record (all reported as unverified in `pacote.md`).
13. The Dev Hub's real daily limit of package versions and its inactivity rule (reported, unverified).
14. How to build the sales assistant from a template: there is none yet.
15. What the sales assistant answers when the proposals agent is deactivated (10.3).
16. A run of the guide's own commands by a newcomer: nothing in it was executed against an org when it was written.
17. A week item moved to another day by the sales assistant's script after a «sim», read back from the record. (A task or a call created after a bare «sim» is proven on Lobauto's version 10, five of five on 2026-11-26. The two tries of the day move did not reach the save: one created a new task instead, the other picked a seeded meeting and the check stopped before the «sim».) Also open: after a yes with more words the rep needs two more «sim».
