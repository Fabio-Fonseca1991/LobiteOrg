# Quotes review, and the Quotation Manager rebuilt as a router: standard first, dynamic, for the 27 November demo

## Context

Fábio asked for a review of the quote side and a plan to reshape the Quotation Manager the way the Agente Comercial was reshaped on 17–19 November. His decisions on 21 November:

- **Reshape now and demo the router version on 27 November.**
- **Salesforce good practice and standard actions wherever they do the job; the main goal is dynamic and abstract, so the agent adapts to other projects.**
- Quote statuses in **pt-PT words that come from configuration** (decision D2, open since 2 November).
- Before the 27th, all four: **words and values in config**, **abstract step codes**, **capability switches**, **one contract for all actions**.
- I may raise the effort of agents and orchestrate several agents where it adds precision.

Today the Quotation Manager is one block (`start_agent propostas`, 1 350 lines): 28 tools, 19 action definitions (16 custom Apex, one Flow, two standard), 32 variables, about 23 000 characters of instructions; 11 tools write, each only in the turn after its preview. The payment plan work of 20 November is deployed with the agent as a draft, on branch `passo7/propostas-completas` (not pushed, not published).

Calendar: Sat 21 and Sun 22 build · Mon 23 integrate and sweep · **Tue 24 checkpoint** · Wed 25 published checks · Thu 26 freeze and demo data · Fri 27 delivery.

**Two rules that protect the demo, kept at every step:**

1. **The fallback stays alive.** The single-block version with the payment plan is published first and stays in Agent Builder; going back is activating it. Every Apex change is **additive** (new inputs, outputs and config with today's values as defaults; old names keep working until after the delivery), so the fallback version keeps running on the same org.
2. **What is green ships, in tiers.** At Tuesday's checkpoint each tier below ships only if it is no worse than the baseline on every check; a tier that is not green stays on the branch for the week after.

## Part 1 · Review of the quotes (static: code, metadata, docs)

Solid: one lifecycle enforced in three layers (validation rules, the Quote triggers, the standard approval process); every write runs as the rep and has tests as the rep; previews bind their values between turns; 500 Apex tests green in `validate:passo7`.

| #   | Finding                                                                                                                                                                                                                                                           | Where                                                                                                                                                                                                           | Plan                                                                                                     |
| --- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------- |
| R1  | Statuses reach the rep in English inside Portuguese sentences, and three ways of naming a status coexist                                                                                                                                                          | `LOBA_ValidarProposta:137`, `LOBA_FaseOportunidade:149`, `LOBA_PropostaContexto:342`, `LOBA_PropostaResumo:209`, `LOBA_ListarPropostas:164,208,240`, `LOBA_OpportunityContextService:434`, the agent's examples | W1                                                                                                       |
| R2  | Status constants and groupings redefined per class, and they disagree on Approved (sent or not sent)                                                                                                                                                              | 7 classes define DENIED, 6 DRAFT; `OpportunityContext.QUOTE_NOT_SENT` vs `PropostaResumo.SENT`                                                                                                                  | W1                                                                                                       |
| R3  | Language and client values in code: the rep's words for statuses and refusal reasons, number words, the terms 0/30/60, record types and stages, step labels in three places                                                                                       | `LOBA_EstadoProposta`, `LOBA_ListarPropostas`, `LOBA_PercentagemComercial`, `LOBA_DefinirPagamento`, `LOBA_FaseOportunidade:10–30`                                                                              | W1, W2                                                                                                   |
| R4  | `LOBA_Config_Org__mdt` and `LOBA_Capacidade__mdt` have no records and `LOBA_Config.isOn` is never called: the configuration layer exists but the quote side barely uses it                                                                                        | `LOBA_Config.cls`, 17 quote classes with no config call                                                                                                                                                         | W1, W3                                                                                                   |
| R5  | Action interfaces inconsistent: inputs named `proposta` that receive the deal's Id; four preview-then-save conventions; six names for the text output; `opportunityId` and `oportunidadeId` both returned; the Flow has no `sucesso`                              | all 16 custom actions                                                                                                                                                                                           | W4                                                                                                       |
| R6  | Standard-first not re-checked since 26 October, and the docs disagree on a standard recall of an approval                                                                                                                                                         | `proxima-sessao.md:82` vs `build-notes.md:175`                                                                                                                                                                  | W0                                                                                                       |
| R7  | Four unmoded SOQL queries flagged high by Code Analyzer                                                                                                                                                                                                           | `LOBA_ComentarioAprovacao:86`, `LOBA_SubmeterAprovacao:178`, `LOBA_Equipa:12`                                                                                                                                   | W1                                                                                                       |
| R8  | Stale or dead: two test cases still expect Query Records for proposals; the deployed «Variações» suite is 6 cases behind its spec; the Apex submit path is used by no one; the rule `LOBA_Proposta_Validada` is inactive; the PDF flow describes the old template | specs, `LOBA_SubmeterAprovacao:127–148`                                                                                                                                                                         | W0                                                                                                       |
| R9  | Sector rules in code (kW, refeições, the gift kit, product families) and client text in the PDF («LOBITE», delivery and warranty)                                                                                                                                 | `LOBA_Quantidades`, `LOBA_CozinhaTotais`, `LOBA_OfertaQuimico`, the PDF page                                                                                                                                    | After the delivery, with item 3 and Lobauto; this plan only isolates them behind the capability switches |
| R10 | Yesterday's deferred points (a new version drops the payment terms; a payment change clears the validation silently; a Conta-mãe the rep cannot see)                                                                                                              | `LOBA_CriarProposta:155`, `LOBA_DefinirPagamento`, `LOBA_ContaCorrente:98`                                                                                                                                      | If Monday is green                                                                                       |

The full review goes to `docs/auditoria/revisao-propostas-2026-11-21.md` as the first step of execution, with the status table the earlier reviews use.

## Part 2 · The work, in streams

### W0 · Fallback, baseline and the standard-actions audit (Sat 21)

- Push `passo7/propostas-completas`; with Fábio's OK publish the single-block Quotation Manager with the payment plan; he activates it. This is the fallback.
- **Harness.** Extend `specs/conversas/run.py`: detect this agent's writes by action name and input, watch its `*_turno`, `pendente_*` and step variables, always fail a turn that writes after its own preview or after two subagent entries, add `--compare previous.json`. Turn the 69 Testing Center cases into single-turn JSON and write about 33 conversations (confirm 6, cancel 7, correct 5, change subject 5, change deal between preview and OK 7, guards 3). Fix the stale cases (R8).
- **Baseline** on the single block: draft, published as Ricardo, Testing Center, and the agentforce-generate skill's audit of the script (its rubric gives a before and after).
- **Standard-actions audit**, as was done for the Agente Comercial: for each of the 16 custom actions, the standard candidate is tried in the org through a throwaway agent and the result is written down. Candidates: Summarize Record and Get Record Details for reading a proposal; Query Records with Aggregate for counts; Update Record Fields for the status and stage changes; the standard approval submit and recall; Draft or Revise Email for the text that goes with a proposal. A standard action replaces ours only where it does the job as well; where Apex stays, the reason is one line in the build notes.

### W1 · Words and values in configuration (Sat 21 – Sun 22)

- **`LOBA_QuoteStatus`** (new): the status constants, the groupings used by more than one class (answered, with the manager, sent), and `rotulo(status)` read from `LOBA_Config` (keys in `LOBA_Config_Org__mdt`; defaults Rascunho, Em aprovação, Aprovada, Apresentada, Aceite, Recusada). Every place in R1 and R2 uses it.
- **Word lists and values** move behind `LOBA_Config` readers with today's lists as defaults: the rep's words for statuses and refusal reasons, number words, the payment terms, the limits of lists, the record types and stages of `LOBA_FaseOportunidade`. `LOBA_ConfigVerificar` checks the new keys against the org.
- The unmoded queries (R7) get an explicit mode with its reason.
- Pattern to follow: `LOBA_Config.cls` (defaults in code are Lobite's values, tests never read org records) and `LOBA_Condicao_Pagamento__mdt.LOBA_Palavras__c` (the rep's words as records).

### W2 · Abstract step codes (Sun 22)

- **`LOBA_EtapaProposta`** (new): the eight steps as neutral codes (`1`…`7`, `8A`, `8R`) with their labels from config. `LOBA_LerProposta` and `LOBA_EstadoProposta` also return `etapaCodigo`; the display text stays for the rep.
- The agent's gates and the router compare codes, never display text. The formula `Opportunity.LOBA_Etapa_Proposta__c` keeps showing the label to people.

### W3 · Capability switches (Sun 22 – Mon 23)

- One record per capability in `LOBA_Capacidade__mdt` (needs, products, discount rules, gifts, payment plan, conta corrente, approval, PDF, meetings summary, stage follow-up), all on for Lobite. `LOBA_LerProposta` returns the capabilities that are on; the script keeps them in one variable and each tool's `available when` reads it; the Apex action refuses in one sentence when its capability is off.
- The subagent boundaries follow the capabilities, so a client without one loses a set of tools, not a rewrite.

### W4 · One contract for all actions (Sun 22 – Mon 23, additive)

- The contract, written first as one page in `docs/passo7/`: the deal is `oportunidade` and the quote is `proposta`, each receiving what its name says; previews use `modo = "rever"` and return `pedido`, a request that names its record, and the save takes only that (the pattern built on 20 November for payment, which closes «preview of one deal saved on another» for every write); outputs `sucesso`, `erro`, `resumo`, `pedido`, `etapaCodigo`, and `registos` for cards.
- Applied per family, each family switching its Apex, its tests and its part of the script together: needs and meetings summary · products · quote creation · validation and approval · client's answer and stage · PDF and lists. Old inputs and outputs stay until after the delivery, for the fallback.

### W5 · The router (Sat 21 – Mon 23), branch `passo7/qm-router`

Target: `agent_router` on `model://sfdc_ai__DefaultEinsteinHyperClassifier` and four subagents cut by the kind of request, with one cut where the quote starts to exist:

| Subagent     | Holds                                                                                                                 |
| ------------ | --------------------------------------------------------------------------------------------------------------------- |
| `preparacao` | Reading a deal, needs, products, discount and total, risks, creating the quote or a new version, the meetings summary |
| `ciclo`      | The quote once created: validation, approval, PDF, the client's answer, payment, the deal's stage                     |
| `consultas`  | Lists and history of proposals, opening records, contacts (the standard actions live here)                            |
| `conversa`   | Greeting, thanks, out of scope, unclear requests                                                                      |

- Reading the deal lives in the three deal subagents (variables are global; a subagent that needs the RFP text reads again).
- **Confirmation turn:** new variables `pendente_de` and `pendente_turno`; every tool stamps them; the router offers exactly one `confirmar_<área>` route. After a read the step code decides the owner (1–3 `preparacao`, 4–8 `ciclo`), so «sim» goes to the subagent that holds that step's write by state, not by the classifier's guess. A misrouted «sim» expires instead of writing.
- Each subagent increments `turno` and has `outro_pedido` back to the router, open only before its first tool call; every existing write gate keeps its meaning.
- Route descriptions are nouns, never the rep's words; «a tua primeira ação é a ferramenta X» where a tool must come before text; one rule per case. Client words in the instructions are gathered in one marked block.
- Steps, each compiling and compared with the previous on the same cases: (1) stamps and shared lines moved, still one block; (2) router plus `conversa` plus one subagent with everything; (3) `consultas` carved out; (4) `preparacao` and `ciclo` split, by a throwaway generator that copies definitions and bindings unchanged, plus a lint (`specs/conversas/lint_agent.py`: copies identical, every write carries a turn comparison, every tool stamps).

### How the streams run

- I build W0 and W5 in this session. W1–W4 are Apex streams with separate files: where two can run at once, each goes to an agent in its own git worktree at high effort, test first, with dry-runs only; I integrate one stream at a time, run the full dry-runs, and deploy. No agent deploys, publishes or pushes.
- One independent review per stream as it lands, and one of the whole branch before the release.

### Tuesday 24 checkpoint: what ships

| Tier | Contains                                                                                       | Ships if                                                                                |
| ---- | ---------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------- |
| 1    | Router with `consultas` and `conversa` (step 3), status words, words and values in config (W1) | No worse than the baseline on every check                                               |
| 2    | The `preparacao` / `ciclo` split and step codes (W2)                                           | Tier 1 green, and the 33 conversations pass                                             |
| 3    | Capability switches (W3)                                                                       | Tier 2 green; all switches on changes nothing; one switch off removes its tools cleanly |
| 4    | The new contract, family by family (W4)                                                        | Each family green on its own; a family that is not stays on the old contract            |

If nothing is green, the single block stays live for the demo.

### Release (Wed 25 – Thu 26)

Publish with Fábio's OK; he activates. Published pass as Ricardo, including the demo story steps 8–11 and the fallback rehearsed once. Testing Center with the topics by subagent. Docs: the review, `docs/passo7/build-notes.md` (the shape, the standard-or-custom table, the contract, the config keys), the adaptation guide's Quotation Manager section, `docs/demo.md`, `CLAUDE.md`. Thursday: freeze and the day's demo data.

## Files

- `force-app/main/default/aiAuthoringBundles/LOBA_Quotation_Manager/LOBA_Quotation_Manager.agent`
- Patterns to copy from `…/LOBA_Agente_Comercial/LOBA_Agente_Comercial.agent`: router L181–235, subagent entry L241–253, `outro_pedido` L323–325, write gate L1075–1093, standard action declarations L465–500 and L744–760
- `specs/conversas/run.py`, `quotation-manager.json`, new `qm-testes.json`, `qm-variacoes.json`, `lint_agent.py`; the two `specs/LOBA_Quotation_Manager*-testSpec.yaml`; `scripts/testes/spec_para_xml.py`
- New `LOBA_QuoteStatus`, `LOBA_EtapaProposta` and tests; `LOBA_Config.cls`, `LOBA_ConfigVerificar.cls`; records under `customMetadata/` for `LOBA_Config_Org` and `LOBA_Capacidade`; the 16 action classes and their tests; `manifest/passo7.xml`, `manifest/config.xml`, `package.json`
- Docs listed above

## What approving this plan covers in the org

Dry-runs, and deploys of `config`, `passo7` and `passo6` after a green dry-run; deploying agents as drafts, including a throwaway agent for the standard-actions audit; conversations on the draft and the published agent; writes by gate cases on non-showcase quotes, put back afterwards; Testing Center rounds (please delete old runs first: storage was 3 of 5 MB). I ask at the time for each publish, each push, and anything on a showcase deal. Activation is always yours.

## Verification

1. **Apex:** every change test-first; `validate:passo7` and `validate:passo6` green before each deploy; Code Analyzer with no critical or high finding left unexplained.
2. **Additive check:** after every Apex deploy, the published fallback still runs the demo story's reads.
3. **Draft, each step against the previous:** 69 single-turn cases and 33 conversations with `--compare`; the lint; local compiler and `sf agent validate authoring-bundle` clean.
4. **Write gates:** for each of the 11 writes a confirm, a cancel and a change-of-deal conversation; no turn writes in the turn of its preview.
5. **Dynamic, proved not claimed:** with config records that rename a status, a step label and one word list, the answers follow without a code change; with one capability off, its tools are gone and the rest works.
6. **Published as Ricardo:** the demo story end to end, statuses in pt-PT, cards where they showed before.
7. **Testing Center:** both suites, topics by subagent, against the baseline round.
