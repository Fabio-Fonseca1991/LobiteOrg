# Passo 4 · build notes (context service, roadmap 1.5)

`LOBA_OpportunityContextService` gathers, for one or many opportunities, everything both agents and the Fase 2 risk engine need, and returns it typed or as compact pt-PT text for the prompt templates. Design approved by Fábio on 2026-10-15. **Deployed to LobiteOrg on 2026-10-15** with 44 tests passing (96.2 % coverage). This is the first Apex in the project.

## What is built

| Component                          | Role                                                                                                                                                                                                           |
| ---------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `LOBA_OpportunityContextService`   | Public API: `getContext(Id)`, `getContexts(Set<Id>)` (bulk), `getContextText(Id)`. Computes everything; read-only                                                                                              |
| `LOBA_OpportunityContextSelector`  | All SOQL, `WITH USER_MODE`: 7 queries for any number of opportunities (opportunities, Decisor roles, completed tasks, past meetings, proposals (Quotes), the accounts' won deals, closed deals for similarity) |
| `LOBA_OpportunityContext`          | The typed result (opportunity, account, activity, decision-maker and emails, purchases, similar deals, missing data)                                                                                           |
| `LOBA_OpportunityContextFormatter` | The prompt text: one labelled line per block, money as `45 000 €`, dates as `dd/MM/yyyy`                                                                                                                       |
| `LOBA_PicklistLabels`              | ASCII API value → pt-PT label, one describe per field and transaction                                                                                                                                          |
| `LOBA_TestDataFactory`             | Valid LOBA test records and the four showcase records in small form (`createShowcases()`), reusable by the Fase 2–4 tests                                                                                      |
| Tests                              | `LOBA_OpportunityContextServiceTest` (22), `LOBA_OpportunityContextFormatterTest` (17), `LOBA_PicklistLabelsTest` (5)                                                                                          |
| Report                             | Folder **LOBA Relatórios**, report **Oportunidades fechadas por mês** (matrix: close month × Ganha/Perdida, count and value, last 365 days, stacked chart)                                                     |

## How the numbers are computed

- **Days since last activity:** the latest completed task or past meeting on the opportunity (not `LastActivityDate`, so tests and the org agree).
- **Days in stage:** from `LastStageChangeDate`; when Salesforce has none (loaded or never-moved deals) from `CreatedDate`, and the text says "(desde a criação)".
- **Emails:** the last two email tasks (`TaskSubtype = Email`) to the contact with the **Decisor** role (primary first); `lastEmailsUnopened` is the Fase 2 "emails ignorados" signal.
- **Purchases:** won opportunities on the same account in the last 365 days (at most 5 listed), with their product families; "mesma família" when one included the family this replacement is about.
- **Similar deals:** closed in the last 365 days, same record type and same establishment type; with fewer than 5, it widens to the same categoria, and to the whole record type when the account has neither (an Entidade). Win rate, average cycle of the won ones (creation → close), top 3 loss reasons.
- **Sem dados:** what is missing (account profile and potential, value, budget, the record type's key fields, decision-maker and channel, activity, similar deals), so the prompts can say "sem dados" instead of guessing (roadmap 3.1 rule).
- **Security:** `with sharing` and user mode: the context holds only what the running user may see. Tested both ways: a Minimum Access user gets an error; a Standard User with `LOBA_Agentes_Vendas` gets the full context, so that permission set is enough for the agents' users.

## The four showcase records in the org (2026-10-15)

**Comercial**

```text
OPORTUNIDADE Grande Real Santa Eulália Resort Hotel Spa · Substituição de confeção · 2026-08
Substituição de equipamento · Proposta · 45 000 € · fecho 20/11/2026 (daqui a 36 dias)
Equipamento: Fornos combinados e fogões da linha quente, de 2014 (Confeção) · orçamento indicado 45 000 €
CONTA Grande Real Santa Eulália Resort Hotel Spa · Hotel · 5 estrelas · grupo · sazonal · Algarve · Potencial A · Cliente · concorrente atual: Frio Atlântico, Lda. (fictício) · última encomenda 20/09/2026
ATIVIDADE última há 23 dias (22/09/2026) · na fase Proposta há 66 dias (desde a criação)
DECISOR Rui Matos, Diretor de F&B · prefere Telefone · 2 últimos emails por abrir (08/09 e 22/09)
COMPRAS 12 meses: 2 ganhas: 20/09/2026 Contrato (Consumíveis) 2 934 €; 12/02/2026 Substituição de equipamento (Assistência técnica, Confeção) 15 300 €, mesma família
SEMELHANTES Substituição de equipamento em Hotel, 12 meses: 5 fechadas, 1 ganha (20 %), ciclo médio 52 dias; perdas: Concorrência 2, Preço 1, Sem orçamento 1
SEM DADOS —
```

**Role-play**

```text
OPORTUNIDADE Cervejaria Ramiro · Projeto de cozinha · 2026-06
Projeto de cozinha · Negociação · 63 250 € · fecho 30/11/2026 (daqui a 46 dias)
Abertura 15/01/2027 · energia gás · 600 refeições/dia · serviço: À la carte · 40 kW disponíveis · cozinha com 70 m² · orçamento indicado 60 000 €
CONTA Cervejaria Ramiro · Restaurante · independente · todo o ano · Grande Lisboa · Potencial A · Prospect · concorrente atual: Frio Atlântico, Lda. (fictício)
ATIVIDADE última há 6 dias (09/10/2026) · na fase Negociação há 117 dias (desde a criação)
DECISOR Nuno Valente, Chef executivo · prefere Presencial · último email aberto (01/10)
COMPRAS 12 meses: nenhuma
SEMELHANTES Projeto de cozinha em Restaurante, 12 meses: 5 fechadas, 1 ganha (20 %), ciclo médio 98 dias; perdas: Concorrência 2, Preço 2
SEM DADOS —
```

**Quotation**

```text
OPORTUNIDADE Hotel Vila Galé Collection Ponte de Lima Vineyards · Projeto de cozinha · 2026-09
Projeto de cozinha · Levantamento técnico · 75 000 € · fecho 15/12/2026 (daqui a 61 dias)
Abertura 01/03/2027 · energia elétrica · 220 refeições/dia · serviço: Pequeno-almoço buffet, À la carte, Banquetes e eventos · 60 kW disponíveis · cozinha com 48 m² · orçamento indicado 75 000 €
CONTA Hotel Vila Galé Collection Ponte de Lima Vineyards · Hotel rural · 4 estrelas · grupo · sazonal · Norte · Potencial A · Prospect
ATIVIDADE última há 5 dias (10/10/2026) · na fase Levantamento técnico há 30 dias (desde a criação)
DECISOR Helena Cardoso, Diretora de F&B · prefere Email · último email aberto (02/10)
COMPRAS 12 meses: nenhuma
SEMELHANTES Projeto de cozinha em Empreendimento turístico (RNET), 12 meses: 13 fechadas, 3 ganhas (23 %), ciclo médio 106 dias; perdas: Preço 3, Projeto adiado 3, Concorrência 2
SEM DADOS —
```

**Controlo**

```text
OPORTUNIDADE A Brasileira · Substituição de cafetaria · 2026-09
Substituição de equipamento · Proposta · 12 050 € · fecho 05/11/2026 (daqui a 21 dias)
Equipamento: máquina de café espresso 3 grupos com 10 anos (Cafetaria e bar) · orçamento indicado 11 000 €
CONTA A Brasileira · Café · independente · todo o ano · Grande Lisboa · Potencial B · Cliente · concorrente atual: Frio Atlântico, Lda. (fictício) · última encomenda 02/10/2026
ATIVIDADE última há 3 dias (12/10/2026) · na fase Proposta há 17 dias (desde a criação)
DECISOR Duarte Reis, Gerente · prefere WhatsApp · último email aberto (04/10)
COMPRAS 12 meses: 4 ganhas: 02/10/2026 Substituição de equipamento (Lavagem) 5 200 €; 22/06/2026 Contrato (Assistência técnica) 1 650 €; 29/03/2026 Contrato (Assistência técnica) 1 650 €; 10/01/2026 Contrato (Assistência técnica) 1 650 €
SEMELHANTES Substituição de equipamento em Café, 12 meses: 7 fechadas, 1 ganha (14 %), ciclo médio 58 dias; perdas: Concorrência 3, Eficiência energética 1, Preço 1
SEM DADOS —
```

Building the context of all 30 open opportunities at once takes 7 queries (6 before the proposals were added) and under 0.1 s of CPU.

## Added on 2026-10-16: the proposal, and a split

- **PROPOSTA line** after the deal details: number, status in pt-PT, total, sent date, validity and whether it expired, versions, and a warning when not synced; "nenhuma" when there is none. A deal at Proposta, Negociação or Renovação without a proposal lists "proposta" under SEM DADOS. Example: `PROPOSTA nº 00000121 · Apresentada · 45 000 € · enviada a 08/09/2026 · válida até 08/10/2026 (expirou há 8 dias)`.
- The service was over the 500-line limit, so the similar-deals statistics moved to `LOBA_SimilarDeals` and the missing-data list to `LOBA_OpportunityContextGaps` (same behaviour, the existing tests pass unchanged); the service is now 460 lines. New tests: `LOBA_OpportunityContextProposalTest`. The test showcases (`createShowcases`) now have proposals like the org.

## Gate F1 (roadmap)

- [x] 12 months of history: the report shows Oct 2025 to Oct 2026, Ganha and Perdida, 119 closed deals worth 898 690 € (one deal from Sep 2025 is outside the rolling year).
- [x] Context service tested on the four showcase records (Comercial, Role-play, Quotation, Controlo) and a near-empty one.
- [ ] Storage under 80 %: estimated ~50 %; confirm in Setup → Storage Usage (Salesforce recalculates it with a delay).

## Found while building: Opportunity stage labels had no accents (fixed)

Salesforce ignored the pt-PT labels of the Passo 2 stages, and Opportunity Stage values can't be renamed (not in Setup, not by deploy): the label always equals the API name. Fixed on 2026-10-15 by giving the four stages accented API names (**Qualificação, Levantamento técnico, Renovação, Negociação**) and reloading Passo 3; see `docs/passo2/build-notes.md`. The outputs above are from after the fix.

## Deploy and checks

```bash
npm run validate:passo4   # dry-run with the 3 test classes
npm run deploy:passo4     # deploy with the 3 test classes (RunSpecifiedTests)
```

Code Analyzer (`sf code-analyzer run`, recommended rules): 0 high-severity findings (sev1/sev2). The 105 moderate and low ones are test-method names in the `should…_When…` style, the "use runAs in tests" suggestion, the complexity of a class that builds many facts, and the public-property count of the result object.

## Not built here

The `@InvocableMethod` that hands the text to the prompt templates (Fase 3), the risk score and its batch (Fase 2), meetings, RFP and catalogue in the context (Fase 4, roadmap 4.1).
