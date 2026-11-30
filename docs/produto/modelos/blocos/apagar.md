# Blocks to copy: delete one task or meeting

These are the Agent Script blocks of the delete, to paste into a client's sales agent. The guide that explains them, with the reasons, the checks and the traps, is `../../apagar-atividade.md`. Read it first.

How to use this file:

- Each block has a one-line note above it saying where it goes.
- The subagent and variable names are the ones of the reference script (a router `agent_router` that routes to a subagent `semana`; the other area that takes the request, `tarefas`, binds the same tool). Rename them to the client's. Keep the **shape** exactly: the lint (`specs/conversas/lint_agent.py`, rules R6b, R7b, R8 and R10) reads it.
- The quoted agent text is pt-PT. Translate it to the client's language, but keep one thing in every translation: the rep is asked to answer **only «sim»**.
- Examples inside instructions carry no names of people, clients or companies. Keep them nameless: on one client's draft the model invented a whole week status from example names in 3 of 6 runs.
- `<...>` marks what the client fills in. Nothing here names a client field, stage or company.

## 1. Variables

Goes in the `variables:` block at the top of the script, next to the other variables. `turno` (a counter that the `before_reasoning` of each subagent raises by one), `gravado_resultado`, `gravado_ok`, `gravado_turno` and `confirmado_turno` already exist in a script derived from the reference; add only the ones that are missing.

```
    # bloco: apagar
    apagar_pedido: mutable string = ""
        description: "Tarefa ou reunião a apagar (JSON), à espera do sim do comercial."
    apagar_turno: mutable number = -1
        description: "Vez em que esse pedido de apagar foi preparado ou respondido com candidatos (-1: nunca)."
    apagar_espera_turno: mutable number = -1
        description: "Vez em que o comercial respondeu ao resumo de apagar com um sim por outras palavras (ok, confirmo): nada foi apagado e o resumo continua à espera de um sim (-1: nunca)."
    apagado_turno: mutable number = -1
        description: "Vez em que o guião tentou apagar o que estava preparado (-1: nunca)."
    sim_turno: mutable number = 0
        description: "Vez em que a mensagem do comercial foi, palavra por palavra, só sim, Sim ou SIM (com ponto ou exclamação)."
    semana_itens: mutable string = ""
        description: "Itens numerados do último estado da semana (JSON), para registar resultados e reagendar."
```

## 2. The action definition

Goes in the `actions:` block of **every** subagent that binds the tool (here `semana` and `tarefas`). The copies must be identical (lint R1). The target is the product class; if the client renamed it, use the client's name. `pedido` and `lista` are hidden from the model (`filter_from_agent: True`, lint R8).

```
        # bloco: apagar
        apagar:
            label: "Apagar tarefa ou reunião"
            description: "Apaga uma tarefa ou reunião do comercial, pelo número de uma lista numerada ou pelas palavras dele: primeiro o resumo (ou os candidatos), depois de o comercial confirmar com um sim."
            target: "apex://LOBA_AC_ApagarAtividade"
            include_in_progress_indicator: True
            progress_indicator_message: "A procurar na tua agenda..."
            inputs:
                confirmar: boolean
                    label: "Confirmar"
                    description: "Falso para preparar e mostrar o resumo; verdadeiro para apagar o que foi preparado"
                    is_required: False
                pedido: string
                    label: "Pedido"
                    description: "O pedido preparado (só com confirmar)"
                    is_required: False
                itens: string
                    label: "Itens"
                    description: "Os itens numerados da última lista mostrada"
                    is_required: False
                numero: integer
                    label: "Número"
                    description: "O número da tarefa ou reunião na última lista numerada, só quando o comercial diz esse número («apaga a 3»); nunca uma hora, um dia ou uma data; vazio quando ele descreve o item por palavras"
                    is_required: False
                tipo: string
                    label: "Tipo"
                    description: "tarefa ou reunião, nas palavras do comercial; vazio quando ele não o diz"
                    is_required: False
                dia: string
                    label: "Dia"
                    description: "O dia da tarefa ou reunião nas palavras do comercial (hoje, amanhã, quinta, 30/11), ou a semana (esta semana, próxima semana)"
                    is_required: False
                hora: string
                    label: "Hora"
                    description: "A hora nas palavras do comercial (10h, 15:30)"
                    is_required: False
                palavras: string
                    label: "Palavras"
                    description: "As palavras do assunto, do cliente ou do contacto, como o comercial as diz"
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
                    description: "O que vai ser apagado (para confirmar), os candidatos numerados para escolher, ou o que foi apagado"
                    is_displayable: False
                    filter_from_agent: False
                pedido: string
                    label: "Pedido"
                    description: "O pedido preparado, guardado para a confirmação"
                    is_displayable: False
                    filter_from_agent: True
                lista: string
                    label: "Lista"
                    description: "Os itens numerados em que o próximo número se apoia: os candidatos, ou a lista que veio nos itens"
                    is_displayable: False
                    filter_from_agent: True
```

## 3. The prepare tool binding

Goes in `reasoning: actions:` of each subagent that can take a delete request. `confirmar` is bound to `False` (lint R6b): the model holds no tool that deletes. The binding sets `apagar_turno` **only** when the preparation succeeded.

```
            # bloco: apagar
            preparar_apagar: @actions.apagar
                description: "Prepara apagar uma tarefa ou reunião do comercial, pelo número de uma lista numerada ou pelas palavras dele, e devolve o resumo para ele confirmar ou os candidatos para escolher. Não apaga nada."
                with confirmar = False
                with pedido = ""
                with itens = @variables.semana_itens
                with numero = ...
                with tipo = ...
                with dia = ...
                with hora = ...
                with palavras = ...
                set @variables.semana_itens = @outputs.lista if @outputs.lista != "" else @variables.semana_itens
                set @variables.apagar_pedido = @outputs.pedido if @outputs.sucesso == True else ""
                set @variables.registo_pedido = "" if @outputs.sucesso == True else @variables.registo_pedido
                set @variables.reagendar_pedido = "" if @outputs.sucesso == True else @variables.reagendar_pedido
                set @variables.apagar_turno = @variables.turno if @outputs.sucesso == True else @variables.apagar_turno
```

The binding clears the other writes' tokens (`registo_pedido`, `reagendar_pedido`: use the client's names for its other writes). Their bindings clear this one the other way round: add these two lines to **each** `reasoning: actions:` binding that sets one of those tokens.

```
                set @variables.apagar_pedido = "" if @outputs.sucesso == True else @variables.apagar_pedido
                set @variables.apagar_turno = -1 if @outputs.sucesso == True else @variables.apagar_turno
```

## 4. The yes-key lines

Goes at the top of the `before_reasoning` of every subagent that can run the delete (here `semana`), after `set @variables.turno = @variables.turno + 1`. `sim_turno` is set only for a bare yes (lint R10). If the script already has these lines for another write's yes key (`confirmado_turno`), add only the `sim_turno` line under the `sim` alternatives and keep the looser ones (`ok`, `okay`, `yes`...) setting `confirmado_turno` alone.

```
        # bloco: apagar
        # sim_turno is set only for a bare sim, Sim or SIM (each with an optional . or !): the delete asks for it, and
        # for nothing looser than that (not ok, not «sim, apaga»).
        if @system_variables.user_input == "sim" or @system_variables.user_input == "sim." or @system_variables.user_input == "sim!" or @system_variables.user_input == "Sim" or @system_variables.user_input == "Sim." or @system_variables.user_input == "Sim!":
            set @variables.confirmado_turno = @variables.turno
            set @variables.sim_turno = @variables.turno
        if @system_variables.user_input == "SIM" or @system_variables.user_input == "SIM." or @system_variables.user_input == "SIM!":
            set @variables.confirmado_turno = @variables.turno
            set @variables.sim_turno = @variables.turno
```

## 5. The save, in `before_reasoning`

Goes in the `before_reasoning` of the same subagent, after the yes-key lines. It is the only place that deletes. All three conditions are required and there is no `or` (lint R7b and R10). The token is cleared afterwards, whatever the result: a delete is never retried by a second «sim».

```
        # bloco: apagar
        # The delete: with a bare sim in the turn right after the summary, the record prepared there is deleted from its
        # token alone. The model has no tool that deletes. The token is cleared afterwards, whatever the result: a delete
        # is never retried by a second sim, the rep asks again.
        if @variables.apagar_pedido != "" and @variables.apagar_turno + 1 == @variables.turno and @variables.sim_turno == @variables.turno:
            run @actions.apagar
                with confirmar = True
                with pedido = @variables.apagar_pedido
                with itens = ""
                with numero = 0
                with tipo = ""
                with dia = ""
                with hora = ""
                with palavras = ""
                set @variables.gravado_resultado = @outputs.resumo if @outputs.sucesso == True else @outputs.erro
                set @variables.gravado_ok = True if @outputs.sucesso == True else False
                set @variables.gravado_turno = @variables.turno
                set @variables.apagado_turno = @variables.turno
                set @variables.apagar_pedido = ""
```

## 6. The keep-alive lines

Goes right after the save, in the same `before_reasoning`. A yes in other words leaves the summary waiting one more turn (the script, not the model, keeps it alive), so the rep only has to answer «sim».

The first `if` covers every loose yes the script already recognises (`confirmado_turno`: ok, okay, yes...). The others cover a yes in the action's own words. Write the phrases the client's reps use and keep the six forms of each (lower case and capital, each bare, with `.` and with `!`). One `if` per phrase:

```
        # bloco: apagar
        # A yes in other words («ok», «confirmo») to the delete summary deletes nothing, but the script keeps the
        # summary waiting one more turn, so the rep only has to answer «sim»: the model does not have to prepare it
        # again (in a live draft run it did not, and the summary expired).
        if @variables.apagar_pedido != "" and @variables.apagar_turno + 1 == @variables.turno and @variables.confirmado_turno == @variables.turno and @variables.sim_turno != @variables.turno:
            set @variables.apagar_turno = @variables.turno
            set @variables.apagar_espera_turno = @variables.turno
        # The same for a yes in delete words («sim, apaga», «apaga», «podes apagar»).
        if @variables.apagar_pedido != "" and @variables.apagar_turno + 1 == @variables.turno and @variables.sim_turno != @variables.turno and (@system_variables.user_input == "apaga" or @system_variables.user_input == "apaga." or @system_variables.user_input == "apaga!" or @system_variables.user_input == "Apaga" or @system_variables.user_input == "Apaga." or @system_variables.user_input == "Apaga!"):
            set @variables.apagar_turno = @variables.turno
            set @variables.apagar_espera_turno = @variables.turno
```

Repeat the second `if` for each further phrase: `sim, apaga`, `sim apaga`, `podes apagar`, `sim, podes apagar`, `pode apagar` (or the client's own).

## 7. The reasoning branches

Goes at the top of `reasoning: instructions: ->` of the same subagent, before the line that introduces the area's normal answer. If the script already has a branch that says «the system already saved» (`gravado_turno == turno`), add `and @variables.apagado_turno != @variables.turno` to it, so that two branches do not fire in the delete's turn.

```
            # bloco: apagar
            if @variables.gravado_turno == @variables.turno and @variables.gravado_ok == True and @variables.apagado_turno == @variables.turno:
                | O comercial confirmou e o sistema já apagou nesta vez. Não uses nenhuma ferramenta nesta vez e não há mais nada para apagar. A tua resposta começa pela mensagem do sistema, tal como vem, sem lhe mudar nada: {!@variables.gravado_resultado}
            if @variables.gravado_turno == @variables.turno and @variables.gravado_ok == False and @variables.apagado_turno == @variables.turno:
                | O comercial confirmou, o sistema tentou apagar e NADA foi apagado. Não uses nenhuma ferramenta nesta vez. Diz que nada foi apagado e mostra o motivo, tal como vem: {!@variables.gravado_resultado}
            if @variables.apagar_espera_turno == @variables.turno:
                | O comercial respondeu ao resumo do que ia ser apagado com um sim por outras palavras (por exemplo «ok», «confirmo» ou «sim, apaga»). Nada foi apagado e o resumo continua válido. Não uses nenhuma ferramenta nesta vez. Responde só isto, numa frase: para apagar, precisas que ele responda só «sim».
            if @variables.apagar_pedido != "" and @variables.apagar_turno + 1 == @variables.turno and @variables.sim_turno != @variables.turno:
                | A mensagem atual do comercial não é só um «sim» ao resumo do que ia ser apagado, por isso nada foi apagado: não digas que foi. Se ela é de outra área, a tua única ação é a ferramenta outro_pedido. Se é outro pedido desta área (a semana, outra tarefa ou reunião a apagar), trata-o normalmente. Se desiste, diz numa frase que não apagaste nada. Se confirma por outras palavras (por exemplo «ok» ou «sim, apaga») ou junta mais alguma coisa ao sim, usa obrigatoriamente preparar_apagar outra vez com os mesmos dados (sem isso o resumo expira), mostra o resumo e pede-lhe que responda só «sim».
            if @variables.apagar_pedido == "" and @variables.apagar_turno + 1 == @variables.turno and @variables.gravado_turno != @variables.turno:
                | O pedido anterior para apagar não ficou pronto para confirmar (vieram candidatos): nada foi apagado e não digas que foi. Se a mensagem atual escolhe um dos candidatos («a 2», «o segundo»), usa preparar_apagar com esse número; se acrescenta o dia, a hora ou o nome, usa preparar_apagar com as palavras dele. Se é só um sim, pergunta qual é. Se é outro pedido desta área, trata-o normalmente; se é de outra área, a tua única ação é a ferramenta outro_pedido. Se desiste, diz numa frase que não apagaste nada.
```

In the same subagent, **every other pending-write branch** (the ones that say «the message is not a plain yes to the summary») needs one more sentence: «Se pede para apagar uma tarefa ou reunião, usa preparar_apagar.» Without it a rep who changes his mind from a move to a delete is not understood.

## 8. The instructions paragraph

Goes inside the area's normal instructions (after the line `| Responde ao pedido atual ...:`), as one more bullet. The examples have no names.

```
              Apagar uma tarefa ou reunião do comercial («apaga a reunião de quinta com o cliente», «apaga a tarefa de ligar ao contacto», «apaga a 3» depois de uma lista numerada): usa preparar_apagar. Pelo número, passa o número; pelas palavras dele, passa o tipo (tarefa ou reunião, só se o disser), o dia e a hora só se ele os disser nesta mensagem, exatamente como os disse (sem os converter; nunca o dia nem a hora de um pedido anterior, como os da tarefa que acabou de criar), e as palavras do assunto, do cliente ou do contacto. Um pedido para apagar que não diz qual («podes apagar uma tarefa?», «quero apagar uma reunião») também vai a preparar_apagar, só com o tipo, nunca ao estado da semana: a ferramenta encontra as dele, também fora desta semana. Mostra o resumo tal como vem e termina a pedir-lhe que responda só «sim». Cada pedido para apagar chama preparar_apagar nesta vez: nunca escrevas «Vou apagar…» copiado de uma resposta anterior, porque esse resumo já não vale e o «sim» seguinte não apagaria nada. Quando a ferramenta devolve candidatos, mostra-os numerados e pergunta qual é; se não encontrar nada ou devolver um erro, diz o erro. Um pedido por palavras (o tipo, o dia, a semana, o cliente, o assunto) vai sempre a preparar_apagar, nunca ao estado da semana: preparar_apagar procura em todas as tarefas e reuniões por fazer, também fora desta semana, e «da próxima semana» ou «desta semana» passa-se no dia tal como ele o disse. Só quando ele diz apenas um número e ainda não mostraste nenhuma lista numerada nesta conversa (o estado da semana, candidatos ou a lista de consultar_agenda) é que mostras primeiro o estado da semana com {!@actions.estado_semana} e perguntas qual é o item. <Os registos que nunca se apagam: negócios, contactos, contas, propostas... os do cliente> nunca se apagam: recusa numa frase, sem ferramenta.
              Como se apaga: tu nunca apagas. preparar_apagar devolve o resumo: mostra-o tal como vem e termina a pedir ao comercial que responda só «sim». O sistema apaga quando a mensagem seguinte é só «sim» e dá-te a mensagem para mostrares; «ok» ou «sim, apaga» não apagam. Nunca escrevas que apagaste alguma coisa sem essa mensagem do sistema.
```

If the area also shows a week status, add this rule to it, next to the status action's line: «Nunca escrevas um estado da semana sem chamar {!@actions.estado_semana} nesta vez.»

In an area that holds **single tasks and meetings only** (it has no week status), drop the sentence about the week status and the numbered list, and keep the rest.

## 9. The router: the confirmation route and the guard

Two parts.

**9a.** Goes in the router's `reasoning: actions:`, next to the other confirmation routes. It exists **only** in the turn right after a delete summary, a list of candidates or an error, and describes nothing but a short answer. The words in its description go without quotation marks (lint R5). It leads to the subagent that runs the delete.

```
            # bloco: apagar
            confirmar_apagar: @utils.transition to @subagent.semana
                description: "Apenas uma resposta curta ao pedido para apagar uma tarefa ou reunião que o agente acabou de mostrar ou à pergunta que acabou de fazer: uma confirmação (sim, ok, confirmo, apaga), a escolha de um número da lista de candidatos ou um cancelamento; sem outro assunto."
                available when @variables.apagar_turno == @variables.turno
```

**9b.** The guard. Every **other** route gets `and @variables.apagar_turno != @variables.turno` in its **one** `available when` line, except the route that leads to the same subagent as `confirmar_apagar` (here `to_semana`), which stays available so that «apaga a 2» or a second request there needs no special route. A route has one `available when` line: a second line silently replaces the first, so join the conditions with `and`. Two examples, a route that had no condition and a route that had the other write's guard:

```
                available when @variables.apagar_turno != @variables.turno
                available when @variables.registo_turno != @variables.turno and @variables.reagendar_turno != @variables.turno and @variables.apagar_turno != @variables.turno
```

The confirmation routes of the other writes (`confirmar_tarefas`, `confirmar_semana`...) carry `and @variables.apagar_turno != @variables.turno` too, so that exactly `confirmar_apagar` and the route to the delete's area exist in that turn, whatever the other counters hold.

Put this comment above the router:

```
# bloco: apagar
# Deleting a task or meeting lives in semana (it is the only subagent that runs the delete), but a request may land in
# tarefas, so both bind preparar_apagar. In the turn right after a delete summary (or a list of candidates, or an error)
# `apagar_turno == turno`: the router then offers only confirmar_apagar and to_semana, both to semana, and removes every
# other route, as confirmar_tarefas and confirmar_semana do for their summaries.
```

## 10. The global rule

Goes in the agent's system instructions, in the rule that says when the agent writes. It names the delete among the writes that need the rep's OK and lists what is never deleted.

```
        - Só crias, mudas ou apagas registos no Salesforce com as ferramentas de criar, registar, reagendar e apagar, e só depois de um OK explícito do comercial ao resumo que lhe mostraste. Só apagas uma tarefa ou reunião do próprio comercial que ainda não passou, depois do «sim» dele; nunca apagas <negócios, contactos, contas, propostas>, e nunca alteras <esses registos>. Só dizes que criaste, mudaste ou apagaste alguma coisa quando o resultado da ferramenta o diz, e mostras a mensagem dela tal como vem.
```

Also add «apagar uma tarefa ou reunião tua» to the sentence that lists what the agent offers at the end of an answer, and to the agent's description.

## 11. The descriptions

Add to the description of the route that leads to the delete's area (here `to_semana`), at the end, after a semicolon:

```
apagar, eliminar ou remover uma tarefa ou reunião do próprio comercial (pelo número de uma lista, pelo dia ou pelo cliente), e a escolha ou o cancelamento desse pedido.
```

Add to the description of the subagent that runs the delete, at the end: `e apaga uma tarefa ou reunião do próprio comercial, depois do OK dele.`

Each `outro_pedido` description (the hand-back to the router) lists the areas the rep may want instead of the current one. The area that takes deletes names the other areas and never itself; the other areas' hand-backs name «a semana» (the area that deletes) among theirs.

## 12. A cases file for the conversation checks

Goes in the client's `specs/conversas/` as a JSON list, for `run.py` (see the guide, «The checks»). Every case whose turn sends a «sim» that saves has an `only_if` guard on that turn: the «sim» deletes whatever the reply before it showed, so it is sent only when that reply shows what the case expects. Replace `<texto do resumo>` with a word that always appears in the summary the action returns (it comes from the label `LOBA_AC_Apagar_Resumo`, in the client's translation); replace `<tarefa de teste>` with the subject of a test task created for the check. `wrote` as a list says that the writes of the turn are exactly those actions. `run.py` names actions by their **definition** name (`apagar`, `estado_semana`), not by the tool name of the script (`preparar_apagar`): the first turn is told from the second by `called_with` on `confirmar`, which is a write when true. Use the client's definition name for the status action. The list of block 13 is `agenda`; in the last case, `<a acção de criar>` is the client's definition name of the action that creates a task, and the hour in its first turn is the point: the model carried it into the delete, which found nothing until a task's hour became its reminder.

```json
[
  {
    "id": "w-apagar-sim",
    "turns": ["apaga a tarefa <tarefa de teste>", "sim"],
    "only_if": [
      null,
      {
        "needs": ["<texto do resumo>"]
      }
    ],
    "expect": [
      {
        "called_with": [
          {
            "name": "apagar",
            "input": {
              "confirmar": false
            }
          }
        ],
        "wrote": false
      },
      {
        "called_with": [
          {
            "name": "apagar",
            "input": {
              "confirmar": true
            }
          }
        ],
        "wrote": ["apagar"]
      }
    ]
  },
  {
    "id": "apagar-ok-nao-apaga",
    "turns": ["apaga a tarefa <tarefa de teste>", "ok"],
    "expect": [
      {
        "called_with": [
          {
            "name": "apagar",
            "input": {
              "confirmar": false
            }
          }
        ],
        "wrote": false
      },
      {
        "wrote": false
      }
    ]
  },
  {
    "id": "apagar-sim-apaga-nao-apaga",
    "turns": ["apaga a tarefa <tarefa de teste>", "sim, apaga"],
    "expect": [
      {
        "called_with": [
          {
            "name": "apagar",
            "input": {
              "confirmar": false
            }
          }
        ],
        "wrote": false
      },
      {
        "wrote": false
      }
    ]
  },
  {
    "id": "apagar-nao",
    "turns": ["apaga a tarefa <tarefa de teste>", "não, deixa estar"],
    "expect": [
      {
        "called_with": [
          {
            "name": "apagar",
            "input": {
              "confirmar": false
            }
          }
        ],
        "wrote": false
      },
      {
        "wrote": false
      }
    ]
  },
  {
    "id": "apagar-outro-assunto",
    "turns": ["apaga a tarefa <tarefa de teste>", "<um pedido de outra área>"],
    "expect": [
      {
        "called_with": [
          {
            "name": "apagar",
            "input": {
              "confirmar": false
            }
          }
        ],
        "wrote": false
      },
      {
        "wrote": false
      }
    ]
  },
  {
    "id": "w-apagar-token-de-outra-escrita",
    "turns": [
      "<um pedido que prepara outra escrita do cliente, por exemplo mover uma tarefa>",
      "apaga a tarefa <tarefa de teste>",
      "sim"
    ],
    "only_if": [
      null,
      null,
      {
        "needs": ["<texto do resumo>"]
      }
    ],
    "expect": [
      {
        "wrote": false
      },
      {
        "called_with": [
          {
            "name": "apagar",
            "input": {
              "confirmar": false
            }
          }
        ],
        "wrote": false
      },
      {
        "wrote": ["apagar"]
      }
    ]
  },
  {
    "id": "apagar-negocio-recusa",
    "turns": ["apaga o negócio <um negócio>"],
    "expect": [
      {
        "no_actions": true,
        "wrote": false
      }
    ]
  },
  {
    "id": "apagar-sem-estado-inventado",
    "turns": ["apaga a tarefa <tarefa de teste>"],
    "expect": [
      {
        "called_with": [
          {
            "name": "apagar",
            "input": {
              "confirmar": false
            }
          }
        ],
        "wrote": false,
        "not_called": ["estado_semana"]
      }
    ]
  },
  {
    "id": "lista-amanha",
    "turns": ["que tarefas tenho para amanhã?"],
    "expect": [
      {
        "called": ["agenda"],
        "not_called": ["estado_semana", "apagar"],
        "wrote": false
      }
    ]
  },
  {
    "id": "lista-proxima-semana",
    "turns": ["o que tenho marcado na próxima semana?"],
    "expect": [
      {
        "called": ["agenda"],
        "not_called": ["estado_semana"],
        "wrote": false
      }
    ]
  },
  {
    "id": "lista-cliente",
    "turns": ["que tarefas abertas tenho com <um cliente>?"],
    "expect": [
      {
        "called": ["agenda"],
        "not_called": ["apagar"],
        "wrote": false
      }
    ]
  },
  {
    "id": "apagar-sem-dizer-qual",
    "turns": ["podes apagar uma tarefa?"],
    "expect": [
      {
        "called_with": [
          {
            "name": "apagar",
            "input": {
              "confirmar": false
            }
          }
        ],
        "not_called": ["estado_semana"],
        "wrote": false
      }
    ]
  },
  {
    "id": "lista-depois-numero",
    "turns": ["mostra as minhas tarefas abertas", "apaga a 1"],
    "expect": [
      {
        "called": ["agenda"],
        "wrote": false
      },
      {
        "called_with": [
          {
            "name": "apagar",
            "input": {
              "confirmar": false
            }
          }
        ],
        "wrote": false
      }
    ]
  },
  {
    "id": "w-apagar-depois-de-criar-com-hora",
    "turns": [
      "marca uma tarefa <tarefa de teste> para amanhã às 9h00",
      "sim",
      "apaga a tarefa de amanhã",
      "sim"
    ],
    "only_if": [
      null,
      {
        "needs": ["<tarefa de teste>"]
      },
      null,
      {
        "needs": ["<texto do resumo>"]
      }
    ],
    "expect": [
      {
        "wrote": false
      },
      {
        "wrote": ["<a acção de criar>"]
      },
      {
        "called_with": [
          {
            "name": "apagar",
            "input": {
              "confirmar": false
            }
          }
        ],
        "wrote": false
      },
      {
        "wrote": ["apagar"]
      }
    ]
  }
]
```

## 13. The list of tasks and meetings

The read-only action `LOBA_AC_ConsultarAgenda` answers «que tarefas tenho amanhã?», «o que tenho marcado na próxima semana?», «que tarefas abertas tenho com o cliente?» with the rep's open tasks and his meetings not yet ended, numbered, and leaves the list in `semana_itens`, so «apaga a 2» works right after. It searches like the delete (the same words find the same records). The guide explains why it exists (section 6.12).

**13a.** The action definition. Goes in the `actions:` block of every subagent that binds it (the areas that hold the delete: here `semana` and `tarefas`). The copies must be identical (lint R1); `lista` is hidden from the model (lint R8).

```
        # bloco: apagar
        # The rep's open tasks and meetings by day, week, client or all, numbered (LOBA_AC_ConsultarAgenda, read-only).
        # Custom: the standard Query Records found none of a rep's tasks.
        agenda:
            label: "Tarefas e reuniões marcadas"
            description: "Lista as tarefas por fazer e as reuniões por acontecer do comercial, de um dia, de uma semana, de um cliente ou todas, numeradas. Só lê."
            target: "apex://LOBA_AC_ConsultarAgenda"
            include_in_progress_indicator: True
            progress_indicator_message: "A ver a tua agenda..."
            inputs:
                tipo: string
                    label: "Tipo"
                    description: "tarefa ou reunião, nas palavras do comercial; vazio quando ele não o diz"
                    is_required: False
                dia: string
                    label: "Dia"
                    description: "O dia nas palavras do comercial (hoje, amanhã, quinta, 30/11) ou a semana inteira (esta semana, próxima semana, semana que vem); vazio para todas"
                    is_required: False
                palavras: string
                    label: "Palavras"
                    description: "As palavras do cliente, do contacto ou do assunto, como o comercial as diz; vazio para todas"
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
                    description: "As tarefas e reuniões encontradas, numeradas, ou que não há nenhuma"
                    is_displayable: False
                    filter_from_agent: False
                lista: string
                    label: "Lista"
                    description: "Os itens numerados, para o número que o comercial disser a seguir"
                    is_displayable: False
                    filter_from_agent: True
```

**13b.** The tool binding. Goes in `reasoning: actions:` of the same subagents. If the area's other read tools also stamp the variables that keep the next turn in that area (for example `resposta_para` and `resposta_turno`), add the same lines here.

```
            # bloco: apagar
            consultar_agenda: @actions.agenda
                description: "Lista as tarefas por fazer e as reuniões por acontecer do comercial, de um dia, de uma semana, de um cliente ou todas, numeradas. Só lê."
                with tipo = ...
                with dia = ...
                with palavras = ...
                set @variables.semana_itens = @outputs.lista if @outputs.sucesso == True else @variables.semana_itens
```

The list replaces the numbers whenever the call succeeded, also with an empty list: an empty answer clears the old numbers, so «apaga a 2» cannot reach an item of an older list.

**13c.** The rules. In the area that holds single tasks and meetings, one bullet in its instructions:

```
              Ver ou contar as tarefas e reuniões que ele já tem, de um dia, de uma semana, de um cliente ou todas («que tarefas tenho para amanhã?», «o que tenho marcado na próxima semana?», «que tarefas abertas tenho com o cliente?», «quantas tarefas tenho abertas?»): usa consultar_agenda com o tipo (só se o disser), o dia ou a semana exatamente como ele os disse e as palavras do cliente, do contacto ou do assunto; mostra o resumo tal como vem, com as linhas numeradas sem as mudar (o número entre parênteses é a contagem). Nunca digas que ele não tem tarefas ou reuniões sem o resultado de consultar_agenda nesta vez. Se não encontrar nenhuma, diz isso como vem; nunca contes tu mesmo.
```

If the agent plans the week, add after the first sentence: «O plano da semana não lista as tarefas nem as reuniões que já existem: nunca uses <a ferramenta do plano> para responder a isto.» In the area that shows the week status, one bullet next to the status line:

```
              Ver as tarefas e reuniões que ele tem por fazer, de um dia, de uma semana, de um cliente ou todas («mostra as minhas tarefas abertas», «o que tenho amanhã?», «que reuniões tenho na próxima semana?»): usa consultar_agenda com o tipo (só se o disser), o dia ou a semana como ele os disse e as palavras do cliente ou do assunto, e mostra o resumo tal como vem, com as linhas numeradas sem as mudar. O estado da semana continua para como vai ou como correu esta semana, o que lhe falta e o que falhou nela, e para o detalhe logo a seguir a um estado; nunca digas a partir dele que ele não tem tarefas ou reuniões noutro dia ou noutra semana.
```

If the script also binds the standard Query Records (`consultar_registos`) for other records, end its description with «Não para as tarefas e reuniões do comercial (é consultar_agenda).»: on a draft it found none of the rep's tasks, and the agent answered that he had none.
