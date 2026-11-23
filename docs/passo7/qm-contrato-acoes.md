# Quotation Manager: one contract for all actions (W4)

The page the plan asks for before any family is switched (`qm-router-plano.md`, W4). It fixes finding R5 of the quotes review: inputs named `proposta` that receive a deal, four ways to preview and save, six names for the text the rep reads. Surveyed on 2026-11-22 from the 15 proposal actions on branch `passo7/qm-w1` (the greeting, `LOBA_UtilizadorAtual`, is outside the contract).

## The contract

**Inputs**

| Name           | Holds                                                                                                               |
| -------------- | ------------------------------------------------------------------------------------------------------------------- |
| `oportunidade` | The deal: its Id or its name (a read also takes an account's name or the record open on the page, as today)         |
| `proposta`     | The quote: its Id or its number. An action that reaches the quote through the deal takes `oportunidade`, not this   |
| `modo`         | `rever`: checks, shows what would be saved and returns `pedido`, saving nothing. Empty: saves the `pedido` it gets  |
| `pedido`       | Only for saving: the text `rever` returned, unchanged. Everything the save needs is in it                           |
| (the rep's)    | What the rep said, in his words, in inputs named for what they are (`necessidades`, `ajustes`, `estado`, `prazo` …) |

**Outputs**

| Name          | Holds                                                                                               |
| ------------- | --------------------------------------------------------------------------------------------------- |
| `sucesso`     | Whether the action did what was asked                                                               |
| `erro`        | One sentence for the rep in pt-PT when it did not                                                   |
| `resumo`      | The text the rep reads: the preview in `rever`, the confirmation after a save, the answer of a read |
| `pedido`      | In `rever`: the request to pass back for the save                                                   |
| `etapaCodigo` | The proposal step after the action, as a neutral code (`1`…`7`, `8A`, `8R`; W2)                     |
| `registos`    | The records to show as cards, when the answer has any                                               |

**The request (`pedido`).** It begins with the Id of the record it was built for, then the values to save, separated by `|`: `<Id>|<value>|<value>`. The save reads the record again, refuses when the Id is another record's («preview of one deal saved on another»), and saves only what the request holds, never what the model says at the OK. `LOBA_DefinirPagamento` (20 November) is the reference: `ERROR_PREVIEW_FIRST` without a request, `ERROR_OTHER_QUOTE` for another record's.

**Rules**

1. A save never runs in the turn of its preview: the script offers it only in a later turn (unchanged, the script's gate).
2. A read never writes, whatever `modo` it gets.
3. Additive until after the delivery: no input or output is renamed or removed, a new input is optional, and with the old inputs an action answers as today. The fallback version (v30) runs on the same classes.
4. An action whose capability is off (W3) refuses in one sentence in `erro`, with `sucesso` false.

## Each action today, and what changes

`*` marks a required input. «Text» is the output the rep reads.

| Action                         | Inputs today                                                                       | Text today               | Preview today                                                     | To reach the contract                                                                                                       |
| ------------------------------ | ---------------------------------------------------------------------------------- | ------------------------ | ----------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------- |
| `LOBA_LerProposta`             | `oportunidade*`                                                                    | `contexto`               | (a read)                                                          | Also `resumo`, `etapaCodigo`, `registos`; `opportunityId` and `oportunidadeId` both stay, the script reads the second       |
| `LOBA_GuardarNecessidades`     | `oportunidade*`, `necessidades*`, `modo`                                           | `resumo`                 | `modo` rever, returns `necessidades`                              | `rever` also returns `pedido`; the save takes `pedido`                                                                      |
| `LOBA_ResumirReunioes`         | `oportunidade*`, `resumo*`, `modo`                                                 | `resumo`                 | `modo` rever, returns `texto`                                     | `rever` also returns `pedido`; the save takes `pedido`                                                                      |
| `LOBA_ProporProdutos`          | `oportunidade*`, `ajustes`, `anteriores`, `acrescentar`, `acrescentados`, `manter` | `proposta`               | It is the preview of `LOBA_GravarProdutos`                        | Also `resumo` and `pedido` (the deal and the lines)                                                                         |
| `LOBA_GravarProdutos`          | `oportunidade*`, `linhasJson*`, `acrescentar`                                      | `resumo`                 | A second action                                                   | Takes `pedido`; `etapaCodigo`                                                                                               |
| `LOBA_PrepararProposta`        | `oportunidade*`, `percentagem`                                                     | `resumo`                 | It is the preview of `LOBA_CriarProposta`                         | Also `pedido` (the deal and the percentage read)                                                                            |
| `LOBA_CriarProposta`           | `oportunidade*`, `percentagem`                                                     | `resumo`                 | A second action                                                   | Takes `pedido`; `registos` next to `registo`; `etapaCodigo`                                                                 |
| `LOBA_ValidarProposta`         | `proposta*`                                                                        | `resumo`                 | None (the script asks first)                                      | Optional `oportunidade`; `etapaCodigo`                                                                                      |
| `LOBA_SubmeterAprovacao`       | `proposta*`, `modo` (submeter or retirar)                                          | `resumo`                 | None (the script asks first)                                      | Optional `oportunidade`; `etapaCodigo`. Its `modo` names two operations, not a preview: it stays, as a documented exception |
| Flow `LOBA_Submeter_Aprovacao` | `propostaId*`                                                                      | (none: `estado`, `erro`) | None                                                              | Also `sucesso` and `resumo`; `proposta` accepted next to `propostaId`                                                       |
| `LOBA_ComentarioAprovacao`     | `proposta*`                                                                        | `comentario`             | (a read)                                                          | Also `resumo`; optional `oportunidade`                                                                                      |
| `LOBA_EstadoProposta`          | `proposta*`, `estado*`, `motivo`, `palavras`, `modo`                               | `resumo`                 | `modo` rever, returns `estadoLido`, `motivoLido`, `palavrasLidas` | `rever` also returns `pedido`; the save takes `pedido`; `etapaCodigo` (W2)                                                  |
| `LOBA_DefinirPagamento`        | `proposta*`, `condicao`, `prazo`, `modo`, `pedido`                                 | `resumo`                 | `modo` rever, returns `pedido`                                    | The reference. Optional `oportunidade`; `etapaCodigo`                                                                       |
| `LOBA_FaseOportunidade`        | `oportunidade*`, `modo` (propor or mudar)                                          | `resumo`                 | `modo` propor, returns `fase`                                     | `rever` accepted as `propor` and returns `pedido`; an empty `modo` with `pedido` saves; `mudar` keeps working               |
| `LOBA_GerarPdf`                | `proposta*`, `modo` (fila, for the button)                                         | `resumo`                 | None (the script asks first)                                      | Optional `oportunidade`. `fila` stays, as a documented exception                                                            |
| `LOBA_ListarPropostas`         | `estado`, `limite`                                                                 | `lista`                  | (a read)                                                          | Also `resumo`                                                                                                               |

Every Apex response already has `sucesso` and `erro`; the Flow has only `erro`.

## Order, family by family

Each family switches its Apex, its tests and its part of the script together, and ships only if it is green on its own (tier 4 of the plan); a family that is not stays on the old inputs.

1. Needs and the meetings summary: `LOBA_GuardarNecessidades`, `LOBA_ResumirReunioes`
2. Products: `LOBA_ProporProdutos`, `LOBA_GravarProdutos`
3. Quote creation: `LOBA_PrepararProposta`, `LOBA_CriarProposta`
4. Validation and approval: `LOBA_ValidarProposta`, `LOBA_SubmeterAprovacao`, the Flow, `LOBA_ComentarioAprovacao`
5. The client's answer and the stage: `LOBA_EstadoProposta`, `LOBA_DefinirPagamento`, `LOBA_FaseOportunidade`
6. PDF and lists: `LOBA_GerarPdf`, `LOBA_ListarPropostas`, `LOBA_LerProposta`

Per family, the proof is the same: for each write a confirm, a cancel and a change-of-deal conversation (`specs/conversas/quotation-manager.json`), the save refusing a request built for another record, and the old inputs answering as before (the fallback's reads and writes).
