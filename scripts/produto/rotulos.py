"""The product's Custom Labels: add one, or check them against the code.

Every sentence an agent says is a Custom Label of the package (loba-agentes/main/default/labels/). Labels are added
through this script, never by editing the file by hand: it keeps the file sorted, refuses what the platform would
change silently (leading or trailing spaces) or refuse (over 1000 characters), and takes a lock, so several people or
agents can add labels at the same time.

Usage (from the repo root, with python -I):
  rotulos.py add NAME "value" ["short description"]   add a label, or change its value
  rotulos.py remove NAME                               remove a label no class uses
  rotulos.py check                                     compare the labels with the classes that use them
  rotulos.py list [prefix]                             print the labels

Rules a label follows (docs/produto/traduzir.md):
  - NAME is LOBA_<area>_<meaning>, letters, digits and single underscores, 80 characters at most.
  - The value is a whole sentence or a whole fragment with its parameters as {0}, {1}: never a piece that needs a
    space before or after it (the platform trims them). A literal apostrophe in a value with parameters is written
    twice, because String.format reads one as a quote.
"""
import os
import re
import sys
import time
from xml.sax.saxutils import escape, unescape

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LABELS = os.path.join(ROOT, "loba-agentes", "main", "default", "labels", "CustomLabels.labels-meta.xml")
CLASSES = os.path.join(ROOT, "loba-agentes", "main", "default", "classes")
LOCK = LABELS + ".lock"
LANGUAGE = "pt_PT"
NAME = re.compile(r"^LOBA_[A-Za-z0-9]+(_[A-Za-z0-9]+)+$")
BLOCK = re.compile(r"<labels>(.*?)</labels>", re.S)


def tag(block, name):
    # Prettier breaks a long tag over two lines (the closing ">" of the tag goes to the next line): white space
    # inside the tag itself is not part of the text.
    found = re.search(r"<%s\s*>(.*?)</%s\s*>" % (name, name), block, re.S)
    return unescape(found.group(1), {"&quot;": '"', "&apos;": "'"}) if found else ""


def read():
    labels = {}
    if not os.path.exists(LABELS):
        return labels
    text = open(LABELS, encoding="utf-8").read()
    for block in BLOCK.findall(text):
        name = tag(block, "fullName")
        # A label without a short description does not deploy ("MasterLabel missing"): never write one back empty.
        labels[name] = {
            "value": tag(block, "value"),
            "description": tag(block, "shortDescription") or name[5:].replace("_", " ")[:80],
        }
    return labels


def write(labels):
    lines = ['<?xml version="1.0" encoding="UTF-8" ?>', '<CustomLabels xmlns="http://soap.sforce.com/2006/04/metadata">']
    for name in sorted(labels, key=str.lower):
        label = labels[name]
        lines += [
            "    <labels>",
            "        <fullName>%s</fullName>" % name,
            "        <language>%s</language>" % LANGUAGE,
            "        <protected>false</protected>",
            "        <shortDescription>%s</shortDescription>" % escape(label["description"]),
            "        <value>%s</value>" % escape(label["value"]),
            "    </labels>",
        ]
    lines.append("</CustomLabels>")
    os.makedirs(os.path.dirname(LABELS), exist_ok=True)
    temporary = LABELS + ".tmp"
    with open(temporary, "w", encoding="utf-8", newline="\n") as handle:
        handle.write("\n".join(lines) + "\n")
    os.replace(temporary, LABELS)


def problems_of(name, value, description):
    found = []
    if not NAME.match(name) or len(name) > 80:
        found.append("the name must be LOBA_<area>_<meaning>, letters, digits and single underscores, 80 at most")
    if value != value.strip():
        found.append("the value starts or ends with white space, which the platform removes")
    if not value:
        found.append("the value is empty")
    if len(value) > 1000:
        found.append("the value has %d characters; the platform takes 1000" % len(value))
    if len(description) > 80:
        found.append("the short description has %d characters; the platform takes 80" % len(description))
    if re.search(r"\{\d+\}", value) and re.search(r"(?<!')'(?!')", value):
        found.append("a value with parameters has a single apostrophe: write it twice")
    return found


def lock():
    for _ in range(600):
        try:
            return os.open(LOCK, os.O_CREAT | os.O_EXCL | os.O_WRONLY)
        except FileExistsError:
            time.sleep(0.1)
    raise SystemExit("The labels file is locked (%s). Delete the lock if no one is adding a label." % LOCK)


def add(name, value, description):
    description = description or name[5:].replace("_", " ")[:80]
    found = problems_of(name, value, description)
    if found:
        raise SystemExit("Not added, %s: %s" % (name, "; ".join(found)))
    os.makedirs(os.path.dirname(LABELS), exist_ok=True)
    handle = lock()
    try:
        labels = read()
        before = labels.get(name)
        labels[name] = {"value": value, "description": description}
        write(labels)
    finally:
        os.close(handle)
        os.remove(LOCK)
    print("%s %s" % ("changed" if before and before["value"] != value else "kept" if before else "added", name))


def remove(name):
    handle = lock()
    try:
        labels = read()
        if name not in labels:
            raise SystemExit("Not removed, %s: there is no such label" % name)
        users = used().get(name)
        if users:
            raise SystemExit("Not removed, %s: it is used in %s" % (name, ", ".join(sorted(users))))
        del labels[name]
        write(labels)
    finally:
        os.close(handle)
        os.remove(LOCK)
    print("removed " + name)


def used():
    names = {}
    for file in sorted(os.listdir(CLASSES)):
        if not file.endswith(".cls"):
            continue
        code = open(os.path.join(CLASSES, file), encoding="utf-8").read()
        for name in re.findall(r"(?<![\w.])(?:System\.)?Label\.(LOBA_\w+)", code):
            names.setdefault(name, set()).add(file[:-4])
    return names


def check():
    labels = read()
    references = used()
    failures = []
    for name, label in sorted(labels.items()):
        for problem in problems_of(name, label["value"], label["description"]):
            failures.append("%s: %s" % (name, problem))
    for name in sorted(set(references) - set(labels)):
        failures.append("%s is used in %s and is not a label" % (name, ", ".join(sorted(references[name]))))
    unused = sorted(set(labels) - set(references))
    print("%d labels, %d used by the classes, %d not used" % (len(labels), len(set(labels) & set(references)), len(unused)))
    for name in unused:
        print("  not used: " + name)
    for failure in failures:
        print("  WRONG: " + failure)
    return 1 if failures else 0


def main(arguments):
    if len(arguments) >= 3 and arguments[0] == "add":
        add(arguments[1], arguments[2], arguments[3] if len(arguments) > 3 else "")
        return 0
    if len(arguments) == 2 and arguments[0] == "remove":
        remove(arguments[1])
        return 0
    if arguments[:1] == ["check"]:
        return check()
    if arguments[:1] == ["list"]:
        prefix = arguments[1] if len(arguments) > 1 else ""
        for name, label in sorted(read().items()):
            if name.startswith(prefix):
                print("%s = %s" % (name, label["value"]))
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    sys.exit(main(sys.argv[1:]))
