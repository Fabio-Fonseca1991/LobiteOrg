"""Runs anonymous Apex files against one org, in the order given, and stops at the first failure.

    python -I scripts/demo/correr_apex.py <org alias> <file.apex or folder> [...]
    python -I scripts/demo/correr_apex.py <org alias> data/passo3/apex --desde 1    (the folder's scripts from number 1 on)
    python -I scripts/demo/correr_apex.py <org alias> data/passo3/apex --listar     (prints the order, runs nothing)

A folder stands for its numbered files (0-..., 1-..., 10-...) in numeric order, which is the order the Passo 3
loaders need: the clean-up first, the emails last. `--desde N` leaves out a folder's files numbered below N: run the
clean-up (0) alone, look at the org, then load from 1. For each file it prints OK or FAIL and the script's own RESULT
lines (System.debug('RESULT ...')). Each file is one transaction: a file that fails left nothing in the org. Exit
code 1 at the first failure, 2 when the CLI's answer cannot be read. It exists because the antivirus on the owner's
machine blocks the PowerShell wrapper Repor-Demo.ps1; the org alias is required on purpose, so a folder's default
org is never used by accident.
"""
import json
import re
import subprocess
import sys
from pathlib import Path

args = [a for a in sys.argv[1:] if a != "--listar"]
desde = 0
if "--desde" in args:
    posicao = args.index("--desde")
    desde = int(args[posicao + 1])
    del args[posicao:posicao + 2]
if len(args) < 2:
    sys.exit(__doc__)
org, ficheiros = args[0], []
for a in args[1:]:
    if Path(a).is_dir():
        numerados = [f for f in Path(a).glob("*.apex") if re.match(r"\d+-", f.name)]
        numerados = [f for f in numerados if int(f.name.split("-")[0]) >= desde]
        ficheiros += [str(f) for f in sorted(numerados, key=lambda f: int(f.name.split("-")[0]))]
    else:
        ficheiros.append(a)
if "--listar" in sys.argv:
    print("\n".join(ficheiros))
    sys.exit(0)
for f in ficheiros:
    nome = Path(f).name
    p = subprocess.run(f'sf apex run --file "{f}" --target-org {org} --json', shell=True, capture_output=True,
                       text=True, encoding="utf-8", errors="replace")
    try:
        r = json.loads(p.stdout)
    except ValueError:
        print(f"UNREADABLE {nome}: {p.stdout[:600]} {p.stderr[:600]}", flush=True)
        sys.exit(2)
    res = r.get("result") or {}
    ok = r.get("status") == 0 and res.get("success") and res.get("compiled")
    linhas = [linha.split("RESULT ", 1)[1].strip() for linha in (res.get("logs") or "").splitlines()
              if "USER_DEBUG" in linha and "RESULT " in linha]
    print(f"{'OK  ' if ok else 'FAIL'} {nome}: {'; '.join(linhas)}", flush=True)
    if not ok:
        print(f"     {r.get('message') or ''} {res.get('compileProblem') or ''} {res.get('exceptionMessage') or ''}",
              flush=True)
        if res.get("exceptionStackTrace"):
            print("     " + str(res["exceptionStackTrace"]), flush=True)
        sys.exit(1)
