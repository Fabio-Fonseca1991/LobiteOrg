# Passo 5 · Risco das oportunidades por tipo de negócio (Fase 2)

Regras do score de risco Alto / Médio / Baixo, adaptadas ao tipo e ao tamanho do negócio. Partem do exemplo do slide LOBA _.Comercial_ (oportunidade de 45 000 €, 3 semanas sem atividade, os 2 últimos emails ao decisor por abrir: deve alertar) e dos pesos do roadmap, Fase 2.1.

Proposta aprovada pelo Fábio a 2026-10-15, com os três pontos em aberto aceites: segmentar pelo Potencial A/B/C, incluir o sinal "Época alta a chegar" e usar valores mínimos de alerta por segmento. Documento da proposta: [Risco das oportunidades por tipo de negócio](https://claude.ai/code/artifact/d6130df7-1909-431f-bbd8-ae47912b1585).

## O que este passo traz

| Peça                                                                                                                       | Estado                                                                         |
| -------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------ |
| `LOBA_Regra_Risco__mdt`: campos novos **Segmento** (`LOBA_Segmento__c`, picklist A/B/C) e **Fase** (`LOBA_Fase__c`, texto) | Em source, por fazer deploy                                                    |
| 32 registos de `LOBA_Regra_Risco__mdt` (tabela abaixo; o `Sem_Atividade_Projeto` que já existia mantém os valores)         | Em source, por fazer deploy                                                    |
| `manifest/passo5.xml`, `npm run validate:passo5` / `deploy:passo5`                                                         | Prontos                                                                        |
| Motor em Apex (regras, score, batch diário, ação invocável e testes)                                                       | **Rascunho** em `docs/passo5/rascunho-apex/`, não compilado nem testado na org |

O rascunho passa no parser do Prettier (`prettier-plugin-apex`), mas não foi compilado: as sessões na cloud não têm acesso à org.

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
- **Dias até à época alta:** o rascunho calcula-os no serviço de contexto a partir dos meses de época alta (início do próximo bloco de meses; dentro da época conta até à seguinte). Ainda não usa a referência regional quando os meses estão vazios.

## Resultado esperado nos dados de exemplo

Simulado nos 30 negócios abertos do Passo 3 a 2026-10-15 (sem "Fase parada", que não dispara em dados carregados): **Alto 6, Médio 11, Baixo 13** (hoje 6, 8, 16).

| Oportunidade                                                             | Potencial | Antes      | Depois   |
| ------------------------------------------------------------------------ | --------- | ---------- | -------- |
| Grande Real Santa Eulália (herói Comercial, o exemplo do slide)          | A         | Alto 60    | Alto 60  |
| Cervejaria Ramiro, Vila Galé Ponte de Lima, A Brasileira (outros heróis) | A, A, B   | Baixo 0    | Baixo 0  |
| Casas do Pastor · Substituição                                           | C         | Baixo 25   | Médio 50 |
| Zé Manel dos Ossos · Substituição                                        | C         | Baixo 17,5 | Médio 35 |
| Fábrica Coffee Roasters · Substituição                                   | C         | Baixo 17,5 | Médio 35 |
| Hotel Mercure Porto Gaia · Contrato                                      | A         | Alto 65    | Alto 75  |

## Como acabar no VS Code

1. `git pull` e `npm run validate:passo5`, depois `npm run deploy:passo5` (só Custom Metadata: campos e registos).
2. Copiar `docs/passo5/rascunho-apex/*.cls` para `force-app/main/default/classes/`, com um `.cls-meta.xml` igual aos do Passo 4 (API 67.0).
3. Aplicar `docs/passo5/rascunho-apex/alteracoes-passo4-e-factory.diff` (`git apply`): acrescenta `daysToHighSeason` ao contexto, o campo `Account.LOBA_Meses_Epoca_Alta__c` ao selector e `riskRules()` à `LOBA_TestDataFactory`.
4. Juntar as classes a um manifest e correr os testes `LOBA_RiskRulesTest`, `LOBA_RiskScoringServiceTest` e os do Passo 4.
5. Falta escrever o teste de integração do batch e da ação invocável (`LOBA_RiskScoringBatch`, `LOBA_CalcularRisco`) com `LOBA_TestDataFactory.createShowcases()`: Comercial deve dar Alto 60 e Controlo Baixo 0.
6. Agendar: `LOBA_RiskScoringBatch.schedule();` em Anonymous Apex (todos os dias às 06:30).
7. Fase 2.3: Flow agendado das 07:00 com a notificação `LOBA_Oportunidade_Em_Risco`, que lê `Valor mínimo alerta`.

| Classe do rascunho                                  | Faz                                                                                                                       |
| --------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------- |
| `LOBA_RiskRules`                                    | Lê os registos ativos (`getAll()`, sem query) e escolhe a regra mais específica                                           |
| `LOBA_RiskScoringService`                           | `score(ids)` calcula sem gravar; `scoreAndSave(ids)` grava score, nível e motivos só quando mudam e limpa-os nas fechadas |
| `LOBA_RiskScoringBatch`                             | Batch + Schedulable, 200 por lote, abertas e fechadas que ainda têm score                                                 |
| `LOBA_CalcularRisco`                                | Ação invocável "LOBA Calcular risco" para Flows e para o agente; não grava nada                                           |
| `LOBA_RiskRulesTest`, `LOBA_RiskScoringServiceTest` | Testes unitários com regras em memória (`LOBA_TestDataFactory.riskRules()`)                                               |
