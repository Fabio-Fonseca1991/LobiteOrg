# Alert ladder (Fase 2.3) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** When a deal turns Alto, notify its rep, email him after 6 h and escalate to his manager after 24 h unless he treated it, and log every alert.

**Architecture:** After the 06:30 risk batch, a queued Apex job closes/creates `LOBA_Alerta__c` records and sends the bell notification. A record-triggered Flow with two scheduled paths (at `LOBA_Email_Em__c` and `LOBA_Escalar_Em__c`) calls one Apex action that checks whether the alert was treated and, if not, emails the rep or escalates. "Treated" is read from existing records (tasks, events, `OpportunityHistory`, contact roles) or set by the "Marcar como tratado" quick action.

**Tech Stack:** Apex (API 67.0), Custom Metadata, record-triggered and screen Flows, Custom Notification Type, Lightning record page.

**Spec:** `docs/passo5/alertas-design.md` (approved by Fábio 2026-10-15). Rules and scores: `docs/passo5/regras-risco.md`.

## Global Constraints

- API 67.0; every component `LOBA_` prefix; labels, picklist labels, texts and errors in pt-PT; picklist API names ASCII.
- Classes declare sharing; queries `WITH USER_MODE` unless the class runs as the Automated Process user (Flow scheduled paths), then `WITH SYSTEM_MODE` with a comment saying why.
- Tests: `Assert` only, `should…_When…` names, data from `LOBA_TestDataFactory.createShowcases()`; no class over 500 lines.
- Deploy only through `manifest/passo5.xml` / `npm run validate:passo5` / `deploy:passo5`; never `force-app` wholesale.
- Delays from `LOBA_Regra_Risco__mdt`: `Alerta email (minutos)` 360, `Alerta escalar (minutos)` 1440, `Alerta repetir (dias)` 7, `Próximo passo (dias)` 7.
- Only Alto, open, amount ≥ the segment's `Valor mínimo alerta` (A 10 000, B 5 000, C 1 500 €).
- Code Analyzer: 0 severity 1–2 findings on new classes.

## Review Focus

1. **The daily job runs twice in a day** (scheduled + manual): no second alert for a deal that already has one _Por tratar_ → test in Task 4.
2. **Amount blank** on an Alto deal: no alert, no error → test in Task 4.
3. **A send fails** (inactive owner, deliverability off): the other alerts still get created and stamped; the failure is logged → test in Task 5 (inactive manager fallback) and try/catch per send.
4. **Very long opportunity name**: notification title ≤ 250 and body ≤ 750 characters → test in Task 2.
5. **Rep and manager are the same person, or the group includes the rep**: one notification and one email per person → recipients as a `Set<Id>`, test in Task 5.

---

### Task 1: Data model and settings

**Files:**

- Create: `objects/LOBA_Alerta__c/LOBA_Alerta__c.object-meta.xml` (label "Alerta de risco", plural "Alertas de risco", Name auto number `ALR-{0000}`, `ControlledByParent`, reports on) and fields:
  `LOBA_Oportunidade__c` (Master-Detail Opportunity, relationship `LOBA_Alertas`, label "Alertas de risco"), `LOBA_Estado__c` (picklist `Por tratar` default / `Tratado` / `Encerrado`), `LOBA_Comercial__c`, `LOBA_Gestor__c` (Lookup User), `LOBA_Score__c` (Number 3,0), `LOBA_Motivos__c`, `LOBA_Texto__c` (Long text 32768), `LOBA_Fase_No_Alerta__c` (Text 40), `LOBA_Fecho_No_Alerta__c` (Date), `LOBA_Email_Em__c`, `LOBA_Escalar_Em__c`, `LOBA_Email_Enviado_Em__c`, `LOBA_Escalado_Em__c`, `LOBA_Tratado_Em__c` (Date/Time), `LOBA_Como_Tratado__c` (picklist `Atividade registada`, `Proximo passo agendado` = "Próximo passo agendado", `Fase alterada`, `Oportunidade fechada`, `Data de fecho corrigida`, `Decisor adicionado`, `Marcado como tratado`), `LOBA_Nota__c` (Long text 2000), `LOBA_Minutos_Reacao__c` (formula `IF(ISBLANK(LOBA_Tratado_Em__c), NULL, ROUND((LOBA_Tratado_Em__c - CreatedDate) * 1440, 0))`).
- Create: 4 `customMetadata/LOBA_Regra_Risco.Alerta_*.md-meta.xml` records (values in Global Constraints, Peso 0, Ativo).
- Create: `notificationtypes/LOBA_Oportunidade_Em_Risco.notiftype-meta.xml` (label "Oportunidade em risco", desktop and mobile).
- Create: `groups/LOBA_Gestores.group-meta.xml` ("LOBA Gestores").
- Modify: `permissionsets/LOBA_Agentes_Vendas` — read `LOBA_Alerta__c` and its fields; class access `LOBA_MarcarAlertaTratado`, `LOBA_CalcularRisco`; flow access `LOBA_Marcar_Alerta_Tratado`.
- Modify: `manifest/passo5.xml`.

- [ ] Step 1: `npm run validate:passo5` → Succeeded (Task 1 metadata + existing classes, existing tests pass).
- [ ] Step 2: Commit.

### Task 2: Alert text

**Files:** Create `classes/LOBA_RiskAlertText.cls`, test `LOBA_RiskAlertTextTest.cls`. Modify `LOBA_RiskScoringService.cls` (Result gains `signals`).

**Interfaces:**

- Produces: `LOBA_RiskScoringService.Result.signals : List<String>` (fired `LOBA_RiskRules.SIGNAL_*`, heaviest first).
- Produces: `LOBA_RiskAlertText.Message LOBA_RiskAlertText.build(LOBA_OpportunityContext context, LOBA_RiskScoringService.Result risk, Date today)`; `Message { String title; String body; }`.

- [ ] Step 1: tests (Grande Real-like context: Alto 60, 23 days, emails ignored, Rui Matos, Telefone, same-family purchase 245 days ago, 45 000 €):
  - `title == 'Oportunidade em risco (Alto, 60)'`
  - body line 1 `<opp name> · 45 000 €`
  - body contains `23 dias sem atividade; o decisor (Rui Matos) não abriu os 2 últimos emails.`
  - body contains `Sugiro contacto telefónico direto: prefere chamadas a emails.`
  - body contains `Comprou um produto da mesma família há 8 meses.`
  - no decisor → `Identifica o decisor e regista-o na oportunidade.`; close date passed → `Confirma ou atualiza a data de fecho.`; only no-activity → `Agenda um contacto esta semana.`
  - channels: WhatsApp → `Sugiro uma mensagem por WhatsApp: prefere WhatsApp a emails.`; Presencial → `Sugiro uma visita: prefere o contacto presencial a emails.`; Email or blank → `Sugiro contacto telefónico direto: os emails não estão a resultar.`
  - 300-character name → title ≤ 250, body ≤ 750.
- [ ] Step 2: run, fail. Step 3: implement (fact phrases per signal in weight order joined by `; `; one suggestion per signal, the email one replaces the no-activity one). Step 4: run, pass. Step 5: commit.

### Task 3: Treated detection

**Files:** Create `classes/LOBA_RiskAlertCheck.cls` (`inherited sharing`, `WITH SYSTEM_MODE`: runs as Automated Process), test `LOBA_RiskAlertCheckTest.cls`.

**Interfaces:**

- Produces: `Map<Id, LOBA_RiskAlertCheck.Treatment> LOBA_RiskAlertCheck.findTreatments(List<LOBA_Alerta__c> alerts)` keyed by alert Id, only treated ones; `Treatment { Datetime treatedAt; String how; }` (`how` = `LOBA_Como_Tratado__c` API value). Alerts need `Id, CreatedDate, LOBA_Oportunidade__c, LOBA_Fase_No_Alerta__c, LOBA_Fecho_No_Alerta__c`.
- Produces: `Integer LOBA_RiskAlertCheck.markTreated(List<LOBA_Alerta__c> alerts)` — updates the treated ones (Estado `Tratado`, time, how), returns how many.

- [ ] Step 1: tests on the Comercial showcase with an alert created 1 h ago (`Test.setCreatedDate`): completed task after → `Atividade registada`; open task due in 3 days → `Proximo passo agendado`; open task due in 10 days → not treated; past meeting after → `Atividade registada`; stage changed → `Fase alterada`; closed won → `Oportunidade fechada`; close date moved when it had passed → `Data de fecho corrigida`, moved when not passed → not treated; Decisor role added → `Decisor adicionado`; task created before the alert → not treated; two actions → earliest wins.
- [ ] Step 2–4: fail, implement (one query each: Task, Event, OpportunityHistory, OpportunityContactRole, Opportunity), pass. Step 5: commit.

### Task 4: Daily alerts

**Files:** Create `classes/LOBA_RiskAlertService.cls`, `classes/LOBA_RiskAlertJob.cls` (Queueable), test `LOBA_RiskAlertServiceTest.cls`. Modify `LOBA_RiskScoringBatch.finish` to `System.enqueueJob(new LOBA_RiskAlertJob())`.

**Interfaces:**

- Consumes: Task 2 `build`, Task 3 `markTreated`, `LOBA_RiskScoringService.score`, `LOBA_RiskRules.setting`.
- Produces: `LOBA_RiskAlertService.Summary LOBA_RiskAlertService.run()` → `Summary { Integer treated; Integer closed; Integer created; }`.

- [ ] Step 1: tests (rules from `LOBA_RiskTestData` + the 4 alert settings): Comercial saved as Alto → 1 alert `Por tratar`, `Email_Em = CreatedDate + 360 min`, `Escalar_Em + 1440`, text stored, `LOBA_Ultimo_Alerta__c` set; run twice → still 1; Alto with blank amount → none; Alto below minimum → none; treated alert 3 days ago and still Alto → none, 8 days ago → new one; open alert on a deal no longer Alto → `Encerrado`; batch finish enqueues the job.
- [ ] Step 2–4: fail, implement, pass. Step 5: commit.

### Task 5: Ladder steps and Flow

**Files:** Create `classes/LOBA_AvancarAlerta.cls` (invocable "LOBA Avançar alerta", `with sharing`, system-mode reads/writes: runs as Automated Process), test `LOBA_AvancarAlertaTest.cls`, `flows/LOBA_Escada_Alertas.flow-meta.xml`.

**Interfaces:**

- Produces: `@InvocableMethod List<Response> avancar(List<Request>)`; `Request { Id alertaId; String passo; }` with passo `Email` or `Escalar`; `Response { String resultado; }` = `Enviado`, `Tratado`, `Encerrado`, `Ja enviado`.
- Flow: record-triggered after-save on create of `LOBA_Alerta__c`; scheduled path `Email` at `LOBA_Email_Em__c` + 0 minutes and `Escalar` at `LOBA_Escalar_Em__c` + 0 minutes, each one action call.

- [ ] Step 1: tests: Email on a `Por tratar` alert → 1 email invocation, `Email_Enviado_Em` set, `Enviado`; treated meanwhile → no email, `Tratado`; Escalar with a manager → manager notified/emailed, `Escalado_Em` set; no manager → members of `LOBA Gestores`; rep is in the group → one email per person; `Encerrado` alert → nothing.
- [ ] Step 2–4: fail, implement (email: `SingleEmailMessage` to user Id, `saveAsActivity false`, subject `ALERTA: oportunidade em risco · <name>` / `ALERTA escalado: <rep> não tratou · <name>`, body = stored text + record link; each send in try/catch), pass.
- [ ] Step 5: deploy; in the org set the two delays to 2 and 5 minutes, run `LOBA_RiskAlertService.run()`, check Grande Real's alert gets `Email_Enviado_Em` then `Escalado_Em` and the email arrives; put the delays back. If the Automated Process user can't send email, stop and report (fallback: org-wide email address).
- [ ] Step 6: commit.

### Task 6: "Marcar como tratado" and the page

**Files:** Create `classes/LOBA_MarcarAlertaTratado.cls` + test, `flows/LOBA_Marcar_Alerta_Tratado.flow-meta.xml` (screen: required note → action → result message), `quickActions/Opportunity.LOBA_Marcar_Tratado.quickAction-meta.xml`. Modify `flexipages/LOBA_Oportunidade_Record_Page` (action in the header, visible when `LOBA_Risco_Nivel__c` = Alto) and the 3 Opportunity layouts (related list `LOBA_Alerta__c.LOBA_Oportunidade__c`: Name, Estado, Score, Como tratado, Tratado em).

**Interfaces:** `@InvocableMethod List<Response> marcar(List<Request>)`; `Request { Id opportunityId; String nota; }`; `Response { String mensagem; }` — `Alerta marcado como tratado.` / `Esta oportunidade não tem alertas por tratar.` / `Escreve uma nota.`

- [ ] Step 1: tests: open alert + note → `Tratado`, `Marcado como tratado`, note saved; no open alert → message; blank note → message, nothing changed; Standard User with `LOBA_Agentes_Vendas` can mark an alert on a deal he can see.
- [ ] Step 2–4: fail, implement (opportunity read in user mode, alert update in system mode), pass. Step 5: commit.

### Task 7: Report, run in the org, docs

**Files:** Create `reportTypes/LOBA_Alertas.reportType-meta.xml`, `reports/LOBA_Relatorios/LOBA_Alertas_Estado.report-meta.xml` (Summary by Estado: count, average Minutos de reação). Modify `docs/passo5/alertas-design.md` (status), `docs/passo5/regras-risco.md`, `CLAUDE.md`, memory.

- [ ] Step 1: `npm run deploy:passo5`; add Fábio to LOBA Gestores; run `LOBA_RiskAlertService.run()` → alerts for Grande Real, Vila Galé Santa Cruz, Pousada de Viseu only.
- [ ] Step 2: Code Analyzer, docs, commit, push, PR link.
