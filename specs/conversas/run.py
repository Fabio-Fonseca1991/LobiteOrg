"""Runs scripted conversations through `sf agent preview` on the draft (the local authoring bundle), one fresh
session per conversation, and writes what each turn did: the route the router took, the tools the subagent had,
the actions called and the reply.

Testing Center cases are single-turn, so the confirmation gates (a write only in the turn after its summary) and
the way back to the router are checked here.

Usage: python -I specs/conversas/run.py <cases.json> <out.json> [--live] [--published] [--only id1,id2]
       [--org LobiteOrg] [--bundle LOBA_Agente_Comercial]

  cases.json  a list of {"id": "...", "turns": ["...", "..."], "expect": [{...} per turn]} ; "expect" is optional and
              each entry may hold "route" (the subagent that answers), "called" (action names, all must be called),
              "not_called" (action names), "no_actions" (true: no action at all), "wrote" (true or false: whether a
              confirmed write ran) and "enabled" / "not_enabled" (tool names at the last reasoning step).
  --published the published, active agent instead of the local draft (a baseline to compare a draft with).
              Its traces also tell whether an answer showed record cards (expectation "cards": true or false).
  --live      the actions really run as the logged-in user (default: simulated, nothing is read or written).
              A confirmed write creates real records: undo them afterwards (anular_plano, npm run demo:reset).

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


WATCHED = ("turno", "resposta_para", "resposta_turno", "estado_treino", "plano_turno", "registo_turno")


def read_traces(traces_dir):
    """One entry per turn, by time: route, actions called, tools enabled at the last reasoning step, state."""
    loaded = []
    for path in glob.glob(os.path.join(traces_dir or "", "traces", "*.json")):
        try:
            loaded.append(json.load(open(path, encoding="utf-8")))
        except (ValueError, OSError):
            continue
    loaded.sort(key=lambda d: (d.get("plan") or [{}])[0].get("startExecutionTime", 0))
    turns = []
    for data in loaded:
        route, called, wrote, enabled, state, cards = [], [], [], [], {}, False
        for step in data.get("plan", []):
            kind, body = step.get("type"), step.get("data") or {}
            if kind == "NodeEntryStateStep":
                route.append(body.get("agent_name"))
            elif kind == "FunctionStep":
                function = step.get("function") or {}
                called.append(function.get("name"))
                # A write is a call with confirmar = true (criar_registo, anular_plano, reagendar) or agendar_semana.
                if (function.get("input") or {}).get("confirmar") is True or function.get("name") == "agendar_semana":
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
        turns.append({"topic": data.get("topic"), "route": route, "called": called, "wrote": wrote, "enabled": enabled,
                      "state": state, "cards": cards})  # fmt: skip
    return turns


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
    if expect.get("no_actions") and turn.get("called"):
        problems.append("called %s, expected no action" % turn["called"])
    for name in expect.get("not_called", []):
        if name in turn.get("called", []):
            problems.append("called " + name)
    if "wrote" in expect and bool(turn.get("wrote")) != expect["wrote"]:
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


def main():
    args = sys.argv[1:]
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
        replies = []
        for utterance in case["turns"]:
            sent = sf(["agent", "preview", "send", "--session-id", session] + target + ["--utterance", utterance, "-o", org])
            messages = (sent.get("result") or {}).get("messages") or []
            replies.append(" | ".join(m.get("message", "") for m in messages if m.get("message"))
                           or "ERROR: " + str(sent.get("message")))  # fmt: skip
        end = sf(["agent", "preview", "end", "--session-id", session] + target + ["-o", org])
        turns = read_traces((end.get("result") or {}).get("tracesPath"))
        problems = []
        for index, expect in enumerate(case.get("expect", [])):
            turn = turns[index] if index < len(turns) else {}
            problems += ["turn %d: %s" % (index + 1, p) for p in check(expect or {}, turn)]
        if len(turns) != len(case["turns"]):
            problems.append("%d traces for %d turns" % (len(turns), len(case["turns"])))
        failed += bool(problems)
        results.append(dict(case, replies=replies, trace=turns, problems=problems))
        json.dump(results, open(out, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
        for index, utterance in enumerate(case["turns"]):
            turn = turns[index] if index < len(turns) else {}
            print("%s #%d %s -> %s %s" % (case["id"], index + 1, utterance[:50], ">".join(str(r) for r in turn.get("route", [])),
                                          turn.get("called", []) + (["+cards"] if turn.get("cards") else [])), flush=True)  # fmt: skip
        print(case["id"], "OK" if not problems else "FAIL " + "; ".join(problems), flush=True)
    json.dump(results, open(out, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("%d conversations, %d with problems" % (len(cases), failed))


if __name__ == "__main__":
    main()
