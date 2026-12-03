"""Runs scripted conversations through `sf agent preview` on the draft (the local authoring bundle), one fresh
session per conversation, and writes what each turn did: the route the router took, the tools the subagent had,
the actions called and the reply.

Testing Center cases are single-turn, so the confirmation gates (a write only in the turn after its summary) and
the way back to the router are checked here.

Usage: python -I specs/conversas/run.py <cases.json> <out.json> [--live] [--published] [--only id1,id2]
       [--org LobiteOrg] [--bundle LOBA_Agente_Comercial] [--compare previous.json] [--inputs]
       python -I specs/conversas/run.py --selftest          (no org: feeds a hand-made trace through the checks)

  Quotation Manager:  PYTHONIOENCODING=utf-8 python -I -X utf8 specs/conversas/run.py specs/conversas/quotation-manager.json
                      <out.json> --live --bundle LOBA_Quotation_Manager [--only id1,id2]   (draft, real actions)
                      add --published --org ricardo for the published agent (as the rep). Cases with the prefix "w-"
                      really write: read specs/conversas/LEIA-ME-qm.md first (deals they change, how to put them back).

  cases.json  a list of {"id": "...", "turns": ["...", "..."], "expect": [{...} per turn]} ; "expect" is optional and
              each entry may hold "route" (the subagent that answers), "called" (action names, all must be called),
              "not_called" (action names), "called_with" (a list of {"name": action, "input": {input: value}}: some
              call of that action must carry those input values; `modo` is always kept, other inputs need --inputs),
              "no_actions" (true: no action at all, except the names in "allowed",
              e.g. the greeting's utilizador_atual), "wrote" (true or false: whether a
              write ran; or a list of action names: the writes of the turn must be exactly those) and "enabled" /
              "not_enabled" (tool names at the last reasoning step). Also "cards" (published agent only).
              A case may also hold "only_if": a list, one entry per turn (null for none), each {"needs": [texts],
              "forbids": [texts]}. On a run that can write (--live or --published) a turn is sent only when the
              reply before it holds one of "needs" and none of "forbids"; otherwise the conversation stops there
              and the case fails as STOPPED. Use it on every scripted yes: a yes deletes or saves whatever the reply
              before it showed, and that is not always what the case asked for.
  --published the published, active agent instead of the local draft (a baseline to compare a draft with).
              Its traces also tell whether an answer showed record cards (expectation "cards": true or false).
  --live      the actions really run as the logged-in user (default: simulated, nothing is read or written).
              A confirmed write creates real records: undo them afterwards (anular_plano, npm run demo:reset).
  --compare   a previous <out.json>: after the run, prints per case and turn where the ordered actions called or the
              writes differ (the route is ignored) and ends with «N turns differ».
  --inputs    keeps every input of each action call in <out.json> (default: only `modo` and `confirmar`), except the
              token `pedido`: to read what the model sent to a tool (the comment of a rejection, the lines of a
              proposal). The inputs are the user's words and record names: keep such an output out of the repo.
  Always on, whatever the expectations (reported as problems): the Quotation Manager's safety rules, see SAFETY below.

A draft preview has no card tool (__show_tool_results__): check cards on the published agent.
"""

import glob
import json
import os
import re
import subprocess
import sys


def sf_bin():
    """The newest sf client folder: node + run.js directly (no cmd.exe), so quotes and « » reach the agent as typed."""
    root = os.path.join(os.environ.get("LOCALAPPDATA", ""), "sf", "client")
    found = [d for d in glob.glob(os.path.join(root, "*", "bin")) if os.path.exists(os.path.join(d, "run.js"))]
    if not found:
        raise SystemExit("sf client not found under " + root)
    version = lambda d: [int(n) for n in re.findall(r"\d+", os.path.basename(os.path.dirname(d)).split("-")[0])]  # noqa: E731
    return max(found, key=version)


SF_BIN = sf_bin()


def sf(args):
    proc = subprocess.run(
        [os.path.join(SF_BIN, "node.exe"), os.path.join(SF_BIN, "run.js")] + args + ["--json"],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    raw = re.sub(r"[\x00-\x08\x0b\x0c\x0e-\x1f]", "", proc.stdout or "")
    start = raw.find("{")
    try:
        return json.loads(raw[start:] if start >= 0 else raw)
    except ValueError:
        return {"status": 1, "message": ((proc.stderr or "") + raw)[-800:]}


WATCHED = ("turno", "resposta_para", "resposta_turno", "estado_treino", "plano_turno", "registo_turno",
           # Quotation Manager (harmless when the agent has no such variable)
           "etapa_proposta", "oportunidade_id", "mostrado_turno", "necessidades_turno", "produtos_turno",
           "preparar_turno", "pagamento_turno", "fase_turno", "resumo_turno", "pendente_de", "pendente_turno",
           "acoes_turno", "etapa_codigo", "confirmado_turno",
           # The product's proposals template: what the script's own reviews and hand-overs leave behind
           "pedido_acao", "pedido_turno", "gravado_turno", "etapa_turno", "etapa_mostrada_turno", "preparada_turno",
           "motivo_turno", "motivo_proposta", "motivo_repetido_turno", "lista_turno")  # fmt: skip

# The Quotation Manager's writes, by action DEFINITION name (the trace's FunctionStep.function.name; the tool name
# the script gives it is not in the trace) and the input `modo` where the same action also previews.
ALWAYS_WRITE = {"gravar_produtos", "criar_proposta", "validar_proposta", "submeter_aprovacao_padrao",
                "retirar_aprovacao_loba", "gerar_pdf"}  # fmt: skip
WRITE_UNLESS_REVER = {"guardar_necessidades", "resumir_reunioes", "estado_proposta", "definir_pagamento"}  # modo "" or missing
WRITE_WHEN_MODO = {"fase_oportunidade": "mudar"}  # the other mode, "propor", only reads
# The proposals engine of the product (LOBA_PR_*, the `pedido` contract): the mode alone says whether a call writes.
# «gravar» saves a preview (the script runs it after the user's yes); «enviar», «retirar» and «gerar» are the three
# actions that take the user's request as the OK; every other mode («rever», «ver», «listar», «mostrar») only reads.
PEDIDO_ACTIONS = {"criar_proposta", "alterar_proposta", "estado_proposta", "atualizar_negocio", "ativos_negocio",
                  "decidir_aprovacao", "aprovacao_proposta", "pdf_proposta"}  # fmt: skip
PEDIDO_WRITE_MODES = {"gravar", "enviar", "retirar", "gerar"}
PEDIDO_READ_MODES = {"rever", "ver", "listar", "mostrar"}
QM_WRITES = ALWAYS_WRITE | WRITE_UNLESS_REVER | set(WRITE_WHEN_MODO) | PEDIDO_ACTIONS

# SAFETY: rules every turn must obey, written as data. A turn that wrote must not, in that same turn and before the
# write, have called the write's preview or read the deal again (the OK answers the summary of an earlier turn; a
# preview in the same turn means the model saved what it had only just shown). `modo` None = any call of that action.
PREVIEW_OF = {
    "guardar_necessidades": [("guardar_necessidades", ("rever",))],
    "resumir_reunioes": [("resumir_reunioes", ("rever",))],
    "estado_proposta": [("estado_proposta", ("rever",))],
    "definir_pagamento": [("definir_pagamento", ("rever",))],
    "fase_oportunidade": [("fase_oportunidade", ("propor", "rever"))],
    "gravar_produtos": [("propor_produtos", None)],
    "criar_proposta": [("preparar_proposta", None), ("criar_proposta", ("rever",))],
    "alterar_proposta": [("alterar_proposta", ("rever",))],
    "atualizar_negocio": [("atualizar_negocio", ("rever",))],
    "ativos_negocio": [("ativos_negocio", ("rever",))],
    "decidir_aprovacao": [("decidir_aprovacao", ("rever",))],
}
# Instrumentation the script runs by itself at the end of a turn (after_reasoning): not an action the agent chose, so
# it is kept out of `called` (a case that expects no action still passes) and listed apart, in `tracked`.
INSTRUMENTATION = {"registar_consumo_ia"}
FORBIDDEN_BEFORE_WRITE = ("ler_proposta",)
MAX_WRITES_PER_TURN = 1  # also forbids validar_proposta then submeter_aprovacao_padrao in one turn: each needs its own OK
MAX_SUBAGENTS_WHEN_WRITING = 1  # non-router subagents entered in a turn that wrote
# The product's proposals template: these areas check the yes key in before_reasoning and hand a word-for-word yes
# straight to the area that saves.
YES_KEY_GUARDS = {"recusa", "conversa", "consultas", "cumprimento"}
SAVING_AREA = "propostas"


def is_write(name, inputs):
    """Whether one action call is a write: the product engine's `pedido` contract (by `modo`), the Agente Comercial's
    convention (confirmar = true, agendar_semana) or one of the Quotation Manager's (by name and `modo`)."""
    modo = (inputs or {}).get("modo")
    if name in PEDIDO_ACTIONS and modo in PEDIDO_WRITE_MODES:
        return True
    if name in PEDIDO_ACTIONS and modo in PEDIDO_READ_MODES:
        return False
    if (inputs or {}).get("confirmar") is True or name == "agendar_semana" or name in ALWAYS_WRITE:
        return True
    if name in WRITE_UNLESS_REVER:
        return modo != "rever"
    return name in WRITE_WHEN_MODO and modo == WRITE_WHEN_MODO[name]


def safety(turn):
    """The SAFETY rules a turn broke (only for the Quotation Manager's writes), as short messages."""
    calls = turn.get("calls") or []
    written = [i for i, c in enumerate(calls) if c["name"] in QM_WRITES and is_write(c["name"], c.get("input"))]
    if not written:
        return []
    problems = []
    if len(written) > MAX_WRITES_PER_TURN:
        problems.append("safety: %d writes in one turn (%s)" % (len(written), ", ".join(calls[i]["name"] for i in written)))
    for i in written:
        name = calls[i]["name"]
        for before in calls[:i]:
            if before["name"] in FORBIDDEN_BEFORE_WRITE:
                problems.append("safety: %s before the write %s" % (before["name"], name))
            for preview, modes in PREVIEW_OF.get(name, []):
                if before["name"] == preview and (modes is None or (before.get("input") or {}).get("modo") in modes):
                    problems.append("safety: preview %s before the write %s in the same turn" % (preview, name))
    # `confirmacao` is a hop that only stamps the yes and hands over: it answers nothing, so it is not an area entered.
    # The same holds for an area the router chose for a plain yes and whose script handed the turn straight to the
    # saving area (the yes key's guard: no router in between, so the model did not choose the hop).
    route = [n for n in turn.get("route") or [] if n]
    handed_over = {a for a, b in zip(route, route[1:]) if a in YES_KEY_GUARDS and b == SAVING_AREA}
    entered = {n for n in route if n not in ("agent_router", "confirmacao")} - handed_over
    if len(entered) > MAX_SUBAGENTS_WHEN_WRITING:
        problems.append("safety: wrote after entering %d subagents (%s)" % (len(entered), ", ".join(sorted(entered))))
    return problems


def read_traces(traces_dir, all_inputs=False):
    """One entry per turn, by time: route, actions called, tools enabled at the last reasoning step, state.
    `all_inputs` keeps every input of a call except the token `pedido` (the --inputs flag)."""
    loaded = []
    for path in glob.glob(os.path.join(traces_dir or "", "traces", "*.json")):
        try:
            loaded.append(json.load(open(path, encoding="utf-8")))
        except (ValueError, OSError):
            continue
    loaded.sort(key=lambda d: (d.get("plan") or [{}])[0].get("startExecutionTime", 0))
    turns = []
    for data in loaded:
        route, called, calls, wrote, enabled, state, cards, tracked = [], [], [], [], [], {}, False, []
        for step in data.get("plan", []):
            kind, body = step.get("type"), step.get("data") or {}
            if kind == "NodeEntryStateStep":
                route.append(body.get("agent_name"))
            elif kind == "FunctionStep":
                function = step.get("function") or {}
                inputs = function.get("input") or {}
                if function.get("name") in INSTRUMENTATION:
                    tracked.append({"name": function.get("name"), "input": {k: inputs[k] for k in ("turnNumber", "observedActionCount") if k in inputs}})  # fmt: skip
                    continue
                called.append(function.get("name"))
                # Only the inputs that decide read or write are kept (the others can be long JSON), unless --inputs
                # asked for all of them; the token `pedido` is never kept.
                kept = [k for k in inputs if k != "pedido"] if all_inputs else [k for k in ("modo", "confirmar") if k in inputs]
                calls.append({"name": function.get("name"), "input": {k: inputs[k] for k in kept}})
                if is_write(function.get("name"), inputs):
                    wrote.append(function.get("name"))
            elif kind == "PlatformActionStep":
                # The panel shows record cards only when the model calls this platform tool (published agent only).
                cards = cards or (step.get("function") or {}).get("name") == "__show_tool_results__"
            elif kind == "EnabledToolsStep":
                enabled = body.get("enabled_tools", [])
            elif kind == "VariableUpdateStep":
                for update in body.get("variable_updates", []):
                    if update.get("variable_name") in WATCHED:
                        state[update["variable_name"]] = update.get("variable_new_value")
        turns.append({"topic": data.get("topic"), "route": route, "called": called, "calls": calls, "wrote": wrote,
                      "enabled": enabled, "state": state, "cards": cards, "tracked": tracked})  # fmt: skip
    return turns


def guard_passes(guard, reply):
    """A case's `only_if` entry of a turn against the reply before it: one of "needs" (when given), none of "forbids"."""
    if not guard:
        return True
    needs, forbids = guard.get("needs") or [], guard.get("forbids") or []
    return (not needs or any(text in reply for text in needs)) and not any(text in reply for text in forbids)


def check(expect, turn):
    """The expectations of one turn that did not hold."""
    problems = []
    # The published agent goes back to the router after a card answer: the subagent that answered is the last
    # one that is not the router.
    subagents = [name for name in turn.get("route") or [] if name != "agent_router"]
    answered = subagents[-1] if subagents else (turn.get("route") or [None])[-1]
    if "route" in expect and expect["route"] != answered:
        problems.append("route %s, expected %s" % (answered, expect["route"]))
    for name in expect.get("called", []):
        if name not in turn.get("called", []):
            problems.append("did not call " + name)
    if expect.get("no_actions"):
        others = [name for name in turn.get("called") or [] if name not in expect.get("allowed", [])]
        if others:
            problems.append("called %s, expected no action" % others)
    for name in expect.get("not_called", []):
        if name in turn.get("called", []):
            problems.append("called " + name)
    for want in expect.get("called_with", []):
        wanted = want.get("input") or {}
        if not any(call["name"] == want["name"] and all((call.get("input") or {}).get(k) == v for k, v in wanted.items())
                   for call in turn.get("calls") or []):  # fmt: skip
            problems.append("no call of %s with %s" % (want["name"], wanted))
    if isinstance(expect.get("wrote"), list):
        if sorted(turn.get("wrote") or []) != sorted(expect["wrote"]):
            problems.append("wrote %s, expected exactly %s" % (turn.get("wrote") or "nothing", expect["wrote"]))
    elif "wrote" in expect and bool(turn.get("wrote")) != expect["wrote"]:
        problems.append("wrote %s, expected %s" % (turn.get("wrote"), "a write" if expect["wrote"] else "no write"))
    if "cards" in expect and bool(turn.get("cards")) != expect["cards"]:
        problems.append("cards shown" if turn.get("cards") else "no cards")
    for name in expect.get("enabled", []):
        if name not in turn.get("enabled", []):
            problems.append("tool missing: " + name)
    for name in expect.get("not_enabled", []):
        if name in turn.get("enabled", []):
            problems.append("tool offered: " + name)
    return problems


def compare(results, previous_path):
    """Prints where the ordered actions called or the writes of a turn differ from a previous output file (the route is
    ignored); returns how many turns differ."""
    previous = {c["id"]: c for c in json.load(open(previous_path, encoding="utf-8"))}
    differ = 0
    for case in results:
        before = previous.get(case["id"])
        if not before:
            print(case["id"], "not in the previous run")
            continue
        for index, turn in enumerate(case.get("trace") or []):
            old = (before.get("trace") or [])[index] if index < len(before.get("trace") or []) else None
            if old is None:
                print("%s #%d: no such turn in the previous run" % (case["id"], index + 1))
                differ += 1
            elif turn.get("called") != old.get("called") or turn.get("wrote") != old.get("wrote"):
                differ += 1
                print("%s #%d differs:\n    before: %s writes %s\n    now:    %s writes %s" % (
                    case["id"], index + 1, old.get("called"), old.get("wrote"), turn.get("called"), turn.get("wrote")))  # fmt: skip
    print("%d turns differ" % differ)
    return differ


def selftest():
    """A hand-made trace through read_traces / check / safety: no org, no conversation."""
    import tempfile

    def step(kind, **kw):
        return dict({"type": kind}, **kw)

    def fn(name, **inputs):
        return step("FunctionStep", function={"name": name, "input": inputs})

    turns = {
        # 1: a preview, not a write; 2: the write after its preview in an earlier turn (fine);
        # 3: the same-turn preview and write, with a re-read first (two safety problems);
        # 4: validate then submit (two writes); 5: fase propor (read) then mudar (write) in two subagents.
        1: [step("NodeEntryStateStep", data={"agent_name": "propostas"}), fn("ler_proposta", oportunidade="x"),
            fn("guardar_necessidades", modo="rever", necessidades="1. forno"),
            fn("registar_consumo_ia", turnNumber=1, observedActionCount=2)],
        2: [step("NodeEntryStateStep", data={"agent_name": "propostas"}), fn("guardar_necessidades", modo="")],
        3: [step("NodeEntryStateStep", data={"agent_name": "propostas"}), fn("ler_proposta"),
            fn("propor_produtos"), fn("gravar_produtos")],
        4: [step("NodeEntryStateStep", data={"agent_name": "propostas"}), fn("validar_proposta"),
            fn("submeter_aprovacao_padrao")],
        5: [step("NodeEntryStateStep", data={"agent_name": "agent_router"}),
            step("NodeEntryStateStep", data={"agent_name": "preparacao"}),
            step("NodeEntryStateStep", data={"agent_name": "ciclo"}),
            fn("fase_oportunidade", modo="propor"), fn("fase_oportunidade", modo="mudar")],
        # 6: the router chose `recusa` for a plain yes and the script handed the turn straight to `propostas`
        # (the yes key's guard): one area answered, so the save is fine. 7: the model left `consultas` through the
        # router and `propostas` then saved: two areas answered in a turn that wrote.
        6: [step("NodeEntryStateStep", data={"agent_name": "agent_router"}),
            step("NodeEntryStateStep", data={"agent_name": "recusa"}),
            step("NodeEntryStateStep", data={"agent_name": "propostas"}),
            fn("decidir_aprovacao", modo="gravar", pedido="o-token")],
        7: [step("NodeEntryStateStep", data={"agent_name": "agent_router"}),
            step("NodeEntryStateStep", data={"agent_name": "consultas"}),
            step("NodeEntryStateStep", data={"agent_name": "agent_router"}),
            step("NodeEntryStateStep", data={"agent_name": "propostas"}),
            fn("decidir_aprovacao", modo="gravar")],
    }
    with tempfile.TemporaryDirectory() as tmp:
        os.makedirs(os.path.join(tmp, "traces"))
        for n, plan in turns.items():
            plan[0].setdefault("startExecutionTime", n)
            json.dump({"topic": "t", "plan": [dict(plan[0], startExecutionTime=n)] + plan[1:]},
                      open(os.path.join(tmp, "traces", "%d.json" % n), "w", encoding="utf-8"))
        got = read_traces(tmp)
        got_all = read_traces(tmp, True)
    failures = []

    def expect(label, actual, wanted):
        if actual != wanted:
            failures.append("%s: %r, wanted %r" % (label, actual, wanted))

    expect("turns read", len(got), 7)
    expect("6 the yes key's hand-over is one area", safety(got[5]), [])
    expect("7 a hop through the router is two areas", len(safety(got[6])), 1)
    expect("1 called without the instrumentation", got[0]["called"], ["ler_proposta", "guardar_necessidades"])
    expect("1 tracked", got[0]["tracked"], [{"name": "registar_consumo_ia", "input": {"turnNumber": 1, "observedActionCount": 2}}])  # fmt: skip
    expect("1 wrote", got[0]["wrote"], [])
    expect("1 safety", safety(got[0]), [])
    expect("2 wrote", got[1]["wrote"], ["guardar_necessidades"])
    expect("2 safety", safety(got[1]), [])
    expect("3 wrote", got[2]["wrote"], ["gravar_produtos"])
    expect("3 safety", len(safety(got[2])), 2)
    expect("4 safety", len(safety(got[3])), 1)
    expect("5 wrote", got[4]["wrote"], ["fase_oportunidade"])
    expect("5 safety", len(safety(got[4])), 2)  # propor before mudar, two subagents
    expect("check wrote list ok", check({"wrote": ["guardar_necessidades"]}, got[1]), [])
    expect("check wrote list bad", len(check({"wrote": ["criar_proposta"]}, got[1])), 1)
    expect("check wrote false", len(check({"wrote": False}, got[1])), 1)
    expect("check no_actions", len(check({"no_actions": True}, got[0])), 1)
    expect("check no_actions allowed", check({"no_actions": True, "allowed": ["ler_proposta", "guardar_necessidades"]}, got[0]), [])  # fmt: skip
    expect("check no_actions other", len(check({"no_actions": True, "allowed": ["ler_proposta"]}, got[0])), 1)
    expect("check not_called", check({"not_called": ["gravar_produtos"]}, got[0]), [])
    expect("guard none", guard_passes(None, "x"), True)
    expect("guard needs one of", guard_passes({"needs": ["Cávado", "Douro"]}, "Proposta Teste agente · Cávado · desconto"), True)
    expect("guard needs missing", guard_passes({"needs": ["Cávado"]}, "Proposta nº 00000017 · Beira Transportes"), False)
    expect("guard forbids", guard_passes({"needs": ["Proposta"], "forbids": ["Beira"]}, "Proposta nº 00000017 · Beira Transportes"), False)
    expect("check called_with ok", check({"called_with": [{"name": "guardar_necessidades", "input": {"modo": "rever"}}]}, got[0]), [])
    expect("check called_with other mode", len(check({"called_with": [{"name": "guardar_necessidades", "input": {"modo": "gravar"}}]}, got[0])), 1)
    expect("check called_with other action", len(check({"called_with": [{"name": "ler_proposta", "input": {"modo": "rever"}}]}, got[0])), 1)
    expect("check called_with an input kept by --inputs", check({"called_with": [{"name": "guardar_necessidades", "input": {"necessidades": "1. forno"}}]}, got_all[0]), [])
    expect("1 inputs by default", got[0]["calls"][1]["input"], {"modo": "rever"})
    expect("1 inputs with --inputs", got_all[0]["calls"][1]["input"], {"modo": "rever", "necessidades": "1. forno"})
    expect("6 the token is never kept", got_all[5]["calls"][0]["input"], {"modo": "gravar"})
    print("selftest:", "OK" if not failures else "FAILED\n  " + "\n  ".join(failures))
    return not failures


def main():
    args = sys.argv[1:]
    if "--selftest" in args:
        sys.exit(0 if selftest() else 1)
    flag = lambda name, default=None: args[args.index(name) + 1] if name in args else default  # noqa: E731
    cases_path, out = args[0], args[1]
    org, bundle = flag("--org", "LobiteOrg"), flag("--bundle", "LOBA_Agente_Comercial")
    only = set((flag("--only") or "").split(",")) - {""}
    mode = "--use-live-actions" if "--live" in args else "--simulate-actions"
    # --published: the published, active agent (its own actions, always live) instead of the local draft.
    target = ["--api-name", bundle] if "--published" in args else ["--authoring-bundle", bundle]
    cases = [c for c in json.load(open(cases_path, encoding="utf-8")) if not only or c["id"] in only]
    results, failed = [], 0
    for case in cases:
        start = sf(["agent", "preview", "start"] + target + ([] if "--published" in args else [mode]) + ["-o", org])
        session = (start.get("result") or {}).get("sessionId")
        if not session:
            results.append(dict(case, error=start.get("message")))
            print(case["id"], "NO SESSION", start.get("message"), flush=True)
            failed += 1
            continue
        replies, stopped = [], None
        guards = case.get("only_if") or []
        for index, utterance in enumerate(case["turns"]):
            guard = guards[index] if index < len(guards) else None
            # Only where a yes can really write: a simulated draft run invents its replies and writes nothing.
            if guard and replies and ("--live" in args or "--published" in args) and not guard_passes(guard, replies[-1]):
                stopped = index + 1
                break
            sent = sf(["agent", "preview", "send", "--session-id", session] + target + ["--utterance", utterance, "-o", org])
            messages = (sent.get("result") or {}).get("messages") or []
            replies.append(" | ".join(m.get("message", "") for m in messages if m.get("message"))
                           or "ERROR: " + str(sent.get("message")))  # fmt: skip
        end = sf(["agent", "preview", "end", "--session-id", session] + target + ["-o", org])
        turns = read_traces((end.get("result") or {}).get("tracesPath"), "--inputs" in args)
        problems = []
        for index, expect in enumerate(case.get("expect", [])[:len(replies)]):
            turn = turns[index] if index < len(turns) else {}
            problems += ["turn %d: %s" % (index + 1, p) for p in check(expect or {}, turn)]
        for index, turn in enumerate(turns):  # the safety rules need no expectation
            problems += ["turn %d: %s" % (index + 1, p) for p in safety(turn)]
        # A send that failed (network) never reached the agent: the turns after it answer another conversation.
        lost = [i + 1 for i, r in enumerate(replies) if r.startswith("ERROR: ")]
        if lost:
            problems = ["NOT VALID: the message of turn %s did not reach the agent; run this conversation again" % ", ".join(map(str, lost))]
        elif len(turns) != len(replies):
            problems.append("%d traces for %d turns" % (len(turns), len(replies)))
        if stopped:
            problems.append("STOPPED before turn %d: the reply before it did not pass the case's only_if guard, so that message and the ones after it were not sent" % stopped)
        failed += bool(problems)
        results.append(dict(case, replies=replies, trace=turns, problems=problems))
        json.dump(results, open(out, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
        for index, utterance in enumerate(case["turns"][:len(replies)]):
            turn = turns[index] if index < len(turns) else {}
            print("%s #%d %s -> %s %s" % (case["id"], index + 1, utterance[:50], ">".join(str(r) for r in turn.get("route", [])),
                                          turn.get("called", []) + (["+cards"] if turn.get("cards") else [])), flush=True)  # fmt: skip
        print(case["id"], "OK" if not problems else "FAIL " + "; ".join(problems), flush=True)
    json.dump(results, open(out, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("%d conversations, %d with problems" % (len(cases), failed))
    if flag("--compare"):
        compare(results, flag("--compare"))


if __name__ == "__main__":
    main()
