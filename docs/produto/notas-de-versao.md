# LOBA Agentes · release notes

Newest first.

## 0.1.0 (released 2026-11-24, build 0.1.0.2)

Subscriber version `04tak000000xNBtAAM`, alias `LOBA Agentes@0.1.0-2`, built from the committed source and promoted on 2026-11-24. First install: Lobauto, the same day, over the contents deployed earlier. Build 0.1.0.1 (`04tak000000xN73AAE`) was the first beta and stays one.

### Contains

| Part                 | Items                                                                                                                                                                                        |
| -------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Sales assistant core | Classes `LOBA_AC_*`: pipeline lists, deal summary, emails to answer, week status, result registration and rescheduling, task and meeting creation, current-user greeting, with their tests.  |
| Read-only proposals  | Classes `LOBA_PR_*`: list proposals by the org's own status words, read one proposal, approval history.                                                                                      |
| Extra client fields  | Helper `LOBA_AC_CamposExtra`, driven by keys `Campos_Extra_Oportunidade` and `Campos_Extra_Proposta` (a long list continues in `_2` to `_5`). A field the rep cannot read is skipped.        |
| Config               | Custom Metadata Type `LOBA_Config_Org__mdt` (`LOBA_Valor__c` text 255, `LOBA_Numero__c`). Records are not shipped.                                                                           |
| Fields               | `Activity.LOBA_Resultado__c` (Realizada / Nao realizada / Reagendada), `Activity.LOBA_Plano_Semana__c` (text), `Contact.LOBA_Canal_Preferido__c` (Telefone / Email / WhatsApp / Presencial). |
| Access               | Permission sets `LOBA_AC_Campos`, `LOBA_Assistente_Comercial`, `LOBA_Assistente_Comercial_Equipa`, `LOBA_Leitura_Propostas`; custom permission `LOBA_AC_Ver_Equipa`.                         |

### Changed compared with the LOBA-sandbox line it came from

- Record-type fixes: no static `Opportunity.RecordType` reference, so the code compiles in an org whose opportunities have no record types.
- Neutral default: the record-type filter defaults to empty (no filter).
- New classes for reading proposals (`LOBA_PR_*`).
- New extra-fields helper and its two keys.
- One config test no longer assumes a record exists.

### Requirements

- Quote and Enhanced Email enabled in the org.
- Reps need Salesforce's permission set Prompt Template User, or the standard actions Draft or Revise Email and Summarize Record are silently dropped.
- Actions run as the rep in user mode: check the rep's field access during discovery (a query fails whole if one selected field is unreadable).
- The agent scripts are published per org; they are not in the package.

### Known limits

- Read-only for proposals: a request to create or change one is answered with one sentence.
- No quote building, discount, approval, PDF, risk or probability.
- The tests expect a clean org; in an org with its own validation rules they can fail (Lobauto: 151 of 224 pass).

### Tests

278 tests pass in a clean scratch org (lowest class coverage 79 %). Build coverage 93 %, coverage check passed.
