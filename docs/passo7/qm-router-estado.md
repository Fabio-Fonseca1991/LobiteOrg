# Quotation Manager router: checkpoint of 2026-11-22 (night)

Where the work stands and how to pick it up. The plan is `qm-router-plano.md`, the design `qm-router-design.md`, the review `docs/auditoria/revisao-propostas-2026-11-21.md`, the action contract `qm-contrato-acoes.md`. Delete this file when the router version is live.

## The org (LobiteOrg)

- **Quotation Manager v30 is active**: the single-block version with the payment plan. It is the fallback for the demo and the baseline to beat. **Agente Comercial v30 is active.**
- **Nothing of the reshape is deployed.** Every run of 22 November against the org was a dry-run or a conversation.
- **Five non-showcase deals were changed by the baseline conversations** (v30 saved where the cases expect no save, see «The baseline»): Café Arcada and Telepizza Braga (needs saved), Casas da Lapa (the Premium contract's lines saved, its presented quote no longer synced), Zé Manel dos Ossos (quote 00002987 Accepted, deal Ganha), Casas do Pastor (quote 00002988 Accepted). **Reload the Passo 3 data before any more conversations** (Fábio's OK by name: it deletes and reloads sample data).
- Data storage: 3 of 5 MB on 2026-11-22. Testing Center runs of 2026-11-20 may still be there: delete them before a new round (Fábio's OK).

## Git (nothing pushed since 2026-11-22 morning)

| Branch                           | Worktree              | State                                                                                                                        |
| -------------------------------- | --------------------- | ---------------------------------------------------------------------------------------------------------------------------- |
| `passo6/v30`                     | —                     | Pushed. Pull request to open and merge first (Fábio)                                                                         |
| `passo7/propostas-completas`     | —                     | Pushed. Pull request after `passo6/v30` (Fábio)                                                                              |
| `passo7/qm-router` (integration) | `LobiteOrg-ac-router` | W1 with its review fixes and W2 merged; the harness fix (QT28, QV06); the action contract page. Not pushed                   |
| `passo7/qm-w1`                   | `LobiteOrg-qm-w1`     | Merged. Done                                                                                                                 |
| `passo7/qm-w2` (step codes)      | `LobiteOrg-qm-w2`     | Merged. Done                                                                                                                 |
| `passo7/qm-w3` (capabilities)    | `LobiteOrg-qm-w3`     | An agent was building it on 22 November night: read `git log` and `git status` there                                         |
| `passo7/qm-w5` (router script)   | `LobiteOrg-qm-w5`     | Steps 1 to 3 and the lint committed; **uncommitted: the fixes to step 3** found by the comparison (routes, tool-first lines) |

Every worktree has a `node_modules` junction to the main checkout, so the pre-commit hook runs.

## Done

- **W1 (words and values in config)**: review fixes finished; dry-runs green on 22 November (config 27 tests, config + passo7 557, minimum access, passo6 457). Merged.
- **W2 (abstract step codes)**: `LOBA_EtapaProposta` (codes `1`…`7`, `8A`, `8R`; labels from keys `Passo_Proposta_<code>`), `etapaCodigo` returned by `LOBA_LerProposta` and `LOBA_EstadoProposta`. Independent review: no change for the published version; its one gap (the proof that Apex equals the formula) closed by `LOBA_EtapaPropostaFormulaTest`. Merged dry-run 581 of 581. Merged. The script still compares the display text: moving the gates to `etapa_codigo` is a W5 task.
- **The integration branch with W1 and W2** (`43652ba`), dry-runs of 22 November night, all green: config 42 tests, config + passo7 581, minimum access, passo6 457. Ready to deploy.
- **W4, the page**: `qm-contrato-acoes.md` (inputs, outputs, the request, each action today and what changes, the order by family). No family switched yet.
- **Harness**: `no_actions` accepts `allowed` (the greeting's `utilizador_atual`); QT28 and QV06 corrected.

## The baseline (published v30 as Ricardo, `resultados-testes/qm-router/baseline-publicado-v30/`, git-ignored)

- Single turns: `pub-T.json` 28 of 29 and `pub-V-all.json` 39 of 40; both misses were wrong expectations, now fixed.
- Conversations without `w-`: 18 of 27 run (`pub-C1.json`, `pub-C2.json`), 11 pass. **v30 saves when the subject changed between the preview and the OK** (`assunto-necessidades`, `assunto-produtos`, `assunto-abrir-conta`), **takes «obrigado» as the yes to the client's acceptance** (`assunto-resposta`) and **saved an acceptance on the deal read after the preview** (`deal-resposta`). `pagamento-vago` and `deal-produtos` missed a tool call (variance, and data already changed by an earlier case).
- **Not clean**: cases share deals (Zé Manel dos Ossos in three, Telepizza Braga in three), so a wrong save changes the next case. `deal-resposta` and the last nine (`deal-pagamento` … `recusa-inventar-motivo`) need a run from reloaded data. Method from now on: reload, run the non-`w-` cases in file order, and do the same for each candidate.

## Router step 3 against the baseline (draft as Fábio, `resultados-testes/qm-router/passo3-rascunho/`)

- Single turns as committed (`6e5586f`): 28 of 29 and 35 of 40. Stable misses, three runs each: a client's refusal routed to `consultas`, which cannot register it (QT18, QV18, the second with an invented answer); `propostas` answering a stage change and a payment request without reading the deal (QV19, QV39); `consultas` announcing a list it did not read (QV36); the greeting without the name tool (QV33; the v30 script as a draft also skips it one time in three).
- Fix in the working tree of `LobiteOrg-qm-w5` (lint 0 findings, validates): route descriptions (the client's answer and the stage change named in `to_propostas`; `to_consultas` no longer speaks of refusals), «a tua primeira ação é sempre a ferramenta …» for the read by name, the lists and the greeting, and the stage change stated as this agent's. Result, three runs each: QT18, QV18, QV19, QV36, QV39 pass every time; QV33 two of three, as the v30 script does as a draft. The 69 single turns were running again on the fixed script (`draft2-T.json`, `draft2-V.json`).
- QT11 (add the Premium contract to Casas da Lapa) differs only because the baseline run saved that contract on the deal: judge it after the reload.

## Next, in order

1. **Fábio's OK by name**: `deploy:config`, `deploy:passo7`, `deploy:passo6` (W1 and W2 together, from `passo7/qm-router`, each after its green dry-run of that branch); the Passo 3 reload.
2. After the deploy: the published fallback still runs the demo story's reads (the additive check), and `sf apex run` of `LOBA_ConfigVerificar` if it has an entry point.
3. **Finish step 3**: the second pass on QT18 and QV33, then the 69 single turns again with `--compare`, commit. Then, from reloaded data, the 27 conversations on v30 and on the draft in the same order. Step 3 ships (tier 1) only if it is no worse than v30 on every check.
4. **W5 with W2**: bind `etapaCodigo` to a variable and move every gate and the router's `passo` route from the display text to the code.
5. **W3** (capabilities): review, merge, dry-runs; then the script keeps `capacidades` and each tool's `available when` reads it.
6. **W4** family by family, the `preparacao` / `ciclo` split only if it beats one subagent, the standard-actions audit, Tuesday's checkpoint, the release.

## Commands that are easy to get wrong

```bash
# Worktrees have no default org; the passo7 scripts chain two sf commands
SF_TARGET_ORG=LobiteOrg npm run validate:passo7

# Before the config deploy, passo7 validates only together with config: merge the two manifests (scratch script
# merge_manifest.py: it reads <types> of each manifest and writes one) and pass the passo7 test list plus
# LOBA_ConfigTest and LOBA_ConfigVerificarTest

# Conversations: Git Bash, one stream. The draft is the script of the worktree you run from (cwd), the harness and the
# cases are the integration branch's
cd ../LobiteOrg-qm-w5 && PYTHONIOENCODING=utf-8 python -I -X utf8 ../LobiteOrg-ac-router/specs/conversas/run.py ../LobiteOrg-ac-router/specs/conversas/qm-testes.json out.json --live --org LobiteOrg --bundle LOBA_Quotation_Manager --compare previous.json
PYTHONIOENCODING=utf-8 python -I -X utf8 specs/conversas/run.py specs/conversas/qm-variacoes.json out.json --published --org ricardo --bundle LOBA_Quotation_Manager --only QV28,QV29
python -I specs/conversas/run.py --selftest
```

- Do not edit the `.agent` file while a draft run is going: each conversation compiles the file as it is at that moment.
- A draft and the published agent differ by more than the script (the user, the card tool): to tell a router effect from a draft effect, run the v30 script as a draft from a worktree that still has it (`LobiteOrg-qm-w1`).
- `sf data query` fails in Git Bash on this machine (a space in the user path): use PowerShell.
- After `sf agent publish`, `git status` and restore the classes and the flow it overwrote before committing.
- Fábio's word in the chat is needed for each deploy, each data reload, each publish, each push and anything on a showcase deal; activation is always his.
