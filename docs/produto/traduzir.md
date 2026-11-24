# The agents' sentences as Custom Labels

For whoever writes product code, and for whoever installs the agents in an org that does not work in Portuguese. Status on 2026-11-24: the convention and the tool exist, and the proposal-writing classes use labels from their first line. The classes written before that date still carry their sentences in the code; they are converted before the 0.2.0 release (the list is at the end).

Terms used here. **Label**: a Salesforce Custom Label, a named text a package ships and an org can translate. **Sentence**: any text a user can read in an agent's answer.

## Why

A sentence written inside a class can only be changed by changing the class. A label can be translated in the client's org (Setup, Translation Workbench) without touching the package, and Salesforce gives each user the text in his own language.

## The rules

| Rule                                                                                                                                                        | Why                                                                                                                                            |
| ----------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------- |
| Every sentence a user can read is a label of the package, read with `System.Label.<name>`                                                                   | So it can be translated                                                                                                                        |
| A label is added with `python -I scripts/produto/rotulos.py add NAME "value" "short description"`, never by editing the file                                | The script keeps the file sorted, refuses what the platform would change or refuse, and takes a lock, so several people can add labels at once |
| The name is `LOBA_<area>_<meaning>`: `LOBA_PR_` for proposals, `LOBA_AC_` for the sales assistant, then the class's short name, then what the sentence says | One glance says where a label is used                                                                                                          |
| A label is a whole sentence, or a whole fragment with its parameters as `{0}`, `{1}`, filled with `String.format`                                           | Word order changes between languages; pieces glued together in code cannot be translated                                                       |
| A label never depends on a space at its start or end                                                                                                        | The platform removes them. Separators such as « · » are punctuation and stay in the code                                                       |
| A literal apostrophe in a label with parameters is written twice                                                                                            | `String.format` reads a single one as a quote                                                                                                  |
| The language of a label is `pt_PT`                                                                                                                          | It is the language the sentences are written in; a user in another language gets it until a translation exists                                 |
| A test compares with the label (`System.Label.<name>`, formatted with the test's own values), not with the sentence typed again                             | So the test also passes in an org that translated the label                                                                                    |

`python -I scripts/produto/rotulos.py check` compares the labels with the classes: a label that is used and does not exist is an error; one that exists and is not used is listed.

Observed in the scratch org on 2026-11-24: a `pt_PT` label deploys and keeps its accents; a user whose language is `en_US` gets the Portuguese text while no translation exists; `String.format` fills `{0}` and `{1}`, and an apostrophe inside a value passed as a parameter needs no doubling.

## What a label cannot do

- **The names and descriptions of the actions and of their inputs and outputs** stay in the code. The platform takes only fixed text there.
- **What the agents understand** stays Portuguese: the words for days and hours («amanhã», «daqui a 2 dias», «10 e meia»), yes and no, the urgency words of an email. A second language needs its own reader for those, not a translation.
- **The agent scripts** are written per client, in that client's language.
- **The client's own texts** (its validation messages, its field labels, its picklist values) are the client's and already follow the user's language.

## Still to convert

The classes of version 0.1.0 (the sales assistant and the proposal readings) and the foundation classes of the writing engine (`LOBA_PR_Pedido`, `LOBA_PR_Erros`, `LOBA_PR_CamposEscrita`, `LOBA_PR_CamposValor`, `LOBA_AC_VerificarConfig`, `LOBA_AC_VerificarCampos`). In two passes: the code first, with the existing tests left as they are, so their typed sentences prove that nothing changed; then the tests, so they compare with the labels.
