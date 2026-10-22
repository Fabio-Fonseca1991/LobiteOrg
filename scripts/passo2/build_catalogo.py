"""Build the Passo 2 product catalogue (38 F&B products) and its Apex loaders.

Usage: python -I scripts/passo2/build_catalogo.py data/passo2
Writes catalogo.json, catalogo.md and apex/*.apex. Prices are simulated (EUR, sem IVA).
Specs for the Agente Comercial's recommendations (Passo 6: capacity, energy efficiency, warranty, noise) are
simulated too. Passo 7 (Quotation Manager) adds each product's line class, four chemicals and the chemical given
with Premium equipment; the last loader brings an org loaded before Passo 7 up to date.
"""

import json
import sys
from pathlib import Path

OUT = Path(sys.argv[1])

TIPO = {
    "H": "Hotel",
    "P": "Pousada",
    "HR": "Hotel rural",
    "TER": "Turismo no espaco rural",
    "ALM": "AL Moradia",
    "ALA": "AL Apartamento",
    "TA": "Take-away",
    "C": "Cafe",
    "PA": "Pastelaria",
    "B": "Bar",
    "R": "Restaurante",
}
SEM_AL = [t for t in TIPO if t not in ("ALM", "ALA")]
TODOS = list(TIPO)
FAMILIA = {
    "CF": "Confecao",
    "FR": "Frio e conservacao",
    "LV": "Lavagem",
    "CB": "Cafetaria e bar",
    "CS": "Consumiveis",
    "AT": "Assistencia tecnica",
}
SIMULADO = " Preço simulado para a demo."

# code, name, gama, energia, kW, (min, max) refeições/dia, m², prazo dias, preço €, tipos, descrição
P = [
    ("CF-01", "Forno combinado 6 GN 1/1 elétrico", "Profissional", "Eletrica", 10.8, (50, 150), 0.7, 21, 11900,
     ["H", "P", "HR", "R", "TA"],
     "Forno combinado a vapor e convecção para 6 tabuleiros GN 1/1, com limpeza automática e sonda de temperatura. Serve cozinhas de 50 a 150 refeições por dia: assar, cozer a vapor e regenerar no mesmo equipamento."),
    ("CF-02", "Forno combinado 10 GN 1/1 elétrico", "Premium", "Eletrica", 18.9, (150, 400), 0.8, 30, 17800,
     ["H", "P", "HR", "R"],
     "Forno combinado de 10 tabuleiros GN 1/1, com cocção noturna, programas por produto e registo HACCP. Para cozinhas de hotel ou restaurante com 150 a 400 refeições por dia e serviço de banquetes."),
    ("CF-03", "Forno combinado 10 GN 1/1 a gás", "Premium", "Gas", 0.9, (150, 400), 0.8, 30, 18900,
     ["H", "P", "R"],
     "Versão a gás do forno combinado de 10 tabuleiros GN 1/1, para cozinhas com potência elétrica limitada. Mesma capacidade, 150 a 400 refeições por dia; precisa de ligação de gás e extração."),
    ("CF-04", "Forno de convecção compacto, 4 tabuleiros", "Essencial", "Eletrica", 6.3, (0, 80), 0.5, 10, 2650,
     ["HR", "TER", "TA", "C", "PA", "R"],
     "Forno de convecção de bancada com 4 tabuleiros 600 × 400, ideal para pastelaria, pão e pequenos-almoços. Para operações até 80 refeições por dia; liga a uma tomada trifásica comum."),
    ("CF-05", "Fogão 4 queimadores a gás com forno", "Profissional", "Gas", 0, (30, 200), 0.6, 14, 3400,
     ["H", "P", "HR", "TER", "R", "TA"],
     "Fogão profissional de 4 queimadores de alto rendimento sobre forno estático a gás. Base de qualquer linha quente tradicional, de 30 a 200 refeições por dia."),
    ("CF-06", "Placa de indução 4 zonas", "Profissional", "Eletrica", 14.0, (30, 200), 0.6, 14, 5200,
     ["H", "P", "HR", "R", "TA"],
     "Placa de indução profissional com 4 zonas de 3,5 kW, mais rápida e mais fresca do que o gás. Alternativa ao fogão em cozinhas sem gás; pede potência elétrica disponível."),
    ("CF-07", "Fritadeira elétrica 2 × 10 L", "Profissional", "Eletrica", 18.0, (40, 300), 0.4, 10, 2900,
     ["H", "R", "TA", "B"],
     "Fritadeira de duas cubas de 10 litros com zona fria e filtragem de óleo. Para take-away, snack-bar e linhas de restaurante com fritos frequentes."),
    ("CF-08", "Chapa grelhadora a gás, 80 cm", "Essencial", "Gas", 0, (20, 200), 0.5, 10, 1650,
     ["R", "TA", "C", "B"],
     "Chapa de aço cromado de 80 cm a gás para grelhados, hambúrgueres e tostas. Equipamento de entrada para cafés, bares e take-away com cozinha simples."),
    ("CF-09", "Marmita basculante elétrica 80 L", "Premium", "Eletrica", 15.0, (300, 1000), 1.0, 45, 14500,
     ["H"],
     "Marmita basculante de 80 litros com camisa de vapor para sopas, molhos e cozidos em grande quantidade. Só faz sentido em hotéis grandes com banquetes, acima de 300 refeições por dia."),
    ("CF-10", "Kit de cozinha AL (micro-ondas, placa vitrocerâmica 2 zonas, chaleira)", "Essencial", "Eletrica", 3.5, (0, 10), None, 5, 590,
     ["ALM", "ALA", "TER"],
     "Kit de pequeno equipamento para a cozinha de um alojamento local: micro-ondas, placa vitrocerâmica de 2 zonas e chaleira, de uso semi-profissional. Pensado para gestores de AL que equipam várias unidades de uma vez."),
    ("FR-01", "Armário refrigerado 1 porta GN 2/1, 600 L", "Essencial", "Eletrica", 0.4, (0, 150), 0.6, 7, 1950,
     SEM_AL,
     "Armário refrigerado de inox com 600 litros e grelhas GN 2/1, de 0 a 8 °C. A peça de frio mais comum em qualquer cozinha profissional pequena."),
    ("FR-02", "Armário refrigerado 2 portas GN 2/1, 1 400 L", "Profissional", "Eletrica", 0.6, (80, 400), 1.1, 10, 3150,
     ["H", "P", "HR", "R", "TA"],
     "Armário refrigerado de duas portas com 1 400 litros, para cozinhas de 80 a 400 refeições por dia. Controlo digital e alarme de temperatura para o registo HACCP."),
    ("FR-03", "Mesa refrigerada 3 portas com tampo de saladete", "Profissional", "Eletrica", 0.5, (30, 300), 1.0, 10, 2400,
     ["H", "R", "TA", "C", "B"],
     "Mesa refrigerada de 3 portas com tampo para cubetas GN, para a linha de montagem de saladas, pizzas e sandes. Junta frio e bancada de trabalho no mesmo espaço."),
    ("FR-04", "Abatedor de temperatura 5 GN", "Profissional", "Eletrica", 1.4, (50, 300), 0.6, 21, 6800,
     ["H", "P", "HR", "R", "TA", "PA"],
     "Abatedor rápido de temperatura para 5 tabuleiros GN, de +70 °C a +3 °C em 90 minutos. Permite cozinhar antes e servir depois com segurança: banquetes, take-away e pastelaria."),
    ("FR-05", "Câmara frigorífica modular 6 m³", "Premium", "Eletrica", 1.8, (200, 1000), 3.5, 35, 11500,
     ["H", "P", "R"],
     "Câmara frigorífica modular de 6 m³ em painel isotérmico, com grupo de frio e estantes. Para hotéis e restaurantes com grande stock de frescos, acima de 200 refeições por dia."),
    ("FR-06", "Vitrine refrigerada de pastelaria 1,2 m", "Profissional", "Eletrica", 0.9, None, 1.0, 21, 4300,
     ["PA", "C", "B"],
     "Vitrine refrigerada de 1,2 m com vidro curvo e iluminação LED para bolos e salgados. Equipamento de venda: mantém o produto fresco e à vista do cliente."),
    ("FR-07", "Máquina de gelo 50 kg/24 h", "Essencial", "Eletrica", 0.6, None, 0.3, 7, 2150,
     ["H", "P", "HR", "R", "C", "B"],
     "Máquina de gelo em cubo com produção de 50 kg por dia e reserva de 25 kg. Indispensável em bares, esplanadas e hotéis com serviço de bebidas."),
    ("LV-01", "Máquina de lavar copos 40 × 40", "Essencial", "Eletrica", 3.2, None, 0.3, 7, 2250,
     ["HR", "TER", "R", "C", "PA", "B"],
     "Máquina de lavar copos com cesto de 40 × 40 cm e ciclo de 2 minutos, instalada debaixo do balcão. Para cafés e bares, onde a loiça é sobretudo copos e chávenas."),
    ("LV-02", "Máquina de lavar louça frontal 50 × 50", "Essencial", "Eletrica", 6.5, (20, 150), 0.4, 7, 2950,
     ["HR", "TER", "R", "TA", "C", "PA"],
     "Máquina de lavar louça de carga frontal com cesto de 50 × 50 cm, até 40 cestos por hora. Primeira máquina profissional para cozinhas até 150 refeições por dia."),
    ("LV-03", "Máquina de lavar louça de capota 50 × 50", "Profissional", "Eletrica", 9.0, (80, 400), 0.8, 14, 5900,
     ["H", "P", "HR", "R", "TA"],
     "Máquina de capota com cestos de 50 × 50 cm e até 60 cestos por hora, integrada em mesa de entrada e saída. Padrão em restaurantes e hotéis de 80 a 400 refeições por dia."),
    ("LV-04", "Máquina de lavar louça de túnel, 1 200 pratos/h", "Premium", "Eletrica", 30.0, (400, 1500), 4.0, 45, 26000,
     ["H", "P"],
     "Máquina de túnel com arrasto de cestos e capacidade de 1 200 pratos por hora, com recuperação de calor. Só para hotéis grandes com banquetes, acima de 400 refeições por dia; pede projeto de espaço e potência."),
    ("CB-01", "Máquina de café espresso 2 grupos", "Profissional", "Eletrica", 4.5, None, 0.4, 10, 6400,
     ["H", "HR", "R", "C", "PA", "B"],
     "Máquina de café espresso tradicional de 2 grupos com caldeira de 11 litros e doseamento automático. A máquina de referência para um café ou pastelaria independente."),
    ("CB-02", "Máquina de café espresso 3 grupos, multicaldeira", "Premium", "Eletrica", 6.8, None, 0.5, 21, 10900,
     ["H", "P", "C"],
     "Máquina de 3 grupos com caldeira independente por grupo e controlo de temperatura ao décimo de grau. Para cafés de grande movimento e bares de hotel que vendem café de especialidade."),
    ("CB-03", "Moinho de café on-demand", "Profissional", "Eletrica", 0.5, None, 0.1, 7, 1150,
     ["H", "R", "C", "PA", "B"],
     "Moinho de mós planas de 64 mm que mói a dose no momento, sem café velho no doseador. Complemento natural de qualquer máquina de espresso profissional."),
    ("CB-04", "Máquina de café superautomática para pequeno-almoço self-service", "Profissional", "Eletrica", 3.0, None, 0.3, 14, 7300,
     ["H", "P", "HR", "TER"],
     "Máquina superautomática com moinho e leite fresco, operada pelo próprio hóspede no buffet de pequeno-almoço. Até 200 bebidas por dia sem barista."),
    ("CS-01", "Detergente para máquina de lavar louça, 4 × 5 L", None, "Nao aplicavel", None, None, None, 3, 64,
     SEM_AL,
     "Detergente líquido alcalino para máquinas de lavar louça e copos profissionais, em caixa de 4 garrafões de 5 litros. Consumível recorrente de qualquer cliente com máquina de lavar."),
    ("CS-02", "Abrilhantador, 4 × 5 L", None, "Nao aplicavel", None, None, None, 3, 72,
     SEM_AL,
     "Abrilhantador ácido para secagem sem marcas, em caixa de 4 garrafões de 5 litros. Vendido em conjunto com o detergente no fornecimento anual de consumíveis."),
    ("CS-03", "Kit de limpeza para forno combinado (pastilhas e descalcificante)", None, "Nao aplicavel", None, None, None, 3, 89,
     ["H", "P", "HR", "R", "TA"],
     "Pastilhas de limpeza e descalcificante para o ciclo automático dos fornos combinados, para cerca de um mês de uso diário. Protege o gerador de vapor e a garantia do equipamento."),
    ("CS-04", "Kit de amenities e consumíveis AL, 10 estadias", None, "Nao aplicavel", None, None, None, 3, 38,
     ["ALM", "ALA", "TER"],
     "Kit para 10 estadias com cápsulas de café, chá, detergente da loiça, esponjas e amenities de casa de banho. Fornecimento recorrente para gestores de alojamento local."),
    ("CS-05", "Pastilhas de limpeza para máquina de café, 100 unidades", None, "Nao aplicavel", None, None, None, 3, 45,
     ["H", "P", "HR", "R", "C", "PA", "B"],
     "Pastilhas para a limpeza diária dos grupos e circuitos das máquinas de café espresso, em embalagem de 100. Mantêm o sabor do café e a garantia da máquina."),
    ("CS-06", "Descalcificante para máquina de café, 4 × 1 L", None, "Nao aplicavel", None, None, None, 3, 58,
     ["H", "P", "HR", "R", "C", "PA", "B"],
     "Descalcificante líquido para caldeiras de máquinas de café profissionais, em caixa de 4 garrafas de 1 litro. Previne o calcário nas caldeiras e nas resistências."),
    ("CS-07", "Desengordurante para marmita basculante, 4 × 5 L", None, "Nao aplicavel", None, None, None, 3, 69,
     ["H"],
     "Desengordurante alcalino para a cuba e a tampa das marmitas basculantes, em caixa de 4 garrafões de 5 litros. Seguro para aço inoxidável."),
    ("CS-08", "Higienizante para câmaras frigoríficas, 4 × 5 L", None, "Nao aplicavel", None, None, None, 3, 74,
     ["H", "P", "R"],
     "Higienizante para paredes, prateleiras e evaporadores de câmaras frigoríficas, sem enxaguamento, em caixa de 4 garrafões de 5 litros."),
    ("AT-01", "Contrato de assistência Essencial, anual: 1 visita preventiva, resposta em 72 h", "Essencial", "Nao aplicavel", None, None, None, None, 690,
     SEM_AL,
     "Contrato anual com uma visita de manutenção preventiva e intervenção em avaria até 72 horas. Mão de obra incluída, peças à parte."),
    ("AT-02", "Contrato de assistência Profissional, anual: 2 visitas, resposta em 24 h", "Profissional", "Nao aplicavel", None, None, None, None, 1650,
     ["H", "P", "HR", "R", "TA", "C", "PA", "B"],
     "Contrato anual com duas visitas preventivas e intervenção em avaria até 24 horas, incluindo fins de semana na época alta. Mão de obra e deslocações incluídas, peças à parte."),
    ("AT-03", "Contrato de assistência Premium, anual: 4 visitas, resposta em 8 h, peças incluídas", "Premium", "Nao aplicavel", None, None, None, None, 3900,
     ["H", "P", "R"],
     "Contrato anual com quatro visitas preventivas, intervenção em avaria até 8 horas e peças incluídas. Para cozinhas que não podem parar: hotéis e restaurantes de grande volume."),
    ("AT-04", "Instalação e arranque, por equipamento", None, "Nao aplicavel", None, None, None, None, 250,
     TODOS,
     "Instalação, ligação e arranque de um equipamento pelo técnico LOBA, com formação rápida da equipa. Uma linha por equipamento novo na proposta."),
    ("AT-05", "Transporte e deslocação para as Regiões Autónomas", None, "Nao aplicavel", None, None, None, 7, 450,
     TODOS,
     "Transporte marítimo e deslocação do técnico para os Açores ou a Madeira, por proposta. Só se aplica a estabelecimentos nas Regiões Autónomas e acrescenta 7 dias ao prazo."),
]

# Specs (simulated, plausible): capacity, energy efficiency (Alta/Media/Baixa), warranty (years), noise dB(A).
# Equipment only; consumables and services have none.
ESPECS = {
    "CF-01": ("6 tabuleiros GN 1/1", "Alta", 2, 58),
    "CF-02": ("10 tabuleiros GN 1/1", "Alta", 3, 60),
    "CF-03": ("10 tabuleiros GN 1/1", "Media", 3, 62),
    "CF-04": ("4 tabuleiros 600 × 400", "Media", 1, 55),
    "CF-05": ("4 queimadores e forno estático", "Baixa", 2, 52),
    "CF-06": ("4 zonas de 3,5 kW", "Alta", 2, 45),
    "CF-07": ("2 cubas de 10 L", "Media", 2, 50),
    "CF-08": ("chapa de 80 cm", "Baixa", 1, 48),
    "CF-09": ("80 L", "Media", 3, 52),
    "CF-10": ("micro-ondas, placa de 2 zonas e chaleira", "Media", 2, 45),
    "FR-01": ("600 L", "Media", 2, 48),
    "FR-02": ("1 400 L", "Alta", 3, 50),
    "FR-03": ("3 portas e tampo de saladete", "Media", 2, 49),
    "FR-04": ("5 tabuleiros GN, 20 kg por ciclo", "Media", 2, 58),
    "FR-05": ("6 m³", "Alta", 3, 52),
    "FR-06": ("1,2 m de exposição", "Media", 2, 47),
    "FR-07": ("50 kg de gelo por 24 h", "Media", 1, 55),
    "LV-01": ("cestos 40 × 40, 30 cestos por hora", "Media", 1, 60),
    "LV-02": ("cestos 50 × 50, 40 cestos por hora", "Media", 2, 62),
    "LV-03": ("cestos 50 × 50, 60 cestos por hora", "Alta", 3, 64),
    "LV-04": ("1 200 pratos por hora", "Alta", 3, 68),
    "CB-01": ("2 grupos, caldeira de 11 L", "Media", 2, 62),
    "CB-02": ("3 grupos, uma caldeira por grupo", "Alta", 3, 60),
    "CB-03": ("moagem por dose, tremonha de 1,5 kg", "Media", 2, 72),
    "CB-04": ("até 200 chávenas por dia", "Media", 2, 58),
}

# Passo 7: the line class decides which lines get a discount (equipment, or contract lines on a Contrato deal);
# installation and transport are services, never discounted.
def classe(code):
    if code in ("AT-01", "AT-02", "AT-03"):
        return "Contrato"
    if code in ("AT-04", "AT-05"):
        return "Servico"
    if code.startswith("CS-"):
        return "Consumivel"
    return "Equipamento"


# Passo 7: the chemical given, one per unit, with each Premium piece of equipment on a client's replacement.
QUIMICO_OFERTA = {
    "CF-02": "CS-03",
    "CF-03": "CS-03",
    "CF-09": "CS-07",
    "FR-05": "CS-08",
    "LV-04": "CS-01",
    "CB-02": "CS-05",
}

products = []
for code, name, gama, energia, kw, ref, area, prazo, preco, tipos, desc in P:
    capacidade, eficiencia, garantia, ruido = ESPECS.get(code, (None, None, None, None))
    products.append(
        {
            "ProductCode": "LOBA-" + code,
            "Name": name,
            "Family": FAMILIA[code[:2]],
            "Description": desc + SIMULADO,
            "LOBA_Gama__c": gama,
            "LOBA_Tipos_Plausiveis__c": ";".join(TIPO[t] for t in tipos),
            "LOBA_Energia__c": energia,
            "LOBA_Potencia_kW__c": kw,
            "LOBA_Refeicoes_Dia_Min__c": ref[0] if ref else None,
            "LOBA_Refeicoes_Dia_Max__c": ref[1] if ref else None,
            "LOBA_Area_Ocupada_m2__c": area,
            "LOBA_Prazo_Entrega_Dias__c": prazo,
            "LOBA_Capacidade__c": capacidade,
            "LOBA_Eficiencia_Energetica__c": eficiencia,
            "LOBA_Garantia_Anos__c": garantia,
            "LOBA_Ruido_dB__c": ruido,
            "LOBA_Classe_Linha__c": classe(code),
            "Preco": preco,
            "QuimicoOferta": "LOBA-" + QUIMICO_OFERTA[code] if code in QUIMICO_OFERTA else None,
            "_tipos": tipos,
        }
    )
assert len(products) == 38, len(products)
assert len({p["ProductCode"] for p in products}) == 38
CODIGOS = {p["ProductCode"] for p in products}
assert all(p["QuimicoOferta"] in CODIGOS for p in products if p["QuimicoOferta"])
assert all(p["LOBA_Gama__c"] == "Premium" for p in products if p["QuimicoOferta"])
assert set(ESPECS) <= {p["ProductCode"][5:] for p in products}

OUT.mkdir(parents=True, exist_ok=True)
(OUT / "catalogo.json").write_text(
    json.dumps([{k: v for k, v in p.items() if not k.startswith("_")} for p in products], ensure_ascii=False, indent=2) + "\n",
    encoding="utf-8",
)


EFICIENCIA_LABEL = {"Alta": "Alta", "Media": "Média", "Baixa": "Baixa"}
CLASSE_LABEL = {"Equipamento": "Equipamento", "Contrato": "Contrato", "Consumivel": "Consumível", "Servico": "Serviço"}


def fmt(v):
    if v is None:
        return ""
    if isinstance(v, float):
        return f"{v:.1f}".replace(".", ",")
    return f"{v:,}".replace(",", " ")


md = [
    "# Catálogo LOBA (Passo 2)",
    "",
    "Gerado por `scripts/passo2/build_catalogo.py`; não editar à mão. Preços em euros sem IVA, **simulados**.",
    "",
    "Tipos: H Hotel, P Pousada, HR Hotel rural, TER Turismo no espaço rural, ALM AL Moradia, ALA AL Apartamento, "
    "TA Take-away, C Café, PA Pastelaria, B Bar, R Restaurante.",
    "",
    "| Código | Produto | Família | Gama | Energia | kW | Refeições/dia | m² | Prazo (dias) | Preço (€) | Tipos | "
    "Capacidade | Eficiência | Garantia (anos) | Ruído (dB) | Classe | Oferta |",
    "| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |",
]
for p in products:
    ref = (
        f"{fmt(p['LOBA_Refeicoes_Dia_Min__c'])}–{fmt(p['LOBA_Refeicoes_Dia_Max__c'])}"
        if p["LOBA_Refeicoes_Dia_Max__c"] is not None
        else ""
    )
    md.append(
        f"| {p['ProductCode']} | {p['Name']} | {p['Family']} | {p['LOBA_Gama__c'] or ''} | {p['LOBA_Energia__c']} | "
        f"{fmt(p['LOBA_Potencia_kW__c'])} | {ref} | {fmt(p['LOBA_Area_Ocupada_m2__c'])} | {fmt(p['LOBA_Prazo_Entrega_Dias__c'])} | "
        f"{fmt(p['Preco'])} | {', '.join(p['_tipos'])} | {p['LOBA_Capacidade__c'] or ''} | "
        f"{EFICIENCIA_LABEL.get(p['LOBA_Eficiencia_Energetica__c'], '')} | {fmt(p['LOBA_Garantia_Anos__c'])} | "
        f"{fmt(p['LOBA_Ruido_dB__c'])} | {CLASSE_LABEL[p['LOBA_Classe_Linha__c']]} | {p['QuimicoOferta'] or ''} |"
    )
md += ["", "## Produtos plausíveis por tipo", "", "| Tipo | Produtos |", "| --- | --- |"]
for k, v in TIPO.items():
    md.append(f"| {v} | {sum(1 for p in products if k in p['_tipos'])} |")
(OUT / "catalogo.md").write_text("\n".join(md) + "\n", encoding="utf-8")


def apex_str(s):
    return "'" + s.replace("\\", "\\\\").replace("'", "\\'") + "'"


def apex_val(v):
    if v is None:
        return "null"
    if isinstance(v, str):
        return apex_str(v)
    return str(v)


LOADER = OUT / "apex"
LOADER.mkdir(exist_ok=True)
for old in LOADER.glob("*.apex"):
    old.unlink()
(LOADER / "0-limpar.apex").write_text(
    "// Deletes the Passo 2 catalogue: LOBA products (and their price book entries) and the LOBA Tabela 2026 price book.\n"
    "// Fails if a product is already on an opportunity or quote line: delete those first.\n"
    "List<Product2> prods = [SELECT Id FROM Product2 WHERE ProductCode LIKE 'LOBA-%'];\n"
    "delete prods;\n"
    "List<Pricebook2> pbs = [SELECT Id FROM Pricebook2 WHERE Name = 'LOBA Tabela 2026'];\n"
    "delete pbs;\n"
    "System.debug('RESULT deleted ' + prods.size() + ' produtos e ' + pbs.size() + ' tabela');\n",
    encoding="utf-8",
)
CHUNK = 12
FIELDS = [
    "ProductCode",
    "Name",
    "Family",
    "Description",
    "LOBA_Gama__c",
    "LOBA_Tipos_Plausiveis__c",
    "LOBA_Energia__c",
    "LOBA_Potencia_kW__c",
    "LOBA_Refeicoes_Dia_Min__c",
    "LOBA_Refeicoes_Dia_Max__c",
    "LOBA_Area_Ocupada_m2__c",
    "LOBA_Prazo_Entrega_Dias__c",
    "LOBA_Capacidade__c",
    "LOBA_Eficiencia_Energetica__c",
    "LOBA_Garantia_Anos__c",
    "LOBA_Ruido_dB__c",
    "LOBA_Classe_Linha__c",
]
for i in range(0, len(products), CHUNK):
    lines = [
        "// Generated by scripts/passo2/build_catalogo.py; do not edit by hand.",
        "List<Product2> prods = new List<Product2>();",
    ]
    for p in products[i : i + CHUNK]:
        parts = [f"{k} = {apex_val(p[k])}" for k in FIELDS if p[k] is not None]
        lines.append(f"prods.add(new Product2(IsActive = true, {', '.join(parts)}));")
    lines += ["insert prods;", "System.debug('RESULT inserted ' + prods.size() + ' produtos');"]
    (LOADER / f"{i // CHUNK + 1}-produtos.apex").write_text("\n".join(lines) + "\n", encoding="utf-8")
n = (len(products) - 1) // CHUNK + 2
prices = ",\n".join(f"    {apex_str(p['ProductCode'])} => {p['Preco']}" for p in products)
(LOADER / f"{n}-precos.apex").write_text(
    "// Generated by scripts/passo2/build_catalogo.py; do not edit by hand.\n"
    "// Standard Price Book + LOBA Tabela 2026, same list prices (EUR, sem IVA, simulados).\n"
    f"Map<String, Decimal> preco = new Map<String, Decimal>{{\n{prices}\n}};\n"
    "Pricebook2 std = [SELECT Id, IsActive FROM Pricebook2 WHERE IsStandard = true LIMIT 1];\n"
    "if (!std.IsActive) { std.IsActive = true; update std; }\n"
    "List<Pricebook2> loba = [SELECT Id FROM Pricebook2 WHERE Name = 'LOBA Tabela 2026' LIMIT 1];\n"
    "Pricebook2 pb = loba.isEmpty() ? new Pricebook2(Name = 'LOBA Tabela 2026', IsActive = true,\n"
    "    Description = 'Tabela de preços LOBA 2026 (simulada). Usada pelo Quotation Manager.') : loba[0];\n"
    "if (loba.isEmpty()) { insert pb; }\n"
    "List<PricebookEntry> stdEntries = new List<PricebookEntry>();\n"
    "List<PricebookEntry> lobaEntries = new List<PricebookEntry>();\n"
    "for (Product2 p : [SELECT Id, ProductCode FROM Product2 WHERE ProductCode IN :preco.keySet()\n"
    "        AND Id NOT IN (SELECT Product2Id FROM PricebookEntry WHERE Pricebook2Id = :pb.Id)]) {\n"
    "    Decimal v = preco.get(p.ProductCode);\n"
    "    stdEntries.add(new PricebookEntry(Pricebook2Id = std.Id, Product2Id = p.Id, UnitPrice = v, IsActive = true));\n"
    "    lobaEntries.add(new PricebookEntry(Pricebook2Id = pb.Id, Product2Id = p.Id, UnitPrice = v, IsActive = true));\n"
    "}\n"
    "insert stdEntries;\n"
    "insert lobaEntries;\n"
    "System.debug('RESULT inserted ' + lobaEntries.size() + ' precos em cada tabela');\n",
    encoding="utf-8",
)
# Specs on products already loaded (their lines and quotes stay): update by product code.
specs = [p for p in products if p["LOBA_Capacidade__c"]]
rows = ",\n".join(
    f"    {apex_str(p['ProductCode'])} => new List<Object>{{{apex_str(p['LOBA_Capacidade__c'])}, "
    f"{apex_str(p['LOBA_Eficiencia_Energetica__c'])}, {p['LOBA_Garantia_Anos__c']}, {p['LOBA_Ruido_dB__c']}}}"
    for p in specs
)
(LOADER / f"{n + 1}-especificacoes.apex").write_text(
    "// Generated by scripts/passo2/build_catalogo.py; do not edit by hand.\n"
    "// Specs of the equipment (simulated): capacity, energy efficiency, warranty, noise. Updates products already\n"
    "// loaded, by product code; safe to run again.\n"
    f"Map<String, List<Object>> especs = new Map<String, List<Object>>{{\n{rows}\n}};\n"
    "List<Product2> prods = [SELECT Id, ProductCode FROM Product2 WHERE ProductCode IN :especs.keySet()];\n"
    "for (Product2 p : prods) {\n"
    "    List<Object> e = especs.get(p.ProductCode);\n"
    "    p.LOBA_Capacidade__c = (String) e[0];\n"
    "    p.LOBA_Eficiencia_Energetica__c = (String) e[1];\n"
    "    p.LOBA_Garantia_Anos__c = (Integer) e[2];\n"
    "    p.LOBA_Ruido_dB__c = (Integer) e[3];\n"
    "}\n"
    "update prods;\n"
    "System.debug('RESULT updated ' + prods.size() + ' produtos com especificacoes');\n",
    encoding="utf-8",
)
# Passo 7 on an org loaded before it: add the new chemicals with their prices, then set every product's types,
# line class and gift chemical by product code. Products already on lines and quotes stay; safe to run again.
NOVOS = ("LOBA-CS-05", "LOBA-CS-06", "LOBA-CS-07", "LOBA-CS-08")
novos = []
for p in products:
    if p["ProductCode"] in NOVOS:
        parts = [f"{k} = {apex_val(p[k])}" for k in FIELDS if p[k] is not None]
        novos.append(f"    new Product2(IsActive = true, {', '.join(parts)})")
dados = ",\n".join(
    f"    {apex_str(p['ProductCode'])} => new List<String>{{{apex_str(p['LOBA_Tipos_Plausiveis__c'])}, "
    f"{apex_str(p['LOBA_Classe_Linha__c'])}, {apex_val(p['QuimicoOferta'])}}}"
    for p in products
)
novos_txt = ",\n".join(novos)
precos_novos = ", ".join(f"{apex_str(p['ProductCode'])} => {p['Preco']}" for p in products if p["ProductCode"] in NOVOS)
(LOADER / f"{n + 2}-quotation.apex").write_text(
    "// Generated by scripts/passo2/build_catalogo.py; do not edit by hand.\n"
    "// Passo 7: adds the chemicals CS-05 to CS-08 (simulated prices, both price books) and sets, by product code,\n"
    "// the plausible types, the line class and the chemical given with Premium equipment. Safe to run again.\n"
    f"List<Product2> novos = new List<Product2>{{\n{novos_txt}\n}};\n"
    "Set<String> existentes = new Set<String>();\n"
    "for (Product2 p : [SELECT ProductCode FROM Product2 WHERE ProductCode LIKE 'LOBA-%']) { existentes.add(p.ProductCode); }\n"
    "List<Product2> inserir = new List<Product2>();\n"
    "for (Product2 p : novos) { if (!existentes.contains(p.ProductCode)) { inserir.add(p); } }\n"
    "insert inserir;\n"
    f"Map<String, Decimal> preco = new Map<String, Decimal>{{{precos_novos}}};\n"
    "Pricebook2 std = [SELECT Id FROM Pricebook2 WHERE IsStandard = true LIMIT 1];\n"
    "Pricebook2 pb = [SELECT Id FROM Pricebook2 WHERE Name = 'LOBA Tabela 2026' LIMIT 1];\n"
    "List<PricebookEntry> entradas = new List<PricebookEntry>();\n"
    "for (Product2 p : [SELECT Id, ProductCode FROM Product2 WHERE ProductCode IN :preco.keySet()\n"
    "        AND Id NOT IN (SELECT Product2Id FROM PricebookEntry WHERE Pricebook2Id = :pb.Id)]) {\n"
    "    entradas.add(new PricebookEntry(Pricebook2Id = std.Id, Product2Id = p.Id, UnitPrice = preco.get(p.ProductCode), IsActive = true));\n"
    "}\n"
    "insert entradas;\n"
    "List<PricebookEntry> lobaEntradas = new List<PricebookEntry>();\n"
    "for (PricebookEntry e : entradas) {\n"
    "    lobaEntradas.add(new PricebookEntry(Pricebook2Id = pb.Id, Product2Id = e.Product2Id, UnitPrice = e.UnitPrice, IsActive = true));\n"
    "}\n"
    "insert lobaEntradas;\n"
    f"Map<String, List<String>> dados = new Map<String, List<String>>{{\n{dados}\n}};\n"
    "Map<String, Id> porCodigo = new Map<String, Id>();\n"
    "List<Product2> prods = [SELECT Id, ProductCode FROM Product2 WHERE ProductCode IN :dados.keySet()];\n"
    "for (Product2 p : prods) { porCodigo.put(p.ProductCode, p.Id); }\n"
    "for (Product2 p : prods) {\n"
    "    List<String> d = dados.get(p.ProductCode);\n"
    "    p.LOBA_Tipos_Plausiveis__c = d[0];\n"
    "    p.LOBA_Classe_Linha__c = d[1];\n"
    "    p.LOBA_Quimico_Oferta__c = d[2] == null ? null : porCodigo.get(d[2]);\n"
    "}\n"
    "update prods;\n"
    "System.debug('RESULT inserted ' + inserir.size() + ' quimicos, ' + lobaEntradas.size() + ' precos; updated ' + prods.size() + ' produtos');\n",
    encoding="utf-8",
)
print(f"{len(products)} produtos -> {OUT}")
