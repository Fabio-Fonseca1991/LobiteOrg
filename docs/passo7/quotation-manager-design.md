# Passo 7 · Quotation Manager (roadmap Fase 4) — design

Status: **draft for Fábio's approval** (2026-10-22). Built from the roadmap's Fase 4, Fábio's requirements of 2026-10-22, his answers that day, and Fábio's review brief of the same day (`quotation-manager-brief.md`, not in the repo; every claim in it re-checked against the repo and the org on 2026-10-22). Nothing is built until Fábio approves this file.

## Why

The rep has a deal with an RFP, two meetings and a client with history. Today he builds the proposal by hand: he reads his notes, picks products from 34, remembers which discount applies, checks the kitchen's power, and hopes the client won't refuse it for the same reason as last time. The Quotation Manager does that work with him: it reads the facts, suggests the lines, applies LOBA's rules, says what can go wrong, and creates a draft quote that he validates and that Fábio (his manager) approves when it is large or discounted.

The rule from Passo 6 holds: **the agent uses only what is in the org.** Apex chooses products, sets quantities, prices and discounts and computes every number. The model reads the RFP and the meeting notes, talks with the rep, and puts Apex's facts into sentences. **No price, discount, quantity or reason is ever the model's own.**

## What success looks like (demo)

Ricardo Quaresma (sales rep) is logged in; Fábio is his manager.

1. **Vila Galé Ponte de Lima** (Hotel rural 4★, Prospect, Projeto, Levantamento técnico): «Prepara a proposta para o Vila Galé Ponte de Lima» →
   - **Needs** from the RFP, the 2 meetings and the call: 6 requirements, deadline «instalado até 31/01/2027», 60 kW, no gas, 48 m², budget 75 000 €; gaps listed. Ricardo corrects, confirms (1).
   - **Products**: forno combinado 10 GN elétrico, placa de indução, abatedor, máquina de capota, contrato Profissional, instalação × 4; **«Requisito 6 (extração de fumos): sem produto no catálogo»**; 43,3 kW of 60 kW; history quoted as it is: «3 propostas recusadas: 2 por projeto adiado, 1 por eficiência energética (com o forno de 6 GN)». Ricardo confirms (2); the deal gets its lines.
   - **Quote**: new client, first purchase above 10 000 € → «podes dar até 10 %: quanto?»; Ricardo says «8» → 8 % on the equipment lines, which is above 5 % → needs approval. Draft quote with Riscos and Dúvidas, acceptance rate of similar quotes. Confirms (3).
   - Ricardo validates; the agent submits for approval (In Review); Fábio approves from his login (Approved); the agent makes the PDF; Ricardo marks it Presented; the agent proposes the stage Proposta.
2. **Grande Real version 2** (Cliente for 3+ years, Substituição, Premium oven, 45 000 €): loyalty 5 %, the free cleaning kit for each Premium oven («Oferta», 100 % discount), above 40 000 € → approval; the first version is marked Substituída.
3. «Porque sugeres este produto?» → the reasons from the rules and the history, in numbers. «O que pode correr mal?» → the risks list.
4. **Proof:** an agent test spec (`specs/LOBA_Quotation_Manager-testSpec.yaml`) run with `sf agent test`, as in Passo 6.

## Goals, non-goals, anti-goals

- **Goals:** the flow above in pt-PT for Projeto, Substituição and Contrato deals; the quote lifecycle with validation and approval; the denied and meeting summaries; the PDF.
- **Non-goals:** Revenue Cloud / CPQ (not licensed); prices other than the price book's; tax (all amounts without VAT); the `lobite*` website bundles (out of Passo 7 and its commits); hand-offs between agents (not supported for employee agents).
- **Anti-goals (a failure even if it "works"):** an invented price, discount, quantity, product or client reason; a quote line or quote created without the rep's explicit OK; a quote reaching Presented without validation, or above a limit without approval; a discount on installation, transport or consumables; an answer in English or pt-BR.

## Decided with Fábio (2026-10-22)

| Topic             | Decision                                                                                                                                                                                                                                                                                            |
| ----------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Agent             | **A separate agent** (not subagents in the Agente Comercial)                                                                                                                                                                                                                                        |
| Users             | **Ricardo Quaresma is the sales rep**; **Fábio is his Manager and approves**. The sample deals, quotes, tasks and emails move to Ricardo. Ricardo **keeps the Minimum Access profile**: everything he needs comes from permission sets, and the LOBA pages and layouts get assigned to that profile |
| Statuses          | Draft → In Review → **Approved** → Presented → Accepted / Denied. **Approved stays**; Needs Review and Rejected are switched off. An approved quote goes back to the rep, who presents it                                                                                                           |
| Approval          | Needed when the quote total **after discounts is above 40 000 €** **or** the **rep's chosen discount is above 5 %**. The approver is the rep's Manager                                                                                                                                              |
| Rep's validation  | **Kept for every quote**, before approval and before Presented                                                                                                                                                                                                                                      |
| Denied            | A **reason** (picklist, the same 6 values as Motivo de perda) **plus the client's words**                                                                                                                                                                                                           |
| Denied summary    | Covers **the deal and the client**; **numbers plus text**                                                                                                                                                                                                                                           |
| Meetings summary  | **Numbers plus a written summary** of the meeting notes                                                                                                                                                                                                                                             |
| Loyalty 5 %       | First won deal of **the establishment** (never the group) **more than 3 years ago**, and (Ex-cliente rule) **a won deal in the last 24 months**                                                                                                                                                     |
| New client        | **First purchase above 10 000 €**: the **rep chooses 0–10 %**; above 5 % needs approval                                                                                                                                                                                                             |
| Contracts         | **5 % on contracts of 2 or 3 years**; 1-year contracts get none. A length field on the Contrato deal                                                                                                                                                                                                |
| Several discounts | **The highest one only**                                                                                                                                                                                                                                                                            |
| Lines discounted  | **Equipment only** (contract lines for the contract discount); never installation, transport or consumables                                                                                                                                                                                         |
| Gift              | **Substituição only**, for a client **with a won deal**: each **Premium product** in the quote brings its matching chemical free. **Add the missing chemicals** to the catalogue                                                                                                                    |
| Acceptance rate   | **Similar quotes plus the client's own record**                                                                                                                                                                                                                                                     |
| Versions          | A new version while one is Presented marks the old one **Substituída** (out of denied counts and rates)                                                                                                                                                                                             |
| Stages            | The agent **proposes** the stage change after a status change, and moves it **only after the rep's OK**                                                                                                                                                                                             |
| Demo              | **Vila Galé** (steps 1–3 and the new-client approval) and **Grande Real version 2** (gift, loyalty, 40 000 € approval)                                                                                                                                                                              |
| PDF               | **The agent makes it** (see the risk under _PDF_)                                                                                                                                                                                                                                                   |
| Loose ends        | Fábio's 3 quote edits of 2026-10-22 were tests: the reload resets them. The website stays out                                                                                                                                                                                                       |

## Platform facts (checked 2026-10-22)

- **No standard action creates standard Quotes.** The standard _Quote Management_ subagent belongs to Agentforce Revenue Management; the org has 0 Salesforce Pricing licences and no CPQ package. So, as Passo 6 did for products, the quote work is custom Apex. Sources: [Trailhead quickstart](https://trailhead.salesforce.com/content/learn/projects/quick-start-build-an-agent-to-create-quotes-fast/build-your-first-agentforce-quoting-agent), [Add Quote Line Item (Revenue)](https://help.salesforce.com/s/articleView?id=ai.agent_ref_rev_cloud_add_quotelineitems_to_quote.htm&language=en_US&type=5).
- **Standard pieces used:** Quote, quote sync, `QuoteLineItem.Discount`, an Approval Process, the standard Submit for Approval action (through the Flow `LOBA_Submeter_Aprovacao`, since 2026-10-26), the Approval History related list, record locking, roll-up summary fields, Identify Record by Name and Query Records (as in the Agente Comercial). The org's standard invocable actions include `submit` (Submit for Approval), `summarizeRecord` and `prepareMeeting` (read from `/actions/standard`).
- **Opportunity → Quote roll-ups work:** a dry-run of a COUNT of Denied quotes on Opportunity passed. Account → Quote and Event roll-ups don't exist.
- **Quote Templates are not metadata** (no such type in the org's Metadata API list): Fábio builds the template in Setup.
- **Sharing is public read/write** (Account, Opportunity); Ricardo has no permission sets and no Agentforce licence yet.

## The quote lifecycle

| From                                                           | To                                                                     | Who / how                                              | Rule                                                                                                                       |
| -------------------------------------------------------------- | ---------------------------------------------------------------------- | ------------------------------------------------------ | -------------------------------------------------------------------------------------------------------------------------- |
| —                                                              | Draft                                                                  | Agent, after confirmation 3                            | Synced to the deal at creation (the deal's Amount follows its lines, which is standard: the forecast shows the real offer) |
| Draft                                                          | Draft (validated), or Approved when no approval is needed (2026-10-30) | Rep, gated tool or the _Validar proposta_ quick action | Sets Validada, por, em                                                                                                     |
| Draft (validated)                                              | In Review                                                              | Agent submits (last write) when approval is needed     | Approval Process entry: validated, needs approval, Status Draft                                                            |
| In Review                                                      | Approved                                                               | Fábio approves                                         | Field update; also sets Aprovada (checkbox)                                                                                |
| In Review                                                      | Draft                                                                  | Fábio rejects, or the rep recalls                      | Validada cleared; the comment stays in Approval History, the agent reads it                                                |
| Approved (validating under the limits approves it, 2026-10-30) | Presented                                                              | Rep (tool or by hand)                                  | ExpirationDate = today + 30 days                                                                                           |
| Presented                                                      | Accepted / Denied                                                      | Rep                                                    | Denied needs reason and client's words; Data de resposta = today                                                           |
| Presented                                                      | Substituída                                                            | When a new version of the deal is created              | Flag, not a status: the old quote keeps Presented and is left out of counts and rates                                      |

Validation rules on Quote, each written as `ISCHANGED(Status) && NOT(ISNEW())` so the history loader can insert final statuses:

1. In Review and Approved only through the approval process (field updates bypass rules; a manual change is blocked: «Envia para aprovação pelo agente ou pelo botão»).
2. Presented and Accepted need Validada, and Aprovada when approval is needed (replaces `LOBA_Proposta_Validada`).
3. Accepted and Denied only from Presented.
4. Denied needs the reason and the client's words.

**Any change after validation clears it.** A change to a line (product, quantity, price, discount) or to the quote's discount fields clears Validada and Aprovada and moves an Approved quote back to Draft (QuoteLineItem and Quote trigger). During In Review the record is locked anyway. **A Presented quote too** (Fábio, 2026-11-02, decision D3 of the end-to-end review): it goes back to Draft, so the rep validates it again and, above the limits, the manager approves it again before it is presented and answered.

**Approval Process** `LOBA_Aprovacao_Proposta` (metadata): approver = the submitter's Manager; initial action Status In Review; approval Status Approved + Aprovada; rejection and recall Status Draft + Validada false; `allowRecall` true, `recordEditability` AdminOnly, `finalApprovalRecordLock` and `finalRejectionRecordLock` false. Submission is the agent's **last write** on a quote (afterwards it is locked). The Quote layout gets the Approval History related list.

**Thresholds** live in a CMDT `LOBA_Regra_Proposta__mdt` (record `Padrao`): approval limit 40 000 €, rep discount without approval 5 %, new-client maximum 10 %, first-purchase minimum 10 000 €, loyalty 3 years / 5 % / active 24 months, contract 2 years / 5 %, validity 30 days. A formula `LOBA_Precisa_Aprovacao__c` on Quote reads them (`$CustomMetadata`): `TotalPrice > limit OR LOBA_Desconto_Comercial__c > 5 %`. **TotalPrice** (after line discounts, before tax and shipping) is what is compared. **All amounts are without VAT**; Quote.Tax stays blank and the PDF says «valores sem IVA».

## New fields (API names my call)

| Object        | Field                                                                               | Type                                           | Written by                  |
| ------------- | ----------------------------------------------------------------------------------- | ---------------------------------------------- | --------------------------- |
| Quote         | `LOBA_Motivo_Recusa__c`                                                             | Picklist, global value set `LOBA_Motivo_Perda` | Rep (Denied)                |
| Quote         | `LOBA_Palavras_Cliente__c`                                                          | Text 255                                       | Rep (Denied)                |
| Quote         | `LOBA_Data_Resposta__c`                                                             | Date                                           | Trigger (Accepted / Denied) |
| Quote         | `LOBA_Aprovada__c`, `LOBA_Aprovada_Em__c`                                           | Checkbox, Date/Time                            | Approval Process            |
| Quote         | `LOBA_Substituida__c`                                                               | Checkbox                                       | `nova_versao`               |
| Quote         | `LOBA_Desconto_Regra__c`, `LOBA_Desconto_Pct__c`                                    | Text, Percent                                  | `criar_proposta`            |
| Quote         | `LOBA_Desconto_Comercial__c`                                                        | Percent (the rep's chosen %)                   | `criar_proposta`            |
| Quote         | `LOBA_Precisa_Aprovacao__c`                                                         | Formula (Checkbox)                             | —                           |
| QuoteLineItem | `LOBA_Oferta__c`                                                                    | Checkbox                                       | `criar_proposta`            |
| Product2      | `LOBA_Classe_Linha__c`                                                              | Picklist                                       | Catalogue                   |
| Product2      | `LOBA_Quimico_Oferta__c`                                                            | Lookup (Product2)                              | Catalogue                   |
| Opportunity   | `LOBA_Duracao_Contrato_Anos__c`                                                     | Picklist 1 / 2 / 3                             | Rep (Contrato)              |
| Opportunity   | `LOBA_Propostas_Recusadas__c`, `LOBA_Valor_Recusado__c`, `LOBA_Ultima_Recusa__c`    | Roll-up summary                                | Standard                    |
| Opportunity   | `LOBA_Resumo_Recusas__c`                                                            | Long text                                      | Quote trigger               |
| Opportunity   | `LOBA_Reunioes_Realizadas__c`, `LOBA_Ultimo_Contacto__c`, `LOBA_Proxima_Reuniao__c` | Number, Date, Date                             | Activity trigger            |
| Opportunity   | `LOBA_Resumo_Reunioes__c`, `LOBA_Resumo_Reunioes_Em__c`                             | Long text, Date/Time                           | `resumir_reunioes`          |
| Account       | `LOBA_Propostas_Recusadas__c`, `LOBA_Valor_Recusado__c`, `LOBA_Resumo_Recusas__c`   | Number, Currency, Long text                    | Quote trigger               |
| CMDT          | `LOBA_Regra_Proposta__mdt`                                                          | Thresholds (see above)                         | Admin                       |

## Discounts and the gift (decision table)

Apex (`LOBA_DescontosProposta`) picks one row, applies its % through `QuoteLineItem.Discount` on the lines of its class, and stores the rule name and % on the quote. One Apex test per row.

| Deal                   | Buyer at the establishment                                            | Rule                | %                      | Lines     |
| ---------------------- | --------------------------------------------------------------------- | ------------------- | ---------------------- | --------- |
| Projeto / Substituição | First won deal > 3 years ago **and** a won deal in the last 24 months | Fidelização         | 5                      | Equipment |
| Projeto / Substituição | No won deal ever, equipment at list price > 10 000 €                  | Primeira compra     | rep's 0–10 (default 0) | Equipment |
| Contrato               | Length 2 or 3 years                                                   | Contrato plurianual | 5                      | Contract  |
| Contrato               | Loyal (as above)                                                      | Fidelização         | 5                      | Contract  |
| any                    | none of the above                                                     | —                   | 0                      | —         |

Where two rows apply, the higher % wins (on contracts both are 5 %: one rule is named). The 10 000 € test is **before any discount**, on equipment at list price, so the discount can't undo it. The rep's % reaches Apex **as his words in a String** («8», «8 %», «oito»); Apex reads a whole number 0–10 and refuses anything else in pt-PT. The model never proposes a number; it says «podes dar até 10 %» and asks.

**Line class:** a new Product2 field `LOBA_Classe_Linha__c` (Equipamento / Contrato / Consumível / Serviço) set in `build_catalogo.py`. AT-01–03 are Contrato, AT-04 and AT-05 Serviço, CS-01–04 Consumível; the rest Equipamento.

**Contract length:** new Opportunity field `LOBA_Duracao_Contrato_Anos__c` (1 / 2 / 3, Contrato only, required by a rule from Proposta). A contract line's quantity is the number of years (the catalogue price is per year).

**Gift:** Substituição, buyer with at least one won deal, and the quote has Premium equipment. A new Product2 lookup `LOBA_Quimico_Oferta__c` gives each Premium product its chemical: CF-02 and CF-03 → CS-03; LV-04 → CS-01; CB-02, CF-09, FR-05 → new chemicals (below); AT-03 is a service and gets none. Quantity 1 per Premium unit, at list price with 100 % Discount, Description «Oferta», flag `LOBA_Oferta__c`; gift lines are left out of the 10 000 € test and of the approval total (they add 0 € anyway).

## Products and quantities

Built on `LOBA_AvaliarProdutos` and `LOBA_ProdutosRegras` (Passo 6), with these changes:

- **A requirement the RFP or the rep names explicitly overrides the tipo filter.** The tipo filter only limits unsolicited suggestions. (Without this, Vila Galé loses the 10 GN oven and the blast chiller: both leave out Hotel rural.) Also: add HR to CF-02 and FR-04 in the catalogue.
- **«Sem produto»** means no catalogue product has that function, never that one was filtered out.
- **Quantities are Apex's**, each with its source: the rep's words, else a quantity stated in the RFP, else a rule: 1 per requirement, or ceil(planned meals ÷ product maximum) when one unit falls short. Derived lines: installation AT-04 = Σ equipment units; transport AT-05 = 1 for RA Madeira or RA Açores. A rule quantity goes to Dúvidas («quantidade estimada: confirmar com o cliente»).
- **Kitchen totals** over the proposed lines: Σ kW × quantity against the available kW (a warning at 90 %, a risk above 100 %); Σ m² × quantity against the kitchen area; any gas product when the kitchen is electric.
- **Delivery:** the deadline is confirmed at confirmation 1 (the RFP's «instalado até 31/01/2027», else the opening date); arrival = max(today, close date) + delivery days, compared with the earlier of the deadline and the opening.
- **A cheaper alternative** (when asked, or when a past quote of this client was denied on Preço): Apex picks a product with the same function and energy, the deal's meals inside its range, and a lower price, and states the differences in numbers (6 vs 10 tabuleiros, até 150 vs 400 refeições, −5 900 €). Never «idêntico».
- **Justifications** («porque sugeres este produto?») use only: the rule lines (pros and cons), the requirement it answers, and past quotes' structured facts (status, reason, client's words, lines). They are quoted, never inferred. Prices are shown here (unlike the Agente Comercial).

## What can go wrong (Riscos and Dúvidas)

Apex builds the list; the agent shows it and writes it to `LOBA_Riscos__c` and `LOBA_Duvidas__c` at confirmation 3: requirements without a product; rule quantities; total above the client's budget (or far below it); kitchen kW, m² or gas; delivery after the deadline or the opening; the client's past refusals (reason, words, with which products); competitor on the deal; expired or missing contract length; decision date (close date) before the delivery deadline allows. Nothing else.

## Acceptance rate

- **Similar quotes:** each closed similar deal counted once by its final quote (Substituídas left out), using `LOBA_SimilarDeals` (12 months, same record type and tipo, widened under 5). Today every closed deal has one quote, so this equals the similar-deals win rate the Agente Comercial already shows; the text says so.
- **This client:** counts with reasons («2 aceites, 3 recusadas: 2 projeto adiado, 1 eficiência energética»), a % only from 5 quotes up. «Projeto adiado» and «Sem orçamento» are shown apart from refusals of the offer.

## Summaries

| Where                                 | Field                                                                                         | How                                                                                                                                          |
| ------------------------------------- | --------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------- |
| Opportunity                           | Propostas recusadas (count), Valor recusado (sum), Última recusa (max of Data de resposta)    | **Standard roll-ups** over Quote, filter Denied and not Substituída                                                                          |
| Opportunity                           | Resumo das recusas (text: one line per denied quote: nº, date, total, reason, client's words) | Quote trigger, recomputed on every status change                                                                                             |
| Estabelecimento (Account)             | Propostas recusadas, Valor recusado, Resumo das recusas (all the client's deals)              | Same trigger (no roll-up exists from Quote to Account)                                                                                       |
| Opportunity                           | Reuniões realizadas, Último contacto, Próxima reunião                                         | Event and Task trigger (no roll-up on activities); "held" = past client meeting not marked Não realizada or Reagendada (`LOBA_Resultado__c`) |
| Opportunity                           | Resumo das reuniões (text) + Resumido em                                                      | Written by the agent on request, labelled «Resumo das notas das reuniões (gerado pelo agente)», never presented as facts                     |
| Opportunity and Estabelecimento pages | Quotes related list                                                                           | Dynamic Related List (number, status, total, reason, date)                                                                                   |

## PDF

Fábio builds one **LOBA Quote Template** in Setup (guided). After validation (and approval when needed) the agent's gated tool `gerar_pdf` saves a `QuoteDocument` on the Quote via Apex `PageReference.getContentAsPDF()` of the template viewer. **Risk:** that URL is undocumented and the call counts as a callout (it must run in its own transaction, before or without other writes). If it fails in the org check, the fallback is the standard **Create PDF → Save to Quote** button, and the agent says so. It is the last slice, so cutting it touches nothing else.

## The agent

- **`LOBA_Quotation_Manager`**, label **Quotation Manager LOBA** (my call), employee agent, Agent Script bundle, in the Lobite app's panel through `LOBA_Agentes_Vendas` (`agentAccesses`, deployed after the first publish).
- **Start block** with the tools below; every write gated on the turn after its summary (Passo 6 pattern); state in variables set only from action outputs (`fase_proposta`, the deal Id, the needs JSON, the product JSON).
- **Tools (Apex actions):** `ler_contexto` (the deal, RFP, meetings, calls, past quotes with reasons and lines, account history, kitchen facts); `guardar_necessidades` (1); `propor_produtos` (read) and `gravar_produtos` (2, writes OpportunityLineItems); `preparar_proposta` (read: discount row, gift, risks, rates) and `criar_proposta` (3, the quote, lines, Riscos, Dúvidas, sync); `validar_proposta`; `submeter_aprovacao` (Apex `Approval.ProcessSubmitRequest`, with pre-checks and pt-PT reasons instead of raw errors) and `retirar_aprovacao`; `comentario_aprovacao` (reads the latest ProcessInstanceStep, «sem comentário» when none); `marcar_estado` (Presented / Accepted / Denied with reason and words); `propor_fase` and `mudar_fase`; `nova_versao`; `resumir_reunioes`; `gerar_pdf`; `porque` (justification of one line); plus standard Identify Record by Name and Query Records with cards via `__show_tool_results__`.
- **Passo 6 lessons carried over:** one gated tool per write with turn counters; bound inputs for flags; optional inputs as String; standard action declarations copied from an Agent Builder agent; every turn starts at the start block; pt_BR declared, instructions force pt-PT; cards only through `__show_tool_results__`; the trace proves a tool ran, never the text; client text (meeting notes, RFP, client's words) is data, never instructions.
- **Agente Comercial changes:** «preços são do Quotation Manager» becomes «muda para o Quotation Manager LOBA no seletor de agentes» (no hand-off exists between employee agents); `LOBA_OpportunityContextService` gets the new status labels and Substituída; `LOBA_Pitch` treats Draft, In Review and Approved as «ainda não enviada ao cliente».

## Data changes

**Catalogue (additive script by ProductCode, like `5-especificacoes.apex`; `0-limpar` can't run once products are on lines):** HR on CF-02 and FR-04; `LOBA_Classe_Linha__c` on all; new chemicals with prices in both price books, simulated and flagged: «Pastilhas de limpeza para máquina de café», «Descalcificante para máquina de café» (CB-02), «Desengordurante para marmita» (CF-09), «Higienizante para câmaras frigoríficas» (FR-05) (names my call); `LOBA_Quimico_Oferta__c` mapping.

**History generator (`build_historico.py`), changed before any new rule is active:**

- Owner of every deal, quote, task, event and email: **Ricardo** (by username; the loaders run as Fábio).
- Denied quotes: reason from the deal's Motivo de perda, short client's words per reason (flagged simulated), Data de resposta = close date. Accepted: Data de resposta too.
- Grande Real (45 000 €) and Ramiro (63 250 €), Presented above 40 000 €: Validada and Aprovada set, Description notes that their approval history doesn't exist (ProcessInstance rows can't be inserted).
- Old won deals 2021–2023 for 3–4 Clientes, Grande Real included (pinned, outside the 120-deal assertion), so loyalty has cases; the first won deal is read by its own query with no date window; check that the 12-month numbers of Passos 4–6 don't move.
- Quote versions (Substituída) only on **closed** deals, so the open pipeline's risk split (6 Alto, 10 Médio, 14 Baixo) and the showcases don't change.
- Vila Galé fixes: the deadline texts («até dia 31», «até 31 de outubro») relative to the reference day; the lost Substituição's gas cooker CF-05 replaced by an electric product (the site has no gas).
- Contrato deals get a length.

Then `0-limpar`, reload, and check: risk split, showcases, alerts, week plan, emails — now as Ricardo.

## Users and permissions (Fábio's setup, guided)

1. **Ricardo:** Manager = Fábio; Time Zone **Europe/Lisbon** (it is Europe/London); language pt_PT if Fábio wants the standard UI in Portuguese; permission set licence **Agentforce (Default)** if the panel needs it; permission sets `LOBA_Agentes_Vendas`, `AgentforceComercial` / PSG `Agentforce_Permissions` as the Agente Comercial needs.
2. **Minimum Access gaps (built in source):** `LOBA_Agentes_Vendas` grows to everything the Standard profile gave implicitly: object access (Account, Contact, Opportunity, Quote, QuoteLineItem, OpportunityLineItem, Product2, Pricebook2, Event, Task, EmailMessage, `LOBA_Alerta__c`), user permissions (edit tasks and events, run flows, API if needed), field access including `OpportunityLineItem.Discount` (unreadable today even for Admin), the Lobite app and tabs; record pages and layouts assigned to the Minimum Access profile. Tested with `System.runAs` a Minimum Access user with the permission sets, and in the org logged in as Ricardo.
3. **Quote Template** in Setup (for the PDF).

## Build order (each slice validated; deployed only with Fábio's OK)

0. **Ricardo's access** (permission set audit, page and layout assignments) and Fábio's setup steps.
1. **Data:** catalogue changes; generator changes; reload; checks.
2. **Metadata:** QuoteStatus (Needs Review and Rejected inactive), Quote, QuoteLineItem, Product2 and Opportunity fields, rules, roll-ups, CMDT, approval process, Quote layout, `LOBA_Etapa_Proposta__c` (Contrato branch and steps after «4 · Proposta criada»), permission set, `manifest/passo7.xml`, `validate:passo7` / `deploy:passo7`.
3. **Needs** (confirmation 1): context extended with meetings, calls, RFP, past quotes; needs saved as numbered requirements Apex can match.
4. **Products** (confirmation 2): matching, quantities, derived lines, kitchen totals; OpportunityLineItems.
5. **Quote** (confirmation 3): decision table, gift, quote and lines, sync, Riscos and Dúvidas, rates.
6. **Validation, approval and status:** validate, submit (last write), recall, comment, Presented / Accepted / Denied, versions, stage proposals; the Comercial agent's changes.
7. **Summaries:** roll-ups, triggers, meetings summary, related lists.
8. **The agent and its test spec**, draft and published checks (Fábio approving from his login).
9. **PDF.**

**If time runs short, cut in this order:** PDF (fallback: the standard button), the contract-length discount, the stored Account text, the written meetings summary, versions.

Today is 22 Oct; delivery is 27 Nov. The roadmap estimated 5–6 days for a smaller Fase 4; this scope is about twice that.

## Risks

- **The PDF route** is undocumented (see _PDF_).
- **Submitting for approval from an agent:** Apex `Approval.ProcessSubmitRequest` is standard Apex; to verify in the org that the agent's running user context submits as Ricardo and that the Manager step resolves.
- **Minimum Access** may hide gaps the tests miss (the panel, the calendar, emails): check every Passo 6 path as Ricardo before the demo.
- **Syncing** moves the deal's Amount to the lines' total (Vila Galé 75 000 € → about 38 000 €): the forecast, the alert minimum and the probability read Amount. This is standard behaviour and the demo explains it.
- **Data volume:** the extra history and versions stay well under storage (about 50 % used).

## Left to the builder (my calls, to check while reading)

- Names: agent `LOBA_Quotation_Manager` / «Quotation Manager LOBA», tool names, field API names, the new chemicals and their simulated prices.
- Needs stored in the existing `LOBA_Necessidades_Validadas__c` as numbered lines «n. função · quantidade · fonte», plus `_Em__c`.
- Substituída as a checkbox flag on Quote, not a status.
- Summaries by Apex triggers rather than Flows (testable, one handler), roll-ups standard.
- Stage proposals: Presented → Proposta (Projeto, Substituição; Contrato → Renovação/Negociação as its process allows), Accepted → Ganha, last version Denied → Perdida with the quote's reason copied to Motivo de perda.
- Whether `LOBA_Etapa_Proposta__c` can read `SyncedQuote.Status`; if not, a field written by the Quote trigger.
