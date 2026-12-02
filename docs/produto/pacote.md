# LOBA Agentes · the package: decision and how-to

Written 2026-11-24. Reader: Fábio, and LOBA consultants who will install the agents in a client org.

## The answer

- **Type: unlocked package, no namespace.** Package "LOBA Agentes", id `0Hoak0000007pIjCAI`.
- **Why:** clients can still see and adjust what we ship, our `LOBA_` names stay as they are, and a new version upgrades an org that already has the package. No rename work.
- **In the package:** the sales assistant classes `LOBA_AC_*`, the proposals classes `LOBA_PR_*` (reading, and since 0.2.0 writing), their tests, the config type `LOBA_Config_Org__mdt`, three neutral fields, five permission sets and one custom permission.
- **Not in the package:** the client's config records, the client's own permission sets, and the agent scripts (`.agent` files). Those live in the client's own repo.
- **Current version:** 0.3.0, released on 2026-11-26 (build 0.3.0.1, subscriber version id `04tak000000xqfJAAQ`, alias `LOBA Agentes@0.3.0-1`, code coverage 95 %): prompt templates the client registers, and a fix to the task action (`notas-de-versao.md`). Installed in Lobauto the same day, over 0.2.0 (build 0.2.0.1, `04tak000000xnBBAAY`, released 2026-11-25), which had replaced 0.1.0 (build 0.1.0.2, `04tak000000xNBtAAM`, released 2026-11-24). `sfdx-project.json` now builds 0.4.0 (Fábio's decision of 2026-12-02: the next version is 0.4.0, not 0.3.1).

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

## How the package is defined

The entry in `sfdx-project.json`:

| Field                               | Value                                                                                                        | What it does                                                                                                                                                                   |
| ----------------------------------- | ------------------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `path`                              | `loba-agentes`                                                                                               | The folder that becomes the package. Nothing outside it ships.                                                                                                                 |
| `package`                           | `LOBA Agentes`                                                                                               | The package name; its id is in `packageAliases`.                                                                                                                               |
| `versionNumber`                     | `0.4.0.NEXT` (the entries that built the released versions said `0.1.0.NEXT`, `0.2.0.NEXT` and `0.3.0.NEXT`) | major.minor.patch.build. `NEXT` lets Salesforce count the build.                                                                                                               |
| `versionName`, `versionDescription` | `ver 0.1`, a Portuguese sentence                                                                             | Labels shown when installing.                                                                                                                                                  |
| `definitionFile`                    | `config/loba-agentes-scratch-def.json`                                                                       | The org the build tests in: Developer edition, Quote enabled (`quoteSettings.enableQuote`), Enhanced Email enabled (`emailAdministrationSettings.enableEnhancedEmailEnabled`). |
| `apexTestAccess.permissionSets`     | `["LOBA_AC_Campos"]`                                                                                         | The tests run as a user holding this permission set, so they can read the three packaged fields.                                                                               |

Why `apexTestAccess`: the tests must run as a user who can read the packaged fields. A test cannot grant itself a permission set mid-run (tried; it does not take effect), so the build grants it up front.

## Build, promote, install

Run `sf` from PowerShell on this machine (Git Bash fails on the path with a space). Always name the org.

1. Build a version (this is the command that made 0.1.0.1 and 0.1.0.2):
   `sf package version create --package "LOBA Agentes" --target-dev-hub LobaDevHub --installation-key-bypass --code-coverage --wait 90`
   The new version's alias is added to `sfdx-project.json`; commit it.
2. Install it in a test org:
   `sf package install --package <04t-version-id> --target-org <org> --no-prompt`
3. Promote, once you are sure (run on 2026-11-24 for 0.1.0.2):
   `sf package version promote --package "LOBA Agentes@0.1.0-2" --target-dev-hub LobaDevHub --no-prompt`
   Promotion is permanent for that version number: a promoted version cannot be changed or deleted, so the next change needs a new number. It needs 75 % coverage.
4. Install the promoted version in the client org with the same `sf package install` command, naming that org (run for Lobauto on 2026-11-24: `--package 04tak000000xNBtAAM --target-org LobautoOrg --wait 40 --no-prompt`). Installing does not run the package's tests.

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
| Verified by a hands-on test                                                 | Build, 93 % coverage, promotion, clean-org tests, install over unpackaged components, and the install of a released version in a Developer Edition org (Lobauto).                                                                                                                                                                                                                                                                                                                                              |
| Unverified, prove before promising                                          | An unlocked package carrying an Agent Script agent (assumed no). Standard-object permissions inside an unlocked package's permission set being honoured (confirmed ignored only for managed packages). Whether an upgrade overwrites an edited shipped CMDT record (so we ship the type and keep client records outside it). Exact Dev Hub daily limits (reported as 6 package versions a day). Whether a beta (not promoted) version installs in a Developer Edition org (not tested; the released one does). |

Salesforce's developer site blocked direct reading, so most other research is second-hand.

## Care of the Dev Hub

It owns the package and every version. Reported, **unverified**: a Developer Edition Dev Hub that expires or goes inactive loses its packages, so log in every few months. Also reported, unverified: a limit of 6 package versions a day. Build when something changed, not to test.

## Version discipline

Use `major.minor.patch.build`. Patch for fixes, minor for new optional behaviour or new config keys with a default, major for a breaking change. Breaking for clients: removing or renaming a config key, or changing an action's inputs or outputs that client scripts bind to. After a promoted 0.1.0, a fix goes to 0.1.1 and a new key to 0.2.0 (change `versionNumber` in `sfdx-project.json`).

## When to reconsider a managed package

Only to sell the product or to hide its code. Budget 2 to 4 days to add a namespace and mark invocable Apex `global`, and expect every client script that names an action to change.

Related: `docs/loba-sandbox/adaptar-a-novo-cliente.md` (discovery checklist, never-deploy list; written before the package, parts of "today's state" are out of date), `docs/produto/notas-de-versao.md`, `docs/lobauto/migracao-2026-11-24.md`.
