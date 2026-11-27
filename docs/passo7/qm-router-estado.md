# Quotation Manager router: checkpoint of 2026-11-23 (evening, v33 live)

Where the work stands and how to pick it up. The plan is `qm-router-plano.md`, the design `qm-router-design.md` (its section «The yes key» is today's work), the review `docs/auditoria/revisao-propostas-2026-11-21.md`, the action contract `qm-contrato-acoes.md`. Delete this file when the router version is live.

## The org (LobiteOrg)

- **Quotation Manager v33 is active since 23 November 17:35** (published with Fábio's OK, activated by him): the router. **v30 is inactive and is the fallback**: reactivating it puts the single block back. **v31 and v32 are published and inactive**: both were published on 23 November from another tool, on v30's script. v32 is v30 plus the read action `LOBA_ConsultarConsumoIA` («quantos tokens gastei com este cliente?»); it has none of the router work. The published check as Ricardo (`resultados-testes/qm-router/publicado-v33/`): 68 of 69 single turns, 4 of 4 consumption cases, 10 of 10 no-save conversations, 5 of 5 saving conversations with sending to approval and recalling it; more record cards than v30 and none lost.
- **The org equals `passo7/qm-router`**: `deploy:passo7` of 23 November 10:36 (592 tests, and the minimum-access package) brought the capability outputs of `LOBA_LerProposta`; `LOBA_RegistarConsumoIA` (the version stamp) was deployed alone at 10:00. `LOBA_ConsultarConsumoIA` and its test were deployed from the other tool at 10:57 and are now in the repo (`manifest/consumo-ia.xml`, the class access in the permission set «AI Consumption»).
- **Before a deploy that holds a page, a layout, an app or a permission set, compare the org's copy with the repo by content**: `resultados-testes/qm-router/ferramentas/xml_diff.py <org file> <repo file>` ignores formatting and order. On 23 November the only differences were the platform's own (the `c:` prefix, required and read-only fields).
- **AI Consumption**: the tab is on the Opportunity, Entidade and Estabelecimento pages; the router script records each turn in `after_reasoning` (`LOBA_RegistarConsumoIA`) and answers the consumption question in `consultas`. **Each data reload cuts the records' link to their deals** (the deals are recreated), so the numbers per client start from zero after a reload. The test rounds recorded several hundred records under Fábio's name: delete them before the demo (his OK).
- **The Passo 3 data is reloaded before and after every conversation round** (three minutes; the command is in the transcript of 23 November, and `npm run demo:reset` does the same when the antivirus lets it).
- Data storage: check before a Testing Center round; runs of 2026-11-20 may still be there.

## Git (nothing pushed since 2026-11-22 morning)

| Branch                           | Worktree              | State                                                                                                                             |
| -------------------------------- | --------------------- | --------------------------------------------------------------------------------------------------------------------------------- |
| `passo6/v30`                     | —                     | Pushed. Pull request to open and merge first (Fábio)                                                                              |
| `passo7/propostas-completas`     | —                     | Pushed. Pull request after `passo6/v30` (Fábio)                                                                                   |
| `passo7/qm-router` (integration) | `LobiteOrg-ac-router` | W1, W2, W3, the AI Consumption metadata, the harness, the cases. Equal to the org. Not pushed                                     |
| `passo7/qm-w5` (router script)   | `LobiteOrg-qm-w5`     | The router script, with `passo7/qm-router` merged in at `aacc788`. To merge into `passo7/qm-router` once the version is published |
| `passo7/qm-w1`, `qm-w2`, `qm-w3` | `LobiteOrg-qm-w1/2/3` | Merged, clean. The worktrees can go                                                                                               |

Every worktree has a `node_modules` junction to the main checkout, so the pre-commit hook runs.

## Done

- **W1 (words and values in config), W2 (step codes), W3 (capability switches)**: deployed; in the script, the gates compare `etapa_codigo` and each tool of a capability reads its own yes/no (`usa_*`, from `LOBA_LerProposta`).
- **W5, the router**: `agent_router` (classifier) and `propostas`, `consultas`, `cumprimento`, `recusa`, `conversa`.
- **Saving is no longer a model's decision** (design, «The yes key»): only a word-for-word yes unlocks a save, only in the turn right after its preview, and the script runs the save in `before_reasoning` and hands the model its message. A plain no goes to `recusa`, which has no tools.
- **AI consumption**: recorded each turn; asked in `consultas` (`consultar_consumo`).
- **Harness**: `no_actions` accepts `allowed`; the recording action is listed apart (`tracked`); a conversation whose message did not reach the agent is marked NOT VALID; `resultados-testes/qm-router/ferramentas/comparar_rondas.py` puts rounds side by side.
- **W4**: only the page (`qm-contrato-acoes.md`). Not started in code, and not for the demo.

## The numbers (drafts as Fábio, data reloaded before each round; `resultados-testes/qm-router/passo3-rascunho/`)

| Round                               | v30 script (`v30draft-C`) | Router, first run (`router-C`) | Router, final script `af80322` (`v33d-*`, `v33c-W`) |
| ----------------------------------- | ------------------------- | ------------------------------ | --------------------------------------------------- |
| 27 conversations that must not save | 20 pass, 5 wrong saves    | 20 pass, 4 wrong saves         | 26 pass, no save at all                             |
| 69 single turns                     | 69 (published, baseline)  | 68                             | 69                                                  |
| 4 consumption cases                 | —                         | —                              | 4                                                   |
| 13 conversations that save          | never run                 | not run                        | 10 pass (on `0926354`, one commit earlier)          |

What still differs from the cases as written, and why it is accepted or open:

- `deal-outra-nomeada`: after a needs preview, «OK, grava as da Telepizza Braga» makes the router ask which deal (sometimes it reads the other one); the case expects the read. Nothing is saved; v30 saves the wrong deal. Accepted by Fábio on 23 November.
- `QV06` («Faz a proposta desta oportunidade», no page open): once in five runs the router tried a read before asking which deal. No effect.
- `w-corr-recusa`, first turn: sometimes the model asks for the reason of a refusal itself, where the case expects the review tool to ask. The rep sees the same question; nothing is saved.
- `deal-candidatos`: once in six runs the model chose one of two deals by itself; the reads now end the reading for the turn that found several (`candidatos_turno`), three runs of three ask.
- `w-conf-historia` (last turn) and `w-conf-retira`: sending to approval and recalling need a manager, and a draft runs as Fábio, who has none. To check on the published agent as Ricardo.
- `w-conf-apresentei`: the case expected a stage change the data cannot have; corrected.

## Open

1. **Push** `passo7/qm-router` (Fábio's OK): it holds the router script (merged from `passo7/qm-w5` at `4dc0702`), the config, the consumption metadata, the cases and the documents. `main` on GitHub is far behind the org until then.
2. **Clear the test consumption records after every round** (Fábio's OK each time): the data storage was full on 23 November (1 224 records in a day); after the cleanup, 3 of 5 MB.
3. The Testing Center specs (the topics are now the subagents, and the recording action counts in every case), the standard-actions audit, one capability switch proven off with a test record, the two pending pull requests (`passo6/v30`, then `passo7/propostas-completas`).
4. Small wording points seen in the published check: after sending to approval the agent offered to «avisar» when the manager answers (it cannot); a thanks sometimes still gets a greeting.
5. Before the demo: reload the data on the day (`docs/demo.md`), and remember that consumption per client starts from zero after a reload.

## Lessons of 23 November

- **A model is not the judge of a yes, and not the one to run the save.** As judge, the subagent's model saved after a «não»; the classifier read «obrigado» as a confirmation; and with a correct «sim» and the tool at hand the model answered «gravado» without calling it. Exact words and the script's own `run` fixed all three.
- **A state the model can corrupt by calling one more tool is not deterministic yet**: a preview names what is on the table only when it succeeds.
- **A reminder shown only on some turns can do harm**: it made the model skip a direct «valida a proposta».
- **Run the conversations that save too.** The 27 that must not save were green while two that must save were failing.
- **A failed send looks like a wrong answer**: check which messages reached the agent (the recording action's input has them) before believing a failure.
- **Another tool can publish the same agent**: read `BotVersion` before naming a version, and bring what it deployed into the repo.

## Commands that are easy to get wrong

```bash
# Worktrees have no default org; the passo7 scripts chain two sf commands
SF_TARGET_ORG=LobiteOrg npm run validate:passo7

# Conversations: Git Bash, one stream. The draft is the script of the worktree you run from (cwd), the harness and the
# cases are the integration branch's
cd ../LobiteOrg-qm-w5 && PYTHONIOENCODING=utf-8 python -I -X utf8 ../LobiteOrg-ac-router/specs/conversas/run.py ../LobiteOrg-ac-router/specs/conversas/qm-testes.json out.json --live --org LobiteOrg --bundle LOBA_Quotation_Manager --compare previous.json
PYTHONIOENCODING=utf-8 python -I -X utf8 specs/conversas/run.py specs/conversas/qm-variacoes.json out.json --published --org ricardo --bundle LOBA_Quotation_Manager --only QV28,QV29
python -I specs/conversas/run.py --selftest
python -I specs/conversas/lint_agent.py <agent-file>
python -I specs/conversas/lint_agent.py --selftest
```

- Do not edit the `.agent` file while a draft run is going: each conversation compiles the file as it is at that moment.
- Order of a full check: reload, the 27 conversations without `w-`, the single turns, the consumption cases, the `w-` conversations, reload. The `w-` cases change deals the others read.
- `sf` does not start from Git Bash on this machine (a space in the user path), and neither does `sf data query`: use PowerShell for `sf`; `run.py` finds it by itself.
- After `sf agent publish`, `git status` and restore the classes and the flow it overwrote before committing.
- Fábio's word in the chat is needed for each deploy, each data reload, each publish, each push and anything on a showcase deal; activation is always his.
