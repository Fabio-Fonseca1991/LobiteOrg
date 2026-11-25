"""Reads a client's org and writes a first draft of its settings for the proposals agent, for a person to review.

It only reads (queries and describes through the `sf` CLI). It writes two things into <out>:
  proposta-de-config.md      what it found in the org, what it proposes for each key and why, and what a person
                             must decide (every guess is marked REVER).
  customMetadata/*.md-meta.xml   one LOBA_Config_Org record per key the org answers exactly (a stage's own
                             won and lost flags, the one lookup to Asset on the deal's line). A match by the
                             words of a field's name is a guess, even when it is the only one: guesses are
                             NOT written as records, they stay in the report.

Usage (from the product's repo root, with python -I):
  propor_config.py --target-org <alias> --out <folder>
  propor_config.py --selftest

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
    return {
        "missing": missing,
        "stages": query("SELECT ApiName, MasterLabel, IsClosed, IsWon FROM OpportunityStage WHERE IsActive = true ORDER BY SortOrder"),
        "record_types": query("SELECT DeveloperName, Name FROM RecordType WHERE SobjectType = 'Opportunity' AND IsActive = true ORDER BY Name"),
        "processes": query("SELECT DeveloperName, State FROM ProcessDefinition WHERE TableEnumOrId = 'Quote'"),
        "pages": query("SELECT Name FROM ApexPage WHERE NamespacePrefix = null ORDER BY Name"),
        "fields": fields,
    }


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


def record_xml(label, value):
    escape = lambda t: t.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")  # noqa: E731
    return (
        '<?xml version="1.0" encoding="UTF-8" ?>\n<CustomMetadata\n  xmlns="http://soap.sforce.com/2006/04/metadata"\n'
        '  xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"\n  xmlns:xsd="http://www.w3.org/2001/XMLSchema"\n>\n'
        "    <label>%s</label>\n    <protected>false</protected>\n    <values>\n        <field>LOBA_Valor__c</field>\n"
        '        <value xsi:type="xsd:string">%s</value>\n    </values>\n</CustomMetadata>\n' % (escape(label[:40]), escape(value))
    )


def write(out, alias, sure, guesses, notes):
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
    ] + notes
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
        "record_types": [{"DeveloperName": "Frota", "Name": "Frota"}],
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
    print("selftest:", "OK" if not failures else "FAILED\n  " + "\n  ".join(failures))
    return not failures


def main():
    args = sys.argv[1:]
    if "--selftest" in args:
        sys.exit(0 if selftest() else 1)
    flag = lambda name: args[args.index(name) + 1] if name in args else None  # noqa: E731
    if not flag("--target-org") or not flag("--out"):
        raise SystemExit(__doc__)
    sure, guesses, notes = propose(read_org(flag("--target-org")))
    written = write(flag("--out"), flag("--target-org"), sure, guesses, notes)
    print("written: %s (report) and %d record(s); %d key(s) to settle by hand" % (os.path.join(flag("--out"), "proposta-de-config.md"), written, len(guesses)))


if __name__ == "__main__":
    main()
