# Como vai a minha semana? · design (Passo 6, 2026-10-21)

Status: approved by Fábio on 2026-10-21; built and live in version 15 the same day (see `build-notes.md`). Asked by Fábio on 2026-10-21; the approach (an outcome field on events, the agent asks about unconfirmed meetings) agreed the same day.

## Intent

A sales rep asks the Agente Comercial «Como vai a minha semana?» and gets a short status of his week so far: how many tasks, meetings and client emails he has done, and what he missed. The agent offers more detail on any of the three, then offers the next step for what was missed: a follow-up task, rescheduling a meeting, or answering an email. The rep sees what slipped this week and fixes it in the same conversation.

## Definitions (Fábio)

- **Missed task:** due this week (today or before) and not completed.
- **Missed meeting:** not attended. Salesforce records no attendance on events (checked 2026-10-21: no status field on Event; invitee Status is the reply to the invitation), so events get a new field, **Resultado**, and the agent asks.
- **Missed email:** a client email still unanswered (the existing rule of «LOBA Emails por responder»).

## Goals

1. «Como vai a minha semana?» (and «como correu a semana?», «o que me falta esta semana?») answers with counts and the misses, in a few lines.
2. Past meetings without a Resultado show as «por confirmar», and the agent asks about them one message at a time («Estiveste na visita à Cervejaria Ramiro na terça?»); the answer is saved in Resultado.
3. For what was missed, the agent offers the next step: a follow-up task (existing «LOBA Criar tarefa»), rescheduling a meeting (new), answering an email (existing draft, never sent).
4. Details on request: the list of tasks, meetings or emails behind each count.

## Non-goals

- No automatic attendance (no check-in, GPS or calendar sync; Salesforce Maps and Consumer Goods «Visit» need licences the org doesn't have).
- No manager view of the team; only the rep's own week.
- No sending emails; no deleting tasks or events, except one task or meeting of the rep's own, only after his «sim» (added 2026-11-27: `LOBA_ApagarAtividade`, see the build notes).

## Anti-goals (a failure even if it works)

- Calling a meeting «falhada» when the rep simply didn't record it: without a Resultado it is «por confirmar», never «missed».
- Saving a Resultado or moving a meeting without the rep's explicit yes in the turn after the summary (the same write gate as the other writes).
- A wall of text: the first answer fits on a phone screen.

## The week

The current week, Monday to now (Lisbon time). On a Saturday or Sunday, the week that just ended. Done and missed only look at items due up to now; the rest of the week is «ainda por fazer» (a count only).

## What counts

| Item                                                                                 | Done                                                    | Missed                           | Still to do                                                 |
| ------------------------------------------------------------------------------------ | ------------------------------------------------------- | -------------------------------- | ----------------------------------------------------------- |
| Task (owned by the rep, due this week)                                               | Completed                                               | Due before today, not completed  | Due today or later                                          |
| Meeting (rep's event this week, linked to a client: account, opportunity or contact) | Ended, Resultado «Realizada»                            | Ended, Resultado «Não realizada» | Not ended yet («Reagendada» counts as rescheduled, neither) |
| Meeting without Resultado, ended                                                     | —                                                       | —                                | «Por confirmar» (asked about)                               |
| Client email (received this week)                                                    | Answered (Replied, or the rep reached the sender later) | Still unanswered                 | —                                                           |

Emails received before this week and still unanswered are counted separately («e mais N de semanas anteriores»), so an old backlog doesn't hide this week's work.

## The field (standard way)

`LOBA_Resultado__c` on Activity (Event and Task share Activity fields, like `LOBA_Plano_Semana__c`), a picklist: **Realizada**, **Não realizada**, **Reagendada** (API names without accents, labels with them, as the project's other picklists). On the Event layout and in `LOBA_Agentes_Vendas` (read and edit). Reps can also set it on the event record.

## The agent

- **New action «LOBA Estado da semana»** (Apex, read-only): the counts and the lists for the week, with Ids, in the project's text-line style («TAREFA FALHADA …», «REUNIÃO POR CONFIRMAR …», «EMAIL POR RESPONDER …»). Reuses `LOBA_EmailsPorResponder.pending` for emails. No standard action computes this.
- **Recording a Resultado:** prepared, then saved after the rep's yes (turn-gated, like Criar tarefa). A meeting marked «Não realizada» leads to the offer to reschedule.
- **Rescheduling («LOBA Reagendar», new write, prepared then confirmed):** the day and time in the rep's words (`LOBA_DataHora`), with the same clash and holiday warnings as Criar tarefa. A missed meeting: a new event on the new date (same subject, client, contact and links, Resultado empty) and the old one marked «Reagendada», so the history stays. A missed task: its due date moves to the new day.
- **Follow-up task and email draft:** the existing tools (Criar tarefa; the reply draft, never sent).
- **Cards:** the meetings and tasks behind a detail request come as record cards (`__show_tool_results__`, at most 5), as the opportunity lists do since version 14.

## Decided by me (to check)

1. **Rescheduling a meeting creates a new event and marks the old one «Reagendada»** (the history stays and the new date is asked about when it passes); rescheduling a task just moves its due date.
2. **Only meetings linked to a client count** (an account, opportunity or contact), so a lunch or a personal block is never asked about.
3. **Saving Resultado and rescheduling use custom Apex** with the existing confirmation pattern, not the standard «Update Record» action: the standard action would make the model fill a Datetime from «quinta às 10h» itself, which `LOBA_DataHora` already does reliably in Lisbon time with warnings.
4. **The optional inference (option 3 of 2026-10-21) left out of the first cut:** a past meeting followed by a log on the same deal is still «por confirmar», with a hint («registaste uma nota depois»). Easy to add later.
5. **One question at a time** about unconfirmed meetings, at most 3 per status answer, the oldest first.
6. A new agent version (15) only after the draft and published checks; Apex tests for the counts, the week edges (Monday, weekend, holidays) and each write.

## Left to the builder

The exact Portuguese wording of the lines, the test data (reuse `LOBA_TestDataFactory`), how the actions are split between classes, and the routing phrases.
