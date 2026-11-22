# Quotation Manager: configuration keys (W1)

**Deploy order.** The `config` manifest (`LOBA_Config`, `LOBA_ConfigVerificar`, `LOBA_QuoteStatus`, `LOBA_EtapaProposta`) deploys before every `passoN`: run `npm run deploy:config` first. The quote classes call `LOBA_Config` methods (`mapOf`, `wordsOf`, `wonStage`…) that an org without the new config does not have, so `validate:passo7` fails until config is deployed (validate them together if you cannot deploy first).

Every key is a `LOBA_Config_Org__mdt` record: `LOBA_Valor__c` (Text 255) holds a word or a list, `LOBA_Numero__c` a number. A missing or blank record gives the default, which is Lobite's value, so an org without records behaves as Lobite does. Constants are in `LOBA_Config` (`LOBA_QuoteStatus` for the status words). `LOBA_ConfigVerificar` checks the keys marked "checked" against the org (`scripts/config/verificar.apex`).

## How a key is read (one rule for every list and map)

There are two kinds, and each key below says which it is.

**Words the rep says (word lists and word maps): the configured words are added to the defaults.** Adding one word is one short record; the client never retypes the defaults.

| Written in the record                | Effect                                                                                               |
| ------------------------------------ | ---------------------------------------------------------------------------------------------------- |
| `word=meaning` (maps)                | Adds the word, or overrides the default word with the same spelling (case and accents ignored)       |
| `word=` (maps, empty meaning)        | Takes the default word away                                                                          |
| `word` (lists)                       | Adds the word; a word already there (case and accents ignored) is not repeated                       |
| `-word` (lists, starts with a minus) | Takes the default word away                                                                          |
| `;`                                  | Separates the pairs or the words                                                                     |
| `<Key>_2`, `<Key>_3` … `<Key>_9`     | A value longer than 255 characters continues in the next records, read in order until one is missing |

The default words are written in lower case without accents, so a word is taken away or overridden by writing it that way (case and accents are ignored when comparing). A pair without `=` or without a word is dropped; `LOBA_ConfigVerificar` reports it (checked).

**Lists of values (stages, record types, the refusal reasons, the payment terms): the configured list replaces the default list.** These are the values of a picklist or a rule, not words someone says. Continuation keys work for them too.

Words the rep says are compared without case, accents or punctuation, so a configured word may carry accents, capitals or hyphens (`Preço*`, `Caro`, `Co-Financiamento`): the refusal-reason words are normalised like the rep's text (`co-financiamento` becomes the phrase `co financiamento`). A word that has nothing left once normalised is ignored.

Where a rep's text contains more than one filter word, the **longest** wins, so the result does not depend on the order of the words.

## Status words (`LOBA_QuoteStatus.rotulo`)

The word the rep reads for each Quote status, and also a word he can say to ask for that status in a list. The API values (`Draft`, `In Review`, ...) are Salesforce's and are not configurable. `LOBA_ConfigVerificar` checks that the six API values are active values of `Quote.Status` (checked).

| Key                         | Meaning                       | Default      |
| --------------------------- | ----------------------------- | ------------ |
| `Estado_Proposta_Draft`     | Word for the status Draft     | Rascunho     |
| `Estado_Proposta_In_Review` | Word for the status In Review | Em aprovação |
| `Estado_Proposta_Approved`  | Word for the status Approved  | Aprovada     |
| `Estado_Proposta_Presented` | Word for the status Presented | Apresentada  |
| `Estado_Proposta_Accepted`  | Word for the status Accepted  | Aceite       |
| `Estado_Proposta_Denied`    | Word for the status Denied    | Recusada     |

## Proposal steps (`LOBA_EtapaProposta`)

The Quotation Manager tracks a proposal through eight steps. Each has a **neutral code** the agent compares (`1` to `7`, `8A` accepted, `8R` refused) and a **text** the rep reads. The code comes from facts only (the synced quote's status, the lines, the validated needs), never from the text, so a client that words the steps differently changes records, not the agent's gates: `LOBA_LerProposta` and `LOBA_EstadoProposta` return it as the output `etapaCodigo` (label «Código da etapa») next to `etapa`, the text. The formula field `Opportunity.LOBA_Etapa_Proposta__c` still writes Lobite's texts and is not read from configuration; Apex takes the text from here, and the two agree while no key below is configured.

| Code | Derived from                                                          | Key                 | Default                      |
| ---- | --------------------------------------------------------------------- | ------------------- | ---------------------------- |
| `1`  | no synced quote, no lines, needs not validated                        | `Passo_Proposta_1`  | 1 · Necessidades por validar |
| `2`  | no synced quote, no lines, needs validated                            | `Passo_Proposta_2`  | 2 · Necessidades validadas   |
| `3`  | no synced quote, the deal has lines                                   | `Passo_Proposta_3`  | 3 · Produtos adicionados     |
| `4`  | a synced quote in Draft (or any status that is not one of the next 5) | `Passo_Proposta_4`  | 4 · Proposta criada          |
| `5`  | synced quote In Review                                                | `Passo_Proposta_5`  | 5 · Em aprovação             |
| `6`  | synced quote Approved                                                 | `Passo_Proposta_6`  | 6 · Aprovada                 |
| `7`  | synced quote Presented                                                | `Passo_Proposta_7`  | 7 · Apresentada              |
| `8A` | synced quote Accepted                                                 | `Passo_Proposta_8A` | 8 · Aceite                   |
| `8R` | synced quote Denied                                                   | `Passo_Proposta_8R` | 8 · Recusada                 |

Each key is one text (a single value, not a list: no `;` list and no `_2` continuation). The defaults keep the « · » separator of the formula field. `LOBA_ConfigVerificar` reports two steps with the same text (case and accents ignored: the rep could not tell them apart) and a `Passo_Proposta_*` record that names no step, which would never be read (checked).

## The answer the client gave (`LOBA_EstadoProposta`)

| Key                        | Kind   | Meaning                                                                                                                                                                                                                                                                                     | Default                                                                                                                                                                                  |
| -------------------------- | ------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `Palavras_Estado_Proposta` | map    | `word=Status`: the rep's whole answer, as one of these words, names Presented, Accepted or Denied. The status word (`Estado_Proposta_*`) is always understood as well (checked)                                                                                                             | `apresentada`, `apresentar`, `enviada`, `apresentei` = Presented; `aceite`, `aceita`, `aceitou`, `ganha`, `aceitaram` = Accepted; `recusada`, `recusou`, `recusaram`, `perdida` = Denied |
| `Motivos_Recusa`           | values | The refusal reasons (values of `Quote.LOBA_Motivo_Recusa__c`) the rep's words are read into, in the order they are tried. Replaces the list (checked)                                                                                                                                       | `Sem orcamento;Projeto adiado;Concorrencia;Prazo de entrega;Eficiencia energetica;Preco`                                                                                                 |
| `Palavras_Motivo_<motivo>` | words  | The words that say one reason: phrases (with a space) first, then whole words; a word ending in `*` takes any ending. `<motivo>` is the reason with every run of non-letters as `_` (`Palavras_Motivo_Prazo_de_entrega`). A record for something that is not a reason is reported (checked) | See the table below                                                                                                                                                                      |

Default words per reason (`LOBA_MotivosRecusa`):

| Reason                  | Words                                                                                                                                                                |
| ----------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `Sem orcamento`         | sem orcamento; sem verba; sem dinheiro; nao tem orcamento; nao ha orcamento; falta de orcamento                                                                      |
| `Projeto adiado`        | adia; adiou; adiaram; adiad\*; adiar\*; adiamento\*; mais tarde; proximo ano; para o ano; ano que vem; suspen\*                                                      |
| `Concorrencia`          | concorr\*; outro fornecedor; outra empresa; outra proposta; outra marca                                                                                              |
| `Prazo de entrega`      | prazo; prazos; entrega\*; demora\*; a tempo                                                                                                                          |
| `Eficiencia energetica` | consum\*; consom\*; energ\*; eficien\*; eletricidade                                                                                                                 |
| `Preco`                 | caro; cara; caros; caras; preco\*; barat\*; desconto\*; custo\*; valor; valores; prazo de pagamento; prazos de pagamento; condicoes de pagamento; forma de pagamento |

## Listing proposals (`LOBA_ListarPropostas`)

| Key                             | Kind   | Meaning                                                                                                                                                                                                                                   | Default                                                                                                                                                                                                                                             |
| ------------------------------- | ------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `Palavras_Filtro_Estado`        | map    | `word=Status` found **inside** what the rep asked, to filter the list by status (checked). Not the same list as `Palavras_Estado_Proposta`, which takes the whole answer. If none matches, the status word (`Estado_Proposta_*`) is tried | `in review`, `em aprovacao`, `por aprovar`, `aprovacao` = In Review; `rascunho`, `draft` = Draft; `approved`, `aprovad` = Approved; `presented`, `apresentad` = Presented; `accepted`, `aceit` = Accepted; `denied`, `recusad`, `rejeitad` = Denied |
| `Palavras_Todas_Propostas`      | words  | Words that ask for every proposal                                                                                                                                                                                                         | todas; todos; todas as propostas; all                                                                                                                                                                                                               |
| `Limite_Lista_Propostas`        | number | Proposals shown when the rep doesn't say how many; at least 1 and at most the maximum                                                                                                                                                     | 10                                                                                                                                                                                                                                                  |
| `Limite_Maximo_Lista_Propostas` | number | The most proposals a list shows; at least 1                                                                                                                                                                                               | 50                                                                                                                                                                                                                                                  |

## The rep's discount percentage (`LOBA_PercentagemComercial`)

| Key                   | Kind | Meaning                                                                                         | Default                                                                                                |
| --------------------- | ---- | ----------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------ |
| `Numeros_Por_Extenso` | map  | `word=number`: the numbers the rep says in words (the number must be whole) (checked)           | zero=0; um=1; uma=1; dois=2; duas=2; tres=3; quatro=4; cinco=5; seis=6; sete=7; oito=8; nove=9; dez=10 |
| `Palavra_Por_Cento`   | word | The words that follow the number («oito por cento»); ignored if nothing is left once normalised | por cento                                                                                              |

## Payment terms (`LOBA_DefinirPagamento`, `LOBA_PagamentoRegras`)

The validation rule `Quote.LOBA_Prazo_Pagamento_Valido` repeats the terms 0, 30 and 60 and is **not** read from configuration, and the field `Quote.LOBA_Prazo_Pagamento_Dias__c` has the default value 30 in its metadata: a client that changes `Prazos_Pagamento_Dias` or `Prazo_Pagamento_Por_Omissao` changes that rule and that field default too.

| Key                           | Kind   | Meaning                                                                                          | Default |
| ----------------------------- | ------ | ------------------------------------------------------------------------------------------------ | ------- |
| `Prazos_Pagamento_Dias`       | values | The payment terms in days a quote may have; replaces the list (checked: each must be a number)   | 0;30;60 |
| `Prazo_Pagamento_Por_Omissao` | number | The term assumed when nobody says one (the preview of a payment change and a quote's plan)       | 30      |
| `Palavra_Pronto_Pagamento`    | word   | The word that says «pay now» (term 0); ignored if nothing is left once normalised                | pronto  |
| `Palavra_Dias`                | word   | The word that follows the days of a term («60 dias»); ignored if nothing is left once normalised | dias    |

## Stages a quote moves a deal through (`LOBA_FaseOportunidade`)

`LOBA_FaseOportunidade` reads the record types and stages that already existed as keys; only the two closing stages are new (checked).

| Key                                                                                                 | Meaning                                                                                                                                | Default                                                             |
| --------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------- |
| `Etapa_Ganha`                                                                                       | Stage of a deal won (an accepted quote)                                                                                                | Ganha                                                               |
| `Etapa_Perdida`                                                                                     | Stage of a deal lost (a denied quote with no other version open)                                                                       | Perdida                                                             |
| `Tipo_Oportunidade_Projeto`                                                                         | (existing) record type whose stages are qualification, survey, proposal, negotiation                                                   | LOBA_Projeto_Cozinha                                                |
| `Tipo_Oportunidade_Substituicao`                                                                    | (existing) record type whose stages are qualification, proposal                                                                        | LOBA_Substituicao_Equipamento                                       |
| `Tipo_Oportunidade_Contrato`                                                                        | (existing) record type whose stages are renewal, negotiation; a presented proposal moves it to negotiation, any other type to proposal | LOBA_Contrato                                                       |
| `Etapa_Qualificacao`, `Etapa_Levantamento`, `Etapa_Proposta`, `Etapa_Negociacao`, `Etapa_Renovacao` | (existing) the stage names                                                                                                             | Qualificação, Levantamento técnico, Proposta, Negociação, Renovação |

## Capabilities (`LOBA_Capacidade__mdt`, `LOBA_Capacidades`)

A client that does not use a part of the proposal process switches it off with **one `LOBA_Capacidade__mdt` record**, named as below (any case), with `LOBA_Ativa__c` unticked. **No record means on**, so an org without records behaves as Lobite does; do not create records for what stays on. `LOBA_Capacidade__mdt` is shared by both agents, so `LOBA_Capacidades` (the owner class, in the `config` manifest) is the registry of **every** capability name, not only the quote side's: a new capability of either agent is added to its `names()` (and its constants and refusal sentence). `LOBA_Config.isOn` reads the records. `LOBA_ConfigVerificar` reports a record whose name is not one of these (it would switch nothing; checked).

`LOBA_LerProposta` returns the ones that are **on** in its output `capacidades` (names separated by `;`, in the order of the table, also when the read fails); the agent keeps it and offers a tool only when its capability is on. Whatever the script does, an action whose capability is off also refuses by itself, before it reads or writes anything: `sucesso` false and `erro` one sentence, «Esta organização não usa …». A refusal is **not** the same as the action not finding its record: it comes first.

| Name                | Off means                                                                         | Where the check lives                                                                                                                                                                                                                                        | Refusal («Esta organização …»)                       |
| ------------------- | --------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ---------------------------------------------------- |
| `Necessidades`      | the needs are not validated or saved                                              | action `LOBA_GuardarNecessidades`                                                                                                                                                                                                                            | não usa a validação das necessidades                 |
| `Produtos`          | no products are proposed or saved                                                 | actions `LOBA_ProporProdutos` and `LOBA_GravarProdutos`                                                                                                                                                                                                      | não usa a proposta de produtos                       |
| `Descontos`         | no discount rule applies, the rep is not asked for a percentage, no discount line | rule: `LOBA_DescontosProposta.decide` returns no rule, no % and no explanation (preview and creation share it, `LOBA_PropostaResumo`)                                                                                                                        | não usa regras de desconto (not shown: it is a rule) |
| `Ofertas`           | no gift line is added to a quote                                                  | rule: `LOBA_OfertaQuimico.lines` returns none                                                                                                                                                                                                                | (not shown: it is a rule)                            |
| `Plano_Pagamento`   | the agent does not set a quote's payment condition or term                        | action `LOBA_DefinirPagamento`                                                                                                                                                                                                                               | não usa planos de pagamento nas propostas            |
| `Conta_Corrente`    | no CONTA CORRENTE line and the balance does not change the payment default        | rule: `LOBA_ContaCorrente.of` returns a state without data (read as OK by the payment rules); `LOBA_ContaCorrente.linhas` gives no line; also in the Agente Comercial's account summary (`LOBA_ResumoContaTexto`, passo6)                                    | (not shown: it is a rule)                            |
| `Aprovacao`         | the manager's approval is not asked or read; `podeSubmeter` is false              | actions `LOBA_SubmeterAprovacao` (submit and recall) and `LOBA_ComentarioAprovacao`; the rule `LOBA_SubmeterAprovacao.motivoParaNaoSubmeter` returns the refusal first, which `LOBA_LerProposta`, `LOBA_ValidarProposta.gate` and the submit itself all read | não usa a aprovação de propostas                     |
| `Pdf`               | no PDF is generated                                                               | action `LOBA_GerarPdf`, for the agent, the button's Flow and the queue (`modo fila`) alike, every request of a bulk call                                                                                                                                     | não usa o PDF da proposta                            |
| `Resumo_Reunioes`   | the meetings summary is not saved                                                 | action `LOBA_ResumirReunioes`                                                                                                                                                                                                                                | não usa o resumo das reuniões                        |
| `Fase_Oportunidade` | the deal's stage does not follow the quote                                        | action `LOBA_FaseOportunidade` (propose and move)                                                                                                                                                                                                            | não acompanha a fase da oportunidade pela proposta   |

How the refusal answers a bulk call. The actions a button, a Flow or a batch can call (`LOBA_DefinirPagamento`, `LOBA_SubmeterAprovacao`, `LOBA_ComentarioAprovacao`, `LOBA_GerarPdf`, `LOBA_FaseOportunidade`) refuse **every** request. The actions only the agent calls (`LOBA_GuardarNecessidades`, `LOBA_ProporProdutos`, `LOBA_GravarProdutos`, `LOBA_ResumirReunioes`) answer the first request with the refusal and the others with the one-at-a-time rule (`LOBA_UmaDeCadaVez`), as they always did for a second request.

**What switching a part off does not touch.** The triggers and validation rules that protect data already in the org (`LOBA_OfertaValidator`, `LOBA_QuoteGuard`, `LOBA_QuoteHandler`, the Quote validation rules) and the Flows are unchanged. The agent stops offering the submit when `podeSubmeter` is false, which is the only thing that closes the Flow `LOBA_Submeter_Aprovacao` and the button's «Enviar já ao meu gestor» (neither reads the capability).

**`Aprovacao` off still leaves what assumes approval.** Everything below keeps working as if the manager existed:

- The formula `Quote.LOBA_Precisa_Aprovacao__c` (total over `LOBA_Limite_Aprovacao__c`, a line discount over `LOBA_Desconto_Sem_Aprovacao__c`, or a payment condition with `LOBA_Pagamento_Exige_Aprovacao__c`) is still true for such a quote.
- The validation rule `LOBA_Apresentar_Exige_Validacao` still demands `LOBA_Aprovada__c` before a quote that needs approval becomes **Presented or Accepted**, so it can be neither presented nor accepted.
- `LOBA_GerarPdf` refuses a quote that needs approval and has none (`ERROR_NOT_APPROVED`).
- Texts still say approval is needed: `LOBA_PropostaResumo.aprovacao()` (the preview), the result of `LOBA_ValidarProposta` and the PROPOSTA line of `LOBA_PropostaContexto`.
- A quote already In Review can no longer be recalled and its manager's comment can no longer be read through the agent.

**Conclusion.** A client that switches approval off must also raise the limits in `LOBA_Regra_Proposta__mdt.Padrao` so that no quote needs approval, and keep only payment conditions that need no manager. Changing the rule and the formula is work for after the delivery.

**Needs and products go together.** `LOBA_AcrescentarProdutos.inicio` proposes products only from validated needs, and `Necessidades` off means nothing can save them. `Necessidades` off with `Produtos` on is therefore an inconsistent configuration, and `LOBA_ConfigVerificar` reports it: switch both off.

## Wording changes the review noted

- The sentences that named a status in English (Presented, Approved, In Review…) now use the status word (`LOBA_QuoteStatus.rotulo`).
- The error that asks for the refusal reason (`LOBA_EstadoProposta.ERROR_REASON`) now lists the reasons in the **picklist order** (Preço, Prazo de entrega, Concorrência, Eficiência energética, Projeto adiado, Sem orçamento), built from the picklist labels; before, a literal sentence put Concorrência before Prazo de entrega.
