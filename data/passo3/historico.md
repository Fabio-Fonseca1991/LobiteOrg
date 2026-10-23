# Passo 3 · histórico e registos de demonstração

Gerado por `scripts/passo3/build_historico.py` (data de referência 2026-10-23). **Tudo é simulado** e marcado: as oportunidades começam a descrição por “Histórico simulado (Passo 3)”, os contactos são pessoas fictícias com email `@exemplo.invalid`. As contas, os produtos e os preços vêm dos Passos 1 e 2. Desde o Passo 7, as oportunidades, as propostas, as tarefas e as reuniões são do comercial Ricardo Quaresma.

| Registo                                                      | Quantidade                                                                                                   |
| ------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------ |
| Contas com oportunidades                                     | 30                                                                                                           |
| Contactos (fictícios)                                        | 47                                                                                                           |
| Oportunidades fechadas (10/2025 a 10/2026)                   | 120: 41 ganhas, 79 perdidas                                                                                  |
| Primeiras compras antigas (Passo 7, desconto de fidelização) | Grande Real Santa Eulália Resort Hotel Spa 06/2021, A Brasileira 03/2022, Pousada Convento de Tavira 04/2023 |
| Oportunidades abertas                                        | 30                                                                                                           |
| Linhas de produto                                            | 310                                                                                                          |
| Tarefas (chamadas e emails)                                  | 426                                                                                                          |
| Reuniões com resumo                                          | 18                                                                                                           |
| Papéis de contacto                                           | 169                                                                                                          |
| Propostas (Quotes sincronizadas com a oportunidade)          | 142: 19 apresentadas, 44 aceites, 79 recusadas (com o motivo e as palavras do cliente)                       |
| Primeiras versões substituídas (Passo 7)                     | 6, 8 % mais caras, em oportunidades perdidas                                                                 |

## Registos de demonstração

| Herói     | Oportunidade                                                                      | Fase                 | Valor    | O que tem                                                                                         |
| --------- | --------------------------------------------------------------------------------- | -------------------- | -------- | ------------------------------------------------------------------------------------------------- |
| Comercial | Grande Real Santa Eulália Resort Hotel Spa · Substituição de confeção · 2026-08   | Proposta             | 45 000 € | última atividade há 23 dias; 2 últimos emails por abrir; 1 reunião(ões); risco esperado Alto (60) |
| Role-play | Cervejaria Ramiro · Projeto de cozinha · 2026-06                                  | Negociação           | 63 250 € | última atividade há 6 dias; emails abertos; 1 reunião(ões); risco esperado Baixo (0)              |
| Quotation | Hotel Vila Galé Collection Ponte de Lima Vineyards · Projeto de cozinha · 2026-09 | Levantamento técnico | 75 000 € | última atividade há 5 dias; emails abertos; 2 reunião(ões); risco esperado Baixo (0)              |
| Controlo  | A Brasileira · Substituição de cafetaria · 2026-10                                | Proposta             | 12 050 € | última atividade há 3 dias; emails abertos; 0 reunião(ões); risco esperado Baixo (0)              |

## Pipeline aberto e risco esperado

Pesos da Fase 2.1 do roadmap: sem atividade há 21+ dias 35 (14+ dias 17,5), 2 últimos emails por abrir 25, data de fecho ultrapassada 20, sem Decisor 10. Alto ≥ 60, Médio 30–59, Baixo < 30. A regra “fase parada” fica de fora porque o histórico de fases não pode ser criado com datas passadas.

| Conta                                              | Tipo               | Fase                 | Valor    | Fecho               | Sem atividade (dias) | Emails por abrir | Sem decisor | Risco        |
| -------------------------------------------------- | ------------------ | -------------------- | -------- | ------------------- | -------------------- | ---------------- | ----------- | ------------ |
| Lx Boutique Hotel                                  | Substituição       | Proposta             | 2 650 €  | 2026-10-15 (passou) | 28                   | sim              |             | Alto (80)    |
| Hotel Mercure Porto Gaia                           | Contrato           | Negociação           | 1 650 €  | 2026-10-08 (passou) | 26                   |                  | sim         | Alto (65)    |
| Telepizza Braga                                    | Substituição       | Qualificação         | 12 000 € | 2026-10-18 (passou) | 30                   |                  | sim         | Alto (65)    |
| Hotel Vila Galé Santa Cruz                         | Projeto de cozinha | Levantamento técnico | 71 000 € | 2026-10-20 (passou) | 16                   | sim              |             | Alto (62.5)  |
| Grande Real Santa Eulália Resort Hotel Spa         | Substituição       | Proposta             | 45 000 € | 2026-11-28          | 23                   | sim              |             | Alto (60)    |
| Pousada de Viseu                                   | Projeto de cozinha | Proposta             | 16 650 € | 2026-11-12          | 24                   | sim              |             | Alto (60)    |
| TOPO Martim Moniz                                  | Contrato           | Renovação            | 1 248 €  | 2026-11-22          | 22                   |                  | sim         | Médio (45)   |
| Pastéis de Belém                                   | Substituição       | Proposta             | 4 300 €  | 2026-10-13 (passou) | 4                    | sim              |             | Médio (45)   |
| Hotel Rural da Barrosinha                          | Projeto de cozinha | Proposta             | 30 800 € | 2026-11-17          | 17                   | sim              |             | Médio (42.5) |
| Casas da Lapa                                      | Substituição       | Proposta             | 4 600 €  | 2026-10-17 (passou) | 15                   |                  |             | Médio (37.5) |
| Pousada Mosteiro de Guimarães                      | Contrato           | Renovação            | 1 650 €  | 2026-12-03          | 25                   |                  |             | Médio (35)   |
| Restaurante Fialho                                 | Projeto de cozinha | Qualificação         | 31 000 € | 2027-01-06          | 9                    | sim              | sim         | Médio (35)   |
| Confeitaria Nacional                               | Substituição       | Qualificação         | 5 000 €  | 2026-11-22          | 25                   |                  |             | Médio (35)   |
| Aldeia da Pedralva                                 | Contrato           | Renovação            | 690 €    | 2026-10-19 (passou) | 6                    |                  | sim         | Médio (30)   |
| Casas do Pastor                                    | Substituição       | Proposta             | 2 900 €  | 2026-11-22          | 10                   | sim              |             | Baixo (25)   |
| Pousada de São Bartolomeu                          | Projeto de cozinha | Qualificação         | 15 000 € | 2026-10-11 (passou) | 9                    |                  |             | Baixo (20)   |
| Fábrica Coffee Roasters - Rua das Flores           | Substituição       | Qualificação         | 12 000 € | 2026-12-02          | 15                   |                  |             | Baixo (17.5) |
| Zé Manel dos Ossos                                 | Substituição       | Proposta             | 8 350 €  | 2026-11-12          | 16                   |                  |             | Baixo (17.5) |
| Liiiving in Porto \| Bonjardim1079 SB              | Contrato           | Renovação            | 456 €    | 2026-11-17          | 8                    |                  | sim         | Baixo (10)   |
| Restaurante Ramires                                | Substituição       | Qualificação         | 8 000 €  | 2026-12-02          | 3                    |                  | sim         | Baixo (10)   |
| Cervejaria Ramiro                                  | Projeto de cozinha | Negociação           | 63 250 € | 2026-12-08          | 6                    |                  |             | Baixo (0)    |
| Hotel Vila Galé Collection Ponte de Lima Vineyards | Projeto de cozinha | Levantamento técnico | 75 000 € | 2026-12-23          | 5                    |                  |             | Baixo (0)    |
| A Brasileira                                       | Substituição       | Proposta             | 12 050 € | 2026-11-13          | 3                    |                  |             | Baixo (0)    |
| Pousada Convento de Tavira                         | Substituição       | Proposta             | 6 150 €  | 2026-11-27          | 5                    |                  |             | Baixo (0)    |
| Cantinho do Avillez Porto                          | Contrato           | Negociação           | 3 900 €  | 2026-12-07          | 2                    |                  |             | Baixo (0)    |
| A Padaria Portuguesa - Sá da Bandeira              | Substituição       | Proposta             | 2 900 €  | 2026-11-22          | 7                    |                  |             | Baixo (0)    |
| Quinta da Barra By Algartur                        | Substituição       | Qualificação         | 5 000 €  | 2026-12-12          | 4                    |                  |             | Baixo (0)    |
| Pousada do Castelo de Alvito                       | Substituição       | Proposta             | 2 150 €  | 2026-11-20          | 6                    |                  |             | Baixo (0)    |
| Frangasqueira Nacional                             | Projeto de cozinha | Levantamento técnico | 40 000 € | 2026-12-22          | 10                   |                  |             | Baixo (0)    |
| Café Arcada                                        | Substituição       | Qualificação         | 12 000 € | 2026-12-07          | 5                    |                  |             | Baixo (0)    |

## Histórico fechado por mês

| Mês     | Ganhas | Valor ganho | Perdidas |
| ------- | ------ | ----------- | -------- |
| 2025-09 | 1      | 14 250 €    | 0        |
| 2025-10 | 2      | 7 740 €     | 1        |
| 2025-11 | 6      | 27 162 €    | 10       |
| 2025-12 | 4      | 31 840 €    | 9        |
| 2026-01 | 1      | 456 €       | 8        |
| 2026-02 | 2      | 21 000 €    | 4        |
| 2026-03 | 0      | 0 €         | 7        |
| 2026-04 | 5      | 32 240 €    | 3        |
| 2026-05 | 4      | 10 908 €    | 7        |
| 2026-06 | 2      | 24 400 €    | 4        |
| 2026-07 | 3      | 31 600 €    | 12       |
| 2026-08 | 3      | 30 350 €    | 8        |
| 2026-09 | 5      | 9 240 €     | 3        |
| 2026-10 | 3      | 31 098 €    | 3        |

Motivos de perda: Concorrência 20, Preço 19, Projeto adiado 15, Sem orçamento 13, Prazo de entrega 7, Eficiência energética 5.

## Contactos (fictícios)

| Conta                                                     | Nome               | Cargo                        | Canal preferido |
| --------------------------------------------------------- | ------------------ | ---------------------------- | --------------- |
| Grande Real Santa Eulália Resort Hotel Spa                | Rui Matos          | Diretor de F&B               | Telefone        |
| Grande Real Santa Eulália Resort Hotel Spa                | Marta Seixas       | Chef executivo               | Presencial      |
| Hotel Mercure Porto Gaia                                  | Raquel Mendes      | Diretora de F&B              | Email           |
| Hotel Mercure Porto Gaia                                  | Carla Almeida      | Chef executivo               | Email           |
| Pousada Convento de Tavira                                | Pedro Vieira       | Diretor de F&B               | Email           |
| Pousada Convento de Tavira                                | Gonçalo Nunes      | Chef de cozinha              | Email           |
| Pousada de Viseu                                          | Gonçalo Vieira     | Diretor de F&B               | Telefone        |
| Pousada de Viseu                                          | Nuno Reis          | Chef de cozinha              | WhatsApp        |
| Pousada Mosteiro de Guimarães                             | Catarina Cunha     | Diretora de F&B              | Email           |
| Pousada Mosteiro de Guimarães                             | Catarina Reis      | Chef de cozinha              | Telefone        |
| Casas da Lapa                                             | Sofia Faria        | Diretora-geral               | Email           |
| Aldeia da Pedralva                                        | Patrícia Valente   | Gerente                      | Telefone        |
| Casas do Pastor                                           | Ana Neves          | Gerente                      | Email           |
| Liiiving in Porto \| Bonjardim1079 SB                     | Marta Quintela     | Gestora de alojamento        | Telefone        |
| Quinta da Barra By Algartur                               | Helena Reis        | Gestora de alojamento        | Email           |
| A Brasileira                                              | Duarte Reis        | Gerente                      | WhatsApp        |
| Café Arcada                                               | Catarina Brito     | Gerente                      | WhatsApp        |
| Fábrica Coffee Roasters - Rua das Flores                  | Raquel Neves       | Gerente                      | Telefone        |
| Confeitaria Nacional                                      | Jorge Neves        | Gerente                      | WhatsApp        |
| A Padaria Portuguesa - Sá da Bandeira                     | Rita Monteiro      | Gerente                      | Telefone        |
| TOPO Martim Moniz                                         | Sérgio Carvalho    | Gerente                      | Email           |
| Cantinho do Avillez Porto                                 | Sofia Machado      | Chef executivo               | Telefone        |
| Cantinho do Avillez Porto                                 | Luísa Brito        | Responsável de compras       | Telefone        |
| Restaurante Ramires                                       | Carla Machado      | Chef executivo               | Email           |
| Restaurante Ramires                                       | Duarte Valente     | Responsável de compras       | Telefone        |
| Cervejaria Ramiro                                         | Nuno Valente       | Chef executivo               | Presencial      |
| Cervejaria Ramiro                                         | Sofia Quintela     | Responsável de compras       | Email           |
| Hotel Vila Galé Collection Ponte de Lima Vineyards        | Helena Cardoso     | Diretora de F&B              | Email           |
| Hotel Vila Galé Collection Ponte de Lima Vineyards        | Tiago Barros       | Chef de cozinha              | Email           |
| Lx Boutique Hotel                                         | Ana Fernandes      | Diretora de F&B              | Telefone        |
| Lx Boutique Hotel                                         | Vasco Fernandes    | Chef executivo               | Telefone        |
| Hotel Vila Galé Santa Cruz                                | Miguel Ramos       | Diretor de F&B               | Email           |
| Hotel Vila Galé Santa Cruz                                | Paulo Vieira       | Chef executivo               | Telefone        |
| Pousada de São Bartolomeu                                 | Sofia Rocha        | Diretora de F&B              | WhatsApp        |
| Pousada de São Bartolomeu                                 | Tiago Carvalho     | Chef de cozinha              | WhatsApp        |
| Pousada do Castelo de Alvito                              | Ana Ribeiro        | Diretora de F&B              | WhatsApp        |
| Pousada do Castelo de Alvito                              | Vítor Brito        | Chef de cozinha              | Presencial      |
| Hotel Rural da Barrosinha                                 | Miguel Neves       | Diretor-geral                | Telefone        |
| Restaurante Fialho                                        | Raquel Brito       | Chef executivo               | Email           |
| Restaurante Fialho                                        | Duarte Teixeira    | Responsável de compras       | Telefone        |
| Zé Manel dos Ossos                                        | Catarina Antunes   | Chef executivo               | Telefone        |
| Pastéis de Belém                                          | Filipa Rocha       | Gerente                      | WhatsApp        |
| Telepizza Braga                                           | Beatriz Carvalho   | Gerente de loja              | Email           |
| Telepizza Braga                                           | Patrícia Fernandes | Responsável de manutenção    | Telefone        |
| Frangasqueira Nacional                                    | Joana Quintela     | Gerente de loja              | Telefone        |
| Frangasqueira Nacional                                    | André Reis         | Responsável de manutenção    | WhatsApp        |
| Vila Galé - Sociedade de Empreendimentos Turísticos, S.A. | Patrícia Monteiro  | Diretora de compras do grupo | Email           |

## Emails de clientes (Passo 6, emails por responder)

Recebidos pelo comercial Ricardo Quaresma, com a hora contada para trás a partir do momento em que o último script corre. Seis esperam resposta; dois já foram respondidos (por email e por chamada) e não aparecem na lista do agente.

| De                | Conta                                                     | Há (horas) | Estado | Assunto                                  | Resposta        |
| ----------------- | --------------------------------------------------------- | ---------- | ------ | ---------------------------------------- | --------------- |
| Filipa Rocha      | Pastéis de Belém                                          | 3          | Novo   | Câmara frigorífica avariada outra vez    |                 |
| Nuno Valente      | Cervejaria Ramiro                                         | 26         | Lido   | Proposta da cozinha                      |                 |
| Catarina Cunha    | Pousada Mosteiro de Guimarães                             | 50         | Lido   | Renovação do contrato de assistência     |                 |
| Miguel Ramos      | Hotel Vila Galé Santa Cruz                                | 70         | Novo   | Levantamento técnico da cozinha          |                 |
| Patrícia Monteiro | Vila Galé - Sociedade de Empreendimentos Turísticos, S.A. | 8          | Novo   | Proposta para a cozinha de Ponte de Lima |                 |
| Tiago Carvalho    | Pousada de São Bartolomeu                                 | 100        | Lido   | Catálogo de fornos                       |                 |
| Duarte Reis       | A Brasileira                                              | 72         | Lido   | Entrega da máquina de café               | email há 48 h   |
| Pedro Vieira      | Pousada Convento de Tavira                                | 96         | Lido   | Instalação da máquina de lavar           | chamada há 72 h |

Carregar: os scripts `data/passo3/apex/1-` a `31-` por ordem (contactos primeiro), com `sf apex run --file`. Limpar: `0-limpar.apex`.
