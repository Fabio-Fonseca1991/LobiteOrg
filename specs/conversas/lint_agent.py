"""Static checks for an Agent Script file with a router and subagents (plain Python 3, no dependencies).

    python -I specs/conversas/lint_agent.py <agent-file>
    python -I specs/conversas/lint_agent.py --selftest      (no files: feeds small scripts through the rules)

Exit code 1 when any rule finds something. The rules (docs/passo7/qm-router-design.md, «Definitions and the lint»):

  R1  Action definitions with the same name in different subagents are identical.
  R2  Tool bindings with the same name in different subagents differ only on the `pendente_de` line.
  R3  In a deal subagent (one that stamps, or the target of a `confirmar_*` route) every tool bound to an action stamps
      `pendente_turno`. A script without that variable is skipped: it gates its confirmations on other variables.
  R4  Each write tool that exists in the file has an `available when` with a comparison against `@variables.turno`.
  R5  No route description in the router quotes the rep's words («…» or "…").
  R6  A tool never chooses to save: a tool binding with a `modo` input binds it to a literal that is not "gravar", and
      one with a `pedido` input binds it to "".
  R6b A tool binding (reasoning.actions) of an action that has a `confirmar` input binds it to False: the model never
      holds a tool that confirms.
  R7  A script save (a `run` with modo "gravar") sits under an `if` that asks for the yes key in this turn and for
      the preview of the turn before, with no `or` in it, and takes its token from `@variables.pedido`. A `run` in a
      before_reasoning never takes its `modo` from a variable, and never leaves out the `modo` of an action that has
      one.
  R7b A `run` with `confirmar = True` sits under an `if` that asks for `@variables.<x>_pedido != ""`, for
      `@variables.<x>_turno + 1 == @variables.turno` and for a yes key (`confirmado_turno` or `sim_turno` equal to
      `turno`), with no `or` in it, and binds `pedido = @variables.<x>_pedido`. `confirmar` is always a literal.
  R8  The `pedido` output of an action definition is hidden from the model (filter_from_agent: True); so are the
      `lista` and `plano` outputs of an action that has a `confirmar` input (the candidates and the plan the script
      carries between turns; a plain listing action shows its `lista` on purpose).
  R9  A `run` outside before_reasoning (inside `reasoning.instructions`, as a callback under a tool, in
      after_reasoning) only reads: when its action has a `modo` input, the `run` binds it to one of the reading
      literals ("rever", "listar", "ver", "mostrar"), and its `pedido` is "". So the saves and the three
      request-is-the-OK actions can never run from the instructions, which are resolved again after every tool call;
      the instructions may only chain a review (the stage a proposal needs first).
  R10 The destructive actions (name, label or target matching apag, anul, elimin, remov, delet, cancel, desfaz) run with `confirmar = True` only under
      `@variables.sim_turno == @variables.turno` as a whole condition of the if, and `sim_turno` is set only in an `if` whose every alternative is a
      bare yes: sim, Sim or SIM with an optional . or ! (not "ok", not "sim, apaga").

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
# An action is destructive when its name, label or target says so (apagar, anular, eliminar, remover, delete...):
# renaming it to something else that still says so changes nothing.
DESTRUCTIVE = re.compile(r"apag|anul|elimin|remov|delet|cancel|desfaz|destr", re.IGNORECASE)
YES_KEY = "@variables.confirmado_turno == @variables.turno"
SIM_KEY = "@variables.sim_turno == @variables.turno"
ANY_YES_KEY = re.compile(r"@variables\.(confirmado_turno|sim_turno) == @variables\.turno")
BARE_YES = re.compile(r'^@system_variables\.user_input == "(?:sim|Sim|SIM)[.!]?"$')
HIDDEN_WITH_CONFIRMAR = ("pedido", "lista", "plano")
PREVIEW_TURN = "@variables.pedido_turno + 1 == @variables.turno"
READ_MODES = ('"rever"', '"listar"', '"ver"', '"mostrar"')
STAMP_TURN = "set @variables.pendente_turno"
STAMP_AREA = "set @variables.pendente_de"


def indent_of(s):
    return len(s) - len(s.lstrip(" "))


def parent_line(lines, i):
    """Index of the nearest earlier line, skipping blanks and comments, that is indented less than line i (or -1)."""
    level = indent_of(lines[i])
    for j in range(i - 1, -1, -1):
        s = lines[j].strip()
        if s and not s.startswith("#") and indent_of(lines[j]) < level:
            return j
    return -1


def run_inputs(lines, i):
    """The `with name = value` lines under the `run` at line i, as {name: value}."""
    bound = {}
    for k in range(i + 1, len(lines)):
        s = lines[k].strip()
        if not s or s.startswith("#"):
            continue
        if indent_of(lines[k]) <= indent_of(lines[i]):
            break
        m = re.match(r"^with (\w+) = (.*)$", s)
        if m:
            bound[m.group(1)] = m.group(2).strip()
    return bound


def destructive(action, defs=None):
    """True when the action's name, or its definition's label or target, says it removes something."""
    if DESTRUCTIVE.search(action):
        return True
    for body in (defs or {}).get(action, []):
        m = re.match(r'^\s*(label|target): "(.*)"\s*$', body)
        if m and DESTRUCTIVE.search(m.group(2)):
            return True
    return False


def has_input(body, name):
    """True when an action definition's body declares the input `name`."""
    inputs = False
    for line in body:
        if line.strip() == "inputs:":
            inputs = True
        elif line.strip() == "outputs:":
            inputs = False
        elif inputs and re.match(r"^\s*%s: \w+\s*$" % name, line):
            return True
    return False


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

    # R6b: a tool never holds a confirmation: every binding of an action with a `confirmar` input binds it to False
    confirms = {n for b in subagents.values() for n, body in b["defs"].items() if has_input(body, "confirmar")}
    for sub, b in subagents.items():
        for name, (header, body) in b["binds"].items():
            m = re.match(r"^@actions\.(\w+)", header)
            if not m or m.group(1) not in confirms:
                continue
            values = [re.match(r"^\s*with confirmar = (.*)$", line) for line in body]
            values = [v.group(1).strip() for v in values if v]
            if not values:
                findings.append("R6b tool %s in %s leaves confirmar to the model (bind it to False)" % (name, sub))
            for value in values:
                if value != "False":
                    findings.append("R6b tool %s in %s binds confirmar to %s, not False" % (name, sub, value))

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
                m = re.match(r"^\s*(\w+): string\s*$", line) if outputs else None
                if m and (m.group(1) == "pedido" or (m.group(1) in HIDDEN_WITH_CONFIRMAR and has_input(body, "confirmar"))):
                    field = []
                    for nxt in body[n + 1:]:
                        if indent_of(nxt) <= indent_of(line):
                            break
                        field.append(nxt.strip())
                    if "filter_from_agent: True" not in field:
                        findings.append("R8 the %s output of %s in %s is shown to the model" % (m.group(1), name, sub))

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

    # R7b and R10: a `run` with confirmar = True, and the yes that sets sim_turno
    all_defs = {n: body for b in subagents.values() for n, body in b["defs"].items()}
    for i, line in enumerate(lines):
        if not line.strip().startswith("run @actions."):
            continue
        run, action = line.strip(), line.strip()[len("run @actions."):].strip()
        bound = run_inputs(lines, i)
        confirmar = bound.get("confirmar")
        if confirmar is None:
            continue
        if confirmar not in ("True", "False"):
            findings.append("R7b line %d: %s takes confirmar from %s, not a literal" % (i + 1, run, confirmar))
            continue
        if confirmar == "False":
            continue
        p = parent_line(lines, i)
        guard = lines[p].strip() if p >= 0 else ""
        m = re.search(r'@variables\.(\w+)_pedido != ""', guard)
        x = m.group(1) if m else None
        # the if is exactly: <x>_pedido != "" and <x>_turno + 1 == turno and a yes key, each a whole condition
        conditions = [c.strip() for c in guard[3:-1].split(" and ")] if guard.startswith("if ") and guard.endswith(":") else []
        yes_keys = [c for c in conditions if ANY_YES_KEY.fullmatch(c)]
        ok = (
            x is not None
            and ('@variables.%s_pedido != ""' % x) in conditions
            and ("@variables.%s_turno + 1 == @variables.turno" % x) in conditions
            and len(yes_keys) == 1
            and len(conditions) == 3
        )
        if not ok:
            findings.append("R7b line %d: %s confirms without exactly `%s_pedido != \"\"`, the preview turn and a yes key as the conditions of its if" % (i + 1, run, x or "<x>"))
        elif " or " in guard:
            findings.append("R7b line %d: the if of %s holds an `or`: a confirmation needs every condition" % (i + 1, run))
        if x is not None and bound.get("pedido") != "@variables.%s_pedido" % x:
            findings.append("R7b line %d: %s confirms without pedido = @variables.%s_pedido" % (i + 1, run, x))
        if destructive(action, all_defs) and SIM_KEY not in conditions:
            findings.append("R10 line %d: %s deletes without %s as a condition of its if" % (i + 1, run, SIM_KEY))
    # R11: the schedule creates records from the plan held alone (it has no confirmar): its `run` sits in an if of exactly
    # `<plan> != ""`, the plan's own turn plus one and one yes key, with no `or`
    for i, line in enumerate(lines):
        if not line.strip().startswith("run @actions."):
            continue
        run, action = line.strip(), line.strip()[len("run @actions."):].strip()
        body = all_defs.get(action, [])
        schedules = has_input(body, "plano") and not has_input(body, "confirmar") and not has_input(body, "modo") and (
            "agendar" in action.lower() or any(re.match(r'^\s*target: ".*Agendar', b_) for b_ in body)
        )
        if not schedules:
            continue
        bound = run_inputs(lines, i)
        plan_var = re.fullmatch(r"@variables\.(\w+)", bound.get("plano", ""))
        p = parent_line(lines, i)
        guard = lines[p].strip() if p >= 0 else ""
        conditions = [c.strip() for c in guard[3:-1].split(" and ")] if guard.startswith("if ") and guard.endswith(":") else []
        yes_keys = [c for c in conditions if ANY_YES_KEY.fullmatch(c)]
        turns = [c for c in conditions if re.fullmatch(r"@variables\.\w+_turno \+ 1 == @variables\.turno", c)]
        ok = (
            plan_var is not None
            and (plan_var.group(0) + ' != ""') in conditions
            and len(turns) == 1
            and len(yes_keys) == 1
            and len(conditions) == 3
            and " or " not in guard
        )
        if not ok:
            findings.append("R11 line %d: %s schedules without exactly the plan held, the preview turn and one yes key as the conditions of its if (no `or`)" % (i + 1, run))
    for i, line in enumerate(lines):
        if not re.match(r"^\s*set @variables\.sim_turno = ", line):
            continue
        p = parent_line(lines, i)
        guard = lines[p].strip() if p >= 0 else ""
        if not (guard.startswith("if ") and guard.endswith(":")):
            findings.append("R10 line %d: sim_turno is set outside an if" % (i + 1))
            continue
        parts = guard[3:-1].strip().split(" or ")
        if not all(BARE_YES.match(part.strip()) for part in parts):
            findings.append("R10 line %d: sim_turno is set by an if that accepts more than a bare sim, Sim or SIM" % (i + 1))
    return findings, blocks


SELFTEST_SCRIPT = """start_agent agent_router:
    description: "x"

subagent semana:
    description: "x"

    actions:
        apagar:
            description: "x"
            inputs:
                confirmar: boolean
                    label: "Confirmar"
                pedido: string
                    label: "Pedido"
            outputs:
                sucesso: boolean
                    label: "Sucesso"
                pedido: string
                    label: "Pedido"
                    filter_from_agent: True
                lista: string
                    label: "Lista"
                    filter_from_agent: True
        agendar_semana:
            description: "x"
            target: "apex://LOBA_AC_AgendarSemana"
            inputs:
                plano: string
                    label: "Plano"
            outputs:
                sucesso: boolean
                    label: "Sucesso"
        listar:
            description: "x"
            inputs:
                periodo: string
                    label: "Periodo"
            outputs:
                lista: string
                    label: "Lista"
                    filter_from_agent: False

    before_reasoning:
        set @variables.turno = @variables.turno + 1
        if @system_variables.user_input == "sim" or @system_variables.user_input == "Sim." or @system_variables.user_input == "SIM!":
            set @variables.sim_turno = @variables.turno
        if @variables.apagar_pedido != "" and @variables.apagar_turno + 1 == @variables.turno and @variables.sim_turno == @variables.turno:
            run @actions.apagar
                with confirmar = True
                with pedido = @variables.apagar_pedido
                set @variables.apagar_pedido = ""
        if @variables.plano_semana != "" and @variables.plano_turno + 1 == @variables.turno and @variables.confirmado_turno == @variables.turno:
            run @actions.agendar_semana
                with plano = @variables.plano_semana
                set @variables.plano_semana = ""

    reasoning:
        instructions: ->
            | x
        actions:
            preparar_apagar: @actions.apagar
                description: "x"
                with confirmar = False
                with pedido = ""
"""


def selftest():
    """Each case is (name, edits to the good script, the rule that must flag it or None). Returns True when all pass."""
    import os
    import tempfile

    conf = "                with confirmar = False\n"
    def_head = "            inputs:\n                confirmar"
    target = '            target: "apex://LOBA_AC_ApagarAtividade"\n'
    lista_hidden = '                    label: "Lista"\n                    filter_from_agent: True'
    not_yes = ' and @variables.sim_turno == @variables.turno:'
    sim_if = '@variables.sim_turno == @variables.turno:'
    conf_if = '@variables.confirmado_turno == @variables.turno:'
    cases = [
        ("good script", [], None),
        ("R6b: tool binds confirmar to True", [(conf, "                with confirmar = True\n")], "R6b"),
        ("R6b: tool leaves confirmar to the model", [(conf, "                with confirmar = ...\n")], "R6b"),
        ("R6b: tool does not bind confirmar", [(conf, "")], "R6b"),
        ("R7b: no yes key", [(not_yes, ":")], "R7b"),
        ("R7b: no preview turn", [(" and @variables.apagar_turno + 1 == @variables.turno", "")], "R7b"),
        ("R7b: no pedido != empty", [('@variables.apagar_pedido != "" and ', "")], "R7b"),
        ("R7b: an or in the if", [('@variables.apagar_pedido != "" and', '@variables.x == 1 or @variables.apagar_pedido != "" and')], "R7b"),
        ("R7b: token from another variable", [("with pedido = @variables.apagar_pedido", "with pedido = @variables.outro_pedido")], "R7b"),
        ("R7b: no token", [("                with pedido = @variables.apagar_pedido\n", "")], "R7b"),
        ("R7b: confirmar from a variable", [("with confirmar = True", "with confirmar = @variables.c")], "R7b"),
        ("confirmado_turno is a fine yes key for an action that is not a delete", [("apagar", "mudar"), (sim_if, conf_if)], None),
        ("R10: delete under confirmado_turno", [(sim_if, conf_if)], "R10"),
        ("R10: anular_plano under confirmado_turno", [("apagar", "anular_plano"), (sim_if, conf_if)], "R10"),
        ("anular_plano under sim_turno", [("apagar", "anular_plano")], None),
        ("R10: sim_turno set by ok", [('"SIM!"', '"ok"')], "R10"),
        ("R10: sim_turno set by sim, apaga", [('"SIM!"', '"sim, apaga"')], "R10"),
        ("R10: sim_turno set with an and", [('== "SIM!":', '== "SIM!" and @variables.x == 1:')], "R10"),
        ("R10: sim_turno set outside an if", [("            set @variables.sim_turno", "        set @variables.sim_turno")], "R10"),
        ("R10: delete renamed eliminar, under the ok key", [("apagar", "eliminar"), (sim_if, conf_if)], "R10"),
        ("R10: delete renamed remover_atividade, under the ok key", [("apagar", "remover_atividade"), (sim_if, conf_if)], "R10"),
        ("R10: delete with a neutral name but a delete target", [("apagar", "limpar"), (def_head, target + def_head), (sim_if, conf_if)], "R10"),
        ("R7b: negated yes key", [("@variables.sim_turno == @variables.turno:", "not (@variables.sim_turno == @variables.turno):")], "R7b"),
        ("R7b: yes key altered", [("@variables.sim_turno == @variables.turno:", "@variables.sim_turno == @variables.turno + 100:")], "R7b"),
        ("R7b: preview turn altered", [("@variables.apagar_turno + 1 == @variables.turno", "@variables.apagar_turno + 1 == @variables.turno + 5")], "R7b"),
        ("R7b: an extra condition", [(not_yes, " and @variables.sim_turno == @variables.turno and @variables.x == 1:")], "R7b"),
        ("R8: pedido shown", [('                    label: "Pedido"\n                    filter_from_agent: True', '                    label: "Pedido"')], "R8"),
        ("R8: lista shown in an action with confirmar", [(lista_hidden, lista_hidden.replace("True", "False"))], "R8"),
        ("R8: plano shown in an action with confirmar", [("                lista: string\n" + lista_hidden, "                plano: string\n" + lista_hidden.replace("True", "False"))], "R8"),
        ("R8: plano hidden in an action with confirmar", [("                lista: string\n", "                plano: string\n")], None),
        ("a plain listing action shows its lista", [], None),
        ("R11: schedule without the yes key", [(" and @variables.plano_turno + 1 == @variables.turno and @variables.confirmado_turno == @variables.turno:", " and @variables.plano_turno + 1 == @variables.turno:")], "R11"),
        ("R11: schedule without the preview turn", [(" and @variables.plano_turno + 1 == @variables.turno and @variables.confirmado_turno", " and @variables.confirmado_turno")], "R11"),
        ("R11: schedule without the plan held", [('@variables.plano_semana != "" and @variables.plano_turno', "@variables.plano_turno")], "R11"),
        ("R11: schedule with an or", [("and @variables.confirmado_turno == @variables.turno:" + chr(10) + "            run @actions.agendar_semana", "or @variables.confirmado_turno == @variables.turno:" + chr(10) + "            run @actions.agendar_semana")], "R11"),
        ("R11: schedule with a plan the model wrote", [("with plano = @variables.plano_semana", 'with plano = "x"')], "R11"),
    ]
    failures = []
    for name, edits, expected in cases:
        text = SELFTEST_SCRIPT
        for old, new in edits:
            if old not in text:
                failures.append("%s: the edit %r does not apply" % (name, old))
                break
            text = text.replace(old, new)
        else:
            fd, path = tempfile.mkstemp(suffix=".agent")
            with os.fdopen(fd, "w", encoding="utf-8", newline="\n") as f:
                f.write(text)
            try:
                found, _ = lint(path)
            finally:
                os.remove(path)
            rules = {f.split()[0] for f in found}
            if expected is None and found:
                failures.append("%s: expected no finding, got %s" % (name, found))
            if expected is not None and expected not in rules:
                failures.append("%s: expected %s, got %s" % (name, expected, found or "nothing"))
    for f in failures:
        print("FAIL " + f)
    print("selftest: %d case(s), %d failure(s)" % (len(cases), len(failures)))
    return not failures


def main(argv):
    if len(argv) == 2 and argv[1] == "--selftest":
        return 0 if selftest() else 1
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
