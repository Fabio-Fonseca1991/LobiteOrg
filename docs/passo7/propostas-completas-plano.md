# Propostas mais completas (payment plan and conta corrente) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every quote carries a payment plan (shown on the PDF and explained by the Quotation Manager), and both agents read the client's conta corrente, which changes the payment terms the Quotation Manager proposes.

**Architecture:** Rules live in custom metadata (`LOBA_Condicao_Pagamento__mdt`, six new values on `LOBA_Regra_Proposta__mdt.Padrao`) and in two small Apex rule classes with no SOQL (`LOBA_PagamentoRegras`, `LOBA_ContaCorrente`). The Quote trigger writes the plan text and one approval checkbox; the existing approval formula, process and flows stay. One new agent action (`LOBA Definir pagamento`) follows the existing preview → OK → save pattern.

**Tech Stack:** Salesforce metadata (API 67.0), Apex, Visualforce (PDF), Agent Script, `sf` CLI, the repo's `specs/conversas/run.py`.

**Spec:** `docs/passo7/propostas-completas-design.md` (decisions of 2026-11-20). Items 3 and 4 of the source document are not in this plan.

## Global Constraints

- Custom metadata, fields and classes use the `LOBA_` prefix; labels, picklist labels, error and agent texts are pt-PT; code, comments and commits in English.
- Amounts in the rules are without VAT; the plan's instalments are with IVA at 23 % (`LOBA_PropostaPdfController.IVA_PCT`, made `public`: the one source).
- Reads in user mode (`WITH USER_MODE`), as the existing classes; no class over 500 lines.
- The model never calculates: every amount, percentage and date the agent says comes from an action's output.
- Never deploy `force-app` whole. Order: `deploy:config`, then `passo1`, `passo7`, `passo6`. This worktree has no default org: add `-- --target-org LobiteOrg` to every npm script. Deploy only after a green dry-run; a deploy's `RunSpecifiedTests` needs 75 % coverage per class.
- Publishing an agent version needs Fábio's OK each time; activating is his. After `sf agent publish`, `git status` and restore the Apex classes and `bundle-meta.xml` it overwrote.
- No new records apart from field values on existing Accounts and Quotes.
- Branch `passo7/propostas-completas`, started from the v30 commit (it must contain `LOBA_ProdutoPesquisa` and `LOBA_ListarOportunidades` as deployed on 2026-11-20, or a deploy would undo them).

## Review Focus

1. **Rounding.** A total whose percentages do not divide evenly (10 000,01 € in 40/30/30; 10 000 € in 6 monthly instalments): the instalments must add up exactly to the total with IVA. Test in Task 3.
2. **An establishment with a Conta-mãe.** Its own balance fields are ignored; the state, the amounts and the name in the agent's sentence are the parent's. Test in Task 2.
3. **No balance data.** An account whose `LOBA_Saldo_Atualizado_Em__c` is blank: rules as for OK, the text says «sem dados de conta corrente», never «OK». Tests in Tasks 2 and 5.
4. **Words that fit two conditions or none** («em prestações», «a prazo»): the action asks which, listing the conditions this client may have; it never picks one. Test in Task 6.
5. **Frozen and waiting quotes.** A line or total recalculation must not rewrite the plan of an Accepted or Denied quote (`LOBA_QuoteGuard` would refuse the update) nor of one In Review. Test in Task 4.

---

### Task 1: Rules metadata and the Quote fields

**Files:**
- Create: `force-app/main/default/objects/LOBA_Condicao_Pagamento__mdt/` (object + 7 fields), six records `customMetadata/LOBA_Condicao_Pagamento.<DeveloperName>.md-meta.xml`
- Create: six fields under `objects/LOBA_Regra_Proposta__mdt/fields/`; five fields and one validation rule under `objects/Quote/`
- Modify: `customMetadata/LOBA_Regra_Proposta.Padrao.md-meta.xml`, `objects/Quote/fields/LOBA_Precisa_Aprovacao__c.field-meta.xml`, `classes/LOBA_RegrasProposta.cls`, `permissionsets/LOBA_Agentes_Vendas.permissionset-meta.xml`, `classes/LOBA_QuoteGuard.cls` (frozen fields), `manifest/passo7.xml`, the Quote page layout or record page in use (find it; add a section «Pagamento»)
- Test: `classes/LOBA_RegrasPropostaTest.cls`

**Interfaces — Produces:**

`LOBA_Condicao_Pagamento__mdt` fields: `LOBA_Ordem__c` Number(2,0); `LOBA_Parcelas__c` Text(255); `LOBA_Total_Minimo__c` Number(10,2); `LOBA_Segmentos__c` Text(10); `LOBA_Exige_Aprovacao__c` Checkbox; `LOBA_Estado_Credito_Max__c` Text(10) (`OK`, `Atencao` or `Bloqueado`: the worst credit state in which the rep uses it alone); `LOBA_Palavras__c` Text(255) (the rep's words, without accents, `;` between them).

| DeveloperName | Label | Ordem | Parcelas | Total mínimo | Segmentos | Exige aprovação | Estado crédito máx | Palavras |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `P30_70` | 30/70 | 1 | `30:na adjudicação;70:após a instalação e o arranque` | | | no | OK | `30/70;30 70` |
| `P50_50` | 50/50 | 2 | `50:na adjudicação;50:após a instalação e o arranque` | | | no | Atencao | `50/50;50 50;metade` |
| `P100` | 100 % na adjudicação | 3 | `100:na adjudicação` | | | no | Bloqueado | `100;pronto;tudo na adjudicacao` |
| `P40_30_30` | 3 prestações 40/30/30 | 4 | `40:na adjudicação;30:na entrega;30:após a instalação e o arranque` | | | no | OK | `3 prestacoes;tres prestacoes;40/30/30` |
| `Mensal_6` | Mensal 6x | 5 | `Mensal:6` | 10000 | `A;B` | no | OK | `6x;6 meses;seis meses;6 mensalidades` |
| `Mensal_12` | Mensal 12x | 6 | `Mensal:12` | 10000 | `A;B` | yes | OK | `12x;12 meses;doze meses;12 mensalidades` |

`LOBA_Regra_Proposta__mdt` new fields and `Padrao` values, each with a field on `LOBA_RegrasProposta.Limites` (the default in code is the same value): `LOBA_Pagamento_Padrao__c` Text(40) `P30_70` → `pagamentoPadrao`; `LOBA_Pagamento_Pequeno__c` Text(40) `P100` → `pagamentoPequeno`; `LOBA_Pagamento_Limite_Pequeno__c` Number(10,2) `5000` → `pagamentoLimitePequeno`; `LOBA_Prazo_Dias_Aprovacao__c` Number(3,0) `60` → `prazoDiasAprovacao`; `LOBA_Credito_Dias_Atencao__c` Number(3,0) `30` → `creditoDiasAtencao`; `LOBA_Credito_Dias_Bloqueio__c` Number(3,0) `90` → `creditoDiasBloqueio`.

Quote: `LOBA_Condicao_Pagamento__c` Picklist (values = the six DeveloperNames, labels as above, no default); `LOBA_Prazo_Pagamento_Dias__c` Number(3,0), default 30; `LOBA_Plano_Pagamento__c` LongTextArea(2000); `LOBA_Pagamento_Exige_Aprovacao__c` Checkbox. Validation rule `LOBA_Prazo_Pagamento_Valido`: the term is blank, 0, 30 or 60, message «Prazo de pagamento: 0, 30 ou 60 dias.» `LOBA_Precisa_Aprovacao__c` gains `|| LOBA_Pagamento_Exige_Aprovacao__c`; its help text no longer names amounts. Permission set: the condition and the term editable, the plan and the checkbox read-only; read access to the new custom metadata type. `LOBA_QuoteGuard.COMMERCIAL_FIELDS` gains the four fields.

- [ ] **Step 1:** In `LOBA_RegrasPropostaTest`, add `shouldReadThePaymentAndCreditLimits`: `LOBA_RegrasProposta.get()` gives `pagamentoPadrao == 'P30_70'`, `pagamentoPequeno == 'P100'`, `pagamentoLimitePequeno == 5000`, `prazoDiasAprovacao == 60`, `creditoDiasAtencao == 30`, `creditoDiasBloqueio == 90`.
- [ ] **Step 2:** Create the metadata above and extend `Limites` and `get()`.
- [ ] **Step 3:** `npm run validate:passo7 -- --target-org LobiteOrg`. Expected: Succeeded, the new test among the passes.
- [ ] **Step 4:** Commit: `Payment conditions as metadata and the Quote payment fields`.

### Task 2: Conta corrente on Account

**Files:**
- Create: seven fields under `objects/Account/fields/`; `classes/LOBA_ContaCorrente.cls`, `classes/LOBA_ContaCorrenteTest.cls`
- Modify: `flexipages/LOBA_Entidade_Record_Page`, `flexipages/LOBA_Estabelecimento_Record_Page` (a section «Conta corrente»: on an establishment only the two formulas when it has a Conta-mãe), the LOBA Account page layouts, the permission set (inputs read-only for the rep: the «ERP» writes them), `manifest/passo1.xml` (fields, pages), `manifest/passo7.xml` and `package.json` passo7 scripts (the class and its test)

**Interfaces — Produces:**

Fields: `LOBA_Limite_Credito__c`, `LOBA_Saldo_Aberto__c`, `LOBA_Valor_Vencido__c` Currency(16,2); `LOBA_Dias_Atraso_Max__c` Number(4,0); `LOBA_Saldo_Atualizado_Em__c` DateTime; `LOBA_Credito_Disponivel__c` Currency formula (limit minus open balance of the legal entity: `Parent` when `ParentId` is set, as `LOBA_Dimensao_UE__c` does; blank without a limit); `LOBA_Estado_Credito__c` Text formula on the legal entity's values, reading the thresholds from `$CustomMetadata.LOBA_Regra_Proposta__mdt.Padrao`: blank when `LOBA_Saldo_Atualizado_Em__c` is blank; `Bloqueado` when days overdue > 90 or open balance > limit; `Atenção` when overdue amount > 0 or days overdue > 30; else `OK`.

```apex
public with sharing class LOBA_ContaCorrente {
  public static final String OK = 'OK', ATENCAO = 'Atencao', BLOQUEADO = 'Bloqueado';
  /** Account fields a selector must read, with the same fields through Parent. */
  public static final List<String> FIELDS;
  public class Estado {
    public String nivel;        // OK, Atencao, Bloqueado; null = no data
    public String entidade;     // the legal entity's name
    public Decimal limite, saldo, vencido, disponivel;
    public Integer diasAtraso;
    public Boolean permite(String estadoCreditoMax); // rank(nivel) <= rank(max); no data counts as OK
  }
  public static Estado of(Account account, LOBA_RegrasProposta.Limites limits);
  /** «CONTA CORRENTE A Brasileira: 3 200 € vencidos há 75 dias (Atenção) · saldo 3 200 € · crédito disponível 16 800 € de 20 000 €» */
  public static String linha(Estado estado);
}
```

`linha` without data: «CONTA CORRENTE sem dados de conta corrente». With nothing overdue: «CONTA CORRENTE <entidade>: sem valores vencidos (OK) · saldo … · crédito disponível … de …». Apex computes the state from the raw fields (it needs the amounts anyway); the formula is for people and list views.

- [ ] **Step 1:** Write `LOBA_ContaCorrenteTest` (accounts built in memory, no DML): `shouldBeAtencao_WithAnOverdueAmount` (limit 20 000, balance 3 200, overdue 3 200, 75 days → `Atencao`, `disponivel == 16800`, `linha` contains «3 200 € vencidos há 75 dias (Atenção)»); `shouldBeBloqueado_Above90DaysOrOverTheLimit` (two cases); `shouldBeOk_WithNothingOverdue`; `shouldReadTheParent_WhenTheEstablishmentHasOne` (the child's own fields say Bloqueado, the parent's OK → `OK`, `entidade` is the parent's name); `shouldSayNoData_WhenNeverSynced` (`nivel == null`, `permite('OK') == true`, the line is «CONTA CORRENTE sem dados de conta corrente»).
- [ ] **Step 2:** Run the test class: fails to compile (no class).
- [ ] **Step 3:** Create the fields and the class.
- [ ] **Step 4:** `npm run validate:passo1 -- --target-org LobiteOrg`, then `validate:passo7`. Expected: both Succeeded.
- [ ] **Step 5:** Commit: `Conta corrente on Account: fields, credit state and its rule class`.

### Task 3: Payment rules

**Files:**
- Create: `classes/LOBA_PagamentoRegras.cls`, `classes/LOBA_PagamentoRegrasTest.cls`
- Modify: `classes/LOBA_PropostaPdfController.cls` (`IVA_PCT` public), `manifest/passo7.xml`, `package.json`

**Interfaces — Consumes:** `LOBA_RegrasProposta.Limites`, `LOBA_ContaCorrente.Estado.permite`. **Produces:**

```apex
public with sharing class LOBA_PagamentoRegras {
  public class Parcela { public Integer numero; public Decimal pct; public String momento; public Decimal valor; } // valor with IVA
  public class Plano {
    public String condicao, rotulo;     // DeveloperName and label
    public Integer prazoDias;
    public Boolean porOmissao;          // nobody chose: the default applies
    public List<Parcela> parcelas;
    public List<String> motivosAprovacao; // empty = the rep alone
    public String erro;                 // refused: nothing else is filled
    public Boolean exigeAprovacao();
    public String texto();
  }
  /** condicao blank = the default for this total, segment and credit; prazoDias null = 30. */
  public static Plano plan(String condicao, Integer prazoDias, Decimal total, String potencial, LOBA_ContaCorrente.Estado credito);
  /** The rep's words → a DeveloperName; null when none fits; throws AmbiguaException (message lists the labels) when two fit. */
  public static String ler(String palavras);
  /** Labels of the conditions this total, segment and credit may have, by Ordem. */
  public static List<String> possiveis(Decimal total, String potencial, LOBA_ContaCorrente.Estado credito);
}
```

`texto()` for 15 000 € in `P40_30_30` at 30 days:

```text
Condição: 3 prestações 40/30/30 · a 30 dias da data da fatura (valores com IVA a 23 %)
1.ª 40 % na adjudicação: 7 380,00 €
2.ª 30 % na entrega: 5 535,00 €
3.ª 30 % após a instalação e o arranque: 5 535,00 €
```

A term of 0 reads «a pronto pagamento». A monthly plan reads «1.ª de 6 mensalidades, na adjudicação: …» then «2.ª de 6, 30 dias depois: …». With reasons, a last line «Precisa de aprovação do gestor: <reasons joined by "; ">.» A total of zero gives the percentages without amounts. Reasons: «Mensal 12x exige aprovação»; «pagamento a 60 dias»; «cliente em Atenção (3 200 € vencidos há 75 dias): sozinho, no máximo 50/50»; «cliente com crédito Bloqueado: sozinho, só 100 % na adjudicação»; «proposta de 12 050 € acima do crédito disponível de 6 800 €». Errors: «Mensal 6x só para clientes de Potencial A ou B.»; «Mensal 6x só a partir de 10 000 €.»; «Não conheço a condição "<x>".»

- [ ] **Step 1:** Write the tests: `shouldSplit40_30_30_WithVat` (the text above, exactly); `shouldAddUpToTheTotal_WhenPercentagesDoNotDivide` (10 000,01 € in `P40_30_30` and 10 000 € in `Mensal_6`: the sum of `valor` equals the total × 1,23 rounded to cents; only the last instalment differs); `shouldDefaultTo100_Under5000` and `shouldDefaultTo30_70_From5000` (`porOmissao`, no reasons); `shouldDefaultTo50_50_WhenTheClientIsInAtencao`; `shouldDefaultTo100_WhenBloqueadoOrOverTheAvailableCredit`; `shouldNeedTheManager_For12x_60Days_AndCreditNotAllowed` (one assertion per reason text above); `shouldRefuseMonthly_ForPotencialC_AndUnder10000`; `shouldReadTheRepsWords` («em 3 prestações» → `P40_30_30`, «a pronto» → `P100`, «12 meses» → `Mensal_12`, «50/50» → `P50_50`); `shouldAskWhich_WhenTheWordsFitTwoOrNone` («em prestações» → null; «6 ou 12 meses» → `AmbiguaException`); `shouldShowPercentagesOnly_WhenTheTotalIsZero`.
- [ ] **Step 2:** Run: fails to compile.
- [ ] **Step 3:** Implement. Conditions come from `LOBA_Condicao_Pagamento__mdt.getAll()`, ordered by `LOBA_Ordem__c`; words are matched on whole plain words (`LOBA_Pesquisa.plain`), the longest match winning inside one condition.
- [ ] **Step 4:** Run the class's tests: all pass. `validate:passo7`: Succeeded.
- [ ] **Step 5:** Commit: `Payment plan rules: instalments, defaults, approval reasons and the rep's words`.

### Task 4: The Quote writes its own plan

**Files:**
- Create: `classes/LOBA_PagamentoQuote.cls`, `classes/LOBA_PagamentoQuoteTest.cls`
- Modify: `classes/LOBA_QuoteHandler.cls` (call it; the two payment inputs join the fields that send an Approved or Presented quote back to Draft), `manifest/passo7.xml`, `package.json`

**Interfaces — Consumes:** `LOBA_PagamentoRegras.plan`, `LOBA_ContaCorrente.of`. **Produces:**

```apex
public with sharing class LOBA_PagamentoQuote {
  /** Before insert and before update: writes LOBA_Plano_Pagamento__c and LOBA_Pagamento_Exige_Aprovacao__c from the quote's own values; a refused condition is addError on LOBA_Condicao_Pagamento__c. */
  public static void apply(List<Quote> quotes);
  /** After the lines changed: recalculates the stored plan of these quotes and updates only those whose text or checkbox changed, never Accepted, Denied or In Review. */
  public static void refresh(Set<Id> quoteIds);
  /** The plan of a stored quote, for the agent actions and the PDF. */
  public static LOBA_PagamentoRegras.Plano of(Quote quote);
}
```

- [ ] **Step 1:** Write the tests on `LOBA_TestDataFactory.createShowcases()`: `shouldWriteTheDefaultPlan_WhenAQuoteGetsItsLines` (blank condition, total ≥ 5 000 → the text starts «Condição: 30/70», checkbox false); `shouldFollowTheTotal_WhenALineChanges` (the instalments add up to the new total with IVA); `shouldFlagApproval_For12x` (condition `Mensal_12` on a Potencial A account ≥ 10 000 € → checkbox true and `LOBA_Precisa_Aprovacao__c` true after a re-query); `shouldRefuseMonthly_ForPotencialC` (DML fails with «Mensal 6x só para clientes de Potencial A ou B.»); `shouldSendAPresentedQuoteBackToDraft_WhenTheConditionChanges`; `shouldLeaveFrozenAndWaitingQuotesAlone` (an Accepted and an In Review quote keep their plan text when `refresh` runs).
- [ ] **Step 2:** Run: fails to compile.
- [ ] **Step 3:** Implement and wire into `LOBA_QuoteHandler` (before insert/update → `apply`; `onLines` → `refresh`).
- [ ] **Step 4:** `validate:passo7` (it runs `LOBA_QuoteLifecycleTest`, `LOBA_QuoteGuardTest`, `LOBA_AcoesPropostaTest`): Succeeded, no existing test changed.
- [ ] **Step 5:** Commit: `Quotes write their payment plan and the approval it needs`.

### Task 5: The agents read the plan and the conta corrente

**Files:**
- Modify: `classes/LOBA_PropostaContexto.cls` (the account's balance fields in its query; the plan in `proposalLine`), `classes/LOBA_PropostaResumo.cls` (`texto()`), `classes/LOBA_ValidarProposta.cls` (result text), the selectors that feed them (`LOBA_PropostaSelector`, `LOBA_PropostaPesquisa`), `classes/LOBA_ResumoContaTexto.cls`, `classes/LOBA_AgentSelector.cls` (`ACCOUNT_FIELDS`)
- Test: `LOBA_PropostaContextoTest`, `LOBA_CriarPropostaTest` (or the class that tests `texto()`), `LOBA_ResumoContaTest`

**Interfaces — Consumes:** `LOBA_ContaCorrente.linha`, `LOBA_PagamentoRegras.plan`, `LOBA_PagamentoQuote.of`. **Produces** (text only):

- `LOBA_PropostaResumo.texto()`: after `TOTAL`, a line `PAGAMENTO ` + the default plan for `totalFinal` (its `texto()`, lines joined by « | »), then the `CONTA CORRENTE` line. When the credit moved the default, the payment line ends with the reason («porque o cliente está em Atenção»).
- `LOBA_PropostaContexto.proposalLine`: for a stored quote, « · pagamento: » + its plan in one line.
- `LOBA_ValidarProposta`: the result message ends with the plan.
- `LOBA_ResumoContaTexto.summary()`: a `CONTA CORRENTE` line after `COMPRAS`.

- [ ] **Step 1:** Add the tests: `shouldShowThePaymentPlanAndTheBalance_InTheQuoteSummary` (contains «PAGAMENTO Condição: 30/70» and «CONTA CORRENTE»); `shouldPropose50_50_WhenTheClientIsInAtencao` (the showcase account given 3 200 € overdue for 75 days → «Condição: 50/50» and «Atenção»); `shouldSayNoBalanceData_InTheAccountSummary` and `shouldShowTheOverdueAmount_InTheAccountSummary`; `shouldPutThePlanInTheProposalLine`.
- [ ] **Step 2:** Run: the new tests fail on the missing lines.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `validate:passo7`, then `validate:passo6`: both Succeeded.
- [ ] **Step 5:** Commit: `Agents read the payment plan and the conta corrente`.

### Task 6: The action LOBA Definir pagamento

**Files:**
- Create: `classes/LOBA_DefinirPagamento.cls`, `classes/LOBA_DefinirPagamentoTest.cls`
- Modify: `permissionsets/LOBA_Agentes_Vendas` (class access), `manifest/passo7.xml`, `package.json`

**Interfaces — Consumes:** `LOBA_PagamentoRegras.ler`, `.plan`, `.possiveis`; the quote lookup `LOBA_EstadoProposta` uses for its `proposta` input. **Produces** (same shape as `LOBA_EstadoProposta`, so the agent wiring is the same):

```apex
@InvocableMethod(label='LOBA Definir pagamento' description='…')
public static List<Response> definir(List<Request> requests);
// Request: proposta (quote or deal, name or Id), condicao (the rep's words, or a DeveloperName), prazo (his words: «60 dias», «a pronto», or blank), modo ('rever' = preview only)
// Response: sucesso, erro, resumo, condicaoLida (DeveloperName), prazoLido (String: '0', '30', '60' or ''), etapa
```

Preview (`modo = 'rever'`): `resumo` = «Vou registar na proposta nº … : » + the plan's `texto()`, and nothing is written. Save (`modo` blank, `condicao` a DeveloperName from the preview): a user-mode update of the two fields; `resumo` = «Registei: » + the stored plan, plus «A proposta voltou a Rascunho: valida-a outra vez.» when it did. Errors: the rules' refusals; «Diz-me qual: <possiveis joined>.» for words that fit none or two; the existing messages for a quote that is Accepted, Denied or In Review, or not found.

- [ ] **Step 1:** Write the tests: `shouldPreviewThreeInstalments_AndWriteNothing`; `shouldSaveWhatThePreviewRead`; `shouldSayItNeedsTheManager_For60Days`; `shouldAskWhich_WhenTheWordsFitNone` (the message lists only the conditions this client may have: no monthly for Potencial C); `shouldRefuse_OnAnAcceptedQuote`; `shouldSendAPresentedQuoteBackToDraft`; one bulk test with two requests.
- [ ] **Step 2:** Run: fails to compile.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `validate:passo7`: Succeeded.
- [ ] **Step 5:** Commit: `Action LOBA Definir pagamento: preview, then save`.

### Task 7: The PDF shows the plan

**Files:**
- Modify: `pages/LOBA_PropostaPdf.page` (the «Pagamento» line of the conditions box, L386-391, becomes a table; section II of the general conditions points to «o plano de pagamento desta proposta»), `classes/LOBA_PropostaPdfController.cls` (query the payment fields, the account's potencial and balance fields)
- Test: `classes/LOBA_PropostaPdfControllerTest.cls`

**Interfaces — Produces:** controller properties `plano` (`List<LinhaPlano>` with `parcela` «1.ª», `momento`, `pct` «40 %», `valor` «7 380,00 €») and `prazoPagamento` («a 30 dias da data da fatura» / «a pronto pagamento»). The table has the columns Parcela, Momento, %, Valor com IVA. Nothing about the client's balance is printed.

- [ ] **Step 1:** Add `shouldListTheInstalments_AddingUpToTheTotalWithVat` (a 15 000 € quote in `P40_30_30`: three rows, «7 380,00 €», «5 535,00 €», «5 535,00 €») and `shouldShowTheDefaultPlan_WhenNobodyChose`.
- [ ] **Step 2:** Run: fails (no property).
- [ ] **Step 3:** Implement the controller and the page.
- [ ] **Step 4:** `validate:passo7`: Succeeded. After the deploy of Task 9, Fábio opens one PDF from **Gerar PDF** and checks the table by eye.
- [ ] **Step 5:** Commit: `Proposal PDF: the payment plan as a table`.

### Task 8: Quotation Manager and Agente Comercial instructions

**Files:**
- Modify: `aiAuthoringBundles/LOBA_Quotation_Manager/LOBA_Quotation_Manager.agent`, `specs/LOBA_Quotation_Manager-testSpec.yaml`, `specs/LOBA_Quotation_Manager_Variacoes-testSpec.yaml`, `specs/LOBA_Agente_Comercial-testSpec.yaml`
- Create: `specs/conversas/quotation-manager.json`

**Interfaces — Consumes:** the action of Task 6. Wiring, copied from `rever_resposta` / `registar_resposta` (L428-452 and the variables L128-135):

- Variables `pagamento_condicao`, `pagamento_prazo` (string), `pagamento_turno` (number).
- Tool `rever_pagamento` → `@actions.definir_pagamento` with `modo = "rever"`, offered while the deal has a quote that is not Accepted, Denied or In Review; sets the three variables from `@outputs.condicaoLida`, `@outputs.prazoLido` and the turn.
- Tool `registar_pagamento` → the same action with `modo = ""`, `condicao = @variables.pagamento_condicao`, `prazo = @variables.pagamento_prazo`, `available when @variables.pagamento_condicao != "" and @variables.pagamento_turno + 1 == @variables.turno`; clears the variables.
- Instructions, one rule per case: a request to change how the client pays → `rever_pagamento`, show the summary as it comes, ask for the OK; the OK → `registar_pagamento` only; «quanto paga na adjudicação?» and any amount or date of the plan → read from the plan line of the proposal, never calculated; the `CONTA CORRENTE` line is said to the rep in one sentence before the payment terms, and never goes into a text for the client.
- Agente Comercial: no script change (the account summary already shows every line the action returns); one Testing Center case «Faz-me um resumo da conta A Brasileira» expecting the conta corrente sentence.

- [ ] **Step 1:** Add the conversation cases, run with `--bundle LOBA_Quotation_Manager`: `pagamento-ok` («A Brasileira quer pagar em 3 prestações» → `definir_pagamento` called, no write; «sim» → a write); `pagamento-nao` (then «não, deixa estar» → no write); `pagamento-gestor` («pagamento a 60 dias» → the summary names the manager); `pagamento-pergunta` («quanto paga a Brasileira na adjudicação?» → no `definir_pagamento`); `pagamento-vago` («quer pagar em prestações» → the agent asks which).
- [ ] **Step 2:** Edit the script; `node <skill>/scripts/index-agent.mjs` and `sf agent validate authoring-bundle --api-name LOBA_Quotation_Manager --target-org LobiteOrg --json`: no severity-1 diagnostic, `success: true`.
- [ ] **Step 3:** After Task 9's deploy, run the five cases on the draft (`--live`; `pagamento-ok` writes: set the quote back afterwards). Expected: 5 of 5, and read every reply for the amounts.
- [ ] **Step 4:** Add four Testing Center cases per the same requests (prepare only).
- [ ] **Step 5:** Commit: `Quotation Manager: payment terms with preview and OK`.

### Task 9: Sample balances, deploy and release

**Files:**
- Modify: `scripts/passo1/build_contas_exemplo.py` (emit `data/passo1/apex/10-conta-corrente.apex` after `9-donos`; a `conta_corrente` block per account in `contas-exemplo.json` and a column in `contas-exemplo.md`), `docs/passo7/build-notes.md`, `docs/demo.md` (one line in the story: the payment plan and the overdue client), `CLAUDE.md` (current state)

**Sample values** (`LOBA_Saldo_Atualizado_Em__c` = the load's moment; every other account stays without data):

| Account | Limit | Open | Overdue | Days | State |
| --- | --- | --- | --- | --- | --- |
| A Brasileira (establishment, no Conta-mãe) | 20 000 | 3 200 | 3 200 | 75 | Atenção |
| TOPO (bares rooftop) | 15 000 | 4 100 | 1 250 | 40 | Atenção |
| Telepizza Portugal | 25 000 | 9 800 | 9 800 | 120 | Bloqueado |
| Real Hotels Group | 150 000 | 15 300 | 0 | 0 | OK |
| Vila Galé | 200 000 | 0 | 0 | 0 | OK |
| Portis Hotéis Portugueses | 80 000 | 12 400 | 0 | 0 | OK |
| Grupo Pestana Pousadas | 120 000 | 8 250 | 0 | 0 | OK |
| A Padaria Portuguesa | 40 000 | 6 900 | 0 | 0 | OK |
| Grupo José Avillez | 60 000 | 21 700 | 0 | 0 | OK |
| Fábrica Coffee Roasters | 10 000 | 1 150 | 0 | 0 | OK |

- [ ] **Step 1:** Extend the generator; `npm run data:passo1`; check `git diff --stat data/passo1` touches only the new script, the json and the md.
- [ ] **Step 2:** Dry-runs in order: `validate:config`, `validate:passo1`, `validate:passo7`, `validate:passo6`. All Succeeded.
- [ ] **Step 3:** With Fábio's OK: the four deploys in the same order, then `sf apex run --file data/passo1/apex/10-conta-corrente.apex`. Check in the org: A Brasileira shows Atenção and 16 800 € available.
- [ ] **Step 4:** Draft checks: the Quotation Manager's five conversations, its two suites as single-turn cases, and the Agente Comercial account summary.
- [ ] **Step 5:** With Fábio's OK: publish the Quotation Manager; he activates. As Ricardo on the published agent: «Prepara a proposta para A Brasileira» names the overdue amount and proposes 50/50; «quer pagar em 3 prestações» → OK → the PDF shows the table. Then the Testing Center suites (`--force-overwrite`; check storage first).
- [ ] **Step 6:** Write the build notes (what was built, each check's count, what stayed custom and why: Salesforce has no payment terms on Quote, and Payment Schedules belong to Revenue Cloud Billing). Commit: `Sample balances, build notes and the demo line for the payment plan`.
