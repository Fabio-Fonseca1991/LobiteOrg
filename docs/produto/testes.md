# How the product is tested

For whoever changes the package's Apex or checks a release. The product's tests run in an empty scratch org, so nothing in them may depend on a client's fields, stages or products.

Terms used here. **Scratch org**: a short-lived Salesforce org made from a definition file. **Fixture**: metadata that exists only to let a test or an observation see how the platform behaves (a validation rule, a flow, an approval process); it never ships. **User-mode journey**: a check-only run in a client's org that walks the whole proposal journey as a real user.

## Run the Apex tests in a scratch org

1. Create the org from the package's own definition (Developer edition, Quote and Enhanced Email enabled):

   ```
   sf org create scratch --definition-file config/loba-agentes-scratch-def.json --alias pacoteTeste --duration-days 7 --set-default
   ```

2. Deploy the package, then the fixtures:

   ```
   sf project deploy start --source-dir loba-agentes --target-org pacoteTeste --wait 30
   sf project deploy start --source-dir test-fixtures --target-org pacoteTeste --wait 30
   ```

3. Give the org's own user the field access the tests need (without it about 45 tests fail in their setup with «fields being inaccessible»: the scratch org's administrator has no access to the package's and the fixtures' custom fields until a permission set gives it):

   ```
   sf org assign permset --name LOBA_AC_Campos --target-org pacoteTeste
   sf org assign permset --name LOBA_Fixture_Ativos --target-org pacoteTeste
   ```

4. Run every local test with coverage:

   ```
   sf apex run test --test-level RunLocalTests --code-coverage --result-format human --target-org pacoteTeste --wait 60
   ```

   One class on its own: `sf apex run test --class-names LOBA_PR_PedidoTest --target-org pacoteTeste --code-coverage --result-format human --wait 20`.

Notes:

- Each class should reach at least 85 % coverage, and aim for 90 %. The fixture classes are the exception (see below).
- A test class is named after the class it tests plus `Test`; a test method is named `shouldX_WhenY` and uses the `Assert` class. `LOBA_PR_FundacoesTest` is the integration test of the foundations (the token, the error wording, the rehearsal, the field-value reader and the configuration agreeing with each other).
- Test data comes from `LOBA_AC_TestData` and `LOBA_PR_TestData` (standard objects and fields only, the standard price book, a Standard User for the rep). A test that needs a client's word sets it with `LOBA_AC_Config.overrides.put(key, value)`.
- The tests run one class at a time. Many of them insert entries in the standard price book, and classes that run side by side lock each other's rows there: a full run on a quiet org failed 4 of 441 tests with `UNABLE_TO_LOCK_ROW` on 2026-11-24, each of which passed alone. So the scratch definition switches parallel testing off (`apexSettings.enableDisableParallelApexTesting`), which is also the org a package version is built and tested in, and the fixtures carry the same setting (`test-fixtures/main/default/settings/`) for a scratch org made from another definition. In a client org that runs tests in parallel the same failure can appear: run the failed class again on its own.
- The delete and the list of tasks share their test data (`LOBA_AC_ApagarDados`: a rep with three tasks and two meetings). After changing any of `LOBA_AC_ApagarAtividade`, `LOBA_AC_ApagarRegras`, `LOBA_AC_AgendaProcura`, `LOBA_AC_ConsultarAgenda` or `LOBA_AC_CalendarSelector`, run their five test classes together: `sf apex run test --class-names LOBA_AC_ApagarAtividadeTest --class-names LOBA_AC_ApagarRecusasTest --class-names LOBA_AC_ApagarRegrasTest --class-names LOBA_AC_AgendaProcuraTest --class-names LOBA_AC_ConsultarAgendaTest --target-org pacoteTeste --code-coverage --result-format human --wait 30`.
- A test that needs a rep who cannot see another user's record cannot rely on the scratch org's sharing, which is public read and write for deals and quotes. Make the record unavailable another way (for example a closed stage, or a field the rep cannot edit).
- **The week planner's tests** (version 0.4.0) are many classes that share one support class, `LOBA_AC_PlanoTestApoio` (a test-only class of the package: a rep with the permission set, a second user, accounts with or without coordinates, deals, tasks and events). They use standard objects and fields only and the package's own fields, put source rows in with `LOBA_AC_FontePlano.recordsOverride` (a test cannot create custom metadata) and settings with `LOBA_AC_Config.overrides`, so they pass in an org that holds only the folder `loba-agentes`. After changing any planner class, run all of them together, in one command (parallel testing is off in the scratch org's definition, so they do not lock each other):

  | Part                                             | Test classes                                                                                                                                                                                              |
  | ------------------------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
  | Settings and week                                | `LOBA_AC_PlanoConfigTest`, `LOBA_AC_PlanoJanelaTest`, `LOBA_AC_FontePlanoTest`, `LOBA_AC_ConfigTest`                                                                                                      |
  | Source rows (the filter language and its safety) | `LOBA_AC_FiltroPlanoTest`, `LOBA_AC_FiltroPlanoLinhasTest`, `LOBA_AC_PlanoCondicaoTest`, `LOBA_AC_PlanoCaminhoTest`, `LOBA_AC_PlanoValorTest`, `LOBA_AC_PlanoFontesTest`, `LOBA_AC_PlanoFontesRegrasTest` |
  | Placement                                        | `LOBA_AC_PlanoSemanaTest`, `LOBA_AC_PlanoFactosTest`, `LOBA_AC_PlaneadorSemanaTest`, `LOBA_AC_PlanoPercursoTest` (the whole path)                                                                         |
  | The three actions and the text                   | `LOBA_AC_PlanearSemanaTest`, `LOBA_AC_PlanoSemanaTextoTest`, `LOBA_AC_AgendarSemanaTest`, `LOBA_AC_AnularPlanoTest`, `LOBA_PR_PedidoTest` (the token kind `anularplano`)                                  |
  | Self-check                                       | `LOBA_AC_VerificarPlanoTest`, `LOBA_AC_VerificarConfigTest`, `LOBA_AC_VerificarCapacidadesTest`                                                                                                           |

  ```
  sf apex run test --class-names LOBA_AC_PlanoConfigTest --class-names LOBA_AC_PlanoJanelaTest --class-names LOBA_AC_FontePlanoTest --class-names LOBA_AC_ConfigTest --class-names LOBA_AC_FiltroPlanoTest --class-names LOBA_AC_FiltroPlanoLinhasTest --class-names LOBA_AC_PlanoCondicaoTest --class-names LOBA_AC_PlanoCaminhoTest --class-names LOBA_AC_PlanoValorTest --class-names LOBA_AC_PlanoFontesTest --class-names LOBA_AC_PlanoFontesRegrasTest --class-names LOBA_AC_PlanoSemanaTest --class-names LOBA_AC_PlanoFactosTest --class-names LOBA_AC_PlaneadorSemanaTest --class-names LOBA_AC_PlanoPercursoTest --class-names LOBA_AC_PlanearSemanaTest --class-names LOBA_AC_PlanoSemanaTextoTest --class-names LOBA_AC_AgendarSemanaTest --class-names LOBA_AC_AnularPlanoTest --class-names LOBA_PR_PedidoTest --class-names LOBA_AC_VerificarPlanoTest --class-names LOBA_AC_VerificarConfigTest --class-names LOBA_AC_VerificarCapacidadesTest --target-org pacoteTeste --code-coverage --result-format human --wait 30
  ```

  What they prove, in short: with the switch off the three actions read nothing (the query counter does not move); every operator and token of the filter language is accepted on the types it allows and refused on the others; text such as `x' OR Id != null` never reaches the query text and a row can never return another user's record; an invalid row is reported and the others still run; the placement rules (R1 to R22 of `planeador.md`) on plans built by hand with no data; the schedule writes the right fields and never `Type`; a cancel deletes only what the token names and the rep did not change. The last run (497 tests of the planner and its neighbours, 0 failures, in `pacoteTeste2`) and the planner classes' coverage (the lowest, `LOBA_AC_PlanoFontes`, 93 %: its catch blocks for a query that fails at run time cannot be provoked with standard objects); **run them again before a build**, because a scratch org may hold an older copy of a file than the tree.

  Things a test of this part has to know. A planner read needs a user: run it inside `System.runAs` of the rep (`LOBA_AC_TestData.createUser('Standard User', 'LOBA_Assistente_Comercial')` plus `LOBA_AC_TestData.grantActivities(user.Id)`), or it finds nothing. `LOBA_AC_PlanoTestApoio.rep()` returns the newest test user, so after making a second user capture the rep first. A cancel token records the running user: build it inside the rep's `System.runAs`. Describe says a standard object is accessible even to a user without the permission set, so a test can prove a refusal at field level only. A new class needs its `.cls-meta.xml` or it is never deployed.

## What the fixtures are for

`test-fixtures/` is a source folder outside the package directory. It deploys only to a scratch org and is never part of a package version or of a client deploy. It exists because some platform behaviour cannot be assumed: it has to be observed, and later guarded by a test. Examples, each recorded in `propostas-escrita.md` under «Mechanisms proven»: a rollback discards a queued job, an inserted record and what a trigger did; how a validation rule, a flow's custom error and a flow fault arrive; what an approval process answers to a submitter, an administrator and a stranger; a Visualforce page rendered to PDF from an invocable.

Rules the fixtures follow:

- Everything is named `LOBA_Fixture_*`, and a fixture that changes how a record saves does nothing unless the Quote's name is exactly its marker.
- No user or record Id is written in a fixture.
- Fixture classes do not reach the coverage bar (a render to PDF throws inside a test, so that path can only be observed in a real transaction). They never ship.
- A second real user for an observation needs a free licence: create it with `sf org create user` and assign the fixture permission set.

## The user-mode journey in a client org

A scratch org cannot show what a client's own org does: its approval process, its validation rules and flows, the field access of its reps, whether its automation sends email. For that the journey test is a throwaway `@IsTest` class that walks the whole proposal journey with every read and write in user mode, reports through `Assert.fail(text)`, and is run as a **check-only deploy** that runs only that class. A check-only deploy saves nothing, and the test rolls back what it created. It runs once per kind of user (a rep, an administrator) and also on the other user's records.

It is run only with the owner's explicit approval for that org. The class and its results are kept in the client's repo, not here, because they name that client's own fields and rules; the product repo keeps only what the run taught about the platform, in `propostas-escrita.md`.

## The conversation checks

Apex tests cannot show what the model does with an action's answer, which route the router takes, or whether a save happened in the right turn. Those are checked by scripted conversations, in the client's org, on that client's test deals.

| Tool                                                                                                        | What it checks                                                                                                                                                                                                                                                                                                                                                                                                                                                                             | Needs an org |
| ----------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ------------ |
| `specs/conversas/lint_agent.py <file.agent>` (`--selftest` runs 24 small scripts through the rules, no org) | The script's safety rules, read from the text: no tool saves a review or holds a `confirmar`, every save (and every run with `confirmar = True`) is bound to the yes key and the turn after its review, a delete runs only after a bare «sim», the same action is defined the same way in every area, no route description quotes words, a `run` outside `before_reasoning` only reads. It does **not** catch a negative list in a route description («Não inclui …»): avoid those by hand | No           |
| `scripts/produto/gerar_agente.py … --check`                                                                 | The script in the client's repo is what the template and the values generate                                                                                                                                                                                                                                                                                                                                                                                                               | No           |
| `specs/conversas/run.py <cases.json> <out.json> --live --org <alias> --bundle <agent>`                      | The draft, as the logged-in user, with real actions: per turn the route, the actions, the writes and the reply                                                                                                                                                                                                                                                                                                                                                                             | Yes          |
| The same with `--published --org <rep alias>`                                                               | The published, active agent as a rep: formatting, record cards, the rep's field access, approval and PDF steps                                                                                                                                                                                                                                                                                                                                                                             | Yes          |
| Either, with `--inputs`                                                                                     | Keeps every input of each action call in the output, except the token: what the model sent to a tool (the comment of a rejection, the lines of a proposal). A case can ask for it with `called_with` (an action and the input values one of its calls must carry; `modo` is checked without the flag). The output holds the user's words: keep it out of the repo                                                                                                                          | Yes          |

How to run them so they mean something:

1. Cases live in the client's repo: single turns (every route and every refusal), conversations that must not save (a «não», a thanks, a correction, another subject, a late yes), conversations that save (one per story). The first client's files are the worked example.
2. Conversations that save run on test deals created by a script, one story at a time. Read every reply, then read the records in Salesforce: the pass mark only says which actions ran.
3. Run in one stream, one agent at a time. Several hundred conversations in an hour blocked a live agent for ten minutes in Lobite, and about 130 in an hour, in up to three streams, blocked both agents in Lobauto on 2026-11-26.
4. A case that depends on a record's state (a proposal waiting for approval) is run only after checking that state: a scripted «sim» approves whatever the agent offers.
5. Rebuild the test deals between rounds and clean them at the end; the cleanup script must put back what the client's automation moved (stock, orders, contracts).
6. A draft run without `--live` simulates the actions and invents their outputs: it proves the routes and the calls, not records. Read the replies before trusting a count, and prove records on the published agent as the rep.
7. To show that an edit is what changed an answer, run the same cases on the committed script too: `git worktree add --detach <dir> HEAD`, run from inside it, remove it afterwards.
8. What the model chooses is proven on the published agent, not on the draft. On 2026-11-26, with the same script, the draft passed the reason of a rejection to the review tool (3 of 3) and the published agent listed the approvals and then asked for a reason the message already carried (3 of 3). The draft proves what the script does (routes, stamps, hand-overs, the actions the script runs itself); for the rest, read the inputs of a published run (`--inputs`).

Each tool with a `--selftest` (`run.py`, `gerar_agente.py`, `propor_config.py`) checks itself without an org.

## State on 2026-11-25

Package and fixtures together, one class at a time: 1 093 tests pass, 95 % coverage (run `707RK0000BaiL5e`, the evening of 2026-11-25, with the source of 0.3.0; 1 052 that afternoon for 0.2.0, run `707RK0000BafYKd`; 1 036 that morning, run `707RK0000Bab2UZ`). The asset action (`LOBA_PR_AtivosNegocio`, `LOBA_PR_AtivosNegocioLeitura`) reaches 85 % and 87 % from the package tests alone and 96 % with the fixture test `LOBA_Fixture_AtivosTest`, because an empty org has no lookup to Asset on its deal lines. The successful approval calls of `LOBA_PR_AprovacaoPlataforma` likewise run only against the fixture approval process.
