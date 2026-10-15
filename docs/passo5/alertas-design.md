# Passo 5 · Alert ladder for risky opportunities (roadmap Fase 2.3) — design

Status: **approved by Fábio and built** (2026-10-15); see _Built_ at the end. Plan: `docs/passo5/alertas-plano.md`. Built on the deployed risk engine (`docs/passo5/regras-risco.md`).

## Why

The LOBA slide for the Agente Comercial promises "alertas de oportunidades em risco": the agent detects that a 45 000 € opportunity has been quiet for 3 weeks and the decision-maker ignored the last 2 emails, and tells the sales rep what to do. The risk engine already finds these deals every morning; this step makes sure **someone acts on them**, and escalates when nobody does.

Success: in the demo, Grande Real turns Alto, the rep gets a bell notification with the slide's text, and if nobody acts, an email follows and then the manager is told. Afterwards the log shows how fast each alert was treated.

## Decided in chat with Fábio (2026-10-15)

1. The **sales rep (opportunity owner) is told first**, by bell notification.
2. Not treated after **6 hours** → "ALERTA" email to the rep. Not treated after **24 hours** → notification and email to the **manager** (the rep's Manager on the user record; Fábio creates a second user later for the demo).
3. Salesforce can't tell whether a notification or an email to a user was read, so the ladder measures **whether the rep acted**, not whether he saw it.
4. **Treated** = any one of these after the alert:
   - a completed call, meeting or email logged on the opportunity;
   - a next step scheduled: a task or meeting due in the next 7 days;
   - the stage changes, or the opportunity closes (Ganha, or Perdida with its reason);
   - the cause fixed: close date moved forward when it had passed, or a Decisor contact role added;
   - **"Marcar como tratado"** with a mandatory short note (work done outside Salesforce).
     Opening the opportunity or editing other fields does not count.
5. **Only Alto alerts.** Médio shows on the page, in list views and in the agent, without notifications.
6. **Every alert is logged** (new object, approved): sent, emailed, escalated, treated and how. It feeds a "time to react" metric.
7. **Delays are settings**, shortened to minutes for the demo.
8. The alert text follows the slide: score, reasons and a suggested next step, built from rules (not AI) in this phase.

From the approved rules document: only opportunities whose amount reaches the segment's **Valor mínimo alerta** (A 10 000 €, B 5 000 €, C 1 500 €) are alerted. With today's data that is Grande Real, Hotel Vila Galé Santa Cruz and Pousada de Viseu.

## Not in scope

No SMS or WhatsApp, no tracking of notification or email opens, no alerts for Médio, no AI-written text (the Agente Comercial adds that in Fase 3), no alerts on closed deals.

## How it works (my calls, to check)

### Log object `LOBA_Alerta__c` ("Alerta de risco")

Master-detail to Opportunity, so it follows the opportunity's sharing and is deleted with it (Passo 3 reloads stay clean).

| Field                                                                   | Type              | Content                                                                                                                                             |
| ----------------------------------------------------------------------- | ----------------- | --------------------------------------------------------------------------------------------------------------------------------------------------- |
| `LOBA_Estado__c`                                                        | Picklist          | Por tratar, Tratado, Encerrado (the deal left Alto or closed without action)                                                                        |
| `LOBA_Comercial__c`, `LOBA_Gestor__c`                                   | Lookup(User)      | Owner at alert time; his Manager                                                                                                                    |
| `LOBA_Score__c`, `LOBA_Motivos__c`, `LOBA_Texto__c`                     | Number, long text | Snapshot of the risk and the text sent                                                                                                              |
| `LOBA_Fase_No_Alerta__c`, `LOBA_Fecho_No_Alerta__c`                     | Text, Date        | Snapshot used to detect a stage or close date change                                                                                                |
| `LOBA_Email_Em__c`, `LOBA_Escalar_Em__c`                                | Date/Time         | When the email and the escalation are due (created + delay)                                                                                         |
| `LOBA_Email_Enviado_Em__c`, `LOBA_Escalado_Em__c`, `LOBA_Tratado_Em__c` | Date/Time         | What happened, when                                                                                                                                 |
| `LOBA_Como_Tratado__c`                                                  | Picklist          | Atividade registada, Próximo passo agendado, Fase alterada, Oportunidade fechada, Data de fecho corrigida, Decisor adicionado, Marcado como tratado |
| `LOBA_Nota__c`                                                          | Text area         | The rep's note (required for "Marcado como tratado")                                                                                                |
| `LOBA_Minutos_Reacao__c`                                                | Formula           | Minutes from alert to treated                                                                                                                       |

### Settings (new records in `LOBA_Regra_Risco__mdt`, like Valor mínimo alerta)

| Sinal                    | Limiar | Meaning                                                 |
| ------------------------ | ------ | ------------------------------------------------------- |
| Alerta email (minutos)   | 360    | Email after 6 h                                         |
| Alerta escalar (minutos) | 1440   | Manager after 24 h                                      |
| Alerta repetir (dias)    | 7      | A treated deal still Alto alerts again after 7 days     |
| Próximo passo (dias)     | 7      | A scheduled task or meeting counts if due within 7 days |

For the demo: set the first two to 2 and 5 minutes in Setup → Custom Metadata Types, then put them back.

### Flow of one alert

1. **06:30, daily batch** scores everything (built). When it finishes it starts **`LOBA_RiskAlertService`** (Apex, queued). For every open opportunity that is Alto, at or above its segment's minimum, with no alert _Por tratar_ and none treated in the last 7 days, it:
   - creates the `LOBA_Alerta__c` with the snapshot and the due times;
   - sends the bell notification `LOBA_Oportunidade_Em_Risco` to the owner (opens the opportunity);
   - sets `LOBA_Ultimo_Alerta__c` on the opportunity.
     It also closes (_Encerrado_) open alerts whose opportunity is no longer Alto or is closed.
2. **Record-triggered Flow on `LOBA_Alerta__c`** with two scheduled paths, at `LOBA_Email_Em__c` and at `LOBA_Escalar_Em__c`. Each path first calls the Apex action **"LOBA Verificar alerta"** (checks the treated rules and marks the alert Tratado with the time and how). If still _Por tratar_:
   - path 1: "ALERTA" email to the rep;
   - path 2: notification and email to the manager; if the rep has no manager, to the members of the public group **LOBA Gestores** (Fábio).
     Using a Flow here keeps the ladder visible in Setup for the presentation, and the scheduled paths fire on time, minutes included.
3. **"Marcar como tratado"**: quick action on the opportunity (screen flow): note required, marks the open alert Tratado.
4. **Treated detection** reads what already exists, no triggers: tasks and events on the opportunity created after the alert (completed, or due within 7 days), `OpportunityHistory` rows after the alert (stage or close date changed), and `OpportunityContactRole` with role Decisor created after the alert. The treated time is the earliest of these.

### Alert text (bell title and body, email body)

Built by `LOBA_RiskAlertService` from the risk reasons and the Passo 4 context:

> **Oportunidade em risco (Alto, 60)**: Grande Real Santa Eulália · Substituição de confeção · 45 000 €
> 23 dias sem atividade; o decisor (Rui Matos) não abriu os 2 últimos emails. Sugiro contacto telefónico direto: prefere chamadas a emails. Última compra há 8 meses, produto da mesma família.

Suggestion rules: emails ignored → contact by the decision-maker's preferred channel (or by phone when it is email); no decisor → identify the decision-maker; close date passed → confirm or move the close date; no activity → schedule contact this week. Purchase sentence when the account bought in the last 12 months.

### Page and reports

- Related list **Alertas de risco** on `LOBA_Oportunidade_Record_Page`, and the quick action button.
- Report **LOBA Relatórios / Alertas por estado e tempo de reação** (count by state, average minutes to treat).
- Permission set `LOBA_Agentes_Vendas`: read on `LOBA_Alerta__c`, edit of the note through the quick action.

### Prerequisites in Setup (Fábio)

- **Time zone:** Fábio's user is on America/Los_Angeles, so the 06:30 batch runs at 14:30 in Lisbon and Apex's "today" is Californian. Change to Europe/Lisbon (avatar → Settings → Language & Time Zone), then the batch is rescheduled.
- **Email deliverability:** Setup → Deliverability → Access level **All email** (Developer Edition often starts on "System email only").
- Second user with Fábio as Manager, when he creates it.

## Left to the builder

Class split and names beyond `LOBA_RiskAlertService` and "LOBA Verificar alerta", test structure, exact report layout, and the email's HTML.

## Built (2026-10-15)

| Piece             | Component                                                                                                                           |
| ----------------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| Alert log         | `LOBA_Alerta__c` (17 fields), related list **Alertas de risco** on the 3 Opportunity layouts, report type **LOBA Alertas de risco** |
| Settings          | `LOBA_Regra_Risco__mdt`: Alerta email 360 min, Alerta escalar 1440 min, Alerta repetir 7 dias, Próximo passo 7 dias                 |
| Daily step        | `LOBA_RiskAlertService.run()` via `LOBA_RiskAlertJob`, queued by `LOBA_RiskScoringBatch.finish` (06:30)                             |
| Text              | `LOBA_RiskAlertText` (slide wording, notification limits)                                                                           |
| Treated detection | `LOBA_RiskAlertCheck` (tasks, meetings, `OpportunityHistory`, current stage and close date, Decisor roles)                          |
| Ladder            | Flow **LOBA Escada de alertas** (2 scheduled paths) → action **LOBA Avançar alerta** (`LOBA_AvancarAlerta`)                         |
| Button            | **Marcar como tratado** (quick action + screen flow + `LOBA_MarcarAlertaTratado`), shown in the header only when the risk is Alto   |
| Notification      | Custom notification type **Oportunidade em risco**; group **LOBA Gestores** (Fábio is a member)                                     |
| Report            | **LOBA Relatórios / Alertas por estado e tempo de reação**                                                                          |

Tests: 118 in Passo 5 (41 for the ladder), 95.6 % coverage; Code Analyzer 0 high-severity findings.

Deviation from the design: the Flow does not send the email and notification itself. Each scheduled path calls one Apex action that checks, sends and stamps the alert, so the timing stays visible in Flow Builder and the logic is tested in Apex. The text of a same-family purchase reads "Comprou um produto da mesma família há 8 meses." (the last purchase of Grande Real is a consumables contract from September, so "Última compra há 8 meses" would be wrong).

### Checked in the org

With the delays set to 2 and 4 minutes, the daily step opened 3 alerts (Grande Real, Hotel Vila Galé Santa Cruz, Pousada de Viseu, the only Alto deals above their minimum) and sent the bell notification; both ladder steps then ran on all three (email to the rep, escalation to LOBA Gestores because Fábio has no manager). **Salesforce runs scheduled paths a few minutes late**: both steps, due at 16:07 and 16:09 UTC, ran at 16:13. Fábio confirmed he received the 3 bell notifications, the 3 ALERTA emails and the 3 escalations, so email from the Automated Process user works. The delays are back at 360 and 1440. The 3 alerts stay in the org as the first real ones (escalated, Por tratar).

### Demo

1. Setup → Custom Metadata Types → LOBA Regra de risco → Manage Records: set **Alerta · email ao comercial** to 2 and **Alerta · escalar ao gestor** to 10 (leave room for the scheduled-path delay).
2. Make sure the deal has no alert Por tratar (treat it, or delete its alerts), then in Anonymous Apex: `Database.executeBatch(new LOBA_RiskScoringBatch(), 200);` (scores, then opens alerts and notifies).
3. Show the bell, the alert in **Alertas de risco**, the email ~5 minutes later, then the escalation; or log a call to show the alert turning **Tratado** at the next step.
4. Put the delays back to 360 and 1440.

### Notes

- Deploys of the risk classes used to fail while the job **LOBA Risco diário** was scheduled ("This schedulable class has jobs pending"). Fixed on 2026-10-15: Setup → Deployment Settings → _Allow deployments of components when corresponding Apex jobs are pending or in progress_ is ticked.
- `LOBA_Agentes_Vendas.permissionset-meta.xml` is in `.prettierignore`: the XML plugin formats the content of `<flow>` elements as JavaScript and adds a `;`.
- Reloading Passo 3 deletes the alerts with their opportunities (master-detail).
