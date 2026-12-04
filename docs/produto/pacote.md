# LOBA Agentes · the packages: decision and how-to

Written 2026-11-24; three packages since 2026-12-04. Reader: Fábio, and LOBA consultants who will install the agents in a client org.

## The answer

- **Type: unlocked packages, no namespace.** Since 0.5.0 (2026-12-04) the product is **three packages**: a small common base and one package per agent (table below). Until 0.4.0 it was one package, "LOBA Agentes".
- **Why unlocked, no namespace:** clients can still see and adjust what we ship, our `LOBA_` names stay as they are, and a new version upgrades an org that already has the package. No rename work.
- **Why three:** so that a client who buys one agent does not install the other (Fábio, 2026-12-04). Salesforce does not let the same class live in two packages of one org, and both agents use the same settings, search, dates and error wording, so that shared part is a package of its own that each agent package needs.
- **Not in any package:** the client's config records, the client's own permission sets, and the agent scripts (`.agent` files). Those live in the client's own repo.
- **Current version:** 0.5.0 of the three, released on 2026-12-04 (ids in `notas-de-versao.md`). The last single-package version was 0.4.0 (build 0.4.0.2, `04tak000000yvhlAAA`, released 2026-12-02).

## The three packages (since 0.5.0)

| Package                     | Id                   | Folder                              | Needs             | What it holds                                                                                                                                                                                                                                                                                                                                                                                                              |
| --------------------------- | -------------------- | ----------------------------------- | ----------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `LOBA Agentes Base`         | `0Hoak0000007pIjCAI` | `loba-agentes/base`                 | nothing           | What both agents use: the settings reader and its type `LOBA_Config_Org__mdt`, the name search, dates and holidays, deal context and cards, error wording, the confirmation token, the greeting by name (`LOBA_AC_UtilizadorAtual`), the team rule (`LOBA_AC_Equipa`, its custom permission and permission set), the contact field `LOBA_Canal_Preferido__c`, and the test data helpers. 15 classes plus tests. No labels. |
| `LOBA Assistente Comercial` | `0Hoak00000083TlCAI` | `loba-agentes/assistente-comercial` | LOBA Agentes Base | The sales agent: pipeline, deal summary, emails, week status, tasks and meetings, agenda, delete, the week planner, prompt templates, the self-check. 45 classes plus tests, 203 labels, the planner's and the prompt templates' types (`LOBA_Fonte_Plano__mdt`, `LOBA_Modelo_Prompt__mdt`), the two Activity fields, permission sets `LOBA_Assistente_Comercial` and `LOBA_AC_Campos`.                                    |
| `LOBA Gestor de Propostas`  | `0Hoak00000083VNCAY` | `loba-agentes/gestor-propostas`     | LOBA Agentes Base | The proposals agent: catalogue, read, create and change a proposal, approval, the approver's decision, status, PDF, the deal and its assets. 35 classes plus tests, 230 labels, permission sets `LOBA_Gestor_Propostas` and `LOBA_Leitura_Propostas`.                                                                                                                                                                      |

`LOBA Agentes Base` **is** the old package "LOBA Agentes" (same id, renamed): that is what lets an org on 0.4.0 upgrade (see «Upgrade an org from 0.4.0»). The two agent packages never need each other.

**What a client installs.** One agent: the base, then that agent. Both agents: the base, then the two, in any order. A second agent bought later is one more install.

**Names.** A class keeps the name it always had, so a base class is still called `LOBA_AC_…` or `LOBA_PR_…` (renaming would break every client script and every upgrade). The folder says which package a class is in, not its prefix.

**Where a new thing goes.**

1. Used by one agent only: that agent's folder.
2. Used by both, or by a class of the base: the base. A package sees its own classes and labels and the base's, never the other agent's.
3. A test goes with what it needs: if it touches something only one agent has (a class, a field, a permission set by name), it is that agent's test.
4. A custom field or settings type follows the code that reads it. `LOBA_Canal_Preferido__c` is in the base only because the shared test helper and two tests of the error wording write it.

`python -I scripts/produto/rotulos.py check` refuses a label used from the wrong package or present in two. For classes, the proof is the clean-org run in `testes.md` (base alone; base + one agent).

**Known limit of 0.5.0.** The self-check (`LOBA_AC_VerificarConfig`) lives in the sales agent's package, because most of what it checks is the sales agent's. An org with only the proposals agent has no self-check action yet. And in an org with only the sales agent, the self-check still prints the proposals agent's capabilities (it reads settings and permissions, not installed packages). Both go away when the self-check's common part moves to the base.

## Words used here

| Term            | Meaning                                                                                                                                                                                                                                                             |
| --------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Package         | A named bundle of metadata (classes, fields, permission sets) that can be installed in another org.                                                                                                                                                                 |
| Package version | One numbered, frozen build of the package (`0.1.0.1`). Installing means installing a version.                                                                                                                                                                       |
| Beta / promoted | A new version is a beta: it installs in sandboxes and scratch orgs. Promoting it makes it released and permanent. A promoted version is assumed necessary for production-type orgs, and a Developer Edition org counts as production-type (unverified for Lobauto). |
| Dev Hub         | The org that owns the package and its versions. Ours is a free Developer Edition org used only for this (CLI alias `LobaDevHub`).                                                                                                                                   |
| Scratch org     | A throw-away org built from a definition file. We use one to test the package in a clean org.                                                                                                                                                                       |
| Namespace       | A short prefix Salesforce adds to every name of a managed package. We use none.                                                                                                                                                                                     |

## Package types compared, for this product

|                          | Unmanaged             | Managed                             | Unlocked (chosen)               |
| ------------------------ | --------------------- | ----------------------------------- | ------------------------------- |
| Upgrades                 | None: a one-time copy | Yes                                 | Yes                             |
| Tests needed             | No                    | Yes                                 | Yes (75 % coverage to promote)  |
| Client can edit the code | Yes, no link back     | No                                  | Yes (it becomes a local change) |
| Namespace                | No                    | Required, permanent                 | Optional: we use none           |
| Our `LOBA_` names stay   | Yes                   | No: every name gets a prefix        | Yes                             |
| Meant for                | Samples               | Selling on AppExchange, hiding code | Internal and client delivery    |
| Fits us                  | No: no versions       | Not now                             | Yes                             |

Managed packages force a permanent namespace, need `global` on invocable Apex, and are meant for AppExchange. Rename work is estimated at 2 to 4 days. Revisit only to sell the product or hide the code.

## Why the agent script is not in the package

Salesforce's packaging guide says: "You can't create packageable agent templates from agents that use Agent Script as their blueprint." Our two agents are Agent Script, so the script is source, not package content. Delivery is therefore two steps in each client org: install (or deploy) the package, then publish the client's script with `sf agent publish authoring-bundle --api-name <name> --target-org <org> --skip-retrieve`. The script carries the client's vocabulary and the client's own actions as extra tools, so it belongs in the client's repo anyway. Whether an unlocked package can carry an Agent Script agent at all is unverified (assumed no).

## How the packages are defined

Three entries in `sfdx-project.json`, one per folder. The fields of each:

| Field                               | Value                                                                                                                       | What it does                                                                                                                                                                   |
| ----------------------------------- | --------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `path`                              | `loba-agentes/base`, `loba-agentes/assistente-comercial`, `loba-agentes/gestor-propostas`                                   | The folder that becomes the package. Nothing outside it ships.                                                                                                                 |
| `package`                           | `LOBA Agentes Base`, `LOBA Assistente Comercial`, `LOBA Gestor de Propostas`                                                | The package name; its id is in `packageAliases`.                                                                                                                               |
| `versionNumber`                     | the same in the three, `0.5.1.NEXT` after the 0.5.0 release                                                                 | major.minor.patch.build. `NEXT` lets Salesforce count the build. The three move together: a release is one number for all.                                                     |
| `versionName`, `versionDescription` | `ver 0.5`, a Portuguese sentence                                                                                            | Labels shown when installing.                                                                                                                                                  |
| `definitionFile`                    | `config/loba-agentes-scratch-def.json`                                                                                      | The org the build tests in: Developer edition, Quote enabled (`quoteSettings.enableQuote`), Enhanced Email enabled (`emailAdministrationSettings.enableEnhancedEmailEnabled`). |
| `dependencies`                      | the two agents only: `LOBA Agentes Base`, by the alias of the base build they are built against (`LOBA Agentes Base@<x.y.z-n>`) | The build installs that base version first (for all users), and an org cannot install the agent without it. Never `versionNumber` `…LATEST`: it takes any newer build of the base, a rehearsal included. |
| `apexTestAccess.permissionSets`     | the sales agent only: `["LOBA_AC_Campos"]`                                                                                  | Its tests run as a user holding this permission set, so they can read the packaged fields. The base's and the proposals agent's tests need none.                               |

Why `apexTestAccess`: the sales agent's tests must run as a user who can read the packaged fields. A test cannot grant itself a permission set mid-run (tried; it does not take effect), so the build grants it up front. The shared test helper (`LOBA_AC_TestData.newContact`) writes the contact's channel only when the running user may, which is why the other two packages build without a permission set.

## Build, promote, install

Run `sf` from PowerShell on this machine (Git Bash fails on the path with a space). Always name the org.

**Order matters: the base first.** An agent package is built against one exact base version, so the base is built before the two agents and promoted before them.

0. Before spending a build: all tests green in the four states of `testes.md` («The states the tests are proven in»), at least the empty orgs. The base's build runs its tests where nothing is installed; an agent's build runs its tests with the base installed for all users. A build that fails its tests still uses one of the day's builds.
1. Build the base:
   `sf package version create --package "LOBA Agentes Base" --target-dev-hub LobaDevHub --installation-key-bypass --code-coverage --wait 90`
   The new version's alias is added to `sfdx-project.json`. Write that alias in the `dependencies` of the two agent entries (`"package": "LOBA Agentes Base@<x.y.z-n>"`, no `versionNumber` next to it), then `Select-String '@0\.|LATEST' sfdx-project.json` to see that no other base build is named.
2. Build the two agents (each writes its alias to the same file; side by side they may overwrite each other's line, so check the file afterwards):
   `sf package version create --package "LOBA Assistente Comercial" --target-dev-hub LobaDevHub --installation-key-bypass --code-coverage --wait 90`
   `sf package version create --package "LOBA Gestor de Propostas" --target-dev-hub LobaDevHub --installation-key-bypass --code-coverage --wait 90`
   Check each with `sf package version report --package "<alias>" --target-dev-hub LobaDevHub --verbose`: validation not skipped, coverage at least 75 %, and each agent's dependency is the base build of step 1. Commit `sfdx-project.json`.
3. Install the three in an empty scratch org, base first, for administrators only, and run all tests there (`testes.md`, third state):
   `sf package install --package <04t-version-id> --target-org <org> --security-type AdminsOnly --wait 30 --no-prompt`
4. Promote, once you are sure, base first:
   `sf package version promote --package "LOBA Agentes Base@<x.y.z-n>" --target-dev-hub LobaDevHub --no-prompt` (then the two agents' aliases)
   Promotion is permanent for that version number: a promoted version cannot be changed or deleted, so the next change needs a new number. It needs 75 % coverage, counted per package from that package's own tests, and an agent's version can be promoted only once the base version it depends on is.
5. Install the promoted versions in the client org with the same `sf package install` command, base first, **for administrators only** (`instalar-num-cliente.md`, section 2). Installing does not run the package's tests.

**A change in one agent only** needs a new version of that agent's package alone; the base and the other agent stay. **A change in the base** needs a new base version, and new versions of both agents built against it only if they use what changed.

**A rehearsal that costs no daily build.** `--skip-validation` instead of `--code-coverage` builds in two or three minutes, runs no tests and cannot be promoted (500 a day; a validated build is one of 6 a day on our Dev Hub, read on 2026-12-04 with `sf org list limits --target-org LobaDevHub`). Use it to try an install or an upgrade before spending a real build. It checks less: on 2026-12-04 a permission-set description over 255 characters passed the rehearsal build and was refused only at install, and since it runs no tests it cannot show a test that fails in the build (the same day, the sales agent's first validated build failed on three).

## Upgrade an org from 0.4.0 (the single package) to the three

The classes and fields do not move in the org: they change owner. Salesforce's procedure ("Migrate Deprecated Metadata from Unlocked Packages", Salesforce DX Developer Guide) in our terms:

1. Upgrade the old package to the base, **keeping** what left it:
   `sf package install --package <base 04t> --target-org <org> --upgrade-type DeprecateOnly --wait 30 --no-prompt`
   `--upgrade-type DeprecateOnly` is the important part. The default (`Mixed`) deletes what a new version no longer holds when it can: here that is every class, label and permission set of the two agents. With `DeprecateOnly` they stay in the org, marked deprecated, still working. **Do this step with the CLI, never with the browser install link**: only the command above was proven, and the install page was not seen to offer this choice.
2. Install the sales agent, then the proposals agent (or only the one the client keeps): each takes over its own classes, labels, fields, settings types and permission sets.
   `sf package install --package <agent 04t> --target-org <org> --wait 30 --no-prompt`

Proven on 2026-12-04, twice, in a scratch org holding 0.4.0.2 with settings records of the three types, the five permission sets assigned and values in the three fields: first with the first builds of 0.5.0, then with the release builds, after switching the team permission off in the System Administrator profile. After the three installs every record, assignment and value was unchanged, no class was lost, each component belonged to its new package (Tooling API object `Package2Member`: the base 31 classes, the sales agent 90 classes and 203 labels, the proposals agent 90 classes and 230 labels), the two proposals permission sets held their new class access (12 and 3 classes), the team permission was still off in that profile, and all tests passed with the team set on whoever ran them (1 466, 0 failures). Nothing is republished: the agents call the same class names as before. The same evening the release builds upgraded a test client org holding 0.4.0.2 with both agents published: every component again belonged to its new package, nothing was lost or left deprecated, and its self-check and seven read-only questions to the agents answered as before (`notas-de-versao.md`, 0.5.0, «Proven after the release»).

**An org that keeps only one agent** after the upgrade still holds the other agent's classes, labels and permission sets as deprecated members of the base package (seen on 2026-12-04 with the sales agent kept: the base then listed 121 classes, its own 31 and the proposals agent's 90). They still compile and run against the new base, but they are the 0.4 versions, without 0.5.0's test fixes: in that org all tests of the base and of the sales agent passed (193 and 594), and 1 of the leftovers' 673 failed for a runner holding the team set. Delete them once no agent calls them (deactivate and delete the other agent first), with a destructive deploy: Setup cannot delete an Apex class in a production org. A check-only destructive deploy of one leftover class succeeded in that scratch org; whether a client's own deploy runs the leftovers' tests was not tried.

## Hands-on proofs (2026-11-24)

| Test                                                                                                                             | Result                                                                                                                                                                                                                                  |
| -------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Directory deployed to an empty scratch org, all tests run                                                                        | 278 of 278 pass; lowest class coverage 79 %.                                                                                                                                                                                            |
| The original 224 tests in that org                                                                                               | Passed after three small fixes: a static `Opportunity.RecordType` reference that does not compile in an org whose opportunities have no record types; the record-type filter default made empty; one config test that assumed a record. |
| Version builds 0.1.0.1 and 0.1.0.2                                                                                               | Status Success; coverage 93 %; coverage check passed. 0.1.0.2 was built from the committed source and promoted.                                                                                                                         |
| Install of 0.1.0.1 over a scratch org, and of 0.1.0.2 over Lobauto, both already holding the same components deployed unpackaged | Succeeded and adopted them: all 64 `LOBA_` classes show `ManageableState = installedEditable`. After the Lobauto install the live agents still answered (deal summary, fleet suggestion, reading a proposal).                           |
| Package contents deployed to Lobauto before the install                                                                          | 75 of 75 components.                                                                                                                                                                                                                    |
| The package's tests run inside Lobauto                                                                                           | 151 of 224 pass. The 66 failures are Lobauto's validation rule rejecting the tests' sample deals ("a private sale must be on a person account"). Expected: the reference run is the build in a clean org, never the client org.         |

## What is proven and what is not

| Status                                                                      | Item                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| --------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Verified first-hand (Salesforce DX and 2GP PDF guides v68.0, one help page) | The Agent Script sentence quoted above; the build and install flow.                                                                                                                                                                                                                                                                                                                                                                                                                                            |
| Verified by a hands-on test                                                 | Build, 93 % coverage, promotion, clean-org tests, install over unpackaged components, and the install of a released version in a Developer Edition org (Lobauto). Since 0.5.0: the upgrade from the single package to the three, in a scratch org and in a test client org (2026-12-04).                                                                                                                                                                                                                                                                                                                                              |
| Unverified, prove before promising                                          | An unlocked package carrying an Agent Script agent (assumed no). Standard-object permissions inside an unlocked package's permission set being honoured (confirmed ignored only for managed packages). Whether an upgrade overwrites an edited shipped CMDT record (so we ship the type and keep client records outside it). Exact Dev Hub daily limits (reported as 6 package versions a day). Whether a beta (not promoted) version installs in a Developer Edition org (not tested; the released one does). |

Salesforce's developer site blocked direct reading, so most other research is second-hand.

## Care of the Dev Hub

It owns the three packages and every version. Reported, **unverified**: a Developer Edition Dev Hub that expires or goes inactive loses its packages, so log in every few months. A limit of 6 validated package versions a day (read from the Dev Hub's limits on 2026-12-04; a build of each of the three packages uses half of it). How the day is counted is not known: the same day the counter read 4 left at 15:40 and 6 at 17:25, so read it again before each build (`sf limits api display --target-org LobaDevHub`, `Package2VersionCreates`). Build when something changed, not to test; rehearse with `--skip-validation`.

## Version discipline

Use `major.minor.patch.build`. Patch for fixes, minor for new optional behaviour or new config keys with a default, major for a breaking change. Breaking for clients: removing or renaming a config key, or changing an action's inputs or outputs that client scripts bind to. After a promoted 0.1.0, a fix goes to 0.1.1 and a new key to 0.2.0 (change `versionNumber` in `sfdx-project.json`).

## When to reconsider a managed package

Only to sell the product or to hide its code. Budget 2 to 4 days to add a namespace and mark invocable Apex `global`, and expect every client script that names an action to change.

Related: `docs/loba-sandbox/adaptar-a-novo-cliente.md` (discovery checklist, never-deploy list; written before the package, parts of "today's state" are out of date), `docs/produto/notas-de-versao.md`, `docs/lobauto/migracao-2026-11-24.md`.
