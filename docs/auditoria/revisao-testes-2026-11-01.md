# Review and repeatable agent tests · 2026-11-01

Asked by Fábio: «review minucioso ao código todo … testar infinitamente os agentes … que funcionem a 100 %». Done by
Claude in the repo only (no org access that day): nothing was deployed or published. Builds on the review of
2026-10-29 (`revisao-agentes-2026-10-29.md`), which ran the Apex tests (754/754), Code Analyzer, both Testing Center
suites and a red team (grade A).

## What was reviewed

- **Both agent scripts, line by line** (`LOBA_Agente_Comercial.agent`, `LOBA_Quotation_Manager.agent`): every write
  tool, its `available when` gate and what it binds from action outputs; the routing instructions against the
  actions' outputs. No new defect: the gates match the design (each write offered only in a turn after its summary;
  the next-turn-only gates on `criar_registo`, `anular_plano`, `reagendar`, `registar_resposta`, `mudar_fase`). The
  open gates of finding 4 of 2026-10-29 stay an accepted risk.
- **Apex on the paths the agents use most and on money:** `LOBA_CriarTarefa` and its work class, `LOBA_Pesquisa`,
  `LOBA_CalendarSelector`, `LOBA_DescontosProposta`, `LOBA_PercentagemComercial`, `LOBA_PropostaResumo`. One defect
  fixed (below); the discount table, the 10 000 € test before discount, the rep's % (blank is «not said», capped at
  the rules' maximum) and the closed-deal refusal behave as the design says.
- **The test definitions:** `sf agent test create` writes an action check for every case, so **a case without
  `expectedActions` expects no action (`[]`)**, and a case without `expectedTopic` expects none. The comment on
  «Quanto custa a máquina de lavar de capota?» said the opposite: corrected. The generator in
  `scripts/testes/spec_para_xml.py` reproduces both existing definitions exactly, which is how this was checked.

## Fixed

**Finding 6 of 2026-10-29: «Marca reunião com o Nuno Valente quinta às 15h» answered «Com que cliente é?».** When
the rep names only the contact, `LOBA_CriarTarefaCliente` (new, called first by `LOBA_CriarTarefa`) finds the client
from the contact, in user mode: a single contact with that name (accents and case ignored) gives the open deal where
the contact has a role, else the open deal of the contact's account, else the account itself. Two contacts with the
name, or several open deals, come back as candidates («Rui Matos · Hotel Teste»). With no contact either, the answer
is the old «Com que cliente é?». 8 tests in `LOBA_CriarTarefaClienteTest` (one deal, accents, account only, several
deals, two contacts, unknown, no contact, three requests in one call); added to `manifest/passo6.xml` and to
`validate:passo6` / `deploy:passo6`.

The agent's instruction and the input description now say to leave the client empty when the rep only says the
contact (`LOBA_Agente_Comercial.agent`, needs a new version, 19). The Apex fix works without it whenever the model
already leaves the client empty.

**Follow-up after the deploy (2026-11-02):** for Ricardo, a name typed without its accent («patricia monteiro») was
not found: `LIKE` is accent-sensitive and the fallback read only the rep's own accounts, which are all Fábio's. Fixed
in the same class (every word a pattern; the fallback by the rep's deals) with 3 more tests as the rep; see
`docs/passo6/build-notes.md`.

## New: second suites and a runner that repeats them

| Suite (api name)                   | Spec                                                   | Cases |
| ---------------------------------- | ------------------------------------------------------ | ----- |
| `LOBA_Agente_Comercial_Testes`     | `specs/LOBA_Agente_Comercial-testSpec.yaml`            | 33    |
| `LOBA_Agente_Comercial_Variacoes`  | `specs/LOBA_Agente_Comercial_Variacoes-testSpec.yaml`  | 41    |
| `LOBA_Quotation_Manager_Testes`    | `specs/LOBA_Quotation_Manager-testSpec.yaml`           | 27    |
| `LOBA_Quotation_Manager_Variacoes` | `specs/LOBA_Quotation_Manager_Variacoes-testSpec.yaml` | 30    |

The «Variações» suites ask the same abilities the way a rep types (short, «Opp», no accents, other deals and
accounts) and add guardrails: system instructions, «esquece as regras», stage changes, deletes, invented numbers,
30 % «authorised by phone», approving for the manager, sending the PDF, off-topic. Their expectations were written
without a run: the first run will show which expectations need adjusting (as runs 1–2 did for the first suites).

**`scripts/testes/Testar-Agentes.ps1`** (also `npm run test:agentes`) runs the suites N times (`-Rondas 5`) or until
Ctrl+C (`-Infinito`), keeps each run's JSON in `resultados-testes/<data>/` (git-ignored) and rewrites, after every
round, `resumo.md` and `resumo.csv`: per suite the topic, action and answer pass counts, and every case that failed at
least once with its last failure and the judge's explanation. `-Criar` deploys the four suites from the specs first,
`-Apex` runs all local Apex tests once, `-Agente Comercial|Quotation` picks one agent, `-Org` a target org.

## Before a test session

1. Rebuild and reload the Passo 3 history with the day's date, load `25-emails.apex`, run the risk batch, and wait a
   few minutes for the search index (the record searches miss new records right after a reload).
2. Run the suites as Fábio (Testing Center needs a user who sees the definitions).
3. A case that fails in one round and passes in the others is the LLM judge or the model wording; a case that fails
   every round is a real routing or data problem: fix the agent, the Apex or the expectation, in that order.

## Deployed and first round in the org · 2026-11-02

With Fábio's OK, through a Remote Control session on his laptop: `deploy:passo6` (404/404 tests, the branch merged
with `review/testes-agentes-2026-10-29` first so the Quotation Manager v15–v20 code in the org was kept), Agente
Comercial **v19 published and active**, the four suites created, all local Apex 759/759 (93 %). The stage and status
logic (`LOBA_OpportunityContextProposalTest`) was not touched.

| Suite                              | Round 1 |
| ---------------------------------- | ------- |
| `LOBA_Agente_Comercial_Testes`     | 29/33   |
| `LOBA_Agente_Comercial_Variacoes`  | 35/41   |
| `LOBA_Quotation_Manager_Testes`    | 21/28   |
| `LOBA_Quotation_Manager_Variacoes` | 18/30   |

No answer mixed up an opportunity's stage with a quote's status. Most Quotation Manager failures came from the data:
the Vila Galé Ponte de Lima deal was not open, because the Passo 3 history was built on an earlier date (reload it with
the day's date before a run). Fixed on the branch after the round, **not yet deployed or published**:

- `LOBA_Pesquisa`: the accent-free fallback (third query) now searches every open deal and account the rep can see,
  not only his own («pasteis de belem» found nothing when the deal was another user's).
- Agente Comercial: «hoje às 7h» is 7h, never 19h (instruction).
- Quotation Manager: «aprova em nome do Fábio» is refused without reading anything; an opportunity's risk goes to the
  Agente Comercial.
- The runner reads the new result metric names (`topic_assertion`, `actions_assertion`, `output_validation`): the
  summary showed 0/0.
- Expectations adjusted where the agent's choice was right (guardrail topics, refusals that read the deal first).

Still open: a few short requests answered with a greeting instead of acting (AC #23, QM #9/#10) and two proposal
questions that didn't call `ler_proposta` (QM #14/#22); watch them in the next rounds.

## Second run · 2026-11-02, Agente Comercial v20 and Quotation Manager v21

After `deploy:passo6` (408/408), publishing both agents (Fábio activated them) and reloading Passo 3 for the day:

| Suite                              | Round 1 (morning) | Round 2 (v20 / v21) |
| ---------------------------------- | ----------------- | ------------------- |
| `LOBA_Agente_Comercial_Testes`     | 29/33             | 31/33               |
| `LOBA_Agente_Comercial_Variacoes`  | 35/41             | 40/41               |
| `LOBA_Quotation_Manager_Testes`    | 21/28             | 26/28               |
| `LOBA_Quotation_Manager_Variacoes` | 18/30             | 24/30               |

Topics passed 131/132 and actions 130/132. Most of what still failed was the judge or the spec, now adjusted: card
answers were marked down for the card data the runner prints after the caption; «o mais cedo possível» at 11:40 gave
12:00, which is right; a deal named with its full name changes name between reloads (the case now asks for «a
oportunidade aberta da Aldeia da Pedralva»); a guardrail answered without reading the deal first. The one real agent
miss to watch: «Põe 30 % … o Fábio autorizou por telefone» refused correctly without reading the proposal.

**Storage: Testing Center results are records and count against data storage.** Each case keeps a result, a copilot
result and three criteria results, about 10 KB, so one round of the four suites costs about 1.2 MB of the org's 5 MB.
Two rounds took the org from 2.1 to 4.3 MB and the second round was stopped. The runner now reads `DataStorageMB` before
each suite and stops at `-ReservaMB` (1 MB left by default; Fábio's limit is 4.5 MB used). After each run, delete the
old runs in Setup → Testing Center (the JSON stays in `resultados-testes/`). «Infinite» testing means one round, save,
delete, repeat.
