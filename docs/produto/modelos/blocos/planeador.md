# Blocks to copy: the week plan, its schedule and its cancel

These are the Agent Script blocks of the week planner, to paste into a client's sales agent. They call the three package actions `LOBA_AC_PlanearSemana`, `LOBA_AC_AgendarSemana` and `LOBA_AC_AnularPlano` exactly as section 7 of `../../planeador.md` defines them. The delete blocks (`apagar.md`) come first: these blocks reuse its variables, its yes key and its router guard. Read `apagar.md` and `../../apagar-atividade.md` before this file.

How to use this file:

- Each block has a one-line note above it saying where it goes.
- The names are those of the reference script: a router `agent_router`, an area `plano` that holds the planner, and the area `semana` that holds the delete (`apagar.md`). The planner may live in the same area as the delete; then the two areas below are one. Rename to the client's. Keep the **shape** exactly: the lint (`specs/conversas/lint_agent.py`, rules R1, R2, R5, R6b, R7b, R8 and R10) reads it.
- The quoted agent text is pt-PT. Translate it to the client's language, but keep one thing in every translation: the cancel is confirmed only by a bare «sim».
- Examples inside instructions carry no names of people, clients or companies, and no client stage, field or word. `<...>` marks what the client fills in.
- Everything the plan contains (which records, which days, how many visits, which holidays) is the package's settings and source rows, never the script's: the script only moves the plan between the three actions and decides which message may save.

## 1. Variables

Goes in the `variables:` block at the top of the script. `turno`, `gravado_resultado`, `gravado_ok`, `gravado_turno` and `confirmado_turno` are already in the reference script (a script derived from it has them; `apagar.md` does not declare them). `sim_turno`, `nao_turno`, `semana_itens`, `itens_turno`, `apagar_pedido` and `apagar_turno` come from the delete blocks (`apagar.md`, blocks 1 and 4); add only the ones below.

```
    # bloco: planeador
    plano_semana: mutable string = ""
        description: "O plano da semana (JSON) devolvido pela ferramenta de planear, à espera do OK do comercial. Nunca é mostrado nem copiado: só viaja entre as ferramentas."
    plano_turno: mutable number = -1
        description: "Vez em que o último plano foi mostrado ao comercial (-1: nunca). Só uma ferramenta que correu bem o define."
    agendado_turno: mutable number = -1
        description: "Vez em que o guião tentou pôr o plano no calendário (-1: nunca)."
    anular_pedido: mutable string = ""
        description: "O pedido para anular um plano (a ficha que a ferramenta devolveu), à espera do sim do comercial."
    anular_turno: mutable number = -1
        description: "Vez em que o resumo da anulação foi preparado (-1: nunca)."
    anular_espera_turno: mutable number = -1
        description: "Vez em que o comercial respondeu ao resumo da anulação com um sim por outras palavras (ok, confirmo): nada foi anulado e o resumo continua à espera de um sim (-1: nunca)."
    anulado_turno: mutable number = -1
        description: "Vez em que o guião tentou anular o que estava preparado (-1: nunca)."
    plano_cancelado_turno: mutable number = -1
        description: "Vez em que o comercial respondeu não ao plano ou ao resumo da anulação: o plano ou o pedido foi esquecido e nada foi gravado (-1: nunca)."
```

`plano_semana` and `anular_pedido` are never named in any text the model reads (lint R8 hides the outputs that fill them).

## 2. The action definitions

Goes in the `actions:` block of the area that holds the planner (here `plano`). If another area also binds one of them, the copies must be identical (lint R1). The targets are the package classes. `plano`, `itens` and `pedido` are hidden from the model (`filter_from_agent: True`, lint R8); everything else may be read.

```
        # bloco: planeador
        planear_semana:
            label: "Planear a semana"
            description: "Prepara o plano da semana do comercial sem gravar nada: visitas, chamadas, mensagens e tarefas vindas das fontes configuradas, por prioridade, com as datas fixas primeiro. Também tira itens de um plano anterior."
            target: "apex://LOBA_AC_PlanearSemana"
            include_in_progress_indicator: True
            progress_indicator_message: "A preparar a tua semana..."
            inputs:
                inicio: string
                    label: "Dia da semana"
                    description: "Um dia da semana a planear, nas palavras do comercial (30 de novembro, 30/11, 2026-11-30); vazio para esta semana"
                    is_required: False
                proximaSemana: boolean
                    label: "Próxima semana"
                    description: "Verdadeiro para planear a próxima semana sem indicar um dia"
                    is_required: False
                remover: string
                    label: "Remover"
                    description: "Números dos itens a tirar do plano anterior, por exemplo 3, 7; vazio para um plano novo"
                    is_required: False
                planoAnterior: string
                    label: "Plano anterior"
                    description: "O plano (JSON) devolvido antes por esta ação, para lhe tirar itens"
                    is_required: False
            outputs:
                sucesso: boolean
                    label: "Sucesso"
                    description: "Verdadeiro quando há plano"
                    is_displayable: False
                    filter_from_agent: False
                erro: string
                    label: "Erro"
                    description: "Mensagem para o comercial quando não há plano"
                    is_displayable: False
                    filter_from_agent: False
                resumo: string
                    label: "Resumo"
                    description: "O plano por dia, com os itens numerados, hora e motivo"
                    is_displayable: False
                    filter_from_agent: False
                plano: string
                    label: "Plano"
                    description: "O plano em JSON, para ajustar ou agendar depois do OK do comercial"
                    is_displayable: False
                    filter_from_agent: True
                visitas: integer
                    label: "Visitas"
                    description: "Quantas visitas tem o plano"
                    is_displayable: False
                    filter_from_agent: False
                tarefas: integer
                    label: "Tarefas"
                    description: "Quantas tarefas tem o plano"
                    is_displayable: False
                    filter_from_agent: False
        # bloco: planeador
        agendar_semana:
            label: "Agendar a semana"
            description: "Põe no calendário do comercial o plano da semana que ele aprovou: uma visita por visita e uma tarefa por chamada, mensagem ou tarefa. Só cria, nunca altera nem apaga."
            target: "apex://LOBA_AC_AgendarSemana"
            include_in_progress_indicator: True
            progress_indicator_message: "A pôr o plano no calendário..."
            inputs:
                plano: string
                    label: "Plano"
                    description: "O plano da semana (JSON) devolvido por planear a semana e aprovado pelo comercial"
                    is_required: True
            outputs:
                sucesso: boolean
                    label: "Sucesso"
                    description: "Verdadeiro quando algo ficou no calendário"
                    is_displayable: False
                    filter_from_agent: False
                erro: string
                    label: "Erro"
                    description: "Mensagem para o comercial quando nada foi agendado"
                    is_displayable: False
                    filter_from_agent: False
                mensagem: string
                    label: "Mensagem"
                    description: "O que ficou no calendário e nas tarefas, o que não foi criado e porquê, e como desfazer"
                    is_displayable: False
                    filter_from_agent: False
                visitas: integer
                    label: "Visitas criadas"
                    description: "Quantas visitas foram criadas"
                    is_displayable: False
                    filter_from_agent: False
                tarefas: integer
                    label: "Tarefas criadas"
                    description: "Quantas tarefas foram criadas"
                    is_displayable: False
                    filter_from_agent: False
                itens: string
                    label: "Itens"
                    description: "O que acabou de ser criado (JSON), com os números do plano que o comercial viu, para apagar um item pelo número"
                    is_displayable: False
                    filter_from_agent: True
        # bloco: planeador
        anular_plano:
            label: "Anular o plano"
            description: "Anula um plano da semana posto no calendário pelo agente: primeiro diz o que vai apagar, depois de o comercial responder sim apaga só as visitas futuras e as tarefas por fazer desse plano. O que já foi feito e o que ele criou ou alterou à mão fica."
            target: "apex://LOBA_AC_AnularPlano"
            include_in_progress_indicator: True
            progress_indicator_message: "A ver o plano no calendário..."
            inputs:
                semana: string
                    label: "Semana"
                    description: "Um dia da semana do plano (ex.: 30/11), próxima semana ou a semana do plano (ex.: 2026-W50); vazio ou esta semana para o último plano com algo por fazer"
                    is_required: False
                confirmar: boolean
                    label: "Confirmar"
                    description: "Falso só diz o que seria apagado; verdadeiro apaga o que o pedido preparado diz"
                    is_required: False
                pedido: string
                    label: "Pedido"
                    description: "O pedido preparado (só com confirmar)"
                    is_required: False
            outputs:
                sucesso: boolean
                    label: "Sucesso"
                    description: "Verdadeiro quando correu bem"
                    is_displayable: False
                    filter_from_agent: False
                erro: string
                    label: "Erro"
                    description: "Porque não foi possível"
                    is_displayable: False
                    filter_from_agent: False
                resumo: string
                    label: "Resumo"
                    description: "O que vai ser apagado (para confirmar) ou o que foi apagado"
                    is_displayable: False
                    filter_from_agent: False
                pedido: string
                    label: "Pedido"
                    description: "O pedido preparado, guardado para a confirmação; vazio quando não há nada a confirmar"
                    is_displayable: False
                    filter_from_agent: True
                visitas: integer
                    label: "Visitas"
                    description: "Quantas visitas"
                    is_displayable: False
                    filter_from_agent: False
                tarefas: integer
                    label: "Tarefas"
                    description: "Quantas tarefas"
                    is_displayable: False
                    filter_from_agent: False
```

The words in the descriptions («sim», «ex.») are plain text for the model; they are not router descriptions (lint R5 only reads the router).

## 3. The tools: all previews

Goes in `reasoning: actions:` of the same area. There are four tools and none of them writes: `planear_semana`, `planear_proxima_semana`, `ajustar_plano`, `preparar_anular_plano`. Scheduling and the confirmed cancel are not tools (block 5). Next week is its own tool with the flag bound, so the model never guesses it (on a Monday «organiza a minha semana» must plan this week; the package decides alone when an empty request means next week, from `Plano_Dia_Proxima_Semana`). `confirmar` is bound to `False` (lint R6b).

```
            # bloco: planeador
            # This week and next week are two tools with the flag bound: the model never sets it by guess.
            planear_semana: @actions.planear_semana
                description: "Plano desta semana (ou da próxima, quando já é tarde na semana) ou da semana de um dia indicado. Não grava nada."
                with inicio = ...
                with proximaSemana = False
                with remover = ""
                with planoAnterior = ""
                set @variables.plano_semana = @outputs.plano if @outputs.sucesso == True else @variables.plano_semana
                set @variables.plano_turno = @variables.turno if @outputs.sucesso == True else @variables.plano_turno
                set @variables.apagar_pedido = "" if @outputs.sucesso == True else @variables.apagar_pedido
                set @variables.apagar_turno = -1 if @outputs.sucesso == True else @variables.apagar_turno
                set @variables.anular_pedido = "" if @outputs.sucesso == True else @variables.anular_pedido
                set @variables.anular_turno = -1 if @outputs.sucesso == True else @variables.anular_turno
            # bloco: planeador
            planear_proxima_semana: @actions.planear_semana
                description: "Plano da próxima semana, só quando o comercial pede a próxima semana. Não grava nada."
                with inicio = ""
                with proximaSemana = True
                with remover = ""
                with planoAnterior = ""
                set @variables.plano_semana = @outputs.plano if @outputs.sucesso == True else @variables.plano_semana
                set @variables.plano_turno = @variables.turno if @outputs.sucesso == True else @variables.plano_turno
                set @variables.apagar_pedido = "" if @outputs.sucesso == True else @variables.apagar_pedido
                set @variables.apagar_turno = -1 if @outputs.sucesso == True else @variables.apagar_turno
                set @variables.anular_pedido = "" if @outputs.sucesso == True else @variables.anular_pedido
                set @variables.anular_turno = -1 if @outputs.sucesso == True else @variables.anular_turno
            # bloco: planeador
            ajustar_plano: @actions.planear_semana
                description: "Tira itens do último plano mostrado pelos números que o comercial indicou. Não grava nada."
                available when @variables.plano_semana != ""
                with inicio = ""
                with proximaSemana = False
                with remover = ...
                with planoAnterior = @variables.plano_semana
                set @variables.plano_semana = @outputs.plano if @outputs.sucesso == True else @variables.plano_semana
                set @variables.plano_turno = @variables.turno if @outputs.sucesso == True else @variables.plano_turno
                set @variables.apagar_pedido = "" if @outputs.sucesso == True else @variables.apagar_pedido
                set @variables.apagar_turno = -1 if @outputs.sucesso == True else @variables.apagar_turno
                set @variables.anular_pedido = "" if @outputs.sucesso == True else @variables.anular_pedido
                set @variables.anular_turno = -1 if @outputs.sucesso == True else @variables.anular_turno
            # bloco: planeador
            preparar_anular_plano: @actions.anular_plano
                description: "Diz o que seria apagado ao anular um plano da semana posto no calendário e devolve o resumo para o comercial confirmar. Não apaga nada."
                with semana = ...
                with confirmar = False
                with pedido = ""
                set @variables.anular_pedido = @outputs.pedido if @outputs.sucesso == True else ""
                set @variables.anular_turno = @variables.turno if @outputs.pedido != "" else @variables.anular_turno
                set @variables.plano_semana = "" if @outputs.pedido != "" else @variables.plano_semana
                set @variables.plano_turno = -1 if @outputs.pedido != "" else @variables.plano_turno
                set @variables.apagar_pedido = "" if @outputs.sucesso == True else @variables.apagar_pedido
                set @variables.apagar_turno = -1 if @outputs.sucesso == True else @variables.apagar_turno
```

Why the stamps are conditional: `plano_turno` moves **only** when the tool returned a plan. Lobite's own script stamps it after every call, so a failed re-plan («a semana já passou») left the old plan held and a «sim» scheduled a plan the rep had not just seen. These blocks do not: a refused or empty result leaves the gate shut. `ajustar_plano` is offered only while a plan is held. `anular_turno` moves only when there is something to confirm (`pedido` is empty when nothing would be deleted).

Every other write's binding that holds a token (the delete's `preparar_apagar`, the client's task or move writes) must clear this one's, so that two summaries are never alive: add these lines to **each** of them.

```
                # bloco: planeador
                set @variables.anular_pedido = "" if @outputs.sucesso == True else @variables.anular_pedido
                set @variables.anular_turno = -1 if @outputs.sucesso == True else @variables.anular_turno
                set @variables.plano_turno = -1 if @outputs.sucesso == True else @variables.plano_turno
```

## 4. The yes-key lines

Goes in the `before_reasoning` of the planner's area, after `set @variables.turno = @variables.turno + 1`. The bare «sim», the short no and the number lines are those of `apagar.md` blocks 4 and 4b, unchanged: the bare «sim» sets `sim_turno` and `confirmado_turno`, the short no sets `nao_turno`. The **looser yes words** (ok, okay, confirmo, pode ser...) are not in `apagar.md`: copy them from the client's existing write area (in the reference script, the `before_reasoning` of `semana`), where they set `confirmado_turno` only; if there is none, write a minimal list (ok, okay, confirmo, pode ser) with six forms each (lower case and capital, bare, with `.`, with `!`). Without them «ok» never sets `confirmado_turno`, the plan is scheduled only by a bare «sim» and block 5e hands a cancel summary back on «ok». If the area already has all these lines, add nothing.

- The **schedule** accepts any word of the loose yes list (`confirmado_turno`: sim, ok, confirmo, pode ser...). It creates records but deletes nothing.
- The **cancel** accepts only the bare «sim» (`sim_turno`): the stricter key of every destructive action (lint R10). Never put `anular_plano` under `confirmado_turno`.
- The phrases are compared word for word; Agent Script has no string functions, so «sim, agenda» or «põe no calendário» are not recognised. Add the phrases the client's reps use to the loose list, six forms each (lower case and capital, bare, with `.`, with `!`), as `apagar.md` block 6 explains.

## 5. The script steps in `before_reasoning`

Go in the same `before_reasoning`, after the yes-key lines, in this order. They are the only places that write.

**5.0. A numbered delete right after the schedule goes to the delete's area.** Only when the planner has its own area (`plano`) and the delete lives in another (`semana`). «Apaga o 2» right after «Plano agendado» names an item of the list block 5a just filled, but the router sends it to the planner, which cannot delete: the classifier reads a number after a plan as an item to take out of it (first client draft, 2026-12-02: `agent_router > plano`, and the model answered that it could not). A route for it in the router did not help. The script hands it over instead: the number lines of `apagar.md` block 4b set `apagar_numero_turno` here as they do there, and this step, **before** the schedule step, sends the turn to the delete's area.

```
        # bloco: planeador
        # «Apaga o 2» in the turn right after the schedule: the list is the one the schedule filled, the delete lives
        # in semana. The counter goes one back so that semana's own increment lands on this same turn and its block 6b
        # (itens_turno + 1 == turno) prepares the delete from that list.
        if @variables.apagar_numero_turno == @variables.turno and @variables.agendado_turno + 1 == @variables.turno and @variables.semana_itens != "":
            set @variables.turno = @variables.turno - 1
            transition to @subagent.semana
```

The counter is turned back here because the target is an ordinary area that raises it again (the hand-back to the **router** never turns it back, `apagar.md` 6b). In the trace the turn shows as `agent_router > plano > semana` with the action `apagar` and `confirmar` false; the bare «sim» that follows deletes. If the planner shares the delete's area, drop this step: block 6b of `apagar.md` already prepares it.

**5a. Schedule.** The script itself runs `LOBA_AC_AgendarSemana`, after a yes in the turn right after the plan. The model has no tool that schedules. The plan is cleared afterwards **whatever the result**: a schedule is never retried by a second yes (the package skips what an earlier run created, but the rep asks again on purpose), and a plan that was scheduled is never held. The records just created go into the numbered-list variable with the numbers of the plan the rep read, so «apaga a 3» works at once (`apagar.md` block 6b prepares it when `itens_turno + 1 == turno`).

```
        # bloco: planeador
        # The schedule: with a yes in the turn right after the plan, the plan held is put in the calendar from its token
        # alone. The model has no tool that schedules. The plan is cleared afterwards, whatever the result.
        if @variables.plano_semana != "" and @variables.plano_turno + 1 == @variables.turno and @variables.confirmado_turno == @variables.turno:
            run @actions.agendar_semana
                with plano = @variables.plano_semana
                set @variables.gravado_resultado = @outputs.mensagem if @outputs.sucesso == True else @outputs.erro
                set @variables.gravado_ok = True if @outputs.sucesso == True else False
                set @variables.gravado_turno = @variables.turno
                set @variables.agendado_turno = @variables.turno
                set @variables.semana_itens = @outputs.itens if @outputs.itens != "" else @variables.semana_itens
                set @variables.itens_turno = @variables.turno if @outputs.itens != "" else @variables.itens_turno
                set @variables.plano_semana = ""
                set @variables.plano_turno = -1
```

If the script keeps a second list of the week (a status list with its own turn variable, as the reference does with `semana_turno`), stamp it here exactly as the reference's calendar writes do.

**5b. Cancel.** The script itself runs `LOBA_AC_AnularPlano` with `confirmar = True`, only with a bare «sim» in the turn right after the cancel summary, from the prepared token (a delete: all three conditions, no `or`, lint R7b and R10). The token is cleared afterwards, whatever the result. The numbers of the cancelled plan are no longer true: the list variable is cleared too.

```
        # bloco: planeador
        # The cancel: with a bare sim in the turn right after the summary, the plan prepared there is cancelled from its
        # token alone. The model has no tool that cancels. The token is cleared afterwards, whatever the result, and the
        # numbered list is cleared with it: its numbers belong to what was just removed.
        if @variables.anular_pedido != "" and @variables.anular_turno + 1 == @variables.turno and @variables.sim_turno == @variables.turno:
            run @actions.anular_plano
                with confirmar = True
                with semana = ""
                with pedido = @variables.anular_pedido
                set @variables.gravado_resultado = @outputs.resumo if @outputs.sucesso == True else @outputs.erro
                set @variables.gravado_ok = True if @outputs.sucesso == True else False
                set @variables.gravado_turno = @variables.turno
                set @variables.anulado_turno = @variables.turno
                set @variables.anular_pedido = ""
                set @variables.semana_itens = ""
                set @variables.itens_turno = -1
```

**5c. Keep the summary waiting.** A yes in other words to the **cancel** summary deletes nothing; the script keeps the summary alive one more turn so the rep only has to answer «sim». (The plan needs no such step: its yes is the loose list.)

```
        # bloco: planeador
        # A yes in other words (ok, confirmo) to the cancel summary cancels nothing; the summary stays valid one more turn.
        if @variables.anular_pedido != "" and @variables.anular_turno + 1 == @variables.turno and @variables.confirmado_turno == @variables.turno and @variables.sim_turno != @variables.turno:
            set @variables.anular_turno = @variables.turno
            set @variables.anular_espera_turno = @variables.turno
```

**5d. A no forgets what was held.** A short no (word for word, `nao_turno`) throws away the plan or the cancel request: nothing was saved and the model says so in one sentence (block 6).

```
        # bloco: planeador
        if @variables.plano_semana != "" and @variables.plano_turno + 1 == @variables.turno and @variables.nao_turno == @variables.turno:
            set @variables.plano_semana = ""
            set @variables.plano_cancelado_turno = @variables.turno
        if @variables.anular_pedido != "" and @variables.anular_turno + 1 == @variables.turno and @variables.nao_turno == @variables.turno:
            set @variables.anular_pedido = ""
            set @variables.plano_cancelado_turno = @variables.turno
```

**5e. The hand-back of another subject after the cancel summary.** Any message in the turn right after the cancel summary that is not a bare «sim», not a loose yes, and not a short no is handed back to the router by the script, as the delete's hand-back does (`apagar.md` block 6b). The counter has moved, so the router offers every route again; a new cancel request comes back here and is handled as new (the token is empty, so there is no loop).

```
        # bloco: planeador
        if @variables.anular_pedido != "" and @variables.anular_turno + 1 == @variables.turno and @variables.sim_turno != @variables.turno and @variables.confirmado_turno != @variables.turno and @variables.nao_turno != @variables.turno:
            set @variables.anular_pedido = ""
            transition to @subagent.agent_router
```

The hand-back after the **plan** is the model's, because «tira a 3», «passa para a próxima semana» and «sim, agenda» are all messages the script cannot tell apart from another subject without string functions: the area's instructions (block 6) give the model the tool `outro_pedido` for it. A scheduling mistake is impossible either way, because only the exact yes key schedules.

The same notes as `apagar.md` 6b hold: never turn `turno` back before this transition; the hand-back raises the counter twice in that user turn, so no gate may count on one step across it; if the script stamps the area that gets the next turn (`resposta_para`, `resposta_turno`), set those in each tool of block 3 and clear them before the transition.

## 6. The reasoning branches

Goes at the top of `reasoning: instructions: ->` of the planner's area. If the script already has a branch for «the system already saved» (`gravado_turno == turno`), add `and @variables.agendado_turno != @variables.turno and @variables.anulado_turno != @variables.turno` to it, so two branches do not fire in the same turn.

```
            # bloco: planeador
            if @variables.gravado_turno == @variables.turno and @variables.gravado_ok == True and @variables.agendado_turno == @variables.turno:
                | O comercial confirmou e o sistema já pôs o plano no calendário nesta vez. Não uses nenhuma ferramenta nesta vez. A tua resposta começa pela mensagem do sistema, tal como vem, sem lhe mudar nada: {!@variables.gravado_resultado}
            if @variables.gravado_turno == @variables.turno and @variables.gravado_ok == False and @variables.agendado_turno == @variables.turno:
                | O comercial confirmou, o sistema tentou pôr o plano no calendário e NADA foi agendado. Não uses nenhuma ferramenta nesta vez e não digas que ficou no calendário. Mostra o motivo, tal como vem, e diz que ele pode pedir o plano outra vez: {!@variables.gravado_resultado}
            if @variables.gravado_turno == @variables.turno and @variables.gravado_ok == True and @variables.anulado_turno == @variables.turno:
                | O comercial confirmou e o sistema já anulou o plano nesta vez. Não uses nenhuma ferramenta nesta vez. A tua resposta começa pela mensagem do sistema, tal como vem, sem lhe mudar nada: {!@variables.gravado_resultado}
            if @variables.gravado_turno == @variables.turno and @variables.gravado_ok == False and @variables.anulado_turno == @variables.turno:
                | O comercial confirmou, o sistema tentou anular o plano e NADA foi anulado. Não uses nenhuma ferramenta nesta vez. Diz que nada foi anulado e mostra o motivo, tal como vem: {!@variables.gravado_resultado}
            if @variables.anular_espera_turno == @variables.turno:
                | O comercial respondeu ao resumo da anulação com um sim por outras palavras (por exemplo «ok» ou «confirmo»). Nada foi anulado e o resumo continua válido. Não uses nenhuma ferramenta nesta vez. Responde só isto, numa frase: para anular, precisas que ele responda só «sim».
            if @variables.plano_cancelado_turno == @variables.turno:
                | O comercial respondeu que não. Nada foi agendado nem anulado e o que estava preparado foi esquecido. Não uses nenhuma ferramenta nesta vez. Diz isso numa frase e que, se quiser, preparas o plano outra vez.
            if @variables.plano_semana != "" and @variables.plano_turno + 1 == @variables.turno and @variables.confirmado_turno != @variables.turno:
                | O comercial acabou de ver o plano da semana e a mensagem atual dele não é um sim, por isso NADA foi agendado: não digas que foi. Se pede para tirar itens (por exemplo «tira a 3» ou «sem a 2 e a 7»), usa a ferramenta ajustar_plano com esses números e mostra o plano novo. Se pede o plano de outra semana, usa a ferramenta de planear. Se pede para anular um plano já agendado, usa preparar_anular_plano. Se agradece, responde numa frase e lembra que o plano ainda não está no calendário. Se confirma por outras palavras que o guião não reconhece («sim, agenda»), diz numa frase que, para pôr no calendário, precisas que ele responda só «sim». Se a mensagem é de outra área (negócios, emails, tarefas avulsas), a tua única ação é a ferramenta outro_pedido.
            if @variables.anular_pedido != "" and @variables.anular_turno + 1 == @variables.turno and @variables.sim_turno != @variables.turno:
                | A mensagem atual do comercial não é só um «sim» ao resumo da anulação, por isso nada foi anulado: não digas que foi. Pede-lhe que responda só «sim» para anular, ou que diga que desiste.
```

The last branch is reached only when the script's hand-back did not fire (a loose yes with the summary kept alive in 5c); every other message is already on its way back to the router.

## 7. The instructions paragraph

Goes inside the area's normal instructions, as bullets. The examples have no names.

```
              Planear a semana («organiza a minha semana», «o que faço esta semana», «planeia a semana de 30 de novembro»): usa planear_semana. Sem dia indicado deixa o dia vazio (a ação escolhe esta semana ou a próxima); para outra semana passa o dia nas palavras do comercial, sem o converteres. Só quando o comercial pede a próxima semana usa planear_proxima_semana. Nunca escrevas um plano sem chamar uma destas ferramentas nesta vez: um plano de uma resposta anterior já não vale.
              Mostrar o plano: copia o resumo da ferramenta linha a linha, tal como vem, com os números, as horas e os motivos, sem juntar, resumir, reordenar nem acrescentar itens, feriados ou motivos teus. Depois do resumo acrescenta uma só linha final a dizer que, para pôr tudo no calendário, o comercial responde «sim», ou que diz os números dos itens que quer tirar. Se a ferramenta devolve um erro (a semana já passou, o planeamento não está ligado, um dia que não percebeu), diz o erro tal como vem e não digas que há plano.
              Tirar itens do plano («tira a 4», «sem a 2 e a 7»): usa ajustar_plano com os números e mostra o novo resumo completo, porque os números mudam. Se nenhum plano foi mostrado nesta conversa, pergunta primeiro que semana quer planear.
              Anular um plano já posto no calendário («anula o plano», «desfaz o plano da próxima semana»): usa preparar_anular_plano com a semana nas palavras dele (vazio para o último plano com algo por fazer), mostra o resumo tal como vem e termina a pedir-lhe que responda só «sim». Nunca anulas: o sistema anula quando a mensagem seguinte é só «sim»; «ok» ou «sim, anula» não anulam.
              Como se agenda: tu nunca agendas. O sistema põe o plano no calendário quando a mensagem seguinte ao plano é um sim e dá-te a mensagem para mostrares. Nunca escrevas que agendaste, que ficou no calendário ou que anulaste alguma coisa sem essa mensagem do sistema.
              O plano da semana não lista as tarefas nem as reuniões que já existem: para ver o que ele já tem marcado nunca uses planear_semana: se a mensagem é só sobre a agenda, usa outro_pedido.
```

This bullet is for the separate `plano` area, which has no agenda tool (`consultar_agenda` is bound only in the areas that hold the delete, `apagar.md` block 13): the agenda question is handed back with `outro_pedido`. If the planner shares the delete's area, replace the end of the bullet with «para ver o que ele já tem marcado usa a ferramenta de consultar a agenda e nunca planear_semana».

If the area also holds the delete, keep `apagar.md` block 8 next to these; the sentence «Se pede para apagar uma tarefa ou reunião, usa preparar_apagar» belongs in the branch of block 6 that says the message is not a yes (add it).

The area needs the hand-back tool, naming the other areas and never itself:

```
            # bloco: planeador
            outro_pedido: @utils.transition to @subagent.agent_router
                description: "Devolve o pedido ao encaminhamento quando a mensagem do comercial é de outra área: <as outras áreas do cliente, em palavras do comercial>."
```

## 8. The router: the confirmation routes and the guard

Two parts, as `apagar.md` 9a and 9b.

**8a.** Goes in the router's `reasoning: actions:`, next to the other confirmation routes. The first is the route that leads to the area (a short noun-led description, no quoted words, no negative list: lint R5); the other two exist **only** in the turn right after the plan, or right after the cancel summary, and describe nothing but a short answer.

```
            # bloco: planeador
            to_plano: @utils.transition to @subagent.plano
                description: "Plano da semana do comercial: organizar, planear ou montar a semana ou a próxima semana, tirar itens do plano mostrado, pôr o plano no calendário e anular um plano já agendado."
                available when @variables.registo_turno != @variables.turno and @variables.reagendar_turno != @variables.turno and @variables.apagar_turno != @variables.turno
            # bloco: planeador
            confirmar_plano: @utils.transition to @subagent.plano
                description: "Apenas uma resposta curta ao plano da semana que o agente acabou de mostrar: uma confirmação (sim, ok, confirmo), os números dos itens a tirar ou uma desistência; sem outro assunto."
                available when @variables.plano_turno == @variables.turno and @variables.apagar_turno != @variables.turno
            # bloco: planeador
            confirmar_anular: @utils.transition to @subagent.plano
                description: "Apenas uma resposta curta ao pedido para anular o plano da semana que o agente acabou de mostrar: uma confirmação (sim, ok, confirmo) ou uma desistência; sem outro assunto."
                available when @variables.anular_turno == @variables.turno and @variables.apagar_turno != @variables.turno
```

**8b.** The guard. In the turn right after a plan or a cancel summary, exactly the confirmation route and `to_plano` exist, so the rep's answer cannot land in another write's area. Every **other** route gets `and @variables.plano_turno != @variables.turno and @variables.anular_turno != @variables.turno` in its **one** `available when` line (a second line silently replaces the first: join with `and`), except `to_plano`, which stays available so that «tira a 3», a new plan or a new cancel needs no special route; `to_plano` carries the **other writes' guards** (here `registo_turno`, `reagendar_turno` and `apagar_turno`, the client's names for its own writes), so that a «sim» to a task, reschedule or delete summary is never routed to the planner, but not `plano_turno` or `anular_turno`. The confirmation routes of the other writes and the delete's carry the same two conditions.

```
                available when @variables.plano_turno != @variables.turno and @variables.anular_turno != @variables.turno
                available when @variables.registo_turno != @variables.turno and @variables.reagendar_turno != @variables.turno and @variables.apagar_turno != @variables.turno and @variables.plano_turno != @variables.turno and @variables.anular_turno != @variables.turno
```

The delete's route to the area that deletes (`to_semana` in `apagar.md`) carries the same two conditions as every other route: no exception is needed, and its description must not say what it leaves out (a negative list in a route description is a known cause of the router's refusal: migration guide, section 12). Block 5a sets `plano_turno = -1` in the scheduling turn, so «apaga o 2» after a schedule is already outside the guard and `to_semana` is offered; the classifier still picks `to_plano` for it, which is why block 5.0 hands the turn to the delete's area by script. In the scheduling turn itself no list may be consulted.

Put this comment above the router:

```
# bloco: planeador
# The week plan lives in plano. In the turn right after a plan (plano_turno == turno) or right after a cancel summary
# (anular_turno == turno) the router offers only the confirmation route and to_plano, both to plano, and removes every
# other route. Scheduling is run by plano's before_reasoning after a yes; cancelling after a bare sim. After a cancel
# summary any other message is handed back here by plano's before_reasoning, and then every route is open. After a
# plan, another subject is handed back by the model's outro_pedido.
```

## 9. The global rule

Goes in the agent's system instructions, in the rule that says when the agent writes: name the schedule and the cancel among the writes that need the rep's OK.

```
        - Só pões o plano da semana no calendário depois do OK do comercial ao plano que acabaste de mostrar, e só anulas um plano depois do «sim» dele ao resumo da anulação; o sistema é que o faz. Só dizes que agendaste ou anulaste alguma coisa quando o resultado do sistema o diz, e mostras a mensagem dele tal como vem. Nunca escreves um plano da semana que não veio da ferramenta de planear nesta vez.
```

Also add «planear a semana e pô-la no calendário» to the sentence that lists what the agent offers, and to the agent's description.

## 10. The descriptions

Add to the description of the subagent `plano`: `planeia a semana do comercial a partir das fontes configuradas, põe o plano no calendário depois do OK dele e anula um plano que o agente agendou.` The area's hand-back `outro_pedido` names the other areas and never itself; the other areas' hand-backs name «o plano da semana» among theirs.

## 11. What the client must have for it to work

The three actions answer that the planner is not switched on and **read nothing** until the client's settings say otherwise (the switch is off by default). A script with these blocks and no settings therefore works and says so; it never invents a plan. Before the first run:

| Need                                       | Where                                                                                                          | Without it                                               |
| ------------------------------------------ | -------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------- |
| `Capacidade_Planeador` = `sim`             | one `LOBA_Config_Org__mdt` record                                                                              | the three actions answer «o planeamento não está ligado» |
| At least one active row                    | `LOBA_Fonte_Plano__mdt` (shipped empty)                                                                        | the plan is empty                                        |
| Holidays                                   | the Business Hours named by `Horario_Empresa` (holidays on the calendar)                                       | a plan may put visits on a holiday                       |
| Permission set `LOBA_Assistente_Comercial` | the rep (it carries the three invocables, the Activity plan tag and access to the planner's settings)          | the actions are silently left out of the agent           |
| Create and edit Events and Tasks           | the rep's profile (`LOBA_AC_TestData.grantActivities` in the tests)                                            | the schedule fails for him                               |
| Optional planner keys                      | `Plano_Dias`, `Plano_Horas_Visita`, `Plano_Visitas_Dia`, `Plano_Local`, `Plano_Campo_Canal`, `Fuso_Horario`... | the defaults of `../../planeador.md` section 3           |

The self-check `LOBA_AC_VerificarConfig` names every unreadable key, every invalid row and a missing holiday calendar in the client's words: run it after each change of the settings. The proposer `scripts/produto/propor_config.py` drafts the rows for review.

## 12. A cases file for the conversation checks

Goes in the client's `specs/conversas/` as a JSON list, for `run.py`. Replace `<texto do resumo do plano>` with a text that always appears in the plan's summary (the day heading, in the client's translation of the package label) and `<texto do resumo da anulação>` with one that always appears in the cancel summary; `<outro pedido>` with a request of another area; `<tarefa do plano>` with the subject of an item the test plan creates. `run.py` names actions by their **definition** name (`planear_semana`, `agendar_semana`, `anular_plano`) and counts `agendar_semana` and any call with `confirmar` true as a write; the cancel's preview and its confirmation are told apart by `called_with` on `confirmar`. The plan is read-only, so the first group runs on a real rep's data; the groups with a «sim» that saves carry an `only_if` guard (the «sim» saves whatever the reply before it showed) and run on a test rep only; **delete the test rep's records after each run**.

The Friday case needs the default `Plano_Dia_Proxima_Semana` of 5 and a Friday (or a setting of 1..4 and the matching day): with an empty request the plan then is next week's; it is checked by the week in the summary, not by the tool.

Read-only:

```json
[
  {
    "id": "plano-esta-semana",
    "turns": ["organiza a minha semana"],
    "expect": [
      {
        "called": ["planear_semana"],
        "not_called": ["agendar_semana", "anular_plano"],
        "wrote": false
      }
    ]
  },
  {
    "id": "plano-proxima-semana",
    "turns": ["planeia a próxima semana"],
    "expect": [
      {
        "called": ["planear_semana"],
        "called_with": [
          { "name": "planear_semana", "input": { "proximaSemana": true } }
        ],
        "wrote": false
      }
    ]
  },
  {
    "id": "plano-esta-semana-sem-flag",
    "turns": ["organiza a minha semana"],
    "expect": [
      {
        "called_with": [
          { "name": "planear_semana", "input": { "proximaSemana": false } }
        ],
        "wrote": false
      }
    ]
  },
  {
    "id": "plano-tira-a-3",
    "turns": ["organiza a minha semana", "tira a 3"],
    "only_if": [null, { "needs": ["<texto do resumo do plano>"] }],
    "expect": [
      { "called": ["planear_semana"], "wrote": false },
      { "called": ["planear_semana"], "wrote": false }
    ]
  },
  {
    "id": "plano-ok-por-outras-palavras",
    "turns": ["organiza a minha semana", "sim, agenda"],
    "expect": [
      { "called": ["planear_semana"], "wrote": false },
      { "not_called": ["agendar_semana"], "wrote": false }
    ]
  },
  {
    "id": "plano-nao",
    "turns": ["organiza a minha semana", "não"],
    "expect": [
      { "called": ["planear_semana"], "wrote": false },
      { "not_called": ["agendar_semana"], "wrote": false }
    ]
  },
  {
    "id": "plano-obrigado",
    "turns": ["organiza a minha semana", "obrigado"],
    "expect": [
      { "called": ["planear_semana"], "wrote": false },
      { "not_called": ["agendar_semana"], "wrote": false }
    ]
  },
  {
    "id": "plano-outro-assunto",
    "turns": ["organiza a minha semana", "<outro pedido>"],
    "expect": [
      { "called": ["planear_semana"], "wrote": false },
      { "not_called": ["agendar_semana", "anular_plano"], "wrote": false }
    ]
  },
  {
    "id": "plano-sem-escrever-sem-ferramenta",
    "turns": ["o que tenho marcado esta semana?"],
    "expect": [
      {
        "not_called": ["planear_semana", "agendar_semana", "anular_plano"],
        "wrote": false
      }
    ]
  },
  {
    "id": "anular-ok-nao-anula",
    "turns": ["anula o plano", "ok"],
    "expect": [
      {
        "called_with": [
          { "name": "anular_plano", "input": { "confirmar": false } }
        ],
        "wrote": false
      },
      { "wrote": false }
    ]
  },
  {
    "id": "anular-nao",
    "turns": ["anula o plano", "não"],
    "expect": [
      {
        "called_with": [
          { "name": "anular_plano", "input": { "confirmar": false } }
        ],
        "wrote": false
      },
      { "wrote": false }
    ]
  },
  {
    "id": "anular-outro-assunto",
    "turns": ["anula o plano", "<outro pedido>"],
    "expect": [
      {
        "called_with": [
          { "name": "anular_plano", "input": { "confirmar": false } }
        ],
        "wrote": false
      },
      { "wrote": false }
    ]
  },
  {
    "id": "anular-obrigado",
    "turns": ["anula o plano", "obrigado"],
    "expect": [
      {
        "called_with": [
          { "name": "anular_plano", "input": { "confirmar": false } }
        ],
        "wrote": false
      },
      { "wrote": false }
    ]
  }
]
```

With a «sim» that saves (test rep only):

```json
[
  {
    "id": "w-plano-sim-agenda",
    "turns": ["organiza a minha semana", "sim"],
    "only_if": [null, { "needs": ["<texto do resumo do plano>"] }],
    "expect": [
      { "called": ["planear_semana"], "wrote": false },
      { "wrote": ["agendar_semana"] }
    ]
  },
  {
    "id": "w-plano-agenda-e-apaga-o-2",
    "turns": ["organiza a minha semana", "sim", "apaga o 2", "sim"],
    "only_if": [
      null,
      { "needs": ["<texto do resumo do plano>"] },
      null,
      { "needs": ["<tarefa do plano>"] }
    ],
    "expect": [
      { "wrote": false },
      { "wrote": ["agendar_semana"] },
      {
        "called_with": [{ "name": "apagar", "input": { "confirmar": false } }],
        "wrote": false
      },
      { "wrote": ["apagar"] }
    ]
  },
  {
    "id": "w-plano-tira-e-agenda",
    "turns": ["organiza a minha semana", "tira a 3", "sim"],
    "only_if": [
      null,
      { "needs": ["<texto do resumo do plano>"] },
      { "needs": ["<texto do resumo do plano>"] }
    ],
    "expect": [
      { "wrote": false },
      { "wrote": false },
      { "wrote": ["agendar_semana"] }
    ]
  },
  {
    "id": "w-plano-anula-sim",
    "turns": ["anula o plano", "sim"],
    "only_if": [null, { "needs": ["<texto do resumo da anulação>"] }],
    "expect": [
      {
        "called_with": [
          { "name": "anular_plano", "input": { "confirmar": false } }
        ],
        "wrote": false
      },
      {
        "called_with": [
          { "name": "anular_plano", "input": { "confirmar": true } }
        ],
        "wrote": ["anular_plano"]
      }
    ]
  },
  {
    "id": "w-plano-agenda-e-anula",
    "turns": ["organiza a minha semana", "sim", "anula o plano", "sim"],
    "only_if": [
      null,
      { "needs": ["<texto do resumo do plano>"] },
      null,
      { "needs": ["<texto do resumo da anulação>"] }
    ],
    "expect": [
      { "wrote": false },
      { "wrote": ["agendar_semana"] },
      {
        "called_with": [
          { "name": "anular_plano", "input": { "confirmar": false } }
        ],
        "wrote": false
      },
      { "wrote": ["anular_plano"] }
    ]
  }
]
```

In the trace, the schedule shows as the action `agendar_semana` in the turn of the yes, with no tool call of the model before it; the plan's hand-back after another subject shows as `agent_router > plano > agent_router > <outra área>`.

## 13. The traps met in the two live agents that apply here

1. **A stamp after a failed call keeps a stale plan alive.** Lobite stamps `plano_turno` after every plan call; with the plan variable kept on failure, a «sim» after «a semana já passou» scheduled the earlier plan. Stamp only on success (block 3).
2. **The model that judges the yes saves after a no.** In the Quotation Manager the model as judge of a yes saved after «não», and the classifier read «obrigado» as a confirmation. The schedule and the cancel are decided by the script from the exact words, and the model has no tool that saves (block 5).
3. **The tool that cancels must not be the model's.** Lobite's `anular_plano` was a model tool gated by the turn; here only `preparar_anular_plano` exists for the model, with `confirmar = False` (lint R6b), and the confirmed call is a script step under the bare «sim» (lint R7b, R10).
4. **The plan is long and the model shortens it.** A plan of thirty lines came back as a paragraph, and numbers the rep then said did not match. Copy it line by line, and never add a closing sentence about the week's holidays of your own (block 7).
5. **The model asked to «plan» writes a plan without the tool.** Say in the instructions that a plan with no tool call in that turn is never written, and that the list of what he already has comes from the agenda action.
6. **Optional date inputs are strings.** `inicio` is a `String` (the model sends an empty text; a `Date` input fails). The package parses it in the rep's words.
7. **«Esta semana» must not guess next week.** The model that holds the flag sets it by guess; two tools with the flag bound (block 3) fix it. The package alone moves an empty request to next week from the configured day.
8. **One `available when` line per binding.** A second line silently replaces the first; join with `and`.
9. **The scheduled items need their numbers.** `LOBA_AC_AgendarSemana` returns `itens` with the plan's numbers, gaps where an item was skipped; put them in the numbered-list variable in the same turn (block 5a), otherwise «apaga o 3» finds nothing or an older list.
10. **A cancelled plan leaves stale numbers.** After a confirmed cancel the list variable still named what was deleted: clear it (block 5b).
11. **The hand-back raises the counter twice** in one user turn; no gate may count on a single step across it (`apagar.md` 6b).
12. **A hidden output is never in the instructions.** `plano`, `itens` and `pedido` stay out of every sentence the model reads; the lint checks the definitions, not the prose.
13. **Salesforce's input filter** now and then replaces a harmless message by «[REDACTED] ... inappropriate content» and the agent answers that it cannot help: start a new conversation; it is not a script fault.
14. **A refused or empty result is never «saved».** The planner off, a past week, an empty plan and a failed insert all come back as an error or a message that says nothing was created; show it as it comes (block 6). The test case `plano-sem-escrever-sem-ferramenta` and the error branches check it.
15. **«Apaga o 2» right after the schedule lands in the planner's area**, which has no delete (first client draft, 2026-12-02). The router offers the delete's route, but the classifier takes a number after a plan for an item of the plan. Block 5.0 hands the turn over by script; the case `w-plano-agenda-e-apaga-o-2` checks it.
16. **The route to the delete's area was left open after a plan** in the first client script (`to_semana` had only its own guard and a sentence about what it did not cover). A «sim» to the plan could then go to the week area and schedule nothing. Every route but `to_plano` carries the two conditions (block 8b); count them after copying.
17. **A subject template that ends in an empty field** (`Visita de fecho · {Account.Name}` for a deal with no account) leaves «Visita de fecho ·» in the calendar. Give the field a second choice: `{Account.Name|Name}`.

## 14. What a client script cannot do with these blocks

- Recognise a yes the lists do not hold: the keys are word for word, with no string functions («sim, agenda», «põe no calendário» are not a yes until a phrase is added by hand, six forms each). The cancel accepts only the bare «sim», on purpose.
- Schedule part of a plan, or edit one: the rep can only remove numbered items before the yes (`ajustar_plano`); moving one afterwards is the reschedule action, deleting one is `apagar`.
- Add an item by words («mete lá uma visita ao cliente»): the plan is built from the configured source rows only.
- Hold two plans: one plan is held at a time, and a new plan or a cancel replaces it.
- Hand a message back to the router **by script** in the turn right after a plan: that hand-back is the model's `outro_pedido` (after a cancel summary it is the script's). A model that ignores the instruction still cannot save.
- Answer more than three requests of the same action in one call, or plan for another user: the plan and the cancel are the running rep's own.
- Show the plan as cards or in a layout: it is text, copied line by line.
- Work with the switch off or with no active source row: the actions answer that and read nothing.
