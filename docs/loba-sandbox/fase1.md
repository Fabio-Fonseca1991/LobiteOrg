# Assistente Comercial LOBA · Fase 1 no sandbox `agentsdev`

Rebuild of the Agente Comercial on LOBA's own Salesforce model (decided by Fábio on 2026-11-17, plan approved the
same day with all 11 recommendations). Target: sandbox `agentsdev` of LOBA production
(`https://lobacx--agentsdev.sandbox.my.salesforce.com`, CLI alias `loba`, set in step 0). Sales rep for tests and
demo: `fabio.lobatico26@loba.com.agentsdev`. Deadline for Phase 1: Friday 2026-11-20. The 27 November academic demo
stays on Lobite.

**Rule: add, never overwrite LOBA components.** Everything here is new, under our own prefixes (`LOBA_AC_*`,
`LOBA_Assistente_Comercial*`, `LOBA_Config_Org__mdt`), or a new custom field. The sandbox does have `LOBA_*`
components, made by LOBA's own staff (for example the object `LOBA_AI_Config__c` and the permission set
`LOBA_Proposal_Analyzer`): the bare `LOBA_` prefix is theirs, so check a new name against the org before adding it.
Two other student groups deploy into the same sandbox. Nothing in `force-app` is deployed to the sandbox except the
three fields listed below.

**Never run a bare deploy against `loba`.** No `sf project deploy start` without one of the `manifest/loba-*.xml`
manifests, no `--source-dir force-app`, and never `manifest/package.xml`: it names every Apex class (`*`) and the
project has two package directories, so it would push Lobite's code into LOBA's org. Use only the `npm run …:loba…`
scripts below (never the `passoN` scripts), dry run first. Org-wide metadata (Settings files, standard value sets,
standard layouts, profiles) is never deployed there.

## What Phase 1 has

| Agent tool                                                                    | Apex                                                                     | What it does                                                                                                                                                |
| ----------------------------------------------------------------------------- | ------------------------------------------------------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `cumprimentar`                                                                | `LOBA_AC_UtilizadorAtual`                                                | the rep's first name and the moment (day, holidays from Business Hours) for greetings                                                                       |
| `listar_oportunidades`                                                        | `LOBA_AC_ListarOportunidades` (new)                                      | open deals by period, ordered by value, close date or the stage's probability; «Por fase», total, forecast weighted by `Opportunity.Probability`; cards     |
| `resumo_negocio`                                                              | `LOBA_AC_ResumoNegocio` (new)                                            | one deal: stage and days in it, value, close, next step, decision-maker and other roles, last and next contact, last client email, synced quote, «Falta: …» |
| `emails_por_responder`                                                        | `LOBA_AC_EmailsPorResponder`                                             | client emails to answer, most urgent and important first                                                                                                    |
| `estado_semana`, `registar_resultado`, `preparar_reagendamento` / `reagendar` | `LOBA_AC_EstadoSemana`, `LOBA_AC_RegistarResultado`, `LOBA_AC_Reagendar` | «Como vai a minha semana?», meeting results, moving what was missed                                                                                         |
| `preparar_registo` / `criar_registo`                                          | `LOBA_AC_CriarTarefa`                                                    | tasks, meetings and logs from the rep's words, after his OK                                                                                                 |
| `abrir_registo`, `consultar_registos`, `contar_registos`                      | standard actions                                                         | find, query and count other records (never proposals: the standard query actions find no Quotes)                                                            |

Not in Phase 1: week plan, pitch and practice, risk and estimated probability, account summary, signals, products
(Phase 2: deal analysis and risk; Phase 3: proposals assistant).

### Blocker in agentsdev: no employee agents without Flex Credits (found 2026-11-19)

The agent cannot be previewed, committed or published in `agentsdev`. LOBA's sandbox does not use Flex Credits, and
employee agents (`agent_type: "AgentforceEmployeeAgent"`, which this agent and the proposals assistant both are)
need them. Signs: the **New Agent** screen has no "Agentforce Employee Agent" template, and **Commit Version**
answers «Looks like you don't have access to agent templates associated with the AgentforceEmployeeAgent agent
type». No permission set fixes it. Until LOBA enables the type, everything up to step 2 below is done (code
deployed, 224 of 224 tests passing) and step 3 (publish and activate) cannot be.

### Shape of the agent (router-first, 2026-11-18)

Salesforce's Agent Script guidance makes one block the default and asks for a router with subagents when an agent has
several genuine domains (different instructions, actions or authority). This agent has them, and each one is a
capability a client may want switched off, so it is built router-first:

| Block                          | Owns                                                                          | Writes |
| ------------------------------ | ----------------------------------------------------------------------------- | ------ |
| `agent_router` (start)         | routes each message to one subagent (HyperClassifier, transition-only)        | no     |
| `pipeline` Pipeline e negócios | `listar_oportunidades`, `resumo_negocio`, the three standard record actions   | no     |
| `emails` Emails de clientes    | `emails_por_responder`, reply drafts                                          | no     |
| `semana` A minha semana        | `estado_semana`, `registar_resultado`, `preparar_reagendamento` / `reagendar` | yes    |
| `tarefas` Tarefas e reuniões   | `preparar_registo` / `criar_registo`                                          | yes    |
| `conversa` Conversa            | `cumprimentar`, out-of-scope requests, unclear requests (the fallback)        | no     |

- Every user turn starts at the router, so each message is classified again.
- The write gates are unchanged (a write tool exists only in the turn right after its summary). In that turn the
  router offers only the route back to the subagent that prepared the write, so the rep's «ok», a correction or a
  cancel lands there; a changed subject leaves through `outro_pedido`.
- A HyperClassifier router has no `before_reasoning`, so each subagent counts the turn when it starts.
- Leaving a capability out for a client = removing its subagent and its route.
- **Not yet proven in a preview.** The script compiles (local compiler 2.9.27) and validates against the sandbox,
  but routing, the hand-back after a summary and the cards must be checked in the builder's preview before
  **Commit Version**: one positive and one negative message per route, a follow-up, a confirmation, a correction
  and a cancel. The one-block version is commit `9e5d82c`.

### Permission set groups (2026-11-18)

One assignment per person, instead of permission sets one by one (`npm run deploy:loba-grupos`):

| Group                                       | For                                     | Holds                                                                                                                                                            |
| ------------------------------------------- | --------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `Agentforce_Agent_Agente_Comercial`         | sales reps who use the agent            | `CopilotSalesforceUser` (the Agentforce seat), `LOBA_Assistente_Comercial` (actions, config, fields)                                                             |
| `Agentforce_Agent_Agente_Comercial_Builder` | whoever previews, commits and publishes | the two above, plus `CopilotSalesforceAdmin`, `AgentforceDeveloperAndAdminTools`, `UseSetupWithAgentforce` and `LOBA_AC_Campos`. Never assign it to a sales rep. |

`LOBA_Assistente_Comercial_Agente` (access to the agent itself) can only exist after the agent is published: add it
to both groups then. The team view (`LOBA_Assistente_Comercial_Equipa`) stays out of the groups: it is a business
decision per person.

### How it adapts to LOBA

The org's own words live in **Custom Metadata `LOBA_Config_Org__mdt`** (read by `LOBA_AC_Config`). The agent's
instructions carry none of them: stage and record type names reach the model only in the tool results, and the first
sentence of the system instructions (the persona) is their only per-client text.

| Record                                                                  | Value                                                                                                                                            |
| ----------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------ |
| `Etapa_Qualificar` / `Etapa_Demo` / `Etapa_Proposta` / `Etapa_Negociar` | Discovery / Demonstration / Proposal / Closing                                                                                                   |
| `Tipos_Registo`                                                         | Greenfield;Brownfield;Outros (the pipeline lists only these record types)                                                                        |
| `Papel_Decisor`                                                         | Decisão final (the contact role of the decision-maker)                                                                                           |
| `Campo_Valor`                                                           | Total_Price__c (the deal value; when it is empty or 0, Amount)                                                                                   |
| `Tipo_Cliente`                                                          | Customer (Account Type of an existing client)                                                                                                    |
| `Horario_Empresa`                                                       | Padrão (LOBA's existing Business Hours; blank = the org's default; step 1)                                                                       |
| `Tipo_Registo_Contacto_Cliente`                                         | Client (the Contact record type of a client's contacts; today it only sets the record type of the contacts the tests and the demo loader create) |

Changing a value is a deploy of that record (or Setup → Custom Metadata Types → LOBA Configuração da org → Manage
Records). Key stages for email urgency = Proposta + Negociar.

`LOBA_AC_Config` also carries a default per key in code, used only when a record is missing. The records are the
source of truth and the two are not the same everywhere: for `Campo_Valor` the code default is `Amount`, while the
record says `Total_Price__c`. Keep the records deployed, and read a value in the records, not in the code.

### Team view

The pipeline list shows the whole team's open deals («da equipa», each with its owner) only to a user who has the
custom permission `LOBA_AC_Ver_Equipa`, given by the permission set `LOBA_Assistente_Comercial_Equipa`. That
permission set is **assigned to nobody by default**, and View All Data does not count (every admin in the sandbox has
it): until someone gets it, every user sees only his own deals. To give a manager the team view, with Fábio's OK:

```powershell
sf org assign permset --name LOBA_Assistente_Comercial_Equipa --on-behalf-of <the manager's username> --target-org loba
```

The permission only widens the list from «mine» to «every deal I can see»: the records still follow LOBA's sharing
(the actions run in user mode).

### Where the code comes from

`loba-sandbox/` is a separate package directory (`sfdx-project.json`). Its classes are copies of the Lobite classes,
renamed `LOBA_X` → `LOBA_AC_X`, with these changes: stages, decision-maker role, client type and Business Hours from
the config; no Account record types or establishment type (accounts are found by name, labelled by Industry and
city); no risk level; the deal value from `Campo_Valor`. No class names `Total_Price__c` in static SOQL: the value
field is read by the name in `Campo_Valor`, so another value field is a change of that record, not of the code.

Reused from `force-app` through the manifest (new custom fields in the sandbox, nothing overwritten):
`Activity.LOBA_Resultado__c`, `Activity.LOBA_Plano_Semana__c`, `Contact.LOBA_Canal_Preferido__c`.

### Required fields of the org

The test data (`LOBA_AC_TestData`) and the demo data (`data/loba-sandbox/`) name no required field of LOBA's: before
an insert they read the object's describe and fill every field that is createable, not nillable and without a
default, with a value by type. That is how `Contact.NIF__c` (required in `agentsdev`) gets a value, and how another
org's required fields will. The record type of the contacts they create comes from the config key
`Tipo_Registo_Contacto_Cliente`, a record type DeveloperName (Contact has the record types `Client` and
`InternalUser` here; LOBA's employees are contacts too).

## Deploy, step by step (Windows PowerShell, repo root)

The Phase 1 branch `claude/project-thread-scdo3c` is merged (PR #42): don't check it out. Work on `main`, or in a git
worktree of your own when another session uses the folder (never switch branches in a shared folder).

```powershell
git pull                                                        # on main
# or, in a folder of your own next to the repo:
git fetch origin
git worktree add ..\LobiteOrg-loba -b loba/<topic> origin/main
```

### 0. The alias and the rep's Agentforce seat (once)

```powershell
sf org list                                  # find the agentsdev username (it may be listed under another alias)
sf alias set loba=<the agentsdev username>
sf org display --target-org loba             # must show lobacx--agentsdev
```

Every `…:loba…` npm script passes `--target-org loba`, so the alias must exist on each machine. The default org stays
LobiteOrg: never `sf config set target-org loba`.

The rep (and anyone who tries the agent in the panel) needs an **Agentforce seat**: the permission set
`CopilotSalesforceUser`, which uses a seat of the permission set licence Agentforce (Default). Without it the
Agentforce panel doesn't open, whatever our own permission sets say. Seats are given only by LOBA's admin: ask, don't
assign. Check (1 = has it; both students have `CopilotSalesforceUser`, checked 18 November):

```powershell
sf data query --query "SELECT COUNT() FROM PermissionSetAssignment WHERE PermissionSet.Name = 'CopilotSalesforceUser' AND Assignee.Username = 'fabio.lobatico26@loba.com.agentsdev'" --target-org loba
```

### 1. Optional: a separate Business Hours with the Portuguese holidays (only with LOBA's OK)

Nothing has to be created for Phase 1: `Horario_Empresa` is «Padrão», LOBA's existing Business Hours. «Padrão» has no
holidays, so every weekday counts as a working day. If LOBA agrees to a separate Business Hours, it is one record change
afterwards (`Horario_Empresa` = its name); until then skip this step.

No deploy and no script here: `Settings:BusinessHours` is one org-wide file, and deploying it would rewrite LOBA's
own hours and holidays, which the other groups share. LOBA's default Business Hours «Padrão» is **never touched**: no
change to its hours and no holiday linked to it.

1. Wait for LOBA's OK to a separate Business Hours (open question F2) and announce it in the groups' shared register.
2. Setup → Business Hours → New Business Hours: name `LOBA Portugal`, Active ticked, **«Use these business hours as
   the default» not ticked**, time zone (GMT+00:00) Western European Time (Europe/Lisbon), Monday to Friday 09:00 to
   18:00, Saturday and Sunday left blank (closed).
3. Setup → Holidays → New, once per holiday of the table below (the first ten: Recurring Holiday, yearly, on that day
   of that month).
4. On the «LOBA Portugal» page, Holidays related list → Add/Remove: link the 16 holidays to it, and **only to it**.

| Holiday                       | Date                    | Recurring |
| ----------------------------- | ----------------------- | --------- |
| Ano Novo                      | 1 January               | yearly    |
| Dia da Liberdade              | 25 April                | yearly    |
| Dia do Trabalhador            | 1 May                   | yearly    |
| Dia de Portugal               | 10 June                 | yearly    |
| Assunção de Nossa Senhora     | 15 August               | yearly    |
| Implantação da República      | 5 October               | yearly    |
| Dia de Todos os Santos        | 1 November              | yearly    |
| Restauração da Independência  | 1 December              | yearly    |
| Imaculada Conceição           | 8 December              | yearly    |
| Natal                         | 25 December             | yearly    |
| Sexta-feira Santa 2026 / 2027 | 2026-04-03 / 2027-03-26 | no        |
| Páscoa 2026 / 2027            | 2026-04-05 / 2027-03-28 | no        |
| Corpo de Deus 2026 / 2027     | 2026-06-04 / 2027-05-27 | no        |

Check (read-only): the first query must show «Padrão» (still the default) and «LOBA Portugal»; the second, 16.

```powershell
sf data query --query "SELECT Name, IsDefault, IsActive, TimeZoneSidKey FROM BusinessHours" --target-org loba
sf data query --query "SELECT COUNT() FROM Holiday" --target-org loba
```

**Without «LOBA Portugal»** (no OK yet, or `Horario_Empresa` names hours that don't exist) the agent falls back to
the org's default Business Hours. It keeps working, but «Padrão» has no holidays, so it treats every weekday as a
working day: «o mais cedo possível», the greeting's moment and the holiday warning on a new task, meeting or new date
know no Portuguese holiday until this step is done.

`scripts/loba-sandbox/fundir_sandbox.py` (merge a retrieved Business Hours file with Lobite's, for a Settings deploy)
is not part of this guide: it is kept only for an org of our own, where no one else's hours are at stake.

### 2. Compile, deploy and test the code

The three new fields and `LOBA_AC_Campos` are already in the sandbox (deployed 18 November, assigned to the deploying
user), so `deploy:loba-campos` is only for a new org. The route that works today:

```powershell
npm run validate:loba-compilar   # dry run, no tests: 72 of 72 components compile, the agent bundle included
npm run deploy:loba-sem-testes   # needs Fábio's OK
npm run test:loba                # our 22 test classes with coverage, run in the org afterwards
```

Why the fields come first in a new org: a field created by a deploy is hidden from every profile, the System
Administrator included, until a permission set gives it. The tests run as you and read those fields, so you need
`LOBA_AC_Campos`. If `sf org assign permset` says it is already assigned, that is fine.

**`validate:loba` and `deploy:loba` (with tests) cannot pass yet, and not because of our code.** Any deploy that runs
tests first compiles every trigger of the org, and three of LOBA's own are broken in this sandbox:
`HubReportRequestDevTeam1`, `2` and `3` (on `Hub_Report_Request__e`) need `HubReportRequestHandler` →
`HubOrgConnectionService`, which names the object `EnvironmentHubMember`, and that object does not exist in a sandbox.
The run stops with those three errors and 0 tests run (so every class shows 0 % coverage: ignore that number). It hits
every group that deploys with tests.

**Action: ask LOBA's admin** to deactivate or fix `HubReportRequestDevTeam1/2/3` in `agentsdev`. Only then do
`validate:loba` and `deploy:loba` work. Never ours to do: they are LOBA's components.

Three holiday tests depend on the org and say so in a comment: with no Holiday rows (LOBA today)
`LOBA_AC_FeriadosTest.shouldFindNoHoliday_WhenTheOrgHasNone` runs for real, while
`LOBA_AC_DataHoraTest.shouldSkipTheOrgsOwnHoliday_WhenItsBusinessHoursHasOne` and
`LOBA_AC_UtilizadorAtualTest.shouldSayTodayIsAHoliday_WhenTheOrgsBusinessHoursHasOne` return early (the rule itself
is tested with fixed holidays). A holiday is a weekday the Business Hours normally opens and that has no working time
at all: a half-day is not one.

### 3. Publish and activate the agent (Fábio runs these)

```powershell
sf agent validate authoring-bundle --api-name LOBA_Assistente_Comercial --target-org loba
sf agent publish authoring-bundle --api-name LOBA_Assistente_Comercial --target-org loba
```

Then Setup → Agentforce Agents → Assistente Comercial LOBA → Activate.

### 4. Permissions

```powershell
npm run deploy:loba-agente
sf org assign permset --name LOBA_Assistente_Comercial --name LOBA_Assistente_Comercial_Agente --on-behalf-of fabio.lobatico26@loba.com.agentsdev --target-org loba
```

`LOBA_Assistente_Comercial` gives the Apex actions, the config and the three fields; `LOBA_Assistente_Comercial_Agente`
gives the agent in the panel (it can only be deployed after the publish). The Agentforce seat is step 0; the team
view (`LOBA_Assistente_Comercial_Equipa`) is given to nobody here.

### 5. Demo data

```powershell
npm run data:loba
```

Removes the earlier demo records (only accounts whose Account Site is `[Demo Assistente Comercial]`) and creates 6
fictional client accounts, 9 contacts (`@exemplo.invalid`), 10 open deals (on the Opportunity record types and stages the rep can use, read from the org and the config), decision
makers, tasks, meetings (yesterday's without Resultado) and 4 client emails, all owned by the rep, with dates from the
day it runs. Run it again on demo day. Announce the load in the shared register first: LOBA's own Opportunity
notification flows may fire on new deals.

The deals are loaded with Amount. `Total_Price__c` is LOBA's formula (hours × hourly rate × (1 − discount) + on-site
cost + the «bolsa»), and it is **not** empty or 0 on a deal without hour lines: LOBA's defaults can give it the bolsa
alone (1 500 €). After the load, compare Amount and `Total_Price__c` on the 10 demo deals; if they differ, set the
record `Campo_Valor` to `Amount` for the demo (one record, no code change).

## Try it (as the rep, Agentforce panel in Lightning)

- «Olá» → greeting by name, one question.
- «Quais são as minhas oportunidades deste trimestre?» → cards, «Por fase», total, weighted forecast.
- «Quantas oportunidades tenho em Proposal e quanto valem?»
- «Resume-me o negócio Atlântico · Sales Cloud e CPQ» (or «resume esta oportunidade» on its page).
- «Que emails devo responder primeiro?» → Marta Correia first (decision-maker, proposal stage, urgent).
- «Como vai a minha semana?» → asks about yesterday's meetings; «sim» / «não fui».
- «Liga à Sofia Antunes amanhã às 10h» → summary → «ok».
