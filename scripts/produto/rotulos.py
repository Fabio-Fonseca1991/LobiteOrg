"""The product's Custom Labels: add one, or check them against the code.

Every sentence an agent says is a Custom Label of one of the product's three packages (loba-agentes/<package>/main/
default/labels/). Labels are added through this script, never by editing a file by hand: it keeps the files sorted,
refuses what the platform would change silently (leading or trailing spaces) or refuse (over 1000 characters), and
takes a lock, so several people or agents can add labels at the same time.

Usage (from the repo root, with python -I):
  rotulos.py add NAME "value" ["short description"] [--pacote base|ac|gp]   add a label, or change its value
  rotulos.py move NAME base|ac|gp                      move a label to another package
  rotulos.py remove NAME                               remove a label no class uses
  rotulos.py check                                     compare the labels with the classes that use them
  rotulos.py list [prefix]                             print the labels

Which package a label belongs to: the one whose classes use it. A new label goes by its name (LOBA_AC_ to the sales
agent, LOBA_PR_ to the proposals agent) unless --pacote says otherwise. A label that a class of the base uses, or that
both agents use, must live in the base: a package only sees its own labels and the base's. "check" refuses anything
else, and a label that exists in two packages (the second install would fail).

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
# Short name of each package and its folder under loba-agentes/. The base comes first: the other two depend on it.
PACKAGES = {"base": "base", "ac": "assistente-comercial", "gp": "gestor-propostas"}
PREFIXES = {"LOBA_AC_": "ac", "LOBA_PR_": "gp"}
LOCK = os.path.join(ROOT, "loba-agentes", "rotulos.lock")
LANGUAGE = "pt_PT"
NAME = re.compile(r"^LOBA_[A-Za-z0-9]+(_[A-Za-z0-9]+)+$")
BLOCK = re.compile(r"<labels>(.*?)</labels>", re.S)


def labels_file(package):
    return os.path.join(ROOT, "loba-agentes", PACKAGES[package], "main", "default", "labels", "CustomLabels.labels-meta.xml")


def classes_folder(package):
    return os.path.join(ROOT, "loba-agentes", PACKAGES[package], "main", "default", "classes")


def tag(block, name):
    # Prettier breaks a long tag over two lines (the closing ">" of the tag goes to the next line): white space
    # inside the tag itself is not part of the text.
    found = re.search(r"<%s\s*>(.*?)</%s\s*>" % (name, name), block, re.S)
    return unescape(found.group(1), {"&quot;": '"', "&apos;": "'"}) if found else ""


def read(package):
    labels = {}
    if not os.path.exists(labels_file(package)):
        return labels
    text = open(labels_file(package), encoding="utf-8").read()
    for block in BLOCK.findall(text):
        name = tag(block, "fullName")
        # A label without a short description does not deploy ("MasterLabel missing"): never write one back empty.
        labels[name] = {
            "value": tag(block, "value"),
            "description": tag(block, "shortDescription") or name[5:].replace("_", " ")[:80],
        }
    return labels


def read_all():
    """Every label of the product: name -> (package, label). The first package wins when a name is repeated."""
    found = {}
    for package in PACKAGES:
        for name, label in read(package).items():
            found.setdefault(name, (package, label))
    return found


def write(package, labels):
    path = labels_file(package)
    if not labels:
        # A package without labels has no labels file (an empty one does not deploy).
        if os.path.exists(path):
            os.remove(path)
        return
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
    os.makedirs(os.path.dirname(path), exist_ok=True)
    temporary = path + ".tmp"
    with open(temporary, "w", encoding="utf-8", newline="\n") as handle:
        handle.write("\n".join(lines) + "\n")
    os.replace(temporary, path)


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


def package_for(name, asked, holder):
    """The package a label is written to: the one asked for, else the one that holds it, else by its name."""
    if asked:
        if asked not in PACKAGES:
            raise SystemExit("Unknown package %s: one of %s" % (asked, ", ".join(PACKAGES)))
        return asked
    if holder:
        return holder
    for prefix, package in PREFIXES.items():
        if name.startswith(prefix):
            return package
    raise SystemExit("%s: say which package with --pacote (%s)" % (name, ", ".join(PACKAGES)))


def add(name, value, description, asked=None):
    description = description or name[5:].replace("_", " ")[:80]
    found = problems_of(name, value, description)
    if found:
        raise SystemExit("Not added, %s: %s" % (name, "; ".join(found)))
    handle = lock()
    try:
        holder = read_all().get(name, (None, None))[0]
        package = package_for(name, asked, holder)
        if holder and holder != package:
            raise SystemExit("Not added, %s: it lives in %s; move it first (rotulos.py move %s %s)" % (name, holder, name, package))
        labels = read(package)
        before = labels.get(name)
        labels[name] = {"value": value, "description": description}
        write(package, labels)
    finally:
        os.close(handle)
        os.remove(LOCK)
    print("%s %s (%s)" % ("changed" if before and before["value"] != value else "kept" if before else "added", name, package))


def move(name, package):
    if package not in PACKAGES:
        raise SystemExit("Unknown package %s: one of %s" % (package, ", ".join(PACKAGES)))
    handle = lock()
    try:
        holder, label = read_all().get(name, (None, None))
        if not holder:
            raise SystemExit("Not moved, %s: there is no such label" % name)
        if holder != package:
            source = read(holder)
            del source[name]
            write(holder, source)
            target = read(package)
            target[name] = label
            write(package, target)
    finally:
        os.close(handle)
        os.remove(LOCK)
    print("%s is in %s" % (name, package))


def remove(name):
    handle = lock()
    try:
        holder = read_all().get(name, (None, None))[0]
        if not holder:
            raise SystemExit("Not removed, %s: there is no such label" % name)
        users = used().get(name)
        if users:
            raise SystemExit("Not removed, %s: it is used in %s" % (name, ", ".join(sorted(users))))
        labels = read(holder)
        del labels[name]
        write(holder, labels)
    finally:
        os.close(handle)
        os.remove(LOCK)
    print("removed " + name)


def used():
    """Label name -> {class name: package of the class}, over the three packages."""
    names = {}
    for package in PACKAGES:
        folder = classes_folder(package)
        if not os.path.isdir(folder):
            continue
        for file in sorted(os.listdir(folder)):
            if not file.endswith(".cls"):
                continue
            code = open(os.path.join(folder, file), encoding="utf-8").read()
            for name in re.findall(r"(?<![\w.])(?:System\.)?Label\.(LOBA_\w+)", code):
                names.setdefault(name, {})[file[:-4]] = package
    return names


def check():
    labels = read_all()
    references = used()
    failures = []
    seen = {}
    for package in PACKAGES:
        for name in read(package):
            if name in seen:
                failures.append("%s is in two packages (%s and %s): a client with both could not install the second" % (name, seen[name], package))
            seen[name] = package
    for name, (package, label) in sorted(labels.items()):
        for problem in problems_of(name, label["value"], label["description"]):
            failures.append("%s: %s" % (name, problem))
        # A package sees its own labels and the base's, nothing else.
        strangers = sorted(c for c, p in references.get(name, {}).items() if package != "base" and p != package)
        if strangers:
            failures.append(
                "%s lives in %s and is used by %s of another package: move it to the base (rotulos.py move %s base)"
                % (name, package, ", ".join(strangers), name)
            )
    for name in sorted(set(references) - set(labels)):
        failures.append("%s is used in %s and is not a label" % (name, ", ".join(sorted(references[name]))))
    unused = sorted(set(labels) - set(references))
    print("%d labels, %d used by the classes, %d not used" % (len(labels), len(set(labels) & set(references)), len(unused)))
    for package in PACKAGES:
        print("  %s: %d" % (PACKAGES[package], len(read(package))))
    for name in unused:
        print("  not used: " + name)
    for failure in failures:
        print("  WRONG: " + failure)
    return 1 if failures else 0


def main(arguments):
    asked = None
    if "--pacote" in arguments:
        at = arguments.index("--pacote")
        asked = arguments[at + 1] if at + 1 < len(arguments) else ""
        arguments = arguments[:at] + arguments[at + 2 :]
    if len(arguments) >= 3 and arguments[0] == "add":
        add(arguments[1], arguments[2], arguments[3] if len(arguments) > 3 else "", asked)
        return 0
    if len(arguments) == 3 and arguments[0] == "move":
        move(arguments[1], arguments[2])
        return 0
    if len(arguments) == 2 and arguments[0] == "remove":
        remove(arguments[1])
        return 0
    if arguments[:1] == ["check"]:
        return check()
    if arguments[:1] == ["list"]:
        prefix = arguments[1] if len(arguments) > 1 else ""
        for name, (package, label) in sorted(read_all().items()):
            if name.startswith(prefix):
                print("%s [%s] = %s" % (name, package, label["value"]))
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    sys.exit(main(sys.argv[1:]))
