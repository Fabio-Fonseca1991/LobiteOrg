# Passo 5 · Risco das oportunidades por tipo de negócio (Fase 2)

Regras do score de risco Alto / Médio / Baixo, adaptadas ao tipo e ao tamanho do negócio. Partem do exemplo do slide LOBA _.Comercial_ (oportunidade de 45 000 €, 3 semanas sem atividade, os 2 últimos emails ao decisor por abrir: deve alertar) e dos pesos do roadmap, Fase 2.1.

Proposta aprovada pelo Fábio a 2026-10-15, com os três pontos em aberto aceites: segmentar pelo Potencial A/B/C, incluir o sinal "Época alta a chegar" e usar valores mínimos de alerta por segmento. Documento da proposta: [Risco das oportunidades por tipo de negócio](https://claude.ai/code/artifact/d6130df7-1909-431f-bbd8-ae47912b1585).

## O que este passo traz

| Peça                                                                                                                       | Estado                                                                  |
| -------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------- |
| `LOBA_Regra_Risco__mdt`: campos novos **Segmento** (`LOBA_Segmento__c`, picklist A/B/C) e **Fase** (`LOBA_Fase__c`, texto) | Deploy feito a 2026-10-15                                               |
| 32 registos de `LOBA_Regra_Risco__mdt` (tabela abaixo; o `Sem_Atividade_Projeto` que já existia mantém os valores)         | Deploy feito a 2026-10-15                                               |
| `manifest/passo5.xml`, `npm run validate:passo5` / `deploy:passo5`                                                         | Prontos                                                                 |
| Motor em Apex (regras, score, batch diário, ação invocável e testes)                                                       | Deploy feito a 2026-10-15, 77 testes, 97 % de cobertura; batch agendado |

## Ideia

Os mesmos sinais e os mesmos níveis para todos (**Alto ≥ 60, Médio 30–59, Baixo < 30**). O que muda com o negócio é o limite e o peso de cada sinal, lidos do Custom Metadata para o **segmento** da conta: o Potencial A (grande), B (médio) ou C (pequeno) do Estabelecimento, que já mede cada categoria à sua maneira (quartos, unidades do gestor, colaboradores e refeições).

- **Negócio pequeno (C):** o dono decide depressa, por isso o silêncio é perigoso mais cedo (7 dias numa substituição em vez de 14). Um email por abrir pesa menos (15 em vez de 25), porque o dono costuma responder ao telefone. Sem decisor pesa 5, porque quase sempre o único contacto é o dono.
- **Empresa grande (A):** decide o grupo (Conta-mãe ou compras centrais), por isso não ter decisor pesa 20. As fases podem durar 1,5 vezes mais, porque há mais etapas internas.
- **Conta sem Potencial:** é avaliada como B e os motivos dizem que a conta está incompleta.

## Como o motor escolhe a regra

1. Só contam os registos com **Ativo** marcado.
2. Um registo aplica-se quando todos os critérios que preenche coincidem com a oportunidade: **Record Type** (o nome, ex.: `Projeto de cozinha`; aceita também o API name), **Segmento** e **Fase**. Vazio = todos.
3. Se vários se aplicam, ganha o mais específico: Fase vale 4, Segmento 2, Record Type 1.
4. Se nenhum se aplica, o sinal está desligado para essa oportunidade (é assim que "Época alta a chegar" só existe nas fases iniciais).
5. Para desligar um sinal num segmento basta um registo com Peso 0.

## Todas as regras

| Registo                                 | Sinal               | Record type                 | Segmento | Fase                 | Limiar | Peso |
| --------------------------------------- | ------------------- | --------------------------- | -------- | -------------------- | ------ | ---- |
| `Sem_Atividade_Contrato`                | Sem atividade       | Contrato                    | todos    | todas                | 21     | 35   |
| `Sem_Atividade_Contrato_C`              | Sem atividade       | Contrato                    | C        | todas                | 14     | 35   |
| `Sem_Atividade_Projeto`                 | Sem atividade       | Projeto de cozinha          | todos    | todas                | 21     | 35   |
| `Sem_Atividade_Projeto_C`               | Sem atividade       | Projeto de cozinha          | C        | todas                | 14     | 35   |
| `Sem_Atividade_Substituicao`            | Sem atividade       | Substituição de equipamento | todos    | todas                | 14     | 35   |
| `Sem_Atividade_Substituicao_C`          | Sem atividade       | Substituição de equipamento | C        | todas                | 7      | 35   |
| `Emails_Ignorados`                      | Emails ignorados    | todos                       | todos    | todas                | 2      | 25   |
| `Emails_Ignorados_C`                    | Emails ignorados    | todos                       | C        | todas                | 2      | 15   |
| `Data_Ultrapassada`                     | Data ultrapassada   | todos                       | todos    | todas                | 0      | 20   |
| `Fase_Parada_Contrato`                  | Fase parada         | Contrato                    | todos    | todas                | 30     | 20   |
| `Fase_Parada_Contrato_A`                | Fase parada         | Contrato                    | A        | todas                | 45     | 20   |
| `Fase_Parada_Contrato_Negociacao`       | Fase parada         | Contrato                    | todos    | Negociação           | 21     | 20   |
| `Fase_Parada_Contrato_Negoc_A`          | Fase parada         | Contrato                    | A        | Negociação           | 32     | 20   |
| `Fase_Parada_Projeto`                   | Fase parada         | Projeto de cozinha          | todos    | todas                | 30     | 20   |
| `Fase_Parada_Projeto_A`                 | Fase parada         | Projeto de cozinha          | A        | todas                | 45     | 20   |
| `Fase_Parada_Projeto_Qualificacao`      | Fase parada         | Projeto de cozinha          | todos    | Qualificação         | 21     | 20   |
| `Fase_Parada_Projeto_Qualif_A`          | Fase parada         | Projeto de cozinha          | A        | Qualificação         | 32     | 20   |
| `Fase_Parada_Substituicao`              | Fase parada         | Substituição de equipamento | todos    | todas                | 21     | 20   |
| `Fase_Parada_Substituicao_A`            | Fase parada         | Substituição de equipamento | A        | todas                | 32     | 20   |
| `Fase_Parada_Substituicao_Qualificacao` | Fase parada         | Substituição de equipamento | todos    | Qualificação         | 14     | 20   |
| `Fase_Parada_Substituicao_Qualif_A`     | Fase parada         | Substituição de equipamento | A        | Qualificação         | 21     | 20   |
| `Sem_Decisor`                           | Sem decisor         | todos                       | todos    | todas                | 0      | 10   |
| `Sem_Decisor_A`                         | Sem decisor         | todos                       | A        | todas                | 0      | 20   |
| `Sem_Decisor_C`                         | Sem decisor         | todos                       | C        | todas                | 0      | 5    |
| `Epoca_Alta_Projeto_Levantamento`       | Época alta a chegar | Projeto de cozinha          | todos    | Levantamento técnico | 120    | 15   |
| `Epoca_Alta_Projeto_Qualificacao`       | Época alta a chegar | Projeto de cozinha          | todos    | Qualificação         | 120    | 15   |
| `Epoca_Alta_Substituicao_Qualif`        | Época alta a chegar | Substituição de equipamento | todos    | Qualificação         | 120    | 15   |
| `Nivel_Alto`                            | Nível Alto          | todos                       | todos    | todas                | 60     | 0    |
| `Nivel_Medio`                           | Nível Médio         | todos                       | todos    | todas                | 30     | 0    |
| `Valor_Minimo_Alerta`                   | Valor mínimo alerta | todos                       | todos    | todas                | 5000   | 0    |
| `Valor_Minimo_Alerta_A`                 | Valor mínimo alerta | todos                       | A        | todas                | 10000  | 0    |
| `Valor_Minimo_Alerta_C`                 | Valor mínimo alerta | todos                       | C        | todas                | 1500   | 0    |

## O que cada sinal mede

Todos os factos vêm do `LOBA_OpportunityContextService` (Passo 4), para o agente e o motor lerem os mesmos números.

| Sinal               | Dispara quando                                                                                                                                                                                         | Peso              | Motivo gravado (exemplo)                                                          |
| ------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ----------------- | --------------------------------------------------------------------------------- |
| Sem atividade       | Dias desde a última tarefa ou reunião ≥ Limiar. Metade do peso a partir de 2/3 do limite (14 de 21). Sem nenhuma atividade, conta desde a criação                                                      | 35 (17,5)         | `Sem atividade há 23 dias (limite 14)`                                            |
| Emails ignorados    | Os 2 últimos emails ao Decisor estão por abrir (`LOBA_Email_Aberto__c`)                                                                                                                                | 25 / C 15         | `Os 2 últimos emails ao decisor não foram abertos (prefere Telefone)`             |
| Data ultrapassada   | CloseDate já passou e a oportunidade continua aberta                                                                                                                                                   | 20                | `Data de fecho ultrapassada há 5 dias`                                            |
| Fase parada         | Dias na fase atual > Limiar. **Só quando a fase mudou de facto** (`LastStageChangeDate` preenchido); os dados carregados não têm histórico de fases e contariam desde a criação                        | 20                | `Na fase Proposta há 30 dias (limite 21)`                                         |
| Sem decisor         | Nenhum papel de contacto Decisor                                                                                                                                                                       | A 20 / B 10 / C 5 | `Sem decisor identificado na oportunidade`                                        |
| Época alta a chegar | Faltam ≤ 120 dias para o início da próxima época alta (`LOBA_Meses_Epoca_Alta__c`) e a oportunidade ainda está em Qualificação ou Levantamento técnico. Contas que funcionam todo o ano nunca o ativam | 15                | `A época alta começa daqui a 75 dias e a oportunidade ainda está em Qualificação` |

- **Score:** soma dos pesos, no máximo 100, arredondado (17,5 passa a 18). Os motivos ficam um por linha, o mais pesado primeiro.
- **Nível:** `Nível Alto` e `Nível Médio` (Limiar = score mínimo). Valores do picklist `LOBA_Risco_Nivel__c`: `Alto`, `Medio`, `Baixo`.
- **Valor mínimo alerta:** para o Flow do alerta diário (Fase 2.3): só alerta oportunidades em Alto com valor ≥ 10 000 € (A), 5 000 € (B) ou 1 500 € (C).
- **Dias até à época alta:** `LOBA_HighSeason` calcula-os para o serviço de contexto a partir dos meses de época alta (início do próximo bloco de meses; dentro da época conta até à seguinte). Ainda não usa a referência regional quando os meses estão vazios.

## Resultado nos dados de exemplo (2026-10-15)

Calculado na org nos 30 negócios abertos do Passo 3, sem "Fase parada" (não dispara em dados carregados): **Alto 6, Médio 10, Baixo 14** (a simulação da proposta dava 6, 11, 13). 7 queries para os 30.

| Oportunidade                                 | Segmento | Nível       | Motivos                                                                  | Alerta? (valor mínimo) |
| -------------------------------------------- | -------- | ----------- | ------------------------------------------------------------------------ | ---------------------- |
| Lx Boutique Hotel · 4 600 €                  | B        | Alto 80     | sem atividade 28 dias, emails por abrir, data ultrapassada               | não (< 5 000 €)        |
| Hotel Mercure Porto Gaia · 1 650 €           | A        | Alto 75     | sem atividade 26 dias, data ultrapassada, sem decisor                    | não (< 10 000 €)       |
| Telepizza Braga · 8 000 €                    | A        | Alto 75     | sem atividade 30 dias, data ultrapassada, sem decisor                    | não (< 10 000 €)       |
| Hotel Vila Galé Santa Cruz · 71 000 €        | A        | Alto 63     | emails por abrir, data ultrapassada, 16 dias sem atividade               | **sim**                |
| **Grande Real (herói Comercial)** · 45 000 € | A        | **Alto 60** | sem atividade 23 dias (limite 14), 2 emails por abrir (prefere Telefone) | **sim**                |
| Pousada de Viseu · 25 950 €                  | A        | Alto 60     | sem atividade 24 dias, emails por abrir                                  | **sim**                |

Os outros heróis (Cervejaria Ramiro, Vila Galé Ponte de Lima, A Brasileira) ficam em Baixo 0. "Época alta a chegar" não dispara em outubro: as épocas começam a mais de 120 dias.

## Construído (2026-10-15)

| Classe                    | Faz                                                                                                                                                                                                                                        |
| ------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `LOBA_RiskRules`          | Lê os registos ativos (`getAll()`, sem query) e escolhe a regra mais específica                                                                                                                                                            |
| `LOBA_RiskScoringService` | `score(ids)` calcula sem gravar; `scoreAndSave(ids)` grava score, nível e motivos só quando mudam e limpa-os nas fechadas                                                                                                                  |
| `LOBA_RiskScoringBatch`   | Batch + Schedulable, 200 por lote, abertas e fechadas que ainda têm score; job **LOBA Risco diário** às 06:30                                                                                                                              |
| `LOBA_CalcularRisco`      | Ação invocável "LOBA Calcular risco" para Flows e para o agente; não grava nada                                                                                                                                                            |
| `LOBA_HighSeason`         | Dias até à próxima época alta a partir de `LOBA_Meses_Epoca_Alta__c`                                                                                                                                                                       |
| Testes                    | `LOBA_RiskRulesTest`, `LOBA_RiskScoringServiceTest` (regras em memória, `LOBA_RiskTestData`), `LOBA_RiskScoringBatchTest` (batch, agendamento, ação e os registos deployados: o herói Comercial tem de dar Alto 60), `LOBA_HighSeasonTest` |

Mudanças ao rascunho da cloud, ao compilar:

- **Sem atividade nunca:** conta desde a criação mesmo que a fase tenha mudado (`daysSinceCreated` no contexto); antes não disparava nesse caso.
- **Época alta** passou para `LOBA_HighSeason`: o serviço de contexto já tinha mais de 500 linhas. A constante `MONTHS` chocava com o parâmetro `months` (o Apex não distingue maiúsculas).
- **Regras de teste** em `LOBA_RiskTestData` em vez da `LOBA_TestDataFactory`, pela mesma razão.
- Faltavam os testes do batch, do agendamento e da ação; um teste do rascunho falhava (decisor nulo).

```bash
npm run validate:passo5   # dry-run: Custom Metadata, classes e 7 classes de teste
npm run deploy:passo5
```

Recalcular já: `Database.executeBatch(new LOBA_RiskScoringBatch(), 200);` em Anonymous Apex. Parar o agendamento: Setup → Scheduled Jobs → **LOBA Risco diário** → Del.

Code Analyzer: 0 avisos de severidade alta (1 e 2).
