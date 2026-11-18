"""Merge a client org's own Business Hours file with Lobite's, so a Settings deploy ADDS "LOBA Portugal" and its
holidays and never removes or changes the org's own hours.

PREFERRED WAY: create the Business Hours by hand in Setup (docs/loba-sandbox/fase1.md, step 1): a new, non-default
Business Hours with its holidays linked only to it. Settings:BusinessHours is one org-wide file, so even a merged
deploy rewrites the whole of it; use this script only in an org of our own, where nobody else's hours are at stake,
never in a client's or a shared org.

This script merges Business Hours and nothing else. It never touches standard value sets (stages, quote statuses,
account types, contact roles, product families): a client's picklists are the client's, and the agents read their
values from configuration (LOBA_Config_Org__mdt) instead of adding ours.

Usage (from the repo root, after retrieving Settings:BusinessHours from the org into clash-check/):
    python -I scripts/loba-sandbox/fundir_sandbox.py clash-check force-app/main/default

It reads the org's version (anywhere under clash-check) and the repo's version of settings/BusinessHours, keeps every
value the org has, exactly as it is (its Default and other hours), appends LOBA Portugal and its holidays (a holiday
the org already has, by name, is linked to LOBA Portugal instead), and writes the result over the repo's file. That
file is Lobite's (force-app): never commit the merged one.
Prints what it added. Changes nothing in any org.
"""

import pathlib
import re
import sys


def find(root: pathlib.Path, name: str):
    hits = list(root.rglob(name))
    return hits[0] if hits else None


def blocks(text: str, tag: str):
    return re.findall(rf"[ \t]*<{tag}>.*?</{tag}>\s*\n?", text, re.S)


def key(block: str, tag: str):
    m = re.search(rf"<{tag}>(.*?)</{tag}>", block, re.S)
    return m.group(1).strip() if m else None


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
    # A holiday the org already has (same name) is linked to our business hours instead of being added again.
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
    jobs = [("BusinessHours.settings-meta.xml", repo / "settings", merge_business_hours)]
    for name, folder, fn in jobs:
        mine = folder / name
        theirs_path = find(sandbox, name)
        if theirs_path is None:
            print(f"{name}: not in the org retrieve, repo file left as it is (check it before deploying)")
            continue
        merged, added = fn(theirs_path.read_text(encoding="utf-8"), mine.read_text(encoding="utf-8"))
        mine.write_text(merged, encoding="utf-8", newline="\n")
        print(f"{name}: kept the org's values, added {len(added)}" + (f": {', '.join(added)}" if added else ""))


if __name__ == "__main__":
    main()
