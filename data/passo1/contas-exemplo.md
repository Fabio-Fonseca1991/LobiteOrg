# Passo 1 · Contas de exemplo (dados reais + dados comerciais simulados)

Gerado por `scripts/passo1/build_contas_exemplo.py`. Nome, tipologia, classificação, capacidade, morada e nº de registo vêm de fontes públicas; os dados comerciais (cliente/prospect, concorrente, contratos, encomendas, colaboradores, sazonalidade, lugares, refeições) são **simulados** e assinalados na descrição de cada conta. Não se guardam nomes nem NIF de pessoas singulares.

## Entidades

| Entidade | Gestão | Nº unidades | Fonte das unidades |
|---|---|---|---|
| Real Hotels Group (Bernardino Gomes - Gestão Hoteira, S.A.) | Cadeia nacional | 9 | RNET: hotéis explorados pela entidade |
| Vila Galé - Sociedade de Empreendimentos Turísticos, S.A. | Cadeia nacional | 52 | imprensa (ECO, 2026: 52 hotéis, ~5000 colaboradores) |
| Portis Hotéis Portugueses, S.A. | Cadeia nacional | 16 | RNET: hotéis explorados pela entidade |
| Grupo Pestana Pousadas - Investimentos Turísticos, S.A. | Cadeia nacional | 23 | RNET: pousadas exploradas pela entidade |
| Fundação INATEL | Cadeia nacional | 11 | RNET: unidades exploradas pela entidade |
| Liiiving (gestor de AL) | Gestor de AL | 145 | RNAL: registos com a marca no nome |
| LovelyStay (gestor de AL) | Gestor de AL | 29 | RNAL: registos com a marca no nome |
| Hello Lisbon (gestor de AL) | Gestor de AL | 14 | RNAL: registos com a marca no nome |
| Algartur (gestor de AL) | Gestor de AL | 27 | RNAL: registos com a marca no nome |
| Portugal Active (gestor de AL) | Gestor de AL | 15 | RNAL: registos com a marca no nome |
| A Padaria Portuguesa | Cadeia nacional | 81 | imprensa (Echo Boomer / Jornal Económico, 2025: 81 lojas) |
| Telepizza Portugal | Cadeia internacional | 160 | imprensa (Grande Consumo: 160 lojas) |
| Fábrica Coffee Roasters | Cadeia nacional | 3 | OpenStreetMap / Perfect Daily Grind: 3 cafés |
| TOPO (bares rooftop) | Cadeia nacional | 2 | guias publicados: TOPO Chiado e TOPO Martim Moniz |
| Grupo José Avillez | Cadeia nacional | 15 | imprensa (travelguys.fr, dez/2024: ~15 restaurantes) |

## Estabelecimentos

| # | Estabelecimento | Tipo | Conta-mãe | Capacidade | Região | Potencial esperado | Fonte | Serve para testar |
|---|---|---|---|---|---|---|---|---|
| H1 | Grande Real Santa Eulália Resort Hotel Spa | Hotel | Real Hotels Group | 187 quartos | Algarve | A | RNET nº 547 | Janela de obras em janeiro e decisor no grupo |
| H2 | Lx Boutique Hotel | Hotel | — | 68 quartos | Grande Lisboa | B | RNET nº 4837 | Hotel médio independente (~média nacional de 64 quartos) |
| H3 | Hotel Mercure Porto Gaia | Hotel | Portis Hotéis Portugueses, S.A. | 104 quartos | Norte | A | RNET nº 378 | Ex-cliente de cadeia internacional; renovação de assistência |
| H4 | Hotel Vitória | Hotel | — | 21 quartos | Centro | C | RNET nº 3731 | Hotel pequeno, cozinha com mais de 20 anos |
| H5 | Hotel Vila Galé Santa Cruz | Hotel | Vila Galé - Sociedade de Empreendimentos Turísticos, S.A. | 162 quartos | RA Madeira | A | Visit Portugal | Ilhas: risco de prazo por transporte marítimo |
| P1 | Pousada Convento de Tavira | Pousada | Grupo Pestana Pousadas - Investimentos Turísticos, S.A. | 36 quartos | Algarve | A | RNET nº 1547 | Pousada de cadeia no Algarve |
| P2 | Pousada de Viseu | Pousada | Grupo Pestana Pousadas - Investimentos Turísticos, S.A. | 84 quartos | Centro | A | RNET nº 1486 | Compras centrais tornam a pousada A |
| P3 | Pousada Mosteiro de Guimarães | Pousada | Grupo Pestana Pousadas - Investimentos Turísticos, S.A. | 51 quartos | Norte | A | RNET nº 1535 | Contrato de assistência a terminar |
| P4 | Pousada de São Bartolomeu | Pousada | — | 28 quartos | Norte | C | RNET nº 3579 | Pousada independente com menos de 30 quartos (C) |
| P5 | Pousada do Castelo de Alvito | Pousada | — | 20 quartos | Alentejo | C | RNET nº 3587 | Época alta na primavera e no outono |
| R1 | Hotel Rural da Barrosinha | Hotel rural | — | 37 quartos | Alentejo | B | RNET nº 1498 | Hotel rural de 4 estrelas, potencial B |
| R2 | Casas da Lapa | Hotel rural | — | 15 quartos | Centro | C | RNET nº 2893 | 5 estrelas pequeno: gama premium mas potencial C |
| R3 | Hotel Vila Galé Collection Ponte de Lima Vineyards | Hotel rural | Vila Galé - Sociedade de Empreendimentos Turísticos, S.A. | 67 quartos | Norte | A | RNET nº 12967 | Grupo com vários tipos de estabelecimento |
| R4 | INATEL Linhares da Beira | Hotel rural | Fundação INATEL | 26 quartos | Centro | A | RNET nº 5518 | Fundação com compras centrais |
| R5 | Sorraia Hotel Rural | Hotel rural | — | 44 quartos | Oeste e Vale do Tejo | B | RNET nº 11521 | Fecha de dezembro a fevereiro: janela de obras no inverno |
| T1 | Aldeia da Pedralva | TER | — | 38 quartos | Algarve | B | RNET nº 1271 | Aldeia turística grande (B) |
| T2 | Quinta de Cabanas Douro Country House | TER | — | 10 quartos | Norte | C | RNET nº 8297 | Agroturismo no Douro |
| T3 | Parque de Natureza de Noudar | TER | — | 13 quartos | Alentejo | C | RNET nº 8336 | Sem estrelas; produtos essenciais; época alta na primavera e no outono |
| T4 | Farm Holidays Silver Coast | TER | — | 7 quartos | Oeste e Vale do Tejo | C | RNET nº 10935 | TER pequeno, todo o ano |
| T5 | Casas do Pastor | TER | — | 7 quartos | Centro | C | RNET nº 3223 | Época alta na neve (Serra da Estrela) |
| H6 | Holiday Inn Algarve Albufeira | Hotel | Real Hotels Group | 193 quartos | Algarve | A | RNET nº 983 | Passo 6: hotel do mesmo grupo a 1,5 km de Grande Real; cozinha com 15 anos |
| H7 | INATEL Albufeira | Hotel | Fundação INATEL | 217 quartos | Algarve | A | RNET nº 4292 | Passo 6: hotel a 1,6 km de Grande Real; contrato de assistência do concorrente a terminar |
| H8 | Real Marina Hotel & Spa | Hotel | Real Hotels Group | 144 quartos | Algarve | A | RNET nº 847 | Passo 6: hotel do mesmo grupo a 34 km de Grande Real (Olhão) |
| H9 | Hotel Real Palácio | Hotel | Real Hotels Group | 147 quartos | Grande Lisboa | A | RNET nº 1346 | Passo 6: hotel em Lisboa perto do Lx Boutique Hotel; contrato a terminar |
| H10 | Hotel Novotel Lisboa | Hotel | Portis Hotéis Portugueses, S.A. | 249 quartos | Grande Lisboa | A | RNET nº 543 | Passo 6: hotel grande em Lisboa; cozinha com 18 anos |
| H11 | Hotel Mercure Porto Centro Sta. Catarina | Hotel | Portis Hotéis Portugueses, S.A. | 145 quartos | Norte | A | RNET nº 3244 | Passo 6: hotel do mesmo operador a 1 km do Mercure Porto Gaia |
| A1 | Liiiving in Porto | Bonjardim1079 SB | AL apartamento | Liiiving | 2 quartos | Norte | A | RNAL nº 180425/AL | Potencial herdado do gestor (145 unidades) |
| A2 | Miraflores Modern Apt w/ Balcony by LovelyStay | AL apartamento | LovelyStay | 3 quartos | Grande Lisboa | A | RNAL nº 177344/AL | Gestor com 29 unidades (A) |
| A3 | Hello Lisbon Baixa Ouro Collection Apartments 3D | AL apartamento | Hello Lisbon | 2 quartos | Grande Lisboa | B | RNAL nº 85620/AL | Gestor com 14 unidades (B) |
| A4 | Casa Veronica | AL apartamento | — | 2 quartos | Algarve | C | RNAL nº 181747/AL | AL independente no Algarve: só consumíveis (C) |
| A5 | Blue House - Bombarda | AL apartamento | — | 1 quartos | Norte | C | RNAL nº 181846/AL | Estúdio independente, o caso mais comum do AL |
| M1 | 2BDR Trafaria House by LovelyStay | AL moradia | LovelyStay | 2 quartos | Peninsula de Setubal | A | RNAL nº 179134/AL | Mesmo gestor com apartamento e moradia |
| M2 | Quinta da Barra By Algartur | AL moradia | Algartur | 4 quartos | Algarve | A | RNAL nº 181699/AL | Gestor algarvio com 27 unidades (A) |
| M3 | Sunrise Escape by Portugal Active | AL moradia | Portugal Active | 5 quartos | Norte | B | RNAL nº 181861/AL | Gestor com 15 unidades (B) |
| M4 | The Atlantic – Luxury Villa | AL moradia | — | 5 quartos | Algarve | C | RNAL nº 181575/AL | Fecha de novembro a março; titular individual (C) |
| M5 | Casa do Carvalhido | AL moradia | — | 4 quartos | Norte | C | RNAL nº 181847/AL | Moradia rural independente |
| C1 | A Brasileira | Café | — | 120 lugares | Grande Lisboa | B | OpenStreetMap | Café histórico com volume (B) |
| C2 | Majestic Café | Café | — | 110 lugares | Norte | B | OpenStreetMap | Café histórico, decisor é o dono |
| C3 | Café Santa Cruz | Café | — | 80 lugares | Centro | C | OpenStreetMap / Visit Portugal | Café micro: o caso mais comum do mercado (C) |
| C4 | Café Arcada | Café | — | 60 lugares | Alentejo | C | OpenStreetMap | Ex-cliente; máquina de café antiga |
| C5 | Fábrica Coffee Roasters - Rua das Flores | Café | Fábrica Coffee Roasters | 30 lugares | Grande Lisboa | C | OpenStreetMap | Pequeno grupo (3 cafés): ainda C |
| S1 | Pastéis de Belém | Pastelaria | — | 400 lugares | Grande Lisboa | A | OpenStreetMap | Pastelaria com 50+ colaboradores (A) |
| S2 | Confeitaria Nacional | Pastelaria | — | 90 lugares | Grande Lisboa | B | OpenStreetMap | Cliente a escapar: última encomenda há 6 meses |
| S3 | Pastelaria Versailles | Pastelaria | — | 150 lugares | Grande Lisboa | B | OpenStreetMap | Pastelaria média (B), vitrines e frio |
| S4 | Confeitaria Peixinho | Pastelaria | — | 20 lugares | Centro | C | OpenStreetMap | Confeitaria micro (C) |
| S5 | A Padaria Portuguesa - Sá da Bandeira | Pastelaria | A Padaria Portuguesa | 40 lugares | Norte | A | Jornal Económico | Contrato-quadro de grupo (81 lojas) |
| B1 | Pavilhão Chinês | Bar | — | 100 lugares | Grande Lisboa | C | Lojas com História / guias publicados | Bar histórico independente (C) |
| B2 | The Royal Cocktail Club | Bar | — | 70 lugares | Norte | B | OpenStreetMap | Bar de cocktails (B) |
| B3 | Bon Vivant | Bar | — | 150 lugares | Algarve | C | CM Jornal / guias publicados | Bar sazonal no Algarve |
| B4 | TOPO Martim Moniz | Bar | TOPO | 90 lugares | Grande Lisboa | B | guias publicados | Grupo pequeno (2 bares), B pelos colaboradores |
| B5 | À Capella | Bar | — | 60 lugares | Centro | C | OpenStreetMap | Bar de fado micro (C) |
| K1 | Frangasqueira Nacional | Take-away | — | 180 refeições/dia | Grande Lisboa | B | OpenStreetMap | Take-away com 150+ refeições/dia (B) |
| K2 | Telepizza Braga | Take-away | Telepizza Portugal | 220 refeições/dia | Norte | A | OpenStreetMap | Cadeia internacional com 160 lojas (A) |
| K3 | SuperPinto Take Away | Take-away | — | 80 refeições/dia | Algarve | C | OpenStreetMap | Take-away micro no Algarve (C) |
| K4 | Delícia das Sopas | Take-away | — | 120 refeições/dia | RA Madeira | C | OpenStreetMap | Ilhas: risco de prazo por transporte marítimo |
| K5 | Mr. Pizza - Praça da República | Take-away | — | 90 refeições/dia | Centro | C | OpenStreetMap | Take-away micro em cidade universitária (C) |
| X1 | Cervejaria Ramiro | Restaurante | — | 250 lugares | Grande Lisboa | A | World's 50 Best / Time Out | Restaurante com 50+ colaboradores (A): projeto de cozinha |
| X2 | Cantinho do Avillez Porto | Restaurante | Grupo José Avillez | 80 lugares | Norte | A | Time Out / Guia Michelin | Grupo de restaurantes (~15): decisor na entidade |
| X3 | Restaurante Ramires | Restaurante | — | 300 lugares | Algarve | B | Postal / Lifecooler | Sazonal no Algarve; ex-cliente |
| X4 | Restaurante Fialho | Restaurante | — | 70 lugares | Alentejo | B | Lifecooler / Fodor's | Cozinha com mais de 20 anos: substituição (B) |
| X5 | Zé Manel dos Ossos | Restaurante | — | 24 lugares | Centro | C | Kupi / Lifecooler | Restaurante micro: o caso mais comum (C) |

## Conta corrente (Passo 7, simulada)

Saldos de exemplo, como um ERP os copiaria para a entidade legal (a conta-mãe quando existe). As contas que não estão aqui ficam sem dados de conta corrente.

| Conta (início do nome) | Limite de crédito | Saldo em aberto | Valor vencido | Dias de atraso | Estado |
|---|---|---|---|---|---|
| A Brasileira | 20000 € | 3200 € | 3200 € | 75 | Atenção |
| TOPO | 15000 € | 4100 € | 1250 € | 40 | Atenção |
| Telepizza Portugal | 25000 € | 9800 € | 9800 € | 120 | Bloqueado |
| Real Hotels Group | 150000 € | 15300 € | 0 € | 0 | OK |
| Vila Galé - Sociedade | 200000 € | 0 € | 0 € | 0 | OK |
| Portis Hotéis Portugueses | 80000 € | 12400 € | 0 € | 0 | OK |
| Grupo Pestana Pousadas | 120000 € | 8250 € | 0 € | 0 | OK |
| A Padaria Portuguesa | 40000 € | 6900 € | 0 € | 0 | OK |
| Grupo José Avillez | 60000 € | 21700 € | 0 € | 0 | OK |
| Fábrica Coffee Roasters | 10000 € | 1150 € | 0 € | 0 | OK |
