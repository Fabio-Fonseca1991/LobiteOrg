# Como vai a minha semana? · implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** «Como vai a minha semana?» gives the rep the counts of tasks, meetings and client emails done and missed this week, asks about meetings with no Resultado, and offers to reschedule, follow up or answer what was missed.

**Architecture:** One read-only invocable (`LOBA Estado da semana`) builds the week's facts with a selector and pure rules, as text lines plus a JSON of numbered items the agent keeps in a variable; two writes take an item number from that JSON: `LOBA Registar resultado` (saves the rep's answer) and `LOBA Reagendar` (prepare, then confirm). The agent gets the tools, the variables and the rendering rules.

**Tech Stack:** Salesforce Apex API 67 (user mode, `with sharing`), Agent Script bundle `aiAuthoringBundles/LOBA_Agente_Comercial`, `sf` CLI, prettier-plugin-apex.

**Spec:** `docs/passo6/estado-semana-design.md` (approved by Fábio 2026-10-21).

## Global Constraints

- All metadata `LOBA_` prefix; user-facing text in pt-PT (the agent addresses the rep as «tu»); code and commits in English.
- Apex: API 67.0, `with sharing` (selectors `inherited sharing`), `WITH USER_MODE` queries, `AccessLevel.USER_MODE` DML, no SOQL/DML in loops, ApexDoc on public members, prettier format.
- Picklist API names without accents, labels with them: `Realizada`/«Realizada», `Nao realizada`/«Não realizada», `Reagendada`/«Reagendada».
- Times are Lisbon local (`LOBA_DataHora.lisbon`, `LOBA_DataHora.lisbonTime`); days and hours in the rep's words (`LOBA_DataHora.parseDay`, `parseTime`).
- Every write only after the rep's explicit answer in a later turn (turn counters, as `criar_registo`); never delete; never send email.
- At most `LOBA_Cartoes.MAX_CARDS` (5) cards per answer; cards appear only through `__show_tool_results__` (see `docs/passo6/build-notes.md`, version 14).
- Never deploy `force-app` wholesale: `npm run validate:passo6` / `deploy:passo6` (new classes in `manifest/passo6.xml`, new tests in both `package.json` scripts). Deploy, publish and activate only with Fábio's OK.
- Commits with `git commit -F <file>`, message ending `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`, on branch `claude/optimistic-dirac-mnm6iy` (or a new `passo6/estado-semana` branch from it).

## Review Focus

1. **Weekend:** asked on a Saturday or Sunday, the status covers Monday to Sunday of the week just ended, not the coming one. (Task 2: `shouldUseTheWeekJustEnded_OnSunday`.)
2. **A stale item:** the rep already set the Resultado on the event page, or moved the task, between the status and his answer: the write re-reads the record and says what changed instead of overwriting. (Tasks 4 and 5.)
3. **Monday morning:** nothing due yet: zero misses, and the answer says what is still to do instead of «nada falhado» looking like a success. (Task 2.)
4. **Meetings the rep doesn't own or that aren't client meetings:** invitations owned by others, all-day blocks and events with no account, opportunity or contact are left out. (Task 2 selector test.)
5. **Rescheduling into a bad slot:** the past is refused; a holiday, a weekend or a clash is warned about in the summary before the yes. (Task 5.)

---

### Task 1: The Resultado field

**Files:**

- Create: `force-app/main/default/objects/Activity/fields/LOBA_Resultado__c.field-meta.xml`
- Modify: `force-app/main/default/layouts/Event-Event Layout.layout-meta.xml` (add the field next to the plan week field), `force-app/main/default/permissionsets/LOBA_Agentes_Vendas.permissionset-meta.xml` (Event and Task read/edit on `Activity.LOBA_Resultado__c`), `manifest/passo6.xml` (CustomField `Activity.LOBA_Resultado__c`, Layout `Event-Event Layout`, PermissionSet `LOBA_Agentes_Vendas` if not listed)

**Interfaces:**

- Produces: `Event.LOBA_Resultado__c` / `Task.LOBA_Resultado__c`, restricted picklist, values `Realizada`, `Nao realizada`, `Reagendada` (labels «Realizada», «Não realizada», «Reagendada»), label «Resultado», help «O que aconteceu à reunião: o agente pergunta quando fica por confirmar».

- [ ] **Step 1:** Create the field like `LOBA_Plano_Semana__c` (same folder, `Activity`), restricted value set, no default.
- [ ] **Step 2:** Add it to the Event layout and the permission set; add the components to `manifest/passo6.xml`.
- [ ] **Step 3:** Run `npm run validate:passo6`. Expected: `Status: Succeeded`, all tests pass.
- [ ] **Step 4:** Commit («Add the Resultado field to events»).

### Task 2: The week's facts (selector and rules)

**Files:**

- Create: `force-app/main/default/classes/LOBA_EstadoSemanaSelector.cls`, `LOBA_EstadoSemanaRegras.cls` (+ `-meta.xml`, API 67.0)
- Test: `LOBA_EstadoSemanaRegrasTest.cls`, `LOBA_EstadoSemanaSelectorTest.cls`

**Interfaces:**

- Produces (`LOBA_EstadoSemanaSelector`, `inherited sharing`):
  - `static List<Task> selectTasks(Id ownerId, Date firstDay, Date lastDay)` — the owner's tasks with `ActivityDate` in the range, with Subject, ActivityDate, IsClosed, Status, WhatId, What.Name, WhoId, Who.Name, LOBA_Plano_Semana__c, LastModifiedDate.
  - `static List<Event> selectClientEvents(Id ownerId, Datetime starts, Datetime ends)` — the owner's events starting in the range, not all-day, with `WhatId != null OR WhoId != null`, with Subject, StartDateTime, EndDateTime, DurationInMinutes, Location, Description, WhatId, What.Name, WhoId, Who.Name, LOBA_Resultado__c, LOBA_Plano_Semana__c.
  - `static Integer countClientEmailsSince(Id userId, Datetime since)` — client emails received by the user since the moment, any status (the same filter as `LOBA_EmailSelector.selectNotReplied` without the Replied condition; put it in `LOBA_EmailSelector` if cleaner).
- Produces (`LOBA_EstadoSemanaRegras`, `with sharing`, pure, no queries):
  - `static List<Date> weekOf(Date today)` → `{monday, lastDay}`: Monday to today's week Sunday on weekdays; on Saturday and Sunday the week that is ending (same Monday).
  - `class Item { Integer numero; String tipo; String estado; Id recordId; String assunto; String cliente; Datetime quando; Date dia; }` with `tipo` `TAREFA` | `REUNIAO` and `estado` `FEITA` | `FALHADA` | `POR_FAZER` | `REALIZADA` | `NAO_REALIZADA` | `REAGENDADA` | `POR_CONFIRMAR`.
  - `static List<Item> classify(List<Task> tasks, List<Event> events, Date today, Datetime now)` — task: closed → `FEITA`; open with ActivityDate < today → `FALHADA`; else `POR_FAZER`. Event: EndDateTime > now → `POR_FAZER`; ended with Resultado `Realizada`/`Nao realizada`/`Reagendada` → that state; ended with none → `POR_CONFIRMAR`. Numbered 1..n in this order: POR_CONFIRMAR (oldest first), FALHADA tasks, NAO_REALIZADA, then the rest by date.

- [ ] **Step 1: Failing tests in `LOBA_EstadoSemanaRegrasTest`** (records built in memory, no DML):
  - `shouldStartOnMonday_OnAWednesday`: `weekOf(2026-10-21)` = `{2026-10-19, 2026-10-25}`.
  - `shouldUseTheWeekJustEnded_OnSunday`: `weekOf(2026-10-25)` = `{2026-10-19, 2026-10-25}`.
  - `shouldClassifyTasks`: a closed task → FEITA; open, due yesterday → FALHADA; open, due today → POR_FAZER.
  - `shouldAskAboutEndedMeetingsWithoutResultado`: ended, no Resultado → POR_CONFIRMAR and numero 1; ended «Nao realizada» → NAO_REALIZADA; not ended → POR_FAZER.
  - `shouldMissNothing_OnMondayMorning`: only future items → no FALHADA, NAO_REALIZADA or POR_CONFIRMAR.
- [ ] **Step 2:** Run `sf apex run test --class-names LOBA_EstadoSemanaRegrasTest --target-org LobiteOrg` after deploying the classes alone; expected: compile error (classes missing), then FAIL.
- [ ] **Step 3:** Implement `LOBA_EstadoSemanaRegras` and `LOBA_EstadoSemanaSelector` with the signatures above.
- [ ] **Step 4:** Selector test `shouldLeaveOutOthersAndNonClientEvents` (DML through `LOBA_TestDataFactory`): an event owned by another user, an all-day event and an event with no WhatId/WhoId are not returned; a client meeting is.
- [ ] **Step 5:** Run both test classes. Expected: PASS.
- [ ] **Step 6:** Commit.

### Task 3: LOBA Estado da semana (the read action)

**Files:**

- Create: `force-app/main/default/classes/LOBA_EstadoSemana.cls` (+ meta)
- Test: `LOBA_EstadoSemanaTest.cls`

**Interfaces:**

- Consumes: Task 2; `LOBA_EmailsPorResponder.pending(Id userId, Datetime now)`; `LOBA_PlanoSemana.isoWeek(Date)`; `LOBA_DataHora.lisbon/lisbonTime/weekdayName`.
- Produces: `@InvocableMethod(label='LOBA Estado da semana' category='LOBA')` `static List<Response> obter(List<Request>)`.
  - `Request { String detalhe }` — empty for the status; `tarefas`, `reunioes` or `emails` for the detail of one kind.
  - `Response { Boolean sucesso; String erro; String resumo; String estado; List<SObject> registos; }` — `estado` is the JSON of `List<LOBA_EstadoSemanaRegras.Item>` (the writes read it); `registos` are the first 5 records of the asked detail (tasks or events), empty for the status and for emails.
  - `resumo` lines (status): `SEMANA <n> · <dd/MM> a <dd/MM> (até agora)`, `TAREFAS feitas <a> · falhadas <b> · por fazer <c>`, `REUNIÕES realizadas <a> · não realizadas <b> · reagendadas <c> · por confirmar <d> · por fazer <e>`, `EMAILS respondidos <a> · por responder <b>` (+ ` (e mais <n> de semanas anteriores)` when older unanswered exist), then one line per POR_CONFIRMAR (at most 3), FALHADA and NAO_REALIZADA item: `<NUMERO>. <TIPO EM PALAVRAS> <assunto> · <cliente> · <dia e hora>`. Emails respondidos = client emails received since Monday minus those still pending from the same period.

- [ ] **Step 1: Failing tests** (`LOBA_TestDataFactory.createShowcases()`, plus tasks/events/emails this week built in the test):
  - `shouldCountTheWeek`: asserts the four count lines for a known set (e.g. 1 done task, 1 missed task, 1 meeting por confirmar, 1 answered and 1 unanswered email).
  - `shouldListMeetingsToConfirmFirst`: the first item line is `1. Reunião …` of the unconfirmed meeting, and `estado` deserializes to items with that `recordId`.
  - `shouldGiveCards_ForTheDetailOfTasks`: `detalhe = 'tarefas'` → `registos` has the week's tasks (≤ 5).
  - `shouldRefuseAnUnknownDetail`: `detalhe = 'contas'` → `sucesso` false, `erro` «Diz tarefas, reuniões ou emails.».
- [ ] **Step 2:** Run the test class. Expected: FAIL (class missing).
- [ ] **Step 3:** Implement `LOBA_EstadoSemana` (accent-insensitive `detalhe` through `LOBA_Pesquisa.plain`).
- [ ] **Step 4:** Run. Expected: PASS. Add the classes to `manifest/passo6.xml` and the tests to both passo6 scripts in `package.json`.
- [ ] **Step 5:** Commit.

### Task 4: LOBA Registar resultado (the rep's answer)

**Files:**

- Create: `force-app/main/default/classes/LOBA_RegistarResultado.cls` (+ meta)
- Test: `LOBA_RegistarResultadoTest.cls`

**Interfaces:**

- Consumes: `LOBA_EstadoSemana.Response.estado` (JSON of Task 2 items).
- Produces: `@InvocableMethod(label='LOBA Registar resultado' category='LOBA')` `static List<Response> registar(List<Request>)`; `Request { String estado; Integer numero; String resultado; }` (`resultado` in the rep's words: «sim», «estive», «realizada» → Realizada; «não», «faltei», «não fui» → Nao realizada); `Response { Boolean sucesso; String erro; String resumo; Boolean reagendar; }` (`reagendar` true when Nao realizada, so the agent offers it).

- [ ] **Step 1: Failing tests:**
  - `shouldSaveRealizada`: item 1 of a fresh status, «sim, estive» → the event's `LOBA_Resultado__c` = `Realizada`, `resumo` starts «Marquei a reunião».
  - `shouldOfferToReschedule_WhenItDidNotHappen`: «não fui» → `Nao realizada`, `reagendar` true.
  - `shouldNotOverwrite_WhenTheRepAlreadySetIt`: the event already has `Realizada` → `sucesso` false, `erro` says it is already marked and with what.
  - `shouldRefuseAnUnknownNumber`: numero 9 of 2 items → `erro`.
- [ ] **Step 2:** Run. Expected: FAIL.
- [ ] **Step 3:** Implement: re-read the event by `recordId` (user mode), check it is still ended and without Resultado, update one field.
- [ ] **Step 4:** Run. Expected: PASS. Manifest and `package.json` as in Task 3.
- [ ] **Step 5:** Commit.

### Task 5: LOBA Reagendar (prepare, then confirm)

**Files:**

- Create: `force-app/main/default/classes/LOBA_Reagendar.cls` (+ meta)
- Test: `LOBA_ReagendarTest.cls`

**Interfaces:**

- Consumes: Task 2 items JSON; `LOBA_DataHora.parseDay(text, today, Direction.FUTURE)`, `parseTime`, `lisbon`; `LOBA_Feriados.holidays(Date, Date)`; `LOBA_CalendarSelector.selectOverlapping(Id, Datetime, Datetime)`.
- Produces: `@InvocableMethod(label='LOBA Reagendar' category='LOBA')` `static List<Response> reagendar(List<Request>)`; `Request { String estado; Integer numero; String dia; String hora; Boolean confirmar; String pedido; }`; `Response { Boolean sucesso; String erro; String resumo; String pedido; }`. Without `confirmar`: validates and returns `resumo` («Vou passar … para <dia> às <hora>. Confirmas?» with warnings) and `pedido` (JSON: recordId, tipo, new day/time). With `confirmar` and `pedido`: a meeting → insert a copy (Subject, WhatId, WhoId, Location, same duration, Description + «Reagendada de <dd/MM HH:mm>», Resultado empty, `LOBA_Plano_Semana__c` of the new week if the old had one) and set the old one's Resultado `Reagendada`, in one transaction; a task → update `ActivityDate` (and `ReminderDateTime` if set).

- [ ] **Step 1: Failing tests:**
  - `shouldPrepareWithoutSaving`: a missed meeting to «quinta às 10h» → `resumo` ends «Confirmas?», no new Event.
  - `shouldCopyTheMeetingAndMarkTheOld`: confirm → one new Event at Thursday 10:00 Lisbon with the same WhatId and duration; old Resultado `Reagendada`.
  - `shouldMoveTheTaskDate`: a missed task to «amanhã» → `ActivityDate` = tomorrow.
  - `shouldRefuseThePast`: «ontem» → `erro`.
  - `shouldWarnAboutAHolidayAndAClash`: 2026-12-01 and an overlapping event → both warnings in `resumo`.
  - `shouldNotMoveAnItemAlreadyChanged`: the task was completed after the status → `erro` says so.
- [ ] **Step 2:** Run. Expected: FAIL.
- [ ] **Step 3:** Implement (meeting needs a time; a task's time is optional).
- [ ] **Step 4:** Run. Expected: PASS. Manifest and `package.json` as in Task 3.
- [ ] **Step 5:** Commit.

### Task 6: The agent

**Files:**

- Modify: `force-app/main/default/aiAuthoringBundles/LOBA_Agente_Comercial/LOBA_Agente_Comercial.agent`

**Interfaces:**

- Consumes: Tasks 3–5 actions (declare inputs/outputs exactly as the Apex; `registos` as `list[object]` `lightning__recordInfoType`, `is_displayable: True`).
- Produces: variables `estado_semana` (string), `estado_turno` (number), `reagendar_pedido` (string), `reagendar_turno` (number); tools `estado_semana` (sets `estado_semana`, `estado_turno`), `registar_resultado` (available when `estado_semana != ""` and `estado_turno < turno`; `estado` bound to the variable), `preparar_reagendamento` (same availability; sets `reagendar_pedido`, `reagendar_turno`), `reagendar` (available when `reagendar_pedido != ""` and `reagendar_turno + 1 == turno`, `confirmar = True`, `pedido` bound).

- [ ] **Step 1:** Routing: «Como vai a minha semana?», «como correu a semana?», «o que me falta esta semana?» → `estado_semana`; «mostra as tarefas/reuniões/emails» after a status → `estado_semana` with `detalhe`.
- [ ] **Step 2:** Rendering: the status in a few lines (the count lines as they come, then the misses), then the question about the first meeting por confirmar («Estiveste na <reunião> com <cliente> na <dia>?»), one per turn, at most 3; after the answers, the offer: reagendar what was missed, a follow-up task (`preparar_registo`), the reply drafts (`emails_por_responder`). Details: tasks and meetings shown with `__show_tool_results__` and a short caption; emails through `emails_por_responder`.
- [ ] **Step 3:** Local compile (`node <agentforce-generate>/scripts/index-agent.mjs …`): 0 diagnostics; `sf agent validate authoring-bundle --api-name LOBA_Agente_Comercial --json`: success.
- [ ] **Step 4:** Commit.

### Task 7: Org checks and release

- [ ] **Step 1:** With Fábio's OK, `npm run deploy:passo6`. Expected: Succeeded, all tests pass, no class under 75 %.
- [ ] **Step 2:** Draft preview with live actions (temporary `default_agent_user`, removed after): «Como vai a minha semana?», answer «sim» and «não» to two meetings (check `LOBA_Resultado__c` in the org), «mostra as tarefas falhadas», «passa a reunião com X para quinta às 10h» then «sim» (check the new Event and the old one's Resultado), a follow-up task prepared and declined. Use events created for the test and reset them afterwards.
- [ ] **Step 3:** With Fábio's OK, publish version 15, activate, wait a minute, published preview of the same path; check `__show_tool_results__` in the trace for the details with cards; ask Fábio to check the panel.
- [ ] **Step 4:** Docs: `docs/passo6/build-notes.md` (section «Estado da semana (version 15)»), `agente-comercial-plano.md`, `CLAUDE.md` (live version), Task 7 spec (`specs/LOBA_Agente_Comercial-testSpec.yaml`: «Como vai a minha semana?» → `estado_semana`). Restore the files publish rewrites (`git checkout` the layout-only ones). Commit and push; PR link to Fábio.
