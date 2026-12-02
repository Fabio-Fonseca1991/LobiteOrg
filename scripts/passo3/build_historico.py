"""Build the Passo 3 sales history (roadmap Fase 1.3) and the four showcase records (Fase 1.4).

Usage:
    python -I scripts/passo3/build_historico.py data/passo1/contas-exemplo.json data/passo2/catalogo.json data/passo3 [AAAA-MM-DD]

The optional date is the reference day (default 2026-10-15). Every open deal and showcase date is relative to it, so
rebuild with the load day before a demo: risk signals are "days since", and loaded later they drift.

Writes historico.json, historico.md and apex/*.apex. Deterministic (fixed seed), so a rebuild gives the same files.
The last loader adds client emails to the rep (Passo 6, emails to answer), timed in hours before the moment it runs.
Everything is simulated and flagged: opportunities carry MARCA in Description, contacts are fictional people
with @exemplo.invalid emails. Loading needs the LOBA_Carga_Dados permission set (CreatedDate in the past).
"""

import json
import random
import sys
import unicodedata
from datetime import date, datetime, time, timedelta
from pathlib import Path

CONTAS, CATALOGO, OUT = (Path(a) for a in sys.argv[1:4])
HOJE = date.fromisoformat(sys.argv[4]) if len(sys.argv) > 4 else date(2026, 10, 15)
INICIO = HOJE - timedelta(days=365)  # 12 months of closed history
MESES = ["", "janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto", "setembro",
         "outubro", "novembro", "dezembro"]


def ha(dias):
    return HOJE - timedelta(days=dias)


def por_extenso(d):
    return f"{d.day} de {MESES[d.month]}"
MARCA = "Histórico simulado (Passo 3)"
# The Vila Galé group asked for the proposal by this day (31 October on the first reference day, 15 October).
PRAZO_PROPOSTA_VGPL = HOJE + timedelta(days=16)
EMAIL_DOMINIO = "exemplo.invalid"  # reserved TLD: nothing can ever be sent
ALVO_FECHADAS = 60  # halved on 2026-10-29: the org has 5 MB of data storage
MAX_CHUNK = 19000  # anonymous Apex fails to compile somewhere between 20 and 40 KB

rng = random.Random(20261015)

RT_SUB = "LOBA_Substituicao_Equipamento"
RT_PROJ = "LOBA_Projeto_Cozinha"
RT_CONT = "LOBA_Contrato"
COMPETIDORES = ["Frio Atlântico, Lda. (fictício)", "Cozinhas Ibéricas (fictício)", "Lusoequip Hotelaria (fictício)"]
FAMILIA_LABEL = {
    "Confecao": "confeção",
    "Frio e conservacao": "frio",
    "Lavagem": "lavagem",
    "Cafetaria e bar": "cafetaria",
}
MOTIVOS = [("Preco", 30), ("Concorrencia", 25), ("Projeto adiado", 15), ("Sem orcamento", 15),
           ("Prazo de entrega", 10), ("Eficiencia energetica", 5)]
# Passo 7: Ricardo Quaresma, the sales rep, owns every deal, quote, task and meeting (found by username on load).
REP = "quaresma@gmail.com"
# A denied quote keeps the client's words: one fixed sentence per reason, marked as simulated.
PALAVRAS_RECUSA = {
    "Preco": "(simulado) A proposta ficou acima do nosso orçamento.",
    "Concorrencia": "(simulado) Fechámos com outro fornecedor, que apresentou melhores condições.",
    "Projeto adiado": "(simulado) O projeto foi adiado; voltamos a falar mais tarde.",
    "Sem orcamento": "(simulado) Este ano não temos orçamento para este investimento.",
    "Prazo de entrega": "(simulado) O prazo de entrega não serve para a nossa abertura.",
    "Eficiencia energetica": "(simulado) Preferimos equipamento com menor consumo de energia.",
}
# Contract length in years: assistance contracts for 2, consumables for 1 (no random draw, so the rest stays put).
DURACAO_CONTRATO = {"Assistencia tecnica": "2"}
LIMITE_APROVACAO = 40000  # LOBA_Regra_Proposta__mdt.Padrao: above it the manager approves
NOTA_APROVACAO = "Aprovação anterior ao Passo 7: sem histórico de aprovação."

# ---------------------------------------------------------------- inputs

dados = json.loads(CONTAS.read_text(encoding="utf-8"))
ENT = {e["key"]: e for e in dados["entidades"]}
EST = {e["Name"]: e for e in dados["estabelecimentos"]}
CAT = {p["ProductCode"]: p for p in json.loads(CATALOGO.read_text(encoding="utf-8"))}


def conta(nome):
    assert nome in EST, nome
    return EST[nome]


def tipo(acc):
    return acc["LOBA_Tipo_Estabelecimento__c"]


def capacidade(acc):
    """Meals per day the kitchen serves: register data for restauração, estimated from rooms for alojamento."""
    t = tipo(acc)
    if acc.get("LOBA_Refeicoes_Dia__c"):
        return acc["LOBA_Refeicoes_Dia__c"]
    if acc.get("LOBA_Lugares__c"):
        return int(acc["LOBA_Lugares__c"] * 1.5)
    quartos = acc.get("LOBA_Num_Quartos__c") or 4
    if t in ("AL Moradia", "AL Apartamento"):
        return quartos
    return quartos * 2


def regiao_autonoma(acc):
    return acc.get("LOBA_Regiao__c") in ("RA Madeira", "RA Acores")


# Passo 7 added Hotel rural to the 10 GN oven and the blast chiller (an RFP may ask for them). The history samples the
# catalogue as it was before, so the random draws, and with them the deals of Passos 3 to 6, stay where they were.
TIPOS_PASSO7 = {"LOBA-CF-02": {"Hotel rural"}, "LOBA-FR-04": {"Hotel rural"}}


def plausiveis(acc, familia=None, codigos=None):
    t, cap = tipo(acc), capacidade(acc)
    out = []
    for p in CAT.values():
        tipos = set(p["LOBA_Tipos_Plausiveis__c"].split(";")) - TIPOS_PASSO7.get(p["ProductCode"], set())
        if t not in tipos:
            continue
        if familia and p["Family"] != familia:
            continue
        if codigos and p["ProductCode"] not in codigos:
            continue
        lo, hi = p.get("LOBA_Refeicoes_Dia_Min__c"), p.get("LOBA_Refeicoes_Dia_Max__c")
        if lo is not None and hi is not None and not (lo * 0.7 <= cap <= hi * 1.3):
            continue
        out.append(p)
    return out


def ascii_fold(s):
    return "".join(c for c in unicodedata.normalize("NFKD", s) if not unicodedata.combining(c))


def dt(d, hora=10, minuto=0):
    return datetime(d.year, d.month, d.day, hora, minuto).strftime("%Y-%m-%d %H:%M:%S")


def entre(a, b):
    """Random date in [a, b]; b wins if the range is empty."""
    if b <= a:
        return b
    return a + timedelta(days=rng.randint(0, (b - a).days))


# ---------------------------------------------------------------- accounts in scope

PROSPECTS = [
    "Cervejaria Ramiro",
    "Hotel Vila Galé Collection Ponte de Lima Vineyards",
    "Lx Boutique Hotel",
    "Hotel Vila Galé Santa Cruz",
    "Pousada de São Bartolomeu",
    "Pousada do Castelo de Alvito",
    "Hotel Rural da Barrosinha",
    "Restaurante Fialho",
    "Zé Manel dos Ossos",
    "Pastéis de Belém",
    "Telepizza Braga",
    "Frangasqueira Nacional",
]
CONTAS_ESCOPO = [n for n, a in EST.items() if a["Type"] in ("Cliente", "Ex-cliente")] + PROSPECTS
for n in CONTAS_ESCOPO:
    conta(n)

# ---------------------------------------------------------------- contacts (fictional)

NOMES = ["Ana", "Beatriz", "Carla", "Catarina", "Daniela", "Filipa", "Inês", "Joana", "Luísa", "Mariana", "Marta",
         "Patrícia", "Raquel", "Rita", "Sara", "Sofia", "Teresa", "Vera", "André", "Bruno", "Carlos", "Diogo",
         "Duarte", "Fernando", "Filipe", "Gonçalo", "Hugo", "João", "Jorge", "Luís", "Miguel", "Nuno", "Paulo",
         "Pedro", "Ricardo", "Sérgio", "Tiago", "Vasco", "Vítor", "Helena"]
APELIDOS = ["Almeida", "Antunes", "Barros", "Brito", "Cardoso", "Carvalho", "Correia", "Cunha", "Faria", "Fernandes",
            "Gomes", "Lopes", "Machado", "Marques", "Mendes", "Monteiro", "Moreira", "Neves", "Nunes", "Pinto",
            "Ramos", "Reis", "Ribeiro", "Rocha", "Soares", "Teixeira", "Vieira", "Valente", "Quintela", "Seixas"]
CANAIS = [("Telefone", 40), ("Email", 30), ("WhatsApp", 20), ("Presencial", 10)]
DESC_CONTACTO = ("Contacto fictício para demonstração (Passo 3): nome, cargo e email inventados; não é uma pessoa "
                 "real deste negócio. O email usa um domínio reservado e nunca recebe mensagens.")

# Who decides, by tipo (playbook PDF p. 9 + Restaurante row in CLAUDE.md). No "Proprietário": these are real
# businesses and we don't invent owners.
DECISOR = {
    "Hotel": ("Diretor FB", "Diretor de F&B"),
    "Pousada": ("Diretor FB", "Diretor de F&B"),
    "Hotel rural": ("Diretor geral", "Diretor-geral"),
    "Turismo no espaco rural": ("Diretor geral", "Gerente"),
    "AL Moradia": ("Gestor de AL", "Gestor de alojamento"),
    "AL Apartamento": ("Gestor de AL", "Gestor de alojamento"),
    "Restaurante": ("Chef", "Chef executivo"),
    "Take-away": ("Diretor geral", "Gerente de loja"),
    "Cafe": ("Diretor geral", "Gerente"),
    "Pastelaria": ("Diretor geral", "Gerente"),
    "Bar": ("Diretor geral", "Gerente"),
}
SEGUNDO = {
    "Hotel": ("Chef", "Chef executivo"),
    "Pousada": ("Chef", "Chef de cozinha"),
    "Hotel rural": ("Chef", "Chef de cozinha"),
    "Restaurante": ("Compras", "Responsável de compras"),
    "Take-away": ("Manutencao", "Responsável de manutenção"),
}

FEMININOS = {"Ana", "Beatriz", "Carla", "Catarina", "Daniela", "Filipa", "Inês", "Joana", "Luísa", "Mariana", "Marta",
             "Patrícia", "Raquel", "Rita", "Sara", "Sofia", "Teresa", "Vera", "Helena"}

contactos = []  # dicts with key (= email), conta, campos
_usados = set()


def no_feminino(cargo):
    return cargo.replace("Diretor", "Diretora").replace("Gestor ", "Gestora ")


def email_de(primeiro, apelido):
    return f"{ascii_fold(primeiro).lower()}.{ascii_fold(apelido).lower()}@{EMAIL_DOMINIO}"


def novo_contacto(acc_nome, funcao, cargo, canal=None, nome=None, entidade=False):
    while True:
        primeiro, apelido = nome or (rng.choice(NOMES), rng.choice(APELIDOS))
        email = email_de(primeiro, apelido)
        if email not in _usados and (nome or email not in _reservados):
            break
        assert not nome, nome
    _usados.add(email)
    if primeiro in FEMININOS:
        cargo = no_feminino(cargo)
    canal = canal or rng.choices([c for c, _ in CANAIS], [w for _, w in CANAIS])[0]
    c = {
        "key": email,
        "conta": acc_nome,
        "entidade": entidade,
        "campos": {
            "FirstName": primeiro,
            "LastName": apelido,
            "Title": cargo,
            "Email": email,
            "LOBA_Funcao_FB__c": funcao,
            "LOBA_Canal_Preferido__c": canal,
        },
    }
    contactos.append(c)
    return email


DEC = {}  # account name -> decisor email
SEG = {}  # account name -> second contact email (chef, compras…)
HEROI_CONTACTOS = {  # fixed names for the showcase records, so the demo script can name them
    "Grande Real Santa Eulália Resort Hotel Spa": (("Rui", "Matos"), "Telefone", ("Marta", "Seixas"), None),
    "Cervejaria Ramiro": (("Nuno", "Valente"), "Presencial", ("Sofia", "Quintela"), None),
    "Hotel Vila Galé Collection Ponte de Lima Vineyards": (("Helena", "Cardoso"), "Email", ("Tiago", "Barros"),
                                                           ("Diretor FB", "Diretor de F&B")),
    "A Brasileira": (("Duarte", "Reis"), "WhatsApp", None, None),
}
_reservados = {email_de(*n) for f in HEROI_CONTACTOS.values() for n in (f[0], f[2]) if n} | {
    email_de("Patrícia", "Monteiro")}
for nome in CONTAS_ESCOPO:
    acc = conta(nome)
    fixo = HEROI_CONTACTOS.get(nome)
    funcao, cargo = (fixo and fixo[3]) or DECISOR[tipo(acc)]
    DEC[nome] = novo_contacto(nome, funcao, cargo, canal=fixo and fixo[1], nome=fixo and fixo[0])
    grande = capacidade(acc) >= 100 or tipo(acc) in ("Hotel", "Pousada")
    if tipo(acc) in SEGUNDO and (grande or (fixo and fixo[2])):
        f2, c2 = SEGUNDO[tipo(acc)]
        SEG[nome] = novo_contacto(nome, f2, c2, nome=fixo and fixo[2])
# Vila Galé buys centrally: the group's purchasing manager sits on the Entidade.
VG_COMPRAS = novo_contacto(ENT["VGALE"]["Name"], "Compras", "Diretor de compras do grupo", canal="Email",
                           nome=("Patrícia", "Monteiro"), entidade=True)

# ---- client emails to the rep (Passo 6, "emails por responder") --------------------------------------------------
# Received by whoever runs the loader, timed in hours before it runs. Six wait for an answer and two were already
# answered (by an email reply, by a call) to show they drop off. Grande Real's decision-maker writes none: he doesn't
# open emails and prefers the phone (Comercial showcase).
EMAILS = [
    {"de": DEC["Pastéis de Belém"], "horas": 3, "estado": "0",
     "assunto": "Câmara frigorífica avariada outra vez",
     "texto": "Bom dia,\n\nA câmara frigorífica avariou outra vez esta manhã e estamos a perder produto. Conseguem "
              "antecipar a substituição que está na vossa proposta? Precisamos de uma resposta hoje.\n\nObrigada"},
    {"de": DEC["Cervejaria Ramiro"], "horas": 26, "estado": "1",
     "assunto": "Proposta da cozinha",
     "texto": "Boa tarde,\n\nRecebemos uma proposta da Frio Atlântico 8% abaixo da vossa. Conseguem rever a proposta "
              "até sexta? Decidimos na reunião de sócios da próxima semana.\n\nCumprimentos"},
    {"de": DEC["Pousada Mosteiro de Guimarães"], "horas": 50, "estado": "1",
     "assunto": "Renovação do contrato de assistência",
     "texto": "Olá,\n\nO nosso contrato de assistência acaba no fim do mês. Podem enviar a proposta de renovação? Não "
              "queremos ficar sem cobertura na época de Natal.\n\nObrigada"},
    {"de": DEC["Hotel Vila Galé Santa Cruz"], "horas": 70, "estado": "0",
     "assunto": "Levantamento técnico da cozinha",
     "texto": "Bom dia,\n\nQuando podem vir fazer o levantamento técnico da cozinha? A obra começa em janeiro e o "
              "arquiteto precisa das vossas medidas.\n\nCumprimentos"},
    {"de": VG_COMPRAS, "horas": 8, "estado": "0",
     "assunto": "Proposta para a cozinha de Ponte de Lima",
     "texto": f"Bom dia,\n\nPara avançarmos com a aprovação do grupo, precisamos da vossa proposta até "
              f"{por_extenso(PRAZO_PROPOSTA_VGPL)}, com a extração de fumos incluída.\n\nCumprimentos"},
    {"de": SEG["Pousada de São Bartolomeu"], "horas": 100, "estado": "1",
     "assunto": "Catálogo de fornos",
     "texto": "Olá,\n\nPor curiosidade, têm catálogo de fornos combinados? Estamos a pensar nisso para o próximo "
              "ano.\n\nObrigado"},
    {"de": DEC["A Brasileira"], "horas": 72, "estado": "1",
     "assunto": "Entrega da máquina de café",
     "texto": "Olá,\n\nQual é o prazo de entrega da máquina nova, se avançarmos?\n\nObrigado",
     "resposta": {"tipo": "email", "horas": 48,
                  "texto": "Olá Duarte,\n\nObrigado pela pergunta. Ligo-lhe amanhã para combinarmos a data de "
                           "entrega.\n\nCumprimentos"}},
    {"de": DEC["Pousada Convento de Tavira"], "horas": 96, "estado": "1",
     "assunto": "Instalação da máquina de lavar",
     "texto": "Bom dia,\n\nPodem confirmar se a instalação inclui a remoção da máquina antiga?\n\nCumprimentos",
     "resposta": {"tipo": "chamada", "horas": 72, "assunto": "Chamada: resposta ao email sobre a instalação"}},
]

# ---------------------------------------------------------------- products and deal fields


def linhas_substituicao(acc, familia, n_max=2):
    ps = plausiveis(acc, familia)
    assert ps, (acc["Name"], familia)
    escolha = rng.sample(ps, min(len(ps), rng.randint(1, n_max)))
    linhas = [[p["ProductCode"], 2 if capacidade(acc) >= 300 and rng.random() < 0.3 else 1] for p in escolha]
    return linhas


def com_instalacao(acc, linhas):
    n = sum(q for c, q in linhas if not c.startswith(("LOBA-AT", "LOBA-CS")))
    if n and "LOBA-AT-04" in {p["ProductCode"] for p in plausiveis(acc)} and rng.random() < 0.6:
        linhas = linhas + [["LOBA-AT-04", n]]
    if regiao_autonoma(acc):
        linhas = linhas + [["LOBA-AT-05", 1]]
    return linhas


def familias_substituiveis(acc):
    fams = {p["Family"] for p in plausiveis(acc)} & set(FAMILIA_LABEL)
    return sorted(fams)


def linhas_projeto(acc):
    linhas = []
    for familia, n in (("Confecao", rng.choice([1, 2])), ("Frio e conservacao", 1), ("Lavagem", 1)):
        ps = plausiveis(acc, familia)
        if ps:
            for p in rng.sample(ps, min(n, len(ps))):
                linhas.append([p["ProductCode"], 1])
    return com_instalacao(acc, linhas)


def linhas_contrato(acc):
    t, cap = tipo(acc), capacidade(acc)
    al = t in ("AL Moradia", "AL Apartamento")
    if al or (t == "Turismo no espaco rural" and rng.random() < 0.5):
        return "Fornecimento de consumiveis", [["LOBA-CS-04", rng.choice([10, 12, 20, 24, 30])]]
    if rng.random() < 0.55:
        nivel = "LOBA-AT-03" if cap >= 300 else "LOBA-AT-02" if cap >= 80 else "LOBA-AT-01"
        if nivel not in {p["ProductCode"] for p in plausiveis(acc)}:
            nivel = "LOBA-AT-02"
        return "Assistencia tecnica", [[nivel, 1]]
    return "Fornecimento de consumiveis", [["LOBA-CS-01", rng.choice([6, 12, 24])], ["LOBA-CS-02", rng.choice([4, 6, 12])]]


def valor(linhas):
    return sum(CAT[c]["Preco"] * q for c, q in linhas)


def energia(linhas):
    es = {CAT[c]["LOBA_Energia__c"] for c, _ in linhas} - {"Nao aplicavel"}
    return "Mista" if es == {"Gas", "Eletrica"} else ("Gas" if es == {"Gas"} else "Eletrica")


SERVICOS = {
    "Hotel": "Pequeno-almoco buffet;A la carte;Banquetes e eventos;Room service",
    "Pousada": "Pequeno-almoco buffet;A la carte",
    "Hotel rural": "Pequeno-almoco buffet;A la carte",
    "Restaurante": "A la carte",
    "Take-away": "Take-away",
    "Pastelaria": "Cafetaria e pastelaria",
}


def nome_produto(codigo):
    n = CAT[codigo]["Name"]
    return n[0].lower() + n[1:]


# ---------------------------------------------------------------- opportunities

opps = []
_nomes_opp = set()


def nome_opp(acc_nome, rt, linhas, criada, familia=None, tipo_contrato=None):
    if rt == RT_PROJ:
        o_que = "Projeto de cozinha"
    elif rt == RT_CONT:
        o_que = "Contrato de assistência" if tipo_contrato == "Assistencia tecnica" else "Contrato de consumíveis"
    else:
        o_que = f"Substituição de {FAMILIA_LABEL[familia]}"
    base = f"{acc_nome} · {o_que} · {criada:%Y-%m}"
    nome, i = base, 2
    while nome in _nomes_opp:
        nome, i = f"{base} ({i})", i + 1
    _nomes_opp.add(nome)
    return nome


def ciclo(rt, ganha):
    if rt == RT_PROJ:
        return rng.randint(60, 160)
    if rt == RT_CONT:
        return rng.randint(15, 45)
    return rng.randint(20, 60) if ganha else rng.randint(15, 75)


def nova_opp(acc_nome, rt, fase, fecho, criada, linhas=None, familia=None, tipo_contrato=None, motivo=None,
             concorrente=None, extra=None, historia="", heroi=None, risco=None, tarefas=None, eventos=None,
             papeis=None, montante=None):
    acc = conta(acc_nome) if acc_nome in EST else None
    linhas = linhas or []
    v = valor(linhas) if linhas else montante
    campos = {
        "Name": nome_opp(acc_nome, rt, linhas, criada, familia, tipo_contrato),
        "StageName": fase,
        "CloseDate": str(fecho),
        "CreatedDate": dt(criada, 9, 30),
    }
    if not linhas and montante:
        campos["Amount"] = montante
    if rt == RT_SUB:
        principal = next((c for c, _ in linhas if CAT[c]["Family"] == familia), None)
        campos["LOBA_Familia_Substituir__c"] = familia
        anos = rng.randint(8, 16)
        campos["LOBA_Equipamento_Substituir__c"] = (
            f"{nome_produto(principal).split(',')[0]} com {anos} anos" if principal
            else f"Equipamento de {FAMILIA_LABEL[familia]} com {anos} anos")
    if rt == RT_CONT:
        campos["LOBA_Tipo_Contrato__c"] = tipo_contrato
        campos["LOBA_Duracao_Contrato_Anos__c"] = DURACAO_CONTRATO.get(tipo_contrato, "1")
    if rt == RT_PROJ and acc:
        kw = sum((CAT[c].get("LOBA_Potencia_kW__c") or 0) * q for c, q in linhas)
        m2 = sum((CAT[c].get("LOBA_Area_Ocupada_m2__c") or 0) * q for c, q in linhas)
        campos.update({
            "LOBA_Data_Abertura__c": str(fecho + timedelta(days=rng.randint(75, 150))),
            "LOBA_Energia__c": energia(linhas) if linhas else "Eletrica",
            "LOBA_Refeicoes_Dia_Previstas__c": capacidade(acc),
            "LOBA_Tipo_Servico__c": SERVICOS.get(tipo(acc), "A la carte"),
            "LOBA_Potencia_Disponivel_kW__c": max(15, int(round(kw * 1.4 / 5) * 5)),
            "LOBA_Area_Cozinha_m2__c": max(12, int(round(m2 * 9))),
        })
    ganha = fase == "Ganha"
    if v and rt in (RT_SUB, RT_PROJ) and fase not in ("Qualificação",):
        fator = rng.uniform(0.75, 0.9) if motivo == "Preco" else rng.uniform(0.95, 1.15) if ganha else rng.uniform(0.9, 1.1)
        campos["LOBA_Orcamento_Indicado__c"] = int(round(v * fator / 500) * 500) or 500
    if motivo:
        campos["LOBA_Motivo_Perda__c"] = motivo
    if concorrente:
        campos["LOBA_Concorrente__c"] = concorrente
    campos.update(extra or {})
    campos["Description"] = f"{MARCA}. {historia}".strip()
    o = {
        "conta": acc_nome,
        "rt": rt,
        "campos": {k: v for k, v in campos.items() if v is not None},
        "linhas": linhas,
        "papeis": papeis if papeis is not None else ([[DEC[acc_nome], "Decisor", True]] if acc_nome in DEC else []),
        "tarefas": tarefas or [],
        "eventos": eventos or [],
        "heroi": heroi,
        "risco": risco,
        "_criada": criada,
        "_fecho": fecho,
        "_valor": v or 0,
    }
    if rt == RT_PROJ and acc_nome in SEG and papeis is None:
        o["papeis"].append([SEG[acc_nome], "Influenciador tecnico", False])
    opps.append(o)
    return o


def tarefa(quem, dia, tipo_t, assunto, aberto=None, desc=None):
    campos = {
        "Subject": assunto,
        "TaskSubtype": tipo_t,
        "Status": "Completed",
        "Priority": "Normal",
        "ActivityDate": str(dia),
        "CreatedDate": dt(dia, rng.randint(9, 17), rng.choice([0, 15, 30, 45])),
    }
    if tipo_t == "Email":
        campos["LOBA_Email_Aberto__c"] = bool(aberto)
    if desc:
        campos["Description"] = desc
    return {"quem": quem, "campos": campos}


def reuniao(quem, dia, hora, assunto, resumo, local):
    return {"quem": quem, "campos": {
        "Subject": assunto,
        "ActivityDateTime": dt(dia, hora),
        "DurationInMinutes": 60,
        "Location": local,
        "Description": resumo,
        "CreatedDate": dt(dia, 8),
    }}


def tarefas_fechada(o):
    """2–3 completed calls/emails between creation and close; most emails opened."""
    quem, c, f = DEC[o["conta"]], o["_criada"], o["_fecho"]
    ganha = o["campos"]["StageName"] == "Ganha"
    ts = [tarefa(quem, min(c + timedelta(days=rng.randint(1, 4)), f), "Call", "Chamada: levantamento de necessidades")]
    meio = entre(c + timedelta(days=5), f - timedelta(days=3))
    ts.append(tarefa(quem, meio, "Email", "Email: envio da proposta", aberto=rng.random() < 0.85))
    if rng.random() < 0.6:
        assunto = "Chamada: adjudicação e próximos passos" if ganha else "Chamada: resposta do cliente à proposta"
        ts.append(tarefa(quem, f, "Call", assunto))
    return ts


def tarefas_aberta(o, ultima, emails_ignorados, extra=()):
    """Timeline ending at `ultima` days ago. With emails_ignorados the last two emails to the decisor are unopened."""
    quem, c = DEC[o["conta"]], o["_criada"]
    fim = HOJE - timedelta(days=ultima)
    ts = [tarefa(quem, min(c + timedelta(days=1), fim), "Call", "Chamada: levantamento de necessidades")]
    if emails_ignorados:
        ts.append(tarefa(quem, max(c + timedelta(days=2), fim - timedelta(days=14)), "Email",
                         "Email: envio da proposta", aberto=False))
        ts.append(tarefa(quem, fim, "Email", "Email: seguimento da proposta", aberto=False))
    else:
        ts.append(tarefa(quem, max(c + timedelta(days=2), fim - timedelta(days=8)), "Email",
                         "Email: resumo da reunião e próximos passos", aberto=True))
        if not extra:  # extra tasks, when given, are the last activity themselves
            ts.append(tarefa(quem, fim, "Call", "Chamada: ponto de situação"))
    return ts + list(extra)


# ---- pinned history: the four showcase stories ------------------------------------------------------------------

GR = "Grande Real Santa Eulália Resort Hotel Spa"
RAMIRO = "Cervejaria Ramiro"
VGPL = "Hotel Vila Galé Collection Ponte de Lima Vineyards"
BRAS = "A Brasileira"
FAT = "Frio Atlântico, Lda. (fictício)"

fixadas = []
# Comercial: Confeção bought ~8 months ago; latest order (Última encomenda 2026-09-20) is a consumables contract.
fixadas.append(nova_opp(GR, RT_SUB, "Ganha", date(2026, 2, 12), date(2025, 12, 22), familia="Confecao",
                        linhas=[["LOBA-CF-01", 1], ["LOBA-CF-07", 1], ["LOBA-AT-04", 2]],
                        historia="Substituição do forno combinado do pequeno-almoço e da fritadeira da copa."))
fixadas.append(nova_opp(GR, RT_SUB, "Perdida", date(2026, 5, 6), date(2026, 3, 30), familia="Frio e conservacao",
                        linhas=[["LOBA-FR-05", 1], ["LOBA-FR-04", 1]], motivo="Concorrencia", concorrente=FAT,
                        historia="Câmara frigorífica e abatedor; o concorrente atual ficou com o negócio."))
fixadas.append(nova_opp(GR, RT_CONT, "Ganha", date(2026, 9, 20), date(2026, 8, 28),
                        tipo_contrato="Fornecimento de consumiveis",
                        linhas=[["LOBA-CS-01", 24], ["LOBA-CS-02", 12], ["LOBA-CS-03", 6]],
                        historia="Consumíveis de lavagem e de limpeza dos fornos para a época alta."))
# Role-play: restaurant and take-away kitchen projects lost on price and to a competitor.
for acc_nome, fecho, motivo in [
    ("Restaurante Ramires", date(2026, 3, 10), "Preco"),
    ("Restaurante Fialho", date(2026, 5, 20), "Concorrencia"),
    ("Zé Manel dos Ossos", date(2026, 1, 28), "Preco"),
    ("Cantinho do Avillez Porto", date(2025, 12, 5), "Concorrencia"),
    ("Frangasqueira Nacional", date(2026, 7, 14), "Preco"),
    ("Telepizza Braga", date(2026, 4, 8), "Concorrencia"),
]:
    acc = conta(acc_nome)
    fixadas.append(nova_opp(acc_nome, RT_PROJ, "Perdida", fecho, fecho - timedelta(days=rng.randint(70, 130)),
                            linhas=linhas_projeto(acc), motivo=motivo,
                            concorrente=FAT if motivo == "Concorrencia" else rng.choice(COMPETIDORES),
                            historia=("O cliente achou a proposta cara face ao orçamento." if motivo == "Preco"
                                      else "O concorrente apresentou uma proposta mais barata e com entrega mais rápida.")))
fixadas.append(nova_opp("Restaurante Ramires", RT_PROJ, "Ganha", date(2025, 9, 15), date(2025, 6, 2),
                        linhas=linhas_projeto(conta("Restaurante Ramires")),
                        historia="Remodelação da cozinha antes da época (última encomenda do cliente)."))
fixadas.append(nova_opp("Cantinho do Avillez Porto", RT_PROJ, "Ganha", date(2026, 6, 15), date(2026, 3, 9),
                        linhas=linhas_projeto(conta("Cantinho do Avillez Porto")),
                        historia="Nova linha quente e lavagem, com decisão das operações do grupo."))
# Quotation: the same project was postponed in March and is back now.
fixadas.append(nova_opp(VGPL, RT_PROJ, "Perdida", date(2026, 3, 18), date(2026, 1, 12), motivo="Projeto adiado",
                        linhas=[["LOBA-CF-02", 1], ["LOBA-LV-03", 1]],
                        historia="O grupo adiou a remodelação da cozinha para depois da época alta."))
for o in fixadas:
    o["tarefas"] = tarefas_fechada(o)

# ---- generic closed history ---------------------------------------------------------------------------------------

SO_SUB_CONT = {"Restaurante", "Take-away", "Cafe", "Pastelaria", "Bar", "AL Moradia", "AL Apartamento",
               "Turismo no espaco rural"}
PESOS_RT = {"Hotel": (45, 20, 35), "Pousada": (45, 20, 35), "Hotel rural": (50, 15, 35)}


def escolhe_rt(acc):
    if tipo(acc) in SO_SUB_CONT:
        return rng.choices([RT_SUB, RT_CONT], [55, 45])[0]
    return rng.choices([RT_SUB, RT_PROJ, RT_CONT], PESOS_RT.get(tipo(acc), (50, 20, 30)))[0]


def fechada_generica(acc_nome, ganha, fecho):
    acc = conta(acc_nome)
    rt = escolhe_rt(acc)
    criada = fecho - timedelta(days=ciclo(rt, ganha))
    motivo = None if ganha else rng.choices([m for m, _ in MOTIVOS], [w for _, w in MOTIVOS])[0]
    conc = None
    if motivo in ("Concorrencia", "Preco"):
        conc = acc.get("LOBA_Fornecedor_Atual__c") or rng.choice(COMPETIDORES)
    fase = "Ganha" if ganha else "Perdida"
    if rt == RT_CONT:
        tc, linhas = linhas_contrato(acc)
        return nova_opp(acc_nome, rt, fase, fecho, criada, linhas=linhas, tipo_contrato=tc, motivo=motivo,
                        concorrente=conc, historia="Contrato anual." if ganha else "")
    if rt == RT_PROJ:
        return nova_opp(acc_nome, rt, fase, fecho, criada, linhas=linhas_projeto(acc), motivo=motivo,
                        concorrente=conc)
    familia = rng.choice(familias_substituiveis(acc))
    return nova_opp(acc_nome, rt, fase, fecho, criada, familia=familia,
                    linhas=com_instalacao(acc, linhas_substituicao(acc, familia)), motivo=motivo, concorrente=conc)


ultimo_dia = HOJE - timedelta(days=5)
genericas = []
fixadas_por_conta = {}
for o in fixadas:
    fixadas_por_conta.setdefault(o["conta"], []).append(o)
for nome in CONTAS_ESCOPO:
    if nome == GR:
        continue  # fully pinned
    acc = conta(nome)
    ultima = date.fromisoformat(acc["LOBA_Ultima_Encomenda__c"]) if acc.get("LOBA_Ultima_Encomenda__c") else None
    ja_tem_ultima = any(o["_fecho"] == ultima and o["campos"]["StageName"] == "Ganha"
                        for o in fixadas_por_conta.get(nome, []))
    if acc["Type"] == "Cliente":
        n_ganhas = 1 + (rng.random() < 0.5)
        datas = [ultima] + sorted({entre(INICIO, ultima - timedelta(days=30)) for _ in range(n_ganhas - 1)})
        for d in datas:
            genericas.append(fechada_generica(nome, True, d))
        for _ in range(rng.randint(1, 3)):
            genericas.append(fechada_generica(nome, False, entre(INICIO, ultimo_dia)))
    elif acc["Type"] == "Ex-cliente":
        if ultima and not ja_tem_ultima:
            genericas.append(fechada_generica(nome, True, ultima))
        desde = max(INICIO, (ultima or INICIO) + timedelta(days=20))
        for _ in range(rng.randint(2, 3)):
            o = fechada_generica(nome, False, entre(desde, ultimo_dia))
            genericas.append(o)
    else:
        for _ in range(rng.randint(1, 2)):
            genericas.append(fechada_generica(nome, False, entre(INICIO, ultimo_dia)))

# Hit exactly ALVO_FECHADAS closed deals: trim or add generic lost deals (never touch won ones: they match
# the accounts' Última encomenda).
while len(fixadas) + len(genericas) > ALVO_FECHADAS:
    perdidas = [o for o in genericas if o["campos"]["StageName"] == "Perdida"]
    vitima = rng.choice(perdidas)
    genericas.remove(vitima)
    opps.remove(vitima)
while len(fixadas) + len(genericas) < ALVO_FECHADAS:
    nome = rng.choice([n for n in CONTAS_ESCOPO if n != GR and conta(n)["Type"] != "Ex-cliente"])
    genericas.append(fechada_generica(nome, False, entre(INICIO, ultimo_dia)))
for o in genericas:
    o["tarefas"] = tarefas_fechada(o)

# Passo 7: Vila Galé Ponte de Lima's building has no gas, so its lost replacement offered the induction hob, not the
# gas stove the random pick gave.
GAS, INDUCAO = "LOBA-CF-05", "LOBA-CF-06"
for o in genericas:
    if o["conta"] == VGPL and o["rt"] == RT_SUB and any(c == GAS for c, _ in o["linhas"]):
        o["linhas"] = [[INDUCAO if c == GAS else c, q] for c, q in o["linhas"]]
        o["_valor"] = valor(o["linhas"])
        antigo = nome_produto(GAS).split(",")[0]
        texto = o["campos"].get("LOBA_Equipamento_Substituir__c", "")
        if texto.startswith(antigo):
            o["campos"]["LOBA_Equipamento_Substituir__c"] = nome_produto(INDUCAO).split(",")[0] + texto[len(antigo):]

# ---------------------------------------------------------------- open pipeline (30) with designed risk
# Risk weights from the roadmap (Fase 2.1): no activity >= 21 d 35 (>= 14 d 17.5), last 2 emails unopened 25,
# close date passed 20, no Decisor 10. "Fase parada" (20) is left out: stage history can't be backdated.


def score(ultima, emails, atrasada, sem_decisor):
    s = 35 if ultima >= 21 else 17.5 if ultima >= 14 else 0
    s += 25 if emails else 0
    s += 20 if atrasada else 0
    s += 10 if sem_decisor else 0
    return s


def nivel(s):
    return "Alto" if s >= 60 else "Médio" if s >= 30 else "Baixo"


def aberta(acc_nome, rt, fase, criada_ha, fecho_em, ultima, emails=False, sem_decisor=False, linhas=None,
           familia=None, tipo_contrato=None, montante=None, extra=None, historia="", heroi=None, eventos=None,
           extra_tarefas=(), papeis=None):
    """An open deal whose risk signals are set on purpose (days since last activity, emails, close date, roles)."""
    acc = conta(acc_nome)
    criada = HOJE - timedelta(days=criada_ha)
    fecho = HOJE + timedelta(days=fecho_em)
    if linhas is None and fase in ("Proposta", "Negociação", "Renovação"):
        if rt == RT_CONT:
            tipo_contrato, linhas = linhas_contrato(acc)
        elif rt == RT_PROJ:
            linhas = linhas_projeto(acc)
        else:
            familia = familia or rng.choice(familias_substituiveis(acc))
            linhas = com_instalacao(acc, linhas_substituicao(acc, familia))
    if rt == RT_SUB and not familia:
        familia = rng.choice(familias_substituiveis(acc))
    if rt == RT_CONT and not tipo_contrato:
        tipo_contrato = "Assistencia tecnica"
    if rt == RT_PROJ and not linhas:
        montante = montante or max(15000, int(round(capacidade(acc) * 220 / 1000) * 1000))
    if rt == RT_SUB and not linhas:
        montante = montante or rng.choice([3000, 5000, 8000, 12000])
    s = score(ultima, emails, fecho_em < 0, sem_decisor)
    o = nova_opp(acc_nome, rt, fase, fecho, criada, linhas=linhas, familia=familia, tipo_contrato=tipo_contrato,
                 concorrente=acc.get("LOBA_Fornecedor_Atual__c"), extra=extra, historia=historia, heroi=heroi,
                 risco={"score": s, "nivel": nivel(s), "ultima": ultima, "emails": emails,
                        "atrasada": fecho_em < 0, "sem_decisor": sem_decisor},
                 papeis=[] if sem_decisor else papeis, montante=montante, eventos=eventos)
    o["tarefas"] = tarefas_aberta(o, ultima, emails, extra_tarefas)
    return o


def reuniao_padrao(acc_nome, o, dias_atras, assunto, resumo):
    acc = conta(acc_nome)
    dia = max(o["_criada"] + timedelta(days=1), HOJE - timedelta(days=dias_atras))
    return reuniao(DEC[acc_nome], dia, 15, assunto, resumo, acc.get("BillingCity"))


# ---- the four showcase records -----------------------------------------------------------------------------------

LINHAS_COMERCIAL = [["LOBA-CF-02", 1], ["LOBA-CF-01", 1], ["LOBA-CF-06", 2], ["LOBA-AT-04", 4], ["LOBA-AT-03", 1]]
assert valor(LINHAS_COMERCIAL) == 45000, valor(LINHAS_COMERCIAL)
heroi_comercial = aberta(
    GR, RT_SUB, "Proposta", criada_ha=66, fecho_em=36, ultima=23, emails=True, familia="Confecao",
    linhas=LINHAS_COMERCIAL, heroi="Comercial",
    extra={"LOBA_Equipamento_Substituir__c": "Fornos combinados e fogões da linha quente, de 2014"},
    historia=("Renovação da linha quente: forno combinado de 10 GN para banquetes, forno de 6 GN para o "
              "restaurante, duas placas de indução e contrato de assistência Premium. Proposta enviada por email a "
              f"{por_extenso(ha(37))} e seguimento a {por_extenso(ha(23))}; o Diretor de F&B não abriu nenhum dos dois."),
    eventos=[reuniao(DEC[GR], ha(51), 11, "Reunião: visita à cozinha principal",
                     "Visita com o Diretor de F&B e a Chef executiva. Os fornos combinados e os fogões de 2014 avariam "
                     "com frequência em época alta. Querem substituir antes do Natal e passar os fogões a indução. O "
                     "Diretor de F&B prefere que lhe liguem em vez de enviar emails.", "Albufeira")],
)
heroi_roleplay = aberta(
    RAMIRO, RT_PROJ, "Negociação", criada_ha=117, fecho_em=46, ultima=6, heroi="Role-play",
    linhas=[["LOBA-CF-03", 2], ["LOBA-FR-05", 1], ["LOBA-FR-04", 1], ["LOBA-LV-03", 1], ["LOBA-AT-04", 5]],
    extra={"LOBA_Data_Abertura__c": "2027-01-15", "LOBA_Energia__c": "Gas", "LOBA_Refeicoes_Dia_Previstas__c": 600,
           "LOBA_Tipo_Servico__c": "A la carte", "LOBA_Potencia_Disponivel_kW__c": 40, "LOBA_Area_Cozinha_m2__c": 70,
           "LOBA_Orcamento_Indicado__c": 60000},
    historia=("Remodelação da cozinha durante o fecho de janeiro. Em negociação: o cliente diz que a Frio Atlântico "
              "propôs o mesmo equipamento cerca de 10 % mais barato e com entrega em 3 semanas."),
    eventos=[reuniao(DEC[RAMIRO], ha(15), 16, "Reunião: negociação da proposta",
                     "Reunião com o Chef e a responsável de compras. Gostam dos fornos a gás e da câmara modular, mas "
                     "a Frio Atlântico (concorrente atual) ofereceu cerca de 10 % menos e entrega em 3 semanas. Pedem "
                     "revisão de preço ou mais garantia. Decisão até ao fim de novembro.", "Lisboa")],
)
RFP_VGPL = (
    "Caderno de encargos: remodelação da cozinha do restaurante e da zona de pequenos-almoços.\n"
    "Reabertura prevista: 1 de março de 2027.\n\n"
    "1. Forno combinado elétrico de 10 GN 1/1 para banquetes e eventos (até 250 refeições por dia em época alta).\n"
    "2. Placa de indução de 4 zonas para a linha quente do serviço à la carte.\n"
    "3. Abatedor de temperatura para produção antecipada, com registo HACCP.\n"
    "4. Máquina de lavar louça de capota para cerca de 200 refeições por dia.\n"
    "5. Contrato de assistência técnica com resposta em 24 horas e 2 visitas preventivas por ano.\n"
    "6. Sistema de extração e tratamento de fumos (hotte de 3 m com filtros e motor), incluindo instalação.\n\n"
    "Condições: potência elétrica disponível de 60 kW, sem gás canalizado; entrega e instalação até 31 de janeiro "
    "de 2027; proposta em EUR sem IVA, com prazo de entrega por equipamento. Decisão das compras centrais do grupo "
    "até 30 de novembro de 2026."
)
heroi_quotation = aberta(
    VGPL, RT_PROJ, "Levantamento técnico", criada_ha=30, fecho_em=61, ultima=5, heroi="Quotation",
    linhas=[], montante=75000,
    extra={"LOBA_Data_Abertura__c": "2027-03-01", "LOBA_Energia__c": "Eletrica", "LOBA_Refeicoes_Dia_Previstas__c": 220,
           "LOBA_Tipo_Servico__c": "Pequeno-almoco buffet;A la carte;Banquetes e eventos",
           "LOBA_Potencia_Disponivel_kW__c": 60, "LOBA_Area_Cozinha_m2__c": 48, "LOBA_Orcamento_Indicado__c": 75000,
           "LOBA_RFP_Texto__c": RFP_VGPL},
    historia=("O projeto adiado em março volta agora: remodelação da cozinha para a reabertura de março de 2027. "
              f"RFP recebido a {por_extenso(ha(5))}; falta a proposta."),
    papeis=[[DEC[VGPL], "Decisor", True], [SEG[VGPL], "Influenciador tecnico", False], [VG_COMPRAS, "Compras", False]],
    eventos=[
        reuniao(DEC[VGPL], ha(21), 10, "Reunião: levantamento de necessidades",
                "Reunião com a Diretora de F&B e o Chef de cozinha. O hotel reabre a 1 de março de 2027 depois de "
                "remodelar a cozinha do restaurante; em época alta servem até 220 refeições por dia, com casamentos "
                "ao fim de semana. Querem uma cozinha só elétrica (indução e forno combinado) e produzir com "
                "antecedência para os eventos, por isso pedem um abatedor. A lavagem atual não aguenta os eventos. "
                "Orçamento indicado: cerca de 75 000 € sem IVA. A decisão é das compras centrais do grupo Vila Galé, "
                "até ao fim de novembro.", "Ponte de Lima"),
        reuniao(SEG[VGPL], ha(7), 15, "Reunião: visita técnica à cozinha",
                "Visita técnica com o Chef. Cozinha com 48 m² e 60 kW de potência elétrica disponível; o edifício não "
                "tem gás canalizado. A hotte atual tem 15 anos e tem de ser substituída: o cliente incluiu-a no RFP. "
                "Há espaço para uma máquina de capota na zona de lavagem. O Chef quer o forno combinado e a indução "
                "a funcionar antes da formação da equipa, em fevereiro.", "Ponte de Lima"),
    ],
    extra_tarefas=[tarefa(DEC[VGPL], ha(5), "Call", "Chamada: confirmar a receção do RFP",
                          desc="A Diretora de F&B enviou o RFP por email e pediu proposta até "
                               f"{por_extenso(PRAZO_PROPOSTA_VGPL)}.")],
)
heroi_controlo = aberta(
    BRAS, RT_SUB, "Proposta", criada_ha=17, fecho_em=21, ultima=3, familia="Cafetaria e bar", heroi="Controlo",
    linhas=[["LOBA-CB-02", 1], ["LOBA-CB-03", 1]],
    historia="Troca da máquina de café de 3 grupos e do moinho antes do Natal. Cliente envolvido e a responder.",
)
AT = "Assistencia tecnica"
# Contrato showcase (Fábio, 2026-11-16): the first of «quais são as opps mais urgentes?» (the agent sorts them by close
# date and this one's passed first), ready for the Quotation Manager: decision-maker, a meeting, the RFP, no proposal.
MERCURE = "Hotel Mercure Porto Gaia"
FIM_CONTRATO_MERCURE = HOJE + timedelta(days=29)  # 15 December on 2026-11-16
# One need, the contract: the kitchen's equipment is what it covers, not something to buy (the Quotation Manager reads
# every numbered RFP line as a need).
RFP_MERCURE = (
    "Pedido de proposta: contrato de assistência técnica para a cozinha do hotel.\n"
    f"O contrato atual com a Lusoequip acaba a {por_extenso(FIM_CONTRATO_MERCURE)} e não o vamos renovar: em agosto "
    "esperámos 3 dias por um técnico com o forno combinado parado.\n\n"
    "1. Contrato de assistência técnica de 2 anos para o equipamento que já temos na cozinha (fornos combinados, "
    "linha quente, frio, lavagem e gelo), com intervenção em avaria até 24 horas, também ao fim de semana, duas "
    "visitas preventivas por ano e mão de obra e deslocações incluídas.\n\n"
    f"Início a {por_extenso(FIM_CONTRATO_MERCURE + timedelta(days=1))}. Não queremos comprar equipamento. Proposta em "
    "EUR sem IVA."
)
heroi_contrato = aberta(
    MERCURE, RT_CONT, "Renovação", criada_ha=106, fecho_em=-15, ultima=2, heroi="Contrato",
    tipo_contrato=AT, linhas=[], montante=1650,
    extra={"LOBA_Fim_Contrato_Atual__c": str(FIM_CONTRATO_MERCURE), "LOBA_RFP_Texto__c": RFP_MERCURE},
    historia=(f"Recuperar o contrato de assistência que está com a Lusoequip e acaba a "
              f"{por_extenso(FIM_CONTRATO_MERCURE)}. Pedido de proposta recebido a {por_extenso(ha(2))}; falta a "
              "proposta."),
    papeis=[[DEC[MERCURE], "Decisor", True], [SEG[MERCURE], "Influenciador tecnico", False]],
    eventos=[reuniao(DEC[MERCURE], ha(12), 11, "Reunião: levantamento de necessidades",
                     "Reunião com a Diretora de F&B e a Chef executiva. O contrato de assistência com a Lusoequip "
                     f"acaba a {por_extenso(FIM_CONTRATO_MERCURE)} e não o querem renovar: em agosto o forno combinado "
                     "esteve 3 dias parado à espera do técnico, em plena época alta. Querem intervenção em avaria até "
                     "24 horas, também ao fim de semana, e duas visitas preventivas por ano, com mão de obra e "
                     "deslocações incluídas. Contrato de 2 anos. Ficaram de enviar o pedido de proposta por escrito.",
                     conta(MERCURE).get("BillingCity"))],
    extra_tarefas=[tarefa(DEC[MERCURE], ha(2), "Call", "Chamada: confirmar o pedido de proposta",
                          desc="A Diretora de F&B enviou o pedido de proposta por email e quer a proposta antes de "
                               f"{por_extenso(FIM_CONTRATO_MERCURE)}, para não ficar sem assistência.")],
)
# ---- the rest of the pipeline: 4 high, 8 medium, 13 low ----------------------------------------------------------
reu = reuniao_padrao
o = aberta("Lx Boutique Hotel", RT_SUB, "Proposta", 75, -8, 28, emails=True, familia="Frio e conservacao")
aberta("Pousada de Viseu", RT_PROJ, "Proposta", 140, 20, 24, emails=True,
       historia="Cozinha nova para o restaurante da pousada; proposta enviada, sem resposta.")
aberta("Telepizza Braga", RT_SUB, "Qualificação", 50, -5, 30, sem_decisor=True, familia="Confecao",
       historia="Substituir os fornos da loja; a decisão pode passar pelas compras centrais da Telepizza.")
aberta("Hotel Vila Galé Santa Cruz", RT_PROJ, "Levantamento técnico", 60, -3, 16, emails=True, linhas=[],
       historia="Remodelação da cozinha de banquetes; frete para a Madeira incluído.")
aberta("Pousada Mosteiro de Guimarães", RT_CONT, "Renovação", 56, 41, 25,
       tipo_contrato=AT, linhas=[["LOBA-AT-02", 1]], extra={"LOBA_Fim_Contrato_Atual__c": "2026-11-30"},
       historia="Renovação do contrato de assistência que acaba a 30 de novembro.")
aberta("Restaurante Fialho", RT_PROJ, "Qualificação", 40, 75, 9, emails=True, sem_decisor=True, linhas=[],
       historia="Interesse numa cozinha nova depois de ter perdido o projeto em maio para a concorrência.")
aberta("Casas da Lapa", RT_SUB, "Proposta", 48, -6, 15, familia="Frio e conservacao")
aberta("TOPO Martim Moniz", RT_CONT, "Renovação", 70, 30, 22, sem_decisor=True,
       extra={"LOBA_Fim_Contrato_Atual__c": "2027-05-31"})
aberta("Pastéis de Belém", RT_SUB, "Proposta", 45, -10, 4, emails=True, familia="Frio e conservacao",
       historia="Vitrines refrigeradas para a sala nova.")
aberta("Hotel Rural da Barrosinha", RT_PROJ, "Proposta", 95, 25, 17, emails=True)
aberta("Aldeia da Pedralva", RT_CONT, "Renovação", 35, -4, 6, sem_decisor=True,
       extra={"LOBA_Fim_Contrato_Atual__c": "2027-04-30"})
aberta("Confeitaria Nacional", RT_SUB, "Qualificação", 60, 30, 25, familia="Confecao")
aberta("Pousada Convento de Tavira", RT_SUB, "Proposta", 30, 35, 5, familia="Lavagem")
aberta("Cantinho do Avillez Porto", RT_CONT, "Negociação", 40, 45, 2, tipo_contrato=AT,
       linhas=[["LOBA-AT-03", 1]], extra={"LOBA_Fim_Contrato_Atual__c": "2027-02-28"},
       historia="Passar o contrato de assistência do restaurante para o nível Premium.")
aberta("Fábrica Coffee Roasters - Rua das Flores", RT_SUB, "Qualificação", 25, 40, 15, familia="Cafetaria e bar")
aberta("A Padaria Portuguesa - Sá da Bandeira", RT_SUB, "Proposta", 28, 30, 7, familia="Confecao")
aberta("Liiiving in Porto | Bonjardim1079 SB", RT_CONT, "Renovação", 20, 25, 8, sem_decisor=True)
aberta("Quinta da Barra By Algartur", RT_SUB, "Qualificação", 12, 50, 4, familia="Confecao")
aberta("Pousada de São Bartolomeu", RT_PROJ, "Qualificação", 70, -12, 9, linhas=[])
aberta("Pousada do Castelo de Alvito", RT_SUB, "Proposta", 22, 28, 6, familia="Frio e conservacao")
aberta("Zé Manel dos Ossos", RT_SUB, "Proposta", 38, 20, 16, familia="Confecao")
aberta("Frangasqueira Nacional", RT_PROJ, "Levantamento técnico", 33, 60, 10, linhas=[])
aberta("Restaurante Ramires", RT_SUB, "Qualificação", 21, 40, 3, sem_decisor=True, familia="Lavagem",
       historia="Ex-cliente: voltar a falar depois de perder o projeto de março por preço.")
aberta("Café Arcada", RT_SUB, "Qualificação", 18, 45, 5, familia="Cafetaria e bar")
aberta("Casas do Pastor", RT_SUB, "Proposta", 36, 30, 10, emails=True, familia="Confecao")

# A meeting with a short summary on most open deals past the first stage (the Quotation hero has its own two).
RESUMOS = [
    "Visita à cozinha com o decisor. Equipamento atual com mais de 10 anos e avarias em época alta. Pedem proposta "
    "com prazo de entrega e assistência incluída.",
    "Reunião de apresentação da proposta. O cliente compara com o concorrente atual e pergunta pelo consumo de "
    "energia. Ficou de responder depois de falar com a gerência.",
    "Levantamento técnico: medidas da cozinha, potência elétrica disponível e ligação de gás confirmadas. Falta "
    "fechar o orçamento com a administração.",
]
for o in opps:
    r = o["risco"]
    if (r and not o["heroi"] and not o["eventos"]
            and o["campos"]["StageName"] in ("Levantamento técnico", "Proposta", "Negociação")):
        dias = r["ultima"] + rng.randint(3, 12)
        o["eventos"] = [reu(o["conta"], o, dias, "Reunião: visita e levantamento", rng.choice(RESUMOS))]

# ---- proposals: the Salesforce way, a Quote with the deal's lines, synced to the deal ------------------------------
# Every deal that reached the proposal has one, dated at its "Email: envio da proposta": Presented while open,
# Accepted when won, Denied when lost. The Quotation hero (Levantamento técnico, no lines) has none on purpose: the
# Quotation Manager creates it in the demo.
FASES_PROPOSTA = ("Proposta", "Negociação", "Renovação", "Ganha", "Perdida")
ESTADO_PROPOSTA = {"Ganha": "Accepted", "Perdida": "Denied"}
VALIDADE_PROPOSTA = 30
ENVIO = "Email: envio da proposta"
PROPOSTA_FIXA = {RAMIRO: ha(35)}  # before the negotiation meeting 15 days ago


def envio_da_proposta(o):
    """The deal's proposal email; open deals that lack it get one, opened, before their later activity."""
    for t in o["tarefas"]:
        if t["campos"]["Subject"] == ENVIO:
            return t
    c = o["_criada"]
    seguintes = sorted(date.fromisoformat(t["campos"]["ActivityDate"]) for t in o["tarefas"]
                       if date.fromisoformat(t["campos"]["ActivityDate"]) > c + timedelta(days=1))
    limite = (seguintes[0] if seguintes else HOJE) - timedelta(days=1)
    dia = PROPOSTA_FIXA.get(o["conta"]) or entre(c + timedelta(days=2), limite)
    t = tarefa(DEC[o["conta"]], dia, "Email", ENVIO, aberto=True)
    t["campos"]["CreatedDate"] = dt(dia, 9, 0)
    o["tarefas"].append(t)
    return t


FORMATO = "%Y-%m-%d %H:%M:%S"


def proposta_de(o):
    """The deal's quote: Presented while open, Accepted when won, Denied (with the deal's reason and the client's
    words) when lost, both with the answer date; above the approval limit it was approved before Passo 7."""
    envio = envio_da_proposta(o)
    enviada = datetime.strptime(envio["campos"]["CreatedDate"], FORMATO)
    acc = conta(o["conta"])
    estado = ESTADO_PROPOSTA.get(o["campos"]["StageName"], "Presented")
    campos = {
        "Name": f"Proposta · {o['campos']['Name']}"[:255],
        "Status": estado,
        "ExpirationDate": str(enviada.date() + timedelta(days=VALIDADE_PROPOSTA)),
        "CreatedDate": (enviada - timedelta(hours=1)).strftime(FORMATO),
        "LOBA_Validada__c": True,
        "LOBA_Validada_Em__c": (enviada - timedelta(minutes=30)).strftime(FORMATO),
        "BillingName": o["conta"],
        "BillingStreet": acc.get("BillingStreet"),
        "BillingPostalCode": acc.get("BillingPostalCode"),
        "BillingCity": acc.get("BillingCity"),
        "BillingCountry": acc.get("BillingCountry"),
        "Description": f"{MARCA}. Proposta simulada com os produtos e preços da oportunidade, valores sem IVA, "
                       f"validade de {VALIDADE_PROPOSTA} dias; validada pelo comercial antes do envio.",
    }
    if estado != "Presented":
        campos["LOBA_Data_Resposta__c"] = str(o["_fecho"])
    if estado == "Denied":
        motivo = o["campos"]["LOBA_Motivo_Perda__c"]
        campos["LOBA_Motivo_Recusa__c"] = motivo
        campos["LOBA_Palavras_Cliente__c"] = PALAVRAS_RECUSA[motivo]
    aprovada(campos, o["_valor"])
    o["proposta"] = {"contacto": DEC[o["conta"]], "campos": {k: v for k, v in campos.items() if v is not None}}


def aprovada(campos, total):
    """A quote above the approval limit was approved before the approval process existed: say so."""
    if total > LIMITE_APROVACAO:
        campos["LOBA_Aprovada__c"] = True
        campos["Description"] += " " + NOTA_APROVACAO


for o in opps:
    if o["campos"]["StageName"] in FASES_PROPOSTA and o["linhas"] and o["conta"] in DEC:
        proposta_de(o)

# Passo 7: six lost deals first had a version 8 % dearer, replaced by the one the client refused. A replaced
# version stays Presented with LOBA_Substituida__c, out of the counts and the acceptance rates. Price refusals first.
FATOR_VERSAO = 1.08
N_VERSOES = 6
perdidas = sorted((o for o in opps if o.get("proposta") and o["campos"]["StageName"] == "Perdida"),
                  key=lambda o: (o["campos"]["LOBA_Motivo_Perda__c"] != "Preco", o["_fecho"], o["campos"]["Name"]))
for o in perdidas[:N_VERSOES]:
    final = o["proposta"]["campos"]
    enviada = datetime.strptime(final["CreatedDate"], FORMATO)
    primeira = max(enviada - timedelta(days=10), datetime.combine(o["_criada"] + timedelta(days=1), time(10)))
    campos = {k: v for k, v in final.items()
              if k not in ("LOBA_Motivo_Recusa__c", "LOBA_Palavras_Cliente__c", "LOBA_Data_Resposta__c",
                           "LOBA_Aprovada__c")}
    campos.update({
        "Name": f"Proposta v1 · {o['campos']['Name']}"[:255],
        "Status": "Presented",
        "LOBA_Substituida__c": True,
        "CreatedDate": primeira.strftime(FORMATO),
        "LOBA_Validada_Em__c": (primeira - timedelta(minutes=30)).strftime(FORMATO),
        "ExpirationDate": str(primeira.date() + timedelta(days=VALIDADE_PROPOSTA)),
        "Description": f"{MARCA}. Primeira versão da proposta, {round((FATOR_VERSAO - 1) * 100)} % mais cara, "
                       "substituída pela versão seguinte; valores sem IVA.",
    })
    aprovada(campos, o["_valor"] * FATOR_VERSAO)
    o["versao"] = {"fator": FATOR_VERSAO, "campos": campos}

# ---- old wins (Passo 7): three clients first bought more than 3 years ago, so the loyalty discount has its cases.
# Built after every other random draw, so the rest of the history stays as it was.
ANTIGAS = [
    (GR, date(2021, 6, 15), "Confecao", [["LOBA-CF-01", 1], ["LOBA-AT-04", 1]],
     "Primeira compra: forno combinado de 6 GN para a cozinha do pequeno-almoço."),
    (BRAS, date(2022, 3, 15), "Cafetaria e bar", [["LOBA-CB-01", 1], ["LOBA-AT-04", 1]],
     "Primeira compra: máquina de café de 2 grupos para a sala."),
    ("Pousada Convento de Tavira", date(2023, 4, 14), "Lavagem", [["LOBA-LV-03", 1], ["LOBA-AT-04", 1]],
     "Primeira compra: máquina de lavar louça de capota para a cozinha."),
]
antigas = []
for acc_nome, fecho, familia, linhas, historia in ANTIGAS:
    o = nova_opp(acc_nome, RT_SUB, "Ganha", fecho, fecho - timedelta(days=35), familia=familia, linhas=linhas,
                 historia=historia)
    o["tarefas"] = tarefas_fechada(o)
    proposta_de(o)
    antigas.append(o)

# ---- storage (Fábio, 2026-10-29): only two weeks of tasks and meetings. Open deals also keep their latest
# activity and their ignored emails (the risk engine and the alerts measure them); the showcases keep their story.
JANELA = HOJE - timedelta(days=14)


def dia_de(a):
    return date.fromisoformat(a["campos"].get("ActivityDate") or a["campos"]["ActivityDateTime"][:10])


for o in opps:
    if o["heroi"]:
        continue
    ultima_atividade = max(o["tarefas"] + o["eventos"], key=dia_de, default=None)
    aberta_ = o["risco"] is not None
    o["tarefas"] = [t for t in o["tarefas"] if dia_de(t) >= JANELA or (aberta_ and (t is ultima_atividade
                    or t["campos"].get("LOBA_Email_Aberto__c") is False))]
    o["eventos"] = [e for e in o["eventos"] if dia_de(e) >= JANELA or (aberta_ and e is ultima_atividade)]

# ---------------------------------------------------------------- outputs

fechadas = [o for o in opps if o["risco"] is None]
abertas = [o for o in opps if o["risco"] is not None]
assert len(fechadas) == ALVO_FECHADAS + len(ANTIGAS), len(fechadas)
assert len(abertas) == 30, len(abertas)
for o in opps:
    assert o["_criada"] <= o["_fecho"] or o["risco"], o["campos"]["Name"]
    assert o["_criada"] < HOJE, o["campos"]["Name"]
    for t in o["tarefas"]:
        assert date.fromisoformat(t["campos"]["ActivityDate"]) < HOJE, (o["campos"]["Name"], t)
    st = o["campos"]["StageName"]
    if st == "Perdida":
        assert o["campos"].get("LOBA_Motivo_Perda__c")
    if o["rt"] == RT_CONT:
        assert o["campos"].get("LOBA_Tipo_Contrato__c")
    if st in ("Proposta", "Negociação", "Ganha") and o["rt"] in (RT_SUB, RT_PROJ):
        assert o["campos"].get("LOBA_Orcamento_Indicado__c"), o["campos"]["Name"]
    if st in FASES_PROPOSTA and o["linhas"] and o["conta"] in DEC:
        assert o.get("proposta"), ("sem proposta", o["campos"]["Name"])
        assert sum(t["campos"]["Subject"] == ENVIO for t in o["tarefas"]) <= 1, o["campos"]["Name"]


def publico(o):
    return {k: v for k, v in o.items() if not k.startswith("_")}


OUT.mkdir(parents=True, exist_ok=True)
(OUT / "historico.json").write_text(
    json.dumps({"contactos": contactos, "oportunidades": [publico(o) for o in opps]}, ensure_ascii=False, indent=2)
    + "\n", encoding="utf-8")

# ---- Apex loaders: JSON data + one generic loader per chunk -------------------------------------------------------

CABECALHO = "// Generated by scripts/passo3/build_historico.py; do not edit by hand.\n"
SET_ALL = """void setAll(SObject s, Map<String, Object> f) {
    Map<String, Schema.SObjectField> fm = s.getSObjectType().getDescribe().fields.getMap();
    for (String k : f.keySet()) {
        Object v = f.get(k);
        Schema.DisplayType t = fm.get(k).getDescribe().getType();
        if (t == Schema.DisplayType.DATE) { v = Date.valueOf((String) v); }
        else if (t == Schema.DisplayType.DATETIME) { v = Datetime.valueOf((String) v); }
        else if (t == Schema.DisplayType.CURRENCY || t == Schema.DisplayType.DOUBLE || t == Schema.DisplayType.PERCENT) { v = Decimal.valueOf(String.valueOf(v)); }
        else if (t == Schema.DisplayType.INTEGER) { v = Integer.valueOf(v); }
        s.put(k, v);
    }
}
"""
LOADER_CONTACTOS = SET_ALL + """List<Object> rows = (List<Object>) JSON.deserializeUntyped(dados);
Set<String> nomes = new Set<String>();
for (Object x : rows) { nomes.add((String) ((Map<String, Object>) x).get('conta')); }
Map<String, Id> contas = new Map<String, Id>();
for (Account a : [SELECT Id, Name FROM Account WHERE Name IN :nomes]) { contas.put(a.Name, a.Id); }
List<Contact> cs = new List<Contact>();
for (Object x : rows) {
    Map<String, Object> m = (Map<String, Object>) x;
    Contact c = new Contact(AccountId = contas.get((String) m.get('conta')), Description = __DESC__);
    if (c.AccountId == null) { throw new IllegalArgumentException('Conta em falta: ' + m.get('conta')); }
    setAll(c, (Map<String, Object>) m.get('campos'));
    cs.add(c);
}
insert cs;
System.debug(LoggingLevel.ERROR, 'RESULT inserted ' + cs.size() + ' contactos');
"""
LOADER_OPPS = SET_ALL + """List<Object> rows = (List<Object>) JSON.deserializeUntyped(dados);
Id rep = [SELECT Id FROM User WHERE Username = '__REP__'].Id;
Map<String, Id> rt = new Map<String, Id>();
for (RecordType r : [SELECT Id, DeveloperName FROM RecordType WHERE SobjectType = 'Opportunity' AND DeveloperName LIKE 'LOBA%']) { rt.put(r.DeveloperName, r.Id); }
Id pb = [SELECT Id FROM Pricebook2 WHERE Name = 'LOBA Tabela 2026' LIMIT 1].Id;
Map<String, PricebookEntry> pbe = new Map<String, PricebookEntry>();
for (PricebookEntry e : [SELECT Id, UnitPrice, Product2Id, Product2.ProductCode FROM PricebookEntry WHERE Pricebook2Id = :pb]) { pbe.put(e.Product2.ProductCode, e); }
Set<String> nomes = new Set<String>();
for (Object x : rows) { nomes.add((String) ((Map<String, Object>) x).get('conta')); }
Map<String, Id> contas = new Map<String, Id>();
for (Account a : [SELECT Id, Name FROM Account WHERE Name IN :nomes]) { contas.put(a.Name, a.Id); }
Map<String, Id> pessoas = new Map<String, Id>();
for (Contact c : [SELECT Id, Email FROM Contact WHERE Email LIKE '%@exemplo.invalid']) { pessoas.put(c.Email, c.Id); }
List<Opportunity> os = new List<Opportunity>();
for (Object x : rows) {
    Map<String, Object> m = (Map<String, Object>) x;
    Opportunity o = new Opportunity(AccountId = contas.get((String) m.get('conta')), RecordTypeId = rt.get((String) m.get('rt')), Pricebook2Id = pb, OwnerId = rep);
    if (o.AccountId == null) { throw new IllegalArgumentException('Conta em falta: ' + m.get('conta')); }
    setAll(o, (Map<String, Object>) m.get('campos'));
    os.add(o);
}
insert os;
List<OpportunityLineItem> li = new List<OpportunityLineItem>();
List<OpportunityContactRole> pa = new List<OpportunityContactRole>();
List<Task> ts = new List<Task>();
List<Event> ev = new List<Event>();
for (Integer i = 0; i < rows.size(); i++) {
    Map<String, Object> m = (Map<String, Object>) rows[i];
    Id oid = os[i].Id;
    for (Object y : (List<Object>) m.get('linhas')) {
        List<Object> l = (List<Object>) y;
        PricebookEntry e = pbe.get((String) l[0]);
        li.add(new OpportunityLineItem(OpportunityId = oid, PricebookEntryId = e.Id, Product2Id = e.Product2Id, Quantity = Decimal.valueOf(String.valueOf(l[1])), UnitPrice = e.UnitPrice));
    }
    for (Object y : (List<Object>) m.get('papeis')) {
        List<Object> p = (List<Object>) y;
        pa.add(new OpportunityContactRole(OpportunityId = oid, ContactId = pessoas.get((String) p[0]), Role = (String) p[1], IsPrimary = (Boolean) p[2]));
    }
    for (Object y : (List<Object>) m.get('tarefas')) {
        Map<String, Object> t = (Map<String, Object>) y;
        Task k = new Task(WhatId = oid, WhoId = pessoas.get((String) t.get('quem')), OwnerId = rep);
        setAll(k, (Map<String, Object>) t.get('campos'));
        ts.add(k);
    }
    for (Object y : (List<Object>) m.get('eventos')) {
        Map<String, Object> t = (Map<String, Object>) y;
        Event k = new Event(WhatId = oid, WhoId = pessoas.get((String) t.get('quem')), OwnerId = rep);
        setAll(k, (Map<String, Object>) t.get('campos'));
        ev.add(k);
    }
}
insert li;
insert pa;
insert ts;
insert ev;
// Proposals: a Quote with the deal's own lines, synced to the deal (Salesforce quote sync).
List<Quote> qs = new List<Quote>();
for (Integer i = 0; i < rows.size(); i++) {
    Map<String, Object> p = (Map<String, Object>) ((Map<String, Object>) rows[i]).get('proposta');
    if (p == null) { continue; }
    Quote q = new Quote(OpportunityId = os[i].Id, Pricebook2Id = pb, ContactId = pessoas.get((String) p.get('contacto')), Email = (String) p.get('contacto'), LOBA_Validada_Por__c = rep, OwnerId = rep);
    setAll(q, (Map<String, Object>) p.get('campos'));
    qs.add(q);
}
insert qs;
Map<Id, Id> quoteByOpp = new Map<Id, Id>();
for (Quote q : qs) { quoteByOpp.put(q.OpportunityId, q.Id); }
List<QuoteLineItem> ql = new List<QuoteLineItem>();
for (OpportunityLineItem l : li) {
    if (quoteByOpp.containsKey(l.OpportunityId)) {
        ql.add(new QuoteLineItem(QuoteId = quoteByOpp.get(l.OpportunityId), PricebookEntryId = l.PricebookEntryId, Product2Id = l.Product2Id, Quantity = l.Quantity, UnitPrice = l.UnitPrice));
    }
}
insert ql;
// First versions (Passo 7): replaced by the proposal above, their lines dearer by the version's factor, not synced.
List<Quote> vs = new List<Quote>();
Map<Id, Decimal> fatorByOpp = new Map<Id, Decimal>();
for (Integer i = 0; i < rows.size(); i++) {
    Map<String, Object> m = (Map<String, Object>) rows[i];
    Map<String, Object> v = (Map<String, Object>) m.get('versao');
    if (v == null) { continue; }
    Map<String, Object> p = (Map<String, Object>) m.get('proposta');
    Quote q = new Quote(OpportunityId = os[i].Id, Pricebook2Id = pb, ContactId = pessoas.get((String) p.get('contacto')), Email = (String) p.get('contacto'), LOBA_Validada_Por__c = rep, OwnerId = rep);
    setAll(q, (Map<String, Object>) v.get('campos'));
    vs.add(q);
    fatorByOpp.put(os[i].Id, Decimal.valueOf(String.valueOf(v.get('fator'))));
}
insert vs;
List<QuoteLineItem> vl = new List<QuoteLineItem>();
for (Quote q : vs) {
    for (OpportunityLineItem l : li) {
        if (l.OpportunityId == q.OpportunityId) {
            vl.add(new QuoteLineItem(QuoteId = q.Id, PricebookEntryId = l.PricebookEntryId, Product2Id = l.Product2Id, Quantity = l.Quantity, UnitPrice = (l.UnitPrice * fatorByOpp.get(q.OpportunityId)).setScale(2)));
        }
    }
}
insert vl;
List<Opportunity> sync = new List<Opportunity>();
for (Id oid : quoteByOpp.keySet()) { sync.add(new Opportunity(Id = oid, SyncedQuoteId = quoteByOpp.get(oid))); }
update sync;
System.debug(LoggingLevel.ERROR, 'RESULT inserted ' + os.size() + ' oportunidades, ' + li.size() + ' linhas, ' + pa.size() + ' papeis, ' + ts.size() + ' tarefas, ' + ev.size() + ' reunioes, ' + qs.size() + ' propostas, ' + vs.size() + ' versoes');
""".replace("__REP__", REP)
LIMPAR = CABECALHO + f"""// Deletes the Passo 3 history: the emails with the fictional contacts, the opportunities flagged '{MARCA}'
// (their lines, roles, tasks and meetings go with them) and the fictional contacts (@{EMAIL_DOMINIO}). Accounts,
// products and price books stay.
List<Opportunity> os = new List<Opportunity>();
for (Opportunity o : [SELECT Id, Description FROM Opportunity]) {{
    if (o.Description != null && o.Description.startsWith('{MARCA}')) {{ os.add(o); }}
}}
delete [SELECT Id FROM EmailMessage WHERE FromAddress LIKE '%@{EMAIL_DOMINIO}' OR ToAddress LIKE '%@{EMAIL_DOMINIO}'];
delete os;
List<Contact> cs = [SELECT Id FROM Contact WHERE Email LIKE '%@{EMAIL_DOMINIO}'];
delete cs;
System.debug(LoggingLevel.ERROR, 'RESULT deleted ' + os.size() + ' oportunidades e ' + cs.size() + ' contactos');
"""
LOADER_EMAILS = """// Client emails to the rep (Ricardo Quaresma), as Enhanced Email stores synced mail: EmailMessage (Incoming) from
// the contact to him, on the contact's open deal; Salesforce adds a task to each. Times are hours before now.
// Runs again cleanly: it first deletes the emails with the fictional contacts.
delete [SELECT Id FROM EmailMessage WHERE FromAddress LIKE '%@__DOMINIO__' OR ToAddress LIKE '%@__DOMINIO__'];
List<Object> rows = (List<Object>) JSON.deserializeUntyped(dados);
Set<String> enderecos = new Set<String>();
for (Object x : rows) { enderecos.add((String) ((Map<String, Object>) x).get('de')); }
Map<String, Contact> pessoas = new Map<String, Contact>();
for (Contact c : [SELECT Id, Name, Email FROM Contact WHERE Email IN :enderecos]) { pessoas.put(c.Email, c); }
Map<String, Id> negocios = new Map<String, Id>();
for (OpportunityContactRole r : [SELECT Contact.Email, OpportunityId FROM OpportunityContactRole
        WHERE Contact.Email IN :enderecos AND Opportunity.IsClosed = false]) {
    negocios.put(r.Contact.Email, r.OpportunityId);
}
User rep = [SELECT Id, Email FROM User WHERE Username = '__REP__'];
String eu = rep.Email;
Datetime agora = Datetime.now();
List<EmailMessage> recebidos = new List<EmailMessage>();
for (Object x : rows) {
    Map<String, Object> m = (Map<String, Object>) x;
    Contact c = pessoas.get((String) m.get('de'));
    if (c == null || !negocios.containsKey(c.Email)) { throw new IllegalArgumentException('Contacto sem oportunidade aberta: ' + m.get('de')); }
    recebidos.add(new EmailMessage(Incoming = true, Status = (String) m.get('estado'), Subject = (String) m.get('assunto'),
        TextBody = (String) m.get('texto'), FromName = c.Name, FromAddress = c.Email, ToAddress = eu,
        MessageDate = agora.addHours(-Integer.valueOf(m.get('horas'))), RelatedToId = negocios.get(c.Email)));
}
insert recebidos;
List<EmailMessageRelation> ligacoes = new List<EmailMessageRelation>();
List<EmailMessage> respostas = new List<EmailMessage>();
List<Id> respondidos = new List<Id>();
List<Task> chamadas = new List<Task>();
for (Integer i = 0; i < rows.size(); i++) {
    Map<String, Object> m = (Map<String, Object>) rows[i];
    EmailMessage e = recebidos[i];
    Contact c = pessoas.get((String) m.get('de'));
    ligacoes.add(new EmailMessageRelation(EmailMessageId = e.Id, RelationId = c.Id, RelationType = 'FromAddress'));
    ligacoes.add(new EmailMessageRelation(EmailMessageId = e.Id, RelationId = rep.Id, RelationType = 'ToAddress'));
    Map<String, Object> r = (Map<String, Object>) m.get('resposta');
    if (r == null) { continue; }
    Datetime quando = agora.addHours(-Integer.valueOf(r.get('horas')));
    if (r.get('tipo') == 'email') {
        respostas.add(new EmailMessage(Incoming = false, Status = '3', Subject = 'RE: ' + e.Subject, TextBody = (String) r.get('texto'),
            FromAddress = eu, ToAddress = c.Email, MessageDate = quando, RelatedToId = e.RelatedToId, ReplyToEmailMessageId = e.Id));
        respondidos.add(c.Id);
        e.Status = '2';
    } else {
        chamadas.add(new Task(WhatId = e.RelatedToId, WhoId = c.Id, Subject = (String) r.get('assunto'), TaskSubtype = 'Call',
            Status = 'Completed', Priority = 'Normal', ActivityDate = quando.date(), CreatedDate = quando, OwnerId = rep.Id));
    }
}
insert ligacoes;
insert respostas;
List<EmailMessageRelation> ligacoesRespostas = new List<EmailMessageRelation>();
Set<Id> tarefasRespostas = new Set<Id>();
for (Integer i = 0; i < respostas.size(); i++) {
    ligacoesRespostas.add(new EmailMessageRelation(EmailMessageId = respostas[i].Id, RelationId = rep.Id, RelationType = 'FromAddress'));
    ligacoesRespostas.add(new EmailMessageRelation(EmailMessageId = respostas[i].Id, RelationId = respondidos[i], RelationType = 'ToAddress'));
}
insert ligacoesRespostas;
update recebidos;
// The client opened the rep's replies (the risk engine reads LOBA_Email_Aberto__c on email tasks).
List<Task> abertas = [SELECT Id FROM Task WHERE Id IN (SELECT ActivityId FROM EmailMessage WHERE Id IN :respostas)];
for (Task t : abertas) { t.LOBA_Email_Aberto__c = true; }
update abertas;
insert chamadas;
System.debug(LoggingLevel.ERROR, 'RESULT inserted ' + recebidos.size() + ' emails recebidos, ' + respostas.size() + ' respostas e ' + chamadas.size() + ' chamadas');
""".replace("__DOMINIO__", EMAIL_DOMINIO).replace("__REP__", REP)


def apex_lit(s):
    return "'" + s.replace("\\", "\\\\").replace("'", "\\'") + "'"


def script(rows, loader):
    return CABECALHO + "String dados = " + apex_lit(json.dumps(rows, ensure_ascii=False, separators=(",", ":"))) \
        + ";\n" + loader


def chunks(rows, loader):
    out, atual = [], []
    for r in rows:
        if atual and len(script(atual + [r], loader).encode("utf-8")) > MAX_CHUNK:
            out.append(atual)
            atual = []
        atual.append(r)
    if atual:
        out.append(atual)
    return out


apex_dir = OUT / "apex"
apex_dir.mkdir(exist_ok=True)
for f in apex_dir.glob("*.apex"):
    f.unlink()
(apex_dir / "0-limpar.apex").write_text(LIMPAR, encoding="utf-8")
LOADER_CONTACTOS = LOADER_CONTACTOS.replace("__DESC__", apex_lit(DESC_CONTACTO))
i = 0
for i, grupo in enumerate(chunks(contactos, LOADER_CONTACTOS), start=1):
    (apex_dir / f"{i}-contactos.apex").write_text(script(grupo, LOADER_CONTACTOS), encoding="utf-8")
n_contactos = i
ordem = sorted(opps, key=lambda o: o["_criada"])
for i, grupo in enumerate(chunks([publico(o) for o in ordem], LOADER_OPPS), start=n_contactos + 1):
    (apex_dir / f"{i}-oportunidades.apex").write_text(script(grupo, LOADER_OPPS), encoding="utf-8")
n_scripts = i + 1
(apex_dir / f"{n_scripts}-emails.apex").write_text(
    CABECALHO + "String dados = " + apex_lit(json.dumps(EMAILS, ensure_ascii=False, separators=(",", ":")))
    + ";\n" + LOADER_EMAILS, encoding="utf-8")

# ---- review table -----------------------------------------------------------------------------------------------

RT_LABEL = {RT_SUB: "Substituição", RT_PROJ: "Projeto de cozinha", RT_CONT: "Contrato"}


def cel(s):
    return str(s).replace("|", r"\|")


def eur(v):
    return f"{v:,.0f} €".replace(",", " ")


n_linhas = sum(len(o["linhas"]) for o in opps)
n_tarefas = sum(len(o["tarefas"]) for o in opps)
n_eventos = sum(len(o["eventos"]) for o in opps)
n_papeis = sum(len(o["papeis"]) for o in opps)
propostas = [o for o in opps if o.get("proposta")]
n_propostas = {e: sum(1 for o in propostas if o["proposta"]["campos"]["Status"] == e)
               for e in ("Presented", "Accepted", "Denied")}
ganhas = [o for o in fechadas if o["campos"]["StageName"] == "Ganha"]
recentes = [o for o in fechadas if o not in antigas]
ganhas_recentes = [o for o in recentes if o["campos"]["StageName"] == "Ganha"]
n_versoes = sum(1 for o in opps if o.get("versao"))
md = [
    "# Passo 3 · histórico e registos de demonstração",
    "",
    f"Gerado por `scripts/passo3/build_historico.py` (data de referência {HOJE}). **Tudo é simulado** e marcado: as "
    f"oportunidades começam a descrição por “{MARCA}”, os contactos são pessoas fictícias com email "
    f"`@{EMAIL_DOMINIO}`. As contas, os produtos e os preços vêm dos Passos 1 e 2. Desde o Passo 7, as "
    "oportunidades, as propostas, as tarefas e as reuniões são do comercial Ricardo Quaresma.",
    "",
    "| Registo | Quantidade |",
    "| --- | --- |",
    f"| Contas com oportunidades | {len({o['conta'] for o in opps})} |",
    f"| Contactos (fictícios) | {len(contactos)} |",
    f"| Oportunidades fechadas ({INICIO:%m/%Y} a {HOJE:%m/%Y}) | {len(recentes)}: {len(ganhas_recentes)} ganhas, "
    f"{len(recentes) - len(ganhas_recentes)} perdidas |",
    "| Primeiras compras antigas (Passo 7, desconto de fidelização) | "
    + ", ".join(f"{cel(o['conta'])} {o['_fecho']:%m/%Y}" for o in antigas) + " |",
    f"| Oportunidades abertas | {len(abertas)} |",
    f"| Linhas de produto | {n_linhas} |",
    f"| Tarefas (chamadas e emails) | {n_tarefas} |",
    f"| Reuniões com resumo | {n_eventos} |",
    f"| Papéis de contacto | {n_papeis} |",
    f"| Propostas (Quotes sincronizadas com a oportunidade) | {len(propostas)}: {n_propostas['Presented']} "
    f"apresentadas, {n_propostas['Accepted']} aceites, {n_propostas['Denied']} recusadas (com o motivo e as "
    f"palavras do cliente) |",
    f"| Primeiras versões substituídas (Passo 7) | {n_versoes}, {round((FATOR_VERSAO - 1) * 100)} % mais caras, em "
    f"oportunidades perdidas |",
    "",
    "## Registos de demonstração",
    "",
    "| Herói | Oportunidade | Fase | Valor | O que tem |",
    "| --- | --- | --- | --- | --- |",
]
for o in sorted([o for o in opps if o["heroi"]], key=lambda o: ["Comercial", "Role-play", "Quotation", "Contrato", "Controlo"].index(o["heroi"])):
    r = o["risco"]
    md.append(f"| {o['heroi']} | {cel(o['campos']['Name'])} | {o['campos']['StageName']} | {eur(o['_valor'])} | "
              f"última atividade há {r['ultima']} dias; {'2 últimos emails por abrir' if r['emails'] else 'emails abertos'}; "
              f"{len(o['eventos'])} reunião(ões); risco esperado {r['nivel']} ({r['score']:g}) |")
md += [
    "",
    "## Pipeline aberto e risco esperado",
    "",
    "Pesos da Fase 2.1 do roadmap: sem atividade há 21+ dias 35 (14+ dias 17,5), 2 últimos emails por abrir 25, data "
    "de fecho ultrapassada 20, sem Decisor 10. Alto ≥ 60, Médio 30–59, Baixo < 30. A regra “fase parada” fica de fora "
    "porque o histórico de fases não pode ser criado com datas passadas.",
    "",
    "| Conta | Tipo | Fase | Valor | Fecho | Sem atividade (dias) | Emails por abrir | Sem decisor | Risco |",
    "| --- | --- | --- | --- | --- | --- | --- | --- | --- |",
]
for o in sorted(abertas, key=lambda o: -o["risco"]["score"]):
    r = o["risco"]
    md.append(f"| {cel(o['conta'])} | {RT_LABEL[o['rt']]} | {o['campos']['StageName']} | {eur(o['_valor'])} | "
              f"{o['campos']['CloseDate']}{' (passou)' if r['atrasada'] else ''} | {r['ultima']} | "
              f"{'sim' if r['emails'] else ''} | {'sim' if r['sem_decisor'] else ''} | {r['nivel']} ({r['score']:g}) |")
md += ["", "## Histórico fechado por mês", "", "| Mês | Ganhas | Valor ganho | Perdidas |", "| --- | --- | --- | --- |"]
por_mes = {}
for o in recentes:
    m = o["_fecho"].strftime("%Y-%m")
    g, v, p = por_mes.get(m, (0, 0, 0))
    if o["campos"]["StageName"] == "Ganha":
        por_mes[m] = (g + 1, v + o["_valor"], p)
    else:
        por_mes[m] = (g, v, p + 1)
for m in sorted(por_mes):
    g, v, p = por_mes[m]
    md.append(f"| {m} | {g} | {eur(v)} | {p} |")
motivos = {}
for o in fechadas:
    if o["campos"].get("LOBA_Motivo_Perda__c"):
        motivos[o["campos"]["LOBA_Motivo_Perda__c"]] = motivos.get(o["campos"]["LOBA_Motivo_Perda__c"], 0) + 1
MOTIVO_LABEL = {"Preco": "Preço", "Concorrencia": "Concorrência", "Projeto adiado": "Projeto adiado",
                "Sem orcamento": "Sem orçamento", "Prazo de entrega": "Prazo de entrega",
                "Eficiencia energetica": "Eficiência energética"}
md += ["", "Motivos de perda: " + ", ".join(f"{MOTIVO_LABEL[k]} {v}" for k, v in sorted(motivos.items(), key=lambda x: -x[1]))
       + "."]
md += ["", "## Contactos (fictícios)", "", "| Conta | Nome | Cargo | Canal preferido |", "| --- | --- | --- | --- |"]
for c in contactos:
    f = c["campos"]
    md.append(f"| {cel(c['conta'])} | {f['FirstName']} {f['LastName']} | {f['Title']} | {f['LOBA_Canal_Preferido__c']} |")
NOME_CONTACTO = {c["key"]: f'{c["campos"]["FirstName"]} {c["campos"]["LastName"]}' for c in contactos}
CONTA_CONTACTO = {c["key"]: c["conta"] for c in contactos}
md += ["", "## Emails de clientes (Passo 6, emails por responder)", "",
       "Recebidos pelo comercial Ricardo Quaresma, com a hora contada para trás a partir do momento em que o último script corre. Seis esperam "
       "resposta; dois já foram respondidos (por email e por chamada) e não aparecem na lista do agente.", "",
       "| De | Conta | Há (horas) | Estado | Assunto | Resposta |", "| --- | --- | --- | --- | --- | --- |"]
ESTADO = {"0": "Novo", "1": "Lido"}
for e in EMAILS:
    r = e.get("resposta")
    resposta = "" if not r else (f"email há {r['horas']} h" if r["tipo"] == "email" else f"chamada há {r['horas']} h")
    md.append(f"| {NOME_CONTACTO[e['de']]} | {cel(CONTA_CONTACTO[e['de']])} | {e['horas']} | {ESTADO[e['estado']]} | "
              f"{cel(e['assunto'])} | {resposta} |")
md += ["", f"Carregar: os scripts `data/passo3/apex/1-` a `{n_scripts}-` por ordem (contactos primeiro), "
       "com `sf apex run --file`. Limpar: `0-limpar.apex`.", ""]
(OUT / "historico.md").write_text("\n".join(md), encoding="utf-8")
print(f"{len(contactos)} contactos, {len(fechadas)} fechadas ({len(ganhas)} ganhas), {len(abertas)} abertas, "
      f"{n_linhas} linhas, {n_tarefas} tarefas, {n_eventos} reuniões, {n_papeis} papéis, {len(propostas)} propostas "
      f"{n_propostas}; scripts 0..{n_scripts}")
