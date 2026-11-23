# Quotation Manager router: checkpoint of 2026-11-23 (00:15)

Where the work stands and how to pick it up. The plan is `qm-router-plano.md`, the design `qm-router-design.md`, the review `docs/auditoria/revisao-propostas-2026-11-21.md`, the action contract `qm-contrato-acoes.md`. Delete this file when the router version is live.

## The org (LobiteOrg)

- **Quotation Manager v30 is active** (the single block with the payment plan): the fallback for the demo and the baseline to beat. **Agente Comercial v30 is active.** Nothing was published on 22 November; a v31 draft in Agent Builder is only the bundle `deploy:passo7` carries, the same script as v30.
- **W1 and W2 are deployed** (22 November, Fábio's OK in the chat): `deploy:config` 42 tests, `deploy:passo7` 559 and the minimum-access package, `deploy:passo6` 457. The org has no `LOBA_Config_Org__mdt` and no `LOBA_Capacidade__mdt` records, so everything runs on the defaults.
- **Additive check done**: published v30 as Ricardo on the demo story's reads after the deploy, same actions as the baseline, and the statuses now come in pt-PT («Apresentada», «Recusada», «Rascunho»).
- **W3 is deployed** (23 November 00:30, Fábio's OK in the chat): `deploy:config` 53 tests, `deploy:passo7` 592 and the minimum-access package, `deploy:passo6` 458. Published v30 as Ricardo answered the demo story's reads afterwards with the same actions as the baseline. The org equals `passo7/qm-router`.
- **The Passo 3 data was reloaded at 23:40 on 22 November** (Fábio's OK) and only single turns ran after it, which save nothing: the data is clean. 30 open deals (6 Alto, 10 Médio, 14 Baixo), Vila Galé Ponte de Lima at step 1. The reload takes three minutes; each conversation round needs one before it.
- **AI Consumption** (object `LOBA_AI_Consumption__c`, two components, built in the org on 19 and 20 November outside the repo) is in the repo since `171e6de` (`manifest/consumo-ia.xml`), and its tab is back on the Opportunity, Entidade and Estabelecimento pages: `deploy:passo7` of 20 November had replaced the pages with the repo's. **Before a deploy that holds a page, a layout or a permission set, diff the org's copy with the repo.** Open: only Quotation Manager v29 called the action «LOBA Record AI Consumption»; v30 and the router script do not, so nothing is recorded since 19 November (Fábio to decide).
- Data storage: 2 of 5 MB. Testing Center runs of 2026-11-20 may still be there: delete them before a new round (Fábio's OK).

## Git (nothing pushed since 2026-11-22 morning)

| Branch                           | Worktree              | State                                                                                                                               |
| -------------------------------- | --------------------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| `passo6/v30`                     | —                     | Pushed. Pull request to open and merge first (Fábio)                                                                                |
| `passo7/propostas-completas`     | —                     | Pushed. Pull request after `passo6/v30` (Fábio)                                                                                     |
| `passo7/qm-router` (integration) | `LobiteOrg-ac-router` | Clean. W1, W2 and W3 merged, the test-data fix, the harness fix, the action contract. Equal to the org. Not pushed                  |
| `passo7/qm-w1`, `qm-w2`, `qm-w3` | `LobiteOrg-qm-w1/2/3` | Merged, clean. The worktrees can go                                                                                                 |
| `passo7/qm-w5` (router script)   | `LobiteOrg-qm-w5`     | Clean, at `eec1095`: steps 1 to 3, the lint, the fixes from the comparison. Branched before W1's fixes: merge `passo7/qm-router` in |

Every worktree has a `node_modules` junction to the main checkout, so the pre-commit hook runs.

## Done

- **W1 (words and values in config)**: deployed.
- **W2 (abstract step codes)**: `LOBA_EtapaProposta` (codes `1`…`7`, `8A`, `8R`; labels from keys `Passo_Proposta_<code>`), `etapaCodigo` returned by `LOBA_LerProposta` and `LOBA_EstadoProposta`; `LOBA_EtapaPropostaFormulaTest` proves Apex equals the formula at every step. Reviewed, deployed. The script still compares the display text.
- **W3 (capability switches)**: `LOBA_Capacidades` (ten names, the registry for both agents), `capacidades` returned by `LOBA_LerProposta`, nine actions refuse when their capability is off, discounts, gifts and conta corrente not computed nor shown when off. Reviewed (nothing changes with every switch on), its fixes done. Dry-runs of the integration branch at `defcd99`: config 53, config + passo7 625, config + passo6 503. What still assumes approval when `Aprovacao` is off is listed in `qm-config-keys.md`.
- **A test flake fixed** (`8ac766f`, deployed with passo6): three tests of `LOBA_OpportunityContextServiceTest` failed in any deploy between 23:00 and midnight, because `LOBA_TestDataFactory` backdated records from the current hour across the clock change. They are now backdated at local noon.
- **W4, the page**: `qm-contrato-acoes.md`. No family switched yet.
- **Harness**: `no_actions` accepts `allowed`; QT28 and QV06 corrected.

## The baseline (published v30 as Ricardo, `resultados-testes/qm-router/baseline-publicado-v30/`, git-ignored)

- Single turns: `pub-T.json` and `pub-V-all.json`, 69 of 69 with the two corrected expectations.
- Conversations without `w-`: 18 of 27 run (`pub-C1.json`, `pub-C2.json`), 11 pass. **v30 saves when the subject changed between the preview and the OK** (`assunto-necessidades`, `assunto-produtos`, `assunto-abrir-conta`), **takes «obrigado» as the yes to the client's acceptance** (`assunto-resposta`) and **saved an acceptance on the deal read after the preview** (`deal-resposta`). This is what the router's expiring confirmation is for, and a risk in the fallback.
- **Not clean**: cases share deals (Zé Manel dos Ossos in three, Telepizza Braga in three), so a wrong save changes the next case. Method: reload, run the 27 in file order, and do the same for each candidate. Compare like with like: the v30 script as a draft from `LobiteOrg-qm-w1` and the router draft, both as Fábio.

## Router step 3 against the baseline (draft as Fábio, `resultados-testes/qm-router/passo3-rascunho/`)

- As first committed: 63 of 69. After the fixes of `eec1095` (`draft3-T.json`, `draft3-V.json`, clean data): **67 of 69**, all 29 of `qm-testes` and 38 of 40 of `qm-variacoes`. The greeting is now exact (the `cumprimento` subagent reads the name in `before_reasoning`).
- **Open, both reach `consultas`**: QV14 «O Fábio já aprovou a proposta da Cervejaria Ramiro?» (it has no approval history and answered without it: give `consultas` the read `comentario_aprovacao`, or name the manager's decision in `to_propostas`) and QV40 «Quanto paga a Brasileira na adjudicação?» (it did not read the deal: the read-by-name line is only in `propostas`).
- Differences that are not misses: QV19 now proposes the stage, QV13 and QT09 skip a second tool the instructions allow (v30 does the same one run in three).
- **The conversations were not run on the router yet.**

## Next, in order

1. **Step 3, the two open routes** above; three runs of each and of their neighbours, then the 69 again.
2. **The conversation rounds** from reloaded data, 27 cases in file order: the v30 script as a draft, reload, the router draft. Tier 1 ships only if the router is no worse than v30 on every check.
3. **The step codes in the script**: `resultados-testes/qm-router/ferramentas/etapa_codigo.py <agent-file>` adds `etapa_codigo`, sets it wherever `etapa_proposta` is set, turns the 25 gates into code comparisons and declares the output. Then lint, validate, the 69.
4. **The capabilities in the script** (W3 is deployed): the script keeps `capacidades` and each tool's `available when` reads it; prove one switch off with a test record.
5. **W4** family by family, the `preparacao` / `ciclo` split only if it beats one subagent, the standard-actions audit, Tuesday's checkpoint, the release (publish with Fábio's OK; he activates).

## Commands that are easy to get wrong

```bash
# Worktrees have no default org; the passo7 scripts chain two sf commands
SF_TARGET_ORG=LobiteOrg npm run validate:passo7

# A stream that adds a class to config validates passo7 and passo6 only together with config, until config is
# deployed: python -I resultados-testes/qm-router/ferramentas/merge_manifest.py manifest/zz-tmp.xml manifest/config.xml
# manifest/passo7.xml, then the passo7 command with that manifest and the config tests added (delete the file after)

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
