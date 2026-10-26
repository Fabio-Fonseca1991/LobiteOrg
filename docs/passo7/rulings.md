# Passo 7 · Rulings

Decisions made while building the Quotation Manager where the plan or the design left a choice, each with its cost if it turns out wrong. Taken from the build ledger (2026-10-22 to 2026-10-26); the deferred review findings are in `build-notes.md` («Final review and fixes»).

## Before the tasks (how the tasks connect)

- T6 consumes LOBA_ProdutosRegras.Facts built from a deal: the builder is `LOBA_AvaliarProdutos.factsOf` (private). Ruling: T6 makes it reachable as `LOBA_ProdutoSelector`-adjacent public `LOBA_AvaliarProdutos.factsOf(Opportunity)` (public static, same behaviour) — smallest change, no copy — cost if wrong: one more public method on a 375-line class.
- T4 consumes LOBA_Pesquisa.opportunities: real signature is `Map<String, Matches> opportunities(List<String> terms)` (bulk), not `(String)`. Ruling: T4 calls it with one term and reads its Matches, as LOBA_ContextoOportunidade does — cost if wrong: none.
- T3 (data reload) needs S1 + Fábio's OK; T4–T12 tests use factory data only. Ruling: run T1–T2, then T4 onward, and do T3 (and T1's loader run) when Fábio OKs the data loads — cost if wrong: org checks of T10/T11 against loaded data wait for T3.

## Task 1

- loader numbered 7-quotation.apex, not 6 — 38 products make four product chunks, so 5-precos and 6-especificacoes shift — cost if wrong: none (docs say so).
- Hotel rural has 23 plausible products, not the plan's 21 — the plan forgot CS-05/CS-06 are plausible for HR — cost if wrong: none.
- line class computed by a classe(code) function, not a new tuple column — same output, 38 tuples untouched — cost if wrong: none.

## Task 2

- CMDT fields carry the LOBA_ prefix (LOBA_Limite_Aprovacao__c …) — the repo's other CMDTs do and CLAUDE.md asks for it — cost if wrong: none.
- approval reads a new roll-up Quote.LOBA_Desconto_Max__c (MAX QuoteLineItem.Discount, gift lines out) instead of the stored rep % — a line discount typed by hand must still need approval; legit rule discounts never exceed 5 % so it equals "rep % > 5" — cost if wrong: one extra field.
- LOBA_Contrato_Exige_Duracao fires only on insert or when stage/length changes — old Contrato deals in Ganha have no length and trigger updates (summaries) must not fail on them — cost if wrong: a Contrato already in Negociação can stay without length until its stage moves.
- proposal step adds «8 · Aceite» and «8 · Recusada» after «7 · Apresentada» — the plan stopped at 7 and Accepted/Denied need a label — cost if wrong: none.

## Task 4

- LOBA_Comprador.of(Id accountId) without the plan's unused `today`; texto() gives the context line — cost if wrong: none.
- LOBA_TestDataFactory.newOpportunity gives Contrato deals LOBA_Duracao_Contrato_Anos__c = '1' — Task 2's rule broke factory contracts in Negociação/Ganha (found in RED); 63 Passo 5/6 tests rerun green — cost if wrong: none.
- catalogue falls back to the 'LOBA Tabela 2026' price book when the deal has none — org deals may lack Pricebook2Id — cost if wrong: none.

## Task 5

- numbering normalised to 1..n when stored — the agent and the rep refer to «requisito 6» by position — cost if wrong: none.
- added not-found and closed-deal tests (not in the brief) — the real deploy needs 75% per class — cost if wrong: none.

## Task 6

- matching works on PricebookEntry (not bare Product2) — the line needs its price and entry — cost if wrong: none.
- Quantidades.of drops the plan's `rfp` parameter — the validated needs already carry the RFP's quantity with source RFP — cost if wrong: a quantity only in the RFP text and not in the needs is not read.
- new LOBA_AjustesProdutos parses the rep's words («tira o 5», «requisito 2 com 2», «2 placas», «mais barato 1», «porque 1»); unknown parts come back as NÃO PERCEBI — the plan named the forms but no class — cost if wrong: other phrasings need the agent to restate them.
- new LOBA_HistoricoPropostas.resumo builds the denied line (reasons by count; products only for offer reasons) — used again by Task 8 risks — cost if wrong: none.
- the cheaper alternative also needs the same first two name words («forno combinado») — "same family" picked a fryer — cost if wrong: an equivalent product named differently is not offered.
- «porque» is answered by Propor produtos (ajustes «porque N»), no separate action — fewer tools — cost if wrong: none.

## Task 7

- Decisao gains `pedePercentagem` and the class gains `apply(d, lines, productsById)` — the agent must know when to ask, and the % must touch only its class's lines — cost if wrong: none.
- pctComercial null = not said yet (ask); 0 = said zero (no rule) — cost if wrong: none.
- test catalogue gains CB-02, CS-05 and AT-03 (14 entries) for the gift cases — cost if wrong: none.

## Task 8

- RiscosProposta.of(c, lines, total, today) — risks are computed at confirmation 3 from the saved deal lines (LOBA_Quantidades.fromItems reads «Requisito N · fonte» back) and the matcher re-run on the needs, not from Task 6's in-memory matches — a requirement with no product is a risk, one the rep removed is a doubt — cost if wrong: none.
- similar quote rate = LOBA_SimilarDeals win rate over closed deals (final quote = deal outcome) — every closed deal has one final quote; versions never double-count — cost if wrong: a deal won on a different quote than its last is counted by the deal.

## Task 9

- LOBA_CriarProposta has its own Request (same fields as Preparar's) — an invocable is safest with its own inner class — cost if wrong: none.
- Criar returns precisaPercentagem with the question in `erro` and writes nothing when the rep hasn't said his % — the plan said "nothing written" — cost if wrong: none.
- gift lines synced back to the deal (Description «Oferta») are skipped when a new version is built from the deal lines — otherwise a second version would double the gift — cost if wrong: none.

## Task 10

- approval entry criteria are AND(LOBA_Validada__c, Status = Draft) without LOBA_Precisa_Aprovacao__c — an approval process can't read a formula that uses $CustomMetadata (deploy error); "LOBA Submeter aprovação" (Task 11) checks the need before submitting and no Submit button exists — cost if wrong: an admin submitting by hand could send a small quote to approval.
- allowedSubmitters = allInternalUsers — Quote has no owner field to rely on; the agent pre-checks the Manager — cost if wrong: none.
- field updates deployed as Workflow:Quote (source format), not WorkflowFieldUpdate members — cost if wrong: none.
- quote field changes (answer date, validity, clearing on a discount-field change) in before update; line changes update their quotes as system — no recursion, no extra DML on the saved quote — cost if wrong: none.
- the denied summaries of quotes already in the org appear with the Task 3 reload (the trigger reacts to changes); no one-off recompute without Fábio's data OK — cost if wrong: summaries empty until the reload.

## Task 11

- new LOBA_PropostaPesquisa finds a quote by Id, number («nº 140») or the deal's name (its synced, else latest not-replaced quote) — every action needs the same lookup — cost if wrong: none.
- the Quote layout gets a Lightning actions list (Validar proposta first, then the org's own standard buttons Edit, CreatePdf, EmailQuote, SyncQuote, the activity quick actions, ChangeOwnerOne, Delete, names read from the org's describe) — adding one replaces the defaults — cost if wrong: a standard button the layout didn't list is missing from the Quote page.
- reasons are read from the rep's words by keyword (sem orçamento before price, «adia» → Projeto adiado, «caro» → Preço…); unclear → asked back, never guessed — cost if wrong: an unusual phrasing is asked again.

## Task 12

- no Dynamic Related List of Quotes on the Opportunity page — the org returned no data-source values for it, so the component can't be validated; the standard Quotes related list stays in the Related tab and the summary fields cover each quote — cost if wrong: the rep opens the Related tab to see the quotes.
- the numbers are kept by new Event and Task triggers (LOBA_ResumoReunioes, without sharing, non-atomic update) — Salesforce has no roll-up on activities — cost if wrong: none.
- the Opportunity page gets a read-only section «Propostas e reuniões» and the contract length in the Contrato section; the Estabelecimento page gets «Propostas recusadas» — cost if wrong: none.

## Task 13

- the context reads the statuses from LOBA_PropostaContexto.ESTADO (one map for both agents: In Review is «Em aprovação»); an unsent quote (Draft, In Review, Approved) has no sent date and no validity shown («ainda não enviada ao cliente»), since the validity starts when it is presented — cost if wrong: none.
- the PROPOSTA line skips replaced versions and still counts them in «N versões»; when every version is replaced it shows the first, «…, substituída» — cost if wrong: none.
- the context and pitch classes (and their tests) join manifest/passo7.xml and the Passo 7 test list — they now read Quote.LOBA_Substituida__c, so Passo 4 and 6 need Passo 7's fields in a fresh org — cost if wrong: a fresh org deploys Passo 7 before redeploying 4 and 6.
- the price answer starts with «Os preços e as propostas são do Quotation Manager LOBA: muda de agente no seletor do painel.» and may go on with what the agent does (product help, never prices) — the draft preview showed the model adding a product recommendation; the instruction now says so instead of «responde só» — cost if wrong: none.

## Task 3

- Pastéis de Belém gets no old win — it is a Prospect with no purchases (Fábio, 2026-10-23); three old wins (Grande Real 06/2021, A Brasileira 03/2022, Convento de Tavira 04/2023) — cost if wrong: none.
- the additions draw no random numbers before the existing history (old wins built last, versions and contract lengths by rule) — compared field by field with the unchanged generator for 2026-10-23: only the intended fields differ — cost if wrong: none.
- the six replaced versions go to price refusals first (sorted by close date); contract length 2 years for assistance, 1 for consumables; every quote above 40 000 € (only Ramiro and Grande Real) gets Aprovada with the pre-Passo 7 note — the plan named only those two by number, and numbers change on reload — cost if wrong: none.
- Quote has OwnerId after all (describe), so quotes are Ricardo's too; Task 10's note that it has none was wrong and changed nothing there — cost if wrong: none.
- the showcases' 12-month numbers equal the previous generator's for the load day, not the 2026-10-15 snapshot in docs/passo4 (8-day window shift and the Passo 6 prospects) — cost if wrong: none.

## Task 14

- what one tool hands the next is bound from outputs: Ler proposta gains `oportunidadeId` (String; the Id output stays for its card), Propor produtos gains input `anteriores` and output `ajustes` (the changes applied so far, normalised, without «porque»), Preparar proposta gains output `percentagem` (as read, '' when not said) that criar_proposta binds — the model never retypes the deal, the lines, earlier changes or the % — cost if wrong: none.
- quote tools are bound to the deal (LOBA_PropostaPesquisa gives its synced, else latest not-replaced quote) instead of a quote Id variable — criar syncs the new quote — cost if wrong: a rep can't act on an older version by number through the agent (the record page still can).
- one gate variable `mostrado_turno` (set by ler, criar and each lifecycle write) for the needs, validation, approval, answer and summary writes; products and the quote have their own (`produtos_turno`, `preparar_turno`), the stage `fase_turno` — cost if wrong: none.
- the record outputs keep `lightning__recordInfoType` on apex:// targets, as the live Agente Comercial does (the skill's reference says flow only; the published agent shows cards with it) — cost if wrong: no cards, found in the published preview.
- Ricardo gets a test-only permission set LOBA_Testes_CLI (API Enabled) for the CLI login, previews and agent tests; LOBA_Agentes_Vendas stays without API (the panel doesn't need it) — Fábio's «give him all the permissions needed» — cost if wrong: none.
- the draft preview runs as Fábio (the Agent API answers 404 to a rep for draft authoring previews; the CLI then falls back to test.api.salesforce.com, unreachable here, and says «fetch failed»); the full story runs on the published agent as Ricardo; published previews as Ricardo work a few minutes after agentAccesses is deployed — cost if wrong: none.
- lifecycle tools are offered only at their proposal step (`etapa_proposta`, set by Ler proposta and by each write that moves it; presenting from step 4, 5 or 6, since the manager approves outside the conversation) — the draft preview showed validate, submit, present, accept and refuse offered before any quote existed — cost if wrong: a rep in an odd state asks again after «como está a proposta?».
- product lines are copied with «(n) requisito →» — the draft preview showed the model dropping the requirement numbers the rep changes products by — cost if wrong: none.
- a draft quote's context line says «por validar» or «validada pelo comercial» and «precisa de aprovação do gestor» — the agent offered to validate a quote already validated — cost if wrong: none.
- the matcher's first word must be in the product name and, of the other words, only those some product name has count (link words «com», «para»… never) — the published agent wrote «abatedor de temperatura, com registo HACCP» and got «sem produto»; the hood («sistema de extração…, instalação») still has none — cost if wrong: a requirement whose first word names no product (e.g. «novo forno») has no product, as before.
- Estado da proposta returns the stage the answer asks for (`fase`, via LOBA_FaseOportunidade «propor») and appends «Proponho mudar a oportunidade de … para …. Mudo?»; the agent binds it, so mudar_fase is offered in the next turn — the published preview showed the model skipping propor_fase after «apresentei» — cost if wrong: none.
- routing for questions the step guide swallowed: refusal history → Ler proposta; «que desconto tem direito?» and «quanto fica com os descontos?» → Preparar proposta; a % the rep wants to give early → one sentence (rules decide, % asked at the summary); changing a price → refused in one sentence without tools; the step guide applies only to start/continue/where-is requests — found by the agent test runs — cost if wrong: none.
- the test spec runs as Fábio (Testing Center needs a user who sees the test definition) with contiguous deal names; runtime topic `topic_selector` (card answers record `propostas`); refusals that read the deal expect `ler_proposta` — cost if wrong: none.

## Task 15

- the template Id field is `LOBA_Modelo_Pdf_Id__c` (the rules record's fields are Portuguese with the LOBA_ prefix; the plan said `Template_Pdf_Id__c`) — cost if wrong: none.
- every PDF is rendered before the single insert (a callout may not follow a write); in tests the render returns a fixed blob — cost if wrong: none.
- the rep's «faz o PDF» is the OK (the PDF is only attached to the quote); gerar_pdf is offered from step 4 to 8 · Aceite after the quote was shown, and the Apex refuses it before validation and, above the limits, before approval — cost if wrong: none.

## Task 16

- a deal without confirmed needs (products from before the Quotation Manager, e.g. Grande Real's version 2) gets the doubt «Necessidades por confirmar: os produtos não foram comparados com um pedido do cliente.»; only unreadable saved needs show the parser's message — the rehearsal showed «Necessidades por validar: Indica pelo menos um requisito.» — cost if wrong: none.
- the agent routes «faz uma nova versão» to Preparar proposta → (OK) Criar proposta, which marks the presented earlier version Substituída (v8) — cost if wrong: none.

## Final review

- recall stays custom (LOBA_SubmeterAprovacao modo retirar): the standard Recall Approval Submission works on Flow approval submissions, not on an Approval Process — cost if wrong: one custom action where a standard one would do.
- Update Record and Summarize Record stay custom (Fábio's choice): Update Record would lose the refusal reason read from the rep's words, the never-backwards stage rule and the Substituída/validation rules of the quote lifecycle; Summarize Record only drafts, ours saves the labelled summary the rep approved — cost if wrong: two custom actions where standard ones exist.
- the review's merge base is 8166505 (origin/main after PR #23), not main 30d9998 — cost if wrong: none (the PR diff is computed by GitHub).
- `porque` doesn't reset `preparada` (it explains a product, changes none, so the summary stays valid) — cost if wrong: none.
- the Passo 5 Flow «Marcar como tratado» has the same Run Flows gap for Ricardo; it is outside the Passo 7 OK, so its one-line fix waits for Fábio's OK — cost if wrong: Ricardo can't mark an alert treated with the button (the agent and activities still count as treated).
