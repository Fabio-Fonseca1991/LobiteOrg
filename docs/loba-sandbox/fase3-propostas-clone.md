# Assistente de Propostas LOBA · Fase 3, the clone (2026-11-18)

`LOBA_Assistente_Propostas` is a clone of the Quotation Manager v28: 89 classes `LOBA_PR_*` (34 of them test
classes and two test data factories), the Agent Script bundle and two permission sets, all in the package
directory `loba-sandbox/`. Nothing under `force-app/` changed. The clone is the starting point for the configuration
layer; it still names Lobite's objects.

## Where it can go: Lobite only, check-only

**`manifest/loba-fase3.xml` compiles only in Lobite for now.** The clone reads components that exist only there:

- the `LOBA_*` fields of Quote, QuoteLineItem, Opportunity, Account, Product2 and Activity, the Opportunity and Account
  record types, `LOBA_Regra_Proposta__mdt` and `LOBA_Falha_Tecnica__c`;
- the Flow `LOBA_Submeter_Aprovacao` (tool `submeter_aprovacao`, and the `flowAccesses` entry of the permission set
  `LOBA_Assistente_Propostas`) and its approval process;
- the Visualforce page `LOBA_PropostaPdf` (`LOBA_PR_GerarPdf`);
- the original automation, which is not cloned: the Quote, QuoteLineItem, Opportunity, Event and Task triggers with
  their handlers (`LOBA_QuoteHandler` and others), and, in the tests, `LOBA_ResumoReunioes` and `LOBA_ReconciliarResumos`;
- the permission set `LOBA_Agentes_Vendas`, which gives the rep the objects and fields (the clone's own permission
  set only adds the `LOBA_PR_*` action classes and the Flow).

So:

- `npm run validate:loba-propostas-lobite` is the only script. It is a **check-only** deploy (`--dry-run`) against
  `LobiteOrg` with the 34 cloned test classes: it proves the clone compiles and its tests pass, and it leaves the org
  as it was.
- **There is no deploy script, on purpose.** Lobite is the org of the 27 November demo and a real deploy would add a
  second proposals agent to it. Deploying the clone there needs Fábio's OK, by hand, and is not planned.
- **Never point `manifest/loba-fase3.xml` at the alias `loba`** until the configuration layer replaces the hardcoded
  Lobite objects. It fails at the first missing field, and the permission set fails at the Flow.
- When the Flow is cloned or replaced, **split or regenerate the permission set** `LOBA_Assistente_Propostas`: its
  `flowAccesses` entry names `LOBA_Submeter_Aprovacao`. It grants no Visualforce page access, as
  `LOBA_Agentes_Vendas` does not either.

## What differs from the original

After reversing the rename `LOBA_X` → `LOBA_PR_X`, the logic is the original's. The differences are in tests:

| Test class                    | Difference                                                                                                                                                                                      |
| ----------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `LOBA_PR_AvaliarProdutosTest` | `shouldGrantTheAction_ThroughThePermissionSet` not cloned: it checks `LOBA_Agentes_Vendas`. No tool of this agent calls `LOBA_PR_AvaliarProdutos`, so the new permission set does not grant it. |
| `LOBA_PR_ProporProdutosTest`  | `shouldGrantTheAction_ThroughThePermissionSet` added, against `LOBA_Assistente_Propostas` and `LOBA_PR_ProporProdutos`, in its place.                                                           |
| `LOBA_PR_PlanoSemanaTest`     | The seven tests of the plan's text not cloned: they check `LOBA_PlanoSemanaTexto`, which is not cloned.                                                                                         |
| `LOBA_PR_FalhasTecnicasTest`  | Logs failures with the clone (`LOBA_PR_FalhasTecnicas.registar`) and recovers them with the original `LOBA_ReconciliarResumos`, on purpose: org automation is not cloned.                       |
| `LOBA_PR_ResumoReunioesTest`  | The meeting numbers are the original `LOBA_ResumoReunioes`' (the org's triggers and one direct call to `refresh`); the clone under test is `LOBA_PR_ResumirReunioes`.                           |

The coverage of `LOBA_PR_FalhasTecnicas` and `LOBA_PR_ResumirReunioes` therefore depends on the originals being in
the org.

Kept for fidelity: `LOBA_PR_OpportunityContextService` is called by no agent tool and, in the clone, only by its two
tests (`LOBA_PR_OpportunityContextServiceTest`, `LOBA_PR_OpportunityContextProposalTest`), as in the original, where
the Agente Comercial and the risk engine use it. The clone's tools reach `LOBA_PR_OpportunityContextSelector` and
`LOBA_PR_SimilarDeals` through `LOBA_PR_PropostaResumo` and `LOBA_PR_AceitacaoPropostas`;
`LOBA_PR_OpportunityContextGaps` is used only by the service. Drop the three together (service, gaps, the two tests)
if the configuration layer does not need them.

Over 500 lines, inherited from the originals with the same content, and left as they are (test code only; not split
now so that the clone stays comparable line by line): `LOBA_PR_TestDataFactory` (767), `LOBA_PR_AcoesPropostaTest`
(735), `LOBA_PR_OpportunityContextServiceTest` (538), `LOBA_PR_AcrescentarProdutosTest` (511). No production class
of the clone is over 500 lines.
