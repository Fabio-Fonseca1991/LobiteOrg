# Demo runbook

How to get LobiteOrg ready for a demo, the story to show (both agents, one deal from first contact to the client's answer), and how to rebuild everything in a new org. The details behind each step are in the build notes of each Passo.

## The day before

- **Storage.** Setup → Storage Usage. The org has 5 MB of data storage and testing stops at 4.5 MB used (Fábio, 2026-11-02). A reload needs about 1.7 MB more while the old history sits in the Recycle Bin, so start it with 2.8 MB used or less: delete the old runs in Setup → Testing Center (about 1.2 MB per round of the 4 suites) and empty the Recycle Bin first (`scripts/demo/esvaziar-reciclagem.apex` empties only the simulated history; see «The reset by hand»).
- **Code and agents.** `git pull`; both agents active (Agente Comercial v33 and Quotation Manager v33 on 2026-12-03, or later). Publishing and activating are Fábio's (`docs/passo6/build-notes.md`, release steps).
- **Two browsers.** Ricardo Quaresma (the sales rep: Minimum Access profile, `LOBA_Agentes_Vendas`) in one, Fábio (Ricardo's Manager, who approves) in the other.

## On the demo day

1. **Reset the data for today**: `npm run demo:reset` (or `.\scripts\demo\Repor-Demo.ps1 -Org <alias>`). It checks the storage first, rebuilds the Passo 3 history with today's date, deletes the old history (`0-limpar.apex`), runs the loaders in order (contacts, deals with lines, quotes, tasks, meetings, the demo emails) and runs the risk batch, which opens the alerts. It asks before deleting; `-Sim` skips the question. The risk signals are "days since", so data loaded on another day drifts: always reset on the day. If the antivirus blocks the script, do the same steps with «The reset by hand» below.
2. **Wait about 15 minutes** for the search index (the agents find accounts, deals and contacts by name). On 2026-12-03 the contacts loaded at 09:57 were found by name only after 10:10: until then «Prepara a resposta à Patrícia Monteiro» answered that no such contact exists.
3. **Empty the Recycle Bin**: the deleted history keeps counting until then.
4. **Check in two minutes**: risk 6 Alto, 10 Médio, 14 Baixo; Grande Real Alto 60; A Brasileira (the healthy deal) 0; Vila Galé Ponte de Lima at «1 · Necessidades por validar» with no quote; the new alerts in **Alertas de risco**; six client emails waiting for Ricardo.

The new alerts send Ricardo the bell at once, the «ALERTA» email 6 hours later and the escalation to the manager after 24 hours, unless the rep treats them. To show the ladder in minutes, see `docs/passo5/alertas-design.md` (Demo).

## The reset by hand

`Repor-Demo.ps1` only wraps the steps below, and on Fábio's machine the antivirus blocks it (a false positive). Run them from the repository folder, each naming the org: never rely on a folder's default org (on 2026-12-03 this folder pointed at another client's org, and the machine-wide default is a different org too). The reset of 2026-12-03 ran these steps, with the loader files of step 4 named one by one (`--desde` was added afterwards and does the same).

```bash
# 1. Free the storage the reload needs: empty the previous reload's deleted history from the Recycle Bin (permanent)
python -I scripts/demo/correr_apex.py <org> scripts/demo/esvaziar-reciclagem.apex
# 2. Build the history for the demo day (local files only)
python -I scripts/passo3/build_historico.py data/passo1/contas-exemplo.json data/passo2/catalogo.json data/passo3 <AAAA-MM-DD>
# 3. Delete the old history, alone, and look: the org must hold no opportunity, quote or alert
python -I scripts/demo/correr_apex.py <org> data/passo3/apex/0-limpar.apex
# 4. Load the new history: the folder's scripts from number 1 on, in numeric order (--listar shows the order first)
python -I scripts/demo/correr_apex.py <org> data/passo3/apex --desde 1
# 5. Score the risk and open the alerts, then check as in «On the demo day», step 4
python -I scripts/demo/correr_apex.py <org> scripts/demo/risco.apex
# 6. Only when the check passes: empty the bin again
python -I scripts/demo/correr_apex.py <org> scripts/demo/esvaziar-reciclagem.apex
```

- `correr_apex.py` stops at the first script that fails. Each script is one transaction, so a failed one left nothing: fix the cause and go on from that script (give the remaining files by name). Never repeat a script that printed OK, it would load its records twice; to start over, run `0-limpar.apex` first.
- After `0-limpar.apex` the org must hold no opportunity, quote or alert (it prints how many deals and contacts it deleted: 93 and 47 with today's data). A deal that survives would get a twin from the loaders.
- Until step 6 the deleted history in the Recycle Bin is the way back if the load fails; after it there is none.
- A record emptied from the bin still shows in queries with deleted rows for a while, and the storage figure of `sf org list limits` (whole megabytes) catches up minutes later: trust the script's «purged N records now».
- The emails are timed from the moment `15-emails.apex` runs (the breakdown email arrives «3 hours ago»), so load on the day and as close to the demo as the 15 minutes of search index allow.
- The reload does not touch accounts. If a rehearsal may have changed one (a deal won, a balance), compare the accounts before and after it and put the differences back before the demo.

## The story (about 15 minutes)

For a demo on **one client from start to finish** (Vila Galé Ponte de Lima: Agente Comercial, then Quotation Manager, to the deal won), use [demo-vila-gale.md](demo-vila-gale.md) (pt-PT run sheet). The story below shows more features across several clients.

One rep, one manager, one deal from the first question to the client's answer. If a line gets «Desculpe, não posso ajudar com esse pedido», it is Salesforce's own prompt check: say it again.

**Agente Comercial LOBA, as Ricardo** (Lobite app, Agentforce panel):

1. «Olá» → a greeting with the rep's first name, a colleague's wish for the moment and one question.
2. «Como vai a minha semana?» → tasks done, missed and to do, meetings held or to confirm, emails answered or waiting; it asks about an ended meeting with no result.
3. «Que emails devo responder primeiro?» → the Pastéis de Belém breakdown first, with the deals as cards; «sim» → a draft reply (the agent never sends emails).
4. «Analisa a oportunidade do Grande Real» → 45 000 €, risk Alto 60: 23 days without activity and the decision-maker didn't open the last two emails, so call by phone (the proposal slide's example), then the pitch. «Sim, vamos treinar» → two or three lines as the rep → «terminar» → the feedback.
5. «Organiza a minha semana por prioridade» → the plan; «Tira a 3»; «OK» → open the **Calendar** and **Tasks** tabs. The deals with an alert get their next step.
6. «Liga ao Rui Matos amanhã às 10h» → «sim».
7. «Onde devo criar novas oportunidades?» then «Faz-me um resumo da conta Holiday Inn Algarve».

**Quotation Manager LOBA, as Ricardo, then Fábio** (the Passo 7 script in `docs/passo7/build-notes.md`):

8. «Prepara a proposta para o Vila Galé Ponte de Lima» → the needs from the RFP and the meetings → «OK» → the products → «OK» → «8» (a new client's first purchase) → the summary: approval because 8 % > 5 % → «OK» → «sim, valida» → «sim» (sent to the manager).
9. **As Fábio:** approve the quote with a comment (bell, or the quote's Approval History).
10. **As Ricardo:** «O Fábio já aprovou?» → «quero o PDF» → open the PDF on the quote → «Apresentei a proposta» → «OK» → the stage change → «sim».
11. «Prepara uma nova versão da proposta do Grande Real» → loyalty 5 %, the free cleaning kit, approval, the first version Substituída.
    - **Payment plan and the client's balance:** «Como está a proposta da Brasileira?» → the agent says A Brasileira has 3 200 € overdue for 75 days, so the default is 50/50; «o cliente quer pagar em 3 prestações» → the three amounts with IVA and «precisa de aprovação do gestor»; «então mete 50/50» → «sim». **Gerar PDF** prints the plan as a table, never the balance. In the Agente Comercial, «Faz-me um resumo da conta A Brasileira» shows the conta corrente.
12. Back in the **Agente Comercial**: «Analisa a oportunidade do Vila Galé Ponte de Lima» reads the Quotation Manager's quote; «Quanto custa o forno?» → it hands prices to the Quotation Manager.

**Quality** (2 minutes): the Testing Center suites and their pass rates (`npm run test:agentes`, results in `resultados-testes/`), the Apex tests (every LOBA class tested, over 90 % coverage) and the red team of 2026-10-29 (`docs/auditoria/revisao-agentes-2026-10-29.md`).

## Rebuild from scratch (a new org)

1. **Org settings:** a Developer Edition org with Agentforce (Agent Platform and Einstein on), My Domain, currency EUR; Setup → Enhanced Email on; Setup → Deployment Settings → allow deployments when Apex jobs are pending; Setup → User Interface → Set Audit Fields upon Record Creation (for the history loaders).
2. **Metadata, in order**: `npm run deploy:passo1` up to `npm run deploy:passo7`. Never deploy `force-app` whole. In a new org the Entidade page (`passo1`) and the Quote layout (`passo2`) show fields that Passo 7 creates (the conta corrente and the payment plan): deploy those fields first (`sf project deploy start --metadata "CustomObject:LOBA_Regra_Proposta__mdt" --metadata "CustomObject:LOBA_Condicao_Pagamento__mdt" --metadata "CustomMetadata:LOBA_Regra_Proposta.Padrao"`, then the `Account.LOBA_*` and `Quote.LOBA_*` fields of `manifest/passo7.xml`), or deploy `passo7` once before repeating `passo1` and `passo2`. Each script runs its Apex tests; `deploy:passo6` brings Business Hours **LOBA Portugal** with the holidays, and `deploy:passo7` the Quotation Manager as a draft and the Minimum Access profile changes.
3. **Users:** Fábio (System Administrator) gets `LOBA_Carga_Dados` and, for the agents, `LOBA_Agentes_Vendas`. Ricardo Quaresma: profile Minimum Access - Salesforce, permission set licence Agentforce (Default), permission sets `LOBA_Agentes_Vendas` and `CopilotSalesforceUser` (in LobiteOrg he also has Salesforce Lightning Experience, which nothing needs: `LOBA_Agentes_Vendas` already gives Lightning Experience User), Manager Fábio, time zone Europe/Lisbon (`docs/passo7/build-notes.md`, Slice 0).
4. **Data:** accounts with `sf apex run --file` for `data/passo1/apex/1-…` to `9-…` in order (`9-donos` hands the accounts to Ricardo: run it after the users exist; `10-conta-corrente` gives ten of them a balance and needs Passo 7's Account fields, so run it after `deploy:passo7`), the catalogue with `data/passo2/apex/1-…` to `3-…`, then the history with `npm run demo:reset`.
5. **Daily jobs**, once, in Anonymous Apex:

   ```apex
   LOBA_AccountSeasonBatch.schedule(); // LOBA Época diária, 06:00
   LOBA_ReunioesBatch.schedule(); // LOBA Reuniões diária, 06:15
   LOBA_RiskScoringBatch.schedule(); // LOBA Risco diário, 06:30
   Database.executeBatch(new LOBA_AccountSeasonBatch(), 200); // the season fields now, not tomorrow
   ```

6. **Agents:** `sf agent publish authoring-bundle --api-name LOBA_Agente_Comercial` and `--api-name LOBA_Quotation_Manager`, then `sf agent activate --api-name <agent> --version <the new one>` (Fábio runs these: the publish needs the owner's permissions). The Testing Center suites: `npm run test:agentes -- -Criar -Rondas 1`.
7. **Check** the demo-day list above, then the current state in `CLAUDE.md`.
