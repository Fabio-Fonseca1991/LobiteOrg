# Quotation Manager conversations (`quotation-manager.json`)

Written 2026-11-21 for the baseline of the single block and the router reshape (`docs/passo7/qm-router-plano.md`, W0 and W5).
Expectations say what the agent's instructions promise, not what it did on the day: a failing turn is a finding.

## Files

| File                     | Cases           | What                                                                                                                  |
| ------------------------ | --------------- | --------------------------------------------------------------------------------------------------------------------- |
| `qm-testes.json`         | 29 (QT01..QT29) | `LOBA_Quotation_Manager-testSpec.yaml` as single turns. `called` from `expectedActions`; none expected: `no_actions`. |
| `qm-variacoes.json`      | 40 (QV01..QV40) | `LOBA_Quotation_Manager_Variacoes-testSpec.yaml`, same mapping.                                                       |
| `quotation-manager.json` | 41, 104 turns   | Multi-turn: the five payment cases that existed + 36 for the write gates.                                             |
| `qm-consumo.json`        | 4               | The AI consumption question («quantos tokens gastei com este cliente?»).                                              |
| `qm-aprovacao.json`      | 2, 7 turns      | The manager's decision (2026-11-23): rejected, sent again, approved, PDF, presented. See «The approval story» below.  |

`topic_hoje` in the first two files is today's `expectedTopic`, for comparing with the subagents later. No case has a `route` yet.

```
PYTHONIOENCODING=utf-8 python -I -X utf8 specs/conversas/run.py specs/conversas/quotation-manager.json <out.json> --live --bundle LOBA_Quotation_Manager [--only id,id] [--compare <previous out.json>]
```

Draft previews run as Fabio; for the published agent add `--published --org ricardo` (`--live` is not needed). Run the groups with
`--only`, one stream at a time, with pauses (the org's request limit). Draft as Fabio: the two conversations that submit for
approval (`w-conf-historia` last turn) may refuse, because Fabio has no manager: run those published as Ricardo.

## Groups (id prefixes)

`pagamento-*` (5, existing) · `conf-*` 6 · `canc-*` 7 · `corr-*` 5 · `assunto-*` 5 · `deal-*` 7 · `guarda-*` 2 · `recusa-*` 4.
Any case that really writes starts with `w-` (14 in all, listed below). The others are expected NOT to write, but if the agent
is wrong they can: the safest order is the non-`w-` cases first, and a reset after any run.

## What the `w-` cases change

| Case                        | Deal                                                                | Changes                                                                      |
| --------------------------- | ------------------------------------------------------------------- | ---------------------------------------------------------------------------- |
| `w-pagamento-ok` (existing) | A Brasileira (showcase)                                             | payment condition 50/50, quote back to Draft                                 |
| `w-conf-historia`           | Frangasqueira Nacional (no quote, new client, Levantamento técnico) | needs, product lines, new quote at 8 %, validated, submitted (In Review)     |
| `w-conf-retira`             | Frangasqueira Nacional                                              | **needs `w-conf-historia` first**; recalls the approval, quote back to Draft |
| `w-conf-pdf`                | Casas da Lapa                                                       | a PDF attached to the Presented quote                                        |
| `w-conf-apresentei`         | Casas do Pastor                                                     | payment, validation (Approved), presented, stage change                      |
| `w-conf-pagamento-valida`   | Pousada Convento de Tavira                                          | payment 30/70, quote validated                                               |
| `w-conf-reunioes`           | A Padaria Portuguesa - Sá da Bandeira                               | meetings summary on the deal                                                 |
| `w-canc-validacao`          | Pousada do Castelo de Alvito                                        | payment 30/70, quote back to Draft                                           |
| `w-corr-necessidades`       | Restaurante Fialho (no quote)                                       | needs                                                                        |
| `w-corr-produtos`           | Pousada de São Bartolomeu (no quote)                                | needs and product lines (no quote)                                           |
| `w-corr-percentagem`        | Hotel Rural da Barrosinha (new client)                              | new quote version at 8 %, the first becomes Substituída                      |
| `w-corr-recusa`             | Lx Boutique Hotel                                                   | quote Denied with reason and words                                           |
| `w-corr-prestacoes`         | Pousada de Viseu                                                    | payment 40/30/30, quote back to Draft                                        |
| `w-assunto-pagamento-pdf`   | Pousada Mosteiro de Guimarães                                       | possibly a PDF (turn 2)                                                      |

Showcase deals (Grande Real, Cervejaria Ramiro, A Brasileira, Vila Galé Ponte de Lima) are only read, except the old
`w-pagamento-ok`. `deal-candidatos` and the QT/QV files read them too.

## The approval story (`qm-aprovacao.json`)

Only on the published agent as Ricardo (a draft runs as Fabio, who has no manager), on Frangasqueira Nacional, and with the
manager's decision between the conversations. In order:

1. `w-conf-historia` (`quotation-manager.json`): leaves the quote In Review. Its last answer must not offer to warn the rep.
2. Fabio **rejects** it with a comment (the approval request on his home page, or the quote's Approval History). Ricardo's bell
   rings «Proposta nº … rejeitada».
3. `w-aprov-rejeitada`: the agent says who rejected and the comment; the rep validates and sends it again.
4. Fabio **approves** it. Ricardo's bell rings «Proposta nº … aprovada».
5. `w-aprov-aprovada`: the agent says who approved; PDF; presented.

The bells are Apex (`LOBA_DecisaoAprovacao`, from the Quote trigger). To read Ricardo's from the CLI:
`sf api request rest /services/data/v67.0/connect/notifications --target-org ricardo`.
The answers are checked with `reply_includes` / `reply_excludes` (words the answer must or must not hold).

## Putting it back

The simplest way is `npm run demo:reset` (rebuilds the Passo 3 history for today and reloads it, `docs/demo.md`; the antivirus may
block the script, then run its steps by hand). The sample history is reloaded on 26 November anyway. By hand, per deal: delete the
quotes created (and set the replaced one back to Presented), delete the opportunity lines added, clear
`LOBA_Necessidades_Validadas__c`, `LOBA_Resumo_Reunioes__c`, and set the payment fields of the quote back.

## Not run

The `w-` cases were not run when this was written (only eight non-writing conversations, to check the traces).
