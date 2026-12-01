# LOBA Agentes · release notes

Newest first.

## 0.3.1 (not released yet)

### New

- Action `LOBA_AC_ApagarAtividade` (+ rules in `LOBA_AC_ApagarRegras`): the rep deletes one task or meeting of his own by asking; it shows a summary first and deletes only after a confirmation with the token. Refuses invitee copies, meetings with invitees (switch), recurring series, email tasks, done tasks, ended meetings and protected subjects. Settings `Capacidade_Apagar_Atividade` (on), `Apagar_Janela_Dias`, `Apagar_Assuntos_Protegidos`, `Apagar_Reuniao_Com_Convidados`, `Fuso_Horario`. The self-check lists the capability. New token kind `apagar` in `LOBA_PR_Pedido` (`LOBA_PR_Pedido.APAGAR`). 37 new labels `LOBA_AC_Apagar_*`, one for the capabilities line and three for the self-check's setting checks. The selectors the action needs are in `LOBA_AC_CalendarSelector`; `LOBA_AC_VerificarConfig` and `LOBA_AC_VerificarCapacidades` report the switch, the access (the Delete right on Task and Event) and an invalid `Fuso_Horario`; `LOBA_Assistente_Comercial` gives class access to the action.
- Action `LOBA_AC_ConsultarAgenda` («LOBA AC Tarefas e reuniões marcadas», read-only): the rep's open tasks and meetings not yet ended, of a day, a week, a client or all, numbered (at most 10, and the count), with a hidden list for the next number («apaga a 2»). Three new labels `LOBA_AC_Agenda_*`; `LOBA_Assistente_Comercial` gives class access to it and to `LOBA_AC_AgendaProcura`. Custom because the standard Query Records found none of a rep's tasks («my Tasks for tomorrow»: empty while he had one due the next day).
- The delete's search, now `LOBA_AC_AgendaProcura` and shared with the list: a task's hour is its reminder (`IsReminderSet`, `ReminderDateTime`, read by `LOBA_AC_CalendarSelector`), «task», «meeting» and «event» name the kind, and when the words find nothing a second, wider search looks again in the same records (kind and day words read as the kind and the day, filler words left out, an hour no longer leaves out a task when a day or a word still says which one; a meeting keeps its hour, an hour alone is never widened). Found on a live run on 2026-11-29: after «marca-me uma tarefa para amanhã às 9h00», «apaga a tarefa de amanhã» came with that hour and found nothing. The summary and the list show a task's reminder hour when it is on its due day (label `LOBA_AC_Apagar_QuandoTarefaHora`); the wider search also reads a week among the words («tarefas da próxima semana», «semana passada», «quinta da próxima semana») and «today»/«tomorrow», and words of a time that is not a day («feira passada») never widen it on their own; `LOBA_AC_ApagarRegras.weekOf` is public and reads «semana passada» and «para semana». Both actions look `Apagar_Janela_Dias` days around today.
- Lint rules R6b, R7b, R10 and R8 (the last extended) in `specs/conversas/lint_agent.py` prove that no tool holds a delete, that the script deletes only under a bare «sim» in the turn after the summary, and that the token and the candidates are hidden from the model.
- Guide `docs/produto/apagar-atividade.md` and the blocks to copy `docs/produto/modelos/blocos/apagar.md` (block 13: the list); step 7.6 of the migration guide points to them.
- Blocks 4b and 6b of the delete (agent script, per org): «apaga o 3» right after a numbered list is prepared by the script, and any other message right after a delete summary is handed back to the router by the script, instead of relying on the model (on one client's draft it skipped those steps in 5 of 19 and 5 of 6 runs). The prepare tool is not offered in a turn the script already prepared, and the script uses the list only when it was shown in the turn before (`itens_turno`). Proven on both clients' published agents on 2026-12-01, after a real summary (a list, «Apaga a N», then «Não», «Obrigado», «Sim senhor», «Ok», another subject, the emails; never a bare «sim»): 6 of 6 in each, nothing deleted.
- **The agent side is per org.** Agent Script agents are not packaged, so the package ships the action and its settings but not the script lines: each client adds them to its own sales agent by hand, following the guide. Two clients' scripts have it (proven on live runs on 2026-11-27); a rep without class access to the action has it silently dropped.

### Known limits

- «Apaga a N» right after the week status can point at an item its reply did not number: `LOBA_AC_EstadoSemana` keeps all its items in the hidden list, while its text numbers only some (on a client's published agent, «Apaga a 2» after a status that numbered one meeting prepared one of the two open tasks). The summary names the item and only a bare «sim» deletes. To fix: number the status's items as they are shown.
- The label `LOBA_AC_Apagar_ItemInexistente` says «Diz o número de um item da lista que te mostrei» also when the list shown was empty.

## 0.3.0 (released 2026-11-26, build 0.3.0.1)

Subscriber version `04tak000000xqfJAAQ`, alias `LOBA Agentes@0.3.0-1`, coverage 95 %, git tag `loba-agentes-0.3.0`. Built from the committed source, installed in a scratch org that held the same source unpackaged, then promoted and installed in Lobauto, all on 2026-11-26. Its source had been deployed in Lobauto on 2026-11-25 (`--source-dir loba-agentes`, 445 of 445 components), over the installed 0.2.0, and checked there as the rep the same evening: the task with a client's name now prepares the task on the right deal, and the prompt-template action answers that none is registered. No agent uses the prompt-template action yet.

### New

| Part             | Items                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| ---------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Prompt templates | The agent can run the client's own prompt templates. Custom Metadata Type `LOBA_Modelo_Prompt__mdt` (one record per template: API name, when to use it, inputs as `Name=what it is`, active; records are not shipped) and the action `LOBA_AC_ModelosPrompt` with the modes «listar» and «executar». Only registered, active templates run. The rep needs Salesforce's permission set Prompt Template User. Guide: `modelos-prompt.md` |
| Self-check       | `LOBA_AC_VerificarConfig` reports a registered template with no «when to use» or with an input line that is not `Name=description`, and says in its capabilities how many templates the agent can use. It does not check that the template exists in the org (manual check, in the guide)                                                                                                                                              |
| Access           | `LOBA_Assistente_Comercial` gives the new classes and read access to the new type. 17 new labels                                                                                                                                                                                                                                                                                                                                       |

### Fixed

- `LOBA_AC_CriarTarefa` takes a client's name sent in the contact slot as the client.

### Known limits

- Prompt templates with free-text inputs only; a template that takes a record as input is not supported. Every declared input is required.

### Tests

1 093 Apex tests pass in a clean scratch org (coverage 95 %, run `707RK0000BaiL5e` of 2026-11-25). The platform call that runs a template is replaced in the tests, because a scratch org has no prompt templates; it was proven by hand in the first client org the same day.

## 0.2.0 (released 2026-11-25, build 0.2.0.1)

The proposals agent now writes. Built on 2026-11-24 and 25 and fitted to its first client the same days. Subscriber version `04tak000000xnBBAAY`, alias `LOBA Agentes@0.2.0-1`, built from the committed source (`7141794`), installed over a scratch org that held the same source unpackaged, then promoted and installed in Lobauto, all on 2026-11-25.

### New

| Part                         | Items                                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| ---------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Write actions                | `LOBA_PR_Catalogo` (price book with stock), `LOBA_PR_CriarProposta`, `LOBA_PR_AlterarProposta`, `LOBA_PR_Aprovacao` (send, take back), `LOBA_PR_DecidirAprovacao` (the approver lists and decides), `LOBA_PR_EstadoProposta` (presented, accepted, refused with its reason), `LOBA_PR_Pdf`, `LOBA_PR_AtualizarNegocio` (stage and deal fields, won, lost), `LOBA_PR_AtivosNegocio` (the asset of each deal line, swap one). Each one: `propostas-acoes.md` |
| One contract for every save  | A review returns a summary and a token; the save takes only that token and refuses it when the record changed since. Design and proofs: `propostas-escrita.md`                                                                                                                                                                                                                                                                                             |
| The org speaks for its rules | Saves run as the user inside a savepoint; a refusal is shown in the org's own words; after a save the action reads back what the org's automation did                                                                                                                                                                                                                                                                                                      |
| Rehearsal                    | Optional (`Previsao_Com_Ensaio`): a review can make the update, read the real total or the refusal, and roll back                                                                                                                                                                                                                                                                                                                                          |
| Settings                     | New keys, all optional (`configuracao.md`, "Keys of the proposal-writing side") and `Resumo_Em_Lista` (answers as a list, for a panel that joins lines)                                                                                                                                                                                                                                                                                                    |
| Self-check                   | `LOBA_AC_VerificarConfig` compares the settings with the org and lists what the agent can do there, capability by capability                                                                                                                                                                                                                                                                                                                               |
| Access                       | Permission set `LOBA_Gestor_Propostas` (the write actions' classes)                                                                                                                                                                                                                                                                                                                                                                                        |
| Sentences as Custom Labels   | Every sentence of the new classes is a label (252), translatable in the client's org; tool `scripts/produto/rotulos.py` (`traduzir.md`)                                                                                                                                                                                                                                                                                                                    |
| Agent template               | `docs/produto/modelos/agente-propostas.agent` and its example values; `scripts/produto/gerar_agente.py` writes a client's script from them and checks it was not edited by hand                                                                                                                                                                                                                                                                            |
| Settings proposer            | `scripts/produto/propor_config.py` reads a client's org and drafts its settings for review                                                                                                                                                                                                                                                                                                                                                                 |
| Guide                        | `adaptar-a-um-cliente.md`: the questionnaire of a client's quote process, the values file, the checks                                                                                                                                                                                                                                                                                                                                                      |

### Upgrade from 0.1.0

1. Deploy or install the new version; nothing of 0.1.0 is removed or renamed.
2. Assign `LOBA_Gestor_Propostas` to whoever will write proposals through the agent.
3. Add the settings the client needs (none for an org with standard quotes) and run the self-check.
4. Generate the client's proposals agent from the template, validate, publish inactive, check, activate.

### Known limits

- The classes of 0.1.0 (the sales assistant and the proposal readings) and six foundation classes still carry their sentences in the code, not in labels; `traduzir.md` lists them.
- The sales assistant has no template yet: its script is still derived by hand from a reference.
- A review of a deal change lists the org's own fields as they are **before** the change, next to the values about to be written (a date the org filled shows beside the one the user gave).
- Not built: sending anything to a client, creating deals, cancelling an order, an approval process in which the sender chooses the approver.

### Tests

1 052 Apex tests pass in a clean scratch org, run one class at a time (coverage 95 %, run `707RK0000BafYKd` of 2026-11-25). The package build ran them again: status Success, coverage 94 %, coverage check passed. After the install in Lobauto the two live agents answered eight read-only questions as the rep with the org's data. In the first client org the conversation checks ran on the published agent as a rep and as the approver; results in `../lobauto/propostas-escrita-lobauto.md`.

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
