# The proposals agent's actions, one by one

For whoever writes or adapts a client's agent script. It says, for each action of the proposals writing engine, what it does, what it takes, what it returns, what it refuses and which settings decide its behaviour. The design behind them (the principle, the token, the rehearsal, what was proven on the platform) is in `propostas-escrita.md`; the settings are in `configuracao.md`.

Terms used here. **Review**: a call with the mode «rever», which reads, writes nothing and returns a preview. **Token**: the output `pedido` of a review, an opaque text that a save takes back. **Save**: a call with the mode «gravar», which reads only the token. **Read-back**: the sentences at the end of a save that say what the org's own automation did (`LOBA_PR_Resultado`).

## What every action has in common

- It runs as the user, in user mode: sharing, object and field access, validation rules, flows and approval processes of the client's org all apply. The product copies none of the client's rules. When the org refuses, the answer is the org's own message and nothing is left written.
- It handles one request per call. A call with several requests answers each with «uma de cada vez».
- It finds its deal or proposal from words (a name, a number), an Id, or the record open on the user's page (`registoAberto`). When the words fit several deals it returns them in `candidatos`, one per line, and does nothing else.
- Outputs: `sucesso`, `erro` (a sentence for the user), `candidatos`, `resumo` (the preview, or what was done and the read-back) and the Ids and names of what it touched. `registos` holds the record cards the panel can show.
- Every sentence is a Custom Label (`traduzir.md`).

**Line breaks in the panel (`Resumo_Em_Lista`).** A panel that renders Markdown, such as Agentforce's, joins lines that follow each other into one paragraph: a ten-line review reaches the user as one block, and telling the model to write a list did not hold. With the setting `Resumo_Em_Lista` on, the write actions return every line of `resumo` as a list item («- ») and the closing «Diz só OK …» alone after a blank line (`LOBA_PR_Texto`); the model repeats a list as it is. Off by default: the text is plain lines. Found in Lobauto on 2026-11-25, on the first published version.

## The three ways an action writes

| Kind                  | Actions                                                                                                                                                       | How the script uses it                                                                                                                           |
| --------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------ |
| Reads only            | `LOBA_PR_Catalogo`; the modes «ver» of `LOBA_PR_AtivosNegocio`, «listar» of `LOBA_PR_DecidirAprovacao`, «mostrar» of `LOBA_PR_Pdf`                            | An ordinary tool                                                                                                                                 |
| Review, then save     | `LOBA_PR_CriarProposta`, `LOBA_PR_AlterarProposta`, `LOBA_PR_EstadoProposta`, `LOBA_PR_AtualizarNegocio`, `LOBA_PR_AtivosNegocio`, `LOBA_PR_DecidirAprovacao` | The model gets a tool bound to the mode «rever». The script keeps the token and runs the save itself when the user's next message is a plain yes |
| The request is the OK | `LOBA_PR_Aprovacao` (send, take back), `LOBA_PR_Pdf` with the mode «gerar»                                                                                    | A tool bound to the proposal read last, offered only in a turn after that proposal was shown                                                     |

The rules the script must follow, and the lint that checks them, are in `propostas-escrita.md`, «The script's safety layer».

## LOBA Catálogo de produtos (`LOBA_PR_Catalogo`)

The products a deal can take: the entries of the deal's own price book, with the price and, when the org keeps it, the units in stock. Nothing outside that price book is ever shown.

| Input                           | Meaning                                                                                            |
| ------------------------------- | -------------------------------------------------------------------------------------------------- |
| `oportunidade`, `registoAberto` | The deal                                                                                           |
| `procura`                       | Words of a name, a code or a family, in any order, without accents or case. Blank lists everything |
| `limite`                        | 20 by default, 50 at most; the rest is counted as «e mais N»                                       |

Outputs: `texto` (a header and one product per line), `total`, the deal's Id and name. Setting: `Campo_Stock_Produto` (blank: stock is never mentioned).

## LOBA Criar proposta (`LOBA_PR_CriarProposta`)

Creates a proposal with its lines on a deal, at the price of the price book.

| Input                           | Meaning                                                                                                                                     |
| ------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------- |
| `modo`, `pedido`                | «rever» or «gravar»; the token, read only by «gravar»                                                                                       |
| `oportunidade`, `registoAberto` | The deal                                                                                                                                    |
| `linhas`                        | Quantity and product in the user's words, separated by «;»: «3 produto A; 2 produto B». A line's own discount is written «@ 5 %» at its end |
| `condicoes`                     | «Label: value; Label: value», only fields listed in `Campos_Condicoes_Proposta`                                                             |
| `desconto`                      | A percentage for the whole proposal                                                                                                         |
| `nome`                          | Only when the user said one                                                                                                                 |

- **Refused in the review, with the reason:** the deal is closed; its record type or its stage does not take proposals (`Tipos_Registo_Com_Proposta`, `Etapas_Com_Proposta`); it has no price book; it already has a proposal waiting for an approval.
- **`etapaSugerida`:** filled when the stage is the only thing in the way, with the deal's Id. The template's script then asks `LOBA_PR_AtualizarNegocio` for that stage's review in the same answer (a `run` in the instructions, resolved again after the tool came back), so one yes moves the deal; the user asks for the proposal again after that.
- **A line that fits several products, or none:** the lines come back with a question and no token. Among several, a product whose code or name equals the words wins; otherwise one whose name holds the words as one phrase («Classe C 220 d» does not also pick «Classe E 220 d», though each of its words is somewhere in both).
- **The discount:** goes into `Campo_Desconto_Proposta` when the org names one; otherwise it becomes the discount of every line that has none of its own.
- **`linhas` blank and the deal has products:** the proposal takes the deal's own lines, as Salesforce's «New Quote» does (`LOBA_PR_CriarPropostaNegocio`): in the deal's order, each with the deal line's quantity, price, discount and description, under a sentence that says so; a price that is not the list price is shown next to it, and the total is after the discounts (the deal's product total). The discount is `Discount` when the user can read it, otherwise `100 × (1 − TotalPrice ÷ (Quantity × UnitPrice))` at two decimals. A line whose product or price book entry is inactive, or that the user cannot read, is named and left out; if none can go, the answer says so and gives no token. With `linhas` named, or a deal without products, nothing changes.
- **The save of those lines** writes the deal line's price (never any other than it or the list price), its description and exact quantity, and `QuoteLineItem.OpportunityLineItemId` when the user may write it; the token carries what it needs, and the save reads nothing more. The action has no rehearsal mode.
- **The preview** shows the lines, the conditions, the total, and `Aviso_Nova_Proposta` when the deal has other live proposals.
- **The save** never sets a status: the org's default applies. It answers with the proposal created and the read-back, including what the org says is missing (`Campo_Falta_Proposta`) and whether it needs an approval (`Campo_Precisa_Aprovacao`).

## LOBA Alterar proposta (`LOBA_PR_AlterarProposta`)

Changes a proposal that can still change: add or remove lines, a new quantity, a discount on a line, the conditions, the proposal's discount.

Inputs besides `modo`, `pedido`, `proposta` and `registoAberto`: `acrescentar` (as `linhas` above), `tirar` (words of the products), `quantidades` («product: quantity»), `descontosLinhas` («product: percentage»; 0 removes it), `condicoes`, `desconto` (0 removes it).

- **Refused:** the deal is closed; the proposal's status is not in `Estados_Proposta_Editavel` (the answer says that a new proposal is the way then).
- **A word that fits several of the proposal's lines, or none,** is a question, with no token.
- **The total in the preview:** the org's real one when `Previsao_Com_Ensaio` is on and the change only updates records that exist (the update is rehearsed inside a savepoint and rolled back); otherwise an estimate, and the preview says so.

## LOBA Aprovação da proposta (`LOBA_PR_Aprovacao`)

Sends a proposal for approval, or takes it back. No preview and no token: the user's request is the OK.

| Input                       | Meaning                                    |
| --------------------------- | ------------------------------------------ |
| `proposta`, `registoAberto` | The proposal                               |
| `modo`                      | «enviar» or «retirar»                      |
| `comentario`                | Optional; it stays in the approval history |

- The product never names an approval process and never writes a status to imitate one: the platform picks the org's process (`Approval.process`, as the user).
- **Refused before the platform is asked:** the deal is closed; the proposal already waits for an approval (the answer names who); its status is not editable; the org's own field says it needs no approval.
- **«No applicable process»:** the platform gives this one answer both when the proposal is outside what the approval accepts and when the user may not send it. The action says both, names the owner of the proposal and of the deal when they are someone else, and adds what the org says is missing.
- **Take back:** only who sent it (or an administrator) can; otherwise the answer names the sender.
- **Not supported:** an approval process that asks the sender to pick the approver. The action has no input for it and the platform's refusal is shown as it comes.

Why this is Apex and not the standard Submit for Approval inside a Flow: the gate, the explanation of the platform's answers and the tests need Apex anyway, and a Flow a rep runs needs its own permission (it must set `isAdditionalPermissionRequiredToRun`: without it a permission set's flow access does not count for a user without Run Flows, and the agent silently drops the tool). The platform calls sit behind `LOBA_PR_AprovacaoPlataforma`, so the package's tests run without an approval process in the org.

## LOBA Decidir aprovação (`LOBA_PR_DecidirAprovacao`)

For whoever approves.

| Mode     | What it does                                                                                                                                                                           |
| -------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| «listar» | The proposals waiting for the user's decision, oldest first: at most 20 lines and 5 cards, and `total`                                                                                 |
| «rever»  | Prepares the decision on one proposal (`decisao` «aprovar» or «rejeitar», `comentario`): the proposal, who sent it and when, the step, the decision. Writes nothing; returns the token |
| «gravar» | Reads only the token and decides                                                                                                                                                       |

- **Only the step assigned to the user.** The platform lets an administrator decide another person's step; the action does not, in the review and again in the save. A step assigned to a group or queue counts when the user is a member. An approver named through a role is not recognised.
- A rejection needs a comment (the reason): `comentario` is what the user said to justify the decision, in his words. Without one the review is refused with the proposal identified (`propostaNumero`) and no token. There is no separate «reason missing» output, so the template's script treats every decision review that comes back that way as possibly waiting for the reason: it lets the model try once more in the same turn, and in the next turn the refusal area hands the message to the saving area.
- With no proposal named and exactly one waiting for the user, the review takes that one.
- **The token names the work item.** A second yes after a decision finds that item gone and is refused, also when the proposal has another step waiting.

## LOBA Estado da proposta (`LOBA_PR_EstadoProposta`)

Marks a proposal as presented to the client, or records that the client accepted or refused it.

Inputs besides `modo`, `pedido`, `proposta` and `registoAberto`: `passo` («apresentar», «aceitar» or «recusar») and `campos` («Label: value», from `Campos_Proposta_Apos_Apresentar` when accepting and from `Campos_Recusa_Proposta` when refusing; always blank when presenting).

- The statuses written are the org's own, through the roles `Estado_Proposta_Apresentada`, `_Aceite` and `_Recusada`.
- **Refused:** the deal is closed; the proposal is already in that status; presenting while an approval is pending or needed; answering for a proposal that was not presented.
- **With `Previsao_Com_Ensaio` on, the review rehearses the status change** (the update inside a savepoint, rolled back): when the org refuses it (a validation rule, a flow), the review ends with the org's message and gives no token, so the user is not asked for an OK the org would refuse. Until 2026-11-25 presenting was never rehearsed, because that step can start an approval, generate a document or notify people in a client's org. What was observed since (`propostas-escrita.md`, rows 1 and 4): a rollback discards the records, the queued jobs and the approval the update set off. What stays unknown is an email sent by the org's automation on that save: check the client's automation on Quote before switching the key on.
- After an acceptance the read-back says what the org did (rebuilt the deal's lines, reserved assets, created an order) and `etapaSugerida` names the stage worth offering next.

## LOBA PDF da proposta (`LOBA_PR_Pdf`)

Shows a proposal's PDF, or generates it. It never sends anything to anyone.

- **«mostrar»** (the default): the newest document as a card, its name and date, and how many others there are. With none, it says why: the org's automation may still be generating it (the status changed less than five minutes ago), or it can be generated, or the proposal's status has no PDF yet.
- **«gerar»:** only when `Pagina_Pdf_Proposta` names a page that exists, the status is in `Estados_Com_Pdf` and the proposal has no document. The page is rendered before anything is written. The user needs access to the page; without it the answer says so.

## LOBA Atualizar negócio (`LOBA_PR_AtualizarNegocio`)

Moves a deal to another stage, writes the deal fields the org lets the agent write, and closes it as won or lost.

Inputs besides `modo`, `pedido`, `oportunidade` and `registoAberto`: `etapa` (the user's words, matched with the org's stage labels and values without accents) and `campos` («Label: value», from `Campos_Negocio_Escrita`, plus `Campos_Perda` when the stage asked for is `Etapa_Perdida`).

- **Refused:** the deal is closed (nothing is written on a closed deal, and it is never reopened); nothing was asked; the stage does not exist (the answer lists the stages) or the words fit several; the deal is already there and no field changes.
- The preview shows the stage change, the fields, the org's own statements about the deal (`Campos_Extra_Oportunidade`, for example what is missing for the next step), the loss fields that did not come, and a warning when the stage closes the deal.
- The product does not know which stage may follow which, or what a won deal needs: the org's rules answer. With `Previsao_Com_Ensaio` on they answer in the review, which rehearses the update and ends with the org's message when it is refused; with it off, at the save. The same caution applies: check the client's automation on Opportunity for email before switching the key on.

## LOBA Ativos do negócio (`LOBA_PR_AtivosNegocio`)

Which asset (a vehicle, a machine) sits on each line of a deal, and swapping one for another. It works only where `Campo_Ativo_Linha` names a lookup to Asset on the deal's lines; without it every mode answers that the org keeps no assets on deal lines.

| Mode            | What it does                                                                                                                                                                                                                         |
| --------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| «ver» (default) | One numbered line per deal line: product, quantity, asset with its state (`Campo_Estado_Ativo`) and extra fields (`Campos_Extra_Ativo`); a count by state; the deal's orders. Also on a closed deal reached by its Id or on the page |
| «rever»         | Finds the line (`linha`: its number, or words that fit one product) and the asset (`ativo`: words of its name or serial number, among the assets of the line's product the user can read). Shows the swap; returns the token         |
| «gravar»        | Checks that the line still holds the asset the preview saw, then updates the lookup once                                                                                                                                             |

The client's rules about assets (one already sold, one on another open deal) are the client's: when the org refuses, its message is the answer.

## What none of them does

Send anything to a client, change a price, create a deal or an account, reopen a closed deal, approve in someone else's name, cancel an order, or write a field the org did not list in its settings.
