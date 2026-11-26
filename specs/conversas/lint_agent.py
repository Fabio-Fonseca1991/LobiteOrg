"""Static checks for an Agent Script file with a router and subagents (plain Python 3, no dependencies).

    python -I specs/conversas/lint_agent.py <agent-file>

Exit code 1 when any rule finds something. The rules (docs/passo7/qm-router-design.md, «Definitions and the lint»):

  R1  Action definitions with the same name in different subagents are identical.
  R2  Tool bindings with the same name in different subagents differ only on the `pendente_de` line.
  R3  In a deal subagent (one that stamps, or the target of a `confirmar_*` route) every tool bound to an action stamps
      `pendente_turno`. A script without that variable is skipped: it gates its confirmations on other variables.
  R4  Each write tool that exists in the file has an `available when` with a comparison against `@variables.turno`.
  R5  No route description in the router quotes the rep's words («…» or "…").
  R6  A tool never chooses to save: a tool binding with a `modo` input binds it to a literal that is not "gravar", and
      one with a `pedido` input binds it to "".
  R7  A script save (a `run` with modo "gravar") sits under an `if` that asks for the yes key in this turn and for
      the preview of the turn before, with no `or` in it, and takes its token from `@variables.pedido`. A `run` in a
      before_reasoning never takes its `modo` from a variable, and never leaves out the `modo` of an action that has
      one.
  R8  The `pedido` output of an action definition is hidden from the model (filter_from_agent: True).
  R9  A `run` outside before_reasoning (inside `reasoning.instructions`, as a callback under a tool, in
      after_reasoning) only reads: when its action has a `modo` input, the `run` binds it to one of the reading
      literals ("rever", "listar", "ver", "mostrar"), and its `pedido` is "". So the saves and the three
      request-is-the-OK actions can never run from the instructions, which are resolved again after every tool call;
      the instructions may only chain a review (the stage a proposal needs first).

The parser is line-based and relies on the file's indentation (4 spaces per level): blocks at column 0, a subagent's
action definitions under `    actions:` (entries at 8), its tool bindings under `        actions:` of `    reasoning:`
(entries at 12, their lines at 16).
"""
import re
import sys

WRITE_TOOLS = (
    "guardar_necessidades", "gravar_produtos", "criar_proposta", "validar_proposta", "submeter_aprovacao",
    "retirar_aprovacao", "registar_resposta", "registar_pagamento", "mudar_fase", "gerar_pdf", "resumir_reunioes",
    "enviar_aprovacao",
)  # fmt: skip
YES_KEY = "@variables.confirmado_turno == @variables.turno"
PREVIEW_TURN = "@variables.pedido_turno + 1 == @variables.turno"
READ_MODES = ('"rever"', '"listar"', '"ver"', '"mostrar"')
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

    # R3: every action tool of a deal subagent stamps pendente_turno. Only in a script that has that variable: the
    # sales assistant offers its confirmar_* routes on its own turn variables (registo_turno, reagendar_turno).
    uses_pending = "pendente_turno" in open(path, encoding="utf-8").read()
    deal = set()
    for r in routers.values():
        for name, (header, _) in r["binds"].items():
            m = re.match(r"^@utils\.transition to @subagent\.(\w+)", header)
            if m and name.startswith("confirmar_") and uses_pending:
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

    # R6: a tool never chooses to save
    for sub, b in subagents.items():
        for name, (header, body) in b["binds"].items():
            for line in body:
                m = re.match(r"^\s*with (modo|pedido) = (.*)$", line)
                if not m:
                    continue
                key, value = m.group(1), m.group(2).strip()
                if key == "modo" and (not re.match(r'^"[^"]*"$', value) or value == '"gravar"'):
                    findings.append("R6 tool %s in %s lets the model choose the mode, or saves (modo = %s)" % (name, sub, value))
                if key == "pedido" and value != '""':
                    findings.append("R6 tool %s in %s passes a token (pedido = %s)" % (name, sub, value))

    # R7: a script save is behind the yes key and the preview of the turn before
    lines = open(path, encoding="utf-8").read().splitlines()
    for i, line in enumerate(lines):
        if not re.match(r'^\s*with modo = "gravar"\s*$', line):
            continue
        j = i
        while j >= 0 and not lines[j].strip().startswith("run @actions."):
            j -= 1
        run = lines[j].strip() if j >= 0 else "?"
        k = j - 1
        while k >= 0 and (lines[k].strip() == "" or lines[k].strip().startswith("#")):
            k -= 1
        guard = lines[k].strip() if k >= 0 else ""
        end = i
        while end + 1 < len(lines) and indent_of(lines[end + 1]) >= indent_of(line) and lines[end + 1].strip():
            end += 1
        body = lines[j:end + 1]
        if not guard.startswith("if ") or YES_KEY not in guard or PREVIEW_TURN not in guard:
            findings.append("R7 line %d: %s saves without the yes key and the preview turn in its if" % (i + 1, run))
        elif " or " in guard:
            findings.append("R7 line %d: the if of %s holds an `or`: a save needs the yes key AND the preview turn" % (i + 1, run))
        if not any(s.strip() == "with pedido = @variables.pedido" for s in body):
            findings.append("R7 line %d: %s saves without the token of the preview" % (i + 1, run))

    # R8: the token never reaches the model
    for sub, b in subagents.items():
        for name, body in b["defs"].items():
            outputs = False
            for n, line in enumerate(body):
                if line.strip() == "outputs:":
                    outputs = True
                if outputs and re.match(r"^\s*pedido: string\s*$", line):
                    field = []
                    for nxt in body[n + 1:]:
                        if indent_of(nxt) <= indent_of(line):
                            break
                        field.append(nxt.strip())
                    if "filter_from_agent: True" not in field:
                        findings.append("R8 the pedido output of %s in %s is shown to the model" % (name, sub))

    # R9 (and the rest of R7): every `run`, by where it sits. The section is found by walking up the lines of
    # smaller indentation, skipping comments, so a stray comment line cannot hide a block.
    has_modo = set()
    for b in subagents.values():
        for name, body in b["defs"].items():
            inputs = False
            for line in body:
                if line.strip() == "inputs:":
                    inputs = True
                elif line.strip() == "outputs:":
                    inputs = False
                elif inputs and re.match(r"^\s*modo: \w+\s*$", line):
                    has_modo.add(name)
    for i, line in enumerate(lines):
        if not line.strip().startswith("run @actions."):
            continue
        run, action, level, section = line.strip(), line.strip()[len("run @actions."):].strip(), indent_of(line), "unknown"
        for j in range(i - 1, -1, -1):
            s = lines[j].strip()
            if not s or s.startswith("#") or indent_of(lines[j]) >= level:
                continue
            level = indent_of(lines[j])
            if s.startswith("before_reasoning:"):
                section = "before_reasoning"
            elif s.startswith("after_reasoning:"):
                section = "after_reasoning"
            elif s.startswith("instructions:"):
                section = "the instructions"
            elif re.match(r"^[\w{}]+: @actions\.", s):
                section = "a tool's callback"
            if section != "unknown" or level == 0:
                break
        bound = {}
        for k in range(i + 1, len(lines)):
            s = lines[k].strip()
            if not s or s.startswith("#"):
                continue
            if indent_of(lines[k]) <= indent_of(line):
                break
            m = re.match(r"^with (\w+) = (.*)$", s)
            if m:
                bound[m.group(1)] = m.group(2).strip()
        modo = bound.get("modo")
        if section == "before_reasoning":
            if modo is not None and not re.match(r'^"[^"]*"$', modo):
                findings.append("R7 line %d: %s takes its mode from a variable (modo = %s)" % (i + 1, run, modo))
            if modo is None and action in has_modo:
                findings.append("R7 line %d: %s leaves out the modo of an action that has one" % (i + 1, run))
            continue
        if modo is None and action in has_modo:
            findings.append("R9 line %d: %s in %s leaves out the modo of an action that has one" % (i + 1, run, section))
        if modo is not None and modo not in READ_MODES:
            findings.append("R9 line %d: %s in %s does more than read (modo = %s)" % (i + 1, run, section, modo))
        if "pedido" in bound and bound["pedido"] != '""':
            findings.append("R9 line %d: %s in %s passes a token (pedido = %s)" % (i + 1, run, section, bound["pedido"]))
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
