"""Merge the sandbox's own standard picklists and Business Hours with Lobite's, so a deploy ADDS our values and never
removes LOBA's. Inactive values and Lobite's leftover stages are not added.

Usage (from the repo root, after the clash check of the migration guide, step 3b):
    python -I fundir_sandbox.py clash-check force-app/main/default

For each file below, it reads the sandbox's version (anywhere under clash-check) and the repo's version, keeps every
value the sandbox has, exactly as it is, appends the repo's values the sandbox lacks, and writes the result over the
repo's file (only on your migration branch: never merge it into main).
  - standardValueSets: OpportunityStage, QuoteStatus, AccountType, ContactRole, Product2Family
  - settings/BusinessHours: keeps the sandbox's Default and other hours, adds LOBA Portugal and its holidays
    (a holiday the sandbox already has, by name, is linked to LOBA Portugal instead)
Prints what it added. Changes nothing in any org.
"""

import pathlib
import re
import sys

SETS = ["OpportunityStage", "QuoteStatus", "AccountType", "ContactRole", "Product2Family"]


def find(root: pathlib.Path, name: str):
    hits = list(root.rglob(name))
    return hits[0] if hits else None


def blocks(text: str, tag: str):
    return re.findall(rf"[ \t]*<{tag}>.*?</{tag}>\s*\n?", text, re.S)


def key(block: str, tag: str):
    m = re.search(rf"<{tag}>(.*?)</{tag}>", block, re.S)
    return m.group(1).strip() if m else None


def merge_value_set(theirs: str, ours: str, wanted=None):
    have = {key(b, "fullName") for b in blocks(theirs, "standardValue")}
    add = [b for b in blocks(ours, "standardValue") if key(b, "fullName") not in have
           and "<isActive>false</isActive>" not in b and (wanted is None or key(b, "fullName") in wanted)]
    if not add:
        return theirs, []
    last = list(re.finditer(r"</standardValue>\s*\n?", theirs))
    pos = last[-1].end() if last else theirs.index("</StandardValueSet>")
    merged = theirs[:pos] + "".join(b if b.endswith("\n") else b + "\n" for b in add) + theirs[pos:]
    return merged, [key(b, "fullName") for b in add]


def merge_business_hours(theirs: str, ours: str):
    added = []
    have_bh = {key(b, "name") for b in blocks(theirs, "businessHours") if "<active>" in b}
    our_bh = [b for b in blocks(ours, "businessHours") if "<active>" in b and key(b, "name") not in have_bh
              and key(b, "name") != "Default"]
    have_hol = {key(b, "name") for b in blocks(theirs, "holidays")}
    our_hol = [b for b in blocks(ours, "holidays") if key(b, "name") not in have_hol]
    out = theirs
    if our_bh:
        bh_ends = [m for m in re.finditer(r"</businessHours>\s*\n?", out)
                   if not re.search(r"<holidays>(?:(?!</holidays>).)*$", out[:m.start()], re.S)]
        pos = bh_ends[-1].end() if bh_ends else out.index("<", out.index("<BusinessHoursSettings") + 1)
        out = out[:pos] + "".join(b if b.endswith("\n") else b + "\n" for b in our_bh) + out[pos:]
        added += [f"business hours {key(b, 'name')}" for b in our_bh]
    # A holiday the sandbox already has (same name) is linked to our business hours instead of being added again.
    our_names = {key(b, "name") for b in blocks(ours, "holidays")}
    our_hours = sorted({h for b in blocks(ours, "holidays") for h in re.findall(r"<businessHours>(.*?)</businessHours>", b)})
    for tb in blocks(out, "holidays"):
        name = key(tb, "name")
        missing = [h for h in our_hours if f"<businessHours>{h}</businessHours>" not in tb]
        if name not in our_names or not missing:
            continue
        lines = "".join(f"        <businessHours>{h}</businessHours>\n" for h in missing)
        m = re.search(r"</activityDate>\s*\n", tb)
        linked = tb[:m.end()] + lines + tb[m.end():] if m else tb.replace("<holidays>\n", "<holidays>\n" + lines, 1)
        out = out.replace(tb, linked, 1)
        added.append(f"linked existing holiday {name} to {', '.join(missing)}")
    if our_hol:
        hol_ends = list(re.finditer(r"</holidays>\s*\n?", out))
        pos = hol_ends[-1].end() if hol_ends else out.index("</BusinessHoursSettings>")
        out = out[:pos] + "".join(b if b.endswith("\n") else b + "\n" for b in our_hol) + out[pos:]
        added += [f"holiday {key(b, 'name')}" for b in our_hol]
    return out, added


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    sandbox, repo = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    # Stages: only the ones the LOBA sales processes use (not Lobite's leftover English stages).
    stages = set()
    for bp in (repo / "objects" / "Opportunity" / "businessProcesses").glob("LOBA_*.businessProcess-meta.xml"):
        stages |= {v.strip() for v in re.findall(r"<fullName>(.*?)</fullName>", bp.read_text(encoding="utf-8"))}
    jobs = []
    for s in SETS:
        wanted = stages if s == "OpportunityStage" else None
        jobs.append((f"{s}.standardValueSet-meta.xml", repo / "standardValueSets",
                     lambda a, b, w=wanted: merge_value_set(a, b, w)))
    jobs.append(("BusinessHours.settings-meta.xml", repo / "settings", merge_business_hours))
    for name, folder, fn in jobs:
        mine = folder / name
        theirs_path = find(sandbox, name)
        if theirs_path is None:
            print(f"{name}: not in the sandbox retrieve, repo file left as it is (check it before deploying)")
            continue
        merged, added = fn(theirs_path.read_text(encoding="utf-8"), mine.read_text(encoding="utf-8"))
        mine.write_text(merged, encoding="utf-8", newline="\n")
        print(f"{name}: kept the sandbox's values, added {len(added)}" + (f": {', '.join(added)}" if added else ""))


if __name__ == "__main__":
    main()
