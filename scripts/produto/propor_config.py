"""Reads a client's org and writes a first draft of its settings for the proposals agent, for a person to review.

It only reads (queries and describes through the `sf` CLI). It writes two things into <out>:
  proposta-de-config.md      what it found in the org, what it proposes for each key and why, and what a person
                             must decide (every guess is marked REVER).
  customMetadata/*.md-meta.xml   one LOBA_Config_Org record per key the org answers exactly (a stage's own
                             won and lost flags, the one lookup to Asset on the deal's line). A match by the
                             words of a field's name is a guess, even when it is the only one: guesses are
                             NOT written as records, they stay in the report.

Usage (from the product's repo root, with python -I):
  propor_config.py --target-org <alias> --out <folder> [--rascunhos]
  propor_config.py --selftest

The week planner's proposals (settings and LOBA_Fonte_Plano rows) are all guesses: they go into the report marked
REVER and, with --rascunhos, as inactive draft records under <out>/rever/ (never under customMetadata/).

Nothing here replaces docs/produto/adaptar-a-um-cliente.md: the questionnaire is answered with the client's
administrator; this script saves the reading of the org and catches what the eye misses.
"""

import glob
import io
import json
import os
import re
import subprocess
import sys
import unicodedata

STANDARD_STATUS = {
    "Estado_Proposta_Rascunho": "Draft",
    "Estado_Proposta_Em_Aprovacao": "In Review",
    "Estado_Proposta_Nao_Aprovada": "Rejected",
    "Estado_Proposta_Apresentada": "Presented",
    "Estado_Proposta_Aceite": "Accepted",
    "Estado_Proposta_Recusada": "Denied",
}
# Words (without accents, lower case) that suggest a role when the org renamed or replaced the standard statuses.
STATUS_WORDS = {
    "Estado_Proposta_Rascunho": ["rascunho", "draft"],
    "Estado_Proposta_Em_Aprovacao": ["em aprovacao", "em revisao", "in review", "aprovacao pendente"],
    "Estado_Proposta_Nao_Aprovada": ["nao aprovad", "rejeitad", "rejected"],
    "Estado_Proposta_Apresentada": ["apresentad", "enviad", "presented"],
    "Estado_Proposta_Aceite": ["aceit", "accepted"],
    "Estado_Proposta_Recusada": ["recusad", "denied", "declined"],
}
PLANNER_OBJECTS = ("Lead", "Account", "Contact", "Event", "Task")
WEEKDAYS = ("Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday")
DEFAULT_DAYS = [1, 2, 3, 4, 5]
DEFAULT_SLOTS = ["10:00", "11:30", "14:30", "16:30"]
DEFAULT_VISIT_MINUTES = 60
CLOSED_QUOTE_STATUSES = ("Accepted", "Denied", "Rejected")
OPEN_LEAD_WORDS = ("not contacted", "nao contactad", "por contactar", "novo", "new", "open", "aberto")
VISIT_WORDS = ("presencial", "visita", "loja", "in person", "in-person", "face", "concession", "showroom")
MESSAGE_WORDS = ("whatsapp", "mensagem", "message", "sms")
FILTER_OPERATORS = ("=", "!=", "<", "<=", ">", ">=", "em", "fora de", "vazio", "preenchido")
LABELS = {
    "Etapa_Ganha": "Etapa de negócio ganho",
    "Etapa_Perdida": "Etapa de negócio perdido",
    "Campo_Stock_Produto": "Campo de stock do produto",
    "Campo_Ativo_Linha": "Campo do ativo na linha do negócio",
    "Campo_Estado_Ativo": "Campo de estado do ativo",
    "Campo_Desconto_Proposta": "Campo de desconto da proposta",
    "Campo_Precisa_Aprovacao": "Campo «precisa de aprovação»",
    "Campo_Falta_Proposta": "Campo «falta para apresentar»",
    "Pagina_Pdf_Proposta": "Página do PDF da proposta",
}


def plain(text):
    text = unicodedata.normalize("NFD", text or "")
    return "".join(c for c in text if unicodedata.category(c) != "Mn").lower()


def sf_bin():
    root = os.path.join(os.environ.get("LOCALAPPDATA", ""), "sf", "client")
    found = [d for d in glob.glob(os.path.join(root, "*", "bin")) if os.path.exists(os.path.join(d, "run.js"))]
    if not found:
        raise SystemExit("sf client not found under " + root)
    version = lambda d: [int(n) for n in re.findall(r"\d+", os.path.basename(os.path.dirname(d)).split("-")[0])]  # noqa: E731
    return max(found, key=version)


def sf(args):
    folder = sf_bin()
    proc = subprocess.run([os.path.join(folder, "node.exe"), os.path.join(folder, "run.js")] + args + ["--json"],
                          capture_output=True, text=True, encoding="utf-8", errors="replace")  # fmt: skip
    raw = proc.stdout or ""
    start = raw.find("{")
    try:
        answer = json.loads(raw[start:])
    except ValueError:
        raise SystemExit("sf did not answer JSON: " + (proc.stderr or raw)[-400:])
    if answer.get("status"):
        raise SystemExit("sf failed: " + str(answer.get("message"))[:400])
    return answer["result"]


def read_org(org):
    """Everything the proposals are made from, as plain data (so propose() can be tested without an org)."""
    query = lambda soql, tooling=False: sf(["data", "query", "--query", soql, "-o", org] + (["--use-tooling-api"] if tooling else []))["records"]  # noqa: E731
    fields, missing = {}, []
    for name in ("Quote", "Opportunity", "Product2", "OpportunityLineItem", "Asset"):
        try:
            fields[name] = sf(["sobject", "describe", "--sobject", name, "-o", org])["fields"]
        except SystemExit:  # the org does not have the object (Quotes not enabled), or the user cannot see it
            missing.append(name)
    for name in PLANNER_OBJECTS:  # the planner's objects are read apart: a missing one only silences its rows
        try:
            fields[name] = sf(["sobject", "describe", "--sobject", name, "-o", org])["fields"]
        except SystemExit:
            missing.append(name)
    return {
        "missing": missing,
        "stages": query("SELECT ApiName, MasterLabel, IsClosed, IsWon FROM OpportunityStage WHERE IsActive = true ORDER BY SortOrder"),
        "record_types": query("SELECT DeveloperName, Name FROM RecordType WHERE SobjectType = 'Opportunity' AND IsActive = true ORDER BY Name"),
        "processes": query("SELECT DeveloperName, State FROM ProcessDefinition WHERE TableEnumOrId = 'Quote'"),
        "pages": query("SELECT Name FROM ApexPage WHERE NamespacePrefix = null ORDER BY Name"),
        "fields": fields,
        "planner": read_planner(query, lambda soql: sf(["data", "query", "--query", soql, "-o", org])["totalSize"], fields),
    }


def read_planner(query, count, fields):
    """What the week planner's proposals are made from. Every read is on its own: one the user cannot make (no object,
    no permission) leaves its part out and says so in `unread`, it never stops the others."""
    unread, data = [], {}

    def attempt(key, what, run, default):
        try:
            data[key] = run()
        except SystemExit:
            data[key] = default
            unread.append(what)

    def counts(key, what, soql):
        attempt(key, what, lambda: count(soql), None)

    attempt("business_hours", "Business Hours", lambda: query("SELECT Name, IsDefault, IsActive, " + ", ".join("%sStartTime, %sEndTime" % (d, d) for d in WEEKDAYS) + " FROM BusinessHours WHERE IsActive = true ORDER BY IsDefault DESC, Name"), [])
    counts("holidays", "holidays", "SELECT COUNT() FROM Holiday")
    counts("holidays_ahead", "holidays ahead", "SELECT COUNT() FROM Holiday WHERE ActivityDate >= TODAY OR IsRecurrence = true")
    counts("accounts", "accounts", "SELECT COUNT() FROM Account")
    counts("geocoded", "geocoded accounts", "SELECT COUNT() FROM Account WHERE BillingLatitude != null")
    counts("account_city", "accounts with a city", "SELECT COUNT() FROM Account WHERE BillingCity != null")
    counts("leads", "leads", "SELECT COUNT() FROM Lead WHERE IsConverted = false")
    counts("lead_city", "leads with a city", "SELECT COUNT() FROM Lead WHERE IsConverted = false AND City != null")
    if any(f["name"] == "IsPersonAccount" for f in fields.get("Account", [])):
        counts("person_accounts", "person accounts", "SELECT COUNT() FROM Account WHERE IsPersonAccount = true")
        if any(f["name"] == "PersonMailingCity" for f in fields.get("Account", [])):
            counts("person_city", "person accounts with a city", "SELECT COUNT() FROM Account WHERE IsPersonAccount = true AND PersonMailingCity != null")
    attempt("lead_statuses", "Lead statuses", lambda: query("SELECT MasterLabel, ApiName, IsConverted, IsDefault FROM LeadStatus ORDER BY SortOrder"), [])
    attempt("lead_record_types", "Lead record types", lambda: query("SELECT DeveloperName, Name FROM RecordType WHERE SobjectType = 'Lead' AND IsActive = true ORDER BY Name"), [])
    attempt("event_subjects", "Event subjects", lambda: [r["Subject"] for r in query("SELECT Subject FROM Event WHERE Subject != null ORDER BY CreatedDate DESC LIMIT 2000")], [])
    attempt("time_zones", "users' time zones", lambda: [(r["TimeZoneSidKey"], r["n"]) for r in query("SELECT TimeZoneSidKey, COUNT(Id) n FROM User WHERE IsActive = true AND UserType = 'Standard' GROUP BY TimeZoneSidKey ORDER BY COUNT(Id) DESC")], [])
    data["unread"] = unread
    return data


def propose(org):
    """Returns (sure, guesses, notes): sure = {key: value}; guesses = {key: [candidates]}; notes = report lines."""
    sure, guesses, notes = {}, {}, []
    fields = org["fields"]

    def custom(obj, kinds=None, words=None, formula=None, reference=None):
        hits = []
        for field in fields.get(obj, []):
            if not field.get("custom"):
                continue
            if kinds and field.get("type") not in kinds:
                continue
            if formula is not None and bool(field.get("calculated")) != formula:
                continue
            if reference and reference not in (field.get("referenceTo") or []):
                continue
            if words and not any(w in plain(field["name"] + " " + field.get("label", "")) for w in words):
                continue
            hits.append(field["name"])
        return hits

    def one(key, candidates, why, exact=False):
        """A record is proposed only on an exact signal (a stage's own flags, a lookup's target). A match by the
        words of a name is a guess, even when it is the only one: a bank-approval checkbox is not «needs approval»."""
        if len(candidates) == 1 and exact:
            sure[key] = candidates[0]
            notes.append("- `%s` = `%s` (%s; the only candidate)" % (key, candidates[0], why))
        elif candidates:
            guesses[key] = candidates
            notes.append("- `%s`: REVER, %s by name (%s): %s" % (key, "one candidate" if len(candidates) == 1 else "several candidates", why, ", ".join("`%s`" % c for c in candidates)))
        else:
            notes.append("- `%s`: nothing found (%s). Leave it blank: the agent then leaves that part out." % (key, why))

    for name in org.get("missing", []):
        notes.append("- **%s is not available** in this org (not enabled, or not visible to this user): everything read from it below is empty." % name)
    # stages
    won = [s["ApiName"] for s in org["stages"] if s["IsWon"]]
    lost = [s["ApiName"] for s in org["stages"] if s["IsClosed"] and not s["IsWon"]]
    notes.append("### Stages")
    for key, found, default in (("Etapa_Ganha", won, "Closed Won"), ("Etapa_Perdida", lost, "Closed Lost")):
        if found == [default]:
            notes.append("- `%s`: the org uses the standard `%s`; no record needed." % (key, default))
        else:
            one(key, found, "closed %s stages" % ("won" if key == "Etapa_Ganha" else "lost"), exact=True)
    open_stages = [s["ApiName"] for s in org["stages"] if not s["IsClosed"]]
    notes.append("- `Etapas_Com_Proposta`: decide with the client in which of these open stages a proposal may be created (blank: any): " + "; ".join(open_stages))
    notes.append("- `Tipos_Registo_Com_Proposta`: decide which record types take proposals (blank: all): " + ("; ".join("%s (%s)" % (r["DeveloperName"], r["Name"]) for r in org["record_types"]) or "the org has none"))

    # quote statuses
    notes.append("### Quote statuses")
    status = next((f for f in fields.get("Quote", []) if f["name"] == "Status"), {})
    values = [(v["value"], v.get("label") or v["value"]) for v in status.get("picklistValues", []) if v.get("active")]
    api_values = [v[0] for v in values]
    notes.append("- The org's values (API value «label»): " + "; ".join("%s «%s»" % v for v in values))
    for key, default in STANDARD_STATUS.items():
        if default in api_values:
            notes.append("- `%s`: the standard `%s` exists; no record needed. Confirm the client uses it with this meaning." % (key, default))
            continue
        matches = [v[0] for v in values if any(w in plain(v[0] + " " + v[1]) for w in STATUS_WORDS[key])]
        one(key, matches, "no standard `%s`; matched by its words" % default)

    # quote fields
    notes.append("### Quote fields")
    one("Campo_Desconto_Proposta", custom("Quote", kinds=["percent"], words=["descont", "discount"], formula=False), "an editable percent field named as a discount")
    one("Campo_Precisa_Aprovacao", custom("Quote", kinds=["boolean"], words=["aprova", "approv"]), "a checkbox named as an approval")
    one("Campo_Falta_Proposta", custom("Quote", kinds=["string", "textarea"], words=["falta", "missing"], formula=True), "a text formula named «falta»")
    editable = [f["name"] for f in fields.get("Quote", []) if f.get("custom") and f.get("updateable") and not f.get("calculated")]
    notes.append("- `Campos_Condicoes_Proposta`: choose, with the client, the conditions a rep states, from the editable custom fields (plus `ExpirationDate`): " + ("; ".join(editable) or "none"))
    notes.append("- `Campos_Recusa_Proposta`: REVER, fields named as a refusal reason: " + ("; ".join(custom("Quote", words=["recusa", "motivo", "reason", "palavras"], formula=False)) or "none found"))

    # deal fields
    notes.append("### Opportunity fields")
    notes.append("- `Campos_Perda`: REVER, fields named as a loss reason or competitor (check the validation rules that require them): " + ("; ".join(custom("Opportunity", words=["perda", "loss", "concorr", "competitor"], formula=False)) or "none found"))
    notes.append("- `Campos_Negocio_Escrita`: decide with the client (the fields a rep fills on the way to closing). Never a field the org's automation writes.")
    missing = custom("Opportunity", kinds=["string", "textarea"], words=["falta", "missing"], formula=True)
    if missing:
        notes.append("- Formula fields that say what is missing (add them to `Campos_Extra_Oportunidade` so the agent reads them): " + "; ".join(missing))

    # stock, assets, pdf, approval
    notes.append("### Stock, assets, PDF, approval")
    one("Campo_Stock_Produto", custom("Product2", kinds=["double", "int"], words=["stock"]), "a number on Product2 named «stock»")
    one("Campo_Ativo_Linha", custom("OpportunityLineItem", kinds=["reference"], reference="Asset"), "a lookup to Asset on the deal's line", exact=True)
    one("Campo_Estado_Ativo", custom("Asset", kinds=["picklist"], words=["estado", "stock", "state", "status"]), "a picklist on Asset named as a state")
    one("Pagina_Pdf_Proposta", [p["Name"] for p in org["pages"] if any(w in plain(p["Name"]) for w in ("quote", "proposta", "cotacao"))], "a Visualforce page named as a quote")
    active = [p["DeveloperName"] for p in org["processes"] if p["State"] == "Active"]
    notes.append("- Approval processes on Quote (nothing to configure, the platform picks the org's): " + ("; ".join(active) or "none active: the agent will say there is nothing to approve"))
    notes.append("- `Previsao_Com_Ensaio`: leave it off until the checklist in adaptar-a-um-cliente.md is done.")
    return sure, guesses, notes


class Skip(Exception):
    """A planner row the org does not support: the reason goes into the report."""


def minutes(text):
    found = re.match(r"(\d{1,2}):(\d{2})", text or "")
    return int(found.group(1)) * 60 + int(found.group(2)) if found else None


def hhmm(total):
    return "%02d:%02d" % (total // 60, total % 60)


def hours_of(row):
    """{ISO weekday: (start, end)} in minutes. A day with no times is closed; start == end (or 00:00 to 23:59) is 24 hours."""
    days = {}
    for number, day in enumerate(WEEKDAYS, 1):
        start, end = minutes(row.get(day + "StartTime")), minutes(row.get(day + "EndTime"))
        if start is not None and end is not None:
            days[number] = (start, end)
    return days


def all_day(window):
    return window[0] == window[1] or (window[0] == 0 and window[1] >= 1439)


def clean_label(text):
    return re.sub(r"\s+", " ", re.sub(r"[{}|;:]", " ", text or "")).strip()


def developer_name(*parts):
    name = re.sub(r"_+", "_", re.sub(r"[^A-Za-z0-9]+", "_", "_".join(parts))).strip("_")
    return ("X" + name if name[:1].isdigit() else name)[:40].rstrip("_")


def propose_planner(org):
    """Planner proposals from what read_planner found: {keys: [(key, value, why)], rows: [dict], notes, warnings}.
    Every one is a guess for a person to review (REVER); nothing here is exact. A row is proposed only when the org
    shows every standard or custom field it needs, and its filter is written in the contract's grammar (section 5)."""
    fields = org.get("fields", {})
    data = org.get("planner") or {}
    keys, rows, notes, warnings = [], [], [], []

    def fld(obj, name):
        return next((f for f in fields.get(obj, []) if f["name"].lower() == name.lower()), None)

    def picks(obj, name):
        return [v["value"] for v in (fld(obj, name) or {}).get("picklistValues", []) if v.get("active")]

    def path_ok(obj, path):
        segments = path.strip().split(".")
        if len(segments) == 1:
            return fld(obj, segments[0]) is not None
        relation = next((f for f in fields.get(obj, []) if (f.get("relationshipName") or "").lower() == segments[0].lower()), None)
        if relation is None:
            return False
        targets = relation.get("referenceTo") or []
        if len(targets) > 1:
            return len(segments) == 2 and segments[1] == "Name"
        return targets[0] not in fields or path_ok(targets[0], ".".join(segments[1:])) if targets else False

    def templates_ok(obj, text):
        for expression in re.findall(r"\{([^}]*)\}", text or ""):
            for alternative in expression.split("|"):
                if not path_ok(obj, alternative.split(":")[0]):
                    raise Skip("«%s» does not exist on %s" % (alternative, obj))

    def flag(obj, name, value):
        field = fld(obj, name)
        if not field or field.get("type") != "boolean":
            raise Skip("%s.%s is not a checkbox in this org" % (obj, name))
        return "%s = %s" % (field["name"], "true" if value else "false")

    def pick(obj, name, operator, wanted, required=True):
        have = picks(obj, name)
        present = [v for v in wanted if v in have and not re.search(r"[;|]", v)]
        if required and len(present) != len(wanted):
            raise Skip("%s.%s has no value %s" % (obj, name, " or ".join(wanted)))
        if not present:
            return None
        return "%s %s %s" % (fld(obj, name)["name"], "=" if operator == "=" else operator, "|".join(present))

    def add_row(name, label, obj, why, conds, campo_data=None, desvio=None, acao="Chamada", ordem=50, ligacao=None, local=None, assunto=None, motivo=None, sem_passo=False):
        try:
            if obj not in fields:
                raise Skip("%s is not available in this org" % obj)
            owner = fld(obj, "OwnerId")
            if not owner or owner.get("filterable") is False:
                raise Skip("%s has no filterable OwnerId" % obj)
            if campo_data:
                date = fld(obj, campo_data)
                if not date or date.get("type") not in ("date", "datetime"):
                    raise Skip("%s.%s is not a date field" % (obj, campo_data))
            if ligacao and not path_ok(obj, ligacao):
                raise Skip("link %s does not exist on %s" % (ligacao, obj))
            if local and not path_ok(obj, local):
                raise Skip("place %s does not exist on %s" % (local, obj))
            templates_ok(obj, assunto)
            templates_ok(obj, motivo)
            filtro = "; ".join(c for c in (cond() for cond in conds) if c)
        except Skip as why_not:
            notes.append("- Row `%s` not proposed: %s." % (name, why_not))
            return
        rows.append({"name": developer_name(name), "label": label[:40], "objeto": obj, "filtro": filtro, "campo_data": campo_data, "desvio": desvio,
                     "acao": acao, "ordem": ordem, "ligacao": ligacao, "local": local, "assunto": assunto, "motivo": motivo, "sem_passo": sem_passo, "why": why})  # fmt: skip

    # business hours, holidays, coordinates, time zones: facts and warnings
    hours = (data.get("business_hours") or [None])[0]
    windows = hours_of(hours) if hours else {}
    open_days = sorted(d for d, w in windows.items() if not all_day(w))
    if not hours:
        warnings.append("No active Business Hours: the planner cannot read holidays and `Horario_Empresa` finds nothing. Create the company's Business Hours.")
    else:
        weekend_24 = [WEEKDAYS[d - 1] for d in (6, 7) if d in windows and all_day(windows[d])]
        if weekend_24:
            warnings.append("Business Hours «%s» store %s as 24 hours: the planner does not read worked days from them (it uses `Plano_Dias`), but anything else reading these hours sees an open weekend." % (hours["Name"], " and ".join(weekend_24)))
        notes.append("- Business Hours «%s»: %s." % (hours["Name"], "; ".join("%s %s-%s" % (WEEKDAYS[d - 1], hhmm(w[0]), hhmm(w[1])) for d, w in sorted(windows.items()) if not all_day(w)) or "no day with opening times"))
    if data.get("holidays_ahead") == 0 or data.get("holidays") == 0:
        warnings.append("The org has no holiday ahead (%s in all): the planner treats every working day as open, so visits can land on a public holiday. Add the national and local holidays under Setup, Holidays, and to the Business Hours." % data.get("holidays"))
    elif data.get("holidays") is not None:
        notes.append("- Holidays: %s in all, %s ahead or recurring." % (data.get("holidays"), data.get("holidays_ahead")))
    if data.get("accounts") is not None and data.get("geocoded") is not None:
        if data["geocoded"] == 0:
            warnings.append("0 of %s accounts have coordinates (BillingLatitude): `Plano_Km_Max` is ignored, so a day's visits are not limited by distance." % data["accounts"])
        else:
            notes.append("- Coordinates: %s of %s accounts are geocoded; distance between visits works for them only." % (data["geocoded"], data["accounts"]))
    zones = data.get("time_zones") or []
    if len(zones) > 1:
        warnings.append("The active users have %d time zones (%s): leave `Fuso_Horario` blank so each rep plans in his own." % (len(zones), ", ".join("%s %s" % z for z in zones)))
    elif zones:
        notes.append("- Time zone: every active user is on %s (leave `Fuso_Horario` blank, or set it to that id)." % zones[0][0])
    for what in data.get("unread", []):
        warnings.append("Could not read %s (permission or object missing): the proposals that depend on it were left out or are weaker." % what)

    # keys
    if open_days and open_days != DEFAULT_DAYS:
        keys.append(("Plano_Dias", ";".join(str(d) for d in open_days), "the days with opening times in Business Hours «%s» (the default is Monday to Friday)" % hours["Name"]))
    if open_days:
        start = min(windows[d][0] for d in open_days)
        end = max(windows[d][1] for d in open_days)
        if any(minutes(s) < start or minutes(s) + DEFAULT_VISIT_MINUTES > end for s in DEFAULT_SLOTS):
            free = list(range(start, end - DEFAULT_VISIT_MINUTES + 1, 90))
            chosen = free if len(free) <= 4 else [free[round(i * (len(free) - 1) / 3)] for i in range(4)]
            if chosen:
                keys.append(("Plano_Horas_Visita", ";".join(hhmm(t) for t in chosen), "the default slots (%s) do not fit the opening times %s-%s" % (";".join(DEFAULT_SLOTS), hhmm(start), hhmm(end))))
    persons = data.get("person_accounts") or 0
    bill, accounts = data.get("account_city"), data.get("accounts")
    if persons and data.get("person_city") and accounts and (bill or 0) < accounts:
        keys.append(("Plano_Local", "Account.BillingCity|Account.PersonMailingCity", "%s person account(s), %s with a mailing city, and only %s of %s accounts have a billing city" % (persons, data["person_city"], bill, accounts)))
    elif accounts and bill == 0:
        warnings.append("No account has a billing city: `Plano_Local` finds no place, so every visit is a place of its own. Fill the city or point `Plano_Local` to the field that holds the place.")
    elif accounts and bill is not None:
        notes.append("- `Plano_Local`: keep the default `Account.BillingCity` (%s of %s accounts have it; leads: %s of %s)." % (bill, accounts, data.get("lead_city"), data.get("leads")))
    contact = fields.get("Contact")
    if contact and not fld("Contact", "LOBA_Canal_Preferido__c"):
        channels = [f for f in contact if f.get("type") == "picklist" and any(w in plain(f["name"] + " " + f.get("label", "")) for w in ("canal", "channel"))]
        for field in channels[:1]:
            values = [v["value"] for v in field.get("picklistValues", []) if v.get("active")]
            keys.append(("Plano_Campo_Canal", field["name"], "a Contact picklist named as a channel (values: %s)%s" % (", ".join(values), "; other candidates: " + ", ".join(f["name"] for f in channels[1:]) if len(channels) > 1 else "")))
            visit = [v for v in values if any(w in plain(v) for w in VISIT_WORDS)]
            message = [v for v in values if any(w in plain(v) for w in MESSAGE_WORDS)]
            if visit and visit != ["Presencial"]:
                keys.append(("Plano_Canal_Visita", visit[0], "the value of %s that means a visit" % field["name"]))
            if message and message != ["WhatsApp"]:
                keys.append(("Plano_Canal_Mensagem", message[0], "the value of %s that means a message" % field["name"]))
        if not channels:
            notes.append("- `Plano_Campo_Canal`: no Contact picklist is named canal or channel: `Auto` rows will always become calls until one is chosen.")

    # rows on standard fields that fit any org, first
    add_row("Eventos_No_Calendario", "Eventos no calendário", "Event", "meetings already in the calendar, shown as reminders", [], campo_data="StartDateTime", desvio=0, acao="Lembrete", ordem=5, assunto="{Subject}", motivo="{What.Name|Who.Name}")
    add_row("Fecho_A_Aproximar", "Fecho a aproximar-se", "Opportunity", "open deals whose close date falls in the week", [lambda: flag("Opportunity", "IsClosed", False)], campo_data="CloseDate", desvio=0, ordem=20, assunto="Fecho a aproximar-se · {Name}", motivo="Fecha a {CloseDate}")
    closed = lambda obj: (lambda: pick(obj, "Status", "fora de", list(CLOSED_QUOTE_STATUSES), required=False))  # noqa: E731
    add_row("Propostas_A_Expirar", "Propostas a expirar", "Quote", "proposals not yet decided that expire in the week", [closed("Quote")], campo_data="ExpirationDate", desvio=0, ordem=25, ligacao="OpportunityId", assunto="Proposta a expirar · {Name}", motivo="Expira a {ExpirationDate}")
    add_row("Negocios_Sem_Proximo_Passo", "Negócios sem próximo passo", "Opportunity", "open deals with no open task and no future meeting", [lambda: flag("Opportunity", "IsClosed", False)], acao="Tarefa", ordem=30, assunto="Marcar o próximo passo · {Name}", motivo="Sem tarefa nem reunião marcadas", sem_passo=True)
    statuses = [(s["ApiName"], s.get("MasterLabel") or s["ApiName"]) for s in data.get("lead_statuses", []) if not s.get("IsConverted")]
    default_status = next((s["ApiName"] for s in data.get("lead_statuses", []) if s.get("IsDefault") and not s.get("IsConverted")), None)
    wanted = next((api for api, label in statuses if any(w in plain(api + " " + label) for w in OPEN_LEAD_WORDS)), default_status or (statuses[0][0] if statuses else None))
    if statuses:
        notes.append("- Lead statuses (not converted): %s. The lead row uses «%s»: REVER which status means «not contacted yet»." % ("; ".join(api if api == label else "%s «%s»" % (api, label) for api, label in statuses), wanted))
    lead_local = "City" if fld("Lead", "City") else None
    add_row("Leads_Por_Contactar", "Leads por contactar", "Lead", "leads not yet contacted, with no next step", [lambda: flag("Lead", "IsConverted", False), lambda: pick("Lead", "Status", "=", [wanted])], ordem=40, local=lead_local, assunto="Contactar o lead · {Name}", motivo="Lead {Status}", sem_passo=True)  # fmt: skip

    # rows the org itself shows: custom date fields
    spare, number = [], 0
    for obj, condition in (("Opportunity", lambda: flag("Opportunity", "IsClosed", False)), ("Lead", lambda: flag("Lead", "IsConverted", False)), ("Quote", closed("Quote"))):
        dates = [f for f in fields.get(obj, []) if f.get("custom") and f.get("type") in ("date", "datetime")]
        for field in dates[:3]:
            number += 1
            label = clean_label(field.get("label") or field["name"])
            add_row("%s_%s" % (obj, re.sub(r"__c$", "", field["name"])), "%s · %s" % (obj, label), obj, "custom %s field %s: the day before, a call to confirm" % (field["type"], field["name"]), [condition], campo_data=field["name"], desvio=-1, ordem=50 + number, ligacao="OpportunityId" if obj == "Quote" else None, local="City" if obj == "Lead" and lead_local else None, assunto="Confirmar %s · {Name}" % label, motivo="%s: {%s}" % (label, field["name"]))
        spare += [f["name"] for f in dates[3:]]
    if spare:
        notes.append("- More custom date fields not turned into rows (at most 3 per object): " + ", ".join(spare))

    # event subjects: candidates for Lembrete rows of their own
    counts = {}
    for subject in data.get("event_subjects", []):
        counts[subject] = counts.get(subject, 0) + 1
    top = sorted(counts.items(), key=lambda kv: (-kv[1], kv[0]))[:10]
    if top:
        notes.append("- The ten most common Event subjects (of the last %d events), candidates for a Lembrete row of their own (`Objeto` Event, `Campo_Data` StartDateTime, `Acao` Lembrete, filter `Subject = <subject>`; the general row above already shows every event): %s" % (len(data.get("event_subjects", [])), "; ".join("«%s» %d" % kv for kv in top)))
    for label, found in (("Opportunity", [r["Name"] for r in org.get("record_types", [])]), ("Lead", [r["Name"] for r in data.get("lead_record_types", [])])):
        notes.append("- Record types of %s: %s. A filter on a record type is `RecordType.DeveloperName = <name>`; the rows above take them all." % (label, ", ".join(found) or "none"))
    return {"keys": keys, "rows": rows, "notes": notes, "warnings": warnings}


def check_filter(filtro):
    """True when a proposed filter is in the contract's grammar (at most 10 conditions, a known operator in each)."""
    parts = [p.strip() for p in filtro.split(";") if p.strip()]
    if len(parts) > 10 or len(filtro) > 4000:
        return False
    for part in parts:
        found = re.match(r"^[A-Za-z0-9_.]+ (=|!=|<=|>=|<|>|em|fora de|vazio|preenchido)( .+)?$", part)
        if not found or found.group(1) not in FILTER_OPERATORS or "{" in part:
            return False
    return True


def planner_report(result):
    """Markdown lines for the report: warnings, keys, the row table and the notes. All of it is REVER."""
    out = ["", "## Week planner (every proposal below is REVER)", "", "The planner switch `Capacidade_Planeador` stays off: switch it on only after the settings and rows below are reviewed with the client. Source rows are written to `rever/` only with `--rascunhos`, inactive (`LOBA_Ativa__c` false), and never to `customMetadata/`.", ""]
    if result["warnings"]:
        out += ["### Warnings", ""] + ["- " + w for w in result["warnings"]] + [""]
    out += ["### Planner settings", ""]
    if result["keys"]:
        out += ["- `%s` = `%s`: REVER, %s" % k for k in result["keys"]]
    else:
        out.append("- None: the defaults fit what the org shows.")
    out += ["", "### Source rows (`LOBA_Fonte_Plano__mdt`)", ""]
    if result["rows"]:
        out += ["| Name | Object | Filter | Date field | Offset | Action | Order | Subject |", "| --- | --- | --- | --- | --- | --- | --- | --- |"]
        for r in result["rows"]:
            out.append("| `%s` | %s | %s | %s | %s | %s | %s | %s |" % (r["name"], r["objeto"], ("`%s`" % r["filtro"]) if r["filtro"] else "-", r["campo_data"] or "-", "-" if r["desvio"] is None else r["desvio"], r["acao"], r["ordem"], r["assunto"]))
        out += [""] + ["- `%s`: REVER, %s" % (r["name"], r["why"]) for r in result["rows"]]
    else:
        out.append("- None could be proposed.")
    return out + ["", "### What the planner reading found", ""] + result["notes"]


def row_xml(row):
    escape = lambda t: str(t).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")  # noqa: E731
    values = [("LOBA_Ativa__c", "xsd:boolean", "false"), ("LOBA_Ordem__c", "xsd:double", "%d.0" % row["ordem"]), ("LOBA_Objeto__c", "xsd:string", row["objeto"]),
              ("LOBA_Filtro__c", "xsd:string", row["filtro"]), ("LOBA_Campo_Data__c", "xsd:string", row["campo_data"]),
              ("LOBA_Desvio_Dias__c", "xsd:double", None if row["desvio"] is None else "%d.0" % row["desvio"]), ("LOBA_Acao__c", "xsd:string", row["acao"]),
              ("LOBA_Ligacao__c", "xsd:string", row["ligacao"]), ("LOBA_Local__c", "xsd:string", row["local"]), ("LOBA_Assunto__c", "xsd:string", row["assunto"]),
              ("LOBA_Motivo__c", "xsd:string", row["motivo"]), ("LOBA_Sem_Proximo_Passo__c", "xsd:boolean", "true" if row["sem_passo"] else None)]  # fmt: skip
    body = "".join('    <values>\n        <field>%s</field>\n        <value xsi:type="%s">%s</value>\n    </values>\n' % (f, t, escape(v)) for f, t, v in values if v not in (None, ""))
    return ('<?xml version="1.0" encoding="UTF-8" ?>\n<CustomMetadata\n  xmlns="http://soap.sforce.com/2006/04/metadata"\n  xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"\n'
            '  xmlns:xsd="http://www.w3.org/2001/XMLSchema"\n>\n    <label>%s</label>\n    <protected>false</protected>\n%s</CustomMetadata>\n' % (escape(row["label"]), body))


def write_rascunhos(out, result):
    """Drafts of the planner proposals, under <out>/rever/ only: a guess never goes into customMetadata/."""
    folder = os.path.join(out, "rever")
    os.makedirs(folder, exist_ok=True)
    for row in result["rows"]:
        io.open(os.path.join(folder, "LOBA_Fonte_Plano.%s.md-meta.xml" % row["name"]), "w", encoding="utf-8", newline="\n").write(row_xml(row))
    for key, value, _why in result["keys"]:
        io.open(os.path.join(folder, "LOBA_Config_Org.%s.md-meta.xml" % key), "w", encoding="utf-8", newline="\n").write(record_xml(key.replace("_", " "), value))
    return len(result["rows"]) + len(result["keys"])


def record_xml(label, value):
    escape = lambda t: t.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")  # noqa: E731
    return (
        '<?xml version="1.0" encoding="UTF-8" ?>\n<CustomMetadata\n  xmlns="http://soap.sforce.com/2006/04/metadata"\n'
        '  xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"\n  xmlns:xsd="http://www.w3.org/2001/XMLSchema"\n>\n'
        "    <label>%s</label>\n    <protected>false</protected>\n    <values>\n        <field>LOBA_Valor__c</field>\n"
        '        <value xsi:type="xsd:string">%s</value>\n    </values>\n</CustomMetadata>\n' % (escape(label[:40]), escape(value))
    )


def write(out, alias, sure, guesses, notes, planner=None, rascunhos=False):
    folder = os.path.join(out, "customMetadata")
    os.makedirs(folder, exist_ok=True)
    for key, value in sorted(sure.items()):
        path = os.path.join(folder, "LOBA_Config_Org.%s.md-meta.xml" % key)
        io.open(path, "w", encoding="utf-8", newline="\n").write(record_xml(LABELS.get(key, key.replace("_", " ")), value))
    report = [
        "# Settings proposed for the proposals agent · org `%s`" % alias,
        "",
        "Written by `scripts/produto/propor_config.py`, which only reads the org. It is a first draft: every line marked REVER is a guess a person must settle with the client's administrator, following `docs/produto/adaptar-a-um-cliente.md`. Records were written only for the %d key(s) the org answers exactly; %d key(s) were matched by name and have no record." % (len(sure), len(guesses)),
        "",
        "After reviewing: deploy the records, then run the self-check action `LOBA_AC_VerificarConfig` as an administrator and as a rep.",
        "",
    ] + notes + (planner_report(planner) if planner else [])
    if planner and rascunhos:
        write_rascunhos(out, planner)
    io.open(os.path.join(out, "proposta-de-config.md"), "w", encoding="utf-8", newline="\n").write("\n".join(report) + "\n")
    return len(sure)


def selftest():
    field = lambda name, kind, **more: dict({"name": name, "label": name, "type": kind, "custom": name.endswith("__c")}, **more)  # noqa: E731
    org = {
        "stages": [
            {"ApiName": "Prospeção", "MasterLabel": "Prospeção", "IsClosed": False, "IsWon": False},
            {"ApiName": "Ganho", "MasterLabel": "Ganho", "IsClosed": True, "IsWon": True},
            {"ApiName": "Closed Lost", "MasterLabel": "Closed Lost", "IsClosed": True, "IsWon": False},
        ],
        "record_types": [{"DeveloperName": "Projeto", "Name": "Projeto"}],
        "processes": [{"DeveloperName": "Aprovar", "State": "Active"}],
        "pages": [{"Name": "Minha_Quote"}, {"Name": "Outra"}],
        "fields": {
            "Quote": [
                field("Status", "picklist", picklistValues=[{"value": "Draft", "label": "Rascunho", "active": True}, {"value": "Enviada", "label": "Enviada ao cliente", "active": True}]),
                field("Desconto__c", "percent", updateable=True),
                field("DescontoCalculado__c", "percent", calculated=True),
                field("Falta__c", "string", calculated=True),
            ],
            "Opportunity": [field("MotivoDePerda__c", "picklist", updateable=True)],
            "Product2": [field("EmStock__c", "double"), field("StockMinimo__c", "double")],
            "OpportunityLineItem": [field("Ativo__c", "reference", referenceTo=["Asset"])],
            "Asset": [field("Estado__c", "picklist")],
        },
    }
    sure, guesses, notes = propose(org)
    failures = []

    def expect(what, got, wanted):
        if got != wanted:
            failures.append("%s: got %r, wanted %r" % (what, got, wanted))

    expect("won stage", sure.get("Etapa_Ganha"), "Ganho")
    expect("records only for exact signals", sorted(sure), ["Campo_Ativo_Linha", "Etapa_Ganha"])
    expect("standard lost stage needs no record", "Etapa_Perdida" in sure, False)
    expect("standard draft needs no record", "Estado_Proposta_Rascunho" in sure, False)
    expect("presented matched by words is a guess", guesses.get("Estado_Proposta_Apresentada"), ["Enviada"])
    expect("discount: the formula is not a candidate", guesses.get("Campo_Desconto_Proposta"), ["Desconto__c"])
    expect("missing formula", guesses.get("Campo_Falta_Proposta"), ["Falta__c"])
    expect("two stock fields are a guess", guesses.get("Campo_Stock_Produto"), ["EmStock__c", "StockMinimo__c"])
    expect("asset lookup", sure.get("Campo_Ativo_Linha"), "Ativo__c")
    expect("pdf page", guesses.get("Pagina_Pdf_Proposta"), ["Minha_Quote"])
    bare = dict(org, fields={"Opportunity": org["fields"]["Opportunity"]}, missing=["Quote", "Product2", "OpportunityLineItem", "Asset"])
    sure2, guesses2, notes2 = propose(bare)
    expect("an org without quotes still gets its stages", sure2.get("Etapa_Ganha"), "Ganho")
    expect("and the report says what is missing", any("Quote" in line and "not available" in line for line in notes2), True)
    expect("record xml", "<value xsi:type=\"xsd:string\">A &amp; B</value>" in record_xml("x", "A & B"), True)
    failures += selftest_planner(field)
    print("selftest:", "OK" if not failures else "FAILED\n  " + "\n  ".join(failures))
    return not failures


def selftest_planner(field):
    failures = []

    def expect(what, got, wanted):
        if got != wanted:
            failures.append("planner %s: got %r, wanted %r" % (what, got, wanted))

    std = lambda *names: [field(n, "string") for n in names]  # noqa: E731
    owner = field("OwnerId", "reference", filterable=True)
    hours = {"Name": "Empresa", "IsDefault": True}
    for day in WEEKDAYS:
        hours[day + "StartTime"], hours[day + "EndTime"] = ("00:00:00.000Z", "00:00:00.000Z") if day in ("Saturday", "Sunday") else ("09:00:00.000Z", "13:00:00.000Z")
    hours["FridayStartTime"] = hours["FridayEndTime"] = None
    org = {
        "record_types": [{"DeveloperName": "Projeto", "Name": "Projeto"}],
        "fields": {
            "Opportunity": [owner, field("IsClosed", "boolean"), field("CloseDate", "date"), field("Name", "string"), field("Data_Teste__c", "date"), field("Hora_Teste__c", "datetime"), field("Outra__c", "date"), field("Mais__c", "date"), field("Ultima__c", "date"),
                            dict(field("Account", "reference"), name="AccountId", relationshipName="Account", referenceTo=["Account"])],
            "Lead": [owner, field("IsConverted", "boolean"), field("Name", "string"), field("City", "string"), field("Status", "picklist", picklistValues=[{"value": "Novo", "active": True}, {"value": "Qualificado", "active": True}])],
            "Event": [owner, field("StartDateTime", "datetime"), field("Subject", "string"), dict(field("WhatId", "reference"), relationshipName="What", referenceTo=["Account", "Opportunity"]), dict(field("WhoId", "reference"), relationshipName="Who", referenceTo=["Contact", "Lead"])],
            "Account": [field("IsPersonAccount", "boolean"), field("PersonMailingCity", "string")],
            "Contact": [field("Canal_Contacto__c", "picklist", picklistValues=[{"value": "Loja", "active": True}, {"value": "Zap", "active": True}, {"value": "WhatsApp", "active": True}])],
        },
        "planner": {
            "business_hours": [hours], "holidays": 0, "holidays_ahead": 0, "accounts": 100, "geocoded": 0, "account_city": 10, "leads": 5, "lead_city": 5,
            "person_accounts": 60, "person_city": 55, "lead_statuses": [{"ApiName": "Novo", "MasterLabel": "Novo", "IsConverted": False, "IsDefault": True}, {"ApiName": "Qualificado", "MasterLabel": "Qualificado", "IsConverted": True, "IsDefault": False}],
            "lead_record_types": [], "event_subjects": ["Reunião de venda", "Reunião de venda", "Reunião"], "time_zones": [("Europe/Lisbon", 3), ("Atlantic/Azores", 1)], "unread": ["Holiday x"],
        },
    }
    result = propose_planner(org)
    names = [r["name"] for r in result["rows"]]
    keys = dict((k, v) for k, v, _ in result["keys"])
    expect("standard rows come first, a custom row follows, Quote is skipped", names[:4], ["Eventos_No_Calendario", "Fecho_A_Aproximar", "Negocios_Sem_Proximo_Passo", "Leads_Por_Contactar"])
    expect("custom date rows capped at three per object", [n for n in names if n.startswith("Opportunity_")], ["Opportunity_Data_Teste", "Opportunity_Hora_Teste", "Opportunity_Outra"])
    expect("no Quote row without Quote", any("Quote" in n or "Propostas" in n for n in names), False)
    expect("the report says why Quote was skipped", any("Propostas_A_Expirar" in n and "Quote is not available" in n for n in result["notes"]), True)
    expect("every filter is in the grammar", [r["name"] for r in result["rows"] if not check_filter(r["filtro"])], [])
    expect("lead row uses the status the org shows", next(r for r in result["rows"] if r["name"] == "Leads_Por_Contactar")["filtro"], "IsConverted = false; Status = Novo")
    expect("lead row's place", next(r for r in result["rows"] if r["name"] == "Leads_Por_Contactar")["local"], "City")
    expect("reminder row", [next(r for r in result["rows"] if r["name"] == "Eventos_No_Calendario")[k] for k in ("acao", "campo_data", "filtro")], ["Lembrete", "StartDateTime", ""])
    expect("workdays from the hours, Friday closed", keys.get("Plano_Dias"), "1;2;3;4")
    expect("slots that do not fit 09:00-13:00 are replaced", keys.get("Plano_Horas_Visita"), "09:00;10:30;12:00")
    expect("place for person accounts", keys.get("Plano_Local"), "Account.BillingCity|Account.PersonMailingCity")
    expect("channel field", keys.get("Plano_Campo_Canal"), "Canal_Contacto__c")
    expect("channel values", [keys.get("Plano_Canal_Visita"), keys.get("Plano_Canal_Mensagem")], ["Loja", None])
    text = " ".join(result["warnings"])
    for word in ("Saturday and Sunday", "no holiday", "0 of 100 accounts", "2 time zones", "Holiday x"):
        expect("warning about " + word, word in text, True)
    expect("event subjects listed", any("«Reunião de venda» 2" in n for n in result["notes"]), True)
    # a rep's filter value is never taken from a name that could break the grammar
    org["fields"]["Lead"][4] = field("Status", "picklist", picklistValues=[{"value": "A;B", "active": True}])
    org["planner"]["lead_statuses"][0]["ApiName"] = "A;B"
    expect("a status with a separator gives no lead row", "Leads_Por_Contactar" in [r["name"] for r in propose_planner(org)["rows"]], False)
    # nothing known at all: still no crash, no rows
    empty = propose_planner({"fields": {}, "record_types": []})
    expect("no planner data", (empty["rows"], empty["keys"]), ([], []))
    # drafts go under rever/ only
    import tempfile

    with tempfile.TemporaryDirectory() as folder:
        write(folder, "x", {"Etapa_Ganha": "Ganho"}, {}, ["- n"], result, rascunhos=True)
        drafts = sorted(os.listdir(os.path.join(folder, "rever")))
        expect("drafts in rever/", "LOBA_Fonte_Plano.Fecho_A_Aproximar.md-meta.xml" in drafts and "LOBA_Config_Org.Plano_Dias.md-meta.xml" in drafts, True)
        expect("only the exact record in customMetadata/", os.listdir(os.path.join(folder, "customMetadata")), ["LOBA_Config_Org.Etapa_Ganha.md-meta.xml"])
        expect("drafts are inactive", "<value xsi:type=\"xsd:boolean\">false</value>" in open(os.path.join(folder, "rever", "LOBA_Fonte_Plano.Fecho_A_Aproximar.md-meta.xml"), encoding="utf-8").read(), True)
        expect("report carries the row table", "| `Fecho_A_Aproximar` | Opportunity |" in open(os.path.join(folder, "proposta-de-config.md"), encoding="utf-8").read(), True)
        write(folder, "x", {}, {}, [], result, rascunhos=False)
    expect("developer names", developer_name("Opportunity", "Data de Teste__c"), "Opportunity_Data_de_Teste_c")
    return failures


def main():
    args = sys.argv[1:]
    if "--selftest" in args:
        sys.exit(0 if selftest() else 1)
    flag = lambda name: args[args.index(name) + 1] if name in args else None  # noqa: E731
    if not flag("--target-org") or not flag("--out"):
        raise SystemExit(__doc__)
    org = read_org(flag("--target-org"))
    sure, guesses, notes = propose(org)
    planner = propose_planner(org)
    written = write(flag("--out"), flag("--target-org"), sure, guesses, notes, planner, "--rascunhos" in args)
    print("planner: %d setting(s) and %d row(s) proposed, %d warning(s)" % (len(planner["keys"]), len(planner["rows"]), len(planner["warnings"])))
    print("written: %s (report) and %d record(s); %d key(s) to settle by hand" % (os.path.join(flag("--out"), "proposta-de-config.md"), written, len(guesses)))


if __name__ == "__main__":
    main()
