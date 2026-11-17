# Assistente Comercial LOBA · Fase 1 no sandbox `agentsdev`

Rebuild of the Agente Comercial on LOBA's own Salesforce model (decided by Fábio on 2026-11-17, plan approved the
same day with all 11 recommendations). Target: sandbox `agentsdev` of LOBA production
(`https://lobacx--agentsdev.sandbox.my.salesforce.com`, CLI alias `loba`). Sales rep for tests and demo:
`fabio.lobatico26@loba.com.agentsdev`. Deadline for Phase 1: Friday 2026-11-20. The 27 November academic demo stays
on Lobite.

**Rule: add, never overwrite LOBA components.** Everything here is new (`LOBA_AC_*`, `LOBA_Config_Org__mdt`,
`LOBA_Assistente_Comercial*`) or a new custom field; the clash check of 2026-11-17 found no `LOBA_*` component in the
sandbox. Nothing in `force-app` is deployed to the sandbox except the three fields listed below.

## What Phase 1 has

| Agent tool                                                                    | Apex                                                                     | What it does                                                                                                                                                |
| ----------------------------------------------------------------------------- | ------------------------------------------------------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `cumprimentar`                                                                | `LOBA_AC_UtilizadorAtual`                                                | the rep's first name and the moment (day, holidays from Business Hours) for greetings                                                                       |
| `listar_oportunidades`                                                        | `LOBA_AC_ListarOportunidades` (new)                                      | open deals by period, ordered by value, close date or the stage's probability; «Por fase», total, forecast weighted by `Opportunity.Probability`; cards     |
| `resumo_negocio`                                                              | `LOBA_AC_ResumoNegocio` (new)                                            | one deal: stage and days in it, value, close, next step, decision-maker and other roles, last and next contact, last client email, synced quote, «Falta: …» |
| `emails_por_responder`                                                        | `LOBA_AC_EmailsPorResponder`                                             | client emails to answer, most urgent and important first                                                                                                    |
| `estado_semana`, `registar_resultado`, `preparar_reagendamento` / `reagendar` | `LOBA_AC_EstadoSemana`, `LOBA_AC_RegistarResultado`, `LOBA_AC_Reagendar` | «Como vai a minha semana?», meeting results, moving what was missed                                                                                         |
| `preparar_registo` / `criar_registo`                                          | `LOBA_AC_CriarTarefa`                                                    | tasks, meetings and logs from the rep's words, after his OK                                                                                                 |
| `abrir_registo`, `consultar_registos`, `contar_registos`                      | standard actions                                                         | find, query and count other records                                                                                                                         |

Not in Phase 1: week plan, pitch and practice, risk and estimated probability, account summary, signals, products
(Phase 2: deal analysis and risk; Phase 3: proposals assistant).

### How it adapts to LOBA

The org's own words live in **Custom Metadata `LOBA_Config_Org__mdt`** (read by `LOBA_AC_Config`, with the same
defaults in code):

| Record                                                                  | Value                                                                     |
| ----------------------------------------------------------------------- | ------------------------------------------------------------------------- |
| `Etapa_Qualificar` / `Etapa_Demo` / `Etapa_Proposta` / `Etapa_Negociar` | Discovery / Demonstration / Proposal / Closing                            |
| `Tipos_Registo`                                                         | Greenfield;Brownfield;Outros (the pipeline lists only these record types) |
| `Papel_Decisor`                                                         | Decisão final (the contact role of the decision-maker)                    |
| `Campo_Valor`                                                           | Total_Price__c (the deal value; when it is empty or 0, Amount)            |
| `Tipo_Cliente`                                                          | Customer (Account Type of an existing client)                             |
| `Horario_Empresa`                                                       | LOBA Portugal (Business Hours whose holidays the agent respects)          |

Changing a value is a deploy of that record (or Setup → Custom Metadata Types → LOBA Configuração da org → Manage
Records). Key stages for email urgency = Proposta + Negociar.

### Where the code comes from

`loba-sandbox/` is a separate package directory (`sfdx-project.json`). Its classes are copies of the Lobite classes,
renamed `LOBA_X` → `LOBA_AC_X`, with these changes: stages, decision-maker role, client type and Business Hours from
the config; no Account record types or establishment type (accounts are found by name, labelled by Industry and
city); no risk level; the deal value from `Campo_Valor`. `LOBA_AC_Pesquisa` and `LOBA_AC_EmailSelector` name
`Total_Price__c` in their queries (static SOQL), so a different value field needs those two queries changed too.

Reused from `force-app` through the manifest (new custom fields in the sandbox, nothing overwritten):
`Activity.LOBA_Resultado__c`, `Activity.LOBA_Plano_Semana__c`, `Contact.LOBA_Canal_Preferido__c`.

## Deploy, step by step (Windows PowerShell, repo root)

```powershell
git fetch origin
git checkout claude/project-thread-scdo3c
git pull
sf org display --target-org loba    # must show lobacx--agentsdev
```

### 1. Business Hours «LOBA Portugal» (once)

Adds LOBA Portugal and its Portuguese holidays next to the sandbox's own hours ("Padrão" stays as it is).

```powershell
sf project retrieve start --metadata "Settings:BusinessHours" --target-org loba --output-dir clash-check
python -I scripts/loba-sandbox/fundir_sandbox.py clash-check force-app/main/default
sf project deploy start --metadata "Settings:BusinessHours" --target-org loba --wait 10
git checkout -- force-app/main/default/settings
```

The script prints «kept the sandbox's values, added …»; the standard value sets are «not in the sandbox retrieve»
and stay untouched. The last line puts Lobite's file back: never commit the merged one.

### 2. The three new fields, then validate and deploy the code

```powershell
npm run deploy:loba-campos   # the 3 new fields + permission set LOBA_AC_Campos, assigned to you
npm run validate:loba        # dry run with the 18 test classes; changes nothing
npm run deploy:loba
```

Why the first line: a field created by a deploy is hidden from every profile, the System Administrator included, until a
permission set gives it. The tests run as you and read those fields, so you need `LOBA_AC_Campos` before validating.
If `sf org assign permset` says it is already assigned, that is fine.

This is the first validate of this code in a real org: if it fails, copy the errors to the thread and I fix them.

### 3. Publish and activate the agent (Fábio runs these)

```powershell
sf agent validate authoring-bundle --api-name LOBA_Assistente_Comercial --target-org loba
sf agent publish authoring-bundle --api-name LOBA_Assistente_Comercial --target-org loba
```

Then Setup → Agentforce Agents → Assistente Comercial LOBA → Activate.

### 4. Permissions

```powershell
npm run deploy:loba-agente
sf org assign permset --name LOBA_Assistente_Comercial --name LOBA_Assistente_Comercial_Agente --on-behalf-of fabio.lobatico26@loba.com.agentsdev --target-org loba
```

`LOBA_Assistente_Comercial` gives the Apex actions, the config and the three fields; `LOBA_Assistente_Comercial_Agente`
gives the agent in the panel (it can only be deployed after the publish).

### 5. Demo data

```powershell
npm run data:loba
```

Removes the earlier demo records (only accounts whose Account Site is `[Demo Assistente Comercial]`) and creates 6
fictional client accounts, 9 contacts (`@exemplo.invalid`), 10 open deals (Greenfield, Brownfield, Outros), decision
makers, tasks, meetings (yesterday's without Resultado) and 4 client emails, all owned by the rep, with dates from the
day it runs. Run it again on demo day. Deals have Amount; if `Total_Price__c` is a formula of LOBA's inputs, it is
empty or 0 on them and the agent shows Amount.

## Try it (as the rep, Agentforce panel in Lightning)

- «Olá» → greeting by name, one question.
- «Quais são as minhas oportunidades deste trimestre?» → cards, «Por fase», total, weighted forecast.
- «Quantas oportunidades tenho em Proposal e quanto valem?»
- «Resume-me o negócio Atlântico · Sales Cloud e CPQ» (or «resume esta oportunidade» on its page).
- «Que emails devo responder primeiro?» → Marta Correia first (decision-maker, proposal stage, urgent).
- «Como vai a minha semana?» → asks about yesterday's meetings; «sim» / «não fui».
- «Liga à Sofia Antunes amanhã às 10h» → summary → «ok».
