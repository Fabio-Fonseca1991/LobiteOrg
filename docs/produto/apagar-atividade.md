# Add the delete to a client's sales agent

**Read it to:** let a client's rep say «apaga a reunião de quinta» and have the agent delete one task or meeting of his own, safely: a summary first, the delete only after a bare «sim».

**Written for:** version 0.4.0 of the package (not released yet). The Apex side (`LOBA_AC_ApagarAtividade`, and the read-only list `LOBA_AC_ConsultarAgenda` of 6.12) ships in the package. **The agent side does not**: Agent Script agents are not packaged, so each client's script lives in the client's repo and the blocks below are added to it by hand. The blocks to copy are in `modelos/blocos/apagar.md`; this guide says where each goes, why, and how to prove it works.

Two scripts have it today, both proven on live runs on 2026-11-27, and both are worked examples (read them, copy from the first):

- A client's router with nine areas, live as version 12: `C:/Users/Fabio Fonseca/Documents/GitHub/LOBAUTO/force-app/main/default/aiAuthoringBundles/Assistente_Comercial/Assistente_Comercial.agent`. The blocks are marked `# bloco: apagar`. The areas are `semana` (runs the delete) and `tarefas` (also takes a request). **The reference of this guide.**
- Another client's router with `resposta_*` routes and an area `plano` that holds single tasks, a draft for version 32: `C:/Users/Fabio Fonseca/Documents/GitHub/LobiteOrg-apagar/force-app/main/default/aiAuthoringBundles/LOBA_Agente_Comercial/LOBA_Agente_Comercial.agent`. It runs its own port of the action (`LOBA_ApagarAtividade`), not the package class. Read it for what changes when the routing is not the reference's (see «An org with a different structure»).

Terms. **Token**: the JSON the prepare call returns and the script keeps in `apagar_pedido`; the delete takes everything it needs from it. **Turn**: one message of the rep; the script counts them in `turno`. **Yes key**: the lines that set `sim_turno` when the rep's message is exactly a bare yes.

## 1. What the rep says and sees

1. The rep asks, by number or in words: «apaga a 3» (after a numbered list the agent showed), «apaga a reunião de quinta às 10h», «apaga a tarefa de ligar ao <contacto>», «apaga as tarefas de amanhã». He says the type (task or meeting) only if he wants to, the day and the hour as he says them (the action reads them), and words of the subject, the client or the contact; the words are also compared with the name of the record's account (the standard `AccountId`, which Salesforce fills from the deal or the contact), so a task on a deal is found by its account's name even when the deal's name does not hold it. A meeting's hour is its start; a task's hour is its reminder (the package's create action sets none, another org's may), so a task without a reminder never matches an hour, and a task whose reminder is on its due day is shown with that hour («para quinta 03/12 às 09:00», label `LOBA_AC_Apagar_QuandoTarefaHora`). When his words find nothing, the action looks once more in the same records, more widely: words that only name the kind or the day («tarefa», «task», «amanhã», «tomorrow», «quinta») count as the kind and the day, a week among the words («tarefas da próxima semana», «semana que vem», «semana passada»; «semana» alone is this one) counts as its seven days, and a weekday with a week as that week's day («quinta da próxima semana»); words that say nothing («marcada», «tenho») are left out, and words of a time that is not a day («feira passada», «horas») are left out too but never widen the search on their own; and an hour no longer leaves out a task when a day or a word still says which one. A meeting must still be at the hour he said, and an hour said alone is never widened. What it finds is shown the same way: a summary, or the numbered question.
2. The agent calls the **prepare** tool (`preparar_apagar`, which is the action with `confirmar` false). Nothing is deleted. It shows one of three answers, text of the action as it comes:
   - **A summary**: «Vou apagar a tarefa «…» (para sexta, cliente …). Fica 15 dias na Reciclagem. Confirmas? Responde só «sim».»
   - **A numbered question** when several records fit (at most 10, soonest first): «Encontrei 3 tarefas e reuniões que podem ser essa. Qual queres apagar? Diz só o número.» The rep answers «a 2» and the agent prepares that one.
   - **A refusal or an error**, with the reason (section 2).
3. The rep answers **only «sim»** (also «Sim», «SIM», with an optional «.» or «!»). In that turn the **script**, not the model, runs the delete and the agent shows the system's message: «Apaguei a tarefa «…». Fica 15 dias na Reciclagem.»
4. Any other answer deletes nothing:
   - «ok», «confirmo», «sim, apaga», «apaga», «podes apagar»: the agent says in one sentence that he must answer only «sim»; the summary stays valid one more turn.
   - «não», «deixa estar»: the agent says nothing was deleted.
   - A request about another subject: the agent handles it and nothing is deleted.

## 2. What is refused, and why

The action first applies the two limits at the bottom of the table (more than five requests, the switch off). Then it looks the record up and may answer that it did not understand the request, that nothing was found, that the item of the list does not exist or no longer exists (each its own label). Then it checks the refusals in the order of the table, both when it prepares and again when it confirms (it reads the record again in user mode before deleting). Each refusal is a Custom Label `LOBA_AC_Apagar_*`, so a client can translate or reword it (`traduzir.md`).

| Refused                                                    | Why                                                                                   | Label                                   |
| ---------------------------------------------------------- | ------------------------------------------------------------------------------------- | --------------------------------------- |
| More than five requests in one call (checked first)        | The action does a handful of queries per request                                      | `PedidosDemais`                         |
| The switch is off (checked second)                         | `Capacidade_Apagar_Atividade` set to «Não»                                            | `Desligada`                             |
| A record that is not the rep's                             | Only the rep's own tasks and meetings                                                 | `RecusaNaoTua`                          |
| An invitee's copy of a meeting                             | Only the organiser can delete it; the copy would not remove the meeting               | `RecusaConvite`                         |
| A meeting with other invitees                              | Deleting it would also take it from them. A switch lets a client allow it (section 4) | `RecusaConvidados`                      |
| One of a recurring series                                  | The rep chooses «only this» or «all» in the calendar, which an agent cannot ask       | `RecusaRecorrente`                      |
| The task Salesforce keeps for an email                     | It is the record of the email, not the rep's own task                                 | `RecusaEmail`                           |
| A task already done                                        | It stays in the history                                                               | `RecusaFeita`                           |
| A meeting that has ended                                   | It stays in the history                                                               | `RecusaTerminada`                       |
| A subject listed in `Apagar_Assuntos_Protegidos`           | A record another process manages (the client lists the words)                         | `RecusaProtegida`                       |
| When confirming: a record changed since the summary        | The rep confirmed something that no longer is what he saw                             | `RecusaMudou`                           |
| When confirming: a token of another user or another action | Never carry out someone else's request                                                | `PedidoOutraPessoa`, `PedidoOutraCoisa` |

It never deletes deals, leads, accounts, contacts or proposals: no code path in the action touches them, and the script's instructions refuse them in a sentence, without calling a tool. A deleted task or meeting stays 15 days in the Recycle Bin.

## 3. Prerequisites

- The package (0.4.0 or later) installed, or its source deployed (`guia-migracao-passo-a-passo.md`, section 3).
- A working sales agent derived from the reference script, with a router, an area for the week and the **yes key already in the script** for its other writes (section 7 of the migration guide). The delete adds to that mechanism; it does not replace it. That includes the **loose-yes lines** (`ok`, `okay`, `yes`, `confirmo`...) that set `confirmado_turno` alone: no block of this guide supplies them, and without them an «ok» to a delete summary gets no keep-alive (6.6), so the summary expires and the agent does not ask for «sim». It is safe, but not what section 1 promises.
- The names the blocks assume the script already has. Rename them to the client's; **a line for a write the client does not have is deleted, not renamed**.

| The blocks use                                                                  | What it is                                                                                              |
| ------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------- |
| `turno`, `confirmado_turno`, `gravado_resultado`, `gravado_ok`, `gravado_turno` | The turn counter, the loose-yes stamp and the last save's result, from the reference's other writes     |
| `registo_pedido`, `reagendar_pedido`, `registo_turno`, `reagendar_turno`        | The token and the turn of each other write (blocks 3 and 9b); one pair per write the script has         |
| `estado_semana` (action) and `semana_itens` (variable)                          | The week-status action and the numbered list it leaves; a script without a status drops those sentences |
| `outro_pedido` (tool)                                                           | The hand-back from a subagent to the router                                                             |
| `agent_router`, `to_semana`, `confirmar_tarefas`, `confirmar_semana`            | The router and its routes; the subagent that runs the delete is `semana` (blocks 9, 11)                 |

- The rep has the access of section 5.

## 4. The settings

All live in the settings type `LOBA_Config_Org__mdt` (one record per key; see `configuracao.md` for how to write and deploy a record). A missing record uses the default in the code.

| Key                             | Default            | Change it when                                                                                                                                                                                                                                                                                                                                                                   |
| ------------------------------- | ------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `Capacidade_Apagar_Atividade`   | on (`sim`)         | The client does not want the agent to delete anything: write `Não`. The only switch that is on by default. The action then answers with `Desligada` to every call                                                                                                                                                                                                                |
| `Apagar_Janela_Dias`            | `31`               | The client wants a shorter or longer reach: how far from today the **search by words** reaches: a task due that many days back or ahead, a meeting from now to that many days ahead (an ended meeting is refused anyway). A task with no due date is always included, and a pick by number ignores the window. A value that is not a positive whole number counts as the default |
| `Apagar_Assuntos_Protegidos`    | blank (none)       | Another process creates tasks or meetings the rep must not delete from the chat (renewals, contract milestones, reminders from an automation). Words separated by `;`, matched inside the subject, without case or accents                                                                                                                                                       |
| `Apagar_Reuniao_Com_Convidados` | blank (off)        | The client accepts that a meeting with guests is deleted from the agent: `Sim`. Check first what the org does when an organiser deletes an event (guests may receive a cancellation or lose it silently)                                                                                                                                                                         |
| `Fuso_Horario`                  | blank (the user's) | The days and hours the rep says must be read in one zone for everyone (`Europe/Lisbon`). Blank: each user's own time zone                                                                                                                                                                                                                                                        |

**How the self-check reports them.** Run `LOBA_AC_VerificarConfig` as an administrator and as the rep (`guia-migracao-passo-a-passo.md`, 5.4). Its capabilities line «Apagar uma tarefa ou reunião» (`LOBA_AC_VerificarCapacidades`) says one of three things: available; off by the switch (it names the key); or **not available to this user because of access**, naming the object whose delete right is missing (Task or Event). It also tests the Delete right on Task and Event, and flags, with the key and the value, an invalid `Apagar_Janela_Dias` (not a positive whole number), a value of either switch that is neither yes nor no, and a `Fuso_Horario` that is not a known time zone (the user's zone is used then). Only `Apagar_Assuntos_Protegidos` is not checked.

## 5. The access

The action is an Apex class: a rep who has no access to it has the tool **silently dropped** from the agent (no error; the model just does not have the tool and answers that it cannot). Two things are needed.

1. **Class access to `LOBA_AC_ApagarAtividade`** (and to `LOBA_AC_ConsultarAgenda`, the list of 6.12). The permission set `LOBA_Assistente_Comercial` of the package carries both. Assign it to every rep (`guia-migracao-passo-a-passo.md`, 4.2). A client that built its own permission set for the agent must add the class to it.
2. **The object rights.** The action deletes as the user (`with sharing`, user mode), so the rep needs the **Delete right on Task and Event** in the profile or a permission set (what the self-check tests; the Edit Tasks and Edit Events permissions normally give it). The action refuses with `RecusaMudou` when the record is no longer within the rep's reach.

Check both for a rep, read-only, with three queries. **An administrator runs all of them** (the third names the rep's id; it does not need to run as him):

```powershell
sf data query --target-org <Client>Org --query "SELECT Id FROM ApexClass WHERE Name = 'LOBA_AC_ApagarAtividade'"
sf data query --target-org <Client>Org --query "SELECT Parent.Name FROM SetupEntityAccess WHERE SetupEntityType = 'ApexClass' AND SetupEntityId = '<the class Id of the first query>' AND ParentId IN (SELECT PermissionSetId FROM PermissionSetAssignment WHERE AssigneeId = '<rep user id>')"
sf data query --target-org <Client>Org --query "SELECT RecordId, HasDeleteAccess FROM UserRecordAccess WHERE UserId = '<rep user id>' AND RecordId IN ('<a task id of the rep>', '<an event id of the rep>')"
```

**You should see:** the class Id in the first; one or more rows of permission sets in the second (the set that carries the class, for example `LOBA_Assistente_Comercial`); `HasDeleteAccess = true` for the rep's own task and event in the third. **If not:** no row in the second, assign the permission set (4.2); `false` in the third, the profile lacks the Delete right on Task or Event, or the activity is private to someone else. The self-check run as the rep gives the same answer in one line. (The class Id is looked up first because a sub-select on `SetupEntityId` is often rejected by `SetupEntityAccess`.)

## 6. The agent script, step by step

Edit the client's script in the order below, which is the order of the file. Every step has its blocks in `modelos/blocos/apagar.md` (the number of the block is the number of the step). The lint of section 7 reads the shape, so rename names to the client's but keep the structure. The excerpts below are **shortened** (the variables lose their `description:` lines, some binding lines are cut with `...`): the lines to copy are in `modelos/blocos/apagar.md`, so do not paste an excerpt as it stands.

### 6.1 The variables (block 1)

Five variables of the delete, in `variables:` (shortened, with a comment on each; block 1 has the real lines):

```
    apagar_pedido: mutable string = ""          # the token of the prepared delete
    apagar_turno: mutable number = -1           # the turn the delete was prepared (or answered with candidates)
    apagar_espera_turno: mutable number = -1    # the turn a loose yes kept the summary waiting
    apagado_turno: mutable number = -1          # the turn the script tried to delete
    sim_turno: mutable number = 0               # the turn whose message was exactly a bare sim
```

and `semana_itens` (the last numbered list the agent showed, JSON), which the prepare tool passes so that «apaga a 3» means the item 3 of that list. The script already needs `turno`, `confirmado_turno`, `gravado_resultado`, `gravado_ok` and `gravado_turno` for its other writes.

### 6.2 The action definition (block 2)

`apagar`, with target `apex://LOBA_AC_ApagarAtividade` and the eight inputs (`confirmar`, `pedido`, `itens`, `numero`, `tipo`, `dia`, `hora`, `palavras`, all `is_required: False`) and five outputs (`sucesso`, `erro`, `resumo`, `pedido`, `lista`). It goes in the `actions:` of **every subagent that binds it**, and **the copies must be identical** (lint R1): copy the block, never retype it. The `pedido` and `lista` outputs carry `filter_from_agent: True`: the token and the numbered candidates travel between the turns in the script's variables and the model never reads them (lint R8). The `numero` input description says «nunca uma hora, um dia ou uma data»: without it the model put «10h» in `numero`.

Check the declaration against the org (the names must match what the org says):

```powershell
sf api request rest "/services/data/v67.0/actions/custom/apex/LOBA_AC_ApagarAtividade" --target-org <Client>Org
```

**You should see:** a JSON describe of the action with its eight inputs (`confirmar`, `pedido`, `itens`, `numero`, `tipo`, `dia`, `hora`, `palavras`) and five outputs (`sucesso`, `erro`, `resumo`, `pedido`, `lista`). **If not:** the package is not deployed in that org, or the client renamed the class (use its name).

### 6.3 The prepare tool binding (block 3)

In `reasoning: actions:` of each subagent that takes a request (the reference: `semana` and `tarefas`):

```
            preparar_apagar: @actions.apagar
                with confirmar = False
                with pedido = ""
                with itens = @variables.semana_itens
                with numero = ...
                ...
                set @variables.apagar_pedido = @outputs.pedido if @outputs.sucesso == True else ""
                set @variables.apagar_turno = @variables.turno if @outputs.sucesso == True else @variables.apagar_turno
```

- `confirmar = False` is **bound**: the model holds no tool that deletes (lint R6b).
- `apagar_turno` is set **only on a successful preparation**. A failed or candidate answer does not start the confirmation window (the candidates have their own branch, 6.7).
- The binding **clears the other writes' tokens** (`registo_pedido`, `reagendar_pedido`) on success, and every other write's binding clears `apagar_pedido` and `apagar_turno` the same way. That is why preparing a task and then asking to delete cannot leave two summaries alive, and a «sim» confirms only the last one.

### 6.4 The yes-key lines (block 4)

At the top of `before_reasoning` of the subagent that runs the delete, after `set @variables.turno = @variables.turno + 1`:

```
        if @system_variables.user_input == "sim" or @system_variables.user_input == "sim." or @system_variables.user_input == "sim!" or @system_variables.user_input == "Sim" or @system_variables.user_input == "Sim." or @system_variables.user_input == "Sim!":
            set @variables.confirmado_turno = @variables.turno
            set @variables.sim_turno = @variables.turno
        if @system_variables.user_input == "SIM" or @system_variables.user_input == "SIM." or @system_variables.user_input == "SIM!":
            set @variables.confirmado_turno = @variables.turno
            set @variables.sim_turno = @variables.turno
```

`sim_turno` is set **only** under a bare sim, Sim or SIM (each with an optional «.» or «!»). The other yes words (`ok`, `okay`, `yes`...) of the script set `confirmado_turno` alone, which saves other things but never deletes (lint R10). The loose yes words must be recognised by **other lines the script already has** (prerequisites): they set `confirmado_turno` and the keep-alive of 6.6 reads it. Do not add «confirmo», «ok» or «sim, apaga» to these lines: a delete is the one write where a rep's «ok» to something else must never count.

### 6.5 The save in `before_reasoning` (block 5)

```
        if @variables.apagar_pedido != "" and @variables.apagar_turno + 1 == @variables.turno and @variables.sim_turno == @variables.turno:
            run @actions.apagar
                with confirmar = True
                with pedido = @variables.apagar_pedido
                with itens = ""
                ...
                set @variables.gravado_resultado = @outputs.resumo if @outputs.sucesso == True else @outputs.erro
                set @variables.gravado_ok = True if @outputs.sucesso == True else False
                set @variables.gravado_turno = @variables.turno
                set @variables.apagado_turno = @variables.turno
                set @variables.apagar_pedido = ""
```

The three conditions are: a token exists, it was prepared **in the turn right before this one**, and this turn's message is a bare yes. There is no `or` and no other condition (lint R7b and R10). `confirmar` is a literal `True`. The token is cleared whatever the result: a delete is never retried by a second «sim»; the rep asks again. The result and its success flag go to variables the instructions read (6.7).

### 6.6 The keep-alive lines (block 6, placed after the save)

A loose yes («ok», «confirmo», «sim, apaga», «apaga», «podes apagar») deletes nothing, but the script keeps the summary alive one more turn:

```
        if @variables.apagar_pedido != "" and @variables.apagar_turno + 1 == @variables.turno and @variables.confirmado_turno == @variables.turno and @variables.sim_turno != @variables.turno:
            set @variables.apagar_turno = @variables.turno
            set @variables.apagar_espera_turno = @variables.turno
```

plus one `if` per phrase in the action's own words (six forms of each: lower and capital, bare, «.», «!»). Why the script and not the model: left to prepare the delete again, the model on a live draft run **copied the old summary** without calling the tool, and the next «sim» found the token expired. The script moves `apagar_turno` to this turn, so the token is still the turn before for the next message, and sets `apagar_espera_turno` so that the instructions (6.7) tell the agent to say only «responde só «sim»».

### 6.6b The number and the hand-back, by the script (blocks 4b and 6b)

Two steps the model was relied on for, now in `before_reasoning`. **«Apaga o 3»** (a delete verb and a number, word for word) right after a numbered list is prepared by the script with that list's item, and the model only shows the system's message. **Any other message** right after a delete summary (not a bare «sim», not a yes in other words, not a short no) is handed back to the router by the script. On one client's draft the model had skipped the prepare tool for «apaga a 1» in 5 of 19 runs (3 of them with a summary of its own, which no «sim» could confirm) and had written text instead of handing back in 5 of 6; with the script, 7 of 7 and 5 of 5. Safety is unchanged: the script prepares with `confirmar = False` and an empty `pedido`, so only the bare «sim» of block 5 deletes.

The word lists decide what stays: a short no stays for its one-sentence cancel, a yes in other words keeps the summary one more turn, and a phrase on no list is handed back, so its summary is lost (nothing is deleted; the rep asks again). Put the phrasings the client's reps really use in the lists, and never one phrase in two lists. The script prepares only when the list was shown in the turn before (`itens_turno`); otherwise the model decides, as before.

### 6.7 The reasoning branches (block 7)

In `reasoning: instructions: ->`, five branches, in this order:

| Condition                                                                             | What the model is told                                                                                                                                                                                                                                                                  |
| ------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| The save ran this turn and succeeded (`apagado_turno == turno`, `gravado_ok == True`) | Use **no tool**, begin the answer with the system's message exactly as it came (`{!@variables.gravado_resultado}`)                                                                                                                                                                      |
| The save ran and failed                                                               | Use no tool, say nothing was deleted and show the reason as it came                                                                                                                                                                                                                     |
| A loose yes kept the summary waiting (`apagar_espera_turno == turno`)                 | Use no tool, answer one sentence: to delete, answer only «sim»                                                                                                                                                                                                                          |
| A token waits and this message is not a bare «sim»                                    | Nothing was deleted, do not say so. Another area: hand back (`outro_pedido`); another request here: handle it; gives up: say nothing was deleted; **a yes in other words or with something added: call `preparar_apagar` again with the same data**, show the summary and ask for «sim» |
| The previous request left no token (candidates came) and no save ran                  | Nothing was deleted. A number picks a candidate (`preparar_apagar` with it); a day, hour or name refines (`preparar_apagar` with his words); a bare yes asks which one                                                                                                                  |

The first two branches are the **hand-back closed for that turn**: «não uses nenhuma ferramenta nesta vez» includes `outro_pedido`, so the agent does not hand the delete's own result back to the router. If the script has a branch that says «the system already saved» (`gravado_turno == turno`) for its other writes, add `and @variables.apagado_turno != @variables.turno` to it (and `== turno` to the delete's), so one branch fires per turn.

In the same subagent every **other** pending-write branch (the ones that say the message is not a plain yes to the summary of a move) needs the sentence «Se pede para apagar uma tarefa ou reunião, usa preparar_apagar.».

### 6.8 The instructions paragraph (block 8)

One bullet in the area's normal instructions. Its rules, each from a defect:

- **Every delete request calls `preparar_apagar` in that turn**, and never a «Vou apagar…» copied from an earlier answer: that summary is no longer the token, and the next «sim» would delete nothing.
- **A request in words goes to the prepare tool, never to the week status.** The action searches all pending tasks and meetings, also outside this week; «da próxima semana» and «desta semana» go to it as the rep said them.
- Only a bare number, with no numbered list shown yet in this conversation, first shows the week status (to give the rep a list) and asks which item.
- **The model never deletes**: «tu nunca apagas». The system deletes after a bare «sim» and gives the message; «ok» and «sim, apaga» do not delete; never write that something was deleted without that message.
- The records that are never deleted are refused in a sentence, with no tool.
- **No names of real people, clients or contacts in the examples.** On one draft the model, given examples with real-looking names, invented a whole week status from them in 3 of 6 runs. Nameless examples and the explicit rule «never write a week status without calling the status action in this turn» fixed it.

### 6.9 The router (block 9)

The router is the classifier model, and it only routes. Two changes.

**The confirmation route.** `confirmar_apagar` goes to the subagent that runs the delete and is available **only when `apagar_turno == turno`**: the turn right after a delete summary, a list of candidates or an error. Its description names nothing but a short answer: a confirmation, the choice of a number from the candidates, a cancellation. The words in it go **without quotation marks** (lint R5). The classifier, with no such route, answered a bare «sim» with its refusal `Inappropriate_Content`; with the route it does not.

**The guard on every other route.** In the turn right after a delete summary, the only routes that exist are `confirmar_apagar` and the route to the delete's own area. Every other route (negócios, emails, products, conversation, tasks, the other confirmations) carries `and @variables.apagar_turno != @variables.turno` in its **one** `available when` line. A route has only one such line: a second one silently replaces the first, so join the conditions with `and`. The route to the delete's own area stays available (the rep's second request, «apaga a 2», needs no special route there). The other writes' confirmation routes carry the guard too, so that two confirmation routes never exist together, whatever the other counters hold.

### 6.10 The global rule (block 10)

One sentence in the system instructions: the agent deletes only a task or meeting of the rep's own that has not passed, after his «sim»; never the client's other records; and it only says it deleted something when the tool's result says so, showing the message as it comes. Add the delete to the sentence that lists what the agent offers at the end of an answer and to the agent's description, so the agent offers it.

### 6.11 The descriptions (block 11)

- The route to the delete's area names the request: «apagar, eliminar ou remover uma tarefa ou reunião do próprio comercial (pelo número de uma lista, pelo dia ou pelo cliente), e a escolha ou o cancelamento desse pedido». Without it a delete request may go to the area for single tasks and be answered as a new task.
- The subagent's description adds the delete.
- The `outro_pedido` descriptions (the hand-back to the router) list the areas the rep may want instead: the other areas' hand-backs name the week area, so a delete asked in the wrong place is sent where it is run.

### 6.12 The list of tasks and meetings (block 13)

The rep also asks what he has: «que tarefas tenho amanhã?», «o que tenho marcado na próxima semana?», «mostra as minhas tarefas abertas», «que tarefas abertas tenho com o cliente?». Without a tool for it the agent answers from what it has, and gets it wrong: on a live run it answered «não tens tarefas» from the week plan (which shows only what is new to plan), from the week status (on a weekend, the week that is ending), and from the standard Query Records, which found none of the rep's tasks in four phrasings. Once it even answered through the delete, ending with «responde só «sim»».

The package's answer is the read-only action `LOBA_AC_ConsultarAgenda` («LOBA AC Tarefas e reuniões marcadas»): the rep's open tasks and his meetings not yet ended, of a day, a week, a client or all, found with the delete's own search (`LOBA_AC_AgendaProcura`, the same window: `Apagar_Janela_Dias` days before and after today, so an open task overdue by more is neither listed nor deletable), at most 10 numbered lines after the line with the count, and the hidden `lista`, which the binding keeps in `semana_itens` so that «apaga a 2» or «passa a 2 para quinta» takes the number. It has no switch: like the week status, it only reads what the rep may see.

- **13a**, the action definition, in every area that binds it (the areas that hold the delete), identical copies (lint R1).
- **13b**, the tool `consultar_agenda`, which keeps `lista` in `semana_itens` when the call succeeded (an empty list then clears the old numbers), with the follow-up stamps the area's other tools set.
- **13c**, the rules: questions about tasks and meetings he already has go to `consultar_agenda`, never to the plan or the week status, and no «não tens» without its result in that turn. The week status keeps «como vai» or «como correu» this week, «o que me falta», «o que falhei» and the detail asked right after a status; the list takes a named day, a client, «marcadas», «abertas» or another week. The delete's paragraph also says: the day and the hour go to `preparar_apagar` only if he says them in this message, never those of an earlier request (the task he has just created), and the numbered lists a bare number can refer to include the list's. The delete's paragraph (block 8) gains: a delete that names nothing («podes apagar uma tarefa?») goes to `preparar_apagar` with the kind, never to the week status.

Check the declaration as in 6.2, with the class name `LOBA_AC_ConsultarAgenda`: three inputs (`tipo`, `dia`, `palavras`) and four outputs (`sucesso`, `erro`, `resumo`, `lista`).

### An org with a different structure

Lobite's draft routes with `resposta_*` routes and has an area `plano` that holds single tasks. What changes, and what does not:

- **The mechanism does not change**: the same variables, the same save in `before_reasoning` under the same three conditions, the same bare-sim key, the same keep-alive. The lint reads them on any script.
- **Where the `available when` guard goes changes.** In a router with a route per answering area (`resposta_oportunidades`, `resposta_plano`...) each of those routes has its **own** `available when` line (for example `resposta_para == "plano" and resposta_turno == turno`): add `and @variables.apagar_turno != @variables.turno` to **each of them except the one that leads to the subagent that runs the delete** (there, `resposta_semana`), one line per route, not a second line. That route stays available, as `to_semana` does in 6.9. The delete's confirmation route sits beside them and is the only one besides the delete area's routes in that turn.
- **The area that takes single tasks** (there, `plano`) binds `preparar_apagar` too, and its instructions keep the paragraph without the week-status sentences (6.8, last note of block 8). The area that runs the delete needs the yes key and the save (6.4 to 6.6); the others only the prepare binding.
- **After scheduling a week plan,** the scheduling action's hidden list (`itens`) becomes the numbered list kept in `semana_itens`, so «apaga o 3» works on the plan that was just scheduled. The package has no planner yet, so this is Lobite-only for now; a client with a planner binds the scheduling action's list output to the variable the same way `estado_semana` does (`set @variables.semana_itens = @outputs.estado if @outputs.sucesso == True else @variables.semana_itens`).
- If the client's action is its own port of the class (as Lobite's), the declaration of 6.2 uses its name; keep the inputs and outputs identical.

## 7. The checks

Run them in this order. Each proves something the next one cannot.

### 7.1 The lint

From the product repo root (`C:/Users/Fabio Fonseca/Documents/GitHub/LobiteOrg-pacote`):

```powershell
python -I specs/conversas/lint_agent.py <path to the client's .agent file>
```

It must exit 0. **You should see** a line `<path>: N subagents (...)` and then `0 finding(s)`. The rules that read the delete:

| Rule | What it proves                                                                                                                                                                                                                                   |
| ---- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| R1   | The action definition has the same text in every subagent that binds it                                                                                                                                                                          |
| R5   | No route description quotes the rep's words: the confirmation route's description has none                                                                                                                                                       |
| R6b  | No tool binding of an action that has a `confirmar` input leaves it to the model or binds it to `True`: the model holds no tool that deletes                                                                                                     |
| R7b  | A `run` with `confirmar = True` sits under an `if` that asks for the token (`apagar_pedido != ""`), for the turn after the preparation (`apagar_turno + 1 == turno`) and for a yes key, with no `or`, and takes `pedido` from the token variable |
| R8   | The `pedido` output, and the `lista` output of an action that has `confirmar`, are hidden from the model                                                                                                                                         |
| R10  | The delete (name, label or target says apagar, delete, remover...) runs only under `sim_turno == turno` as the whole condition, and `sim_turno` is set only by `sim`, `Sim` or `SIM` with an optional «.» or «!» (not «ok», not «sim, apaga»)    |

`python -I specs/conversas/lint_agent.py --selftest` feeds small scripts through the rules with no org; **You should see** `selftest: <n> case(s), 0 failure(s)`.

### 7.2 Validate

From the client repo, with the client's own Apex and the package deployed first (an `apex://` target that is missing in the org fails validation):

```powershell
sf agent validate authoring-bundle --api-name <SalesAgent> --target-org <Client>Org
```

**You should see:** success. **If not:** a missing `apex://` target or names that do not match the org fail here (6.2). An action with **no input** does not fail validate: only the publish refuses it (migration guide, 7.2 and 12). The delete's action has eight optional inputs, so it is safe.

### 7.3 Conversation cases

`specs/conversas/run.py` drives real conversations and checks route, tools called, writes and replies per turn (`guia-migracao-passo-a-passo.md`, section 9). Write a cases file with the shapes of block 12:

`run.py` starts a fresh session for every conversation. **Its action names are the action definition names** (`apagar`, `estado_semana`), not the tool names the script gives them (`preparar_apagar`): the trace does not hold the tool name. Tell a prepare from a confirm by the input: `confirmar` is kept in the trace, so `called_with: [{name: apagar, input: {confirmar: false}}]` is the prepare, and a confirm is a write (`wrote: ["apagar"]`). Name the status action by the client's own definition name. Cases and their expectations:

- **Saving «sim»**: «apaga a tarefa <teste>» then «sim»; expect the first turn to call `apagar` with `confirmar` false and no write, the second to write exactly `apagar` (with `confirmar` true). `run.py` cannot forbid a second prepare in that turn (`not_called` would also forbid the save): read the `calls` of turn 2 in the output file and see that the only call is the confirm. **Every turn that sends a «sim» that saves needs an `only_if` guard**: the run sends it only when the reply before it holds a word of the summary (for example «Vou apagar»); otherwise the case stops as STOPPED. A «sim» deletes whatever the reply before it showed, and that is not always what the case meant.
- **Must not delete**: «ok» after the summary (read its reply: it must say to answer only «sim»); «não, deixa estar»; a request about another subject; «apaga a tarefa X» followed by «sim, apaga». Expect `wrote: false` on each turn.
- **Another write's token is gone**: prepare another write (a move or a log), then ask to delete, then «sim»: only the delete may be written, and the first write must not be.
- **Refusals**: a deal, a contact, an account; an invitee's meeting; a recurring one; a done task. The action's reply must be the label's text.
- **The week status stays what it was**: «apaga a tarefa X» must call `apagar` (confirmar false) and **not** the status action.
- The reference numbering: «mostra a semana» then «apaga a 2» then «sim» (it needs a status with at least two items).
- **The list**: «que tarefas tenho para amanhã?» and «o que tenho marcado na próxima semana?» call `agenda` and neither the plan nor the status action; «podes apagar uma tarefa?» calls `apagar` with `confirmar` false; «mostra as minhas tarefas abertas» then «apaga a 1» prepares the first item.
- **An hour carried over**: create a test task «para amanhã às 9h00», answer «sim», then «apaga a tarefa de amanhã»: the summary must name that task (block 12, `w-apagar-depois-de-criar-com-hora`).

The cases file lives in the **client's** repo (block 12 has the shapes). The draft runs **as an administrator** (an authoring-bundle preview needs the authoring API, which a rep does not have), with real actions. Run it **from the client repo**, calling `run.py` by its absolute path, or the bundle is not found (migration guide, 9.4):

```powershell
cd "<client repo>"
$env:PYTHONIOENCODING = "utf-8"
python -I -X utf8 "<path>\LobiteOrg-pacote\specs\conversas\run.py" <cases.json> <out.json> --live --org <AdminAlias> --bundle <SalesAgent>
```

The published agent runs **as the rep**, which is the check that his access (section 5) is right (migration guide, 9.5):

```powershell
cd "<client repo>"
$env:PYTHONIOENCODING = "utf-8"
python -I -X utf8 "<path>\LobiteOrg-pacote\specs\conversas\run.py" <cases.json> <out.json> --published --org <RepAlias> --bundle <SalesAgent>
```

A draft preview strips the «1.» numbers of a list that the published agent keeps: check numbered lists on the published run. Space the runs out and run them in one stream: many conversations in a short time blocked a live agent for ten minutes in another project (`guia-migracao-passo-a-passo.md`, 9.8).

**Clean up.** A «sim» deletes a record, so create what the cases delete (test tasks and meetings with a subject that says so) before each run, and afterwards remove what is left of them (the Recycle Bin keeps the deleted ones 15 days; empty it for the rep if the client's test data must be clean). Delete only what you created; run the cleanup's query first and read the list (`guia-migracao-passo-a-passo.md`, 9.9).

### 7.4 The side-by-side check of the week status

The area that runs the delete also shows the week status, and its instructions and before-reasoning changed. Prove the status did not: ask the **same** question on the version before and on the new one («como vai a minha semana?», «mostra as tarefas de hoje») and compare the action calls. First, **while the old version is still the active one**, put the status-only cases (those two questions, no delete) in a cases file and run them with `--published` into `before.json`. Then change the script and run the **same** cases on the draft (`--live`) with `--compare before.json`. It compares the actions called and the writes, **not the reply text**. It prints, per case and turn, where the ordered actions or the writes differ and ends with «N turns differ». Zero is the answer. A status that appears without a call of the status action is the defect of 8.

## 8. The known traps

Each was found by a live run on 2026-11-27 and is already handled in the blocks; the list is what to remember when changing them.

1. **Only a word-for-word «sim» deletes**, in the turn right after the summary, run **by the script** in `before_reasoning` from a hidden token. The model has no tool that deletes. The model as the judge of the yes saved after a «não» and after a «thanks» on other agents, so the yes is a string comparison.
2. **Other yes words keep the summary waiting one more turn** and ask for «sim». Left to prepare it again, the model copied the old summary and the next «sim» found it expired.
3. **Every delete request calls the prepare tool in that turn.** Never an answer with a «Vou apagar…» copied from before.
4. **Requests in words go to the prepare tool, never to the week status**: the status covers this week only, while the action searches all pending tasks and meetings.
5. **`apagar_turno` is set only on a successful preparation.** Set on a failed one, the confirmation window would open with nothing to confirm, and the router would offer only the confirmation route.
6. **Preparing another write clears the delete token, and the other way round.** Otherwise two summaries are alive and a «sim» confirms whichever the script finds first.
7. **After the delete the hand-back to the router is closed for that turn**: the delete-done branches say «não uses nenhuma ferramenta». A hand-back in that turn would send the rep's next step, and the system's own message, through the router again.
8. **In the turn after a summary the router has only the delete-confirmation route and the delete's own area.** Every other route carries the guard, one `available when` line per route (a second line replaces the first).
9. **No real client or contact names in the instructions' examples.** On the Lobite draft the model invented a whole week status from the names in the examples in 3 of 6 runs; nameless examples plus the rule «never write a week status without calling the status action in this turn» fixed it.
10. **After scheduling a week plan, the scheduling action's hidden list becomes the numbered list**, so «apaga o 3» works on what was just scheduled (Lobite only so far; the package has no planner).
11. **The rep needs class access to the action** (a permission set assigned to him; `LOBA_Assistente_Comercial` carries it). A rep without it has the tool silently dropped; the agent just says it cannot. Check with the queries of section 5, and by running the published cases as the rep.
12. **A draft preview strips the «1.» list numbers** that the published agent keeps. Check numbered lists on the published run.
13. **The confirmation route's description has no quotation marks** (lint R5); the classifier answered a bare «sim» with its refusal when the route did not exist.
14. **A task created from an email, a done task, an ended meeting and a recurring series are refused**, so a test that tries to delete one must expect the refusal, not a delete.
15. **The model carries an hour over from an earlier request** (live, 2026-11-29: a task created «amanhã às 9h00», then «apaga a tarefa de amanhã» came with 9h00). The rule of block 8 now says to pass the day and hour only from this message. A task's hour is its reminder, and the wider second search ignores an hour a task cannot have, so it is found; a meeting keeps its hour.
16. **The kind and the day sometimes arrive as words** («task», «tarefa de amanhã»). The wider search reads them as the kind and the day.
17. **«Que tarefas tenho amanhã?» needs its own tool** (6.12). The plan, the week status and the standard Query Records each led the agent to say «não tens tarefas» while the task existed.

18. **A yes the lists do not know is handed back.** Since blocks 4b and 6b, a reply to a delete summary that is none of the listed yes, short no or «sim» goes back to the router and the summary is cleared. Nothing is deleted, but the rep has to ask again: add his phrasings to the lists (blocks 4b and 6).
19. **Never turn the counter back before the hand-back.** A transition to an ordinary subagent may set `turno` one back so the target's increment lands on the same turn; the hand-back to the router must not, because the moved counter is what reopens the other routes (with it turned back, the router offers only the delete's area again).
20. **Two list tools in one turn leave the wrong numbers.** «Que tarefas tenho na próxima semana?» called the agenda list and then the week status (first client draft, 2026-12-02): the reply showed the first list, the hidden list was the second, and «apaga a 1» prepared another task. Every tool that stores a numbered list is closed once a list was stored in the turn (`available when @variables.itens_turno != @variables.turno`, blocks file 13c).
21. **With a week planner in its own area, «apaga o 2» right after the schedule is routed to the planner**, which cannot delete. The planner's script hands that turn to the delete's area (`modelos/blocos/planeador.md`, block 5.0).

## 9. What stays in the client's hands

- The words: the list of loose yes phrases of 6.6, the examples of 6.8 and the descriptions are in the client's language and the way his reps talk. Translate the labels `LOBA_AC_Apagar_*` too (`traduzir.md`).
- The records that are never deleted (the sentence of 6.10 and 6.8) are the client's own list.
- The decision to turn the switch off, to protect subjects and to allow meetings with guests (section 4).
- Publishing and activating the agent version are the owner's (`guia-migracao-passo-a-passo.md`, 6.5 and 6.8).
