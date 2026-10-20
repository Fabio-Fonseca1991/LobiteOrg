# Passo 3 · histórico e registos de demonstração

Gerado por `scripts/passo3/build_historico.py` (data de referência 2026-10-15). **Tudo é simulado** e marcado: as oportunidades começam a descrição por “Histórico simulado (Passo 3)”, os contactos são pessoas fictícias com email `@exemplo.invalid`. As contas, os produtos e os preços vêm dos Passos 1 e 2.

| Registo                                             | Quantidade                                     |
| --------------------------------------------------- | ---------------------------------------------- |
| Contas com oportunidades                            | 30                                             |
| Contactos (fictícios)                               | 47                                             |
| Oportunidades fechadas (10/2025 a 10/2026)          | 120: 45 ganhas, 75 perdidas                    |
| Oportunidades abertas                               | 30                                             |
| Linhas de produto                                   | 297                                            |
| Tarefas (chamadas e emails)                         | 414                                            |
| Reuniões com resumo                                 | 18                                             |
| Papéis de contacto                                  | 168                                            |
| Propostas (Quotes sincronizadas com a oportunidade) | 139: 19 apresentadas, 45 aceites, 75 recusadas |

## Registos de demonstração

| Herói     | Oportunidade                                                                      | Fase                 | Valor    | O que tem                                                                                         |
| --------- | --------------------------------------------------------------------------------- | -------------------- | -------- | ------------------------------------------------------------------------------------------------- |
| Comercial | Grande Real Santa Eulália Resort Hotel Spa · Substituição de confeção · 2026-08   | Proposta             | 45 000 € | última atividade há 23 dias; 2 últimos emails por abrir; 1 reunião(ões); risco esperado Alto (60) |
| Role-play | Cervejaria Ramiro · Projeto de cozinha · 2026-06                                  | Negociação           | 63 250 € | última atividade há 6 dias; emails abertos; 1 reunião(ões); risco esperado Baixo (0)              |
| Quotation | Hotel Vila Galé Collection Ponte de Lima Vineyards · Projeto de cozinha · 2026-09 | Levantamento técnico | 75 000 € | última atividade há 5 dias; emails abertos; 2 reunião(ões); risco esperado Baixo (0)              |
| Controlo  | A Brasileira · Substituição de cafetaria · 2026-09                                | Proposta             | 12 050 € | última atividade há 3 dias; emails abertos; 0 reunião(ões); risco esperado Baixo (0)              |

## Pipeline aberto e risco esperado

Pesos da Fase 2.1 do roadmap: sem atividade há 21+ dias 35 (14+ dias 17,5), 2 últimos emails por abrir 25, data de fecho ultrapassada 20, sem Decisor 10. Alto ≥ 60, Médio 30–59, Baixo < 30. A regra “fase parada” fica de fora porque o histórico de fases não pode ser criado com datas passadas.

| Conta                                              | Tipo               | Fase                 | Valor    | Fecho               | Sem atividade (dias) | Emails por abrir | Sem decisor | Risco        |
| -------------------------------------------------- | ------------------ | -------------------- | -------- | ------------------- | -------------------- | ---------------- | ----------- | ------------ |
| Lx Boutique Hotel                                  | Substituição       | Proposta             | 4 600 €  | 2026-10-07 (passou) | 28                   | sim              |             | Alto (80)    |
| Hotel Mercure Porto Gaia                           | Contrato           | Negociação           | 1 650 €  | 2026-09-30 (passou) | 26                   |                  | sim         | Alto (65)    |
| Telepizza Braga                                    | Substituição       | Qualificação         | 8 000 €  | 2026-10-10 (passou) | 30                   |                  | sim         | Alto (65)    |
| Hotel Vila Galé Santa Cruz                         | Projeto de cozinha | Levantamento técnico | 71 000 € | 2026-10-12 (passou) | 16                   | sim              |             | Alto (62.5)  |
| Grande Real Santa Eulália Resort Hotel Spa         | Substituição       | Proposta             | 45 000 € | 2026-11-20          | 23                   | sim              |             | Alto (60)    |
| Pousada de Viseu                                   | Projeto de cozinha | Proposta             | 25 950 € | 2026-11-04          | 24                   | sim              |             | Alto (60)    |
| TOPO Martim Moniz                                  | Contrato           | Renovação            | 1 650 €  | 2026-11-14          | 22                   |                  | sim         | Médio (45)   |
| Pastéis de Belém                                   | Substituição       | Proposta             | 9 100 €  | 2026-10-05 (passou) | 4                    | sim              |             | Médio (45)   |
| Hotel Rural da Barrosinha                          | Projeto de cozinha | Proposta             | 24 350 € | 2026-11-09          | 17                   | sim              |             | Médio (42.5) |
| Casas da Lapa                                      | Substituição       | Proposta             | 4 100 €  | 2026-10-09 (passou) | 15                   |                  |             | Médio (37.5) |
| Pousada Mosteiro de Guimarães                      | Contrato           | Renovação            | 1 650 €  | 2026-11-25          | 25                   |                  |             | Médio (35)   |
| Restaurante Fialho                                 | Projeto de cozinha | Qualificação         | 31 000 € | 2026-12-29          | 9                    | sim              | sim         | Médio (35)   |
| Confeitaria Nacional                               | Substituição       | Qualificação         | 3 000 €  | 2026-11-14          | 25                   |                  |             | Médio (35)   |
| Aldeia da Pedralva                                 | Contrato           | Renovação            | 380 €    | 2026-10-11 (passou) | 6                    |                  | sim         | Médio (30)   |
| Casas do Pastor                                    | Substituição       | Proposta             | 2 900 €  | 2026-11-14          | 10                   | sim              |             | Baixo (25)   |
| Pousada de São Bartolomeu                          | Projeto de cozinha | Qualificação         | 15 000 € | 2026-10-03 (passou) | 9                    |                  |             | Baixo (20)   |
| Fábrica Coffee Roasters - Rua das Flores           | Substituição       | Qualificação         | 5 000 €  | 2026-11-24          | 15                   |                  |             | Baixo (17.5) |
| Zé Manel dos Ossos                                 | Substituição       | Proposta             | 12 150 € | 2026-11-04          | 16                   |                  |             | Baixo (17.5) |
| Liiiving in Porto \| Bonjardim1079 SB              | Contrato           | Renovação            | 1 140 €  | 2026-11-09          | 8                    |                  | sim         | Baixo (10)   |
| Restaurante Ramires                                | Substituição       | Qualificação         | 12 000 € | 2026-11-24          | 3                    |                  | sim         | Baixo (10)   |
| Cervejaria Ramiro                                  | Projeto de cozinha | Negociação           | 63 250 € | 2026-11-30          | 6                    |                  |             | Baixo (0)    |
| Hotel Vila Galé Collection Ponte de Lima Vineyards | Projeto de cozinha | Levantamento técnico | 75 000 € | 2026-12-15          | 5                    |                  |             | Baixo (0)    |
| A Brasileira                                       | Substituição       | Proposta             | 12 050 € | 2026-11-05          | 3                    |                  |             | Baixo (0)    |
| Pousada Convento de Tavira                         | Substituição       | Proposta             | 5 900 €  | 2026-11-19          | 5                    |                  |             | Baixo (0)    |
| Cantinho do Avillez Porto                          | Contrato           | Negociação           | 3 900 €  | 2026-11-29          | 2                    |                  |             | Baixo (0)    |
| A Padaria Portuguesa - Sá da Bandeira              | Substituição       | Proposta             | 2 650 €  | 2026-11-14          | 7                    |                  |             | Baixo (0)    |
| Quinta da Barra By Algartur                        | Substituição       | Qualificação         | 12 000 € | 2026-12-04          | 4                    |                  |             | Baixo (0)    |
| Pousada do Castelo de Alvito                       | Substituição       | Proposta             | 9 250 €  | 2026-11-12          | 6                    |                  |             | Baixo (0)    |
| Frangasqueira Nacional                             | Projeto de cozinha | Levantamento técnico | 40 000 € | 2026-12-14          | 10                   |                  |             | Baixo (0)    |
| Café Arcada                                        | Substituição       | Qualificação         | 3 000 €  | 2026-11-29          | 5                    |                  |             | Baixo (0)    |

## Histórico fechado por mês

| Mês     | Ganhas | Valor ganho | Perdidas |
| ------- | ------ | ----------- | -------- |
| 2025-09 | 1      | 14 250 €    | 0        |
| 2025-10 | 4      | 37 246 €    | 5        |
| 2025-11 | 4      | 50 280 €    | 6        |
| 2025-12 | 4      | 10 824 €    | 6        |
| 2026-01 | 1      | 1 650 €     | 4        |
| 2026-02 | 2      | 21 000 €    | 4        |
| 2026-03 | 4      | 5 330 €     | 10       |
| 2026-04 | 2      | 15 800 €    | 5        |
| 2026-05 | 5      | 21 186 €    | 7        |
| 2026-06 | 5      | 44 540 €    | 7        |
| 2026-07 | 3      | 11 332 €    | 10       |
| 2026-08 | 2      | 27 100 €    | 7        |
| 2026-09 | 5      | 14 924 €    | 1        |
| 2026-10 | 3      | 26 400 €    | 3        |

Motivos de perda: Concorrência 19, Preço 18, Sem orçamento 16, Projeto adiado 11, Prazo de entrega 6, Eficiência energética 5.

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

Recebidos por quem corre o último script, com a hora contada para trás a partir desse momento. Seis esperam resposta; dois já foram respondidos (por email e por chamada) e não aparecem na lista do agente.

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

Carregar: os scripts `data/passo3/apex/1-` a `25-` por ordem (contactos primeiro), com `sf apex run --file`. Limpar: `0-limpar.apex`.
