# LOBA Agentes · release notes

Newest first.

## Unreleased: tools (0.5.1, not released)

Tools and docs only: **no package changes**, no new package version, nothing to install or upgrade in a client org.

- **The sales assistant has a template and a generator, as the proposals agent has** (review item F5 of `revisao-arquitetura-2026-12-04.md`). `docs/produto/modelos/agente-comercial.agent` is the sales script with every client word turned into a value (`{{empresa}}`, `{{agente_nome}}`, the examples the instructions quote), prose blocks (`#{{bloco …}}`) and three capability switches (`planeador`, `apagar`, `outro_agente`). With it come `agente-comercial.valores.json` (a neutral pt-PT example) and `agente-comercial.bundle-meta.xml`. Each org's sales script is generated and checked (`--check`) instead of copied by hand from another client's (about a day's work).
- **`scripts/produto/gerar_agente.py`**: the capabilities a template names are the only ones looked up (the proposals agent's output is unchanged); `planeador` follows the setting `Capacidade_Planeador`, where only the value «Sim» counts as on (a «Não» used to count as on for any setting with a value); `apagar` and `outro_agente` come from the values file; inline texts `{{?capacidade|texto}}` and `{{?!capacidade|texto}}`; the directives `#{{sim_simples}}` (a bare sim also sets `sim_turno`, what lint rule R10 asks of a delete), `#{{nao}}` and `#{{nao_obrigado}}` (the short no, and a thanks counted as one), with defaults; `"sim_mais"` for a client's own yes words; the `# bloco:` marker comments are left out of the output unless the values file says `"manter_marcas": true`.
- **Proof:** generated from the original script's own words, the template gives that script **byte for byte** (2 682 lines, same SHA-256, 0 differing lines); with the planner off the script has 8 routes instead of 11, each with one `available when` line, and the lint reports 0 findings; the proposals agent's script is identical to what the 0.5.0 generator gives (`testes.md`).

## 0.5.0 (released 2026-12-04): three packages

The product is now three packages instead of one, so that a client who buys one agent does not install the other (Fábio, 2026-12-04). Before the release, a review of the three packages (security and access, Apex reliability, tests and docs: `revisao-arquitetura-2026-12-04.md`) found the faults that this version fixes, listed under «Fixed before the release». They change what some actions find or answer, and one permission set's access, never an action's inputs or outputs, so an org's agent scripts and settings stay as they are.

| Package                     | Build      | Subscriber version | Alias                                | Coverage |
| --------------------------- | ---------- | ------------------ | ------------------------------------ | -------- |
| `LOBA Agentes Base`         | 0.5.0.3    | `04tak000000zQVRAA2` | `LOBA Agentes Base@0.5.0-3`        | 94 %     |
| `LOBA Assistente Comercial` | 0.5.0.2    | `04tak000000zQaHAAU` | `LOBA Assistente Comercial@0.5.0-2` | 96 %   |
| `LOBA Gestor de Propostas`  | 0.5.0.3    | `04tak000000zQYfAAM` | `LOBA Gestor de Propostas@0.5.0-3` | 95 %     |

Git tag `loba-agentes-0.5.0`. What is in each, how to build them and how to install them: `pacote.md` and `instalar-num-cliente.md` (section 2). The other 0.5.0 builds stay betas and are never released: the morning's rehearsals built without validation (base 0.5.0.1, sales agent 0.5.0.1, proposals agent 0.5.0.1 and 0.5.0.2) and base 0.5.0.2 (`04tak000000zK9tAAE`), built before the review's fixes.

### The split

- **`LOBA Agentes Base` is the old package "LOBA Agentes"** (same package id, renamed), reduced to what both agents use: 15 classes with their tests, the settings type `LOBA_Config_Org__mdt`, the contact field `LOBA_Canal_Preferido__c`, the team permission (`LOBA_AC_Ver_Equipa` and the permission set `LOBA_Assistente_Comercial_Equipa`, relabelled «LOBA Agentes (equipa)»).
- **`LOBA Assistente Comercial`** (new package) took the sales agent: 45 classes with their tests, 203 labels, the planner's and the prompt templates' settings types, the two Activity fields, `LOBA_Assistente_Comercial` and `LOBA_AC_Campos`.
- **`LOBA Gestor de Propostas`** (new package) took the proposals agent: 35 classes with their tests, 230 labels (four of them new, for the PDF below), `LOBA_Gestor_Propostas` and `LOBA_Leitura_Propostas`.
- **The two proposals permission sets also open the greeting action** (`LOBA_AC_UtilizadorAtual`, now a class of the base). Before, a rep got it through the sales agent's set; a proposals-only org has no such set.
- **No class was renamed.** A class of the base is still called `LOBA_AC_…` or `LOBA_PR_…`; the folder says where it lives.
- Test code only: `LOBA_AC_TestData.newContact` writes the contact's channel only when the running user may edit that field, so the base's and the proposals agent's tests run without the sales agent's field permission set; new `LOBA_AC_EquipaTest` in the base.
- Tools and docs: `scripts/produto/rotulos.py` knows the three label files (`--pacote`, `move`, and a check that refuses a label used from the wrong package or present in two); the repo folder is `loba-agentes/base`, `loba-agentes/assistente-comercial`, `loba-agentes/gestor-propostas`.

### Fixed before the release

- **The name search finds a record written without its accents among everything the rep can see** (`LOBA_AC_Pesquisa`). SOQL's `LIKE` ignores case but not accents, so a name typed without them («vila gale», «optica goncalves») was compared only over the first 500 open deals or accounts by name: in an org with more, the agent answered «não encontrei» for a record the rep can see. The query now also looks for each term with every letter an accent can change as a one-character wildcard, and for its words in any order. Every name-based action goes through this search (summaries, tasks, proposals, the PDF).
- **The emails to answer keep the newest** (`LOBA_AC_EmailSelector`). The selector read the oldest 200 unanswered client emails of the period, so in a busy mailbox this morning's urgent email was the one left out.
- **A proposal's PDF is never handed over once it no longer matches the proposal** (`LOBA_PR_Pdf`). A PDF is out of date when its total differs from the proposal's or a line changed after it; a change of status alone does not count. The agent then warns not to send it and, where the org can generate, offers a new one; «gera o PDF» makes a new document and keeps the old one as the record of what was sent. Before, once a proposal had a PDF, the agent always showed it and refused to make another, so after a renegotiation it handed over the old numbers.
- **Days and times are read in the one zone the org configures** (`LOBA_AC_DataHora` and the actions that call it). Half of the actions wrote and read times in Lisbon, hard-coded, and took «today» from the running user's zone. Now every action uses the setting `Fuso_Horario`, or else the user's own zone, as the newer actions already did. In an org whose setting is blank and whose reps are in Lisbon nothing changes. `lisbon()`, `lisbonDay()` and `lisbonTime()` stay as aliases, because during an upgrade the agents' 0.4 classes still call them.
- **`LOBA_Gestor_Propostas` holds every action of the proposals agent.** It lacked the two read actions («LOBA Listar propostas», «LOBA Ler proposta»), so a rep who had only that set lost them without a word. `LOBA_Leitura_Propostas` stays for people who only read proposals.
- **The tests no longer depend on how the packages were installed, on the org's own settings records or on the time zone of whoever runs them** (`testes.md`). Before, the sales agent's first validated build failed, an installed org failed 3 to 6 tests and an org with six settings failed 41.

### Requirements

Not new, but written wrongly until now: **Quotes must be on for every install**, also for a client without the proposals agent, because the base names the Quote object in its Apex; **Enhanced Email for the sales agent**. And **install for administrators only**, never for all users. `instalar-num-cliente.md`, sections 0 and 2.

### Upgrading an org from 0.4.0

Three installs: the base with `--upgrade-type DeprecateOnly`, then each agent (`pacote.md`, «Upgrade an org from 0.4.0»). **Without that option the first install can delete the agents' classes** (Salesforce's default deletes what a new version no longer holds when it can; not tried). Nothing is republished and no setting changes.

### Proven before the release

All tests of the base and of each agent were run in every state a package can be in (`testes.md`, «The states the tests are proven in»):

- Nothing installed, each agent with the base deployed from source into an empty scratch org: 193 tests for the base alone, 787 with the sales agent and 872 with the proposals agent, 0 failures (2026-12-04).
- The base installed for all users, as an agent's build installs it, with the base and each agent deployed over it: 787 tests (sales agent) and 872 (proposals agent), 0 failures, on the final source (2026-12-04). The two agents' release builds ran their tests in this state too, against the base's release build.
- The packages installed for administrators only: the three release builds in an empty scratch org, base first, then all tests: 1 466, 0 failures (2026-12-04).
- The upgrade, in a scratch org holding 0.4.0.2 with settings records of the three types, the five permission sets assigned and values in the three fields: after the three installs every record, assignment and value was unchanged, each component belonged to its new package, and all tests passed with the team set on whoever ran them: 1 466, 0 failures (2026-12-04).
- A client's own deploys run none of the packages' tests: a check-only deploy with `RunLocalTests` in a scratch org holding the three packages ran only the deployed class's own test (2026-12-04).

### Proven after the release

- **The upgrade in a test client org** (the evening of 2026-12-04). The org held 0.4.0.2, both agents published, its own settings records (10 rows and 5 planner sources), four permission set assignments and open tasks of its own. The base was installed with `--upgrade-type DeprecateOnly`, then the two agents, all for administrators only. Afterwards:
  - Every component of 0.4.0.2 belonged to one of the three packages, so the org keeps no deprecated leftover: the 210 classes and the new test class (31 in the base, 90 in each agent), 24 fields, 3 objects, 5 permission sets, the custom permission, and the 429 labels with the 4 new ones.
  - The settings records, the assignments, the field access, the team permission in the System Administrator profile and the tasks were unchanged; the two proposals sets gained the class access listed above (12 and 3 classes).
  - The self-check answered word for word as before.
  - Seven read-only questions to the published agents (four to the sales agent, three to the proposals agent) took the same route, actions and cards as before the upgrade, and the answers gave the same facts and figures; only the model's wording varied. The agents were not republished.
  - No tests were run there: the reference runs are the states above, never a client org, whose own automation can make them fail.

### Known limits

- **Who gets the team view depends on the install option** (found on 2026-12-04, true since the team permission exists, so also in 0.4.0): an install for administrators only switches `LOBA_AC_Ver_Equipa` on in the System Administrator profile, an install for all users in every profile. Install for administrators only, and switch it off in that profile where an administrator should see only his own: `instalar-num-cliente.md`, sections 2 and 3.
- **Amounts are written with «€»** in the actions' texts, whatever the org's currency (carried from 0.4.0; the tests assert the symbol, so nothing warns). For a client whose currency is not the euro, this is fixed first.
- **A proposals-only org has no self-check.** The action «LOBA Verificar configuração» (`LOBA_AC_VerificarConfig`) is in the sales agent's package, because most of what it checks is the sales agent's. To move its common part to the base is the next step.
- **In an org without the proposals agent, the self-check still lists «O que o agente de propostas faz nesta organização»** and its lines: that list is computed from the settings and the user's permissions, not from which packages are installed. Ignore those lines there; the two lines about the sales agent (delete, week planner) are at the end. To be split with the self-check itself.
- **An org that upgrades and keeps one agent** still holds the other agent's classes, labels and permission sets as deprecated leftovers of the old package. They are the 0.4 versions, so their tests lack 0.5.0's fixes: with only the sales agent installed, the base's and the sales agent's tests passed (193 and 594) and 1 of the leftovers' 673 failed for a runner holding the team set (2026-12-04). Delete them, once no agent calls them, with a destructive deploy (`pacote.md`, «Upgrade an org from 0.4.0»).
- The PDF guide `guia-fazer-o-pacote.pdf` still describes building the single package of 0.4.x. The commands that changed are in `pacote.md`, «Build, promote, install».
- The other limits of 0.4.0, below, still hold.

## 0.4.0 (released 2026-12-02, build 0.4.0.2)

Subscriber version `04tak000000yvhlAAA`, alias `LOBA Agentes@0.4.0-2`, coverage 95 %, git tag `loba-agentes-0.4.0`. Built from the committed source (`3d0e69a`), installed over build 0.4.0.1 in a scratch org, promoted, and installed the same day over 0.3.0 in two test client orgs. In each, the self-check and the package's actions were run afterwards. Build 0.4.0.1 (`04tak000000yoOXAAY`) stays a beta and was never released.

Fábio decided on 2026-12-02 that the next version is 0.4.0, not 0.3.1: it holds a new capability (the week planner) next to the delete and the agenda list. The number 0.3.1 was never released.

### New

- **The week planner, dormant unless switched on** (built 2026-11-29 to 2026-12-02; contract `planeador.md`, set-up `configuracao.md` «The week planner», agent blocks `modelos/blocos/planeador.md`). Three actions: **LOBA AC Planear semana** (`LOBA_AC_PlanearSemana`: the numbered plan of a week, by day, nothing saved; also takes items out of the previous plan), **LOBA AC Agendar semana** (`LOBA_AC_AgendarSemana`: after the rep's yes, one event per visit and one task per call, message or task, tagged with the ISO week, and a hidden list `itens` with the plan's own numbers so «apaga a 3» works at once) and **LOBA AC Anular plano** (`LOBA_AC_AnularPlano`: a summary and a token first, then, after a bare «sim», it deletes only the future visits and open tasks of that plan that the rep did not change). What it plans comes from the client's **source rows**, the new Custom Metadata Type `LOBA_Fonte_Plano__mdt` (shipped with no rows; fifteen fields; a small filter language with date tokens; at most 20 active rows), and from 16 settings: `Capacidade_Planeador` (the switch, off), `Plano_Dias`, `Plano_Dia_Proxima_Semana`, `Plano_Horas_Visita`, `Plano_Duracao_Visita`, `Plano_Visitas_Dia`, `Plano_Visitas_Dia_Max`, `Plano_Tarefas_Dia`, `Plano_Um_Local_Por_Dia`, `Plano_Local`, `Plano_Sem_Visita`, `Plano_Km_Max`, `Plano_Campo_Canal`, `Plano_Canal_Visita`, `Plano_Canal_Mensagem` and `Plano_Saltar_Ja_Marcados`; the time zone is the existing `Fuso_Horario`. Holidays come from the company Business Hours; with coordinates on the records, a day's visits are kept within `Plano_Km_Max` and ordered by nearness, without them by priority. Every read runs as the rep, every row reads only the rep's own records, and a filter value is never part of the query text.
- Classes: `LOBA_AC_PlanoConfig`, `LOBA_AC_PlanoJanela`, `LOBA_AC_FontePlano`, `LOBA_AC_FiltroPlano` (with `LOBA_AC_PlanoCondicao`, `LOBA_AC_PlanoCaminho`, `LOBA_AC_PlanoValor`), `LOBA_AC_PlanoFontes`, `LOBA_AC_PlanoFactos`, `LOBA_AC_PlaneadorSemana` (with `LOBA_AC_PlaneadorDia`), `LOBA_AC_PlanoSemana`, `LOBA_AC_PlanoSemanaTexto`, `LOBA_AC_PlanoSelector`, `LOBA_AC_VerificarPlano` and the three actions; `LOBA_AC_PlanoTestApoio` is test support. 109 new labels (`LOBA_AC_Plano_*`, `LOBA_AC_Agendar_*`, `LOBA_AC_Anular_*`). New token kind `anularplano` in `LOBA_PR_Pedido` (`LOBA_PR_Pedido.ANULAR_PLANO`). `LOBA_Assistente_Comercial` gives class access to the three actions.
- The self-check always reports a planner key that cannot be read (`Plano_*`, `Capacidade_Planeador`); when the switch is on or a row is active it also reports each invalid row (`Fonte_<id>: …`), visit slots outside the Business Hours' opening times or on closed days, a visit longer than the gap between slots, a channel field the rep cannot read or whose values do not match, and no holiday in the next 12 months. It adds two capability lines («Planear a semana: …», «Distância entre visitas: …»).
- The settings proposer (`scripts/produto/propor_config.py`) also drafts the planner's keys, up to five standard rows and up to three date rows per object (Opportunity, Lead, Quote), all marked REVER and inactive, under `rever/` only.

- Action `LOBA_AC_ApagarAtividade` (+ rules in `LOBA_AC_ApagarRegras`): the rep deletes one task or meeting of his own by asking; it shows a summary first and deletes only after a confirmation with the token. Refuses invitee copies, meetings with invitees (switch), recurring series, email tasks, done tasks, ended meetings and protected subjects. Settings `Capacidade_Apagar_Atividade` (on), `Apagar_Janela_Dias`, `Apagar_Assuntos_Protegidos`, `Apagar_Reuniao_Com_Convidados`, `Fuso_Horario`. The self-check lists the capability. New token kind `apagar` in `LOBA_PR_Pedido` (`LOBA_PR_Pedido.APAGAR`). 37 new labels `LOBA_AC_Apagar_*`, one for the capabilities line and three for the self-check's setting checks. The selectors the action needs are in `LOBA_AC_CalendarSelector`; `LOBA_AC_VerificarConfig` and `LOBA_AC_VerificarCapacidades` report the switch, the access (the Delete right on Task and Event) and an invalid `Fuso_Horario`; `LOBA_Assistente_Comercial` gives class access to the action.
- Action `LOBA_AC_ConsultarAgenda` («LOBA AC Tarefas e reuniões marcadas», read-only): the rep's open tasks and meetings not yet ended, of a day, a week, a client or all, numbered (at most 10, and the count), with a hidden list for the next number («apaga a 2»). Three new labels `LOBA_AC_Agenda_*`; `LOBA_Assistente_Comercial` gives class access to it and to `LOBA_AC_AgendaProcura`. Custom because the standard Query Records found none of a rep's tasks («my Tasks for tomorrow»: empty while he had one due the next day).
- The delete's search, now `LOBA_AC_AgendaProcura` and shared with the list: a task's hour is its reminder (`IsReminderSet`, `ReminderDateTime`, read by `LOBA_AC_CalendarSelector`), «task», «meeting» and «event» name the kind, and when the words find nothing a second, wider search looks again in the same records (kind and day words read as the kind and the day, filler words left out, an hour no longer leaves out a task when a day or a word still says which one; a meeting keeps its hour, an hour alone is never widened). Found on a live run on 2026-11-29: after «marca-me uma tarefa para amanhã às 9h00», «apaga a tarefa de amanhã» came with that hour and found nothing. The summary and the list show a task's reminder hour when it is on its due day (label `LOBA_AC_Apagar_QuandoTarefaHora`); the wider search also reads a week among the words («tarefas da próxima semana», «semana passada», «quinta da próxima semana») and «today»/«tomorrow», and words of a time that is not a day («feira passada») never widen it on their own; `LOBA_AC_ApagarRegras.weekOf` is public and reads «semana passada» and «para semana». Both actions look `Apagar_Janela_Dias` days around today.
- Lint rules R6b, R7b, R10 and R8 (the last extended) in `specs/conversas/lint_agent.py` prove that no tool holds a delete, that the script deletes only under a bare «sim» in the turn after the summary, and that the token and the candidates are hidden from the model.
- Guide `docs/produto/apagar-atividade.md` and the blocks to copy `docs/produto/modelos/blocos/apagar.md` (block 13: the list); step 7.6 of the migration guide points to them.
- Blocks 4b and 6b of the delete (agent script, per org): «apaga o 3» right after a numbered list is prepared by the script, and any other message right after a delete summary is handed back to the router by the script, instead of relying on the model (on one client's draft it skipped those steps in 5 of 19 and 5 of 6 runs). The prepare tool is not offered in a turn the script already prepared, and the script uses the list only when it was shown in the turn before (`itens_turno`). Proven on both clients' published agents on 2026-12-01, after a real summary (a list, «Apaga a N», then «Não», «Obrigado», «Sim senhor», «Ok», another subject, the emails; never a bare «sim»): 6 of 6 in each, nothing deleted.
- **The agent side is per org.** Agent Script agents are not packaged, so the package ships the action and its settings but not the script lines: each client adds them to its own sales agent by hand, following the guide. Two clients' scripts have it (proven on live runs on 2026-11-27); a rep without class access to the action has it silently dropped.

### Changed after the first build (0.4.0.1 was never released)

Build 0.4.0.1 was installed in a test client org on 2026-12-02 and its sales agent was published with the planner, the delete and the agenda list. Two package faults and two wishes of the same day went into the next build.

- **A task or a meeting is found by its account's name.** The agenda list and the delete compared the rep's words with the subject and with the names of the linked deal and contact; a task on a deal whose name does not hold the client's name was not found by the client's name. They now also read the standard `Account.Name` of the task or meeting (`LOBA_AC_CalendarSelector`, `LOBA_AC_ApagarRegras.matches`), only when the user can read Account.
- **A deal with a meeting in the week is not proposed again when a reminder row reads the meetings.** Rule R11 ignored every record a source row had read, so a row with the action `Lembrete` over all Events hid each meeting from the «already planned» check, and planning the same week after scheduling proposed the same visits. Only the records of rows that make items are ignored now (`LOBA_AC_PlanoFontes`).
- **The proposals agent names the deal.** For a deal with no proposal, `LOBA_PR_VerProposta` answers with the deal's name, client and stage and fills `oportunidadeId` and `oportunidadeNome`, where it used to give only «Negócio sem proposta» (the agent then showed the record's Id). The agent template has the system rule «never show a Salesforce Id» and answers «em que negócio estou?» from that action.
- **«Cria a proposta» with no products named uses the deal's products.** `LOBA_PR_CriarProposta` with `linhas` blank, on a deal that has products, takes the deal's own lines (new class `LOBA_PR_CriarPropostaNegocio`; quantity, price, discount and description of each deal line, as Salesforce's «New Quote» does) and links each quote line to its deal line. Six new labels `LOBA_PR_CriarProposta_Negocio*`. The agent template calls the review with empty lines instead of asking which products. Details in `propostas-acoes.md`.
- Agent blocks: the planner's block 5.0 hands «apaga o 2» after scheduling to the delete, and block 13c of the delete uses a numbered list only in the turn after it was shown (traps 15 to 17 of `modelos/blocos/planeador.md`, 20 and 21 of `apagar-atividade.md`).

### Known limits

- «Apaga a N» right after the week status can point at an item its reply did not number: `LOBA_AC_EstadoSemana` keeps all its items in the hidden list, while its text numbers only some (on a client's published agent, «Apaga a 2» after a status that numbered one meeting prepared one of the two open tasks). The summary names the item and only a bare «sim» deletes. To fix: number the status's items as they are shown.
- The label `LOBA_AC_Apagar_ItemInexistente` says «Diz o número de um item da lista que te mostrei» also when the list shown was empty.
- **Planner, not built:** the extension point (a class named in `LOBA_Classe__c`; a row with it filled is invalid) and the `{Key}` token in a filter (a `{` makes the row invalid). **Prospects** (nearby places that fill free slots) are not ported from Lobite. A row **reads stored fields only**: what Lobite computes live (its risk, for example) is, here, the last value stored on the record. `em` and `fora de` are refused on date-and-time fields.
- **Planner, as built:** a record counts as «already planned» only through the deal or contact an open task or a meeting is linked to (a task on a contact does not flag the contact's account). The plan is text, with no record cards. One plan is held at a time. Moving an item after scheduling is the reschedule action, deleting one is the delete. `LOBA_AC_AgendarSemana` (499 lines) and `LOBA_AC_AnularPlano` (500) are at the 500-line rule for classes: the next change to either needs a split first.
- **Planner, proven in one test client org only** (2026-12-02, its published agent, 39 conversations): the plan, the schedule, the cancel and the delete by number worked. Open in the agent blocks, for a next script version: after a plan, «sim, agenda» or «obrigado» get «responde só sim», but by then the plan's yes is no longer valid, so that «sim» schedules nothing and the rep has to ask for the plan again; «anula o plano» with no plan and then «ok» is answered as if a cancel were waiting; «o que tenho marcado esta semana?» goes to the week status (counts) and not to the agenda list. Open in the Apex: the next week's plan can propose a closing visit for a deal whose close date fell in this week.
- **Amounts are written with «€»** in the actions' texts, whatever the org's currency is (seen in a test org whose currency is the dollar: the action said «24 000 €», the org's own PDF «$24,000.00»). To fix: take the symbol from the org's currency.
- **A proposal from the deal's products:** when the user cannot read `OpportunityLineItem.Discount`, the discount is worked out from the line's total and rounded to two decimals, so a total can differ by a cent from the deal's.

### Tests

1 533 Apex tests pass in a scratch org (coverage 95 %, run `707Ek00003XiK93` of 2026-12-02).

### Upgrade from 0.3.0

1. Install or deploy the new version. Nothing of 0.3.0 is removed or renamed.
2. **An org that does nothing sees nothing change:** `Capacidade_Planeador` is blank, so the planner is off, and its three actions answer that it is not switched on and read nothing. The new type has no rows. The permission set `LOBA_Assistente_Comercial` gains class access to the three actions; a rep who already has it needs no other step.
3. To use the planner: `configuracao.md` («The week planner») and step 7.7 of the migration guide.

## 0.3.0 (released 2026-11-26, build 0.3.0.1)

Subscriber version `04tak000000xqfJAAQ`, alias `LOBA Agentes@0.3.0-1`, coverage 95 %, git tag `loba-agentes-0.3.0`. Built from the committed source, installed in a scratch org that held the same source unpackaged, then promoted and installed in Lobauto, all on 2026-11-26. Its source had been deployed in Lobauto on 2026-11-25 (`--source-dir loba-agentes`, 445 of 445 components), over the installed 0.2.0, and checked there as the rep the same evening: the task with a client's name now prepares the task on the right deal, and the prompt-template action answers that none is registered. No agent uses the prompt-template action yet.

### New

| Part             | Items                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| ---------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Prompt templates | The agent can run the client's own prompt templates. Custom Metadata Type `LOBA_Modelo_Prompt__mdt` (one record per template: API name, when to use it, inputs as `Name=what it is`, active; records are not shipped) and the action `LOBA_AC_ModelosPrompt` with the modes «listar» and «executar». Only registered, active templates run. The rep needs Salesforce's permission set Prompt Template User. Guide: `modelos-prompt.md` |
| Self-check       | `LOBA_AC_VerificarConfig` reports a registered template with no «when to use» or with an input line that is not `Name=description`, and says in its capabilities how many templates the agent can use. It does not check that the template exists in the org (manual check, in the guide)                                                                                                                                              |
| Access           | `LOBA_Assistente_Comercial` gives the new classes and read access to the new type. 17 new labels                                                                                                                                                                                                                                                                                                                                       |

### Fixed

- `LOBA_AC_CriarTarefa` takes a client's name sent in the contact slot as the client.

### Known limits

- Prompt templates with free-text inputs only; a template that takes a record as input is not supported. Every declared input is required.

### Tests

1 093 Apex tests pass in a clean scratch org (coverage 95 %, run `707RK0000BaiL5e` of 2026-11-25). The platform call that runs a template is replaced in the tests, because a scratch org has no prompt templates; it was proven by hand in the first client org the same day.

## 0.2.0 (released 2026-11-25, build 0.2.0.1)

The proposals agent now writes. Built on 2026-11-24 and 25 and fitted to its first client the same days. Subscriber version `04tak000000xnBBAAY`, alias `LOBA Agentes@0.2.0-1`, built from the committed source (`7141794`), installed over a scratch org that held the same source unpackaged, then promoted and installed in Lobauto, all on 2026-11-25.

### New

| Part                         | Items                                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| ---------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Write actions                | `LOBA_PR_Catalogo` (price book with stock), `LOBA_PR_CriarProposta`, `LOBA_PR_AlterarProposta`, `LOBA_PR_Aprovacao` (send, take back), `LOBA_PR_DecidirAprovacao` (the approver lists and decides), `LOBA_PR_EstadoProposta` (presented, accepted, refused with its reason), `LOBA_PR_Pdf`, `LOBA_PR_AtualizarNegocio` (stage and deal fields, won, lost), `LOBA_PR_AtivosNegocio` (the asset of each deal line, swap one). Each one: `propostas-acoes.md` |
| One contract for every save  | A review returns a summary and a token; the save takes only that token and refuses it when the record changed since. Design and proofs: `propostas-escrita.md`                                                                                                                                                                                                                                                                                             |
| The org speaks for its rules | Saves run as the user inside a savepoint; a refusal is shown in the org's own words; after a save the action reads back what the org's automation did                                                                                                                                                                                                                                                                                                      |
| Rehearsal                    | Optional (`Previsao_Com_Ensaio`): a review can make the update, read the real total or the refusal, and roll back                                                                                                                                                                                                                                                                                                                                          |
| Settings                     | New keys, all optional (`configuracao.md`, "Keys of the proposal-writing side") and `Resumo_Em_Lista` (answers as a list, for a panel that joins lines)                                                                                                                                                                                                                                                                                                    |
| Self-check                   | `LOBA_AC_VerificarConfig` compares the settings with the org and lists what the agent can do there, capability by capability                                                                                                                                                                                                                                                                                                                               |
| Access                       | Permission set `LOBA_Gestor_Propostas` (the write actions' classes)                                                                                                                                                                                                                                                                                                                                                                                        |
| Sentences as Custom Labels   | Every sentence of the new classes is a label (252), translatable in the client's org; tool `scripts/produto/rotulos.py` (`traduzir.md`)                                                                                                                                                                                                                                                                                                                    |
| Agent template               | `docs/produto/modelos/agente-propostas.agent` and its example values; `scripts/produto/gerar_agente.py` writes a client's script from them and checks it was not edited by hand                                                                                                                                                                                                                                                                            |
| Settings proposer            | `scripts/produto/propor_config.py` reads a client's org and drafts its settings for review                                                                                                                                                                                                                                                                                                                                                                 |
| Guide                        | `adaptar-a-um-cliente.md`: the questionnaire of a client's quote process, the values file, the checks                                                                                                                                                                                                                                                                                                                                                      |

### Upgrade from 0.1.0

1. Deploy or install the new version; nothing of 0.1.0 is removed or renamed.
2. Assign `LOBA_Gestor_Propostas` to whoever will write proposals through the agent.
3. Add the settings the client needs (none for an org with standard quotes) and run the self-check.
4. Generate the client's proposals agent from the template, validate, publish inactive, check, activate.

### Known limits

- The classes of 0.1.0 (the sales assistant and the proposal readings) and six foundation classes still carry their sentences in the code, not in labels; `traduzir.md` lists them.
- The sales assistant has no template yet: its script is still derived by hand from a reference.
- A review of a deal change lists the org's own fields as they are **before** the change, next to the values about to be written (a date the org filled shows beside the one the user gave).
- Not built: sending anything to a client, creating deals, cancelling an order, an approval process in which the sender chooses the approver.

### Tests

1 052 Apex tests pass in a clean scratch org, run one class at a time (coverage 95 %, run `707RK0000BafYKd` of 2026-11-25). The package build ran them again: status Success, coverage 94 %, coverage check passed. After the install in Lobauto the two live agents answered eight read-only questions as the rep with the org's data. In the first client org the conversation checks ran on the published agent as a rep and as the approver; results in `../lobauto/propostas-escrita-lobauto.md`.

## 0.1.0 (released 2026-11-24, build 0.1.0.2)

Subscriber version `04tak000000xNBtAAM`, alias `LOBA Agentes@0.1.0-2`, built from the committed source and promoted on 2026-11-24. First install: Lobauto, the same day, over the contents deployed earlier. Build 0.1.0.1 (`04tak000000xN73AAE`) was the first beta and stays one.

### Contains

| Part                 | Items                                                                                                                                                                                        |
| -------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Sales assistant core | Classes `LOBA_AC_*`: pipeline lists, deal summary, emails to answer, week status, result registration and rescheduling, task and meeting creation, current-user greeting, with their tests.  |
| Read-only proposals  | Classes `LOBA_PR_*`: list proposals by the org's own status words, read one proposal, approval history.                                                                                      |
| Extra client fields  | Helper `LOBA_AC_CamposExtra`, driven by keys `Campos_Extra_Oportunidade` and `Campos_Extra_Proposta` (a long list continues in `_2` to `_5`). A field the rep cannot read is skipped.        |
| Config               | Custom Metadata Type `LOBA_Config_Org__mdt` (`LOBA_Valor__c` text 255, `LOBA_Numero__c`). Records are not shipped.                                                                           |
| Fields               | `Activity.LOBA_Resultado__c` (Realizada / Nao realizada / Reagendada), `Activity.LOBA_Plano_Semana__c` (text), `Contact.LOBA_Canal_Preferido__c` (Telefone / Email / WhatsApp / Presencial). |
| Access               | Permission sets `LOBA_AC_Campos`, `LOBA_Assistente_Comercial`, `LOBA_Assistente_Comercial_Equipa`, `LOBA_Leitura_Propostas`; custom permission `LOBA_AC_Ver_Equipa`.                         |

### Changed compared with the LOBA-sandbox line it came from

- Record-type fixes: no static `Opportunity.RecordType` reference, so the code compiles in an org whose opportunities have no record types.
- Neutral default: the record-type filter defaults to empty (no filter).
- New classes for reading proposals (`LOBA_PR_*`).
- New extra-fields helper and its two keys.
- One config test no longer assumes a record exists.

### Requirements

- Quote and Enhanced Email enabled in the org.
- Reps need Salesforce's permission set Prompt Template User, or the standard actions Draft or Revise Email and Summarize Record are silently dropped.
- Actions run as the rep in user mode: check the rep's field access during discovery (a query fails whole if one selected field is unreadable).
- The agent scripts are published per org; they are not in the package.

### Known limits

- Read-only for proposals: a request to create or change one is answered with one sentence.
- No quote building, discount, approval, PDF, risk or probability.
- The tests expect a clean org; in an org with its own validation rules they can fail (Lobauto: 151 of 224 pass).

### Tests

278 tests pass in a clean scratch org (lowest class coverage 79 %). Build coverage 93 %, coverage check passed.
