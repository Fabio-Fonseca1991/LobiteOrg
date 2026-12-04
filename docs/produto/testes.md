# How the product is tested

For whoever changes the package's Apex or checks a release. The product's tests run in an empty scratch org, so nothing in them may depend on a client's fields, stages or products.

Terms used here. **Scratch org**: a short-lived Salesforce org made from a definition file. **Fixture**: metadata that exists only to let a test or an observation see how the platform behaves (a validation rule, a flow, an approval process); it never ships. **User-mode journey**: a check-only run in a client's org that walks the whole proposal journey as a real user.

## Run the Apex tests in a scratch org

1. Create the org from the package's own definition (Developer edition, Quote and Enhanced Email enabled):

   ```
   sf org create scratch --definition-file config/loba-agentes-scratch-def.json --alias pacoteTeste --duration-days 7 --set-default
   ```

2. Deploy the three packages' folders, then the fixtures:

   ```
   sf project deploy start --source-dir loba-agentes/base --source-dir loba-agentes/assistente-comercial --source-dir loba-agentes/gestor-propostas --target-org pacoteTeste --wait 30
   sf project deploy start --source-dir test-fixtures --target-org pacoteTeste --wait 30
   ```

3. Give the org's own user the field access the tests need (without it the sales agent's tests fail in their setup with «fields being inaccessible»: the scratch org's administrator has no access to the packages' and the fixtures' custom fields until a permission set gives it):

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
- **The tests pass however the packages came into the org** (since 0.5.0; «The states the tests are proven in», below). An install switches the base's custom permission `LOBA_AC_Ver_Equipa` and the packages' field access on in profiles: for administrators only in System Administrator, for all users in every profile, and the build of an agent package installs the base for all users. Before 0.5.0 that failed the sales agent's validated build and 3 to 6 tests in an installed org. Now a test whose premise is «this user lacks it» checks the premise first (`LOBA_AC_TestPerfis.profileGrants`, `profileEdits`, `profileReads`): where it holds (a source deploy, the base's own build) the test proves the refusal, where the install gave it the test proves the access instead. A test that needs an administrator without the team view sets the base's test-only switch `LOBA_AC_Equipa.teamViewForTests = false`; outside tests it is always null and the platform decides. So the strict form of those tests runs only where nothing is installed: the base's own build and the empty orgs of «Prove that each package stands alone».
- **The tests ignore the org's own settings records** (since 0.5.0). Under test, `LOBA_AC_Config`, `LOBA_AC_FontePlano` and `LOBA_AC_ModelosPromptRegisto` read no custom metadata records unless a test turns `useOrgRecords` on; the tests that prove those queries do, and compare with what the org holds. A test that needs a setting puts it with `LOBA_AC_Config.overrides`. Before 0.5.0 an org seeded with six settings failed 41 tests.
- **A test that reads a day or a time sets the zone it expects**: `LOBA_AC_Config.overrides.put(LOBA_AC_Config.TIME_ZONE, 'Europe/Lisbon')`. Since 0.5.0 every action reads days and times in the zone of the setting `Fuso_Horario`, or else the user's own (`LOBA_AC_DataHora.zone()`), and whoever runs the tests has a zone of his own (America/Los_Angeles in a scratch org). The test users of `LOBA_AC_TestData` are in Lisbon, so inside their `System.runAs` nothing needs setting.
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

  What they prove, in short: with the switch off the three actions read nothing (the query counter does not move); every operator and token of the filter language is accepted on the types it allows and refused on the others; text such as `x' OR Id != null` never reaches the query text and a row can never return another user's record; an invalid row is reported and the others still run; the placement rules (R1 to R22 of `planeador.md`) on plans built by hand with no data; the schedule writes the right fields and never `Type`; a cancel deletes only what the token names and the rep did not change. The last run of that command (417 tests, 0 failures, in `pacoteTeste2`, 2026-12-02) and the planner classes' coverage (the lowest, `LOBA_AC_PlanoFontes`, 93 %: its catch blocks for a query that fails at run time cannot be provoked with standard objects); **run them again before a build**, because a scratch org may hold an older copy of a file than the tree.

  Things a test of this part has to know. A planner read needs a user: run it inside `System.runAs` of the rep (`LOBA_AC_TestData.createUser('Standard User', 'LOBA_Assistente_Comercial')` plus `LOBA_AC_TestData.grantActivities(user.Id)`), or it finds nothing. `LOBA_AC_PlanoTestApoio.rep()` returns the newest test user, so after making a second user capture the rep first. A cancel token records the running user: build it inside the rep's `System.runAs`. Describe says a standard object is accessible even to a user without the permission set, so a test can prove a refusal at field level only. A new class needs its `.cls-meta.xml` or it is never deployed.

## Prove that each package stands alone

Since 0.5.0 the product is three packages (`pacote.md`): the base, and one per agent, each needing only the base. The run above has all three in one org, so it cannot see a class of one agent that leans on the other. Before a release, also run these in **empty** scratch orgs (no fixtures, as the package build has none):

| Org holds                         | Source folders                                                                  | Permission set to assign first | How                                       | Result on 2026-12-04 (final source) |
| --------------------------------- | ------------------------------------------------------------------------------- | ------------------------------ | ----------------------------------------- | ----------------------------------- |
| The base alone                    | `--source-dir loba-agentes/base`                                                | none                           | check-only deploy that runs its tests     | 13 classes, 193 tests, 0 failures   |
| Base + sales agent (no proposals) | `--source-dir loba-agentes/base --source-dir loba-agentes/assistente-comercial` | `LOBA_AC_Campos`               | deploy, assign, then run the local tests  | 56 classes, 787 tests, 0 failures   |
| Base + proposals agent (no sales) | `--source-dir loba-agentes/base --source-dir loba-agentes/gestor-propostas`     | none                           | check-only deploy that runs its tests     | 62 classes, 872 tests, 0 failures   |

A check-only deploy saves nothing: `sf project deploy validate --source-dir … --test-level RunSpecifiedTests --tests <every *Test class of those folders> --target-org <empty org> --wait 90`. The sales agent's tests need `LOBA_AC_Campos` on whoever runs them (as its package build gives it through `apexTestAccess`), and a permission set can be assigned only once it is deployed, so that row is a real deploy (`sf project deploy start … --test-level NoTestRun`), `sf org assign permset --name LOBA_AC_Campos`, then `sf apex run test --test-level RunLocalTests --code-coverage`. Without the set, those tests fail on the fields they cannot read («No such column 'LOBA_Canal_Preferido__c'», «fields being inaccessible on Sobject Event»; seen on 2026-12-04). A deploy that fails to compile there names the class that reaches into the other agent: move the shared piece to the base, never copy it. A test that fails only there usually asks for something only the other agent has (a field, a permission set by name).

Two orgs are enough: the base alone and then base + sales agent in one, base + proposals agent in the other. A Developer Edition Dev Hub allows 3 scratch orgs at a time and 6 new ones a day.

## The states the tests are proven in

A package's tests meet four different orgs, and before 0.5.0 their results differed between them (the bullets under «Notes» above say why). Before a release, all tests of the base and of each agent pass, 0 failures, in each:

| State                                                                                                     | Why it matters                                                                                     | Result for 0.5.0             |
| --------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------- | ---------------------------- |
| Nothing installed: each agent with the base, from source, in an empty scratch org («Prove that each package stands alone») | The only state where the tests guarded by `LOBA_AC_TestPerfis` prove the refusal itself            | 193 tests (base alone), 787 (base + sales agent) and 872 (base + proposals agent), 0 failures |
| The base installed **for all users**, each agent deployed over it                                         | The state an agent package's own build runs its tests in                                           | 787 tests (base + sales agent) and 872 (base + proposals agent), 0 failures |
| The packages installed **for administrators only**                                                        | A client's install (the CLI's default)                                                             | 1 466 tests (193 base, 594 sales agent, 679 proposals agent), 0 failures: the three release builds installed in an empty scratch org |
| An upgrade from 0.4.0, with settings records of the three types and the team set on whoever runs the tests | A client that configured the product and upgrades                                                 | 1 466 tests, 0 failures, after the three release builds were installed over 0.4.0.2; nothing lost (`pacote.md`) |

Counts in this file are test methods, as a deploy reports them. The summary of `sf apex run test` (`testsRan`) also counts each class's `@testSetup` method, so it reads higher: 812 for the 787 tests of base + sales agent.

The second row is a scratch org where the base's last build was installed for all users (`sf package install … --security-type AllUsers`), and a check-only deploy, as above, of the new source of the base and of one agent over it. The fourth row is the upgrade proof of `pacote.md` («Upgrade an org from 0.4.0»): 0.4.0.2 installed for administrators only, settings records of the three types, the five permission sets assigned to whoever runs the tests and values in the three fields, the team permission switched off in the System Administrator profile, then the three release builds (the base with `DeprecateOnly`), and all tests after the last install. Each row runs in its own scratch org; four rows fit in one evening with the Dev Hub's 3 scratch orgs at a time.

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

**The sales assistant's template (tools only, 2026-12-04).** What was run, from the product repo, with the original client's repo (`migrateTeste1`) as a read-only source:

| Check | Command (short) | Result |
| ----- | --------------- | ------ |
| Generator self-test | `python -I scripts/produto/gerar_agente.py --selftest` | `selftest: OK` (new cases: planner setting «Sim», «sim», «Não», empty, none, no `--config`; an unreferenced capability is not asked for; inline texts; `#{{nao}}`, `#{{nao_obrigado}}`, `#{{sim_simples}}`; markers) |
| Byte for byte | generate `agente-comercial.agent` with a values file holding the original script's words (kept outside the repo: it holds a client's words) and `--config` its `customMetadata`, then `--check` against that script | exit 0, 0 differing lines; `filecmp` identical; SHA-256 `c3babb33…e77b` on both, 2 682 lines |
| Planner off | same, with `Capacidade_Planeador` empty and with «Não» | planner region gone (1 mention left, in the client's header comment); 8 routes, each with exactly one `available when` line (11 with the planner on); 1 919 lines |
| Lint | `python -I specs/conversas/lint_agent.py <output>` on the planner-on, planner-off and neutral-example outputs (on and off) | 0 findings each |
| Proposals unchanged | the proposals template and the client's values, `--check` against its script, with the 0.5.0 generator (`git show 165bee7:scripts/produto/gerar_agente.py`) and with this one | both exit 0; the two generated files have the same SHA-256 |
| Validate | `sf agent validate authoring-bundle` in the scratch org | **not proven**: the call timed out on the network (`fetch failed`, connect timeout) twice for each of the two bundles; repeat it from a network that reaches the Agentforce service |

## State on 2026-11-25

Package and fixtures together, one class at a time: 1 093 tests pass, 95 % coverage (run `707RK0000BaiL5e`, the evening of 2026-11-25, with the source of 0.3.0; 1 052 that afternoon for 0.2.0, run `707RK0000BafYKd`; 1 036 that morning, run `707RK0000Bab2UZ`). The asset action (`LOBA_PR_AtivosNegocio`, `LOBA_PR_AtivosNegocioLeitura`) reaches 85 % and 87 % from the package tests alone and 96 % with the fixture test `LOBA_Fixture_AtivosTest`, because an empty org has no lookup to Asset on its deal lines. The successful approval calls of `LOBA_PR_AprovacaoPlataforma` likewise run only against the fixture approval process.
