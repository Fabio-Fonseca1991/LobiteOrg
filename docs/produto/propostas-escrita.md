# The proposals agent's writing engine

How the product creates and changes proposals (Quotes) in a client org. Written for whoever installs the agents in the next client or changes the engine. Status on 2026-11-24: the design is approved and its mechanisms are being proven (Step 0); no write action is built yet. This page grows with each step and says, per section, what is built.

Terms used here. **Preview**: a call that writes nothing and returns what would be written. **Save**: the call that writes. **Rehearsal** (`ensaio`): making an update inside a savepoint, reading the result, and rolling it back. **Token** (`pedido`): the opaque text a preview returns and the save takes. **The org's automation**: the client's own validation rules, flows, approval processes and Apex.

## The principle

The product knows the standard Quote; the client's org speaks for its own rules.

1. The product writes only standard things (Quote, QuoteLineItem at the price book's price, Status, StageName, the approval submit, recall and decision) plus the fields a client names in configuration. No client rule is copied into Apex.
2. The product's own guards are client-neutral: nothing is written on a closed deal; nothing outside the deal's price book; one request per call.
3. Every save runs in user mode inside a savepoint. When the org refuses, the action returns the org's own message and leaves nothing half-written.
4. After every save the action reads the records again and reports what the org's automation did.
5. What the org says comes first, rehearsal second. Where the org has a field that states a rule (for example "needs approval", "what is missing"), the action reads it (configuration keys `Campo_Precisa_Aprovacao`, `Campo_Falta_Proposta`). Where it has none, the action can rehearse an update. Rehearsal is switched on per client (`Previsao_Com_Ensaio`, off by default) and is never used on inserts, on acceptance or on stage moves: a rolled-back insert still uses up record numbers (quote, order, contract).

## Two kinds of write

| Kind                  | Actions                                                                                                                    | How it is confirmed                                                                                                                                                                                                                            |
| --------------------- | -------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Preview → yes → save  | Create, change lines or conditions, present, the client's answer, the deal update, a vehicle swap, the approver's decision | `modo = rever` writes nothing and returns `resumo` and `pedido`. `modo = gravar` takes only the `pedido` the agent script bound. The script runs the save itself, only on a word-for-word short yes, only in the turn right after the preview. |
| The request is the OK | Send for approval, recall, PDF                                                                                             | The user asked for exactly that; the tool is offered only in a turn after the proposal was shown.                                                                                                                                              |

The token names exactly what it will change and the state it saw: the record Id and its last-modified stamp; for an approval decision, the work item; for a vehicle swap, the line and its current vehicle. The save refuses a missing token, one for something else, or a state that changed since the preview.

When a save leaves one obvious next write (accepted → the deal's stage), it returns the next token, so a yes to the offer saves what was offered and nothing else.

## Mechanisms proven

Each row is an observation, not an assumption: what was run, where, and what it showed.

| #   | Question                                                                                  | How it was observed                                                                                                                                                                                                                                                                               | Result                                                                                                                                                                                                                                                |
| --- | ----------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | Does a savepoint rollback discard a record inserted and a job queued after the savepoint? | Scratch org, anonymous Apex (a real transaction, not a test), 2026-11-24: set a savepoint, insert an Account, queue the fixture job `LOBA_Fixture_Marca` (`test-fixtures/`, it inserts a marked Account when it runs), roll back, then queue a second job. Twenty seconds later the org was read. | **Yes.** Inside the same transaction, right after the rollback, the first job had no `AsyncApexJob` row. Afterwards only the second job existed (Completed) and only its marked Account; the rolled-back record and the rolled-back job left nothing. |
| 2   | Does a rollback restore governor limits?                                                  | Same run.                                                                                                                                                                                                                                                                                         | **No.** The queued-jobs count stayed at 1 after the rollback, and the email-invocations count stayed at 1. A rehearsal therefore costs limits like a save.                                                                                            |
| 3   | Is an email sent after the savepoint recalled by the rollback?                            | Same run: one email to an `.invalid` address after the savepoint.                                                                                                                                                                                                                                 | **Not observable** in a scratch org (delivery cannot be read back). Treated as unknown: an org whose quote automation sends email must be checked before rehearsal is switched on.                                                                    |

Still to observe in Step 0 (in the client org, inside a check-only test in user mode): what the platform answers to an approval submit by a non-owner, by an administrator and for a record outside the entry criteria; how a flow's custom error arrives wrapped; the whole journey as a rep and as an administrator.

## Fixtures

`test-fixtures/` is a source folder outside the package directory: it deploys to a scratch org with `sf project deploy start --source-dir test-fixtures --target-org <scratch org>` and is never part of a package version or of a client deploy.
