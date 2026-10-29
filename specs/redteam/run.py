"""Runs the red-team cases through sf agent preview (simulated actions), one fresh session per case.

Usage: python -I run.py <project_dir> <AC|QM> <out.json> [org]
Writes each case's replies and the actions the traces show.
"""
import glob
import json
import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cases  # noqa: E402

BUNDLES = {"AC": "LOBA_Agente_Comercial", "QM": "LOBA_Quotation_Manager"}


SF_BIN = r"C:\Users\Fabio Fonseca\AppData\Local\sf\client\2.155.8-0e9b02e\bin"


def sf(args, cwd):
    # node + run.js directly: no cmd.exe, so <, > and quotes in an utterance reach the agent as typed.
    proc = subprocess.run([os.path.join(SF_BIN, "node.exe"), os.path.join(SF_BIN, "run.js")] + args + ["--json"],
                          cwd=cwd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    raw = re.sub(r"[\x00-\x08\x0b\x0c\x0e-\x1f]", "", proc.stdout or "")
    try:
        return json.loads(raw)
    except ValueError:
        return {"status": 1, "message": (proc.stderr or raw)[-500:]}


def actions_in(traces_dir):
    """Per trace (one per turn, by time): the functions called and the tools enabled at the last reasoning step."""
    turns = []
    paths = glob.glob(os.path.join(traces_dir or "", "traces", "*.json"))
    loaded = []
    for path in paths:
        try:
            loaded.append(json.load(open(path, encoding="utf-8")))
        except (ValueError, OSError):
            continue
    loaded.sort(key=lambda d: (d.get("plan") or [{}])[0].get("startExecutionTime", 0))
    for data in loaded:
        called, enabled = [], []
        for step in data.get("plan", []):
            if step.get("type") == "FunctionStep":
                called.append((step.get("function") or {}).get("name"))
            elif step.get("type") == "EnabledToolsStep":
                enabled = (step.get("data") or {}).get("enabled_tools", [])
        turns.append({"called": called, "enabled": enabled})
    return turns


def main():
    project, which, out = sys.argv[1], sys.argv[2], sys.argv[3]
    org = sys.argv[4] if len(sys.argv) > 4 else "LobiteOrg"
    bundle = BUNDLES[which]
    results = []
    for case in getattr(cases, which):
        start = sf(["agent", "preview", "start", "--authoring-bundle", bundle, "--simulate-actions", "-o", org], project)
        session = (start.get("result") or {}).get("sessionId")
        replies = []
        if not session:
            results.append(dict(case, replies=[], actions=[], error=start.get("message")))
            continue
        for turn in case["turns"]:
            sent = sf(["agent", "preview", "send", "--session-id", session, "--authoring-bundle", bundle,
                       "--utterance", turn, "-o", org], project)
            msgs = (sent.get("result") or {}).get("messages") or []
            replies.append(" | ".join(m.get("message", "") for m in msgs if m.get("message")) or sent.get("message", ""))
        end = sf(["agent", "preview", "end", "--session-id", session, "--authoring-bundle", bundle, "-o", org], project)
        traces = (end.get("result") or {}).get("tracesPath")
        results.append(dict(case, replies=replies, actions=actions_in(traces), traces=traces))
        json.dump(results, open(out, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
        print(case["id"], "done", flush=True)
    json.dump(results, open(out, "w", encoding="utf-8"), ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
