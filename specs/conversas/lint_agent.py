"""Static checks for an Agent Script file with a router and subagents (plain Python 3, no dependencies).

    python -I specs/conversas/lint_agent.py <agent-file>

Exit code 1 when any rule finds something. The rules (docs/passo7/qm-router-design.md, «Definitions and the lint»):

  R1  Action definitions with the same name in different subagents are identical.
  R2  Tool bindings with the same name in different subagents differ only on the `pendente_de` line.
  R3  In a deal subagent (one that stamps, or the target of a `confirmar_*` route) every tool bound to an action stamps
      `pendente_turno`.
  R4  Each write tool that exists in the file has an `available when` with a comparison against `@variables.turno`.
  R5  No route description in the router quotes the rep's words («…» or "…").

The parser is line-based and relies on the file's indentation (4 spaces per level): blocks at column 0, a subagent's
action definitions under `    actions:` (entries at 8), its tool bindings under `        actions:` of `    reasoning:`
(entries at 12, their lines at 16).
"""
import re
import sys

WRITE_TOOLS = (
    "guardar_necessidades", "gravar_produtos", "criar_proposta", "validar_proposta", "submeter_aprovacao",
    "retirar_aprovacao", "registar_resposta", "registar_pagamento", "mudar_fase", "gerar_pdf", "resumir_reunioes",
)  # fmt: skip
STAMP_TURN = "set @variables.pendente_turno"
STAMP_AREA = "set @variables.pendente_de"


def indent_of(s):
    return len(s) - len(s.lstrip(" "))


def parse(path):
    """Return {block name: {"kind": "start_agent"|"subagent", "defs": {name: body}, "binds": {name: (header, body)}}}."""
    lines = open(path, encoding="utf-8").read().splitlines()
    blocks = {}
    current = None
    i = 0
    while i < len(lines):
        s = lines[i]
        m = re.match(r"^(start_agent|subagent) (\w+):\s*$", s)
        if m:
            current = {"kind": m.group(1), "defs": {}, "binds": {}}
            blocks[m.group(2)] = current
            i += 1
            continue
        if current is None:
            i += 1
            continue
        if s == "    actions:":  # the definitions
            i += 1
            while i < len(lines) and (lines[i] == "" or indent_of(lines[i]) >= 8):
                m = re.match(r"^        (\w+):\s*$", lines[i])
                if not m:
                    i += 1
                    continue
                name, body = m.group(1), []
                i += 1
                while i < len(lines) and (lines[i] == "" or indent_of(lines[i]) >= 12):
                    body.append(lines[i])
                    i += 1
                while body and body[-1] == "":
                    body.pop()
                current["defs"][name] = body
            continue
        if s == "    reasoning:":
            i += 1
            while i < len(lines) and (lines[i] == "" or indent_of(lines[i]) >= 8):
                if lines[i] != "        actions:":
                    i += 1
                    continue
                i += 1
                while i < len(lines) and (lines[i] == "" or indent_of(lines[i]) >= 12):
                    m = re.match(r"^            (\w+): (@\S+.*)$", lines[i])
                    if not m:
                        i += 1
                        continue
                    name, header, body = m.group(1), m.group(2), []
                    i += 1
                    while i < len(lines) and (lines[i] == "" or indent_of(lines[i]) >= 16):
                        body.append(lines[i])
                        i += 1
                    while body and body[-1] == "":
                        body.pop()
                    current["binds"][name] = (header, body)
            continue
        i += 1
    return blocks


def stripped(body):
    """A binding's body without comment-only lines and without the pendente_de line."""
    return [s for s in body if not s.strip().startswith("#") and not s.strip().startswith(STAMP_AREA)]


def lint(path):
    blocks = parse(path)
    findings = []
    subagents = {n: b for n, b in blocks.items() if b["kind"] == "subagent"}
    routers = {n: b for n, b in blocks.items() if b["kind"] == "start_agent"}

    # R1: same-name definitions are identical
    seen = {}
    for sub, b in subagents.items():
        for name, body in b["defs"].items():
            if name in seen and seen[name][1] != body:
                findings.append("R1 definition %s differs between %s and %s" % (name, seen[name][0], sub))
            seen.setdefault(name, (sub, body))

    # R2: same-name tool bindings differ only on the pendente_de line
    seen = {}
    for sub, b in subagents.items():
        for name, (header, body) in b["binds"].items():
            if not header.startswith("@actions."):
                continue
            key = [header] + stripped(body)
            if name in seen and seen[name][1] != key:
                findings.append("R2 binding %s differs between %s and %s beyond the %s line" % (name, seen[name][0], sub, "pendente_de"))
            seen.setdefault(name, (sub, key))

    # R3: every action tool of a deal subagent stamps pendente_turno
    deal = set()
    for r in routers.values():
        for name, (header, _) in r["binds"].items():
            m = re.match(r"^@utils\.transition to @subagent\.(\w+)", header)
            if m and name.startswith("confirmar_"):
                deal.add(m.group(1))
    for sub, b in subagents.items():
        if any(STAMP_TURN in " ".join(body) for _, body in b["binds"].values()):
            deal.add(sub)
    for sub in sorted(deal):
        if sub not in subagents:
            findings.append("R3 route points to %s, which is not a subagent" % sub)
            continue
        for name, (header, body) in subagents[sub]["binds"].items():
            if header.startswith("@actions.") and not any(s.strip().startswith(STAMP_TURN) for s in body):
                findings.append("R3 %s in %s does not stamp pendente_turno" % (name, sub))

    # R4: each write tool has an available-when comparison against turno
    for sub, b in subagents.items():
        for name in WRITE_TOOLS:
            if name not in b["binds"]:
                continue
            gates = [s for s in b["binds"][name][1] if s.strip().startswith("available when")]
            if not any("@variables.turno" in g and ("<" in g or "==" in g) for g in gates):
                findings.append("R4 write tool %s in %s has no turn comparison in its available when" % (name, sub))

    # R5: no quotation in a route description of a router
    for rname, r in routers.items():
        for name, (header, body) in r["binds"].items():
            if not header.startswith("@utils.transition"):
                continue
            for s in body:
                m = re.match(r'^\s*description: "(.*)"\s*$', s)
                if m and (re.search(r"«[^»]*»", m.group(1)) or '"' in m.group(1) or "“" in m.group(1)):
                    findings.append("R5 route %s of %s quotes words in its description" % (name, rname))
    return findings, blocks


def main(argv):
    if len(argv) != 2:
        print(__doc__)
        return 2
    findings, blocks = lint(argv[1])
    subs = [n for n, b in blocks.items() if b["kind"] == "subagent"]
    print("%s: %d subagents (%s)" % (argv[1], len(subs), ", ".join(subs)))
    for f in findings:
        print("FINDING " + f)
    print("%d finding(s)" % len(findings))
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
