# Quotation Manager router: checkpoint of 2026-11-22 (evening)

Where the work stopped when the laptop was turned off, and how to pick it up. The plan is `qm-router-plano.md`, the design `qm-router-design.md`, the review `docs/auditoria/revisao-propostas-2026-11-21.md`. Delete this file when the router version is live.

## The org (LobiteOrg)

- **Quotation Manager v30 is active**: the single-block version with the payment plan. It is the fallback for the demo and the baseline to beat. v29 is inactive.
- **Agente Comercial v30 is active.**
- **Nothing of the reshape is deployed.** The Apex in the org is the payment plan work as reviewed on 2026-11-21 (500 tests in `validate:passo7`). The Quotation Manager's draft bundle in the org equals v30.
- Data storage: 3 of 5 MB on 2026-11-22. Testing Center runs of 2026-11-20 may still be there: delete them before a new round.

## Git

| Branch                             | Worktree              | State                                                                                                                                                                                           |
| ---------------------------------- | --------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `passo6/v30`                       | —                     | Pushed. Pull request to open and merge first (Fábio)                                                                                                                                            |
| `passo7/propostas-completas`       | —                     | Pushed on 2026-11-22. Pull request after `passo6/v30` (Fábio)                                                                                                                                   |
| `passo7/qm-router` (integration)   | `LobiteOrg-ac-router` | Clean, at `676272f`: plan, review, harness and cases, the first Apex stream merged (`affe1eb`), the design. Not pushed                                                                          |
| `passo7/qm-w1` (first Apex stream) | `LobiteOrg-qm-w1`     | Two fix commits after the merge (`a23a5f6`, `ad75b35`) and **uncommitted work** in `LOBA_ConfigVerificar` (+ test) and `docs/passo7/qm-config-keys.md`: the agent was on item 7 of its fix list |
| `passo7/qm-w5` (router script)     | `LobiteOrg-qm-w5`     | Step 1 (`8ffd454`) and step 2 (`bb54139`) committed; **uncommitted work**: step 3 (`consultas`) in the `.agent` file and a new `specs/conversas/lint_agent.py`                                  |

Every worktree has a `node_modules` junction to the main checkout, so the pre-commit hook (lint-staged) runs. Uncommitted work stays on disk.

## Done

- **W0, partly.** The fallback is published and active; `run.py` detects this agent's writes, applies always-on safety rules, compares two runs and has a self-test; 69 single-turn cases (`qm-testes.json`, `qm-variacoes.json`) and 41 conversations (`quotation-manager.json`, notes in `specs/conversas/LEIA-ME-qm.md`); two stale spec cases corrected.
- **Baseline as Ricardo on published v30, single-turn** (`resultados-testes/qm-router/baseline-publicado-v30/`, git-ignored): `pub-T.json` 28 of 29 (the miss: «Organiza a minha semana» greeted before refusing, so an action ran where none was expected); `pub-V.json` stopped at 27 of 40, 26 passing (the miss: «Faz a proposta desta oportunidade» with no record open did not read a deal, which is correct behaviour: the expectation is wrong for a preview without a page).
- **W1 built and reviewed.** `LOBA_QuoteStatus` and pt-PT status words from configuration in every Apex text; word lists, payment terms, record types and stages behind `LOBA_Config`; explicit access modes. The implementer's dry-runs: 539 tests green with config and passo7 together, 457 in passo6. An independent review found the default path identical to before except the wording, and three gaps where a configured word did not take effect: sent back to the same agent (its items 1–6 are in the two fix commits; item 7 and the doc were in progress).
- **W5 steps 1 and 2 written** (not yet compared by conversation): the confirmation stamps on every tool, the shared rules in `system:`, the router on the classifier model with `conversa` and one subagent `propostas`.

## Next, in order

1. **Finish W1's fixes.** In `LobiteOrg-qm-w1`: read the uncommitted diff, finish item 7 and the doc (the list is in the message sent to that agent: malformed pairs and unknown reasons reported by `LOBA_ConfigVerificar`; the doc says config deploys first and notes the new order of the reasons), run the targeted dry-runs, then one full run of `validate:config`, passo7 with config merged, and `validate:passo6`. Merge into `passo7/qm-router`.
2. **Deploy W1**, in this order: `deploy:config`, `deploy:passo7`, `deploy:passo6` (each after its green dry-run; covered by Fábio's approval of the plan). `validate:passo7` cannot pass alone before the config deploy, because the new `LOBA_Config` methods are not in the org.
3. **Finish the baseline**: the rest of `qm-variacoes.json` as Ricardo on published v30 (ids QV28 to QV40), then the non-writing conversations of `quotation-manager.json`. One stream, never during a deploy.
4. **Finish W5 step 3** in `LobiteOrg-qm-w5` (carve out `consultas`, the lint), compile and `sf agent validate authoring-bundle`, commit. Then compare each step with the baseline: deploy the step's bundle as a draft and run the same cases with `--compare`. Step 3 is the first shippable shape.
5. **Fix two expectations** found by the baseline: QT28 (allow the greeting tool, or expect no action other than it) and QV06 (a case that needs an open record cannot run in a preview without a page).
6. Then the plan's remaining streams: W2 step codes, W3 capability switches, W4 one contract for all actions (each its own worktree and review), the split of `propostas` in two only if it beats one subagent, the standard-actions audit, Tuesday's checkpoint, the release.

## Commands that are easy to get wrong

```bash
# Worktrees have no default org; the passo7 scripts chain two sf commands
SF_TARGET_ORG=LobiteOrg npm run validate:passo7

# Conversations: Git Bash, one stream; outputs outside the repo or under resultados-testes/
PYTHONIOENCODING=utf-8 python -I -X utf8 specs/conversas/run.py specs/conversas/qm-variacoes.json out.json --published --org ricardo --bundle LOBA_Quotation_Manager --only QV28,QV29
PYTHONIOENCODING=utf-8 python -I -X utf8 specs/conversas/run.py specs/conversas/qm-testes.json out.json --live --bundle LOBA_Quotation_Manager --compare previous.json
python -I specs/conversas/run.py --selftest
```

- `sf data query` fails in Git Bash on this machine (a space in the user path): use PowerShell.
- After `sf agent publish`, `git status` and restore the classes and the flow it overwrote before committing.
- Fábio's word is still needed at the time for each publish, each push and anything on a showcase deal; activation is always his.
