# Quotation Manager: configuration keys (W1)

Every key is a `LOBA_Config_Org__mdt` record: `LOBA_Valor__c` holds a word or a list, `LOBA_Numero__c` a number. Lists use `;` between the values, word maps use `word=meaning` pairs separated by `;`. A missing or blank record gives the default, which is Lobite's value, so an org without records behaves as Lobite does. Constants are in `LOBA_Config` (`LOBA_QuoteStatus` for the status words). `LOBA_ConfigVerificar` checks the keys marked "checked" against the org (`scripts/config/verificar.apex`).

Words the rep says are compared without case or accents (`LOBA_Pesquisa.plain`), so a configured word may carry accents.

## Status words (`LOBA_QuoteStatus.rotulo`)

The word the rep reads for each Quote status. The API values (`Draft`, `In Review`, ...) are Salesforce's and are not configurable. `LOBA_ConfigVerificar` checks that the six API values are active values of `Quote.Status` (checked).

| Key                         | Meaning                       | Default      |
| --------------------------- | ----------------------------- | ------------ |
| `Estado_Proposta_Draft`     | Word for the status Draft     | Rascunho     |
| `Estado_Proposta_In_Review` | Word for the status In Review | Em aprovação |
| `Estado_Proposta_Approved`  | Word for the status Approved  | Aprovada     |
| `Estado_Proposta_Presented` | Word for the status Presented | Apresentada  |
| `Estado_Proposta_Accepted`  | Word for the status Accepted  | Aceite       |
| `Estado_Proposta_Denied`    | Word for the status Denied    | Recusada     |

## The answer the client gave (`LOBA_EstadoProposta`)

| Key                        | Meaning                                                                                                                                                                                                                  | Default                                                                                                                                                                                  |
| -------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `Palavras_Estado_Proposta` | `word=Status` pairs: the rep's whole answer, as one of these words, names Presented, Accepted or Denied. The status word (`Estado_Proposta_*`) is always understood as well (checked)                                    | `apresentada`, `apresentar`, `enviada`, `apresentei` = Presented; `aceite`, `aceita`, `aceitou`, `ganha`, `aceitaram` = Accepted; `recusada`, `recusou`, `recusaram`, `perdida` = Denied |
| `Motivos_Recusa`           | The refusal reasons (values of `Quote.LOBA_Motivo_Recusa__c`) the rep's words are read into, in the order they are tried (checked)                                                                                       | `Sem orcamento;Projeto adiado;Concorrencia;Prazo de entrega;Eficiencia energetica;Preco`                                                                                                 |
| `Palavras_Motivo_<motivo>` | The words that say one reason: phrases (with a space) first, then whole words; a word ending in `*` takes any ending. `<motivo>` is the reason with every run of non-letters as `_` (`Palavras_Motivo_Prazo_de_entrega`) | See the table below                                                                                                                                                                      |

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

| Key                             | Meaning                                                                                                                                                                           | Default                                                                                                                                                                                                                                             |
| ------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `Palavras_Filtro_Estado`        | `word=Status` pairs found **inside** what the rep asked, to filter the list by status (checked). Not the same list as `Palavras_Estado_Proposta`: that one takes the whole answer | `in review`, `em aprovacao`, `por aprovar`, `aprovacao` = In Review; `rascunho`, `draft` = Draft; `approved`, `aprovad` = Approved; `presented`, `apresentad` = Presented; `accepted`, `aceit` = Accepted; `denied`, `recusad`, `rejeitad` = Denied |
| `Palavras_Todas_Propostas`      | Words that ask for every proposal                                                                                                                                                 | todas; todos; todas as propostas; all                                                                                                                                                                                                               |
| `Limite_Lista_Propostas`        | Proposals shown when the rep doesn't say how many (number)                                                                                                                        | 10                                                                                                                                                                                                                                                  |
| `Limite_Maximo_Lista_Propostas` | The most proposals a list shows (number)                                                                                                                                          | 50                                                                                                                                                                                                                                                  |

## The rep's discount percentage (`LOBA_PercentagemComercial`)

| Key                   | Meaning                                                                           | Default                                                                                                |
| --------------------- | --------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------ |
| `Numeros_Por_Extenso` | `word=number` pairs: the numbers the rep says in words (the number must be whole) | zero=0; um=1; uma=1; dois=2; duas=2; tres=3; quatro=4; cinco=5; seis=6; sete=7; oito=8; nove=9; dez=10 |
| `Palavra_Por_Cento`   | The words that follow the number («oito por cento»)                               | por cento                                                                                              |

## Payment terms (`LOBA_DefinirPagamento`)

The validation rule `Quote.LOBA_Prazo_Pagamento_Valido` repeats the terms 0, 30 and 60 and is **not** read from configuration: a client that changes `Prazos_Pagamento_Dias` changes that rule too.

| Key                        | Meaning                                                                     | Default |
| -------------------------- | --------------------------------------------------------------------------- | ------- |
| `Prazos_Pagamento_Dias`    | The payment terms in days a quote may have (checked: each must be a number) | 0;30;60 |
| `Palavra_Pronto_Pagamento` | The word that says «pay now» (term 0)                                       | pronto  |
| `Palavra_Dias`             | The word that follows the days of a term («60 dias»)                        | dias    |

## Stages a quote moves a deal through (`LOBA_FaseOportunidade`)

`LOBA_FaseOportunidade` now reads the record types and stages that already existed as keys; only the two closing stages are new (checked).

| Key                                                                                                 | Meaning                                                                                                                                | Default                                                             |
| --------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------- |
| `Etapa_Ganha`                                                                                       | Stage of a deal won (an accepted quote)                                                                                                | Ganha                                                               |
| `Etapa_Perdida`                                                                                     | Stage of a deal lost (a denied quote with no other version open)                                                                       | Perdida                                                             |
| `Tipo_Oportunidade_Projeto`                                                                         | (existing) record type whose stages are qualification, survey, proposal, negotiation                                                   | LOBA_Projeto_Cozinha                                                |
| `Tipo_Oportunidade_Substituicao`                                                                    | (existing) record type whose stages are qualification, proposal                                                                        | LOBA_Substituicao_Equipamento                                       |
| `Tipo_Oportunidade_Contrato`                                                                        | (existing) record type whose stages are renewal, negotiation; a presented proposal moves it to negotiation, any other type to proposal | LOBA_Contrato                                                       |
| `Etapa_Qualificacao`, `Etapa_Levantamento`, `Etapa_Proposta`, `Etapa_Negociacao`, `Etapa_Renovacao` | (existing) the stage names                                                                                                             | Qualificação, Levantamento técnico, Proposta, Negociação, Renovação |
