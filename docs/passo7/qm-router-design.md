# Quotation Manager: router and subagents — design

The design behind stream W5 of `qm-router-plano.md`. It records what is decided and why, so each step can be checked against it. The Agente Comercial's record of the same change is `docs/passo6/build-notes.md`, «Router and subagents, standard actions (versions 27–29)»: its six rules apply here too.

## The rule we follow (Salesforce's own)

Salesforce's guidance for Agent Script: one block is the default for a focused agent; add a subagent only where the boundary changes the objective, the instructions, the available actions or the authority; never split only to represent the stages of one dialogue; keep each scope to about 12–15 actions. The Quotation Manager is one domain, but its single block holds 28 tools and about 23 000 characters of instructions. So:

- `consultas` and `conversa` are different jobs with different tools: carved out without doubt.
- The cut of the proposal flow into `preparacao` and `ciclo` brings each to about 14 tools, but it is close to a stage cut: **it ships only if it measurably beats the single subagent** on the checks. Until then the flow stays one subagent, `propostas`.

## Target shape

Router `agent_router` on `model://sfdc_ai__DefaultEinsteinHyperClassifier`: it only routes.

| Subagent     | Route description (nouns only, never the rep's words)                                                                                        | Tools                                                                                                                                                                                                                                                                                |
| ------------ | -------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `preparacao` | Preparação e ponto de situação de uma proposta: necessidades, produtos, descontos, total, riscos, rascunho, nova versão, resumo das reuniões | `ler_proposta`, `escolher_candidato`, `rever_necessidades`, `guardar_necessidades`, `propor_produtos`, `recomecar_produtos`, `acrescentar_produtos`, `porque`, `gravar_produtos`, `preparar_proposta`, `criar_proposta`, `rever_resumo`, `resumir_reunioes`, a copy of `propor_fase` |
| `ciclo`      | Proposta já criada: validação, aprovação do gestor, PDF, resposta do cliente, condições de pagamento, fase da oportunidade                   | `ler_proposta`, `escolher_candidato`, `validar_proposta`, `submeter_aprovacao`, `retirar_aprovacao`, `comentario_aprovacao`, `gerar_pdf`, `rever_resposta`, `registar_resposta`, `rever_pagamento`, `registar_pagamento`, `propor_fase`, `mudar_fase`                                |
| `consultas`  | Listas e histórico de propostas (do comercial, de um cliente, de uma oportunidade); abertura de registos; contactos                          | `ler_proposta`, `escolher_candidato`, `listar_propostas`, `abrir_registo`, `consultar_registos`                                                                                                                                                                                      |
| `conversa`   | Cumprimentos; pedidos fora das propostas ou de outro agente; pedidos sem assunto claro                                                       | `cumprimentar` (offered only while the name is empty, as in the Agente Comercial)                                                                                                                                                                                                    |

While the flow is one subagent, `propostas` holds the tools of `preparacao` and `ciclo` together and the route descriptions are merged.

- **Reading the deal lives in every deal subagent; there is no shared entry.** A read-only entry would need a transition in the same turn (two turn increments, two hops). Variables are global, so one read opens every subagent's gates.
- **A read that finds several deals ends the reading for that turn** (2026-11-23): the reads stamp `candidatos_turno`, and neither `ler_proposta` nor `escolher_candidato` exists again in that turn. The rep chooses; once in six runs the model had read one of the candidates by itself and previewed its needs.
- **A subagent that needs the RFP or the notes reads again.** It never relies on another subagent's tool result being in its history.

## The confirmation turn

New variables: `pendente_de: mutable string = ""` and `pendente_turno: mutable number = -1`. The existing `resposta_turno` / `resposta_estado` keep meaning the client's answer.

- **Stamps.** Every tool in a deal subagent sets `pendente_turno = @variables.turno` and a literal `pendente_de`. Its own area, except: `criar_proposta` and the copy of `propor_fase` in `preparacao` stamp `"ciclo"` (the next «sim» belongs there); `ler_proposta` / `escolher_candidato` in `preparacao` and `ciclo` stamp `"passo"` when they succeed and their own area when they do not (a choice among candidates returns to who asked); in `consultas` they stamp `"consultas"`.
- **Router** (a classifier has no hooks; at routing time `turno` still holds the previous turn): `to_preparacao`, `to_ciclo`, `to_consultas`, `to_conversa` are always offered; exactly one `confirmar_<área>` is offered when `pendente_turno == turno`:
  - `confirmar_preparacao`: `pendente_de == "preparacao"`, or `"passo"` with the step in 1–3;
  - `confirmar_ciclo`: `pendente_de == "ciclo"`, or `"passo"` with the step in 4–8;
  - `confirmar_consultas`: `pendente_de == "consultas"`.
  - Description: «Apenas uma resposta curta ao que o agente acabou de mostrar ou perguntar: confirmação, recusa, número de uma lista, percentagem ou correção de uma linha; sem outra oportunidade nem outro assunto.»
- **Subagents.** `before_reasoning` increments `turno`. `outro_pedido` (a transition to the router) is `available when pendente_turno + 1 == turno`: open only before the first tool call of an entry.

After a read, «sim» goes to the owner of that step's write, decided by state, not by the classifier.

### The invariant that keeps «only in the turn after its preview»

`turno` counts subagent entries, and a bounce (A → `outro_pedido` → router → B) increments twice in one user turn. Because every tool stamps `pendente_turno`, `outro_pedido` closes after the first tool call of an entry: a stamp and a later entry are always in different user turns.

| Gate                                                                           | Stamped in → consumed in                                                                | After the split                                                                        |
| ------------------------------------------------------------------------------ | --------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------- |
| `necessidades_turno`, `produtos_turno`, `preparar_turno`, `resumo_turno` (`<`) | `preparacao` → `preparacao`                                                             | Unchanged                                                                              |
| `mostrado_turno` (`<`)                                                         | reads, `criar_proposta`, `ciclo` writes → `validar`, `submeter`, `retirar`, `gerar_pdf` | Unchanged, given the invariant                                                         |
| `resposta_turno`, `pagamento_turno`, `fase_turno` (`+ 1 ==`)                   | `ciclo` → `ciclo`                                                                       | «The next entry»: a «sim» that bounces or is misrouted expires. Stricter, fails closed |

### The yes key (2026-11-23)

The turn gates were not enough. The conversation rounds of 23 November showed that neither model can be the judge of a yes:

| Judge                                                                        | What it did                                                                                                                                                                                                                                                                   |
| ---------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| The subagent's model (one short-answer route, as designed above)             | Created the quote and registered the client's acceptance after a «não» (`canc-proposta`, `canc-resposta-depois-sim`), where v30 refuses; saved the deal on the table after «OK, grava as da Telepizza Braga»; saved the products after an «OK» that followed another question |
| The classifier (a route for a plain yes through a hop that stamped the turn) | Read «obrigado» as a confirmation, and the answer was saved; sent a plain «sim» to the ordinary route, the save was missing and two turns later the model said it was registered                                                                                              |

So no model decides it:

- **Only a word-for-word yes unlocks a save.** `propostas` sets `confirmado_turno = turno` in `before_reasoning` when `@system_variables.user_input` is exactly one of 74 short confirmations («sim», «OK», «confirmo», «pode ser», «sim, regista»…, with the usual capitals and punctuation). The router has no part in it.
- **The save exists only in that turn, right after its preview.** The seven saves of a preview (`guardar_necessidades`, `gravar_produtos`, `criar_proposta`, `registar_resposta`, `registar_pagamento`, `mudar_fase`, `resumir_reunioes`) carry `<preview>_turno + 1 == turno and confirmado_turno == turno`. The four that compared with `<` now expire like the others.
- **The script runs the save, not the model.** With a correct «sim» and the save tool at hand, the model twice answered «gravado» without calling it (`w-conf-reunioes`, `w-conf-apresentei`). So the seven save tools left the model's list: every preview tool names what is on the table (`gravar_pendente`), and with the yes key `before_reasoning` runs that save with the inputs, the gate and the state changes the tool had, and keeps its message (`gravado_resultado`), which the instructions show before the next step. The model has 7 tools fewer and no way to claim a save it did not make: without that message, nothing was saved.
- **A plain no goes to `recusa`**, a subagent with no tools (route `recusar_propostas`, offered under the same condition as `confirmar_propostas`): the reply says nothing was saved, and the preview expires with the turn.
- **Any other wording finds no save**: the instructions tell the model to run the preview tool again and end with «Diz só OK para gravar.» The cost is one more turn for a yes said in other words; the gain is that a «não», an «obrigado», another deal or another subject can never save.
- **A summary to save ends with a yes/no request**, never with alternatives («… ou queres acrescentar alguma nota?»).

`validar_proposta`, `submeter_aprovacao`, `retirar_aprovacao` and `gerar_pdf` keep their gates: the rep also asks for them directly («valida a proposta»), and a no to their question reaches `recusa` like any other. Tried and removed: a reminder shown only on turns without the key (it made the model skip a direct «valida a proposta»).

## Chains

Inside one subagent (unchanged): read → needs / products / summary / add products / meetings summary; needs saved → products; products saved → summary; read → answer preview / payment preview / approval comment; validate → submit; answer saved → stage; payment saved → validate.

| Chain that crosses the cut                                         | Handling                                                                                   |
| ------------------------------------------------------------------ | ------------------------------------------------------------------------------------------ |
| `criar_proposta` → «validar?» → `validar_proposta`                 | Next-turn confirmation; the stamp is `"ciclo"`                                             |
| A status read by `preparacao` at steps 4–7 → the step's question   | `"passo"` → `confirmar_ciclo`                                                              |
| A read at step 8 → the stage proposal in the same turn             | The read tool `propor_fase` is copied into `preparacao`; `mudar_fase` next turn in `ciclo` |
| `ciclo` reads a deal at steps 1–3                                  | `"passo"` → `confirmar_preparacao`, which reads again for the RFP                          |
| Add products while the quote is with the manager → offer to recall | `"passo"` at step 5 → `retirar_aprovacao`                                                  |
| Lists or cards → «prepara a da primeira»                           | An ordinary route, by content                                                              |

## Instructions

- **Global `system:`** keeps today's L14–59, plus the routing sentence, plus everything about reading `ler_proposta`'s output (three subagents hold it): the lines on «fase» / «etapa» / «estado», this deal's and the client's proposals, one call per action and errors as they come, never count or sum, never state a fact that was not read, the conta corrente line, never claim a write without the tool's message, the short question when unclear, a greeting plus a request.
- **Per subagent:** only its own requests, its confirmations list naming the exact pair (preview tool, write tool), and its part of the step guide.
- **Overlaps to resolve (rule 6: two rules that overlap make an unstable answer):**
  - «a tua única ação» against «depois usa…»: each subagent's list names the exact pair.
  - «lê primeiro» against a confirmation: add «numa confirmação não leias outra vez» (a re-read wipes the preview).
  - The PDF «mostrada nesta conversa» becomes «se `gerar_pdf` não estiver disponível».
  - A subagent must not end with a yes/no for a write another subagent holds.
- **Client words in one marked block:** the company and agent names, the product vocabulary and the other agent's name sit together at the top of `system:`, so another client edits one place.

## Definitions and the lint

Only `ler_proposta` (three copies) and `fase_oportunidade` (two) are duplicated; the file grows from 1 350 to about 1 800 lines. The split is produced by a throwaway generator that slices definitions and bindings unchanged, then retired. A permanent lint, `specs/conversas/lint_agent.py`, checks: same-name definitions are identical; same-name bindings differ only on the `pendente_de` line; every tool in a deal subagent stamps `pendente_turno`; each write carries a turn comparison.

## Migration steps (each compiles; each is compared with the previous on the same cases)

1. Still one block: add the `pendente_*` stamps; move the shared lines into `system:`.
2. Router on the classifier, plus `conversa`, plus one subagent `propostas` with everything. Proves the turn counter inside a subagent, and whether a subagent sees an earlier read.
3. Carve out `consultas`. **Shippable.**
4. Split `propostas` into `preparacao` and `ciclo` (generator and lint, the `"passo"` routes, the copy of `propor_fase`). Ships only if it beats step 3.
5. Sweep the conversations; fix by the wording rules.

## What changes when the Apex streams land

- **Step codes (W2).** The gates and the router compare `etapa_codigo` (`1`…`7`, `8A`, `8R`), never the display text.
- **Capabilities (W3).** `ler_proposta` returns the capabilities that are on; each tool's `available when` also reads them.
- **One contract (W4).** Every preview returns `pedido`, a request that names its record and carries what will be saved; the script keeps one pending request (`pedido`, `pedido_tipo`, `pedido_turno`) instead of a variable family per write, and every write is «the next turn only». This also closes the late «OK» that the turn-counter gates of needs, products and the meetings summary allow today.

## Risks and what catches them

| Risk                                                                                   | Caught by                                                                            |
| -------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------ |
| «Sim» reaches the wrong subagent: the write is lost, never a wrong one                 | The confirm cases (route and `wrote`)                                                |
| A write in the turn of its own preview, through a bounce                               | The lint and `run.py`'s always-on assertion                                          |
| A re-read wipes a preview                                                              | `not_called: ler_proposta` on confirm turns                                          |
| Short corrections («tira o 5», «8») take an ordinary route                             | The correct cases                                                                    |
| A subagent without the earlier read invents                                            | Step 2's traces; the re-read rule                                                    |
| The classifier follows the agent's own offer (seen in the Agente Comercial on Fridays) | The yes/no rule above; the change-subject cases                                      |
| The platform's request limit                                                           | One or two streams of conversations, never during a Testing Center round or a deploy |
