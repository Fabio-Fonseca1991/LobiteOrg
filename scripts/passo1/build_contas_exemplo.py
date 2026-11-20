"""Build the Passo 1 sample accounts from public registers plus flagged demo data.

Real data (names, type, stars, rooms, address, coordinates, registration nº):
  - RNET: Turismo de Portugal, "Empreendimentos Turísticos Existentes" (open data CSV)
  - RNAL: Turismo de Portugal, ArcGIS layer OpenData_AL/MapServer/6
  - Restauração e bebidas: OpenStreetMap (ODbL) and the businesses' public pages
Simulated (flagged in each Description): commercial fields no public source has.

Usage: python build_contas_exemplo.py <et.csv> <al_picks.json> <out_dir>
Writes contas-exemplo.json, contas-exemplo.apex and contas-exemplo.md.
"""

import csv
import json
import math
import sys
from pathlib import Path

ET_CSV, AL_JSON, OUT = sys.argv[1], sys.argv[2], Path(sys.argv[3])

SIM_BASE = ("tipo de cliente, concorrente atual, contrato de assistência, última encomenda, "
            "ano de remodelação, colaboradores e sazonalidade")

# ---------------------------------------------------------------- entidades
# key: (name, gestao, num_unidades, fonte das unidades, compras centralizadas, CAE habitual,
#       employees, employees_real, apoio, prazo, type, website)
ENTIDADES = {
    "REAL":   ("Real Hotels Group (Bernardino Gomes - Gestão Hoteira, S.A.)", "Cadeia nacional", None,
               "RNET: hotéis explorados pela entidade", True, "55101", 900, False,
               "Qualificacao da oferta", "2027-03-31", "Cliente", "https://www.realhotelsgroup.com"),
    "VGALE":  ("Vila Galé - Sociedade de Empreendimentos Turísticos, S.A.", "Cadeia nacional", 52,
               "imprensa (ECO, 2026: 52 hotéis, ~5000 colaboradores)", True, "55101", 5000, True,
               "Nenhum", None, "Prospect", "https://www.vilagale.com"),
    "PORTIS": ("Portis Hotéis Portugueses, S.A.", "Cadeia nacional", None,
               "RNET: hotéis explorados pela entidade", True, "55101", 650, False,
               "Nenhum", None, "Ex-cliente", None),
    "PESTPO": ("Grupo Pestana Pousadas - Investimentos Turísticos, S.A.", "Cadeia nacional", None,
               "RNET: pousadas exploradas pela entidade", True, "55103", 1200, False,
               "Portugal 2030 eficiencia energetica", "2027-06-30", "Cliente", "https://www.pousadas.pt"),
    "INATEL": ("Fundação INATEL", "Cadeia nacional", None,
               "RNET: unidades exploradas pela entidade", True, "55101", 700, False,
               "Nenhum", None, "Prospect", "https://www.inatel.pt"),
    "LIIIV":  ("Liiiving (gestor de AL)", "Gestor de AL", 145,
               "RNAL: registos com a marca no nome", True, "55201", 60, False,
               "Nenhum", None, "Cliente", None),
    "LOVELY": ("LovelyStay (gestor de AL)", "Gestor de AL", 29,
               "RNAL: registos com a marca no nome", True, "55201", 40, False,
               "Nenhum", None, "Prospect", None),
    "HELLO":  ("Hello Lisbon (gestor de AL)", "Gestor de AL", 14,
               "RNAL: registos com a marca no nome", False, "55201", 12, False,
               "Nenhum", None, "Prospect", None),
    "ALGART": ("Algartur (gestor de AL)", "Gestor de AL", 27,
               "RNAL: registos com a marca no nome", True, "55201", 25, False,
               "Nenhum", None, "Cliente", None),
    "PTACT":  ("Portugal Active (gestor de AL)", "Gestor de AL", 15,
               "RNAL: registos com a marca no nome", False, "55201", 15, False,
               "Nenhum", None, "Prospect", None),
    "PADPOR": ("A Padaria Portuguesa", "Cadeia nacional", 81,
               "imprensa (Echo Boomer / Jornal Económico, 2025: 81 lojas)", True, "56303", 1300, False,
               "Nenhum", None, "Cliente", "https://apadariaportuguesa.pt"),
    "TELEP":  ("Telepizza Portugal", "Cadeia internacional", 160,
               "imprensa (Grande Consumo: 160 lojas)", True, "56116", 2500, False,
               "Nenhum", None, "Prospect", "https://www.telepizza.pt"),
    "FABRIC": ("Fábrica Coffee Roasters", "Cadeia nacional", 3,
               "OpenStreetMap / Perfect Daily Grind: 3 cafés", False, "56301", 30, False,
               "Nenhum", None, "Cliente", None),
    "TOPO":   ("TOPO (bares rooftop)", "Cadeia nacional", 2,
               "guias publicados: TOPO Chiado e TOPO Martim Moniz", False, "56302", 40, False,
               "Nenhum", None, "Prospect", None),
    "AVILLEZ": ("Grupo José Avillez", "Cadeia nacional", 15,
                "imprensa (travelguys.fr, dez/2024: ~15 restaurantes)", True, "56111", 500, False,
                "Nenhum", None, "Cliente", "https://www.joseavillez.pt"),
}

# ------------------------------------------------------------ estabelecimentos
# Fields per row: key, tipo, source ref, parent, sazonalidade, epoca alta, fechado, zona,
# type, remodelação, concorrente, fim assistência, última encomenda, colaboradores,
# lugares, refeições/dia, serve para testar.
# Months use the LOBA_Meses API names.
VER = "Junho;Julho;Agosto;Setembro"
F1, F2, F3 = "Frio Atlântico, Lda. (fictício)", "Cozinhas Ibéricas (fictício)", "Lusoequip Hotelaria (fictício)"

RNET_ROWS = [
    # Hotel
    ("H1", "Hotel", 547, "REAL", "Fecha parte do ano", VER, "Janeiro", "Litoral turistico", "Cliente", 2012, F1, "2027-01-31", "2026-09-20", 140, "Janela de obras em janeiro e decisor no grupo"),
    ("H2", "Hotel", 4837, None, "Todo o ano", None, None, "Centro urbano", "Prospect", 2015, F2, None, None, 35, "Hotel médio independente (~média nacional de 64 quartos)"),
    ("H3", "Hotel", 378, "PORTIS", "Todo o ano", None, None, "Centro urbano", "Ex-cliente", 2009, F3, "2026-12-15", None, 45, "Ex-cliente de cadeia internacional; renovação de assistência"),
    ("H4", "Hotel", 3731, None, "Todo o ano", None, None, "Centro urbano", "Prospect", 2004, F1, None, None, 9, "Hotel pequeno, cozinha com mais de 20 anos"),
    # Pousada
    ("P1", "Pousada", 1547, "PESTPO", "Epoca alta marcada", VER, None, "Litoral turistico", "Cliente", 2011, F2, "2027-02-28", "2026-08-30", 28, "Pousada de cadeia no Algarve"),
    ("P2", "Pousada", 1486, "PESTPO", "Todo o ano", None, None, "Centro urbano", "Cliente", 2014, F2, None, "2026-07-15", 40, "Compras centrais tornam a pousada A"),
    ("P3", "Pousada", 1535, "PESTPO", "Todo o ano", None, None, "Centro urbano", "Cliente", 2008, F1, "2026-11-30", "2026-10-01", 35, "Contrato de assistência a terminar"),
    ("P4", "Pousada", 3579, None, "Todo o ano", None, None, "Interior rural", "Prospect", 2006, F3, None, None, 15, "Pousada independente com menos de 30 quartos (C)"),
    ("P5", "Pousada", 3587, None, "Epoca alta marcada", "Abril;Maio;Junho;Setembro;Outubro", None, "Interior rural", "Prospect", 2010, None, None, None, 10, "Época alta na primavera e no outono"),
    # Hotel rural
    ("R1", "Hotel rural", 1498, None, "Todo o ano", None, None, "Interior rural", "Prospect", 2013, F1, None, None, 22, "Hotel rural de 4 estrelas, potencial B"),
    ("R2", "Hotel rural", 2893, None, "Fecha parte do ano", "Julho;Agosto;Dezembro", "Fevereiro", "Interior rural", "Cliente", 2016, F2, None, "2026-06-10", 8, "5 estrelas pequeno: gama premium mas potencial C"),
    ("R3", "Hotel rural", 12967, "VGALE", "Epoca alta marcada", "Maio;Junho;Julho;Agosto;Setembro", None, "Interior rural", "Prospect", 2022, None, None, None, 30, "Grupo com vários tipos de estabelecimento"),
    ("R4", "Hotel rural", 5518, "INATEL", "Epoca alta marcada", "Julho;Agosto;Dezembro", None, "Interior rural", "Prospect", 2007, F3, None, None, 14, "Fundação com compras centrais"),
    ("R5", "Hotel rural", 11521, None, "Fecha parte do ano", "Abril;Maio;Junho;Julho;Agosto;Setembro", "Dezembro;Janeiro;Fevereiro", "Interior rural", "Prospect", 2015, F1, None, None, 20, "Fecha de dezembro a fevereiro: janela de obras no inverno"),
    # Turismo no espaço rural
    ("T1", "Turismo no espaco rural", 1271, None, "Epoca alta marcada", VER, None, "Litoral turistico", "Cliente", 2017, F2, "2027-04-30", "2026-09-05", 18, "Aldeia turística grande (B)"),
    ("T2", "Turismo no espaco rural", 8297, None, "Epoca alta marcada", "Maio;Junho;Setembro;Outubro", None, "Interior rural", "Prospect", 2012, None, None, None, 5, "Agroturismo no Douro"),
    ("T3", "Turismo no espaco rural", 8336, None, "Epoca alta marcada", "Marco;Abril;Maio;Outubro;Novembro", None, "Interior rural", "Prospect", 2009, None, None, None, 7, "Sem estrelas; produtos essenciais; época alta na primavera e no outono"),
    ("T4", "Turismo no espaco rural", 10935, None, "Todo o ano", None, None, "Interior rural", "Prospect", 2019, None, None, None, 3, "TER pequeno, todo o ano"),
    ("T5", "Turismo no espaco rural", 3223, None, "Fecha parte do ano", "Dezembro;Janeiro;Fevereiro", "Junho", "Interior rural", "Ex-cliente", 2005, F3, None, "2025-11-20", 4, "Época alta na neve (Serra da Estrela)"),
    # Prospects for the Agente Comercial (Passo 6): similar hotels close to the showcases, loaded by their own
    # script so the Passo 3 history stays as it is.
    ("H6", "Hotel", 983, "REAL", "Epoca alta marcada", VER, None, "Litoral turistico", "Prospect", 2011, F1, None, None, 95, "Passo 6: hotel do mesmo grupo a 1,5 km de Grande Real; cozinha com 15 anos"),
    ("H7", "Hotel", 4292, "INATEL", "Epoca alta marcada", VER, None, "Litoral turistico", "Prospect", 2009, F3, "2026-12-31", None, 110, "Passo 6: hotel a 1,6 km de Grande Real; contrato de assistência do concorrente a terminar"),
    ("H8", "Hotel", 847, "REAL", "Epoca alta marcada", VER, None, "Litoral turistico", "Prospect", 2017, F1, None, None, 80, "Passo 6: hotel do mesmo grupo a 34 km de Grande Real (Olhão)"),
    ("H9", "Hotel", 1346, "REAL", "Todo o ano", None, None, "Centro urbano", "Prospect", 2012, F2, "2027-01-10", None, 120, "Passo 6: hotel em Lisboa perto do Lx Boutique Hotel; contrato a terminar"),
    ("H10", "Hotel", 543, "PORTIS", "Todo o ano", None, None, "Centro urbano", "Prospect", 2008, F3, None, None, 130, "Passo 6: hotel grande em Lisboa; cozinha com 18 anos"),
    ("H11", "Hotel", 3244, "PORTIS", "Todo o ano", None, None, "Centro urbano", "Prospect", 2015, F3, None, None, 75, "Passo 6: hotel do mesmo operador a 1 km do Mercure Porto Gaia"),
]

RNAL_ROWS = [
    # AL Apartamento
    ("A1", "AL Apartamento", 180425, "LIIIV", "Epoca alta marcada", VER, None, "Centro urbano", "Cliente", 2021, None, None, "2026-09-28", None, "Potencial herdado do gestor (145 unidades)"),
    ("A2", "AL Apartamento", 177344, "LOVELY", "Todo o ano", None, None, "Centro urbano", "Prospect", 2020, None, None, None, None, "Gestor com 29 unidades (A)"),
    ("A3", "AL Apartamento", 85620, "HELLO", "Todo o ano", None, None, "Centro urbano", "Prospect", 2018, None, None, None, None, "Gestor com 14 unidades (B)"),
    ("A4", "AL Apartamento", 181747, None, "Epoca alta marcada", VER, None, "Litoral turistico", "Prospect", 2024, None, None, None, None, "AL independente no Algarve: só consumíveis (C)"),
    ("A5", "AL Apartamento", 181846, None, "Todo o ano", None, None, "Centro urbano", "Prospect", 2023, None, None, None, None, "Estúdio independente, o caso mais comum do AL"),
    # AL Moradia
    ("M1", "AL Moradia", 179134, "LOVELY", "Epoca alta marcada", VER, None, "Litoral turistico", "Prospect", 2022, None, None, None, None, "Mesmo gestor com apartamento e moradia"),
    ("M2", "AL Moradia", 181699, "ALGART", "Fecha parte do ano", VER, "Dezembro;Janeiro", "Litoral turistico", "Cliente", 2019, None, None, "2026-05-12", None, "Gestor algarvio com 27 unidades (A)"),
    ("M3", "AL Moradia", 181861, "PTACT", "Epoca alta marcada", "Julho;Agosto", None, "Litoral turistico", "Prospect", 2021, None, None, None, None, "Gestor com 15 unidades (B)"),
    ("M4", "AL Moradia", 181575, None, "Fecha parte do ano", VER, "Novembro;Dezembro;Janeiro;Fevereiro;Marco", "Litoral turistico", "Prospect", 2024, None, None, None, None, "Fecha de novembro a março; titular individual (C)"),
    ("M5", "AL Moradia", 181847, None, "Epoca alta marcada", "Julho;Agosto", None, "Interior rural", "Prospect", 2016, None, None, None, None, "Moradia rural independente"),
]

# Restauração e bebidas: name, street, postcode, city, region, lat, lon, source
RB_ROWS = [
    ("C1", "Cafe", "A Brasileira", "Rua Garrett 120-122", "1200-273", "Lisboa", "Grande Lisboa", 38.71068, -9.14201, "OpenStreetMap", None, "Todo o ano", None, None, "Centro urbano", "Cliente", 2010, F1, "2027-03-31", "2026-10-02", 25, 120, None, "Café histórico com volume (B)"),
    ("C2", "Cafe", "Majestic Café", "Rua de Santa Catarina 112", "4000-442", "Porto", "Norte", 41.14715, -8.60655, "OpenStreetMap", None, "Todo o ano", None, None, "Centro urbano", "Prospect", 2011, F2, None, None, 30, 110, None, "Café histórico, decisor é o dono"),
    ("C3", "Cafe", "Café Santa Cruz", "Praça 8 de Maio", "3000-300", "Coimbra", "Centro", 40.21081, -8.42877, "OpenStreetMap / Visit Portugal", None, "Todo o ano", None, None, "Centro urbano", "Prospect", 2008, F3, None, None, 8, 80, None, "Café micro: o caso mais comum do mercado (C)"),
    ("C4", "Cafe", "Café Arcada", "Praça do Giraldo 7", "7000-508", "Évora", "Alentejo", 38.57130, -7.90962, "OpenStreetMap", None, "Todo o ano", None, None, "Centro urbano", "Ex-cliente", 2003, F1, None, "2025-12-01", 6, 60, None, "Ex-cliente; máquina de café antiga"),
    ("C5", "Cafe", "Fábrica Coffee Roasters - Rua das Flores", "Rua das Flores 63", None, "Lisboa", "Grande Lisboa", 38.70940, -9.14364, "OpenStreetMap", "FABRIC", "Todo o ano", None, None, "Centro urbano", "Cliente", 2019, None, None, "2026-09-15", 6, 30, None, "Pequeno grupo (3 cafés): ainda C"),
    ("S1", "Pastelaria", "Pastéis de Belém", "Rua de Belém 84-92", "1300-085", "Lisboa", "Grande Lisboa", 38.69748, -9.20332, "OpenStreetMap", None, "Todo o ano", None, None, "Centro urbano", "Prospect", 2014, F2, None, None, 150, 400, None, "Pastelaria com 50+ colaboradores (A)"),
    ("S2", "Pastelaria", "Confeitaria Nacional", "Praça da Figueira 18B", "1100-241", "Lisboa", "Grande Lisboa", 38.71314, -9.13808, "OpenStreetMap", None, "Todo o ano", None, None, "Centro urbano", "Cliente", 2012, None, None, "2026-04-10", 20, 90, None, "Cliente a escapar: última encomenda há 6 meses"),
    ("S3", "Pastelaria", "Pastelaria Versailles", "Avenida da República 15-A", None, "Lisboa", "Grande Lisboa", 38.73561, -9.14578, "OpenStreetMap", None, "Todo o ano", None, None, "Centro urbano", "Prospect", 2007, F3, None, None, 30, 150, None, "Pastelaria média (B), vitrines e frio"),
    ("S4", "Pastelaria", "Confeitaria Peixinho", "Rua de Coimbra 9", None, "Aveiro", "Centro", 40.64102, -8.65380, "OpenStreetMap", None, "Todo o ano", None, None, "Centro urbano", "Prospect", 2009, None, None, None, 6, 20, None, "Confeitaria micro (C)"),
    ("S5", "Pastelaria", "A Padaria Portuguesa - Sá da Bandeira", "Rua de Sá da Bandeira 170", None, "Porto", "Norte", None, None, "Jornal Económico (abr/2025)", "PADPOR", "Todo o ano", None, None, "Centro urbano", "Cliente", 2025, None, None, "2026-10-05", 12, 40, None, "Contrato-quadro de grupo (81 lojas)"),
    ("B1", "Bar", "Pavilhão Chinês", "Rua Dom Pedro V 89", "1250-093", "Lisboa", "Grande Lisboa", None, None, "Lojas com História / guias publicados", None, "Todo o ano", None, None, "Centro urbano", "Prospect", 2006, F1, None, None, 8, 100, None, "Bar histórico independente (C)"),
    ("B2", "Bar", "The Royal Cocktail Club", "Rua da Fábrica 105", None, "Porto", "Norte", 41.14754, -8.61371, "OpenStreetMap", None, "Todo o ano", None, None, "Centro urbano", "Prospect", 2016, F2, None, None, 12, 70, None, "Bar de cocktails (B)"),
    ("B3", "Bar", "Bon Vivant", "Rua 25 de Abril 105", None, "Lagos", "Algarve", None, None, "CM Jornal / guias publicados", None, "Epoca alta marcada", VER, None, "Litoral turistico", "Prospect", 2013, None, None, None, 9, 150, None, "Bar sazonal no Algarve"),
    ("B4", "Bar", "TOPO Martim Moniz", "Praça Martim Moniz, Centro Comercial Martim Moniz, piso 6", None, "Lisboa", "Grande Lisboa", None, None, "guias publicados", "TOPO", "Todo o ano", None, None, "Centro urbano", "Cliente", 2018, None, "2027-05-31", "2026-08-22", 15, 90, None, "Grupo pequeno (2 bares), B pelos colaboradores"),
    ("B5", "Bar", "À Capella", "Pátio da Vitória", None, "Coimbra", "Centro", 40.21068, -8.42827, "OpenStreetMap", None, "Todo o ano", None, None, "Centro urbano", "Prospect", 2011, None, None, None, 5, 60, None, "Bar de fado micro (C)"),
    ("K1", "Take-away", "Frangasqueira Nacional", "Travessa do Monte do Carmo 19", "1250-127", "Lisboa", "Grande Lisboa", 38.71669, -9.15054, "OpenStreetMap", None, "Todo o ano", None, None, "Centro urbano", "Prospect", 2012, F3, None, None, 7, None, 180, "Take-away com 150+ refeições/dia (B)"),
    ("K2", "Take-away", "Telepizza Braga", "Rua Araújo Carandá 14", "4715-005", "Braga", "Norte", 41.54508, -8.41851, "OpenStreetMap", "TELEP", "Todo o ano", None, None, "Centro urbano", "Prospect", 2018, F1, None, None, 14, None, 220, "Cadeia internacional com 160 lojas (A)"),
    ("K3", "Take-away", "SuperPinto Take Away", "Rua Filipe Alistão 11", "8000-343", "Faro", "Algarve", 37.01740, -7.93422, "OpenStreetMap", None, "Epoca alta marcada", VER, None, "Litoral turistico", "Prospect", 2015, None, None, None, 5, None, 80, "Take-away micro no Algarve (C)"),
    ("K4", "Take-away", "Delícia das Sopas", "Rua da Queimada de Cima 17", None, "Funchal", "RA Madeira", 32.64887, -16.90865, "OpenStreetMap", None, "Todo o ano", None, None, "Ilhas", "Prospect", 2017, None, None, None, 4, None, 120, "Ilhas: risco de prazo por transporte marítimo"),
    ("K5", "Take-away", "Mr. Pizza - Praça da República", "Praça da República 38", "3000-343", "Coimbra", "Centro", 40.20907, -8.42019, "OpenStreetMap", None, "Todo o ano", None, None, "Centro urbano", "Prospect", 2014, None, None, None, 6, None, 90, "Take-away micro em cidade universitária (C)"),
    # Restaurante (added 2026-10-14). No coordinates: the geocode rule fills them on insert.
    ("X1", "Restaurante", "Cervejaria Ramiro", "Avenida Almirante Reis 1H", "1150-007", "Lisboa", "Grande Lisboa", None, None, "World's 50 Best / Time Out", None, "Todo o ano", None, None, "Centro urbano", "Prospect", 2010, F1, None, None, 70, 250, 600, "Restaurante com 50+ colaboradores (A): projeto de cozinha"),
    ("X2", "Restaurante", "Cantinho do Avillez Porto", "Rua Mouzinho da Silveira 166", None, "Porto", "Norte", None, None, "Time Out / Guia Michelin", "AVILLEZ", "Todo o ano", None, None, "Centro urbano", "Cliente", 2014, None, "2027-02-28", "2026-09-30", 25, 80, 200, "Grupo de restaurantes (~15): decisor na entidade"),
    ("X3", "Restaurante", "Restaurante Ramires", "Rua 25 de Abril 14", "8200-417", "Guia", "Algarve", None, None, "Postal / Lifecooler", None, "Epoca alta marcada", VER, None, "Litoral turistico", "Ex-cliente", 2006, F2, None, "2025-09-15", 35, 300, 700, "Sazonal no Algarve; ex-cliente"),
    ("X4", "Restaurante", "Restaurante Fialho", "Travessa das Mascarenhas 16", "7000-557", "Évora", "Alentejo", None, None, "Lifecooler / Fodor's", None, "Todo o ano", None, None, "Centro urbano", "Prospect", 2002, F3, None, None, 15, 70, 140, "Cozinha com mais de 20 anos: substituição (B)"),
    ("X5", "Restaurante", "Zé Manel dos Ossos", "Beco do Forno 10", "3000-192", "Coimbra", "Centro", None, None, "Kupi / Lifecooler", None, "Todo o ano", None, None, "Centro urbano", "Prospect", 2008, None, None, None, 5, 24, 90, "Restaurante micro: o caso mais comum (C)"),
]

CAE = {"Hotel": "55101", "Pousada": "55103", "Hotel rural": "55106", "Turismo no espaco rural": "55202",
       "AL Moradia": "55201", "AL Apartamento": "55201", "Take-away": "56116", "Cafe": "56301",
       "Pastelaria": "56303", "Bar": "56302", "Restaurante": "56111"}
CATEGORIA = {"Hotel": "Empreendimento turistico", "Pousada": "Empreendimento turistico",
             "Hotel rural": "Empreendimento turistico", "Turismo no espaco rural": "Empreendimento turistico",
             "AL Moradia": "Alojamento local", "AL Apartamento": "Alojamento local"}


def regiao(nuts):
    n = (nuts or "").replace("í", "i").replace("ú", "u")
    return {"Peninsula de Setubal": "Peninsula de Setubal"}.get(n, n)


def latlong(s):
    a, b = [x.strip().replace(",", ".") for x in s.split(";")]
    return round(float(a), 6), round(float(b), 6)


def stars(cat):
    return {"1": "1 estrela", "2": "2 estrelas", "3": "3 estrelas", "4": "4 estrelas", "5": "5 estrelas"}.get(cat)


et = {int(r["NrRNET"]): r for r in csv.DictReader(open(ET_CSV, encoding="utf-8-sig"))}
al = {f["attributes"]["NrRNAL"]: f["attributes"] for f in json.load(open(AL_JSON, encoding="utf-8"))["features"]}

ents = []
for key, (name, gestao, units, fonte, central, cae, emp, emp_real, apoio, prazo, typ, web) in ENTIDADES.items():
    ents.append({"key": key, "Name": name, "LOBA_Gestao__c": gestao, "LOBA_Num_Unidades__c": units,
                 "_fonte_unidades": fonte, "LOBA_Compras_Centralizadas__c": central, "LOBA_CAE__c": cae,
                 "NumberOfEmployees": emp, "_emp_real": emp_real, "LOBA_Apoio_Financeiro__c": apoio,
                 "LOBA_Prazo_Apoio__c": prazo, "Type": typ, "Website": web})
ent_by_key = {e["key"]: e for e in ents}

# Units per operator counted in the RNET file (mainland register).
ops = {}
for r in et.values():
    k = r["EntExploradora"].strip().upper()
    ops[k] = ops.get(k, 0) + 1
UNIT_FROM_RNET = {"REAL": 547, "PORTIS": 378, "PESTPO": 1547, "INATEL": 5518}
for key, nr in UNIT_FROM_RNET.items():
    ent_by_key[key]["LOBA_Num_Unidades__c"] = ops[et[nr]["EntExploradora"].strip().upper()]

estabs = []


def base(key, tipo, parent, saz, alta, fechado, zona, typ, remod, forn, fim, ult, colab, testa):
    rec = {"key": key, "parent": parent, "LOBA_Tipo_Estabelecimento__c": tipo,
           "LOBA_Categoria__c": CATEGORIA.get(tipo, "Restauracao e bebidas"),
           "LOBA_Sazonalidade__c": saz, "LOBA_Meses_Epoca_Alta__c": alta, "LOBA_Meses_Fechado__c": fechado,
           "LOBA_Zona__c": zona, "Type": typ, "LOBA_Ano_Ultima_Remodelacao__c": remod,
           "LOBA_Fornecedor_Atual__c": forn, "LOBA_Fim_Contrato_Assistencia__c": fim,
           "LOBA_Ultima_Encomenda__c": ult, "LOBA_Colaboradores__c": colab, "BillingCountry": "Portugal",
           "_testa": testa}
    if parent is None:  # single-site business: entity fields live on the establishment
        rec.update({"LOBA_Gestao__c": "Independente", "LOBA_CAE__c": CAE[tipo],
                    "NumberOfEmployees": colab, "LOBA_Apoio_Financeiro__c": "Nenhum"})
    return rec


for (key, tipo, nr, parent, saz, alta, fechado, zona, typ, remod, forn, fim, ult, colab, testa) in RNET_ROWS:
    r = et[nr]
    rec = base(key, tipo, parent, saz, alta, fechado, zona, typ, remod, forn, fim, ult, colab, testa)
    lat, lon = latlong(r["LatLong"])
    rec.update({"Name": r["Denominacao"].strip(), "LOBA_Registo_Turismo__c": str(nr),
                "LOBA_Estado_Registo__c": "Ativo", "LOBA_Num_Quartos__c": int(r["NrQuartos"] or 0) + int(r["NrSuites"] or 0),
                "LOBA_Classificacao__c": stars(r["Categoria"]) if tipo != "Turismo no espaco rural" else "Sem classificacao",
                "BillingStreet": r["Endereco"].strip(), "BillingPostalCode": r["CodigoPostal"],
                "BillingCity": r["LocalidadeCP"], "BillingLatitude": lat, "BillingLongitude": lon,
                "LOBA_Regiao__c": regiao(r["NUTSII"]), "Website": (r["Website"] or None),
                "_fonte": f"RNET nº {nr} (Turismo de Portugal, dados abertos, out/2026)",
                "_reais": "nome, tipologia, classificação, quartos, morada, coordenadas e nº de registo"})
    if tipo == "Pousada":  # the register carries no stars for pousadas
        rec["LOBA_Classificacao__c"] = None
    estabs.append(rec)

# Vila Galé Santa Cruz (Madeira): RNET file is mainland-only; data from Visit Portugal.
rec = base("H5", "Hotel", "VGALE", "Todo o ano", None, None, "Ilhas", "Prospect", 2010, F3, None, None, 110,
           "Ilhas: risco de prazo por transporte marítimo")
rec.update({"Name": "Hotel Vila Galé Santa Cruz", "LOBA_Registo_Turismo__c": "1012", "LOBA_Estado_Registo__c": "Ativo",
            "LOBA_Num_Quartos__c": 162, "LOBA_Classificacao__c": "4 estrelas",
            "BillingStreet": "Rua São Fernando 5", "BillingPostalCode": "9100-173", "BillingCity": "Santa Cruz",
            "LOBA_Regiao__c": "RA Madeira", "Website": "https://www.vilagale.com",
            "_fonte": "Visit Portugal (registo nº 1012; 158 quartos e 4 suites)",
            "_reais": "nome, classificação, quartos, morada e nº de registo"})
estabs.insert(4, rec)

for (key, tipo, nr, parent, saz, alta, fechado, zona, typ, remod, forn, fim, ult, colab, testa) in RNAL_ROWS:
    a = al[nr]
    rec = base(key, tipo, parent, saz, alta, fechado, zona, typ, remod, forn, fim, ult, colab, testa)
    lat, lon = latlong(a["LatLong"])
    rec.update({"Name": a["Denominacao"].strip(), "LOBA_Registo_Turismo__c": f"{nr}/AL",
                "LOBA_Estado_Registo__c": "Ativo", "LOBA_Num_Quartos__c": max(1, math.ceil(a["NrUtentes"] / 2)),
                "LOBA_Classificacao__c": "Sem classificacao",
                "BillingStreet": a["Endereco"].replace("Rua Rua ", "Rua ").replace("Calçada Calçada ", "Calçada ").replace("Praça Praça ", "Praça ").strip(),
                "BillingPostalCode": a["CodigoPostal"], "BillingCity": a["LOCALIDADE"],
                "BillingLatitude": lat, "BillingLongitude": lon, "LOBA_Regiao__c": regiao(a["NUTSII"]),
                "_fonte": f"RNAL nº {nr}/AL (Turismo de Portugal, dados abertos, out/2026)",
                "_reais": f"nome, modalidade, nº de utentes ({a['NrUtentes']}), morada, coordenadas e nº de registo; "
                          "quartos estimados como metade dos utentes"})
    estabs.append(rec)

for (key, tipo, name, street, cp, city, reg, lat, lon, fonte, parent, saz, alta, fechado, zona, typ, remod,
     forn, fim, ult, colab, lugares, refeicoes, testa) in RB_ROWS:
    rec = base(key, tipo, parent, saz, alta, fechado, zona, typ, remod, forn, fim, ult, colab, testa)
    rec.update({"Name": name, "BillingStreet": street, "BillingPostalCode": cp, "BillingCity": city,
                "BillingLatitude": lat, "BillingLongitude": lon, "LOBA_Regiao__c": reg,
                "LOBA_Classificacao__c": "Sem classificacao", "LOBA_Lugares__c": lugares,
                "LOBA_Refeicoes_Dia__c": refeicoes, "_fonte": fonte, "_reais": "nome e morada"})
    estabs.append(rec)


def potencial(e):
    p = ent_by_key.get(e["parent"]) if e["parent"] else None
    cat = e["LOBA_Categoria__c"]
    units = (p or {}).get("LOBA_Num_Unidades__c") or 0
    if cat == "Empreendimento turistico":
        q = e["LOBA_Num_Quartos__c"] or 0
        return "A" if q >= 100 or (p and p["LOBA_Compras_Centralizadas__c"]) else "B" if q >= 30 else "C"
    if cat == "Alojamento local":
        return "A" if units >= 20 else "B" if units >= 10 else "C"
    c, m = e["LOBA_Colaboradores__c"] or 0, e.get("LOBA_Refeicoes_Dia__c") or 0
    return "A" if units >= 5 or c >= 50 else "B" if c >= 10 or m >= 150 else "C"


for e in estabs:
    sim = SIM_BASE + (", lugares e refeições por dia" if e["LOBA_Categoria__c"] == "Restauracao e bebidas" else "")
    e["Description"] = (f"Fonte dos dados reais: {e['_fonte']} ({e['_reais']}). "
                        f"Dados comerciais simulados para demonstração, não são factos sobre o negócio: {sim}. "
                        f"Serve para testar: {e['_testa']}.")
    e["_potencial_esperado"] = potencial(e)
for e in ents:
    emp = "colaboradores (fonte pública)" if e["_emp_real"] else "colaboradores (simulado)"
    e["Description"] = (f"Entidade (conta-mãe). Nº de unidades: {e['_fonte_unidades']}. "
                        f"Dados comerciais simulados para demonstração, não são factos sobre a empresa: "
                        f"tipo de cliente, compras centralizadas, apoio financeiro e prazo; {emp}. "
                        f"CAE indicado é o habitual da tipologia, não verificado.")

OUT.mkdir(parents=True, exist_ok=True)
json.dump({"entidades": ents, "estabelecimentos": estabs}, open(OUT / "contas-exemplo.json", "w", encoding="utf-8"),
          ensure_ascii=False, indent=1)

# ---------------------------------------------------------------- Apex loader
FIELDS_DATE = {"LOBA_Prazo_Apoio__c", "LOBA_Fim_Contrato_Assistencia__c", "LOBA_Ultima_Encomenda__c"}


def apex_val(k, v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return str(v)
    if k in FIELDS_DATE:
        y, m, d = v.split("-")
        return f"Date.newInstance({int(y)}, {int(m)}, {int(d)})"
    return "'" + str(v).replace("\\", "\\\\").replace("'", "\\'") + "'"


def apex_rec(rec, rt):
    parts = [f"RecordTypeId = {rt}"]
    for k, v in rec.items():
        if k.startswith("_") or k in ("key", "parent") or v is None:
            continue
        parts.append(f"{k} = {apex_val(k, v)}")
    return "new Account(" + ", ".join(parts) + ")"


# Anonymous Apex rejects large scripts, so the loader is split: 1 = Entidades, 2..n = Estabelecimentos
# in chunks that find their Conta-mãe by Name. Run them in order; 0-limpar removes the whole set.
HEADER = ["// Generated by scripts/passo1/build_contas_exemplo.py; do not edit by hand.",
          "Map<String, Schema.RecordTypeInfo> rts = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName();",
          "Id rtEnt = rts.get('LOBA_Entidade').getRecordTypeId();",
          "Id rtEst = rts.get('LOBA_Estabelecimento').getRecordTypeId();"]
LOADER = OUT / "apex"
LOADER.mkdir(exist_ok=True)
for old in LOADER.glob("*.apex"):
    old.unlink()
(OUT / "contas-exemplo.apex").unlink(missing_ok=True)
(LOADER / "0-limpar.apex").write_text(
    "// Deletes every Passo 1 sample account (both LOBA record types).\n"
    "List<Account> accs = [SELECT Id FROM Account WHERE RecordType.DeveloperName IN "
    "('LOBA_Entidade', 'LOBA_Estabelecimento')];\n"
    "delete accs;\nSystem.debug('RESULT deleted ' + accs.size());\n", encoding="utf-8")

lines = HEADER + ["List<Account> ents = new List<Account>();"]
lines += [f"ents.add({apex_rec(e, 'rtEnt')});" for e in ents]
lines += ["insert ents;", "System.debug('RESULT inserted ' + ents.size() + ' entidades');"]
(LOADER / "1-entidades.apex").write_text("\n".join(lines) + "\n", encoding="utf-8")

# Passo 6 prospects get their own loader (run after the others); it skips any already in the org.
PASSO6 = {"H6", "H7", "H8", "H9", "H10", "H11"}
base_estabs = [e for e in estabs if e["key"] not in PASSO6]
CHUNK = 10
for i in range(0, len(base_estabs), CHUNK):
    lines = HEADER + ["Map<String, Id> parents = new Map<String, Id>();",
                      "for (Account p : [SELECT Id, Name FROM Account WHERE RecordType.DeveloperName = 'LOBA_Entidade']) {",
                      "    parents.put(p.Name, p.Id);", "}",
                      "List<Account> ests = new List<Account>();", "Account a;"]
    for e in base_estabs[i:i + CHUNK]:
        lines.append(f"a = {apex_rec(e, 'rtEst')};")
        if e["parent"]:
            lines.append(f"a.ParentId = parents.get({apex_val('Name', ent_by_key[e['parent']]['Name'])});")
        lines.append("ests.add(a);")
    lines += ["insert ests;", "System.debug('RESULT inserted ' + ests.size() + ' estabelecimentos');"]
    (LOADER / f"{i // CHUNK + 2}-estabelecimentos.apex").write_text("\n".join(lines) + "\n", encoding="utf-8")
    last = i // CHUNK + 2

lines = HEADER + ["Map<String, Id> parents = new Map<String, Id>();",
                  "for (Account p : [SELECT Id, Name FROM Account WHERE RecordType.DeveloperName = 'LOBA_Entidade']) {",
                  "    parents.put(p.Name, p.Id);", "}",
                  "Set<String> loaded = new Set<String>();",
                  "for (Account e : [SELECT LOBA_Registo_Turismo__c FROM Account WHERE LOBA_Registo_Turismo__c != null]) {",
                  "    loaded.add(e.LOBA_Registo_Turismo__c);", "}",
                  "List<Account> ests = new List<Account>();", "Account a;"]
for e in estabs:
    if e["key"] not in PASSO6:
        continue
    lines.append(f"a = {apex_rec(e, 'rtEst')};")
    if e["parent"]:
        lines.append(f"a.ParentId = parents.get({apex_val('Name', ent_by_key[e['parent']]['Name'])});")
    lines.append("if (!loaded.contains(a.LOBA_Registo_Turismo__c)) { ests.add(a); }")
lines += ["insert ests;", "System.debug('RESULT inserted ' + ests.size() + ' prospects (Passo 6)');"]
(LOADER / f"{last + 1}-prospects-passo6.apex").write_text("\n".join(lines) + "\n", encoding="utf-8")

# Passo 7: the sample accounts belong to the sales rep, as the Passo 3 history does (deals, quotes, tasks and
# meetings): the signals and the week plan's prospects read the user's own accounts. Run it last; without the rep
# in the org it changes nothing.
(LOADER / f"{last + 2}-donos.apex").write_text(
    "// Generated by scripts/passo1/build_contas_exemplo.py; do not edit by hand.\n"
    "// The sample accounts belong to the sales rep (Ricardo Quaresma, found by username), as the Passo 3 history does.\n"
    "List<User> rep = [SELECT Id FROM User WHERE Username = 'quaresma@gmail.com' AND IsActive = true];\n"
    "List<Account> accs = new List<Account>();\n"
    "if (!rep.isEmpty()) {\n"
    "    accs = [SELECT Id FROM Account WHERE RecordType.DeveloperName IN ('LOBA_Entidade', 'LOBA_Estabelecimento') "
    "AND OwnerId != :rep[0].Id];\n"
    "    for (Account a : accs) { a.OwnerId = rep[0].Id; }\n"
    "    update accs;\n"
    "}\n"
    "System.debug('RESULT ' + accs.size() + ' contas passaram para o comercial');\n", encoding="utf-8")

# Passo 7 (propostas mais completas): the conta corrente an ERP would copy to the legal entity, as summary fields.
# Start of the account's name -> credit limit, open balance, overdue amount, days overdue of the oldest invoice.
# A Brasileira has no Conta-mãe, so its balance is on the establishment; every other account stays without data.
# The thresholds below repeat LOBA_Regra_Proposta__mdt.Padrao (30 and 90 days) only to label the review table.
CONTA_CORRENTE = {
    "A Brasileira": (20000, 3200, 3200, 75),
    "TOPO": (15000, 4100, 1250, 40),
    "Telepizza Portugal": (25000, 9800, 9800, 120),
    "Real Hotels Group": (150000, 15300, 0, 0),
    "Vila Galé - Sociedade": (200000, 0, 0, 0),
    "Portis Hotéis Portugueses": (80000, 12400, 0, 0),
    "Grupo Pestana Pousadas": (120000, 8250, 0, 0),
    "A Padaria Portuguesa": (40000, 6900, 0, 0),
    "Grupo José Avillez": (60000, 21700, 0, 0),
    "Fábrica Coffee Roasters": (10000, 1150, 0, 0),
}
rows = ",\n".join(f"    {apex_val('Name', name)} => new List<Decimal>{{ {lim}, {aberto}, {vencido}, {dias} }}"
                  for name, (lim, aberto, vencido, dias) in CONTA_CORRENTE.items())
(LOADER / f"{last + 3}-conta-corrente.apex").write_text(
    "// Generated by scripts/passo1/build_contas_exemplo.py; do not edit by hand.\n"
    "// Conta corrente (Passo 7): the balance an ERP would copy, on the accounts with no Conta-mãe whose name starts\n"
    "// with each key: credit limit, open balance, overdue amount, days overdue. Run it after the accounts exist.\n"
    "Map<String, List<Decimal>> saldos = new Map<String, List<Decimal>>{\n" + rows + "\n};\n"
    "List<Account> accs = new List<Account>();\n"
    "for (Account a : [SELECT Id, Name FROM Account WHERE ParentId = null AND RecordType.DeveloperName IN "
    "('LOBA_Entidade', 'LOBA_Estabelecimento')]) {\n"
    "    for (String inicio : saldos.keySet()) {\n"
    "        if (a.Name.startsWith(inicio)) {\n"
    "            List<Decimal> s = saldos.get(inicio);\n"
    "            accs.add(new Account(Id = a.Id, LOBA_Limite_Credito__c = s[0], LOBA_Saldo_Aberto__c = s[1], "
    "LOBA_Valor_Vencido__c = s[2], LOBA_Dias_Atraso_Max__c = s[3], LOBA_Saldo_Atualizado_Em__c = Datetime.now()));\n"
    "        }\n"
    "    }\n"
    "}\n"
    "update accs;\n"
    "System.debug('RESULT ' + accs.size() + ' contas com conta corrente');\n", encoding="utf-8")

# ---------------------------------------------------------------- review table
TIPO_PT = {"Turismo no espaco rural": "TER", "Cafe": "Café", "AL Moradia": "AL moradia", "AL Apartamento": "AL apartamento"}
md = ["# Passo 1 · Contas de exemplo (dados reais + dados comerciais simulados)", "",
      "Gerado por `scripts/passo1/build_contas_exemplo.py`. Nome, tipologia, classificação, capacidade, morada e nº de "
      "registo vêm de fontes públicas; os dados comerciais (cliente/prospect, concorrente, contratos, encomendas, "
      "colaboradores, sazonalidade, lugares, refeições) são **simulados** e assinalados na descrição de cada conta. "
      "Não se guardam nomes nem NIF de pessoas singulares.", "",
      "## Entidades", "", "| Entidade | Gestão | Nº unidades | Fonte das unidades |", "|---|---|---|---|"]
for e in ents:
    md.append(f"| {e['Name']} | {e['LOBA_Gestao__c']} | {e['LOBA_Num_Unidades__c']} | {e['_fonte_unidades']} |")
md += ["", "## Estabelecimentos", "",
       "| # | Estabelecimento | Tipo | Conta-mãe | Capacidade | Região | Potencial esperado | Fonte | Serve para testar |",
       "|---|---|---|---|---|---|---|---|---|"]
for e in estabs:
    cap = (f"{e['LOBA_Num_Quartos__c']} quartos" if e.get("LOBA_Num_Quartos__c") else
           f"{e['LOBA_Lugares__c']} lugares" if e.get("LOBA_Lugares__c") else f"{e['LOBA_Refeicoes_Dia__c']} refeições/dia")
    par = ent_by_key[e["parent"]]["Name"].split(" (")[0] if e["parent"] else "—"
    md.append(f"| {e['key']} | {e['Name']} | {TIPO_PT.get(e['LOBA_Tipo_Estabelecimento__c'], e['LOBA_Tipo_Estabelecimento__c'])} | "
              f"{par} | {cap} | {e['LOBA_Regiao__c']} | {e['_potencial_esperado']} | {e['_fonte'].split(' (')[0]} | {e['_testa']} |")
md += ["", "## Conta corrente (Passo 7, simulada)", "",
       "Saldos de exemplo, como um ERP os copiaria para a entidade legal (a conta-mãe quando existe). "
       "As contas que não estão aqui ficam sem dados de conta corrente.", "",
       "| Conta (início do nome) | Limite de crédito | Saldo em aberto | Valor vencido | Dias de atraso | Estado |",
       "|---|---|---|---|---|---|"]
for name, (lim, aberto, vencido, dias) in CONTA_CORRENTE.items():
    estado = "Bloqueado" if dias > 90 or aberto > lim else "Atenção" if vencido > 0 or dias > 30 else "OK"
    md.append(f"| {name} | {lim} € | {aberto} € | {vencido} € | {dias} | {estado} |")
(OUT / "contas-exemplo.md").write_text("\n".join(md) + "\n", encoding="utf-8")
print(f"{len(ents)} entidades, {len(estabs)} estabelecimentos")
print("Potencial:", {p: sum(1 for e in estabs if e['_potencial_esperado'] == p) for p in 'ABC'})
