# Prompt templates the agent can use

For whoever installs the agents in a client org and for whoever writes the client's agent script. It explains how a client lets the sales assistant run its own Prompt Builder templates, without the product knowing any of them.

Terms used here. **Prompt template**: a template made in Salesforce's Prompt Builder (a flex template takes free-text inputs). **Registered template**: a record of the Custom Metadata Type `LOBA_Modelo_Prompt__mdt` that names a prompt template and says when and how the agent may use it. **Input**: a value a template asks for, such as the notes of a visit.

## What it is for

A client usually has prompt templates of its own: a visit summary, a follow-up email, a briefing. The product cannot know them. This feature gives the agent one action, «LOBA AC Modelos de prompt» (`LOBA_AC_ModelosPrompt`), that does two things: it tells the agent which templates the client registered and what each one needs, and it runs one of them with what the user said. The action writes nothing; the template only generates text.

Only a registered, active template can run. The name the model sends is matched against the registered records and is never passed to the platform as it came, so a guessed name runs nothing.

**In Lobauto on 2026-11-25** no agent area uses this action yet. The four buttons (Pesquisar Empresa on the lead and the account, Sugestões on the lead, Sugerir Frota on the deal) call flows that call the client's two templates directly, and since version 7 the sales assistant's two lead areas call the same templates by name. The sample record `LOBA_Modelo_Prompt.Pesquisar_Empresa` is committed in the client repo and not deployed.

## How a client registers a template

One record of `LOBA_Modelo_Prompt__mdt` per template ("LOBA Modelo de Prompt" in Setup, Custom Metadata Types). The records are not part of the package: they belong to the client, as the settings do (`configuracao.md`).

| Field                            | Holds                                                                                                                                                                                                                         |
| -------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Label                            | What the agent calls the template, in the client's language                                                                                                                                                                   |
| Name (DeveloperName)             | Used as the template's API name when the next field is blank                                                                                                                                                                  |
| `LOBA_Modelo__c` (text 80)       | The prompt template's API name. Blank: the record's DeveloperName                                                                                                                                                             |
| `LOBA_Quando_Usar__c` (text 255) | One sentence, in the client's language, that tells the agent when to use it                                                                                                                                                   |
| `LOBA_Entradas__c` (long text)   | The inputs, one per line, as `Name=what it is`. `Name` is the template input's API name without the `Input:` prefix (a prefix written by mistake is removed). Letters, digits and `_`, starting with a letter; each name once |
| `LOBA_Ativo__c` (checkbox)       | On by default. Off: the agent neither lists nor runs it, and the record is left out of the self-check                                                                                                                         |

Worked example. A flex template `Resumo_Visita_Template` has two inputs, `Notas` and `Tom`. The record:

| Field                 | Value                                                                                      |
| --------------------- | ------------------------------------------------------------------------------------------ |
| Label                 | `Resumo da visita`                                                                         |
| Name                  | `Resumo_Visita`                                                                            |
| `LOBA_Modelo__c`      | `Resumo_Visita_Template`                                                                   |
| `LOBA_Quando_Usar__c` | `Usar depois de uma visita, para escrever o resumo para o CRM.`                            |
| `LOBA_Entradas__c`    | `Notas=o que se disse e decidiu na visita` and, on the next line, `Tom=formal ou informal` |
| `LOBA_Ativo__c`       | on                                                                                         |

To deploy it from the client repo, put it in `force-app/main/default/customMetadata/LOBA_Modelo_Prompt.Resumo_Visita.md-meta.xml` and list `LOBA_Modelo_Prompt.Resumo_Visita` in the manifest, the way the settings records are (`configuracao.md`, "Adding or changing a key").

## The action

One action, two modes. It answers one request at a time, in order. Every sentence it returns is a Custom Label (`traduzir.md`).

### Mode «listar» (also when the mode is blank)

Input: nothing else. Output: `sucesso` true, `quantidade` (how many active templates are registered) and `texto`, one line per template in label order:

`Resumo da visita: Usar depois de uma visita, para escrever o resumo para o CRM. Entradas: Notas (o que se disse e decidiu na visita); Tom (formal ou informal).`

With none registered: `sucesso` true, `quantidade` 0 and a sentence saying none is registered. A template without inputs reads «Sem entradas.», and that is a valid record.

### Mode «executar»

| Input      | Meaning                                                                                                                                                                              |
| ---------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `modelo`   | The template: its label, DeveloperName or API name, as the user wrote it, without case, accents or underscores. A part of a label (at least 3 letters) is enough if it fits only one |
| `entradas` | One input per line, `Name=value`. A value may contain «=» and may continue on the next lines, up to the next line that starts with another input's name and «=»                      |

Example: `modelo` = `resumo da visita`, `entradas` =

```
Notas=Gostaram da proposta.
Pediram prazo de entrega.
Tom=formal
```

Output on success: `sucesso` true, `texto` = exactly what the template returned, `modelo` = `Resumo da visita`, `quantidade`.

What it refuses (`sucesso` false, a sentence in `erro`, nothing runs):

| Case                                              | What comes back                                                                                    |
| ------------------------------------------------- | -------------------------------------------------------------------------------------------------- |
| No template named                                 | Asks which one                                                                                     |
| The name fits none                                | Says so and lists the available labels (or that none is registered)                                |
| The name fits several                             | `candidatos`, one label per line, so the user picks                                                |
| The record has an input line that cannot be read  | Says the record is badly registered, quotes the lines and asks for the administrator. Nothing runs |
| An input the record does not declare              | Names it and lists the declared ones. Text before the first input name is refused the same way     |
| A declared input missing or blank                 | Names the missing ones with what each is, so the agent asks the user for exactly those             |
| The platform fails (no permission, template gone) | `sucesso` false and the platform's own message                                                     |
| The template returns no text                      | A short refusal                                                                                    |

The agent script should list first (once per conversation is enough), ask the user for what is missing, and show the generated text as it came.

## What the rep needs

Salesforce's permission set **Prompt Template User**, next to `LOBA_Assistente_Comercial`. The template runs as the user. Without it the run is expected to fail, and the action then returns the platform's message; check it as the rep. `LOBA_Assistente_Comercial` gives the class and read access to the type.

## Checking a registered template

The self-check (`LOBA_AC_VerificarConfig`, «Verifica a configuração») reads the records and reports, with the record's name first, each active one that cannot work from its own data: no «when to use», or an input line without «=», with a name that is not letters, digits and `_` (for example `Notas do cliente`), or with a name written twice. A record with such a line is listed but **not run**: the action refuses it and asks for the administrator, so a template never runs without an input the client meant to require. A template that has no inputs has no lines, and that is fine. Its capabilities text says how many templates are registered and active («Usar modelos de prompt registados: N.»): unlike the other capability lines it is a count, not «sim/não», and it counts a badly registered record too.

It does **not** ask the platform whether the template exists, because there is no cheap way to. That is a manual check, once per template, as the rep: open Prompt Builder, preview the template with the same inputs; or ask the agent to run it. A wrong API name or input name shows as the platform's message in `erro`.

## Limits

- Free-text inputs only. A template that takes a record (an Opportunity, an Account) as input is not supported by this action.
- The records are read with a query, not with `getAll()`, which cuts a long text field to 255 characters; `LOBA_Entradas__c` may use its 5000. A test cannot insert a custom metadata record, so no test proves it: after the first deploy, register a template with more than 255 characters of inputs and list it.
- Every declared input is required. An optional input should be left out of the record.
- A line of a multi-line value that itself starts with a word and «=» (for example `prazo=30`) is read as an input name and refused as undeclared; write it on the same line as the rest or reword it. The refusal names the line.
- An input given twice in one request is refused.
- Matching is by name only; the model does not choose a template by what the user wants. The agent script uses `LOBA_Quando_Usar__c` (from the list) to choose.
- The generated text is shown as the template returned it. The action does not save it anywhere; saving is a separate step, with its own action and confirmation.
- The text sent to the template and the one it returns go through Salesforce's trust layer like any other prompt; the client's data policy for prompt templates applies.
- A scratch org has no prompt templates, so the package's tests replace the platform call. The real call was proven in a client org on 2026-11-25 (`Invocable.Action` `generatePromptResponse`, inputs as `Input:<name>`).
