# Propostas mais completas: design and decisions

Source: Fábio's Claude Doc _Propostas mais completas — sugestões_ (19 November 2026, not in the repo). This file keeps what was decided on 20 November 2026 and where the design changed after reading the code. Plan: `propostas-completas-plano.md`.

## Scope

| # | Item | Status |
| --- | --- | --- |
| 1 | Payment plan per quote, shown on the PDF | Build now |
| 2 | Conta corrente on the client; the Quotation Manager checks it before proposing terms | Build now |
| 3 | Conditions per deal type (delivery, installation, warranty, contract terms) in custom metadata | Decide at the checkpoint of Tuesday 24 November |
| 4 | Extras (transport, delivery address, early-payment discount, trade-in, Contract record) | Not before 27 November |

Everything stays in Lobite (`force-app`). Fields and custom metadata only, no new records: almost no data storage.

## Fábio's decisions (20 November 2026)

| Decision | Value |
| --- | --- |
| Payment conditions | 30/70 (standard), 50/50, 100 % na adjudicação, 3 prestações 40/30/30, Mensal 6x, Mensal 12x |
| Default | Under 5 000 € (without VAT): 100 % na adjudicação; otherwise 30/70 |
| Monthly instalments | Only for Potencial A or B and a quote of 10 000 € or more |
| Needs the manager | Mensal 12x; payment at 60 days; a client whose credit is Bloqueado |
| Credit thresholds | Atenção with any overdue amount or more than 30 days overdue; Bloqueado above 90 days or over the limit |
| Showcase with an overdue balance | A Brasileira: 3 200 € overdue for 75 days |
| Overdue balance as a risk signal | No |
| Extras | None before 27 November |

## What changed from the document

1. **Approval for a payment condition is a checkbox, not a formula.** `Quote.LOBA_Precisa_Aprovacao__c` is a formula that reads the two limits of `LOBA_Regra_Proposta__mdt.Padrao`; a formula cannot look up a rule per condition or the client's credit. Apex writes `LOBA_Pagamento_Exige_Aprovacao__c` from the rules and the formula also reads it. The approval process, the flows and the validation rules stay as they are.
2. **A blank condition means the default.** The default depends on the quote's total, which is zero when the quote is created. So the picklist is filled only when someone chooses; while it is blank the plan is calculated with the default for the current total, segment and credit. The document's «validation refuses a quote with no condition» is therefore not needed.
3. **A Brasileira has no Conta-mãe.** The balance fields are on every Account; the legal entity is the Conta-mãe when there is one, otherwise the account itself. A Brasileira's balance is on the establishment, with a limit of 20 000 € so that its 12 050 € quote fits the available credit and the rule shown is «Atenção: no máximo 50/50».
4. **The rep's words for a condition are metadata.** `LOBA_Condicao_Pagamento__mdt.LOBA_Palavras__c` lists what a rep may say («3 prestações», «a pronto»), so another client changes records, not code.
5. **Left out:** the pitch line «regularizar o vencido» (the document calls it optional). The account summary shows the conta corrente.

## Rules

- **Plan.** A fixed condition is a list of percentages and moments; a monthly one is N equal instalments, the first at the adjudicação and the others every 30 days. Amounts are with IVA at 23 %; the last instalment takes the rounding difference, so the instalments always add up to the total with IVA.
- **Payment term.** 0, 30 (default) or 60 days from the invoice date.
- **Refused** (the rep gets the reason): a monthly condition for Potencial C, or under 10 000 €; a term that is not 0, 30 or 60.
- **Needs the manager** (the quote can be saved, then follows the existing approval path): Mensal 12x; 60 days; a condition the client's credit does not allow alone (Atenção: more than 50/50 upfront is fine, less is not; Bloqueado or a total above the available credit: anything but 100 % na adjudicação).
- **Default.** The standard for the total, moved to the first condition the client's credit allows: Atenção gives 50/50, Bloqueado or over the available credit gives 100 % na adjudicação. A default never needs the manager.
- **No balance data** (the «ERP» never synced): the rules treat the client as OK and the agents say there is no data, never «OK».
- **A change of condition or term on an Approved or Presented quote sends it back to Draft**, like a line or discount change (D3). Accepted and Denied quotes are frozen.
- The client's copy never shows the debt: only the payment plan it causes.
