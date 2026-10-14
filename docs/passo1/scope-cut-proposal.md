# Passo 1 · Scope cut proposal

> **Historical document, partly superseded.** Restaurante was added back on 2026-10-14 (11 tipos, not 10), and the model is now built and deployed. For the current state see [build-notes.md](build-notes.md) and `CLAUDE.md`.

Proposal for review, based on Fábio's message of 2026-10-14 and the PDF v2.1 (pages 7–18). Nothing is built yet.

## 1. Tipologia legal e CAE-Rev.4 (kept list)

| Categoria                       | Tipo de estabelecimento             | CAE-Rev.4           | Classificação   |
| ------------------------------- | ----------------------------------- | ------------------- | --------------- |
| Empreendimento turístico (RNET) | Hotel                               | 55101               | 1 a 5 estrelas  |
| Empreendimento turístico (RNET) | Pousada                             | 55103               | 3 ou 4 estrelas |
| Empreendimento turístico (RNET) | Hotel rural                         | 55106               | 3 a 5 estrelas  |
| Empreendimento turístico (RNET) | Turismo no espaço rural             | 55202               | Sem estrelas    |
| Alojamento local (RNAL)         | AL — Moradia; AL — Apartamento      | 55201               | Sem estrelas    |
| Restauração e bebidas           | Take-away / refeições prontas       | 56116               | —               |
| Restauração e bebidas           | Café; Pastelaria / casa de chá; Bar | 56301, 56303, 56302 | —               |

**Cut:** Hotel-apartamento, Aldeamento, Apartamentos turísticos, Turismo de habitação, AL Hospedagem, AL Hostel, Restaurante (56111–56115, 56117), and the whole "Restauração coletiva e eventos" category (catering, cantinas).

### What this changes in the model

- `LOBA_Categoria__c` drops to 3 values; `LOBA_Tipo_Estabelecimento__c` to 10 values (Hotel, Pousada, Hotel rural, TER, AL — Moradia, AL — Apartamento, Take-away, Café, Pastelaria / casa de chá, Bar).
- `LOBA_Potencial__c` loses the "Restauração coletiva" branch.
- Star validation rule gets simpler: Hotel 1–5, Pousada 3–4, Hotel rural 3–5, everything else "Sem classificação".
- `LOBA_Gestao__c` drops "Operador de restauração coletiva" (and "Entidade pública" becomes unlikely).
- Capacity rule: "restauração coletiva exige refeições por dia" disappears.
- 4 of the 10 sample accounts no longer fit and need replacing: Hostel Miradouro, Tasca do Largo, Sabor Rápido Colombo, Refeitório da Unidade Hospitalar do Vale.

## 2. Indicadores fortes da conta (39 fields → 29 kept, ~75%)

Rule used: keep a field if a formula, a validation rule or one of the two agents (PDF page 16) uses it. Cut it if it only served a removed type or adds nuance no agent reads.

### Kept (29)

| Group                    | Fields                                                                                                                                                   |
| ------------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Identidade e registo (8) | Registo_Turismo, Estado_Registo, Classificacao, NIF, CAE, Gestao, Compras_Centralizadas, Num_Unidades                                                    |
| Dimensão (7)             | NumberOfEmployees, Dimensao_UE (formula), AnnualRevenue, Colaboradores, Num_Quartos, Lugares, Refeicoes_Dia                                              |
| Sazonalidade (3)         | Sazonalidade, Meses_Epoca_Alta, Meses_Fechado                                                                                                            |
| Geolocalização (4)       | Billing address + geocode, Regiao, Zona, Distancia_Armazem_km                                                                                            |
| Cozinha e sinais (7)     | Ano_Ultima_Remodelacao, Fornecedor_Atual, Fim_Contrato_Assistencia, Apoio_Financeiro, Prazo_Apoio, Type, Ultima_Encomenda (manual until there is an ERP) |

### Cut (10)

| Field                             | Why it goes                                                                                                     |
| --------------------------------- | --------------------------------------------------------------------------------------------------------------- |
| LOBA_Operador_Concessionario__c   | Only for restauração coletiva, which is out                                                                     |
| LOBA_Fim_Concessao__c             | Same                                                                                                            |
| LOBA_Compra_Publica__c            | Public tenders are canteens/hospitals; none of the kept types buy by concurso. Also removes one validation rule |
| LOBA_Registo_Verificado_Em__c     | Audit date; no agent or formula reads it                                                                        |
| LOBA_Publico_Principal__c         | Nuance for big hotels; not used by any agent rule                                                               |
| LOBA_Colaboradores_Epoca_Alta__c  | Seasonality is already captured by Sazonalidade + meses                                                         |
| LOBA_Ocupacao_Media__c            | Hard to obtain, not used by formulas or agents                                                                  |
| LOBA_Pontos_FB__c                 | Mostly relevant to large multi-outlet hotels; Quartos already sizes them                                        |
| LOBA_Certificacao_Sustentavel__c  | Nice argument, but no agent decision depends on it                                                              |
| LOBA_Intervalo_Encomendas_Dias__c | ERP-fed; there is no ERP integration in this project                                                            |

Batch fields (Dias_Ate_Epoca, Em_Janela_Obras), Perfil and Potencial stay, since they are what the agents read first.
