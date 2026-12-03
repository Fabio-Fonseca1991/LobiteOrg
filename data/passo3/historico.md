# Passo 3 · histórico e registos de demonstração

Gerado por `scripts/passo3/build_historico.py` (data de referência 2026-12-03). **Tudo é simulado** e marcado: as oportunidades começam a descrição por “Histórico simulado (Passo 3)”, os contactos são pessoas fictícias com email `@exemplo.invalid`. As contas, os produtos e os preços vêm dos Passos 1 e 2. Desde o Passo 7, as oportunidades, as propostas, as tarefas e as reuniões são do comercial Ricardo Quaresma.

| Registo                                                      | Quantidade                                                                                                   |
| ------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------ |
| Contas com oportunidades                                     | 30                                                                                                           |
| Contactos (fictícios)                                        | 47                                                                                                           |
| Oportunidades fechadas (12/2025 a 12/2026)                   | 60: 26 ganhas, 34 perdidas                                                                                   |
| Primeiras compras antigas (Passo 7, desconto de fidelização) | Grande Real Santa Eulália Resort Hotel Spa 06/2021, A Brasileira 03/2022, Pousada Convento de Tavira 04/2023 |
| Oportunidades abertas                                        | 30                                                                                                           |
| Linhas de produto                                            | 180                                                                                                          |
| Tarefas (chamadas e emails)                                  | 55                                                                                                           |
| Reuniões com resumo                                          | 8                                                                                                            |
| Papéis de contacto                                           | 104                                                                                                          |
| Propostas (Quotes sincronizadas com a oportunidade)          | 82: 19 apresentadas, 29 aceites, 34 recusadas (com o motivo e as palavras do cliente)                        |
| Primeiras versões substituídas (Passo 7)                     | 6, 8 % mais caras, em oportunidades perdidas                                                                 |

## Registos de demonstração

| Herói     | Oportunidade                                                                      | Fase                 | Valor    | O que tem                                                                                         |
| --------- | --------------------------------------------------------------------------------- | -------------------- | -------- | ------------------------------------------------------------------------------------------------- |
| Comercial | Grande Real Santa Eulália Resort Hotel Spa · Substituição de confeção · 2026-09   | Proposta             | 45 000 € | última atividade há 23 dias; 2 últimos emails por abrir; 1 reunião(ões); risco esperado Alto (60) |
| Role-play | Cervejaria Ramiro · Projeto de cozinha · 2026-08                                  | Negociação           | 63 250 € | última atividade há 6 dias; emails abertos; 1 reunião(ões); risco esperado Baixo (0)              |
| Quotation | Hotel Vila Galé Collection Ponte de Lima Vineyards · Projeto de cozinha · 2026-11 | Levantamento técnico | 75 000 € | última atividade há 5 dias; emails abertos; 2 reunião(ões); risco esperado Baixo (0)              |
| Controlo  | A Brasileira · Substituição de cafetaria · 2026-11                                | Proposta             | 12 050 € | última atividade há 3 dias; emails abertos; 0 reunião(ões); risco esperado Baixo (0)              |

## Pipeline aberto e risco esperado

Pesos da Fase 2.1 do roadmap: sem atividade há 21+ dias 35 (14+ dias 17,5), 2 últimos emails por abrir 25, data de fecho ultrapassada 20, sem Decisor 10. Alto ≥ 60, Médio 30–59, Baixo < 30. A regra “fase parada” fica de fora porque o histórico de fases não pode ser criado com datas passadas.

| Conta                                              | Tipo               | Fase                 | Valor    | Fecho               | Sem atividade (dias) | Emails por abrir | Sem decisor | Risco        |
| -------------------------------------------------- | ------------------ | -------------------- | -------- | ------------------- | -------------------- | ---------------- | ----------- | ------------ |
| Lx Boutique Hotel                                  | Substituição       | Proposta             | 6 050 €  | 2026-11-25 (passou) | 28                   | sim              |             | Alto (80)    |
| Hotel Mercure Porto Gaia                           | Contrato           | Negociação           | 1 650 €  | 2026-11-18 (passou) | 26                   |                  | sim         | Alto (65)    |
| Telepizza Braga                                    | Substituição       | Qualificação         | 8 000 €  | 2026-11-28 (passou) | 30                   |                  | sim         | Alto (65)    |
| Hotel Vila Galé Santa Cruz                         | Projeto de cozinha | Levantamento técnico | 71 000 € | 2026-11-30 (passou) | 16                   | sim              |             | Alto (62.5)  |
| Grande Real Santa Eulália Resort Hotel Spa         | Substituição       | Proposta             | 45 000 € | 2027-01-08          | 23                   | sim              |             | Alto (60)    |
| Pousada de Viseu                                   | Projeto de cozinha | Proposta             | 12 000 € | 2026-12-23          | 24                   | sim              |             | Alto (60)    |
| TOPO Martim Moniz                                  | Contrato           | Renovação            | 1 968 €  | 2027-01-02          | 22                   |                  | sim         | Médio (45)   |
| Pastéis de Belém                                   | Substituição       | Proposta             | 4 550 €  | 2026-11-23 (passou) | 4                    | sim              |             | Médio (45)   |
| Hotel Rural da Barrosinha                          | Projeto de cozinha | Proposta             | 17 900 € | 2026-12-28          | 17                   | sim              |             | Médio (42.5) |
| Casas da Lapa                                      | Substituição       | Proposta             | 2 200 €  | 2026-11-27 (passou) | 15                   |                  |             | Médio (37.5) |
| Pousada Mosteiro de Guimarães                      | Contrato           | Renovação            | 1 650 €  | 2027-01-13          | 25                   |                  |             | Médio (35)   |
| Restaurante Fialho                                 | Projeto de cozinha | Qualificação         | 31 000 € | 2027-02-16          | 9                    | sim              | sim         | Médio (35)   |
| Confeitaria Nacional                               | Substituição       | Qualificação         | 8 000 €  | 2027-01-02          | 25                   |                  |             | Médio (35)   |
| Aldeia da Pedralva                                 | Contrato           | Renovação            | 380 €    | 2026-11-29 (passou) | 6                    |                  | sim         | Médio (30)   |
| Casas do Pastor                                    | Substituição       | Proposta             | 2 900 €  | 2027-01-02          | 10                   | sim              |             | Baixo (25)   |
| Pousada de São Bartolomeu                          | Projeto de cozinha | Qualificação         | 15 000 € | 2026-11-21 (passou) | 9                    |                  |             | Baixo (20)   |
| Fábrica Coffee Roasters - Rua das Flores           | Substituição       | Qualificação         | 12 000 € | 2027-01-12          | 15                   |                  |             | Baixo (17.5) |
| Zé Manel dos Ossos                                 | Substituição       | Proposta             | 4 550 €  | 2026-12-23          | 16                   |                  |             | Baixo (17.5) |
| Liiiving in Porto \| Bonjardim1079 SB              | Contrato           | Renovação            | 456 €    | 2026-12-28          | 8                    |                  | sim         | Baixo (10)   |
| Restaurante Ramires                                | Substituição       | Qualificação         | 3 000 €  | 2027-01-12          | 3                    |                  | sim         | Baixo (10)   |
| Cervejaria Ramiro                                  | Projeto de cozinha | Negociação           | 63 250 € | 2027-01-18          | 6                    |                  |             | Baixo (0)    |
| Hotel Vila Galé Collection Ponte de Lima Vineyards | Projeto de cozinha | Levantamento técnico | 75 000 € | 2027-02-02          | 5                    |                  |             | Baixo (0)    |
| A Brasileira                                       | Substituição       | Proposta             | 12 050 € | 2026-12-24          | 3                    |                  |             | Baixo (0)    |
| Pousada Convento de Tavira                         | Substituição       | Proposta             | 5 900 €  | 2027-01-07          | 5                    |                  |             | Baixo (0)    |
| Cantinho do Avillez Porto                          | Contrato           | Negociação           | 3 900 €  | 2027-01-17          | 2                    |                  |             | Baixo (0)    |
| A Padaria Portuguesa - Sá da Bandeira              | Substituição       | Proposta             | 2 900 €  | 2027-01-02          | 7                    |                  |             | Baixo (0)    |
| Quinta da Barra By Algartur                        | Substituição       | Qualificação         | 8 000 €  | 2027-01-22          | 4                    |                  |             | Baixo (0)    |
| Pousada do Castelo de Alvito                       | Substituição       | Proposta             | 1 950 €  | 2026-12-31          | 6                    |                  |             | Baixo (0)    |
| Frangasqueira Nacional                             | Projeto de cozinha | Levantamento técnico | 40 000 € | 2027-02-01          | 10                   |                  |             | Baixo (0)    |
| Café Arcada                                        | Substituição       | Qualificação         | 8 000 €  | 2027-01-17          | 5                    |                  |             | Baixo (0)    |

## Histórico fechado por mês

| Mês     | Ganhas | Valor ganho | Perdidas |
| ------- | ------ | ----------- | -------- |
| 2025-09 | 1      | 14 250 €    | 0        |
| 2025-11 | 1      | 7 300 €     | 0        |
| 2025-12 | 3      | 50 100 €    | 2        |
| 2026-01 | 2      | 12 350 €    | 3        |
| 2026-02 | 3      | 19 090 €    | 0        |
| 2026-03 | 0      | 0 €         | 3        |
| 2026-04 | 2      | 2 340 €     | 2        |
| 2026-05 | 1      | 840 €       | 6        |
| 2026-06 | 2      | 26 800 €    | 0        |
| 2026-07 | 1      | 17 800 €    | 5        |
| 2026-08 | 2      | 5 740 €     | 5        |
| 2026-09 | 5      | 10 246 €    | 4        |
| 2026-10 | 3      | 6 640 €     | 4        |

Motivos de perda: Concorrência 10, Preço 8, Sem orçamento 5, Prazo de entrega 5, Projeto adiado 3, Eficiência energética 3.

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

Carregar: os scripts `data/passo3/apex/1-` a `15-` por ordem (contactos primeiro), com `sf apex run --file`. Limpar: `0-limpar.apex`.
