# End-to-end review · 2026-11-02

Asked by Fábio on 2026-11-02: «We need to recheck everything from start to finish… a 10 step revision… business analysis, if data makes sense, code paths, everything, every detail». The full review, step by step, is the Claude Doc **Lobite end-to-end review** (https://claude.ai/artifact/B1ZL78Bhdgz8vEmSQvnf3W). This file keeps what the repo needs: the verdict, what this branch fixes, how to deploy it, and what is left to Fábio. The org checks (steps 3, 8 and 10) ran read-only on Fábio's laptop the same day.

## Verdict

Ready for the 27 November delivery, with no blocking finding. Both agents are active (Agente Comercial v24, Quotation Manager v25); the data model and the business rules match the approved designs; every LOBA class has tests; the org matches the repo (797 files) except for the drifts in step 10. The important points: a Presented quote can still change price or discount and keep its approval (D3 below, needs Fábio's call); meetings that did not happen counted as contact; Grande Real's approved quote read as «ainda sem decisão»; quote statuses show in English or Brazilian Portuguese (D2); an empty `Account.Quote__c` field created in Setup shows on the record pages; the last full rehearsal was on 2026-10-26, before six agent versions.

## Fixed on this branch

Apex with tests, checked locally for syntax and format (the cloud session has no org); deploy only with Fábio's OK. No agent script changed, so nothing to publish.

| #   | Finding                                                                                                                                                                                                                | Fix                                                                                                                                                                                                                                                         | Test                                                                                                                                                                                  |
| --- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| F1  | «O gestor já aprovou?» on Grande Real's quote, approved before the Quotation Manager (no approval history), answered «Ainda sem decisão»                                                                               | Without history, the answer reads the quote: approved (with the date), no approval needed (the limits), or not yet validated or submitted (`LOBA_ComentarioAprovacao`, `LOBA_PropostaPesquisa` reads `LOBA_Aprovada_Em__c`)                                 | `LOBA_AcoesPropostaTest.shouldReadTheQuote_WhenThereIsNoApprovalHistory`                                                                                                              |
| F8  | A meeting marked Não realizada or Reagendada counted as contact: days without activity (risk), the account's last interaction, an email «answered» by a meeting with the sender, the Quotation Manager's meeting count | Only meetings with no result or Realizada count (`LOBA_OpportunityContextSelector`, `LOBA_AgentSelector`, `LOBA_EmailSelector`, `LOBA_PropostaSelector`)                                                                                                    | `LOBA_OpportunityContextServiceTest.shouldIgnoreMeetingsThatDidNotHappen_WhenCountingActivity`, `LOBA_EmailsPorResponderTest.shouldKeepEmail_WhenTheMeetingWithTheSenderDidNotHappen` |
| F3  | The daily jobs failed without a trace: risk saves went only to the debug log, the season batch ignored failed saves, a failed first bell was swallowed                                                                 | Logged in `LOBA_Falha_Tecnica__c` with the record's Id (operations `RISCO`, `EPOCA`, `ALERTA_AVISO`; `LOBA_RiskScoringService`, `LOBA_AccountSeasonBatch`, `LOBA_RiskAlertService`)                                                                         | `LOBA_RiskScoringBatchTest.shouldLogTheDeal_WhenItsRiskCannotBeSaved`                                                                                                                 |
| F2  | `LOBA_AlertaTransport` had no sharing keyword                                                                                                                                                                          | `inherited sharing`                                                                                                                                                                                                                                         | Existing `LOBA_AlertaTransportTest`                                                                                                                                                   |
| F9  | Reagendar re-checked nothing at the OK: a meeting confirmed after its new hour had passed was created in the past and the missed one marked Reagendada                                                                 | The day and hour are checked again at the OK («Não mudei nada. Essa hora já passou…»), as Criar tarefa does (`LOBA_Reagendar`)                                                                                                                              | `LOBA_ReagendarTest.shouldNotMoveTheMeeting_WhenItsTimePassedBeforeTheConfirmation`                                                                                                   |
| F10 | A group's summary listed «potencial, perfil» under SEM DADOS: both formulas belong to an establishment, so the agent called a complete group incomplete                                                                | Not listed for an Entidade (`LOBA_ResumoContaTexto`)                                                                                                                                                                                                        | `LOBA_ResumoContaTest.shouldListEstablishmentsAndDeals_WhenAccountIsAnEntity`                                                                                                         |
| F11 | Scheduling the week plan said «o alerta deixa de escalar» for every alert deal, but the alert check counts only a new task or meeting due within «Próximo passo (dias)» (7), and never one created before the alert    | Claimed only for new items within the window; for later ones the message says by when to book a contact; repeats are not claimed (`LOBA_AgendarSemana`, `LOBA_RiskAlertCheck.nextStepDays`)                                                                 | `LOBA_AgendarSemanaTest.shouldNotClaimTheAlert_WhenTheNextStepIsTooFarAhead`                                                                                                          |
| F12 | «15 e 20» became 15:00 without a warning; hours in words («às duas da tarde») and «daqui a 3 dias» were refused; «o mais cedo possível» could land on a holiday                                                        | Minutes after «e» or «menos», in digits or words («dez e vinte», «onze menos 10»); hours in words; «daqui a N dias/semanas»; the soonest hour skips the holidays of Business Hours LOBA Portugal (`LOBA_DataHora`). «7h» stays 7h, as the agent's rule says | `LOBA_DataHoraTest`: 3 new tests                                                                                                                                                      |
| F4  | The root README was the Salesforce template                                                                                                                                                                            | A real README with the architecture                                                                                                                                                                                                                         |                                                                                                                                                                                       |
| F5  | No one-command demo reset; the rebuild of a new org was not written down                                                                                                                                               | `npm run demo:reset` (`scripts/demo/Repor-Demo.ps1`: storage guard, rebuild for the day, reload, risk batch) and `docs/demo.md` (the day before, the story, a new org with the daily jobs)                                                                  |                                                                                                                                                                                       |

Also: `docs/README.md` counts (55 + 15 accounts and the 6 prospects, 38 products, 33 + 44 and 28 + 33 agent test cases).

### Deploy, with Fábio's OK

```powershell
git pull
npm run deploy:passo5   # failure log constants, risk and alert services, alert transport, context selector
npm run deploy:passo6   # season batch, selectors, Reagendar, account summary, dates, week plan
npm run deploy:passo7   # approval answer, proposal search and selector
```

In this order: Passo 6 and 7 classes use the Passo 5 constants. Each script runs its tests (the new ones included).

**Before you deploy, the org's own changes:** `deploy:passo5` and `deploy:passo7` also carry `LOBA_Oportunidade_Record_Page`, and `deploy:passo7` the flow `LOBA_Validar_Proposta` and `LOBA_Estabelecimento_Record_Page`, so they put back the repo's versions over what was changed in Setup (the page's `hideUpdateButton`, the flow's required screen field, the stray `Quote__c` on the Estabelecimento page). If the first two were intentional, keep them first:

```powershell
sf project retrieve start --metadata FlexiPage:LOBA_Oportunidade_Record_Page Flow:LOBA_Validar_Proposta
git add force-app; git commit -m "Keep the org's changes to the opportunity page and the validation flow"
```

Losing `Quote__c` from the Estabelecimento page is wanted, and it helps deleting the field: if Setup refuses because a Lightning page uses it, remove it from `LOBA_Entidade_Record_Page` too, in Lightning App Builder.

## Left to Fábio

**Decisions**

- **D1 · Seller name:** the agents say LOBA, the proposal PDF says LOBITE (and the footer «Lda» against «S.A.»). Pick one.
- **D2 · Quote status labels in pt-PT:** Ricardo's interface is pt_BR (Aceito), Fábio's en_US (Accepted). Either users in Português (Portugal) or a fixed pt-PT map in Apex (Rascunho, Em aprovação, Aprovada, Apresentada, Aceite, Recusada).
- **D3 · A Presented quote changed commercially keeps its approval:** a line or discount change after presenting keeps Validada and Aprovada, so it can end Accepted with an unapproved discount. Recommended: such a change clears the validation and the approval and sends the quote back to Draft (or block it and ask for a new version).
- **D4 · Sharing:** Account and Opportunity are Public Read/Write. Private plus the role hierarchy would show a rep only their own deals, as in real life; it changes what Pedro and Ricardo see.
- **D5 · Expired proposal:** Ramiro's Presented quote is dated 35 days before the reference day with 30 days of validity (`PROPOSTA_FIXA` in the Passo 3 generator), so on every demo day it has expired and its deal's risk stays 0. Either a «Proposta expirada» risk signal, or date it 25 days back so it is still valid; or keep it, since the client's email asks for a revised proposal.
- **D6 · Alert ladder in working hours:** the +6 h email and the +24 h escalation also run at night, at weekends and on holidays; Business Hours LOBA Portugal could hold them.
- **To confirm:** IVA is always 23 % on the PDF (Madeira 22 %, Açores 16 %, if a client there matters).

**In Setup (only Fábio deletes)**

- `Account.Quote__c`: created in Setup on 2026-10-30, 0 records, on both Account record pages, both LOBA layouts and as a related list on the Quote layout: an empty «Quote» field next to Dimensão UE. Delete it, or say so and it comes into the repo.
- Drift to settle (retrieve, or redeploy the repo's version): the LOBA Estabelecimento layout (section «Cozinha e sinais de compra» shows as «Detalhes de contrato», Send Email gone), one required screen field in the flow `LOBA_Validar_Proposta`, `hideUpdateButton` on `LOBA_Oportunidade_Record_Page`.
- Storage: about 1 MB free; delete the 12:14 Testing Center round before the next one.
- Access: `LOBA_Testes_CLI` (API access, test-only) is still on Ricardo; Pedro Ferreira has `LOBA_Carga_Dados` (CLAUDE.md says Fábio only); the permission set `AgentforceComercial` is unused.

**Before the delivery**

- Rehearse the whole story of `docs/demo.md` on the active versions (the last full rehearsal was on 2026-10-26, on AC v18).
- Run the red-team cases of 2026-10-29 on the active versions (they are not in the suites).

## Smaller findings, not changed

- Business: training guides per agent (roadmap 5.4) and the quote metrics dashboard (idea 5) are not built; approved deviations stay (no prompt templates, two agents, the agent validates and makes the PDF).
- Data model: three fields no formula, rule or agent reads (`Funcao_FB`, `Ultima_Recusa`; `Dimensao_UE` only in a list view); the inactive rule `LOBA_Proposta_Validada`; messages mix «tu» and formal.
- Data: pousadas without Classificação; Dimensão UE blank on 4 AL; a small AL with Potencial A because its manager runs 20 units (by design); received-email tasks belong to whoever ran the loader; one demo email at 03:21.
- Risk and alerts: the search reads at most 500 records; two rules with the same specificity are taken in load order.
- Agents: three writes do not wait for the next turn (by design, after a summary in the same turn).
- Tests: the runner does not check that the data was loaded today; cloud commits get no Prettier or CI check.
