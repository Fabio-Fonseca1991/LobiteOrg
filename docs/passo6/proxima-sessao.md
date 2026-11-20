# Agente Comercial: where we stopped on 2026-11-19 and what comes next

Handoff for the next working session. Written at the end of 19 November 2026; the academic delivery is on **27 November 2026**. Delete this file when its list is done: the lasting record is `docs/passo6/build-notes.md`, section «Router and subagents, standard actions (versions 27–29)».

## State

- **Agente Comercial v29 is live in LobiteOrg** (activated by Fábio). v28, v27 and v26 are inactive; rollback is activating v28 or v26 in Agent Builder.
- **Everything is merged to `main`:** PR #45 (configuration layer, `LOBA_Config`) and PR #46 (the agent v27–v29, the test script and cases, the docs). The org and `main` match.
- **This branch, `passo6/v30`** (worktree `C:\Users\Fabio Fonseca\Documents\GitHub\LobiteOrg-ac-router`), starts from that `main` and adds only this file and the two case files `specs/conversas/suite-testes.json` and `suite-variacoes.json`. It is committed locally, not pushed.
- The worktree `LobiteOrg-ac-config` (branch `passo6/apex-config`) is merged; reuse it for the next Apex work from a new branch off `origin/main`.
- Ricardo Quaresma has the permission set **Prompt Template User** since 19 November (needed for the two standard actions).
- Testing Center: Fábio said he would delete the 19 November runs. Check Setup → Storage Usage before a new round (5 MB org, stop at 4.5 MB used).

## Update, 20 November 2026

- **Step 1 (demo data) is half done.** `data/passo3` is rebuilt for 2026-11-20 in this worktree (uncommitted, as usual). The reload into the org did **not** run: the session's permission check refused the command that deletes the old history. Storage was about 2 of 5 MB, so there is room. Still to do: the loaders `0-…` to `15-…`, `9-donos.apex`, the risk batch, then the wait, the Recycle Bin and the check as Ricardo.
- **Step 2 (v30) is in source, uncommitted:** fixes 1, 2, 3 and 6 done, 5 documented (the warning stays, with the reason in the script), 4 still needs a user without Prompt Template User; plus one fix found on the way (a «mais curto» revision rewrote the email). Details in `build-notes.md`, «Version 30, in source». Files: the agent script, `LOBA_ListarOportunidades.cls` and its test, the two Testing Center specs, a new conversation `lista-urgentes`.
- **Checks so far:** local compiler and org validation clean (the one known warning); `validate:passo6` green, 130 components and 446 tests; six draft conversations as expected. The worktree has no default org: add `-- --target-org LobiteOrg` to the npm scripts.
- **Deployed and published the same morning, with Fábio's OK:** `deploy:passo6` (130 components, 446 tests), then Agente Comercial **v30** (Inactive until Fábio activates it). Draft checks: 81 of 82 single-turn, 16 of 18 conversations. Still to do once it is active and the data is reloaded: the published pass as Ricardo and the two Testing Center suites (`--force-overwrite`, the specs changed).
- **Open, to decide with Fábio:** right after the greeting's offer, a second greeting or a thanks is routed to the offered subagent (on a Friday, `semana`). Wording did not fix it; see `build-notes.md`. 27 November is a Friday.
- The message «o suporte por chat ao vivo não está disponível» cannot be set from the script (its `messages` block has only `welcome` and `error`); no setting for it was found.

## What Fábio wants (his words, still in force)

- Salesforce good practice: «This has to be flawless».
- Standard first, also for what already exists: «if anything that is done now could be standard we have to change it». A standard action replaces ours only where it does the job as well; where Apex stays, the reason is written down.
- «It has to be Salesforce standard AND dynamic». «This agent has to be super solid for future clients.»
- The first place the two agents will be adapted is his other academic project, **Lobauto** (CLI alias `LobautoOrg`), «but the main point is to be versatile enough to adapt to any project».
- LOBA's sandbox will probably not get Flex Credits. The grading criteria: «forget it for now». Packaging: standby.

## What needs Fábio's OK

| Action | Status |
| --- | --- |
| Rebuild the demo data on 20 November | **OK given** («we rebuild demo data tomorrow») |
| Deploy the agent script as a draft; deploy an Apex package after its green dry-run | Standing OK from the approved plan |
| Publish a new agent version | Ask each time |
| Activate a version | Always Fábio, in Agent Builder |
| Push a branch | Ask each time; he opens and merges the pull requests himself |
| Anything in `LobautoOrg` or the LOBA sandbox | Ask first; so far only metadata was read in Lobauto |

## Next steps, in order

### 1. Rebuild the demo data, then check the week status

The week status shows only zeros because the sample tasks and meetings are older than two weeks.

1. Check Storage Usage, then follow `docs/demo.md`, «On the demo day». `npm run demo:reset` is blocked by the antivirus on this machine: run its steps by hand (the Passo 3 build with the day's date, `0-limpar`, the loaders, `25-emails.apex`, `9-donos.apex` last, then the risk batch).
2. Wait about 10 minutes for the search index, and ask Fábio to empty the Recycle Bin.
3. As Ricardo on the live agent: «Como vai a minha semana?» and then «mostra as tarefas falhadas». The second must call `estado_semana` again and show the tasks as cards. With no data, on 19 November, it answered «não tens tarefas falhadas» without the tool, which was correct but proves nothing.
4. It has to be rebuilt again on 26 November for the delivery (risk signals are «days since»).

### 2. Version 30: small fixes found on live v29

| # | Problem | Idea |
| --- | --- | --- |
| 1 | After a list, «Quais são as mais urgentes?» sometimes asks «queres ver por data de fecho?» or lists in text, instead of the cards | In the `oportunidades` instructions, say that the first action is `listar_oportunidades` ordered by close date, as was done for the list by risk |
| 2 | The standard email draft pads: «Conforme mencionado, estou à disposição…» in a thank-you email | The instruction says «Mostra o rascunho como vem». Let the agent drop a sentence that refers to something not in the facts, or call `rascunho_email` again with that correction |
| 3 | In the panel a product's name, Prós and Contras run together in one paragraph | Ask for a blank line between products, or bullets; Fábio checks the panel |
| 4 | The fallback «if the tool `rascunho_email` is missing, write the draft yourself» was never tested | Needs a user without Prompt Template User |
| 5 | The editor warns at about line 1512 of the script: «input 'numero' expects 'integer' but got 'number'» | Look at that binding |
| 6 | Five Testing Center cases fail on the judge although the answer is right (first suite 23, 29, 31; variations 13, 42) | Reword their `expectedOutcome` so «says there is none» is clearly allowed |

Also find out whether the message a user gets when the router returns nothing can be changed: today it is Salesforce's «Infelizmente, o suporte por chat ao vivo não está disponível no momento para este agente…», in Brazilian Portuguese.

### 3. Lobauto: plan what moves into configuration

Read on 19 November, setup only: a car dealership org (Developer Edition, language en_US, locale pt_PT). Opportunity record types `Frota_B2B` and `Venda_B2C`; stages Prospeção, Qualificação, Análise de Necessidades, Proposta de Valor, Identificar Decisores, Proposta / Cotação, Negociação, CPCV, Ganho, Perdido; Account record types `Business_Account` and `PersonAccount`; Leads in use; vehicles as products with their own fields; Quotes with financing fields; Business Hours «Default»; contact roles in English («Decision Maker»); three employee agents already there (`Assistente_Comercial`, `Consultor_de_Frota`, `Pesquisador_de_Empresas`).

- **Already configurable:** record type names, stage roles, decision-maker role, Business Hours name, time zone, currency symbol.
- **Still tied to kitchens:** account signals (`LOBA_SinaisConta`), product pros and cons (`LOBA_AvaliarProdutos`), pitch arguments, the season signal in the risk rules, and the wording of the agent's instructions (product families, «Quotation Manager LOBA»).
- **New for us:** Person Accounts (a private sale has no contact roles) and Leads.
- **To decide with Fábio:** what happens to the three agents already in Lobauto; which fields the product brings with it (risk score, plan tag, meeting result) and which it reads from the client's own model.

So the next configuration work is the sector rules and the instructions' vocabulary, before more numbers.

### 4. Paused work from the plan of 19 November

- Apex configuration: B4 numbers (thresholds, weights, working hours), B5 one switch per action, B6 sector rules behind an interface.
- Salesforce Code Analyzer: 0 critical, 5 high to fix or document (`LOBA_ComentarioAprovacao.cls:86` twice, `LOBA_Equipa.cls:12`, `LOBA_SubmeterAprovacao.cls:178`, `LOBA_FalhasTecnicasTest.cls:21`), then braces, naming and doc comments. Run it from PowerShell.
- Instructions in English, shipped only if the checks are at least as good; then a per-client values file.
- Next standard-first trial: pitch arguments through a Prompt Builder template. Quotation Manager audit: Salesforce now has standard `submit` and `recallApprovalSubmission` actions.
- The adaptation guide `docs/loba-sandbox/adaptar-a-novo-cliente.md` (branch `loba/clone-propostas`): add the configuration keys, the Prompt Template User prerequisite, the route-description rules.
- A short evidence note for the academic delivery (baseline, results per version, what each fix changed).

Calendar from the plan: Tuesday 24 November is the checkpoint (what is green ships, the rest waits); Thursday 26 November freeze and demo data.

## How to run the checks

From the worktree. Git Bash for Python; PowerShell for `sf data query` and `sf code-analyzer`.

```bash
# Draft (compiles the local .agent, runs as Fábio, real actions). One stream, or two at most.
PYTHONIOENCODING=utf-8 python -I -X utf8 specs/conversas/run.py specs/conversas/suite-testes.json out-T.json --live
PYTHONIOENCODING=utf-8 python -I -X utf8 specs/conversas/run.py specs/conversas/suite-variacoes.json out-V.json --live
PYTHONIOENCODING=utf-8 python -I -X utf8 specs/conversas/run.py specs/conversas/agente-comercial.json out-conv.json --live

# Published agent as the rep (cards are only visible here)
PYTHONIOENCODING=utf-8 python -I -X utf8 specs/conversas/run.py specs/conversas/agente-comercial-publicado.json out-rep.json --published --org ricardo

# Compile, deploy as draft, publish (publish only with Fábio's OK)
sf agent validate authoring-bundle --api-name LOBA_Agente_Comercial --target-org LobiteOrg
sf project deploy start --metadata "AiAuthoringBundle:LOBA_Agente_Comercial" --target-org LobiteOrg --test-level NoTestRun
sf agent publish authoring-bundle --api-name LOBA_Agente_Comercial --target-org LobiteOrg --json
```

- `--only id1,id2` runs some cases. Cases whose id starts with `w-` write to the org: `w-registo-sim` creates a task (delete it), `w-calendario` puts the plan in the calendar and undoes it.
- Write the output files outside the repo.
- Results to beat (v29): draft 81 of 82 single-turn and 16 of 17 conversations; published as the rep 21 of 22; Testing Center 30 of 33 and 47 of 49.
- Testing Center: `sf agent test create --spec <spec> --api-name <suite> --force-overwrite`, then `sf agent test run --api-name <suite> --wait 40 --result-format json --output-dir resultados-testes`. Suites `LOBA_Agente_Comercial_Testes` and `LOBA_Agente_Comercial_Variacoes`.

## Traps met on 19 November

- **Request limit.** Several hundred conversations in an hour, with a Testing Center round, blocked the live agent for both users for about ten minutes (answers in 40 ms, no model call). Keep to one or two streams, pause between batches, and never run during a Testing Center round or a deploy.
- **The draft is not the published agent.** A draft has no card tool and runs only as Fábio. A missing permission, a card that ends the turn early and wording regressions showed up only on the published agent as Ricardo and in Testing Center. Every version needs all three checks.
- **The script checks routes and tools, not words.** Testing Center's judge reads the words; it caught «para apagar uma oportunidade, diz-me qual». It also refuses correct answers now and then: read every failed case.
- **Publishing rewrites local files.** After `sf agent publish`, run `git status` and restore the Apex classes and `bundle-meta.xml` it overwrote before committing.
- **Verify an edit is in the file before testing it.** Patches through shell heredocs failed silently more than once.
- **Two rules that overlap give an unstable answer.** Keep each instruction to its own case.
- Deploy `manifest/config.xml` (`npm run deploy:config`) before any `passoN` deploy: the Apex now depends on `LOBA_Config`.
